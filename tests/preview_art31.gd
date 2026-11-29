extends "res://tests/test_ui_30.gd"
func run()->void:
	test_dir="/tmp/homeward-art31-preview-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	game.start_profile(1,false,"光效验证");game.expedition.credits=1900000000
	var gun:Dictionary=stored("awm",0)
	var skin:Dictionary=game.expedition.skins._new_instance("awm_dragon","dragon",.001,"fixture");game.apply_skin(str(gun.uid),str(skin.uid));await frame()
	var ui=game.hud.base_ui;ui.skin_ui.series="awm_dragon";ui.skin_ui.variant="dragon";ui.skin_ui.gun_uid=str(gun.uid);ui.skin_ui.skin_uid=str(skin.uid)
	await nav("skins");await frame();await create_timer(.2).timeout
	for t in [0.0,1.2,2.4]:
		ui.skin_ui.preview.animation_time=t;ui.skin_ui.preview.queue_redraw();await create_timer(.08).timeout;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://screenshots/31_preview_dragon_%d.png"%roundi(t*10))
	var parts:Dictionary={}
	for id in game.state.catalog:
		var data:Dictionary=game.state.catalog[id]
		if data.get("kind","")=="attachment" and GameCatalog.compatible_attachment(gun,id):parts[str(data.slot)]=id
	for slot in parts:
		var part:Dictionary=stored(str(parts[slot]),3);game.install_gunsmith_attachment(str(gun.uid),str(part.uid))
	ui.gunsmith_ui.gun_uid=str(gun.uid);await nav("gunsmith");await create_timer(.2).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/31_preview_gunsmith.png")
	game.receive_external_item("warehouse",str(gun.uid),Vector2i(-1,-1),false,"weapon");await frame();game.hud.close_panels();game.hud.visible=false
	game.camera.zoom=Vector2(4,4);game.camera.position=game.player_pos;game.camera.rotation=0
	for direction in [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]:
		game.player_facing=direction;game.clock+=1.1;game.actors.queue_redraw();await create_timer(.15).timeout;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://screenshots/31_preview_held_%d.png"%roundi(direction.angle()*100))
	print("ART31_PREVIEW_DONE ",WeaponAssets.stats())
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit()
