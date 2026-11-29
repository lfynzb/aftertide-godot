extends "res://tests/test_ui_12.gd"
func run()->void:
	test_dir="/tmp/homeward-ui12-final-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=10000000
	await page("shop")
	check(not game.hud.base_ui.shop_filter_buttons.has("mod") and texts("只能从战场搜得"),"shop never advertises purchasable mods")
	await both_sizes("shop")
	game.hud.toggle_panel("controls");await frame();check(texts("三个模式") and texts("空格"),"controls cover three modes and operator skill")
	await both_sizes("controls")
	game.hud.close_panels();game.deploy_raid("dam","normal");await frame()
	game.hud.operator_button.pressed.emit();await frame();check("冷却" in game.hud.operator_button.text and "生效" in game.hud.operator_button.text,"active skill and cooldown appear together")
	await both_sizes("medic_hud")
	game.hud.toggle_panel("journal");game.hud.journal_tab="map";game.hud.rebuild_current_panel();await frame()
	check(game.extraction_points.size()==3,"latest safe extraction positions shown")
	await both_sizes("extractions_map")
	print("FINAL_UI12_%s: %d checks"%["FAILED" if failed else "OK",checks])
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
