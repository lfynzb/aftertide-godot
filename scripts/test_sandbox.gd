extends Node
## A disposable, password-gated simulation. No state here is ever serialized.
var game:Node
var active:bool=false
var authenticated:bool=false
var backup:Dictionary={}
var practice_entry:Dictionary={}
const Rooms:=preload("res://scripts/forge_rooms.gd")
const PASSWORD="aftertide-dev"
const Training=preload("res://scripts/tutorial.gd")
const RewardPhrases=preload("res://scripts/reward_codes.gd")
const ChallengeRules=preload("res://scripts/boss_challenge_rules.gd")
const OperatorProgression=preload("res://scripts/operator_progression.gd")
const CAR_CHIP_TARGET := 99
const ForgeChapters := preload("res://scripts/forge_chapters.gd")
const HarborBarter := preload("res://scripts/harbor_barter.gd")
const CORE_STOCK := 250
const GRADUATE_AMMO_STOCK := 600
const TEST_LIGHTSABER := "ep9_lightsaber"
const LIGHTSABER_VARIANTS := {"melee_reach":"距离版", "melee_impact":"伤害版"}
const SAMPLE_GEAR := {
	"backpack":"cargo_pack", "rig":"assault_rig", "helmet":"ballistic_helmet",
	"vest":"plate_carrier", "legs":"armored_legs",
	"weapon":"mosin", "secondary":GameCatalog.BEST_SNIPER_ID
}
const RED_MOUNTS := {
	"optic":"scope_8x", "grip":"servo_grip", "muzzle":"hybrid_suppressor",
	"stock":"adaptive_stock", "magazine":"drum_mag", "light":"spectral_light",
	"laser":"targeting_laser", "riser":"carbon_riser", "barrel":"match_barrel"
}
const SAMPLE_GEAR_AFFIXES := {
	"ranged":["damage","penetration","fire_rate","magazine","reload"],
	"melee":["melee_impact","melee_tempo","melee_coverage","melee_reach","melee_efficiency"],
	"storage":["hauler","compression","storage_rows","storage_columns","shield"],
	"armor":["armor","shield","shield_regen","damage_reduction","control_resistance"]
}
const EXTRA_CHIP_AFFIXES := ["health_cap","crit_chance","crit_damage","recovery","mobility","damage_reduction"]
# Stage I preserves physical crit and penetration for boss-focused weapons.
# At stage V neither stat benefits hits. These weapons already sit at their
# minimum shot interval once the attachments are installed.
const GRADUATE_GUNS := {
	"mosin":{
		"element":"dark", "stage":5,
		"chips":["plugin_capacity","plugin_damage","plugin_overclock","plugin_speed","plugin_range"],
		"affixes":{"damage":31,"fire_rate":6,"magazine":3},
		"attachments":{"optic":"thermal_scope","muzzle":"compensator","magazine":"quick_mag","riser":"offset_riser"},
	},
	"saiga12":{
		"element":"fire", "stage":1,
		"chips":["plugin_crit","plugin_crit_damage","plugin_penetration","plugin_reload","plugin_speed"],
		"affixes":{"pellet_spread":1,"reload":1,"penetration":20,"crit_chance":6,"crit_damage":12},
	},
	"barrett_m82":{
		"element":"frost", "stage":1,
		"chips":["plugin_crit","plugin_crit_damage","plugin_overclock","plugin_reload","plugin_speed"],
		"affixes":{"fire_rate":8,"penetration":20,"crit_chance":5,"crit_damage":7},
	},
	"scar_h":{
		"element":"thunder", "stage":5,
		"chips":["plugin_overclock","plugin_damage","plugin_reload","plugin_capacity","plugin_quiet"],
		"affixes":{"reload":1,"damage":39},
	},
	"m249":{
		"element":"dark", "stage":5,
		"chips":["plugin_overclock","plugin_damage","plugin_reload","plugin_capacity","plugin_quiet"],
		"affixes":{"reload":2,"damage":38},
	},
}
var FIELDS:Array=Training.SAVED_FIELDS+["paused","clock","attack_anim","hit_marker_timer","hit_marker_critical","hit_marker_kill","damage_feedback_timer","last_hit_direction","shield_feedback","interaction_hint","training_return_panel","raid_contract","raid_forge","forge_live","forge_room_states","forge_selected","raid_night"]
var _claimed_packages: Dictionary = {}

