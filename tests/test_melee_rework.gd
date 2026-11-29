extends "res://tests/test_combat08.gd"

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-melee-rework-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"近战验收").is_empty(),"temporary profile opens")
	game._switch_raid_world("harbor",true)
	game.in_raid=true
	game.raid_tier="normal"
	center=find_clear()
	check(game.world.is_walkable(center,24),"walkable combat fixture")
	test_thrust()
	test_slash()
	test_armor_bypass()
	test_sword()
	test_scythe()
	test_cover()
	test_signature_ranges()
	test_shaped_inventory()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.set_process(false)
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("MELEE_REWORK %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func equip(id: String,affixes: Array=[]) -> Dictionary:
	reset_player(center)
	game.player_facing=Vector2.RIGHT
	game.state.stamina=100.0
	var entry: Dictionary=game.state._entry(id,1,5)
	entry.affixes=affixes
	game.state.inventory=[entry]
	game.state.equipped.weapon=entry.uid
	game.state.active_weapon_slot="weapon"
	return game.player_weapon_stats()

func target_at(offset: Vector2) -> Dictionary:
	var target := enemy("zombie",center+offset)
	target.id="melee_%s"%str(offset)
	target.health=5000.0
	target.max_health=5000.0
	return target

func effect(kind: String) -> Dictionary:
	for entry in game.effects:
		if entry.kind==kind:return entry
	return {}

func test_thrust() -> void:
	for direction in [Vector2.LEFT,Vector2.RIGHT]:
		var stats := equip("spear",[{"id":"melee_reach","value":.25},{"id":"melee_efficiency","value":.24}])
		game.player_facing=direction
		var target := target_at(direction*(stats.range-2.0)+Vector2.DOWN*(stats.melee_thrust_width-1.0))
		var outside := target_at(direction*60.0+Vector2.DOWN*(stats.melee_thrust_width+2.0))
		var too_far := target_at(direction*(stats.range+3.0))
		var behind := target_at(-direction*35.0)
		game.zombies=[target,outside,too_far,behind]
		game._attack()
		var stroke := effect("melee_thrust")
		check(target.health<5000.0 and outside.health==5000.0 and too_far.health==5000.0 and behind.health==5000.0,"spear hits only inside the forward thrust lane at "+str(direction))
		check(is_equal_approx(center.distance_to(stroke.end),float(stats.range)),"thrust streak follows the actual reach bonus")
		check(is_equal_approx(game.state.stamina,100.0-float(stats.melee_stamina)),"stamina affix changes real attack cost")
	var halberd := equip("halberd")
	check(halberd.melee_style=="thrust" and halberd.melee_thrust_width>18.0,"halberd style has a wider lane")

func test_slash() -> void:
	var stats := equip("katana",[{"id":"melee_coverage","value":.30}])
	var half := float(stats.melee_arc_degrees)*PI/360.0
	var inside := target_at(Vector2.from_angle(half-.07)*(float(stats.range)-3.0))
	var outside := target_at(Vector2.from_angle(half+.07)*(float(stats.range)-3.0))
	game.zombies=[inside,outside]
	game._attack()
	check(inside.health<5000.0 and outside.health==5000.0,"sweep angle affix changes actual hit geometry")
	check(is_equal_approx(float(effect("melee_slash").arc),half),"slash art uses the modified attack arc")

func test_armor_bypass() -> void:
	var stats := equip("katana")
	var target := target_at(Vector2(65,0))
	target.kind="elite"
	target.merge({
		"shield":400.0, "shield_delay":0.65, "support_armor":0.45, "normal_loadout_checked":true,
		"gear_pressure":{"armor":2.8}, "loadout":[{"id":"plate_carrier","upgrade":50}],
	},true)
	game.zombies=[target]
	game.rng.seed=741
	var damage: float=game._weapon_damage_roll(stats).damage
	game.rng.seed=741
	game._attack()
	var armor: float=minf(GameCatalog.ARMOR_PROTECTION_CAP,game._enemy_armor_protection(target.loadout[0])+float(target.support_armor))
	var pressure:=0.50+0.50/2.8
	check(is_equal_approx(float(stats.armor_bypass),.50) and is_equal_approx(5000.0-target.health,damage*(1.0-armor*.50)*pressure),"a real held weapon pierces half of equipment and pressure armor")
	check(target.shield==400.0 and target.shield_delay==0.65,"bypassing a shield preserves its charge and recovery")
	var after_melee: float=target.health
	game._hit_enemy(target,100.0,0)
	check(after_melee==target.health and target.shield<400.0,"firearm damage on the same target still goes through armor and shields")

func shield_relic_target(target: Dictionary) -> void:
	target.merge({"biological_schema":2,"innate_armor":0.70,"shield":600.0,"gear_pressure":{"armor":3.0}},true)

func test_sword() -> void:
	var stats := equip("angel_sword")
	var body := target_at(Vector2(72,0))
	var wave_half_width := clampf(float(stats.range)*.50,46.0,96.0)
	var beyond := target_at(Vector2(float(stats.range)+34.0,wave_half_width*0.8))
	shield_relic_target(beyond)
	var outside := target_at(Vector2(float(stats.range)+35.0,wave_half_width+3.0))
	game.zombies=[body,beyond,outside]
	game._attack()
	var primary_health: float=body.health
	check(primary_health<5000.0 and beyond.health==5000.0 and effect("angel_wave").half_width==wave_half_width,"sword body strike spawns the widened light wave")
	var wave_damage := float(effect("angel_wave").damage)
	game._tick_effects(.05)
	check(beyond.health==5000.0,"wave damage waits for the crest to arrive")
	game._tick_effects(.27)
	check(body.health<primary_health and beyond.health<5000.0 and outside.health==5000.0,"light wave adds damage along its actual forward corridor")
	var wave_expected := wave_damage*(1.0-.70*.50)*(.50+.50/3.0)
	check(beyond.shield==600.0 and is_equal_approx(5000.0-beyond.health,wave_expected),"the sword wave pierces half of innate and pressure armor while passing through shields")
	var final_health: float=body.health
	game._tick_effects(.3)
	check(body.health==final_health and effect("angel_wave").is_empty(),"passing wave damages each enemy once")

func test_scythe() -> void:
	var stats := equip("reaper_scythe")
	var body := target_at(Vector2(115,0))
	var second := target_at(Vector2(float(stats.range)+8.0,32))
	shield_relic_target(second)
	game.zombies=[body,second]
	game._attack()
	var primary_health: float=body.health
	var souls: Array=game.effects.filter(func(entry):return entry.kind=="reaper_soul")
	check(primary_health<5000.0 and souls.size()==3 and souls[0].target==body and souls[1].target==second and souls[2].target==body,"three staggered souls prefer separate targets then reuse the nearest")
	check(souls[0].delay==0.0 and souls[1].delay>0.0 and souls[2].delay>souls[1].delay,"souls leave on individual launch timers")
	game._tick_effects(.035)
	body.pos+=Vector2(14,-41)
	game._tick_effects(.035)
	check(effect("reaper_soul").head.y<center.y and body.health==primary_health,"soul visibly pursues the moving target before dealing damage")
	game._tick_effects(.17)
	var final_health: float=body.health
	var second_health: float=second.health
	check(final_health<primary_health and second_health<5000.0 and game.zombies.size()==2 and souls.all(func(shot):return shot.get("spent",false)),"three independent souls hit their victims without introducing characters")
	var soul_expected := float(souls[1].damage)*(1.0-.70*.50)*(.50+.50/3.0)
	check(second.shield==600.0 and is_equal_approx(5000.0-second.health,soul_expected),"homing souls pierce half of innate and pressure armor while passing through shields")
	game._tick_effects(.5)
	check(body.health==final_health and second.health==second_health and effect("reaper_soul").is_empty(),"each seeking hit resolves once")
	equip("reaper_scythe")
	body=target_at(Vector2(115,0))
	game.zombies=[body]
	game._attack()
	souls=game.effects.filter(func(entry):return entry.kind=="reaper_soul")
	check(souls.size()==3 and souls.all(func(shot):return is_same(shot.target,body)),"all three souls can select a lone boss")
	var contacts: Array[Dictionary]=[]
	for soul: Dictionary in souls:
		preload("res://scripts/melee_combat.gd").step(game,soul,1.0,contacts)
		preload("res://scripts/melee_combat.gd").step(game,soul,1.0,contacts)
	check(contacts.size()==3 and contacts.all(func(hit):return is_same(hit.target,body)),"a single target receives exactly one contact from each soul")

func test_cover() -> void:
	equip("angel_sword")
	game.world.structures.append({"type":"workbench","pos":center+Vector2(74,0),"rotation":0})
	var blocked := target_at(Vector2(122,0))
	game.zombies=[blocked]
	game._attack()
	game._tick_effects(.4)
	check(blocked.health==5000.0,"cover blocks sword body and travelling wave")
	game.world.structures.pop_back()

func test_signature_ranges() -> void:
	var sniper_view := float(GameCatalog.weapon_stats({"id":"m24"}).view_range)
	equip("m24")
	var sniper_zoom: float = game.effective_camera_zoom()
	var hammer := equip("war_hammer",[{"id":"melee_vision","rarity":6,"value":.705}])
	check(is_equal_approx(float(hammer.view_range),sniper_view) and is_equal_approx(game.effective_camera_zoom(),sniper_zoom),"heavy hammer equals unmodified M24 field of view even with a legacy sight roll")
	var specials := {"tidegate_anchor":"tide_surge","frostline_lance":"frost_shards","redtide_cutlass":"ember_cross","angel_sword":"angel_wave","reaper_scythe":"reaper_soul"}
	for id: String in specials:
		var stats := equip(id)
		var weapon: Dictionary = game.state.get_active_weapon()
		check(is_equal_approx(float(stats.view_range),sniper_view),id+" gets unmodified M24 field of view")
		weapon.upgrade=100
		weapon.affixes=[]
		for i in range(5):weapon.affixes.append({"id":"melee_reach","rarity":6,"value":1.0})
		stats=game.player_weapon_stats()
		check(float(stats.range)<=185.0 and is_equal_approx(float(stats.view_range),sniper_view),id+" remains melee even at maximum upgrade")
		var far := target_at(Vector2(309.0,0))
		var nearby := target_at(Vector2(float(stats.range)+8.0,0))
		game.zombies=[nearby,far]
		game._attack()
		var shot := effect(specials[id])
		check(not shot.is_empty() and float(shot.reach_limit)<=250.0 and nearby.health==5000.0,id+" creates a bounded effect past the direct swing")
		game._tick_effects(.65)
		check(far.health==5000.0 and nearby.health<5000.0,id+" only hits inside its medium-distance cap")
	equip("reaper_scythe")
	var fleeing := target_at(Vector2(130.0,0))
	game.zombies=[fleeing]
	game._attack()
	var after_swing: float = fleeing.health
	fleeing.pos=center+Vector2(370,0)
	game._tick_effects(.6)
	check(fleeing.health==after_swing,"homing souls cannot chase a fleeing target out of range")
	for id: String in ["war_hammer","katana"]:
		equip(id)
		game.zombies=[]
		game._attack()
		check(not str(effect("melee_slash").get("signature","")).is_empty(),id+" has its own visual swing")
	var pole := equip("halberd",[{"id":"melee_coverage","rarity":6,"value":.70},{"id":"melee_reach","rarity":6,"value":.705}])
	var close := target_at(Vector2(float(pole.range)-4.0,0))
	var corner := target_at(Vector2(float(pole.range)-1.0,float(pole.melee_thrust_width)-1.0))
	game.zombies=[close,corner]
	game._attack()
	check(close.health<5000.0 and corner.health==5000.0,"a wide thrust cannot hit past the displayed reach at an oblique angle")

func test_shaped_inventory() -> void:
	var state: SurvivalState = game.state
	var anchor := state._entry("tidegate_anchor",1,5)
	var chip := state._entry("plugin_blade",1,3)
	var pack := state._entry("military_pack",1,0)
	state.inventory=[anchor,chip,pack]
	state.equipped={"weapon":"","secondary":"","helmet":"","vest":"","legs":"","rig":"","backpack":pack.uid}
	state.auto_organize=false
	check(state.move_item(anchor.uid,Vector2i(0,0),false),"place anchor upright")
	check(state.move_item(chip.uid,Vector2i(1,4),false) and not state.can_place(chip.uid,Vector2i(1,1),false),"bag accepts a corner gap and rejects an occupied cell")
	check(state.occupied_cells()==state.item_cell_count(anchor)+1,"capacity counts filled cells")
	check(state.can_place(anchor.uid,Vector2i(0,0),true) and state.rotate_item(anchor.uid),"rotate anchored footprint")
	check(state.item_contains_cell(anchor,Vector2i(4,1)) and not state.item_contains_cell(anchor,Vector2i(0,1)),"rotate footprint clockwise, leaving the correct gap")
	check(state.move_item(chip.uid,Vector2i(0,1),false),"item fits a rotated footprint gap")
	var saved := state.serialize()
	var restored := SurvivalState.new()
	restored.deserialize(saved,"extraction")
	var restored_anchor := restored.get_item(anchor.uid)
	check(restored_anchor.rotated and restored.get_item(chip.uid).grid_y==1 and restored.get_item(chip.uid).grid_x==0,"overlapping bounding boxes preserve both items on reload")
	var bin_anchor := anchor.duplicate(true)
	var bin_chip := chip.duplicate(true)
	bin_anchor.container_cell=[0,0]
	bin_chip.container_cell=[0,1]
	game._layout_container([bin_anchor,bin_chip])
	check(bin_anchor.container_cell==[0,0] and bin_chip.container_cell==[0,1],"loot grid uses the same corner gap")
	var external := ExternalItemGrid.new()
	root.add_child(external)
	external.configure(state,game,"loot",Vector2i(8,10),48)
	external.set_records([{"key":"anchor","cell":Vector2i.ZERO,"item":bin_anchor},{"key":"chip","cell":Vector2i(0,1),"item":bin_chip}])
	check(external.key_at(Vector2(24.0,72.0+InventoryGrid.HEADER_HEIGHT))=="chip","click through a bounding corner selects the item in the gap")
	external.queue_free()
