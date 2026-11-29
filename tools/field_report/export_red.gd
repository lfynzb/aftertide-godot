extends SceneTree

const R := preload("res://scripts/raid_catalog.gd")
const C := preload("res://scripts/catalog.gd")
const Crates := preload("res://scripts/container_relics.gd")
const Cars := preload("res://scripts/car_collectibles.gd")
const Growth := preload("res://scripts/operator_progression.gd")
const Challenge := preload("res://scripts/boss_challenge_rules.gd")

func _initialize() -> void:
	var rows: Array = []
	for map: String in R.maps():
		for tier: String in R.available_tiers(map):
			for rank: int in range(R.MAX_NO_RETURN_DEPTH+1) if tier=="no_return" else [0]:
				rows.append(row_for(map,tier,rank))
	var challenges: Array = []
	for boss: String in Challenge.ROSTER:
		var map: String = Challenge.ROSTER[boss]
		for index: int in Challenge.DIFFICULTIES.size():
			var reward: String = Challenge.reward_item(boss,index)
			var weapon: String = Challenge.weapon_reward_item(boss,index)
			challenges.append({"map_id":map,"boss_id":boss,"boss":R.boss_profile(boss).name,
				"difficulty":Challenge.DIFFICULTIES[index],"probability":1.0,
				"reward":C.items()[reward].name,"count":Challenge.reward_count(index),
				"weapon":str(C.items().get(weapon,{}).get("name",""))})
	var args:=OS.get_cmdline_user_args()
	var output_dir:=str(args[0]) if not args.is_empty() else OS.get_temp_dir()
	DirAccess.make_dir_recursive_absolute(output_dir)
	var output := FileAccess.open(output_dir.path_join("red.json"),FileAccess.WRITE)
	if output==null:
		push_error("Could not write red loot report: "+output_dir)
		quit(1)
		return
	output.store_string(JSON.stringify({"rows":rows,"challenge_first_clear":challenges},"\t")+"\n")
	output.close()
	print("RED025 ",rows.size()," rows; ",challenges.size()," challenge rewards")
	quit()

func miss(rate: float, count: int) -> float:
	return pow(1.0-rate,count)

