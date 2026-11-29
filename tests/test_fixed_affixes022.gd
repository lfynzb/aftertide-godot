extends SceneTree

const C = preload("res://scripts/catalog.gd")
const Status = preload("res://scripts/raid_player_status.gd")
const Progression = preload("res://scripts/operator_progression.gd")
const Elemental = preload("res://scripts/elemental.gd")
var game
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failures.append(label)
		push_error(label)

func check_delta(actual: float, expected: float, label: String) -> void:
	check(is_equal_approx(actual,expected),"%s (%s; expected %s)" % [label,actual,expected])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_temp_dir().path_join("fixed-affixes-022-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"固定词条验收").is_empty(),"Isolated profile")
	check_weapon_rolls()
	await check_armour_and_workshop()
	check_sandbox()
	print("FIXED_AFFIXES_022 ",JSON.stringify({"checks":checks,"errors":failures}))
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	quit(int(not failures.is_empty()))

func check_weapon_rolls() -> void:
	var damage := {"id":"damage","rarity":6,"value":.494}
	for model in ["glock17","barrett_m82"]:
		var base := {"id":model,"upgrade":0,"affixes":[]}
		var rolled := base.merged({"affixes":[damage,damage]},true)
		check_delta(C.weapon_stats(rolled).damage-C.weapon_stats(base).damage,25.68,"Two fixed damage rolls on "+model)
		check(C.affix_label(damage,.5).contains("+12.84 点"),"Damage tooltips use the applied points")
	var m4 := {"id":"m4a1","upgrade":0,"affixes":[{"id":"reload","rarity":6,"value":.35},{"id":"magazine","rarity":6,"value":.52},{"id":"range","rarity":6,"value":.47}]}
	var original := C.weapon_stats({"id":"m4a1","upgrade":0})
	var tuned := C.weapon_stats(m4)
	check_delta(tuned.reload-original.reload,-.42,"Reload removes seconds")
	check_delta(tuned.magazine-original.magazine,11.0,"Magazine adds rounds")
	check_delta(tuned.range-original.range,39.95,"Rifle range is added after the class adjustment")
	var chip := {"id":"plugin_damage","rarity":6,"plugin_affixes":[damage,damage,damage,damage,damage,damage,damage]}
	var mounted := {"id":"m4a1","upgrade":100,"plugins":["plugin_damage"],"plugin_instances":[chip]}
	var old_roll := C.weapon_stats(mounted)
	chip.plugin_affixes=chip.plugin_affixes.map(func(_row):return {"id":"range","rarity":6,"value":.47})
	check_delta(old_roll.damage-C.weapon_stats(mounted).damage,12.84*7.0,"Mounted repeated rolls sum after base and level modifiers")
	for id: String in C.affixes():
		var label := C.affix_label({"id":id,"rarity":5,"value":float(C.affixes()[id].min)},1.0)
		check(not label.contains("%") and label.ends_with(C.affix_unit(id)),"No percentage in affix label "+id)

func check_armour_and_workshop() -> void:
	var state: SurvivalState = game.state
	var armor := state._entry("plate_carrier",1,0)
	armor.upgrade=100
	armor.affixes=[
		{"id":"resistance","rarity":5,"value":.076},
		{"id":"resurgence","rarity":5,"value":4.75},
		{"id":"damage_reduction","rarity":6,"value":.088},
		{"id":"control_resistance","rarity":6,"value":.153},
		{"id":"health_cap","rarity":6,"value":131.6},
	]
	armor.affix_locks=[0,1]
	check(state.receive_and_equip(armor,"vest").ok,"Load legacy duplicate labels into the equipped vest")
	var worn := state.get_equipped("vest")
	var plain := worn.merged({"affixes":[]},true)
	check_delta(C.armor_points(worn)-C.armor_points(plain),57.0,"Legacy armor alias gains the current armor-point strength")
	check_delta(state.damage_after_flat_guard(100),90.32,"Protection rolls subtract hit points")
	check_delta(state.damage_after_flat_guard(10),6.5,"Flat protection preserves small-hit damage")
	var statuses := Status.new()
	statuses.apply_stun(state.control_resistance(),.88)
	check_delta(statuses.stun_remaining,.71,"Control resistance removes fixed seconds")
	check(C.affix_label(worn.affixes[1]).contains("护盾恢复 +4.75 点/秒"),"Old shield alias formats as the canonical attribute")

	game.open_base_panel("workshop")
	game.hud.base_ui.workshop_page="equipment"
	game.hud.base_ui.workshop_uid=worn.uid
	game.hud._dirty=true
	for frame in range(4):
		game.hud.refresh(.2)
		await process_frame
	game.hud.base_ui._open_auto_affix(worn.uid,-1)
	await process_frame
	var picker := game.hud.modal.find_child("AutoAffixTarget_2",true,false) as OptionButton
	check(is_instance_valid(picker),"Automatic reroll dropdown opens in actual workshop")
	if is_instance_valid(picker):
		var labels: PackedStringArray=[]
		for index in picker.item_count:
			labels.append(picker.get_item_text(index))
		check(labels.count("护甲")==1 and labels.count("护盾恢复")==1,"Screenshot's duplicate dropdown choices are gone")
		check(picker.item_count==C.affix_pool(worn).size()+1,"One row for each available target")
	var current := worn.duplicate(true)
	var target := {"id":"armor","rarity":5}
	check(game.start_auto_affix(worn.uid,-1,{0:target}).is_empty(),"Canonical target accepts the same locked legacy affix")
	check(game.auto_affix_status(worn.uid,-1).get("status")=="complete" and worn.affixes[0]==current.affixes[0] and 0 in worn.affix_locks,"Matching a legacy alias preserves its existing roll and lock")

func check_sandbox() -> void:
	game.hud.close_panels()
	var original: Dictionary = game.operators.serialize()
	var formal_weapon: Dictionary = game.state.get_equipped("weapon").duplicate(true)
	var formal_warehouse: Array = game.expedition.warehouse.duplicate(true)
	var test = game.test_lab
	check(game.authenticate_test_access(test.PASSWORD),"Open authorized test mode")
	game.open_test_sandbox()
	check(game.test_sandbox_active(),"Temporary loadout is active")
	var formal_hash := FileAccess.get_sha256(game.save_path)
	var state: SurvivalState = game.state
	check(state.level==120 and state.secure_grid_size()==Vector2i(5,5),"Maximum character growth and safe capacity")
	for id: String in Progression.TREES:
		check(game.operators.awakenings.get(id,false) and game.operators.talents[id].stats.size()==4 and game.operators.talents[id].skill==3,"All growth nodes and awakening for "+id)
	var primary := state.get_equipped("weapon")
	var secondary := state.get_equipped("secondary")
	check(primary.id=="mosin" and Elemental.stage(primary)>0 and test.GRADUATE_GUNS.has("mosin"),"Mosin graduate is ready in the primary slot")
	check(secondary.id=="barrett_m82" and secondary.element=="frost" and primary.ammo_rarity==6 and secondary.ammo_rarity==6,"Both snipers start loaded with rainbow rounds")
	check(state.count_ammo("ammo_762",6)>0,"Mosin has carried rainbow reloads")
	check(not game.expedition.warehouse.any(func(item):return item.id=="mosin"),"Only the equipped Mosin is granted")
	check(game.expedition.warehouse.any(func(item):return item.id=="scar_h" and item.rarity==6 and item.upgrade==100),"Previous graduate assault rifle remains available from storage")
	for slot in state.equipped:
		var item := state.get_equipped(slot)
		check(C.progression_level(item)==100 and C.installed_plugins(item).size()==5,"Full rainbow gear and chip slots for "+str(slot))
		var comparison_id: String = C.BEST_RIFLE_ID if slot=="weapon" else item.id
		var red: Array = game.expedition.warehouse.filter(func(entry):return entry.id==comparison_id and entry.rarity==5)
		check(not red.is_empty(),"Existing red comparison gear for "+str(slot))
	check_graduate_guns(test, state)
	check_graduate_sabers(test)
	game.exit_test_sandbox()
	check(game.operators.serialize()==original,"Leaving temporary mode restores the real character")
	check(game.state.get_equipped("weapon")==formal_weapon and game.expedition.warehouse==formal_warehouse and FileAccess.get_sha256(game.save_path)==formal_hash,"Temporary guns and ammo stay out of the formal journey")

func check_graduate_guns(test: Node, state: SurvivalState) -> void:
	var items: Array = game.expedition.warehouse + state.inventory
	for id: String in Elemental.CORES:
		var stock := 0
		for item: Dictionary in items:
			if item.id==id and C.quality_tier(item)==Elemental.CORE_RARITY:
				check(item.qty<=state.catalog[id].stack_max,"Elemental core stack stays within its limit")
				stock+=int(item.qty)
		check(stock==250,"Test warehouse has 250 "+id)
	for id: String in test.GRADUATE_GUNS:
		var preset: Dictionary = test.GRADUATE_GUNS[id]
		var guns := items.filter(func(item):return item.id==id and C.quality_tier(item)==6)
		check(guns.size()==1,"One test graduate for "+id)
		if guns.size()!=1:continue
		var weapon: Dictionary = guns.front()
		var all_rolls: Array = weapon.affixes.duplicate()
		var chips := C.installed_plugins(weapon)
		check(weapon.upgrade==100 and C.weapon_stats(weapon).skin_damage_bonus>=0.0 and chips.size()==5 and weapon.attachments.size()==C.PRISM_ATTACHMENTS.size(),"Full upgrade, chips and attachment capacity for "+id)
		check(weapon.attachments==C.PRISM_ATTACHMENTS.merged(preset.get("attachments",{}),true),"DPS attachment overrides are installed on "+id)
		for slot: String in weapon.attachments:
			var part: String = weapon.attachments[slot]
			check(C.compatible_attachment(weapon,part) and C.mounted_attachment_rarity(weapon,slot)==C.attachment_rarity(part),"Mount fits its host and keeps its native quality: "+id+"/"+slot)
		for chip: Dictionary in chips:
			check(chip.plugin_affixes.size()==7 and C.quality_tier(chip)==6,"Every mounted chip is rainbow with seven rolls")
			all_rolls.append_array(chip.plugin_affixes)
		var counts := {}
		for roll: Dictionary in all_rolls:
			check(roll==test._best_affix(roll.id),"Roll is actually maximum rainbow: "+str(roll.id))
			counts[roll.id]=int(counts.get(roll.id,0))+1
		check(all_rolls.size()==40 and counts==preset.affixes,"All repeated graduation rolls remain after normalization for "+id)
		check(weapon.element==preset.element and Elemental.stage(weapon)==preset.stage,"The intended element and stage are equipped for "+id)
		check(weapon.ammo_rarity==6 and weapon.ammo==C.weapon_stats(weapon).magazine,"The graduate starts loaded with rainbow rounds")

func check_graduate_sabers(test: Node) -> void:
	var swords: Array = game.expedition.warehouse.filter(func(entry): return entry.id == "ep9_lightsaber")
	check(swords.size() == 2, "The test warehouse has exactly two lightsabers")
	if swords.size() != 2:
		return
	var builds := {}
	for sword: Dictionary in swords:
		var variant: String = sword.get("test_saber_variant", "")
		var affix := "melee_reach" if variant == "距离版" else "melee_impact"
		var chips := C.installed_plugins(sword)
		var chip_ids := {}
		var rolls: Array = sword.affixes.duplicate()
		for chip: Dictionary in chips:
			chip_ids[chip.id] = true
			check(C.quality_tier(chip) == 6 and C.plugin_compatible(sword, chip.id, chip) and chip.plugin_affixes.size() == 7, "Sword has a legal full rainbow melee chip")
			rolls.append_array(chip.plugin_affixes)
		check(chip_ids.size() == 5 and rolls.size() == 40 and rolls.all(func(roll): return roll == test._best_affix(affix)), "All sword and chip slots use max rolls for " + variant)
		check(sword.upgrade == 100 and sword.rarity == 6 and sword.element == "thunder" and Elemental.stage(sword) == 5, "Sword is +100 rainbow and thunder stage V")
		var hover = game.hud.item_hover
		hover.item = sword
		hover._build_card()
		check(hover.find_child("ItemHoverName", true, false).text.contains(variant), "The test variant is named in the inventory hover card")
		hover.dismiss()
		builds[variant] = C.weapon_stats(sword)
	check(builds.has("距离版") and builds.has("伤害版") and swords[0].uid != swords[1].uid, "Both variants have distinct names and item IDs")
	if not builds.has("距离版") or not builds.has("伤害版"):
		return
	var reach: Dictionary = builds["距离版"]
	var damage: Dictionary = builds["伤害版"]
	check_delta(reach.range, C.LIGHTSABER_REACH_LIMIT, "Reach build hits the lightsaber's range cap")
	var damage_roll: Dictionary = test._best_affix("melee_impact")
	var applied_damage: float = C.FixedAffixes.value("melee_impact", damage_roll.value, C.affix_effect_scale(swords[0]))
	check_delta(damage.damage - reach.damage, 40.0 * applied_damage, "Damage build receives every max damage roll")
	for sword: Dictionary in swords:
		var variant: String = sword.test_saber_variant
		game.retrieve_base_item(sword.uid)
		var carried: Dictionary = game.state.get_item(sword.uid)
		check(not carried.is_empty(), "The test sword can be retrieved from the warehouse")
		check(carried.get("test_saber_variant") == variant and C.weapon_stats(carried) == builds[variant] and Elemental.stage(carried) == 5, "The variant, stats and awakening survive withdrawal")
	print("TEST_LIGHTSABERS ", JSON.stringify({"reach_build_range":reach.range,"reach_build_damage":reach.damage,"damage_build_range":damage.range,"damage_build_damage":damage.damage}))
