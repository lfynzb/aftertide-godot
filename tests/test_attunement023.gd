extends SceneTree

const C = preload("res://scripts/catalog.gd")
const E = preload("res://scripts/elemental.gd")
var checks := 0
var errors: Array[String] = []
var game

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		errors.append(label)
		push_error(label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-attunement-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"赋能验收").is_empty(),"Isolated profile opens")
	check_chip_cores()
	check_carry_and_melee()
	print("ATTUNEMENT_023 ",JSON.stringify({"checks":checks,"errors":errors}))
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	quit(int(not errors.is_empty()))

func check_chip_cores() -> void:
	for id in ["plugin_damage","plugin_blade"]:
		var red := {"id":id,"rarity":5}
		var rainbow := {"id":id,"rarity":6}
		check(C.plugin_core_stats(red).damage_flat==18.0 and C.plugin_core_stats(rainbow).damage_flat==28.0,"Fixed core +18 red and +28 rainbow "+id)
		check(C.plugin_core_description(red).contains("+18 点") and C.plugin_core_description(rainbow).contains("+28 点"),"Displayed core agrees with quality "+id)
	var volatile_red := C.plugin_core_stats({"id":"plugin_overclock","rarity":5})
	var volatile_rainbow := C.plugin_core_stats({"id":"plugin_overclock","rarity":6})
	check(volatile_rainbow.noise_flat==volatile_red.noise_flat and volatile_rainbow.damage_flat>volatile_red.damage_flat and volatile_rainbow.cooldown_flat<volatile_red.cooldown_flat,"Higher quality scales only beneficial terms")
	check(C.plugin_core_stats({"id":"plugin_grid_width","rarity":5}).grid_columns_add==1.0 and C.plugin_core_stats({"id":"plugin_grid_width","rarity":6}).grid_columns_add==2.0,"Rainbow storage core adds a full second column")
	var rarity_five := {"id":"plugin_damage","rarity":5,"plugin_affixes":[]}
	var rarity_six := {"id":"plugin_damage","rarity":6,"plugin_affixes":[]}
	for version: Dictionary in [rarity_five,rarity_six]:
		for index in C.plugin_slots(version):
			version.plugin_affixes.append({"id":"penetration","rarity":4,"value":.16})
	var gun := {"id":"m4a1","upgrade":100}
	var red_gun := gun.merged({"plugins":["plugin_damage"],"plugin_instances":[rarity_five]})
	var rainbow_gun := gun.merged({"plugins":["plugin_damage"],"plugin_instances":[rarity_six]})
	check(is_equal_approx(float(C.weapon_stats(rainbow_gun).damage)-float(C.weapon_stats(red_gun).damage),10.0),"Same core rarity gap reaches actual weapon damage")
	var defensive := {"id":"plate_carrier","upgrade":100,"plugins":["plugin_impact_damper"],"plugin_instances":[{"id":"plugin_impact_damper","rarity":6}]}
	check(float(C.enhancement_stats(defensive).get("guard_flat",0.0))>=7.75,"Armor guard core participates in actual mitigation")

func check_carry_and_melee() -> void:
	var state: SurvivalState = game.state
	var bank: ExpeditionState = game.expedition
	var rifle := state._entry("m4a1",1,0)
	rifle.ammo=20
	var dagger := state._entry("knife",1,0)
	dagger.upgrade=100
	C.normalize_enhancement(dagger)
	var relic := state._entry("angel_sword",1,0)
	relic.upgrade=100
	C.normalize_enhancement(relic)
	bank.warehouse.append(dagger)
	bank.warehouse.append(relic)
	bank.warehouse.append(state._entry("core_dark",15,5))
	bank.warehouse.append(state._entry("core_frost",15,5))
	check(state.receive_and_equip(rifle,"weapon").ok,"Plain rifle equips")
	check(game.empower_weapon(dagger.uid,"dark"),"Melee accepts dark attunement")
	check(game.empower_weapon(relic.uid,"frost"),"Relic accepts frost attunement")
	check(bank.material_count(state,"core_dark")==5 and bank._find(state,dagger.uid).element_stage==1,"Purchase spends ten gems and saves stage one")
	check(not game.elemental_quote(dagger.uid,"dark").ok and game.elemental_quote(dagger.uid,"dark").cost==15,"The next stage requires fifteen cores")
	var plain := float(state.weapon_stats().damage)
	var dark: Dictionary = bank._find(state,dagger.uid).duplicate(true)
	var cold: Dictionary = bank._find(state,relic.uid).duplicate(true)
	bank.warehouse=bank.warehouse.filter(func(item):return item.uid!=dagger.uid and item.uid!=relic.uid)
	check(state.receive_and_equip(dark,"secondary").ok,"Dark offhand equips")
	state.select_weapon("weapon")
	check(is_equal_approx(float(state.weapon_stats().damage),plain),"A carried dark weapon cannot change the active plain rifle")
	var duplicate := state._entry("knife",1,0)
	duplicate.upgrade=100
	duplicate.element="dark"
	duplicate.element_stage=1
	state.inventory.append(duplicate)
	check(is_equal_approx(float(state.weapon_stats().damage),plain),"Stacked dark weapons cannot change the active plain rifle")
	state.inventory.erase(duplicate)
	var equipped_dark := state.get_equipped("secondary")
	equipped_dark.grid_x=0
	equipped_dark.grid_y=SurvivalState.SECURE_FIRST_ROW
	check(state.item_is_secured(equipped_dark) and is_equal_approx(float(state.weapon_stats().damage),plain),"Insurance case preserves the active plain rifle's damage")
	equipped_dark.grid_x=-2
	equipped_dark.grid_y=-2
	check(state.receive_and_equip(cold,"weapon").ok,"Frost relic equips")
	state.select_weapon("weapon")
	game.hud.close_panels()
	bank.credits=5000000
	game.deploy_raid("dam","normal")
	check(game.in_raid,"Deployed into the real weapon attack loop")
	var origin: Vector2 = game.player_pos
	var direction := Vector2.ZERO
	for heading in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		if game._line_clear(origin,origin+heading*136):
			direction=heading
			break
	check(direction!=Vector2.ZERO,"Find a clear swing lane")
	if direction==Vector2.ZERO:return
	game.player_facing=direction
	var close := _target(origin+direction*42,"frost_melee")
	var distant := _target(origin+direction*132,"frost_wave")
	game.zombies=[close,distant]
	game.focus_paused=false
	game.reload_timer=0.0
	game.cooldown=0.0
	state.stamina=state.max_stamina()
	game._attack()
	check(close.health<5000.0 and close.get("elemental_freeze",0.0)>0.0,"A physical charged sword hit applies frost")
	for frame in range(20):
		game._tick_effects(.02)
	check(distant.health<5000.0 and distant.get("elemental_freeze",0.0)>0.0,"The relic wave retains the element after launch")

func _target(pos: Vector2, id: String) -> Dictionary:
	return {"kind":"zombie","id":id,"pos":pos,"home":pos,"spawn_anchor":pos,
		"health":5000.0,"max_health":5000.0,"shield":0.0,"innate_armor":0.0,
		"biological_schema":2,"normal_loadout_checked":true}