func authenticate(password:String)->bool:
	if active:return true
	authenticated=password==PASSWORD and not game.in_raid and not game.tutorial_active()
	return authenticated

func lock():
	if not active:authenticated=false

func start()->String:
	if not authenticated:return "请先输入测试密码。"
	if active:return "已经处于临时测试，所有进度都不会保存。"
	if game.in_raid or game.tutorial_active():return "请先结束行动或训练，再开启临时测试。"
	if game.session_started and not game.save_game(false):return "正式进度保存失败，已取消临时测试。请确认存档目录可写后重试。"
	backup={"state":game.state.serialize(),"expedition":game.expedition.serialize(),"operators":game.operators.serialize(),"zone":game.world.zone_id,"snapshot":game._snapshot_zone(),"enemies":game.zombies.duplicate(true),"rng_state":game.rng.state,"rng_seed":game.rng.seed,"panel":game.hud.panel_name,"base_tab":game.hud.base_ui.tab}
	for key in FIELDS:
		var value=game.get(key);backup[key]=value.duplicate(true) if value is Array or value is Dictionary else value
	_claimed_packages.clear()
	active=true
	game.game_mode="extraction";game.session_started=true;game.in_raid=false;game.world_seed=200020;game.zone_states={};game.kills=0;game.raid_number=0;game.raid_uid="";game.raid_report={};game.raid_tier="normal";game.raid_elapsed=0;game.raid_start_kills=0;game.extraction_points=[];game.extraction_target_id="";game.raid_entry_fee=0;game.raid_entry_value=0;game.raid_entry_value_known=true;game.raid_relay_active=false;game.extracting=false;game.extraction_progress=0;game.hazard_timer=0
	game.raid_depth=0
	game.raid_insurance={}
	game.state.reset();game.state.set_progression_mode("extraction");game.expedition.reset(game.state)
	for map_id: String in RaidCatalog.maps():
		game.expedition.no_return_map_ranks[map_id]=RaidCatalog.MAX_NO_RETURN_DEPTH
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.expedition.warehouse.clear();game.expedition.credits=200000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	var growth: Dictionary = game.state.skill_definitions()
	for branch in growth:game.state.skills[branch]=int(growth[branch].max)
	game.state.level=SurvivalState.growth_limit();game.state.xp=0;game.state.skill_points=0
	var talents := {}
	var awakenings := {}
	for id: String in OperatorProgression.TREES:
		talents[id]={"skill":3,"stats":[0,1,2,3]}
		awakenings[id]=true
	game.operators.deserialize({"talents":talents,"awakenings":awakenings})
	game.operators.apply_talent_stats()
	game.state.secure_case_level=4
	game.expedition.forge_locks=5
	_grant_catalog_items()
	_grant_loadout()
	_grant_all_skins()
	game.state.health=game.state.max_health();game.state.stamina=game.state.max_stamina();game.state.shield=game.state.max_shield()
	game._switch_raid_world("base",true);game.cooldown=0;game.reload_timer=0;game.autosave_timer=0;game.focus_paused=false
	game.open_base_panel("home")
	return "临时测试已开启。主武器已装好满配莫辛步枪和彩色 7.62 毫米弹。五区任务可跳章，仓库备有五阶神铸专武、全套防具及可选强化弹。每件神铸样装带一层本系共鸣，穿三件、五件可分别测试两档元素增伤。保险箱从 5×5 开始，已备五枚深舱锁芯。"

