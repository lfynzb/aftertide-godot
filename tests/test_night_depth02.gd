extends SceneTree
## Gameplay integration of the 0.2 raid period, map ranks and trait effects.

const Night = preload("res://scripts/night_raid.gd")
const Depth = preload("res://scripts/depth_infected.gd")
var game
var errors: Array[String]=[]
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		errors.append(label)
		push_error(label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-02-raid-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(dir)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=dir
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"夜战验收").is_empty(),"create formal profile")
	var bank: ExpeditionState = game.expedition
	var state: SurvivalState = game.state
	check(bank.has_collected_car("car_m4") and bank.material_count(state,"car_m4")==1,"starter car grants one model and unlocks racing")
	check(game.load_game() and bank.material_count(state,"car_m4")==1 and bank.starter_car_claimed,"starter model not duplicated on load")

	var old_bank := bank.serialize()
	old_bank.erase("no_return_map_ranks")
	old_bank.no_return_unlocked_rank=10
	old_bank.history=[{"raid_id":"old","map_id":"dam","tier":"no_return","depth":9,"success":true,"all_bosses_defeated":true}]
	bank.deserialize(old_bank)
	check(bank.no_return_map_ranks.is_empty(),"legacy global and old rank records reset for 0.2")
	var result := {"raid_id":"rank0","map_id":"dam","tier":"no_return","depth":0,"success":true,"all_bosses_defeated":true}
	check(bank.record_result(result,true) and bank.can_deploy_no_return_rank(1,"dam"),"dam first unlock")
	check(not bank.can_deploy_no_return_rank(1,"lab"),"lab remains at standard")
	bank.record_result(result.merged({"raid_id":"failed","success":false,"depth":1},true),true)
	check(bank.no_return_rank("dam")==1,"defeat cannot unlock")
	bank.record_result(result.merged({"raid_id":"skip","depth":2},true),true)
	check(bank.no_return_rank("dam")==1,"cannot skip")
	bank.deserialize(bank.serialize())
	check(bank.no_return_rank("dam")==1 and bank.no_return_rank("lab")==0,"per-zone unlock survives serialization")

	for rank in range(1,11):
		check(is_equal_approx(RaidCatalog.depth_damage_reduction(rank),maxi(0,rank-5)*.1),"depth damage reduction "+str(rank))
		check(is_equal_approx(RaidCatalog.boss_depth_tempo(rank),1.0+rank*0.2),"linear tier cast tempo "+str(rank))
		check(RaidCatalog.enemy_depth_damage("boss",rank)>RaidCatalog.BOSS_DEPTH_PROFILE[rank].y,"tier boss damage boost "+str(rank))
		var samples: Array=[]
		for i in 120:samples.append({"kind":"zombie","spawn_id":"probe%d"%i})
		Depth.promote(samples,91,rank)
		for index in 10:
			var id: String = Depth.NAMES.keys()[index]
			check(samples.any(func(entry):return entry.kind==id)==(index<rank),"correct stage "+str(rank)+" eligibility "+id)
		check(samples.any(func(entry):return entry.kind==Depth.MAGIC)==(rank>=Depth.MAGIC_DEPTH),"魔音 rank "+str(rank)+" eligibility")
	check(RaidCatalog.rainbow_route_depth_bonus("heaven","no_return",10)>0.05,"increased rainbow collectibles at higher depths")
	check(SkinCollection.AMMO_WEIGHTS.slice(4)==[4.0,1.2,.4],"gold, red, rainbow ammo rate")

	var damage_roll := RandomNumberGenerator.new()
	damage_roll.seed=7
	var extremes := Vector2(INF,0)
	for i in 500:
		var stat := float(GameCatalog.roll_affix_value("damage",5,damage_roll).value)
		extremes=Vector2(minf(extremes.x,stat),maxf(extremes.y,stat))
	check(extremes.y/extremes.x<1.24,"within-grade spread below 24%")
	check(GameCatalog.affix_label({"id":"crit_damage","rarity":5,"value":.60}).contains("49.2 点"),"crit damage affix displayed in points")
	var gear := state._entry(str(GameCatalog.ARMOR_SLOT_MODELS.vest[2]),1,0)
	gear.plugins=["plugin_night_armor"]
	gear.plugin_instances=[{"id":"plugin_night_armor","uid":"old-night-armor","rarity":5,"favorite":true}]
	GameCatalog.migrate_retired_entry(gear)
	var placed := state.receive_and_equip(gear,"vest")
	check(placed.ok,"migrated armor-type chip remains wearable")
	var dark: Dictionary=state.get_equipped("vest")
	var replacement:=GameCatalog.installed_plugins(dark)
	check(replacement.size()==1 and replacement[0].id=="plugin_armor" and replacement[0].rarity==5,"worn precursor converts to a red armor chip")
	check(replacement[0].favorite and replacement[0].uid=="old-night-armor","migrated chip keeps identity and lock")
	check(not state.catalog.has("plugin_night_armor") and state.catalog.has("core_dark"),"night chip removed while dark elemental core remains")
	var skills: Dictionary=GameCatalog.roll_affix_value("control_resistance",6,damage_roll)
	dark.affixes=[skills]
	dark.legacy_affix_slots=1
	var resist := state.control_resistance()
	check(resist>.05,"equipped resistance contributes")
	game.raid_status.apply_stun(resist,.88)
	check(is_equal_approx(game.raid_status.stun_remaining,.88-resist),"stun shortened by actual gear resistance")
	game.raid_status.apply_dart_slow(resist)
	check(is_equal_approx(game.raid_status.dart_remaining,4.0-resist),"slow shortened by actual gear resistance")
	for seed_value in 40:
		var night_loot:=Night.rewards(seed_value,"secure",5)
		check(night_loot.all(func(entry):return Night.TREASURES.has(entry.id)),"night bonuses only draw available treasures")
	check(Night.lamp("prism_light").x>Night.lamp("wide_light").x and Night.lamp("wide_light").x>Night.lamp("weapon_light").x,"lights increase reach by grade")

	game.open_base_panel("deploy")
	game.hud.base_ui._go_deploy_step(1)
	for i in 4:
		game.hud.refresh(.2)
		await process_frame
	var ui = game.hud.base_ui
	check(not ui.deployment_night,"deployment defaults to day")
	var swipe := InputEventMouseMotion.new()
	swipe.relative=Vector2(27,1)
	swipe.button_mask=MOUSE_BUTTON_MASK_LEFT
	ui._swipe_deployment_time(swipe)
	check(ui.deployment_night,"rightward drag selects night")
	game.hud.refresh(.2)
	await process_frame
	swipe.relative=Vector2(-27,1)
	ui._swipe_deployment_time(swipe)
	check(not ui.deployment_night,"leftward drag selects day")
	game.hud.refresh(.2)
	await process_frame
	var toggle: Button = game.hud.modal.find_child("DeploymentNight",true,false)
	check(toggle!=null,"night UI button exists")
	if toggle!=null:toggle.pressed.emit()
	game.hud.refresh(.2)
	await process_frame
	check(ui.deployment_night,"night UI toggle")
	if bank.credits<100000:bank.credits=100000
	game.deploy_raid("dam","no_return",1,"none",true)
	check(game.in_raid and game.raid_night and game.world.zone_id=="dam","actual night deployment")
	check(game.zombies.any(func(enemy):return Night.ENEMY_NAMES.has(enemy.kind)),"night creatures spawned")
	check(not game.zombies.any(func(enemy):return enemy.kind=="night_blade"),"blade hunter absent below depth six")
	check(game.zombies.any(func(enemy):return enemy.kind=="depth_flame"),"first added depth monster spawned")
	game.night_view.refresh(game,.2)
	check(game.night_view.visible,"night veil enabled")
	var test_treasure := 0
	for object: Dictionary in game.world.objects:
		for drop in object.get("items",[]):
			var id: String = str(drop.get("id","")) if drop is Dictionary else str(drop[0])
			test_treasure+=int(Night.TREASURES.has(id))
	check(test_treasure>0,"night-only loot exists in real world")
	check(game.save_game(false) and game.load_game() and game.raid_night,"night state and drops survive resume")

	var player: Vector2 = game.player_pos
	var heading=Vector2.RIGHT
	var tracking := Night.cast({"kind":"night_blade","pos":player-Vector2(80,150),"shot_dir":heading,"id":"probe"},1.0)
	check(tracking.size()==3,"blade hunter fires three limited homing blades")
	var start_heading: float = tracking[1].velocity.angle()
	Night.steer(tracking[1],player+Vector2(25,150),.30)
	check(tracking[1].velocity.angle()!=start_heading and tracking[1].velocity.angle()<.56,"homing turns inside bound")
	check(Depth.melee_multiplier("depth_wolf")==.50 and Depth.melee_multiplier("night_witch")==.70 and Depth.melee_multiplier("depth_pumpkin")==0.0,"melee resistances and pumpkin immunity")
	game.hurt_timer=0.0
	var health_before := state.health
	var shield_before := state.shield
	game._hurt_player(1.0,-1,"vest",0.0,player,0.0,true)
	check(state.health<health_before and state.shield==shield_before,"blood attack bypasses shield")

	var open_position: Vector2=game.player_pos
	game.player_pos+=Vector2(600,0)
	for kind: String in Depth.NAMES:
		var caster: Dictionary={"kind":kind,"pos":open_position,"aim_point":open_position,
			"shot_dir":Vector2.RIGHT,"id":"depth-test","cooldown":0.0}
		game.projectiles.clear()
		Depth.cast(game,caster,1.0)
		if kind=="depth_wolf":
			check(caster.rush_left>0.0 and caster.depth_rush_damage>=20.0,"wolf commits a heavy lunge")
		elif kind==Depth.MAGIC:
			check(game.projectiles.is_empty(),"魔音 applies a close aura without direct attacks")
		else:
			check(not game.projectiles.is_empty(),"new enemy generates attack "+kind)
		if kind=="depth_yeti" and not game.projectiles.is_empty():
			var ball: Dictionary=game.projectiles[0]
			ball.velocity=Vector2.ZERO
			game._step_projectiles(.60)
			check(ball.radius>15.0 and ball.life>0.0,"actual snow projectile grows")
			game._step_projectiles(1.65)
			check(game.projectiles.size()==1 and game.projectiles[0].get("style","")=="depth_snowburst","snow burst telegraphs after breakup")
		if kind=="depth_vampire" and not game.projectiles.is_empty():
			check(game.projectiles[0].bypass_shield,"real blood attack carries shield-bypass")
	game.player_pos=open_position
	for kind in ["depth_pumpkin","depth_wolf","night_stalker"]:
		var template: Dictionary=game.zombies[0].duplicate(true)
		template.kind=kind
		template.pos=open_position
		template.home=open_position
		template.health=50000.0
		template.max_health=50000.0
		template.shield=0.0
		template.loot_dropped=false
		template.biological_schema=2
		var sample=template.duplicate(true)
		game._hit_enemy(template,50.0,-1,"vest",0.0,false,true,GameCatalog.MELEE_ARMOR_BYPASS,true)
		sample.kind="comparator"
		game._hit_enemy(sample,50.0,-1,"vest",0.0,false,true,GameCatalog.MELEE_ARMOR_BYPASS,true)
		check(is_equal_approx(50000.0-float(template.health), (50000.0-float(sample.health))*Depth.melee_multiplier(kind)),
			"actual hit applies melee resistance for "+kind)

	check_pursuit(open_position)

	print("NIGHT_DEPTH_02 ",JSON.stringify({"checks":checks,"errors":errors,"night_crate_items":test_treasure}))
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop();voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.15).timeout
	quit(int(not errors.is_empty()))

