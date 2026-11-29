extends "res://tests/test_ui_20.gd"
func run()->void:
	test_dir="/tmp/homeward-ui30-preview-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame();bounds("menu")
	game.start_profile(1,false,"第一段归途");game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	game.hud.base_ui.skin_ui._draw(10);await frame()
	var preferences:Dictionary=game.settings_snapshot();preferences.ui_scale=1.1;game.apply_user_settings(preferences);await frame()
	for name in ["home","loadout","gunsmith","workshop","warehouse","shop","collection","skins","skin_pool","growth","history","deploy"]:
		await page(name);print("PAGE ",name," size ",game.hud.modal.find_child("ModalSheet",true,false).size)
	await open_panel("settings");bounds("settings");print("SETTINGS ",game.hud.modal.find_child("ModalSheet",true,false).size)
	game.hud.toggle_panel("intro");game.authenticate_test_access("aftertide-dev");await open_panel("coin_editor");bounds("codes");print("CODES ",game.hud.modal.find_child("ModalSheet",true,false).size)
	print("PREVIEW30_", "FAILED" if failed else "OK",": ",checks)
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
