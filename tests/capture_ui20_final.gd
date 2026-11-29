extends "res://tests/test_ui_20.gd"
func run()->void:
	test_dir="/tmp/homeward-ui20-final-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	game.hud.toggle_panel("settings");await frame();await sizes("settings")
	check(game.hud.settings_return_panel=="intro","settings original page")
	game.hud._close_settings();await frame()
	var key:=InputEventKey.new();key.physical_keycode=KEY_0;key.shift_pressed=true;key.pressed=true;game._unhandled_input(key);await frame();await sizes("test_auth")
	game.hud._test_authenticate("aftertide-dev");await frame();await sizes("test_verified")
	await open_panel("controls");await sizes("controls")
	game.start_mode("extraction",false);await frame();await open_panel("difficulty");await sizes("raid_rules")
	check(texts("行动档位说明") and texts("炼狱与天穹"),"rules accurately describe current five maps")
	print("UI20_FINAL_%s: %d checks"%["FAILED" if failed else "OK",checks])
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
