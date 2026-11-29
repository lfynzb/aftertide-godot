extends "res://tests/test_ui_31.gd"
func run()->void:
	test_dir="/tmp/homeward-menu32-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	for page_id in ["home","modes","profiles"]:
		game.hud.open_menu_page(page_id);await frame();await create_timer(.12).timeout;await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("res://screenshots/32_preview_menu_"+page_id+".png")
	print("MENU32_PREVIEW_OK")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit()
