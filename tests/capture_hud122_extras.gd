extends "res://tests/test_ui_122.gd"
func run()->void:
	test_dir="/tmp/homeward-ui122-extra-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame();game.start_mode("classic",false);await frame()
	game.world.structures.append({"type":"chest","pos":game.player_pos+Vector2(40,0),"rotation":0,"storage":[game.state._entry("bandage",3,0),game.state._entry("glock17",1,2)]})
	game.active_chest=game.world.structures.size()-1
	await open_panel("storage")
	check(game.hud.external_grid.source=="storage" and game.hud.external_grid.current_records().size()==2,"built chest has real external grid")
	var gun:Dictionary=game.storage_items()[1];var gun_key:String=gun.uid
	game.hud._select_external_record("storage",gun_key);await frame();await sizes("storage")
	check(press("直接装备副手"),"built chest supports direct equip action");await frame()
	check(game.state.get_equipped("secondary").uid==gun_key and game.storage_items().size()==1,"built chest transfer commits once")
	game.hud.build_tab="craft";await open_panel("build");await sizes("crafting")
	check(texts("制作与加工") and game.hud.modal.find_children("*","Button",true,false).any(func(button):return button.text=="制作"),"classic crafting actions visible")
	print("HUD122_EXTRA_%s: %d checks"%["FAILED" if failed else "OK",checks])
	await create_timer(0.7).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
