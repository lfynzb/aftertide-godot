extends "res://tests/capture_world30.gd"
const HeldRenderer=preload("res://scripts/held_weapon_art.gd")
const RendererAssets=preload("res://scripts/weapon_assets.gd")
class ProfiledGame:
	extends "res://scripts/main.gd"
	var profiling:bool=false
	var timings:Dictionary={}
	var process_samples:Array=[]
	func record(key:String,elapsed:int):
		if not profiling:return
		if not timings.has(key):timings[key]={"calls":0,"total_usec":0,"max_usec":0}
		var row:Dictionary=timings[key];row.calls+=1;row.total_usec+=elapsed;row.max_usec=maxi(row.max_usec,elapsed)
		if key=="_process":process_samples.append(elapsed/1000.0)
	func _hurt_player(amount:float,ammo_tier:int=-1,hit_slot:String="vest",penetration_bonus:float=0,source_pos:Vector2=Vector2.INF):
		super._hurt_player(amount,ammo_tier,hit_slot,penetration_bonus,source_pos)
		state.health=state.max_health()
	func _process(delta):
		var begin:int=Time.get_ticks_usec()
		super._process(delta)
		record("_process",Time.get_ticks_usec()-begin)
	func _tick_game(delta):
		var begin:int=Time.get_ticks_usec()
		super._tick_game(delta)
		record("_tick_game",Time.get_ticks_usec()-begin)
	func _update_enemies(delta):
		var begin:int=Time.get_ticks_usec()
		super._update_enemies(delta)
		record("_update_enemies",Time.get_ticks_usec()-begin)
	func _tick_projectiles(delta:float):
		var begin:int=Time.get_ticks_usec()
		super._tick_projectiles(delta)
		record("_tick_projectiles",Time.get_ticks_usec()-begin)
	func _update_interaction():
		var begin:int=Time.get_ticks_usec()
		super._update_interaction()
		record("_update_interaction",Time.get_ticks_usec()-begin)
	func _update_quest():
		var begin:int=Time.get_ticks_usec()
		super._update_quest()
		record("_update_quest",Time.get_ticks_usec()-begin)
	func _enemy_combat_profile(enemy:Dictionary)->Dictionary:
		var begin:int=Time.get_ticks_usec()
		var result:Dictionary=super._enemy_combat_profile(enemy)
		record("_enemy_combat_profile",Time.get_ticks_usec()-begin)
		return result
	func _sync_enemy_defense(enemy:Dictionary):
		var begin:int=Time.get_ticks_usec()
		super._sync_enemy_defense(enemy)
		record("_sync_enemy_defense",Time.get_ticks_usec()-begin)
	func _enemy_weapon_stats(enemy:Dictionary)->Dictionary:
		var begin:int=Time.get_ticks_usec()
		var result:Dictionary=super._enemy_weapon_stats(enemy)
		record("_enemy_weapon_stats",Time.get_ticks_usec()-begin)
		return result
	func _enemy_move_toward(z:Dictionary,target:Vector2,delta:float)->Vector2:
		var begin:int=Time.get_ticks_usec()
		var result:Vector2=super._enemy_move_toward(z,target,delta)
		record("_enemy_move_toward",Time.get_ticks_usec()-begin)
		return result
	func _line_clear(a:Vector2,b:Vector2)->bool:
		var begin:int=Time.get_ticks_usec()
		var result:bool=super._line_clear(a,b)
		record("_line_clear",Time.get_ticks_usec()-begin)
		return result
	func _move(origin:Vector2,delta:Vector2,radius:float)->Vector2:
		var begin:int=Time.get_ticks_usec()
		var result:Vector2=super._move(origin,delta,radius)
		record("_move",Time.get_ticks_usec()-begin)
		return result
func run():
	var label:String="before"
	var skin_mode:String="unarmed"
	var full_attachments:bool="--full-attachments" in OS.get_cmdline_user_args()
	var skin_prepare_usec:int=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--label="):label=arg.trim_prefix("--label=")
		if arg.begins_with("--skin="):skin_mode=arg.trim_prefix("--skin=")
	var folder:String="/tmp/homeward-performance31/"+label
	DirAccess.make_dir_recursive_absolute(folder)
	game=ProfiledGame.new();game.save_directory_override=folder
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="no_return";game.world_seed=202020;game._switch_raid_world("heaven",true);game.in_raid=true
	if skin_mode!="unarmed":
		var gun:Dictionary=game.state._entry("awm",1,0);gun.ammo=5
		if skin_mode!="none":gun.weapon_skin={"id":"dragon","series":"awm_dragon","variant":"dragon","hidden":true,"wear":0.28,"uid":"performance31_dragon"}
		if full_attachments:gun.attachments={"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"extended_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}
		game.state.inventory.append(gun);game.state.equipped.weapon=gun.uid
		var prepare_begin:int=Time.get_ticks_usec();HeldRenderer.prepare(gun);skin_prepare_usec=Time.get_ticks_usec()-prepare_begin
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
	var frames:Array=[];var cold_frames:Array=[];var telemetry:Array=[];var world_us:Array=[];var actor_us:Array=[];var previous:int=Time.get_ticks_usec()
	var initial:Dictionary=memory()
	for i in range(210):
		game.focus_paused=false
		await process_frame
		var now:int=Time.get_ticks_usec()
		if i==60:game.profiling=true
		if i>=60:
			frames.append((now-previous)/1000.0);telemetry.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
			world_us.append(game.world.visual_draw_usec+game.world.canopy_draw_usec);actor_us.append(game.actors.visual_draw_usec)
		else:cold_frames.append((now-previous)/1000.0)
		previous=now
	game.profiling=false;game.set_process(false)
	var saves:Array=[]
	for i in range(5):
		var start:int=Time.get_ticks_usec();game.save_game(false);saves.append((Time.get_ticks_usec()-start)/1000.0)
	var result:Dictionary={"label":label,"map":"heaven","tier":"no_return","seed":202020,"enemies":game.zombies.size(),"hotspot_within_700":most,"sample_frames":frames.size(),"frame_intervals_ms":stats(frames),"main_process_wall_ms":stats(game.process_samples),"godot_process_telemetry_ms":stats(telemetry),"profile_inclusive":game.timings,"world_draw_usec":stats(world_us),"actor_draw_usec":stats(actor_us),"save_ms":stats(saves),"memory_before":initial,"memory_after":memory(),"window":str(root.size),"source_hashes":{}}
	result.skin_mode=skin_mode;result.full_attachments=full_attachments;result.skin_prepare_usec=skin_prepare_usec;result.skin_cache=RendererAssets.stats();result.initial60_frame_intervals_ms=stats(cold_frames)
	for file in ["main","world","world_art30","actors","audio","hud"]:result.source_hashes[file]=FileAccess.get_sha256("res://scripts/"+file+".gd")
	FileAccess.open(folder+"/performance.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("PERFORMANCE31: ",JSON.stringify(result))
	await _close_capture()
func memory()->Dictionary:
	return {"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),"material_cache":WorldArt30._textures.size(),"prop_cache":WorldArt30._props.size(),"music_cache":game.audio.music_cache.size()}
