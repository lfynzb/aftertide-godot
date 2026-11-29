extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
const Survival = preload("res://scripts/survival.gd")
const Expedition = preload("res://scripts/expedition.gd")
const Raid = preload("res://scripts/raid_catalog.gd")

var checks := 0
var errors: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool,label: String) -> void:
	checks+=1
	if not condition:errors.append(label)

func give(state: SurvivalState,id: String) -> String:
	var dose := state._entry(id,1,int(Catalog.items()[id].rarity))
	check(state.receive_entry(dose),"received "+id)
	return str(dose.uid)

func run() -> void:
	var items := Catalog.items()
	var prices := Expedition.shop_offers()
	check(prices.assault_stim.price>prices.regeneration.price*.9 and not prices.has("ember_stim"),"regular needle sold, red needle stays loot-exclusive")
	check(Catalog.medicine_effect_text(items.assault_stim).contains("+15%"),"regular damage preview")
	check(Catalog.medicine_effect_text(items.ember_stim).contains("+30%"),"red damage preview")
	check(Catalog.nominal_item_value({"id":"adrenaline","qty":1,"rarity":2})==14000,"needle valuation multiplied by ten")
	check(Catalog.nominal_item_value({"id":"titan_stim","qty":1,"rarity":5})==350000,"red needle valuation multiplied by ten")
	check(Catalog.nominal_item_value({"id":"medkit","qty":1,"rarity":1})==450,"blood bag keeps its value")
	var found_rare := false
	for seed_value in range(600):
		var drops := Raid._rare_medicine_loot("medical","heaven","no_return",seed_value,10)
		if drops.has(["ember_stim",1,5]):
			found_rare=true
			break
	check(found_rare,"red assault needle appears via the field medicine pool")

	var state := Survival.new()
	state.reset()
	state.set_progression_mode("extraction")
	var original_damage := float(state.weapon_stats().damage)
	var regular := give(state,"assault_stim")
	check(state.use_item(regular).begins_with("已使用"),"use regular dose")
	check(is_equal_approx(state.attack_stim_bonus(),.15),"regular boost is 15 percent")
	check(is_equal_approx(float(state.weapon_stats().damage),original_damage*1.15),"regular boost changes weapon damage")
	var red := give(state,"ember_stim")
	check(state.use_item(red).begins_with("已使用"),"use stronger dose")
	check(is_equal_approx(float(state.weapon_stats().damage),original_damage*1.30),"red boost replaces smaller boost")
	var weak := give(state,"assault_stim")
	check(not state.can_use_medicine(weak).ok and not state.get_item(weak).is_empty(),"weaker dose cannot override or consume")
	state.tick(5.0,false)
	var second_red := give(state,"ember_stim")
	state.use_item(second_red)
	check(is_equal_approx(state.buff_remaining("assault"),12.0) and is_equal_approx(state.attack_stim_bonus(),.30),"same dose refreshes without increasing damage")
	var speed := give(state,"adrenaline")
	state.use_item(speed)
	check(state.buffs.size()==2 and is_equal_approx(state.attack_stim_bonus(),.30),"independent needle families can coexist")
	var restored := Survival.new()
	restored.deserialize(state.serialize(),"extraction")
	check(is_equal_approx(restored.attack_stim_bonus(),.30) and is_equal_approx(restored.buff_remaining("assault"),12.0),"active dose survives a save round-trip")
	restored.challenge_kit=true
	check(restored.attack_stim_bonus()==0.0,"challenge loadouts ignore expedition needle effects")
	restored.challenge_kit=false
	restored.tick(12.0,false)
	check(restored.attack_stim_bonus()==0.0 and is_equal_approx(float(restored.weapon_stats().damage),original_damage),"weapon damage returns to normal at expiry")

	var prism_ids := ["prism_guard_stim","prism_power_stim","prism_speed_stim","prism_tempo_stim"]
	var found: Dictionary={}
	for seed_value in range(20000):
		for dose in Raid._rare_medicine_loot("medical","heaven","no_return",seed_value,10):
			if dose[0] in prism_ids:found[dose[0]]=true
		if found.size()==prism_ids.size():break
	check(found.size()==prism_ids.size(),"all four prismatic injections are obtainable")
	for map in Raid.maps():
		for difficulty in Raid.tiers():
			for rank in [0,1,10]:
				var rates := Raid.rare_medicine_drop_rates("medical",map,difficulty,rank)
				check(is_equal_approx(rates.rainbow,rates.red*.07),"prismatic medicine chance is 70 percent of its previous rate")
	check(Raid.rare_medicine_drop_rates("tool","heaven","no_return",10).rainbow==0.0,"unrelated containers stay excluded")
	state.buffs.clear()
	var standard := state.weapon_stats()
	var standard_speed := state.move_speed()
	for id: String in prism_ids:
		var dose:Dictionary=items[id]
		check(dose.rarity==6 and not prices.has(id) and dose.desc.contains("30 分钟"),"prismatic rarity, source and duration "+id)
		check(Catalog.nominal_item_value({"id":id,"qty":1,"rarity":6})==10000000,"prismatic needle has tenfold valuation "+id)
		check(state.use_item(give(state,id)).begins_with("已使用") and state.buff_remaining(dose.buff)==1800.0,"prismatic dose activates for 30 minutes "+id)
	check(is_equal_approx(state.buff_damage_reduction(),.50),"prismatic guard gives 50 percent damage reduction")
	check(is_equal_approx(float(state.weapon_stats().damage),float(standard.damage)*1.50),"prismatic power gives 50 percent damage")
	check(is_equal_approx(float(state.weapon_stats().cooldown),float(standard.cooldown)/1.50),"prismatic tempo gives 50 percent attack frequency")
	check(is_equal_approx(state.move_speed(),standard_speed*1.50),"prismatic speed gives 50 percent movement")
	var prism_speed := state.move_speed()
	state.use_item(give(state,"adrenaline"))
	check(is_equal_approx(state.move_speed(),prism_speed),"movement effects use the strongest boost")
	state.challenge_kit=true
	check(is_equal_approx(state.weapon_tempo_multiplier(),1.0),"challenge ignores prismatic weapon tempo")
	state.challenge_kit=false
	state.tick(1800.0,false)
	check(state.buff_damage_reduction()==0.0 and state.attack_stim_bonus()==0.0 and state.weapon_tempo_multiplier()==1.0,"all prismatic buffs expire together")
	print("DAMAGE_MED027 "+JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
