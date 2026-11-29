extends "res://tests/test_ui_11.gd"

func run()->void:
	test_dir="/tmp/homeward-ui-speed12-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.state.inventory.clear();game.state.buffs.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.skills={"health":0,"stamina":0,"speed":5,"recovery":0}
	game.hud.close_panels();await frame()
	check(is_zero_approx(game.state.weight()) and is_equal_approx(game.state.move_speed(),1.25),"unburdened unequipped speed5 fixture is125 percent")
	check("移速 125%" in game.hud.weight_label.text,"combat HUD displays actual125 percent movement")
	game.hud.toggle_panel("inventory");await frame()
	var summary_ok:bool=false
	for label in game.hud.modal.find_children("*","Label",true,false):
		if "占用" in label.text and "移速 125%" in label.text:summary_ok=true
	check(summary_ok,"inventory summary displays actual125 percent movement")
	print("UI_SPEED12_%s: %d checks"%["FAILED" if failed else "OK",checks])
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame
	quit(1 if failed else 0)
