extends SceneTree

var game: Node
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(valid: bool,detail: String) -> void:
	checks += 1
	if not valid:
		failures.append(detail)
		push_error(detail)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-weapon-cadence-"+str(OS.get_process_id()))
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.game_mode="extraction"
	game.world.generate_zone("dam",139)
	game.player_pos=game.world.spawn_position
	game.player_facing=Vector2.RIGHT
	game.zombies.clear()
	check_affixes()
	check_cadence()
	game.queue_free()
	await process_frame
	await process_frame
	print("WEAPON_CADENCE_028 ",JSON.stringify({"checks":checks,"errors":failures}))
	quit(int(not failures.is_empty()))

func best_affix(id: String) -> Dictionary:
	var definition: Dictionary = GameCatalog.affixes()[id]
	return {"id":id,"rarity":6,"value":snappedf(float(definition.max)*float(GameCatalog.AFFIX_QUALITY_SCALES[6]),.001)}

func check_affixes() -> void:
	var shotgun := {"id":"ksg","qty":1,"upgrade":100,"progression_version":1,"ammo_rarity":6}
	var machinegun := {"id":"m249","qty":1,"upgrade":100,"progression_version":1,"ammo_rarity":6}
	var chip := {"id":"plugin_damage","rarity":6,"qty":1}
	var spread := best_affix("pellet_spread")
	check("pellet_spread" in GameCatalog.affix_pool(shotgun),"shotgun workshop can target pellet spread")
	check(not "pellet_spread" in GameCatalog.affix_pool(machinegun) and not "pellet_spread" in GameCatalog.plugin_affix_pool(chip),"different guns and shared ranged chips avoid shotgun-only rolls")
	var narrowed := shotgun.merged({"affixes":[spread],"affix_locks":[0]})
	GameCatalog.normalize_enhancement(narrowed)
	check(narrowed.affixes[0]==spread and narrowed.affix_locks==[0],"saving a shotgun retains the affix and lock")
	var base := GameCatalog.weapon_stats(shotgun)
	var rolled := GameCatalog.weapon_stats(shotgun.merged({"affixes":[spread]}))
	check(is_equal_approx(base.accuracy,rolled.accuracy),"pellet spread is independent from general accuracy")
	var degrees:float=rad_to_deg(game._shot_spread(base)-game._shot_spread(rolled))*2.0
	check(is_equal_approx(.39,degrees),"best rainbow affix narrows the full hip-fire cone by .39°")
	var aiming: float=game._shot_spread(rolled,true)
	check(is_equal_approx(aiming,GameCatalog.shot_spread(rolled)*.75),"aiming further narrows the modified pellet cone")
	var capped := rolled.duplicate()
	capped.pellet_spread_degrees=-300.0
	check(is_equal_approx(game._shot_spread(capped),game._shot_spread(base)*.60),"stacked spread affixes retain a minimum cone")
	check(WeaponSummary.tooltip(narrowed).contains("弹丸散布") and WeaponSummary.tooltip(narrowed).contains("持续") and not WeaponSummary.tooltip(narrowed).contains("期望爆发"),"tooltip reports actual spread and sustained damage")
	var penetration := best_affix("penetration")
	for weapon: Dictionary in [shotgun,machinegun,{"id":"m1911","qty":1},{"id":"barrett_m82","qty":1},{"id":"scar_h","qty":1}]:
		var before: float=GameCatalog.weapon_stats(weapon).penetration_bonus
		var after: float=GameCatalog.weapon_stats(weapon.merged({"affixes":[penetration]})).penetration_bonus
		check(is_equal_approx(after-before,56.91),"boosted penetration points apply to "+str(weapon.id))
	var with_chip: Dictionary=GameCatalog.plugin_stats(chip.merged({"plugin_affixes":[penetration]}))
	check(is_equal_approx(float(with_chip.penetration_flat),56.91),"ranged chip rolls use the boosted stat as well")

func check_cadence() -> void:
	var weapon: Dictionary=game.test_lab._sample_gear("m249",6)
	game.state.inventory=[weapon]
	game.state.equipped.weapon=weapon.uid
	game.state.active_weapon_slot="weapon"
	check(game._uses_machinegun_cadence() and is_equal_approx(float(game.player_weapon_stats().cooldown),.050),"M249 max build has a 50 ms equipment floor")
	for fps in [24,30,60,120]:
		for faster in [false,true]:
			game.state.buffs.clear()
			if faster:game.state.buffs.attack_speed={"item_id":"prism_tempo_stim","remaining":60.0}
			game.cooldown=0.0
			var magazine := 500
			weapon.ammo=magazine
			for tick in 5*fps:
				fire_frame(1.0/float(fps),true)
			var shots:=magazine-int(weapon.ammo)
			var expected:=150 if faster else 100
			check(absi(expected-shots)<=1,"M249 sustained at %d FPS buff=%s (%d shots)"%[fps,faster,shots])
	game.state.buffs.clear()
	game.cooldown=0.0
	weapon.ammo=500
	fire_frame(.016,true)
	for tick in 30:fire_frame(.016,false)
	var before := int(weapon.ammo)
	fire_frame(.016,true)
	check(before-int(weapon.ammo)==1,"released trigger does not store shots")
	before=int(weapon.ammo)
	fire_frame(.75,true)
	check(before-int(weapon.ammo)<=3,"severe hitch catches up only a bounded number of shots")
	for fps in [30,60,120]:
		game.cooldown=0.0
		game.reload_timer=0.0
		game.reload_uid=""
		weapon.ammo=3
		game.state.add_item(str(game.state.catalog[weapon.id].ammo_type),50,6)
		var elapsed:=0.0
		var previous:=3
		var reloaded:=false
		while elapsed<4.0:
			fire_frame(1.0/float(fps),true)
			elapsed+=1.0/float(fps)
			if int(weapon.ammo)>previous:reloaded=true
			if reloaded and int(weapon.ammo)<previous:break
			previous=int(weapon.ammo)
		check(reloaded and elapsed<1.5,"empty M249 reloads and resumes at %d FPS"%fps)
	for source in game.audio.voices+game.audio.music_players:
		source.stop()
		source.stream=null

func fire_frame(delta: float,held: bool) -> void:
	game._advance_attack_cooldown(delta,held)
	game._advance_reload_timer(delta,true)
	if held:game._attack_held(true)
	game.effects.clear()
