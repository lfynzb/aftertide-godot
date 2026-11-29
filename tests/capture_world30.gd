extends "res://tests/capture_world20.gd"
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual30")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual30"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	await capture("base",Vector2(800,580),0.9)
	var pairs:Array=[["dam","military"],["lab","research"],["harbor","launch"],["hell","church"],["heaven","graveyard"]]
	if "--preview" in OS.get_cmdline_user_args():pairs=[["harbor","launch"]]
	for pair in pairs:
		game.raid_tier="black";game._switch_raid_world(pair[0],true);game.in_raid=true;game.zombies.clear();game.effects.clear();game.projectiles.clear()
		for b in game.world.buildings:
			if b.get("feature","")!=pair[1]:continue
			var r:Rect2=b.rect
			game.player_pos=Vector2(r.get_center().x,r.end.y+110)
			await capture(pair[0]+"_exterior",r.get_center()+Vector2(0,60),1.12)
			game.player_pos=Vector2(r.get_center().x,r.end.y+24)
			await capture(pair[0]+"_interior",r.get_center()+Vector2(0,12),1.18)
	if "--preview" in OS.get_cmdline_user_args():await _close_capture();return
	game._switch_raid_world("harbor",true);game.in_raid=true
	var z:Dictionary=prepare("stalker");game._update_enemies(0.01)
	await capture("stalker_warning",arena+Vector2(120,0),1.45)
	game._update_enemies(0.6);game._update_enemies(0.24)
	await capture("stalker_rush",arena+Vector2(120,0),1.45)
	z=prepare("boss");z.boss_variant="captain";z.health=90;z.max_health=500;z.attack_counter=2
	game._update_boss(z,0.01,game._combat_settings());z.phase*=0.4
	await capture("boss_phase3_warning",arena+Vector2(120,0),1.1)
	game._update_boss(z,1.6,game._combat_settings());game._tick_projectiles(0.8)
	await capture("boss_phase3_wave",arena+Vector2(110,0),1.1)
	z=prepare("brute");z.health=3000;z.max_health=3000
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	var gun:Dictionary=game.state._entry("akm",1,0);gun.ammo=30;gun.weapon_skin={"id":"vulcan","series":"akm_vulcan","variant":"halo","hidden":true,"wear":0.02,"uid":"capture30_skin"}
	game.state.inventory.append(gun);game.state.equipped.weapon=gun.uid;game.player_facing=Vector2.LEFT;game.cooldown=0
	game._attack()
	await capture("vulcan_appearance",arena+Vector2(120,0),1.6)
	await _close_capture()
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.clock=5.2;game.hurt_timer=0;game.player_facing=Vector2.LEFT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw();game.operators.queue_redraw()
	await create_timer(0.25).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/30_"+label+".png");print("CAPTURE30: ",label)