func row_for(map: String,tier: String,rank: int) -> Dictionary:
	var route: Vector4i = R.RARE_LOOT_ROUTE_COUNTS[map]
	var ordinary: int = Crates.ORDINARY_COUNTS[map]
	var region_n := R.limited_red_collectible_pool(map).size()
	var common_n: int = C.COMMON_RED_COLLECTIBLES.size()
	var limited_safe := R.red_collectible_chance(map,tier,rank,"secure")
	var limited_sign := R.red_collectible_chance(map,tier,rank,"signature")
	var limited_boss := R.red_collectible_chance(map,tier,rank,"boss")
	var final_guarantee := map in ["hell","heaven"] and tier=="no_return"
	var common_safe: Dictionary = R.common_red_collectible_rule(map,tier,rank,"secure")
	var common_sign: Dictionary = R.common_red_collectible_rule(map,tier,rank,"signature")
	var common_boss: Dictionary = R.common_red_collectible_rule(map,tier,rank,"boss")
	var common_ordinary := R.container_relic_rates(map,tier,rank).x
	var final_red := R.final_boss_red_pool_rates(map,tier,rank)
	var regular_boss_count := route.w-int(final_guarantee)
	var limited_miss := miss(limited_safe,route.x)*miss(limited_sign,route.y)*miss(limited_boss,regular_boss_count)
	var common_miss := miss(common_safe.chance,route.x)*miss(common_sign.chance,route.y)*miss(common_boss.chance,regular_boss_count)*miss(common_ordinary,ordinary)
	var all_red_miss := 0.0 if final_guarantee else limited_miss*common_miss
	if final_guarantee:
		limited_miss*=1.0-final_red.x
		common_miss*=1.0-final_red.y
	var material_rates := R.attribute_material_drop_rates(map,tier,rank)
	var material_id: String = Growth.STAT_MATERIALS[Growth.MAP_OPERATORS[map]]
	var attribute_miss := miss(material_rates.x,route.x)*miss(material_rates.y,route.y)*miss(material_rates.z,route.w)

	var ordinary_protection := R.boss_protection_quantities(map,tier,"",rank)
	var final_protection := R.boss_protection_quantities(map,tier,"michael" if map=="heaven" else "satan",rank)
	var insurance_core := R.secure_case_core_drop_rate(map,tier,rank)
	var red_chip_bonus := R.red_item_bonus(tier,rank)
	var red_chip_base := float(R.field_container_quality_weights(tier,rank)[5])*R.RED_CHIP_RETENTION*R.loot_retention(map)
	var red_chip_boss_each := R.loot_retention(map)*minf(1.0,R.RED_CHIP_RETENTION+red_chip_bonus/R.loot_retention(map)) if tier in ["black","despair","no_return"] else 0.0
	var chip_drop := float({"normal":0.12,"confidential":0.20,"black":0.28,"despair":0.36,"no_return":0.44}[tier])
	var car_safe := Cars.drop_chances(tier,"secure",rank)
	var car_sign := Cars.drop_chances(tier,"signature",rank)
	var car_boss := Cars.drop_chances(tier,"boss",rank)
	var night_red := .025+.008*rank
	var ordinary_rounds := R.RARE_SUPPLY_ROUTE_COUNTS[map] as Vector3i
	return {
		"map_id":map,"map_name":R.maps()[map].name,"tier_id":tier,"tier_name":R.tier_profile(tier).name,"depth":rank,
		"counts":{"safe":route.x,"signature":route.y,"boss":route.w,"ordinary":ordinary,"chip":route.z,"ammo":ordinary_rounds.x,"weapon":ordinary_rounds.y},
		"limited_red":{"safe":limited_safe,"signature":limited_sign,"boss":limited_boss,"final_boss":final_red.x if final_guarantee else null,
			"clear":1.0-limited_miss,"distinct":region_n,
			"one_safe":limited_safe/region_n,"one_signature":limited_sign/region_n,"one_boss":limited_boss/region_n},
		"common_red":{"safe":common_safe.chance,"signature":common_sign.chance,"boss":common_boss.chance,"final_boss":final_red.y if final_guarantee else null,
			"ordinary":common_ordinary,"clear":1.0-common_miss,"picked_each":common_safe.distinct_items,"distinct":common_n,
			"one_standard_safe":float(common_safe.chance)*int(common_safe.distinct_items)/common_n,
			"one_standard_signature":float(common_sign.chance)*int(common_sign.distinct_items)/common_n,
			"one_standard_boss":float(common_boss.chance)*int(common_boss.distinct_items)/common_n,
			"one_ordinary_model":common_ordinary*Crates.MODEL_RED_SHARE,"either_ordinary_shared":common_ordinary*Crates.SHARED_RED_SHARE,
			"one_ordinary_shared":common_ordinary*Crates.SHARED_RED_SHARE/Crates.SHARED_RED_IDS.size(),
			"one_ordinary_common":common_ordinary*(1.0-Crates.MODEL_RED_SHARE-Crates.SHARED_RED_SHARE)/Crates.COMMON_RED_IDS.size()},
		"all_red_non_car":{"clear_day":1.0-all_red_miss},
		"attribute":{"safe":material_rates.x,"signature":material_rates.y,"boss":material_rates.z,"clear":1.0-attribute_miss,
			"mean":material_rates.x*route.x+material_rates.y*route.y+material_rates.z*route.w,"material":C.items()[material_id].name},
		"protection":{"bonus_probability":R.red_collectible_chance(map,tier,rank),"ordinary_min":ordinary_protection.x,"ordinary_bonus_min":ordinary_protection.y,"ordinary_bonus_max":ordinary_protection.z,
			"final_min":final_protection.x,"final_bonus_min":final_protection.y,"final_bonus_max":final_protection.z},
		"safe_core":{"boss":insurance_core,"clear":1.0-miss(insurance_core,route.w)},
		"red_chip":{"chip_crate":red_chip_base+red_chip_bonus,"basic_infected":(red_chip_base+red_chip_bonus)*chip_drop,
			"special_infected":(red_chip_base+red_chip_bonus)*(chip_drop+.12),"each_boss_base_chip":red_chip_boss_each,"boss_any_base_red_chip":1.0-miss(red_chip_boss_each,2)},
		"rare_medicine":{"medical":R.rare_medicine_drop_rates("medical",map,tier,rank),"safe":R.rare_medicine_drop_rates("secure",map,tier,rank),
			"signature":R.rare_medicine_drop_rates("signature",map,tier,rank)},
		"car":{"gold_safe":car_safe.x,"gold_signature":car_sign.x,"gold_boss":car_boss.x,
			"gold_clear":1.0-miss(car_safe.x,route.x)*miss(car_sign.x,route.y)*miss(car_boss.x,route.w),
			"red_safe":car_safe.y,"red_signature":car_sign.y,"red_boss":car_boss.y,
			"red_clear":1.0-miss(car_safe.y,route.x)*miss(car_sign.y,route.y)*miss(car_boss.y,route.w)},
		"night_red":{"ordinary":night_red*.12,"safe":night_red*.37,"signature":night_red*.48,"boss":night_red*.72,"night_enemy":night_red*.2,
			"map_specific_share":.45,"any_clear_named_sources":1.0-miss(night_red*.37,route.x)*miss(night_red*.48,route.y)*miss(night_red*.72,route.w)},
		"depth_trophy":{"red":.0135+.0015*(rank-1) if rank>0 else 0.0,"prism":.00045+.00010*(rank-1) if rank>0 else 0.0},
	}
