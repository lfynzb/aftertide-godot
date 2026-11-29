extends SceneTree

const Catalog := preload("res://scripts/catalog.gd")
const Raid := preload("res://scripts/raid_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(description)

func run() -> void:
	test_growth()
	test_new_affixes()
	test_ammo()
	print("GROWTH_RAINBOW %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)

func test_growth() -> void:
	var state := SurvivalState.new()
	state.reset()
	state.set_progression_mode("extraction")
	var old := state.serialize()
	old.level=100
	old.health=217
	old.skills={"health":20,"stamina":20,"speed":20,"recovery":20,"carry":20}
	state.deserialize(old)
	check(state.level==100 and state.health==217.0 and state.growth_level()==100 and state.max_health()==300.0,"old growth and wounds round-trip")
	check(SurvivalState.growth_limit()==120 and state.skill_definitions().health.max==40,"growth and health caps")
	for skill in ["stamina","speed","recovery","carry"]:
		check(state.skill_definitions()[skill].max==20,"unchanged branch "+skill)
	for index in range(20):
		state.add_xp(state.xp_to_next())
		state.upgrade_skill("health")
	check(state.level==120 and state.growth_level()==120 and state.max_health()==500.0,"old maxed operator earns new health ranks")
	state.add_xp(state.xp_to_next())
	check(state.skill_points==0 and state.skills.health==40,"max level cannot gain more points")
	var fresh := SurvivalState.new()
	fresh.reset()
	fresh.set_progression_mode("extraction")
	for index in range(120):
		fresh.add_xp(fresh.xp_to_next())
	check(fresh.level==120 and fresh.skill_points==120,"fresh-save XP provides all 120 points")
	var resumed := SurvivalState.new()
	resumed.deserialize(state.serialize())
	check(resumed.level==120 and resumed.skills.health==40 and resumed.max_health()==500.0,"new cap survives reload")

func test_new_affixes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=28821
	var hits := [0,0,0,0,0,0,0]
	for index in range(40000):
		hits[Catalog.roll_affix_quality(rng)]+=1
	check(Catalog.AFFIX_QUALITY_WEIGHTS[5]==Catalog.AFFIX_QUALITY_WEIGHTS[6]*10.0,"rainbow affix weight is exactly one tenth of red")
	check(hits[6]>65 and hits[6]<135 and hits[5]>900 and hits[5]<1100,"naturally rolled tiers follow the shared distribution")
	for model in ["m4a1","katana","plate_carrier","assault_rig","plugin_damage","plugin_armor","plugin_grid","plugin_blade"]:
		var rainbow: Dictionary = {}
		var grade := 5 if Catalog.items()[model].kind=="plugin" else Catalog.quality_for_level(100)
		for index in range(1400):
			var entry := {"id":model,"rarity":grade,"upgrade":100,"progression_version":1}
			var plugin: bool = Catalog.items()[model].kind=="plugin"
			if plugin:Catalog.normalize_plugin(entry,rng)
			else:Catalog.normalize_enhancement(entry,rng)
			var effects: Array = entry.get("plugin_affixes" if plugin else "affixes",[])
			if effects.any(func(effect: Dictionary):return Catalog.affix_quality(effect)==6):
				rainbow=entry.duplicate(true)
				if plugin:Catalog.normalize_plugin(entry)
				else:Catalog.normalize_enhancement(entry)
				check(entry==rainbow,"saved rainbow affix survives normalization for "+model)
				break
		check(not rainbow.is_empty(),"a new rainbow affix can appear for "+model)

func test_ammo() -> void:
	var rainbow := Catalog.RAINBOW_AMMO_TIER
	check(Catalog.ammo_stats(rainbow).penetration==100.0 and is_equal_approx(Catalog.ammo_stats(rainbow).damage_mult,Catalog.ammo_stats(5).damage_mult*2.0),"rainbow rounds double damage and add penetration")
	var state := SurvivalState.new()
	state.reset()
	state.set_progression_mode("extraction")
	var bank := ExpeditionState.new()
	bank.credits=400000
	state.receive_and_equip({"id":"m4a1","qty":1},"weapon")
	var uid: String = state.equipped.weapon
	check(state.add_item("ammo_556",10,rainbow) and state.count_ammo("ammo_556",rainbow)==10,"inventory retains grade 6")
	check(state.reload_weapon(uid).begins_with("已装填") and state.get_equipped("weapon").ammo_rarity==rainbow,"auto reload prefers rainbow rounds")
	check(float(state.weapon_stats().penetration)>=0.8,"equipped weapon reports rainbow penetration")
	var reopened := SurvivalState.new()
	reopened.deserialize(state.serialize())
	check(reopened.get_equipped("weapon").ammo_rarity==rainbow,"loaded grade survives save and reload")
	check(reopened.select_ammo(uid,0).begins_with("弹药选择") and reopened.count_ammo("ammo_556",rainbow)==10,"changing ammo returns the full rainbow stack")
	check(not ExpeditionState.shop_offers().has("ammo_556_r6"),"rainbow ammo has no retail offer")
	var denied := bank.buy_needed_ammo(state,[{"item_id":"ammo_556","rarity":6,"qty":10}])
	check(not denied.ok and bank.credits==400000,"direct purchase cannot create rainbow ammo")
	var red_purchase := bank.buy_needed_ammo(state,[{"item_id":"ammo_556","rarity":5,"qty":20}])
	check(red_purchase.ok and state.count_ammo("ammo_556",5)==20 and state.get_equipped("weapon").ammo_rarity==rainbow and int(state.get_equipped("weapon").ammo)==10,"red purchase leaves loaded rainbow ammo in its magazine")

	var rng := RandomNumberGenerator.new()
	var seen := {"ammo":0,"boss":0,"secure":0,"zombie":0}
	for index in range(5000):
		rng.seed=index*97+139
		if _has_rainbow_ammo(Raid.roll_loot([],"ammo","heaven","no_return",rng,5)):seen.ammo+=1
		if _has_rainbow_ammo(Raid.roll_loot([],"secure","heaven","no_return",rng,5)):seen.secure+=1
		if _has_rainbow_ammo(Raid.biological_loot("boss","heaven","no_return",rng,5)):seen.boss+=1
		if _has_rainbow_ammo(Raid.biological_loot("zombie","heaven","no_return",rng,5)):seen.zombie+=1
	check(seen.ammo>0 and seen.ammo<30 and seen.boss>0 and seen.boss<50,"rainbow ammo is a rare drop in ammo crates and boss bags")
	check(seen.secure==0 and seen.zombie==0,"ordinary foes and unrelated loot tables cannot drop rainbow ammo")

func _has_rainbow_ammo(entries: Array) -> bool:
	for item in entries:
		if item is Dictionary and item.get("rarity",0)==Catalog.RAINBOW_AMMO_TIER and Catalog.items().get(str(item.id),{}).get("kind","")=="ammo":
			return Raid.biological_item_allowed(item)
	return false
