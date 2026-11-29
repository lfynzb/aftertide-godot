extends SceneTree
var game
var perf:Dictionary={}
func _initialize():call_deferred("run")
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual11")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual11"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["weapon","compound_bow"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var item:Dictionary=game.state._entry(pair[1],1,5);item.upgrade=80;item.progression_version=1;GameCatalog.normalize_enhancement(item);item.grid_x=-1;item.grid_y=-1
		if GameCatalog.items()[pair[1]].kind=="gun":item.ammo=int(GameCatalog.weapon_stats(item).magazine)
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	game.in_raid=true;game.raid_tier="no_return"
	for zone in ["hell","heaven"]:
		game._switch_raid_world(zone,true);game.in_raid=true
		var bosses:Array=[]
		for z in game.zombies:
			if z.kind=="boss" and z.boss_variant in ["inferno","sentinel","storm","seraph"]:bosses.append(z)
		var seen:Dictionary={}
		for boss in bosses:
			if seen.has(boss.boss_variant):continue
			seen[boss.boss_variant]=true
			game.zombies=[boss];game.effects.clear();game.projectiles.clear()
			for i in range(24):
				var p:Vector2=boss.pos+Vector2.from_angle(i*TAU/24)*245
				if game.world.is_walkable(p,16) and game._line_clear(boss.pos,p):game.player_pos=p;break
			boss.alert=8;boss.cooldown=0;boss.stun=0;boss.attack_counter=0
			game._update_boss(boss,0.01,game._combat_settings());boss.phase=float(boss.phase_max)*0.5
			if boss.boss_variant in ["inferno","sentinel","storm"]:game._update_boss(boss,1.1,game._combat_settings())
			await capture(boss.boss_variant,boss.pos.lerp(game.player_pos,0.4),1.2)
		game.zombies.clear();game.projectiles.clear();game.effects.clear()
		var overview:Vector2=Vector2(3900,1740) if zone=="hell" else Vector2(3500,1740)
		game.player_pos=game._safe_point(overview);await capture(zone,overview,0.8)
	game.world.generate_zone("dungeon",11142);game.player_pos=game.world.spawn_position;game.zombies.clear();game.in_raid=false
	await capture("dungeon",Vector2(1100,800),0.59)
	await benchmark_heaven()
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout;quit()
func benchmark_heaven():
	game.raid_tier="no_return";game.world_seed=11142;game._switch_raid_world("heaven",true);game.in_raid=true
	var best:Vector2=game.world.spawn_position;var most:int=0
	for z in game.zombies:
		var count:int=0
		for other in game.zombies:
			if other.pos.distance_squared_to(z.pos)<700*700:count+=1
		if count>most:most=count;best=z.pos
	game.player_pos=game._safe_point(best);game.camera.position=game.player_pos;game.zoom_target=1.0;game.camera.zoom=Vector2.ONE
	for z in game.zombies:
		if z.pos.distance_to(game.player_pos)<1000:z.alert=8
	game.hud.close_panels();game.focus_paused=false;game.set_process(true)
	var frame_ms:Array=[];var actor_us:Array=[];var terrain_us:Array=[];var cpu_ms:Array=[]
	var previous:int=Time.get_ticks_usec()
	for i in range(240):
		game.state.health=100000;game.focus_paused=false
		await process_frame
		var now:int=Time.get_ticks_usec()
		if i>=40:
			frame_ms.append((now-previous)/1000.0);actor_us.append(game.actors.visual_draw_usec);terrain_us.append(game.world.visual_draw_usec+game.world.canopy_draw_usec);cpu_ms.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
		previous=now
	game.set_process(false);game.state.health=100
	var active:int=0
	for z in game.zombies:
		if z.pos.distance_to(game.player_pos)<1100:active+=1
	perf={"map":"heaven","tier":"no_return","seed":11142,"total_enemies":game.zombies.size(),"enemies_within_1100":active,"hotspot_within_700_initial":most,"frames_sampled":frame_ms.size(),"frame_ms":stats(frame_ms),"godot_process_ms":stats(cpu_ms),"actor_draw_usec":stats(actor_us),"world_draw_usec":stats(terrain_us),"window":str(root.size),"renderer":"Compatibility OpenGL / Apple M4","method":"Actual native main._process for240 frames; first40 discarded; health replenished to avoid ending stress scene; hot spot chosen by local enemy density."}
	FileAccess.open("/tmp/homeward-visual11/performance.json",FileAccess.WRITE).store_string(JSON.stringify(perf,"\t"))
	print("PERFORMANCE11: ",JSON.stringify(perf));await capture("heaven_stress",game.player_pos,1.0)
func stats(values:Array)->Dictionary:
	values.sort();return {"median":values[int(values.size()*0.5)],"p95":values[mini(values.size()-1,int(values.size()*0.95))],"max":values.back()}
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.clock=5.2;game.hurt_timer=0;game.player_facing=Vector2.RIGHT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw()
	await create_timer(0.3).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/11_"+label+".png");print("CAPTURE11: ",label)
