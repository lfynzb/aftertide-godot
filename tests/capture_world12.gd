extends "res://tests/capture_world11.gd"
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual12")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual12"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="normal";game._switch_raid_world("dam",true);game.in_raid=true
	game.world.raid_tier="normal";game.extraction_points=game.world.get_extraction_points("normal")
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["weapon","m4a1"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","military_pack"]]:
		var item:Dictionary=game.state._entry(pair[1],1,3);item.upgrade=19;item.progression_version=1;GameCatalog.normalize_enhancement(item);item.grid_x=-1;item.grid_y=-1
		if pair[0]=="weapon":item.ammo=30
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	var guard:Dictionary=game.zombies[0].duplicate(true)
	game.zombies.clear();game.effects.clear();game.projectiles.clear()
	for i in range(game.extraction_points.size()):
		var point:Dictionary=game.extraction_points[i]
		game.extraction_point=point.pos;game.extraction_target_id=point.id;game.player_pos=point.pos
		game.extraction_progress=2.5 if i==1 else 0
		await capture("exit_"+str(i+1),game.player_pos,1.0)
	_store_points()
	if "--exits-only" in OS.get_cmdline_user_args():
		await _close_capture();return
	game.extraction_progress=0;game.player_pos=game.world.spawn_position;game.operators.select("medic")
	game.paused=false;game.focus_paused=false;game.operators.activate()
	guard.id="visual_guard12";guard.pos=game.player_pos+Vector2(220,0);guard.home=guard.pos;guard.last_seen_pos=game.player_pos;guard.kind="gunner";guard.alert=8;guard.windup=0;guard.cooldown=0;guard.health=500;guard.max_health=500
	guard.loadout=RaidCatalog.enemy_loadout("gunner","dam","normal",game.rng);game.zombies=[guard]
	game._update_enemies(0.1)
	await capture("medic_concealed",game.player_pos+Vector2(45,0),1.5)
	game.cooldown=0;game.player_facing=Vector2.RIGHT;game._attack();game._update_enemies(0.01)
	await capture("medic_revealed",game.player_pos+Vector2(45,0),1.5)
	game.zombies.clear();game.effects.clear();game.projectiles.clear();game.attack_anim=0
	game.operators.select("weichong");game.player_pos=game.world.spawn_position;game.operators.activate(Vector2.UP)
	await capture("weichong",game.player_pos,1.8)
	await _close_capture()
func _store_points():
	var report:Dictionary={"map":"dam","tier":"normal","extractions":[]}
	for point in game.extraction_points:report.extractions.append({"id":point.id,"name":point.name,"pos":[point.pos.x,point.pos.y]})
	FileAccess.open("/tmp/homeward-visual12/world.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
func _close_capture():
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout;quit()
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.clock=5.2;game.hurt_timer=0;game.player_facing=Vector2.RIGHT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw();game.operators.queue_redraw()
	await create_timer(0.3).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/12_"+label+".png");print("CAPTURE12: ",label)
