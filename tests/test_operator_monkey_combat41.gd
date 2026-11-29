extends "res://tests/test_combat08.gd"
var folder:String="/tmp/homeward-monkey-combat41-"+str(OS.get_process_id())
func setup_clone(body_offset:Vector2=Vector2(0,260)):
	reset_player(center);game.in_raid=true;game.paused=false;game.raid_tier="normal";game.operators.select("monkey");game.operators.reset_combat()
	check(game.operators.activate(),"clone actually activates")
	game.player_pos=center+body_offset;game.zombies.clear()
func run():
	DirAccess.make_dir_recursive_absolute(folder);game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game);game.set_process(false)
	await process_frame;game.start_mode("extraction",false);game.hud.close_panels();game._switch_raid_world("harbor",true);game.in_raid=true;center=find_clear();game.raid_tier="normal"
	check(game.world.is_walkable(center,240),"clear real-map arena")
	setup_clone();var original_position:Vector2=game.player_pos;var body_health:float=game.state.health
	var z:Dictionary=enemy("zombie",center+Vector2(24,0));game.zombies=[z];var hp:float=game.operators.decoy_health;game._update_enemies(.01)
	check(game.operators.decoy_health<hp and game.state.health==body_health,"ordinary melee damages clone and not hidden distant body")
	check(game.player_pos==original_position,"AI target selection never changes player position")
	check(z.last_seen_pos==center and z.get("target_decoy",false),"AI tracks clone while real body is invisible")
	setup_clone();z=enemy("gunner",center+Vector2(200,0));z.loadout=[gun_entry("mp5")];game.zombies=[z];game._update_enemies(.01)
	check(z.aim_point==center and z.windup>0,"gunner aims at clone instead of hidden body")
	game._update_enemies(float(z.windup)+.01);check(not game.projectiles.is_empty(),"gunner actually fires at clone")
	hp=game.operators.decoy_health
	for i in range(25):game._tick_projectiles(.02)
	check(game.operators.decoy_health<hp and game.state.health==100,"actual enemy projectiles damage clone independently")
	setup_clone();game.projectiles=[{"kind":"bullet","pos":center-Vector2(40,0),"velocity":Vector2(400,0),"life":1.0,"radius":4.0,"damage":8.0}];hp=game.operators.decoy_health;game._tick_projectiles(.1)
	check(game.projectiles.is_empty() and game.operators.decoy_health<hp,"bullet is consumed by clone")
	setup_clone(Vector2(15,0));game.projectiles=[{"kind":"boss_blast","pos":center,"velocity":Vector2.ZERO,"life":.01,"radius":80.0,"damage":8.0}];hp=game.operators.decoy_health;game._tick_projectiles(.02)
	check(game.operators.decoy_health<hp and game.state.health<100,"AoE can hurt both clone and nearby real body")
	for kind in ["boss_beam","judgment_ring","boss_pool","surge_wave"]:
		setup_clone();var shot:Dictionary={"kind":kind,"pos":center-Vector2(100,0),"velocity":Vector2.ZERO,"life":.01,"damage":8.0,"radius":200.0,"color":Color.WHITE,"direction":Vector2.RIGHT,"length":400.0,"inner_radius":20.0,"pulse":0.0,"delay":0.0,"speed":200.0,"gap_angle":PI,"gap_half":.2,"hit":false,"max_radius":400.0}
		if kind=="boss_beam":shot.radius=15.0
		if kind=="boss_pool":shot.pos=center;shot.life=3.0
		if kind=="surge_wave":shot.radius=90.0;shot.life=3.0
		game.projectiles=[shot];hp=game.operators.decoy_health;game._tick_projectiles(.1)
		check(game.operators.decoy_health<hp,"clone can be hit by "+kind)
	setup_clone();z=enemy("boss",center+Vector2(220,0));z.home=center;z.territory_radius=700;z.boss_variant="satan";game.zombies=[z];game._update_boss(z,.01,game._combat_settings())
	check(z.aim_point==center and z.phase>0 and not z.get("leashing",false),"Boss selects visible clone even when body concealed")
	setup_clone();z=enemy("zombie",center-Vector2(100,0));game.world.structures.append({"type":"wall","pos":center-Vector2(50,0),"rotation":1,"opened":false})
	check(not game._enemy_targets_decoy(z),"solid wall prevents seeing clone")
	hp=game.operators.decoy_health;game._hurt_decoy_sweep(z.pos,center+Vector2(100,0),20,10)
	check(game.operators.decoy_health==hp,"wall blocks beam hitting clone")
	game.world.structures.clear();game.operators.decoy_health=1;game._hurt_decoy(100);check(not game.operators.decoy_active(),"destroyed clone stops attracting AI")
	check(not game._enemy_targets_decoy(z),"dead clone immediately excluded from perception")
	FileAccess.open(folder+"/results.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"  "));print("MONKEY_COMBAT41 ",checks," checks / ",failures," failures ",folder)
	for v in game.audio.voices+game.audio.music_players:v.stop();v.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free();await create_timer(.25).timeout;quit(1 if failures else 0)
