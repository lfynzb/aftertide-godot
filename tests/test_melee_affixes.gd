extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
const Loadout = preload("res://scripts/boss_challenge_loadout.gd")
const State = preload("res://scripts/survival.gd")
const Expedition = preload("res://scripts/expedition.gd")
const Dungeon = preload("res://scripts/dungeon.gd")
const EFFECTS := {"melee_impact":"damage","melee_tempo":"cooldown","crit_chance":"crit_chance","crit_damage":"crit_damage","melee_reach":"range","melee_coverage":"melee_arc_degrees","melee_efficiency":"melee_stamina","melee_quiet":"noise"}
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func run() -> void:
	var blade := {"id":"katana","upgrade":50,"progression_version":1}
	var chip := {"id":"plugin_blade","rarity":0}
	var base := Catalog.weapon_stats(blade)
	check(Catalog.affix_pool(blade)==Catalog.plugin_affix_pool(chip)+Catalog.Elemental.RESONANCE_AFFIXES.keys(),"melee equipment also rolls elemental resonance")
	for id in Catalog.plugin_affix_pool(chip):
		check(EFFECTS.has(id),"roll has an explicit gameplay effect: "+id)
		var affix := {"id":id,"rarity":3,"value":Catalog.affixes()[id].max}
		var item := blade.merged({"affixes":[affix]})
		var effect: String = EFFECTS[id]
		var effective := Catalog.weapon_stats(item)
		check(not is_equal_approx(float(effective[effect]),float(base[effect])),"item roll affects "+effect)
		check(Loadout.weapon_stats(item)==Loadout.weapon_stats({"id":blade.id}),"challenge ignores item roll "+id)
		var mods := Catalog.plugin_stats(chip.merged({"plugin_affixes":[affix]}))
		var key := Catalog.affix_effect_key(id)
		check(mods.has(key),"chip roll feeds combat modifier "+key)
	check(not Catalog.enhancement_stats(blade).has("reload_flat"),"melee level does not advertise reload")
	check("fire_rate" in Catalog.affix_pool({"id":"m4a1"}) and "melee_coverage" not in Catalog.affix_pool({"id":"m4a1"}),"ranged pool remains distinct")
	for id in ["spear","halberd"]:
		var pole := Catalog.weapon_stats({"id":id})
		var wide := Catalog.weapon_stats({"id":id,"affixes":[{"id":"melee_coverage","value":0.2}]})
		check(pole.melee_style=="thrust" and pole.melee_thrust_width==(18.0 if id=="spear" else 24.0),"base thrust geometry "+id)
		check(is_equal_approx(wide.melee_thrust_width,pole.melee_thrust_width+3.04),"coverage widens thrust lane "+id)
	check(Catalog.weapon_stats({"id":"reaper_scythe"}).melee_special=="reaper_soul" and Catalog.weapon_stats({"id":"angel_sword"}).melee_special=="angel_wave","relic special identifiers")
	check(Catalog.weapon_stats({"id":"reaper_scythe"}).melee_style=="slash","scythe retains broad swing")
	check_legacy(blade)
	check_reach_balance()
	print("MELEE_AFFIXES %d checks / %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func check_legacy(blade: Dictionary) -> void:
	var old := blade.merged({"affixes":[{"id":"damage","rarity":5,"value":.28},{"id":"tempo","rarity":3,"value":.12},{"id":"reach","rarity":2,"value":.19},{"id":"vision","rarity":4,"value":.18},{"id":"silent","rarity":6,"value":.32}],"affix_locks":[0,4]})
	var base := Catalog.weapon_stats(blade)
	Catalog.normalize_enhancement(old)
	check(old.affixes.map(func(a):return a.id)==["melee_impact","melee_tempo","melee_reach","melee_vision","melee_quiet"],"legacy terms migrate to native names")
	var tuned := Catalog.weapon_stats(old)
	var keys := ["damage","cooldown","range","view_range","noise"]
	var directions := [1,-1,1,1,-1]
	for index in keys.size():
		var key: String = keys[index]
		check((float(tuned[key])-float(base[key]))*float(directions[index])>0.0,"legacy affix retains effect in "+key)
	check(old.affix_locks==[0,4] and old.affixes.map(func(a):return a.rarity)==[5,3,2,4,6],"gear locks and tiers survive migration")
	var state := State.new()
	state.set_progression_mode("extraction")
	old.uid="melee_test"
	old.qty=1
	check(state.receive_entry(old),"old melee enters the actual backpack")
	var bank := Expedition.new()
	bank.credits=1000000
	var result := bank.reroll_item_all(state,old.uid,[0,3])
	var rerolled := state.get_item(old.uid)
	check(result.begins_with("装备洗练完成") and rerolled.affixes[0]==old.affixes[0] and rerolled.affixes[3]==old.affixes[3],"locked gear rolls survive real reroll")
	if not rerolled.is_empty():
		for index in [1,2,4]:
			check(rerolled.affixes[index].id in Catalog.affix_pool(blade),"rerolled slot uses native pool")
	var chip := {"id":"plugin_blade","rarity":2,"plugin_affixes":[{"id":"unknown"},{"id":"fire_rate","rarity":2,"value":.12},{"id":"reload","rarity":5,"value":.3},{"id":"precision","rarity":6,"value":.5}],"plugin_locks":[1,2,3]}
	Catalog.normalize_plugin(chip)
	check(chip.plugin_affixes.map(func(a):return a.id)==["melee_tempo","melee_efficiency","melee_coverage"],"old gun-only chip rolls become native")
	check(chip.plugin_locks==[0,1,2] and chip.plugin_affixes.map(func(a):return a.rarity)==[2,5,6],"chip locks follow their original rolls")
	var saved := chip.duplicate(true)
	Catalog.normalize_plugin(chip)
	check(chip==saved,"chip migration is idempotent")
	chip.uid="melee_chip_test"
	check(state.receive_entry(chip),"old melee chip enters the actual backpack")
	check(bank.installed_gun_chips(state,old.uid).is_empty(),"backpack weapon cannot reroll its chips")
	state.equip_weapon(old.uid,"weapon")
	state.install_plugin(old.uid,chip.uid)
	var installed := bank.installed_gun_chips(state,old.uid)
	check(installed.size()==1,"equipped melee chip is selectable in workshop")
	if installed.size()==1:
		result=bank.reroll_chip(state,old.uid,0,[0])
		var washed: Dictionary = bank.installed_gun_chips(state,old.uid)[0]
		check(result.begins_with("芯片洗练完成") and washed.plugin_affixes[0]==installed[0].plugin_affixes[0],"melee chip rerolls while preserving lock")
		for index in [1,2]:
			check(washed.plugin_affixes[index].id in Catalog.plugin_affix_pool(chip),"melee chip rolls stay within its pool")

func check_reach_balance() -> void:
	var pole := {"id":"halberd","upgrade":100,"progression_version":1}
	var baseline := float(Catalog.weapon_stats(pole).range)
	var range_affix := {"id":"melee_reach","rarity":6,"value":.705}
	var one_roll := pole.merged({"affixes":[range_affix]})
	check(is_equal_approx(float(Catalog.weapon_stats(one_roll).range),baseline+6.35),"rainbow body roll adds fixed reach")
	check(Catalog.affix_label(range_affix,Catalog.affix_effect_scale(one_roll)).ends_with("+6.35 点"),"shown reach affix matches the reduced stat")
	var chip := {"id":"plugin_melee_range","rarity":0,"plugin_affixes":[range_affix]}
	Catalog.normalize_plugin(chip)
	var roll := snappedf(float(chip.plugin_affixes[0].value)*9.0,.01)
	check(is_equal_approx(float(Catalog.plugin_stats(chip).range_flat),5.0+roll),"reach chip combines its fixed core with the normalized roll")
	var legacy_rolls := [
		{"id":"range","rarity":6,"value":.705},range_affix,
		{"id":"reach","rarity":6,"value":.705},range_affix,
		{"id":"magazine","rarity":6,"value":.752}
	]
	var ids := ["plugin_blade","plugin_melee_range","plugin_melee_coverage","plugin_melee_efficiency","plugin_melee_speed"]
	var instances: Array = []
	for id: String in ids:
		instances.append({"id":id,"rarity":6,"plugin_affixes":legacy_rolls})
	var overloaded := pole.merged({"affixes":legacy_rolls,"plugins":ids,"plugin_instances":instances})
	Catalog.normalize_enhancement(overloaded)
	var final := float(Catalog.weapon_stats(overloaded).range)
	var shotgun := Catalog.weapon_stats({"id":"remington870"})
	check(is_equal_approx(final,baseline*1.30) and final<=120.0 and final<float(shotgun.range),"legacy weapon and five stacked chips retain a melee-only cap")
	var rifle := {"id":"m4a1"}
	var ordinary_range := {"id":"range","rarity":6,"value":.705}
	check(is_equal_approx(float(Catalog.weapon_stats(rifle.merged({"affixes":[ordinary_range]})).range),float(Catalog.weapon_stats(rifle).range)+59.93),"firearm range affix adds fixed reach")
	var dungeon := Dungeon.new()
	dungeon.buffs.reach=12
	check(is_equal_approx(float(dungeon.weapon_stats(Catalog.weapon_stats(pole)).range),final),"dungeon reach boons respect the same melee cap")
	check(float(dungeon.weapon_stats(shotgun).range)>float(shotgun.range),"dungeon reach boons still boost firearms")
	dungeon.free()