func check_pursuit(start: Vector2) -> void:
	var spot := Vector2.INF
	var line := Vector2.RIGHT
	for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		if game._line_clear(start,start+direction*215.0):
			spot=start
			line=direction
			break
	check(spot.is_finite(),"test map has a clear lane for enemy pursuit")
	if not spot.is_finite():return
	var original_enemies: Array=game.zombies
	var probe: Dictionary=original_enemies[0].duplicate(true)
	probe.merge({"kind":"zombie","pos":spot,"home":spot,"spawn_anchor":spot,"health":100.0,
		"alert":0.0,"windup":0.0,"heard_left":0.0,"search_time":0.0,"seen_tracking":false,
		"patrol_timer":20.0,"patrol_target":spot+line*40.0,"stun":0.0},true)
	game.zombies=[probe]
	game.raid_night=false
	game.sprinting=false
	game.player_pos=spot+line*212.0
	game._step_enemies(.01)
	check(not probe.seen_tracking and probe.alert<=0.0,"ordinary infected does not acquire past reduced radius")
	game.player_pos=spot+line*125.0
	game._step_enemies(.01)
	check(probe.seen_tracking and probe.search_time<1.8,"nearby infected acquires with a shorter search delay")
	game.player_pos=spot+line*750.0
	probe.pos=spot+line*(RaidCatalog.enemy_pursuit_range("zombie")+15.0)
	probe.windup=.40
	game._step_enemies(.02)
	check(probe.pursuit_return and not probe.seen_tracking and probe.windup<=0.0,"enemy stops chasing and cancels charge past home boundary")
	check(game._emit_noise(game.player_pos,1500.0)==0,"far gunshot cannot extend the chase boundary")
	check(is_equal_approx(game._boss_leash_range({"territory_radius":500.0}),440.0),"boss pursuit shortened without changing arena behavior")
	game.zombies=original_enemies
