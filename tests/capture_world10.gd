extends SceneTree
var game
func _initialize():call_deferred("run")
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-capture10")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-capture10"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	for pair in [["weapon","awm"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var item:Dictionary=game.state._entry(pair[1],1,4);item.grid_x=-1;item.grid_y=-1
		if GameCatalog.items()[pair[1]].kind=="gun":item.ammo=int(GameCatalog.weapon_stats(item).magazine)
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	game.in_raid=true;game.raid_tier="normal"
	for zone in ["dam","lab","harbor"]:
		game._switch_raid_world(zone,true);game.in_raid=true
		var bosses:Array=[]
		for z in game.zombies:
			if z.kind=="boss":bosses.append(z)
		for boss in bosses:
			game.zombies=[boss];game.effects.clear();game.projectiles.clear()
			for i in range(24):
				var p:Vector2=boss.pos+Vector2.from_angle(i*TAU/24)*230
				if game.world.is_walkable(p,16) and game._line_clear(boss.pos,p):game.player_pos=p;break
			boss.alert=8;boss.cooldown=0;boss.stun=0
			game._update_boss(boss,0.01,game._combat_settings());boss.phase=float(boss.phase_max)*0.48
			if boss.boss_variant in ["toxic","artillery"]:
				game._update_boss(boss,1.2,game._combat_settings())
				for shot in game.projectiles:shot.life=0.65
			await capture(str(boss.boss_variant),boss.pos.lerp(game.player_pos,0.4),1.3)
			if boss.boss_variant=="toxic":
				game._tick_projectiles(0.7);game.state.health=100
				await capture("toxic_residue",boss.pos.lerp(game.player_pos,0.4),1.3)
		game.zombies.clear();game.projectiles.clear();game.effects.clear()
		var overview:Vector2={"dam":Vector2(3340,2690),"lab":Vector2(3900,2480),"harbor":Vector2(3940,3550)}[zone]
		game.player_pos=game._safe_point(overview)
		await capture(zone+"_expanded",overview,0.72)
	game.world.generate_zone("training");game.player_pos=game.world.spawn_position;game.zombies.clear();game.projectiles.clear();game.in_raid=false
	await capture("training",Vector2(800,560),0.87)
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout;quit()
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0
	game.clock=5.2;game.hurt_timer=0;game.lighting.color=Color.WHITE;game.player_facing=Vector2.RIGHT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw()
	await create_timer(0.3).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/10_"+label+".png")
	print("CAPTURE10: ",label)
