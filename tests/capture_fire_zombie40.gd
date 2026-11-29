extends "res://tests/test_combat08.gd"
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-fire40-visual")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-fire40-visual"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="normal";game.world_seed=40871;game._switch_raid_world("harbor",true);game.in_raid=true
	center=find_clear();reset_player(center+Vector2(170,0));game.world.structures.clear()
	var z:Dictionary=enemy("flamer",center);game.zombies=[z];game._update_enemies(0.01)
	game.camera.position=center+Vector2(110,0);game.camera.zoom=Vector2.ONE*1.8;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.hud.close_panels();game.hud.toast_box.hide();game.clock=5.2;game.hurt_timer=0;game.player_facing=Vector2.LEFT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	await capture("warning")
	game._cast_zombie_fire(z,1.0);z.windup=0.0;game.player_pos=center+Vector2(80,135)
	game.world.set_player_position(game.player_pos);game.hurt_timer=0
	await capture("spray")
	game.effects.clear();await capture("ground_fire")
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout;quit()
func capture(label:String):
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw()
	await create_timer(0.35).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/homeward-fire40-visual/"+label+".png")
	print("FIRE40_CAPTURE: ",label)
