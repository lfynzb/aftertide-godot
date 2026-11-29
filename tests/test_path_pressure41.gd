extends SceneTree
var game
var folder:String="/tmp/homeward-path41-"+str(OS.get_process_id())
var report:Dictionary={}
var failures:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	if not ok:failures.append(label);push_error(label)
func run():
	DirAccess.make_dir_recursive_absolute(folder);game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game);game.set_process(false)
	await process_frame;game.start_mode("extraction",false);game.hud.close_panels();game.raid_tier="no_return";game.world_seed=416091;game._switch_raid_world("heaven",true);game.in_raid=true;game.focus_paused=false;game.paused=false
	var living:Array=game.zombies.filter(func(z):return not RaidCatalog.is_human(str(z.kind)) and z.kind!="boss")
	var best:int=0;var center:=Vector2.ZERO
	for candidate in game.zombies:
		var point:Vector2=game._safe_actor_point(candidate.pos+Vector2(75,0),12);var count:int=0
		for listener in living:
			if listener.pos.distance_squared_to(point)<800*800 and not game._line_clear(listener.pos,point):count+=1
		if count>best:best=count;center=point
	game.player_pos=center;game.zombies=living;var original:Array=living.duplicate(true)
	var samples:Array=[];var path_changes:int=0
	for frame in range(300):
		var before:Dictionary={}
		for z in game.zombies:before[str(z.id)]=z.get("repath",0)
		game.state.health=300;game.hurt_timer=0
		var start:int=Time.get_ticks_usec();game._emit_noise(center,1450.0)
		if "--legacy-noise-loop" in OS.get_cmdline_user_args():
			for z in game.zombies:
				if z.get("heard_left",0)>0:z.repath=0.0
		game._update_enemies(1.0/60.0);samples.append((Time.get_ticks_usec()-start)/1000.0)
		for z in game.zombies:
			if float(z.get("repath",0))>=0.59 and float(before.get(str(z.id),0))>=0.59:path_changes+=1
		game._tick_projectiles(1.0/60);game.effects.clear()
		if frame%30==0:await process_frame
	samples.sort();report={"median_ms":samples[150],"p95_ms":samples[285],"max_ms":samples.back(),"natural_biological_enemies":living.size(),"behind_wall_within800":best,"center":[center.x,center.y],"repeated_paths_on_adjacent_frames":path_changes}
	# Semantic check: new moving sounds still redirect hearing and its path.
	game.zombies=original;var witness:Dictionary={}
	for z in original:
		if z.pos.distance_to(center)<600:witness=z;break
	check(not witness.is_empty(),"hearing witness exists")
	if not witness.is_empty():
		game._emit_noise(center,1450);witness.repath=0.45;game._emit_noise(center,1450)
		if game.has_method("_noise_path_should_refresh"):check(is_equal_approx(witness.repath,0.45),"repeated stationary shots preserve path cooldown")
		check(witness.heard_pos==center and is_equal_approx(witness.heard_left,2.6),"sound position and bounded raid search duration still refresh")
		witness.repath=0.45;game._emit_noise(center+Vector2(128,0),1600)
		check(witness.repath==0 and witness.heard_pos==center+Vector2(128,0),"new remote sound redirects path immediately")
	report.navigation_queries=game.get("navigation_query_count");report.legacy_noise_loop="--legacy-noise-loop" in OS.get_cmdline_user_args();report.failures=failures;FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "));print("PATH41_RESULT ",JSON.stringify(report)," ",folder)
	for v in game.audio.voices+game.audio.music_players:v.stop();v.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free();await create_timer(.25).timeout;quit(0 if failures.is_empty() else 1)