func start_forge_room(zone:String,chapter:int)->String:
	if not active or not game.uses_shelter_menu() or game.coop.active() or not practice_entry.is_empty():
		return "请先回到体验服大厅。"
	var room:=Rooms.room_id(zone,chapter)
	if room.is_empty():return "请选择有效的地图和任务首领。"
	practice_entry=game._insurance_checkpoint()
	# Keep the live sandbox ledger intact, including its extra lock cores and test inventory.
	practice_entry.original_expedition=game.expedition
	game.expedition=ExpeditionState.new()
	game.expedition.deserialize(practice_entry.expedition)
	practice_entry.kills=game.kills
	practice_entry.rng_state=game.rng.state
	game.raid_tier="no_return"
	game.raid_depth=chapter
	game.raid_night=false
	game.raid_elapsed=0.0
	game.raid_five_minutes_warned=false
	game.raid_number+=1
	game.raid_start_kills=game.kills
	game.world_seed=42+game.raid_number*97
	game.raid_uid="sandbox_"+room
	game.raid_insurance={}
	game.raid_contract={}
	game.raid_forge={}
	game.forge_live=true
	game.forge_room_states={}
	game.forge_selected={}
	game.extracting=false
	game.extraction_progress=0.0
	game.in_raid=true
	game.operators.reset_combat()
	game._switch_raid_world(zone,true,room)
	if game.world.forge_room!=room or game._forge_room_boss(room).is_empty():
		finish_forge_room()
		return "首领房加载失败，已恢复本次测试配装。"
	var exit_id:=room+"_return"
	game.world.get_object(exit_id).name="返回首领测试入口"
	for location:Dictionary in game.world.locations:
		if location.id==exit_id:location.name="返回首领测试入口"
	game.cooldown=0.0
	game._refresh_extraction_points()
	game._finish_raid_input_transition()
	return ""

func finish_forge_room()->void:
	if practice_entry.is_empty():return
	var snapshot:=practice_entry
	practice_entry={}
	game.cancel_medicine()
	var organize:bool=snapshot.state.auto_organize
	snapshot.state.auto_organize=false
	game._restore_insurance_checkpoint(snapshot,snapshot.original_expedition)
	game.state.auto_organize=organize
	game.kills=snapshot.kills
	game.rng.state=snapshot.rng_state
	game.cooldown=0.0
	game.reload_timer=0.0
	game.reload_uid=""
	game.moving=false
	game.sprinting=false
	game.hud.close_panels()
	game.open_base_panel("test_forge_rooms")

func sample_item_name(item: Dictionary, name: String) -> String:
	if not active or item.get("id")!=TEST_LIGHTSABER:
		return name
	var variant := str(item.get("test_saber_variant", ""))
	return "%s · %s" % [name, variant] if LIGHTSABER_VARIANTS.values().has(variant) else name

func package_codes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for code: String in RewardPhrases.TEST_PACKAGES:
		var row: Dictionary = RewardPhrases.TEST_PACKAGES[code].duplicate()
		row.code = code
		row.used = _claimed_packages.has(code)
		result.append(row)
	return result

func redeem_package(code: String) -> Dictionary:
	if not active:return {"ok":false,"message":"请先开启临时测试，再兑换测试包。"}
	var package: Dictionary = RewardPhrases.TEST_PACKAGES.get(code,{})
	if package.is_empty():return {"ok":false,"message":"测试兑换码无效。"}
	if _claimed_packages.has(code):return {"ok":false,"message":"此测试包已在本次临时测试领取。"}
	var kind: String = package.kind
	var message := _grant_test_cars() if kind=="test_cars" else _grant_test_melee()
	_claimed_packages[code] = true
	game.expedition.revision += 1
	return {"ok":true,"kind":kind,"message":message}

func _grant_test_cars() -> String:
	var state: SurvivalState = game.state
	var bank: ExpeditionState = game.expedition
	var held := {}
	for item: Dictionary in bank.warehouse+state.inventory:
		held[item.id] = true
	var cars := 0
	var added := 0
	for id: String in state.catalog:
		var data: Dictionary = state.catalog[id]
		if not data.get("car_model",false):continue
		cars += 1
		if not held.has(id):
			bank.warehouse.append(state._entry(id,1,int(data.rarity)))
			added += 1
		if not bank.has_collected_car(id):
			bank.collection_log[id] = {"count":1,"first_raid":1,"tier":"normal"}
		if not bank.collection_discoveries.has(id):
			bank.record_collection_discovery(id,1,1,"normal")
	for id in ["car_upgrade_gold","car_upgrade_red"]:
		var data: Dictionary = state.catalog[id]
		var missing := CAR_CHIP_TARGET-bank.material_count(state,id)
		while missing>0:
			var amount := mini(missing,int(data.stack_max))
			bank.warehouse.append(state._entry(id,amount,int(data.rarity)))
			missing -= amount
	return "已领取全车辆测试包。图鉴已登记 %d 款，仓库补发 %d 款。两类车辆强化芯片各至少 %d 枚。"%[cars,added,CAR_CHIP_TARGET]

