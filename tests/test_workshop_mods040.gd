extends SceneTree

const Gear = preload("res://scripts/raid_workshop_gear.gd")
const Insurance = preload("res://scripts/raid_insurance.gd")
var game
var checks := 0
var errors := PackedStringArray()

func _initialize() -> void:
	run.call_deferred()

func check(value:bool,details:String) -> void:
	checks+=1
	if not value:
		errors.append(details)
		push_error(details)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-gear-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"改型测试").is_empty(),"isolated session")
	var s: SurvivalState=game.state
	var vest:=s._entry("vest",1,4)
	vest.upgrade=37
	var original:=vest.duplicate(true)
	check(Gear.install(vest,"gate_vest") and not Gear.install(vest,"phase_grip"),"family and single slot")
	check(Gear.install(vest,"isolation_vest") and Gear.active(vest)=="isolation_vest","switch between vest designs")
	var comparison:=vest.duplicate(true)
	comparison.erase("workshop_mod")
	check(comparison==original,"identity, enhancement, affixes and all other fields survive replacement")
	check(s.receive_and_equip(vest,"vest").ok,"wear fitted vest")
	var serialized:=s.serialize()
	var restored:=SurvivalState.new()
	restored.deserialize(serialized,"extraction")
	check(Gear.active(restored.get_equipped("vest"))=="isolation_vest","save roundtrip")
	var contract:=Insurance.restored(Insurance.open(Insurance.quote(s,"super")))
	var kept:=Insurance.failure(s,contract,[])
	check(kept.recovered.any(func(item):return item.uid==vest.uid and Gear.active(item)=="isolation_vest"),"insured item retains its model")
	for pair in [["barrett_m82","survey_scope","penetration",250.0],["m249","winch_feed","magazine",30.0],["m4a1","phase_grip","accuracy",.45],["saiga12","furnace_choke","pellet_spread_degrees",-3.0]]:
		var gun:=s._entry(pair[0],1,4)
		var old:=GameCatalog.weapon_stats(gun)
		check(Gear.install(gun,pair[1]),"compatible mod")
		var updated:=GameCatalog.weapon_stats(gun)
		check(is_equal_approx(float(updated[pair[2]])-float(old.get(pair[2],0)),pair[3]),"flat constant "+str(pair[1]))
	game.hud.close_panels()
	game.expedition.credits=10000000
	game.expedition.no_return_map_ranks.dam=10
	game.deploy_raid("dam","no_return",10)
	check(game._bounded_raid_pursuit(),"deployed to normal raid")
	var worn:=s.get_equipped("vest")
	check(is_equal_approx(game._isolation_seconds(),.55),"real field vest detection")
	game.raid_status.apply_blind(99,game._isolation_seconds())
	check(game.raid_status.blind_remaining==0.0,"isolation can remove the final blindness duration")
	game.raid_status.apply_stun(99,1.0,game._isolation_seconds())
	check(not game.raid_status.is_stunned(),"zero-duration stun")
	game.raid_status.apply_corrosion(0,game._isolation_seconds())
	check(is_equal_approx(game.raid_status.corrosion_remaining,8.45),"corrosion shortened")
	game.raid_status.apply_dart_slow(0,game._isolation_seconds())
	check(is_equal_approx(game.raid_status.dart_remaining,3.45),"slow shortened")
	Gear.install(worn,"gate_vest")
	check(game.enemy_displacement(65.0)==15.0 and game.enemy_displacement(15.0)==0.0,"flat bracing")
	var start: Vector2=game.player_pos
	var lane:=Vector2.ZERO
	for direction: Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
		if game._line_clear(start,start+direction*140) and game.world.is_walkable(start+direction*100,16):
			lane=direction
			break
	check(not lane.is_zero_approx(),"field firing lane")
	if not lane.is_zero_approx():check_fire(start,lane)
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	print("WORKSHOP_MODS_040 ",JSON.stringify({"checks":checks,"errors":Array(errors)}))
	quit(int(not errors.is_empty()))

