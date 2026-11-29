extends SceneTree
## Deterministic five-minute high-tier combat replay. All player data is isolated.
## The bot is kept alive to measure long sessions, not to test combat balance.
var game
var folder:String="/tmp/homeward-late41-"+str(OS.get_process_id())
var report:Dictionary={"stages":[],"duration_simulated_seconds":300,"dt":0.05,"fixture":"heaven/no_return seed 416091; natural enemies, actual shots, reloads, drops; invulnerable measurement bot; relocates between encounters"}
var target:Dictionary={}
var elapsed:float=0
var ai_times:Array=[]
var shot_times:Array=[]
var tick_times:Array=[]
var hud_times:Array=[]
var nearest_timer:float=0
var relocation_timer:float=0
var shots:int=0
var reloads:int=0
func _initialize():call_deferred("run")
func stats(values:Array)->Dictionary:
	if values.is_empty():return {}
	values.sort();return {"median_ms":values[values.size()/2],"p95_ms":values[int(values.size()*.95)],"max_ms":values.back(),"samples":values.size()}
func measure_stage():
	var row:Dictionary={"seconds":elapsed,"kills":game.kills,"alive":game.zombies.filter(func(e):return e.health>0).size(),"corpses":game.corpses.size(),"bags":game.world.objects.filter(func(o):return o.get("dynamic_loot",false)).size(),"projectiles":game.projectiles.size(),"effects":game.effects.size(),"shots":shots,"reloads":reloads,"nodes":root.get_tree().get_node_count(),"memory_mb":OS.get_static_memory_usage()/1048576.0,"ai":stats(ai_times),"shots_cpu":stats(shot_times),"tick":stats(tick_times),"hud":stats(hud_times),"actor_draw_ms":game.actors.visual_draw_usec/1000.0,"world_draw_ms":game.world.visual_draw_usec/1000.0}
	report.stages.append(row);print("LATE41_STAGE ",JSON.stringify(row));ai_times.clear();shot_times.clear();tick_times.clear();hud_times.clear()
func choose_target():
	target={};var best:float=INF
	for z in game.zombies:
		if z.health<=0 or z.get("leashing",false):continue
		var distance:float=game.player_pos.distance_squared_to(z.pos)
		if distance<best and game._line_clear(game.player_pos,z.pos):best=distance;target=z
	if (target.is_empty() or best>1000*1000) and relocation_timer<=0:
		for z in game.zombies:
			if z.health<=0:continue
			game.player_pos=game._safe_actor_point(z.pos+Vector2(180,0),12);target=z;relocation_timer=4.0;break
func run():
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	await process_frame;game.start_mode("extraction",false);game.hud.close_panels();game.raid_tier="no_return";game.world_seed=416091;game._switch_raid_world("heaven",true);game.in_raid=true;game.focus_paused=false;game.paused=false;game.rng.seed=416091
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["weapon","scar_h"],["secondary","awm"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var e:Dictionary=game.state._entry(pair[1],1,0);e.upgrade=100;GameCatalog.normalize_enhancement(e);e.ammo_rarity=5;e.ammo=GameCatalog.weapon_stats(e).get("magazine",0);e.grid_x=-1;e.grid_y=-1;game.state.inventory.append(e);game.state.equipped[pair[0]]=e.uid
	game.state.skills.health=20;game.state.health=300
	game.state.add_item("ammo_556",1000,5);game.state.add_item("ammo_762",1000,5)
	for voice in game.audio.music_players:voice.stop();voice.stream=null
	game.audio.music_cache.clear();game.audio.set_process(false)
	var began:int=Time.get_ticks_msec()
	for frame in range(6000):
		var begin:int=Time.get_ticks_usec();elapsed=(frame+1)*0.05;game.clock=elapsed;game.focus_paused=false;game.state.health=300;game.hurt_timer=maxf(0,game.hurt_timer-.05);game.cooldown=maxf(0,game.cooldown-.05);relocation_timer-=.05
		if frame%4==0:choose_target()
		if not target.is_empty():
			game.player_facing=game.player_pos.direction_to(target.pos)
			game.player_pos=game._move(game.player_pos,game.player_facing*3 if game.player_pos.distance_to(target.pos)>230 else Vector2.ZERO,12)
		var gun:Dictionary=game.state.get_active_weapon()
		if game.reload_timer>0:
			game.reload_timer=maxf(0,game.reload_timer-.05)
			if game.reload_timer==0:game._finish_reload()
		elif not target.is_empty() and game.cooldown<=0:
			if gun.ammo<=0 and game.state.ammo_available(gun)<30:game.state.add_item(str(GameCatalog.weapon_stats(gun).ammo_type),300,5)
			var start:int=Time.get_ticks_usec();game._attack();shot_times.append((Time.get_ticks_usec()-start)/1000.0);shots+=1
			if game.reload_timer>0:reloads+=1
		var start:int=Time.get_ticks_usec();game._update_enemies(.05);ai_times.append((Time.get_ticks_usec()-start)/1000.0)
		game._tick_projectiles(.05);game.state.tick(.05,false,false);game._update_interaction()
		for i in range(game.effects.size()-1,-1,-1):
			game.effects[i].life-=.05
			if game.effects[i].life<=0:game.effects.remove_at(i)
		game.camera.position=game.player_pos;game.world.set_player_position(game.player_pos)
		if frame%3==0:
			start=Time.get_ticks_usec();game.hud.refresh(.16);hud_times.append((Time.get_ticks_usec()-start)/1000.0)
		tick_times.append((Time.get_ticks_usec()-begin)/1000.0)
		if "--realtime" in OS.get_cmdline_user_args():
			game.actors.queue_redraw();await create_timer(.05).timeout
		elif frame%15==0:
			game.actors.queue_redraw();await process_frame
		if (frame+1)%600==0:measure_stage()
	report.wall_seconds=(Time.get_ticks_msec()-began)/1000.0;report.saved_contents_before=game.world.objects.filter(func(o):return o.get("dynamic_loot",false)).size()
	game.save_game(false);game.load_game();report.saved_contents_after=game.world.objects.filter(func(o):return o.get("dynamic_loot",false)).size()
	report.save_roundtrip_keeps_all_bags=report.saved_contents_before==report.saved_contents_after
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "));print("LATE41_REPORT ",folder)
	for v in game.audio.voices+game.audio.music_players:v.stop();v.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free();await create_timer(.25).timeout;quit()