func _grant_test_melee() -> String:
	var state: SurvivalState = game.state
	var bank: ExpeditionState = game.expedition
	var reward_level := ChallengeRules.WEAPON_REWARD_LEVEL
	var reward_quality := GameCatalog.quality_for_level(reward_level)
	var held := {}
	for item: Dictionary in bank.warehouse+state.inventory:
		var id: String = item.id
		var data: Dictionary = state.catalog.get(id,{})
		if data.get("kind","")!="melee":continue
		if data.get("challenge_exclusive",false) and GameCatalog.progression_level(item)!=reward_level:continue
		held[id] = true
	var weapons := 0
	var relics := 0
	var added := 0
	for id: String in state.catalog:
		var data: Dictionary = state.catalog[id]
		if data.kind!="melee":continue
		weapons += 1
		var exclusive := bool(data.get("challenge_exclusive",false))
		if exclusive:
			relics += 1
		if held.has(id):continue
		var item := state._entry(id,1,reward_quality) if exclusive else _sample_gear(id,6)
		if exclusive:
			item.upgrade = reward_level
			item.favorite = true
			GameCatalog.normalize_enhancement(item)
		bank.warehouse.append(item)
		added += 1
	return "已领取全近战测试包。现有 %d 种近战，仓库补发 %d 把，含 %d 种首领专属 +%d。"%[weapons,added,relics,reward_level]

func _grant_catalog_items() -> void:
	var graduate_ammunition := {}
	for id: String in GRADUATE_GUNS:
		graduate_ammunition[game.state.catalog[id].ammo_type]=true
	var item_ids: Array = game.state.catalog.keys()
	item_ids.sort()
	for id: String in item_ids:
		# Retired event objects and old-save receipts are not active item types.
		if id=="legacy_manifest" or id in GameCatalog.RETIRED_COLLECTIBLES:continue
		var item: Dictionary = game.state.catalog[id]
		if id=="protection_card":
			_stock_warehouse(id,99999,5,int(item.stack_max))
			continue
		if item.get("element_core",false):
			_stock_warehouse(id,CORE_STOCK,6,int(item.stack_max))
			continue
		if item.kind=="ammo" and item.get("forge_part","")=="ammo":
			var zone: String = item.forge_region
			_stock_warehouse(id, max(600,int(ForgeChapters.REGIONS[zone].batch)*12),6,int(item.stack_max))
			continue
		if item.get("forge_part","")=="blank":
			continue
		if item.kind=="ammo":
			for quality in range(GameCatalog.RAINBOW_AMMO_TIER+1):
				var count := GRADUATE_AMMO_STOCK if quality==GameCatalog.RAINBOW_AMMO_TIER and graduate_ammunition.has(id) else int(item.stack_max)
				_stock_warehouse(id,count,quality,int(item.stack_max))
			continue
		if id==TEST_LIGHTSABER:
			for affix: String in LIGHTSABER_VARIANTS:
				var saber := _sample_gear(id,6,{"element":"thunder","stage":5,"affixes":{affix:40}})
				saber.test_saber_variant = LIGHTSABER_VARIANTS[affix]
				game.expedition.warehouse.append(saber)
			continue
		if GameCatalog.enhancement_eligible({"id":id}):
			if id in [SAMPLE_GEAR.weapon,SAMPLE_GEAR.secondary]:continue
			var specimen := _sample_gear(id,6)
			if item.get("forge_part","") in ["gun","melee"]:
				specimen.element=ForgeChapters.REGIONS[item.forge_region].element
				specimen.element_stage=5
			if item.get("forge_part","") in GameCatalog.ForgeGear.SET_PARTS:
				var element: String = GameCatalog.ForgeGear.REGIONS[item.forge_region].element
				specimen.affixes[-1]={"id":"resonance_"+element,"rarity":6,"value":1.0}
			game.expedition.warehouse.append(specimen)
			continue
		if item.kind=="plugin":
			game.expedition.warehouse.append(_sample_chip(id,6))
			continue
		if item.kind=="collectible":
			var zone:String=item.get("zone","")
			if id in HarborBarter.COMMON_TREASURES:
				_stock_warehouse(id,4,int(item.rarity),int(item.stack_max))
				continue
			if zone in ForgeChapters.ZONES and HarborBarter.batches_for(ForgeChapters.item_id(zone,"ammo"),{"id":id,"rarity":item.rarity},game.state.catalog)>0:
				_stock_warehouse(id,2,int(item.rarity),int(item.stack_max))
				continue
		var quantity := 15 if id=="awaken_stone" else 14 if item.kind=="talent_material" else int(item.stack_max)
		game.expedition.warehouse.append(game.state._entry(id,quantity,int(item.get("rarity",0))))
		if item.get("car_model",false):
			game.expedition.collection_log[id]={"count":1,"first_raid":1,"tier":"normal"}

