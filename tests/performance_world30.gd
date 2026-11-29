extends "res://tests/capture_world30.gd"
class ImmortalGame:
	extends "res://scripts/main.gd"
	func _hurt_player(amount:float,ammo_tier:int=-1,hit_slot:String="vest",penetration_bonus:float=0,source_pos:Vector2=Vector2.INF):
		super._hurt_player(amount,ammo_tier,hit_slot,penetration_bonus,source_pos)
		state.health=state.max_health()
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual30")
	game=ImmortalGame.new();game.save_directory_override="/tmp/homeward-visual30/performance"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="no_return";game.world_seed=202020;game._switch_raid_world("heaven",true);game.in_raid=true
	var best:Vector2=game.world.spawn_position;var most:int=0
	for z in game.zombies:
		var count:int=0
		for other in game.zombies:
			if other.pos.distance_squared_to(z.pos)<700*700:count+=1
		if count>most:most=count;best=z.pos
	game.player_pos=game._safe_point(best);game.camera.position=game.player_pos;game.zoom_target=1;game.camera.zoom=Vector2.ONE
	for z in game.zombies:
		if z.pos.distance_to(game.player_pos)<1000:z.alert=8
	game.hud.close_panels();game.focus_paused=false;game.set_process(true)
	var frame_ms:Array=[];var cpu_ms:Array=[];var world_us:Array=[];var actor_us:Array=[];var previous:int=Time.get_ticks_usec()
	for i in range(210):
		game.focus_paused=false
		await process_frame
		var now:int=Time.get_ticks_usec()
		if i>=60:
			frame_ms.append((now-previous)/1000.0);cpu_ms.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
			world_us.append(game.world.visual_draw_usec+game.world.canopy_draw_usec);actor_us.append(game.actors.visual_draw_usec)
		previous=now
	game.set_process(false)
	var result:Dictionary={"map":"heaven","tier":"no_return","seed":202020,"enemies":game.zombies.size(),"hotspot_within_700":most,"sample_frames":150,"frame_ms":stats(frame_ms),"process_ms":stats(cpu_ms),"world_draw_usec":stats(world_us),"actor_draw_usec":stats(actor_us),"window":str(root.size),"materials":WorldArt30._textures.size(),"props":WorldArt30._props.size(),"method":"Native main._process with3.0 material/prop caches, first60 of210 frames discarded; test subclass restores HP after real damage, keeping live AI, projectiles, effects, rain and audio active."}
	FileAccess.open("/tmp/homeward-visual30/performance.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"));print("PERFORMANCE30: ",JSON.stringify(result))
	await capture("heaven_stress",game.player_pos,1.0)
	await _close_capture()
