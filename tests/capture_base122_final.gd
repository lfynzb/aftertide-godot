extends "res://tests/test_base_ui122.gd"
func run()->void:
	test_dir="/private/tmp/homeward-base122-final-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=2000000000;game.buy_loadout("blue_3");game.select_operator("weichong");await frame()
	var ui=game.hud.base_ui;ui.deploy_zone="hell";ui.deployment_active=true;ui.deploy_step=3;await page("loadout")
	for slot in game.hud.equipment_targets:check(game.hud.equipment_targets[slot].get_global_rect().end.y<=game.hud.equipment_scroll.get_global_rect().end.y+1,"final seven-slot visibility "+slot)
	check(game.hud.inventory_grid.get_global_rect().end.y<=game.hud.inventory_grid.get_parent().get_global_rect().end.y+1,"final rig visibility")
	await audit("loadout")
	print("BASE122_FINAL_%s: %d checks; %d captures"%["FAILED" if failed else "OK",checks,screenshots.size()])
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