func _stock_warehouse(id: String, count: int, quality: int, stack_limit: int) -> void:
	while count>0:
		var amount := mini(count,stack_limit)
		game.expedition.warehouse.append(game.state._entry(id,amount,quality))
		count-=amount

func _grant_all_skins():
	var skins=game.expedition.skins
	for series in SkinCollection.series_defs():
		var definition:Dictionary=SkinCollection.series_defs()[series];var hidden_uid:String=""
		for variant in definition.variants:
			var instance:Dictionary=skins._new_instance(series,variant,0.025,"sandbox")
			if bool(instance.hidden):hidden_uid=str(instance.uid)
		skins.selected[series]=hidden_uid
		for item: Dictionary in game.expedition.warehouse:
			if item.id==definition.weapon_id and int(item.rarity)==6:
				game.expedition.apply_skin(game.state,str(item.uid),hidden_uid)
				break
		for slot in ["weapon","secondary"]:
			var equipped: Dictionary = game.state.get_equipped(slot)
			if equipped.get("id","")==definition.weapon_id:
				game.expedition.apply_skin(game.state,str(equipped.uid),hidden_uid)

func _best_affix(id:String,quality:int=6)->Dictionary:
	var definition:Dictionary=GameCatalog.affixes()[id]
	var value:float=snappedf(float(definition.max)*float(GameCatalog.AFFIX_QUALITY_SCALES[quality]),0.001)
	if str(definition.stat) in ["grid_rows_add","grid_columns_add"]:value=float(maxi(1,roundi(value)))
	return {"id":id,"rarity":quality,"value":value}

