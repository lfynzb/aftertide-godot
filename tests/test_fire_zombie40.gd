extends "res://tests/test_combat08.gd"
var spawn_counts:Dictionary={}
var isolated_dir:String="/tmp/homeward-fire40-%d"%OS.get_process_id()

func run():
	DirAccess.make_dir_recursive_absolute(isolated_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=isolated_dir
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="normal";game._switch_raid_world("harbor",true);game.in_raid=true
	center=find_clear();check(game.world.is_walkable(center,240),"arena center has no collision")
	test_tempo();test_existing_skill_cues();test_fire_combat();test_walls();test_bounds();test_save_compatibility();test_spawns()
	FileAccess.open(isolated_dir+"/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"spawn_counts":spawn_counts,"formal_saves_touched":false},"\t"))
	game.audio.set_process(false)
	for voice in game.audio.voices:voice.stop();voice.stream=null
	for music in game.audio.music_players:music.stop();music.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	# Dummy playback is released asynchronously; do not destroy players immediately.
	await create_timer(.25).timeout
	game.queue_free();await process_frame;game=null;await create_timer(.25).timeout
	print("FIRE_ZOMBIE40_RESULT: %d checks, %d failures; %s"%[checks,failures,isolated_dir]);quit(1 if failures else 0)

func setup_fire(offset:Vector2=Vector2(180,0))->Dictionary:
	reset_player(center+offset);game.operators.reset_combat();game.raid_tier="normal";game.in_raid=true;game.paused=false
	var z:Dictionary=enemy("flamer",center);z.shot_dir=Vector2.RIGHT;game.zombies=[z]
	return z

func test_tempo():
	for tier in ["normal","confidential","black","despair","no_return"]:
		var old:float={"normal":1.0,"confidential":1.0,"black":0.94,"despair":0.88,"no_return":0.82}[tier]
		var tempo:Dictionary=RaidCatalog.biological_tempo(tier)
		check(tempo.cooldown<=old*0.75 and tempo.windup<=old*0.80,tier+" biological recast and windup are faster")
		check(is_equal_approx(tempo.boss_cooldown,old) and is_equal_approx(tempo.boss_windup,old),tier+" Boss dodge timing unchanged")
		game.raid_tier=tier
		check(game._biological_warning(0.9,0.65)>=0.65,tier+" flamethrower cue has a 650ms floor")
		check(game._biological_warning(1.0,0.75)>=0.75,tier+" brute leap cue retains 750ms floor")
		var z:Dictionary=enemy("flamer",center);z.cooldown=4;z.stun=2;game.zombies=[z];game.player_pos=center+Vector2(180,0)
		game._update_enemies(0.1)
		check(is_equal_approx(z.cooldown,4.0-0.1/float(tempo.cooldown)),tier+" real AI uses accelerated cooldown")
	game.raid_tier="normal"

func test_existing_skill_cues():
	for tier in ["normal","confidential","black","despair","no_return"]:
		for pair in [["stalker",0.55],["brute",1.05],["demon",0.9],["angel",1.05],["binder",1.0],["bombardier",1.2],["herald",1.2]]:
			reset_player(center+Vector2(240,0));game.operators.reset_combat();game.raid_tier=tier;game.paused=false
			var z:Dictionary=enemy(pair[0],center);game.zombies=[z];game._update_enemies(0.01)
			var floor_seconds:float=0.75 if pair[0]=="brute" else 0.5
			var expected:float=maxf(floor_seconds,float(pair[1])*float(RaidCatalog.biological_tempo(tier).windup))
			check(is_equal_approx(z.windup,expected),tier+" "+pair[0]+" actual cast uses faster bounded warning")
			game._update_enemies(float(z.windup)-0.02)
			check(game.projectiles.is_empty() and game.state.health==100 and float(z.get("leap_left",0))==0 and float(z.get("rush_left",0))==0,tier+" "+pair[0]+" cannot release early")
			game.operators.select("medic");game.operators.activate();game._update_enemies(0.03)
			check(z.windup==0 and game.projectiles.is_empty(),tier+" "+pair[0]+" smoke still cancels accelerated cast")
	game.operators.reset_combat();game.raid_tier="normal"

func test_fire_combat():
	var z:Dictionary=setup_fire();game._update_enemies(0.01)
	check(z.windup>=0.65 and z.fire_warning_points.size()==10,"actual AI begins a clipped readable cone warning")
	check(game.state.health==100 and game.projectiles.is_empty(),"warning does not hurt the player")
	var remaining:float=z.windup;game._update_enemies(remaining-0.02)
	check(game.state.health==100 and z.windup>0,"entire warning precedes damage")
	game._update_enemies(0.03)
	check(game.state.health<100 and game.projectiles.size()==3,"completed spray deals actual damage and makes three ground flames")
	check(z.cooldown>3 and game.effects.any(func(e):return e.kind=="zombie_fire"),"spray enters cooldown and emits its bounded visual")
	var hp:float=game.state.health;game.player_pos=game.projectiles[0].pos;game.hurt_timer=0
	game._tick_projectiles(0.81)
	check(game.state.health<hp,"ground fire periodically hurts standing players")
	hp=game.state.health;game.player_pos=center+Vector2(0,220);game.hurt_timer=0;game._tick_projectiles(0.81)
	check(game.state.health==hp,"walking out of flame zones prevents subsequent ticks")
	z=setup_fire();game._update_enemies(0.01);var aim:Vector2=z.shot_dir
	game.player_pos=center+Vector2(130,160);game._update_enemies(0.8)
	check(z.shot_dir==aim and game.state.health==100,"side-step avoids locked spray without homing")
	z=setup_fire();z.health=0;z.windup=0.01;game._update_enemies(0.2)
	check(game.projectiles.is_empty(),"dead flamethrower cannot cast")
	z=setup_fire();z.stun=1.0;z.windup=0.01;game._update_enemies(0.2)
	check(game.projectiles.is_empty() and z.windup>0,"stun suspends unreleased spray")
	z=setup_fire();game.operators.select("medic");check(game.operators.activate(),"medic smoke activates for cancellation regression")
	z.windup=0.01;game._update_enemies(0.2)
	check(z.windup==0 and game.projectiles.is_empty() and game.state.health==100,"smoke breaks targeting and cancels spray")
	game.operators.reset_combat()

func test_walls():
	var z:Dictionary=setup_fire();var wall:Vector2=center+Vector2(90,0)
	game.world.structures=[{"type":"wall","pos":wall,"rotation":1,"health":120.0},{"type":"wall","pos":wall+Vector2(0,48),"rotation":1,"health":120.0},{"type":"wall","pos":wall+Vector2(0,-48),"rotation":1,"health":120.0}]
	check(not game._line_clear(center,game.player_pos),"real buildable wall blocks sight")
	game._cast_zombie_fire(z,1.0)
	check(game.state.health==100 and game.projectiles.is_empty(),"wall blocks direct spray and all ground flame placement behind it")
	var outline:PackedVector2Array=game._fire_cone_points(center,Vector2.RIGHT);var clipped:bool=true
	for point in outline:clipped=clipped and point.x<wall.x
	check(clipped,"warning geometry clips to the same blocking wall")
	game.projectiles=[{"kind":"boss_pool","style":"zombie_fire","pos":wall-Vector2(20,0),"velocity":Vector2.ZERO,"life":3.0,"pulse":0.0,"radius":80.0,"damage":9.0}]
	game.player_pos=wall+Vector2(20,0);game._tick_projectiles(0.01)
	check(game.state.health==100,"ground fire cannot damage through a wall")
	game.world.structures.clear();game.projectiles.clear()

func test_bounds():
	var z:Dictionary=setup_fire(Vector2(0,220))
	for cast in range(120):game._cast_zombie_fire(z,1.0)
	check(game.projectiles.size()==3,"120 repeated casts replace the same caster's three pools")
	for caster in range(40):z.id="flamer_%d"%caster;game._cast_zombie_fire(z,1.0)
	check(game.projectiles.size()==24 and game.effects.size()<=150,"40 casters respect 24 hazard and 150 effect global caps")
	game._tick_projectiles(3.01)
	check(game.projectiles.is_empty(),"all ground flames expire after three seconds")

func test_save_compatibility():
	var z:Dictionary=setup_fire();z.max_health=450;z.health=271;z.id="saved_flamer40"
	var dead:Dictionary=enemy("flamer",center+Vector2(0,80));dead.health=0;dead.max_health=450;dead.loot_dropped=true;dead.id="dead_flamer40"
	game.zombies.append(dead)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(game._snapshot_zone()));game._restore_zone(saved)
	check(game.zombies.size()==2 and game.zombies[0].kind=="flamer" and game.zombies[1].kind=="flamer","new biological kind restores without matching a newly rolled template")
	check(game.zombies[0].health==271 and game.zombies[0].max_health==450 and game.zombies[1].health==0,"wounds and dead state survive without multiplying HP twice")
	check(game.zombies[1].loot_dropped,"restoring a dead fire zombie cannot reroll its death bag")
	saved=JSON.parse_string(JSON.stringify(game._snapshot_zone()));game._restore_zone(saved)
	check(game.zombies[0].health==271 and game.zombies[0].max_health==450,"second load stays idempotent")
	game.player_pos=center+Vector2(180,0);game.zombies[0].cooldown=0;game._update_enemies(0.01)
	check(game.zombies[0].windup>=0.65,"restored fire zombie can resume actual skill AI")
	# Old snapshots keep their actual original type even if its current spawn became a flamer.
	saved.enemies[0].kind="zombie";saved.enemies[0].zombie_health_schema=33
	game._restore_zone(saved)
	check(game.zombies[0].kind=="zombie" and game.zombies[0].health==271,"old spawn type is preserved instead of silently converting on load")

func test_spawns():
	for zone in ["dam","lab","harbor","hell","heaven"]:
		if zone in ["dam","lab","harbor"]:
			game.raid_tier="normal";game.world_seed=40871
			game._switch_raid_world(zone,true)
			check(not game.zombies.any(func(z):return z.kind=="flamer"),zone+" normal tier limits the special roster")
		game.raid_tier="no_return" if zone in ["hell","heaven"] else "confidential";game.world_seed=40871
		game._switch_raid_world(zone,true)
		var result:Dictionary={"flamers":0,"humans":0,"bosses":0,"samples":3};var legal:bool=true;var natural:bool=true
		for trial in range(3):
			game.world_seed=40871+trial*301;game._spawn_enemies()
			for z in game.zombies:
				if z.kind=="boss":result.bosses+=1
				elif RaidCatalog.is_human(z.kind):result.humans+=1
				elif z.kind=="flamer":
					result.flamers+=1
					var hp:float=90.0*float(game._combat_settings().health)*float(RaidCatalog.combat_profile("flamer",game.raid_tier).health_mult)*5.0
					natural=natural and is_equal_approx(z.max_health,hp)
					for item in z.loadout:legal=legal and GameCatalog.items()[item.id].kind not in ["gun","armor","gear"]
		spawn_counts[zone]=result
		check(result.flamers>0,zone+" generates actual fire zombies")
		check(result.humans>0 and result.bosses==int(RaidCatalog.maps()[zone].boss_count)*3,zone+" retains armed humans and every named boss")
		check(natural and legal,zone+" fire zombie inherits fivefold biological HP and biological loot only")
	check(RaidCatalog.fire_zombie_chance("hell","no_return")>RaidCatalog.fire_zombie_chance("dam","normal")*4,"high difficulty has substantially more fire casters")
