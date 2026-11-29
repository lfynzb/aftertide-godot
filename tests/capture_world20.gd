extends "res://tests/capture_world12.gd"
var arena:=Vector2(2820,1140)
var poi_report:Array=[]
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual20")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual20"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="black";game._switch_raid_world("harbor",true);game.in_raid=true
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["weapon","scar_h"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var item:Dictionary=game.state._entry(pair[1],1,5);item.upgrade=50;item.progression_version=1;GameCatalog.normalize_enhancement(item);item.grid_x=-1;item.grid_y=-1
		if pair[0]=="weapon":item.ammo=20
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	var z:Dictionary=prepare("brute");game._update_enemies(0.01);z.windup=0.55
	await capture("brute_warning",arena+Vector2(120,0),1.5)
	game._update_enemies(0.6);game._update_enemies(0.22)
	await capture("brute_airborne",arena+Vector2(120,0),1.5)
	z=prepare("binder");game._update_enemies(0.01)
	await capture("binder_warning",arena+Vector2(120,0),1.5)
	game._update_enemies(1.1);game._tick_projectiles(0.30)
	await capture("binder_projectile",arena+Vector2(120,0),1.5)
	z=prepare("bombardier");game._update_enemies(0.01);game._update_enemies(1.3);game.player_pos+=Vector2(0,-145)
	await capture("bombardier",arena+Vector2(120,0),1.4)
	z=prepare("herald")
	for pair in [["zombie",Vector2(90,70)],["runner",Vector2(120,-80)],["brute",Vector2(-80,-55)]]:game.zombies.append(entity(pair[0],arena+pair[1]))
	game._update_enemies(0.01);game._update_enemies(1.3)
	z.windup=0.7
	await capture("herald_rally",arena+Vector2(100,0),1.15)
	z=prepare("boss");z.boss_variant="seraph";z.boss_action="dual_barrage";z.shot_dir=Vector2.RIGHT;z.burst_total=8;z.burst_left=8;z.phase=0.8;z.phase_max=1
	game._sync_enemy_defense(z);z.shield=z.shield_max
	game._fire_boss_pair(z);game._tick_projectiles(0.28)
	await capture("boss_energy",arena+Vector2(110,0),1.35)
	for pair in [["dam","military"],["lab","research"],["harbor","launch"],["hell","church"],["heaven","graveyard"]]:
		game.raid_tier="black";game._switch_raid_world(pair[0],true);game.in_raid=true;game.zombies.clear();game.effects.clear();game.projectiles.clear()
		for b in game.world.buildings:
			if not b.has("feature"):continue
			var r:Rect2=b.rect;poi_report.append({"map":pair[0],"feature":b.feature,"name":b.label,"center":[r.get_center().x,r.get_center().y]})
			if b.feature==pair[1]:
				game.player_pos=Vector2(r.get_center().x,r.end.y+26)
				await capture(pair[0]+"_"+pair[1],r.get_center()+Vector2(0,12),1.18)
	FileAccess.open("/tmp/homeward-visual20/pois.json",FileAccess.WRITE).store_string(JSON.stringify(poi_report,"\t"))
	await benchmark20()
	await _close_capture()
func entity(kind:String,p:Vector2)->Dictionary:
	return {"id":"visual20_"+kind+str(p),"kind":kind,"pos":p,"home":p,"health":500.0,"max_health":500.0,"shield":0.0,"shield_max":0.0,"shield_regen":0.0,"alert":8.0,"cooldown":0.0,"stun":0.0,"facing":Vector2.RIGHT,"path":[],"repath":0.0,"wander":0.0,"windup":0.0,"phase":0.0,"leashing":false,"territory_radius":1000.0,"boss_action":"idle","phase_max":1.0,"attack_counter":0,"charge_time":0.0,"loadout":[],"loot_dropped":false,"last_seen_pos":game.player_pos,"strafe_sign":1.0,"tactic_timer":2.0,"search_time":3.0}
func prepare(kind:String)->Dictionary:
	game.player_pos=arena+Vector2(240,0);game.state.health=100;game.state.shield=100;game.hurt_timer=0;game.effects.clear();game.projectiles.clear();game.operators.reset_combat()
	var z:Dictionary=entity(kind,arena);game.zombies=[z];return z
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.clock=5.2;game.hurt_timer=0;game.player_facing=Vector2.LEFT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw();game.operators.queue_redraw()
	await create_timer(0.25).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/20_"+label+".png");print("CAPTURE20: ",label)
func benchmark20():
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
	var frame_ms:Array=[];var cpu_ms:Array=[];var previous:int=Time.get_ticks_usec()
	for i in range(180):
		game.state.health=100000;game.focus_paused=false
		await process_frame
		var now:int=Time.get_ticks_usec()
		if i>=30:frame_ms.append((now-previous)/1000.0);cpu_ms.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
		previous=now
	game.set_process(false);game.state.health=100
	var result:Dictionary={"map":"heaven","tier":"no_return","seed":202020,"enemies":game.zombies.size(),"hotspot_within_700":most,"sample_frames":150,"frame_ms":stats(frame_ms),"process_ms":stats(cpu_ms),"window":str(root.size),"method":"Native main._process, first30 of180 frames discarded; test subclass restores player HP immediately after real damage calculation to avoid ending the benchmark; active real enemies."}
	FileAccess.open("/tmp/homeward-visual20/performance.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"));print("PERFORMANCE20: ",JSON.stringify(result))
	await capture("heaven_stress",game.player_pos,1.0)