func _strongest_affixes(available: Array, preferred: Array, count: int, quality: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var used := {}
	for id: String in preferred+available:
		if not id in available or used.has(id):continue
		entries.append(_best_affix(id,quality))
		used[id]=true
		if entries.size()==count:break
	return entries

func _sample_chip(id: String,quality: int,rolls: Array[Dictionary] = []) -> Dictionary:
	var chip: Dictionary = game.state._entry(id,1,quality)
	if rolls.is_empty():
		var group := GameCatalog.plugin_group(chip)
		var preferred: Array = SAMPLE_GEAR_AFFIXES[group]+EXTRA_CHIP_AFFIXES
		rolls=_strongest_affixes(GameCatalog.plugin_affix_pool(chip),preferred,GameCatalog.plugin_slots(chip),quality)
	chip.plugin_affixes=rolls
	GameCatalog.normalize_plugin(chip)
	return chip

func _sample_gear(id: String,quality: int,preset: Dictionary = {}) -> Dictionary:
	var item: Dictionary = game.state._entry(id,1,quality)
	item.upgrade=100 if quality==6 else 50
	item.rarity=quality
	var group := GameCatalog.equipment_group(item)
	var preferred: Array = SAMPLE_GEAR_AFFIXES[group]
	if id==GameCatalog.BEST_SNIPER_ID:
		preferred=["penetration","damage","crit_damage","reload","range"]
	var graduate: Dictionary = preset if not preset.is_empty() else GRADUATE_GUNS.get(id,{}) if quality==6 else {}
	var rolls: Array[Dictionary] = []
	var affix_count := GameCatalog.affix_limit(item)
	if graduate.is_empty():
		item.affixes=_strongest_affixes(GameCatalog.affix_pool(item),preferred,affix_count,quality)
	else:
		for affix: String in graduate.affixes:
			for _roll in range(int(graduate.affixes[affix])):
				rolls.append(_best_affix(affix,quality))
		item.affixes=rolls.slice(0,affix_count)
		item.element=graduate.element
		item.element_stage=graduate.stage
		item.favorite=true
	if group=="ranged":
		var parts := GameCatalog.PRISM_ATTACHMENTS if quality==6 else RED_MOUNTS
		var overrides: Dictionary = graduate.get("attachments",{})
		for slot: String in parts:
			var part: String = overrides.get(slot,parts[slot])
			if not GameCatalog.compatible_attachment(item,part):continue
			item.attachments[slot]=part
			item.attachment_rarities[slot]=GameCatalog.attachment_rarity(part)
	_fill_chips(item,group,quality,graduate.get("chips",[]),rolls)
	GameCatalog.normalize_enhancement(item)
	if group=="ranged":
		item.ammo_rarity=quality
		item.preferred_ammo_rarity=-1
		item.ammo=int(GameCatalog.weapon_stats(item).magazine)
		if GameCatalog.ForgeGear.uses_internal_magazine(game.state.catalog[id]):item.forge_internal_ammo=true
	return item

func _grant_loadout():
	for slot: String in SAMPLE_GEAR:
		var id: String = SAMPLE_GEAR[slot]
		var item := _sample_gear(id,6)
		game.state.inventory.append(item);game.state.equipped[slot]=item.uid
		var reserve_id := GameCatalog.BEST_RIFLE_ID if slot == "weapon" else id
		game.expedition.warehouse.append(_sample_gear(reserve_id,5))
	game.state.auto_sort()
	for slot in ["weapon","secondary"]:
		var item:Dictionary=game.state.get_equipped(slot);var ammo:String=game.state.catalog[item.id].ammo_type
		game.state.add_item(ammo,240 if slot=="weapon" else 60,6)
	game.state.add_item("medkit",8,6)
	game.state.add_item("phoenix_stim",3,6)
	game.state.add_item("awaken_stone",1,6)
	game.state.add_item("meme_dolphin_lulu",1,6)
	game.state.auto_sort()

func _fill_chips(item: Dictionary, group: String, quality: int, graduate_cores: Array, rolls: Array[Dictionary]) -> void:
	var pool:Array=[]
	for id in game.state.catalog:
		if game.state.catalog[id].get("kind","")=="plugin" and GameCatalog.plugin_group({"id":id})==group:pool.append(id)
	pool.sort()
	if group=="ranged":pool=["plugin_overclock","plugin_damage","plugin_speed","plugin_crit_damage","plugin_penetration"]
	if not graduate_cores.is_empty():pool=graduate_cores
	var capacity: int = game.state.plugin_capacity(item)
	var cursor := GameCatalog.affix_limit(item)
	var chip_roll_count := GameCatalog.plugin_slots({"rarity":quality})
	for id: String in pool.slice(0,capacity):
		var chip := _sample_chip(id,quality,rolls.slice(cursor,cursor+chip_roll_count))
		item.plugins.append(id);item.plugin_instances.append(chip);item.plugin_rarities[id]=quality
		cursor+=chip_roll_count

func finish():
	if not active:authenticated=false;return
	practice_entry={}
	game.cancel_medicine()
	game.hud.close_panels()
	var original:Dictionary=backup.state.duplicate(true);original.auto_organize=false
	game.operators.deserialize(backup.operators)
	game.operators.apply_talent_stats()
	game.state.deserialize(original,str(backup.game_mode));game.state.auto_organize=bool(backup.state.get("auto_organize",true))
	game.expedition.deserialize(backup.expedition)
	for key in FIELDS:game.set(key,backup[key])
	game.world.raid_tier=game.raid_tier;game.world.raid_depth=int(game.raid_depth) if game.in_raid else 0
	game.world.structures.clear();game.world.generate_zone(str(backup.zone),game.world_seed)
	game._restore_zone(backup.snapshot);game.zombies=backup.enemies.duplicate(true);game.world.sync_boss_markers(game.zombies)
	game.effects=backup.effects.duplicate(true);game.projectiles=backup.projectiles.duplicate(true);game.rng.seed=int(backup.rng_seed);game.rng.state=int(backup.rng_state)
	game._build_navigation();game._update_zone_lighting();game.world.set_player_position(game.player_pos);game._snap_field_camera(game.player_pos)
	game.hud.base_ui.tab=str(backup.base_tab)
	active=false;authenticated=false;backup.clear();_claimed_packages.clear()
	game.hud.toggle_panel("intro");game.focus_input_grace=0.2
	game.hud.notify("临时测试已结束，测试数据已丢弃，正式进度原样恢复。")