func check_fire(start:Vector2,lane:Vector2) -> void:
	var s:SurvivalState=game.state
	var target := {"kind":"zombie","id":"dummy","pos":start+lane*80,"home":start+lane*80,"spawn_anchor":start+lane*80,"health":100000.0,"max_health":100000.0,"normal_loadout_checked":true,"biological_schema":2,"shield":0.0,"innate_armor":0.0}
	game.zombies=[target]
	for pair in [["m4a1","phase_grip",3],["m249","winch_feed",12],["saiga12","furnace_choke",1]]:
		var gun:=s._entry(pair[0],1,4)
		gun.ammo=24
		check(Gear.install(gun,pair[1]),"fit "+str(pair[1]))
		s.inventory.append(gun)
		s.equipped.weapon=gun.uid
		s.active_weapon_slot="weapon"
		var original_pos:Vector2=target.pos
		for _shot in range(int(pair[2])):
			game.player_facing=game.player_pos.direction_to(target.pos)
			game.cooldown=0.0
			game.reload_timer=0.0
			game._attack()
		if pair[1]=="phase_grip":check(gun.ammo==21,"one cartridge is spent for each shot")
		if pair[1]=="winch_feed":check(float(target.get("workshop_suppression",0.0))==0.0,"larger magazine causes no implicit suppression")
		if pair[1]=="furnace_choke":check(target.get("choke_wait",0.0)==0.0,"narrow spread causes no implicit shove")
		target.pos=original_pos
	var boss:Dictionary=target.duplicate(true)
	boss.kind="boss"
	boss.boss_form=2
	boss.boss_variant="michael"
	boss.home=boss.pos
	boss.boss_rebirth=0.0
	game.zombies=[boss]
	Gear.advance_wing(boss,0.1)
	var hinge:=Gear.wing_position(boss)
	var sniper:=s._entry("barrett_m82",1,4)
	Gear.install(sniper,"survey_scope")
	sniper.ammo=5
	s.inventory.append(sniper)
	s.equipped.weapon=sniper.uid
	var body_damage: Array[float]=[]
	for installed in [false,true]:
		game.player_facing=game.player_pos.direction_to(boss.pos)
		if installed:Gear.install(sniper,"survey_scope")
		else:sniper.erase("workshop_mod")
		game.cooldown=0.0
		game.rng.seed=17
		var health_before: float=boss.health
		game._attack()
		body_damage.append(health_before-float(boss.health))
	check(body_damage[0]>0.0 and body_damage[1]>body_damage[0],"fitted scope penetrates more of the same physical armor")
	check(Gear.exposed(boss) and float(boss.get("wing_breach",0))==0.0,"shooting the body leaves the wing intact")
	game.player_pos=hinge-lane*50.0
	check(Gear.exposed(boss) and game._trace_player_pellet(lane,120).get("wing",false),"wing hotspot is hit by an actual ray")
	var full:float=game._damage_after_enemy_armor(boss,100.0,0,"vest",0.0,0.0)
	game.cooldown=0.0
	game.player_facing=lane
	game._attack()
	check(is_equal_approx(float(boss.get("wing_breach",0)),6.0) and not Gear.breach(boss),"direct fire opens a single six-second breach")
	var rating:float=game._enemy_armor_rating(boss,"vest")
	var broken:float=game._damage_after_enemy_armor(boss,100.0,0,"vest",0.0,0.0)
	check(broken>full and is_equal_approx(broken,100.0*(1.0-GameCatalog.armor_reduction(rating-800.0))),"exact physical armor delta")
	var snapshot: Dictionary=game._snapshot_zone()
	game._restore_zone(snapshot)
	boss=game.zombies[0]
	check(is_equal_approx(float(boss.get("wing_breach",0.0)),6.0) and float(boss.get("wing_open",1.0))==0.0,"restored encounter retains its spent wing and remaining armor timer")
	full=game._damage_after_enemy_armor(boss,100.0,0,"vest",0.0,0.0)
	Gear.advance_wing(boss,6.0)
	check(full>game._damage_after_enemy_armor(boss,100.0,0,"vest",0.0,0.0) and boss.wing_breach==0.0,"defense recovers after six seconds")
	Gear.advance_wing(boss,14.0)
	check(Gear.exposed(boss),"next wing opportunity every 20 seconds")
