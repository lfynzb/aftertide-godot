extends "res://tests/test_ui_20.gd"

func key_input(code:int)->void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true;root.push_input(event);await frame()
	event.pressed=false;root.push_input(event);await frame()

func run()->void:
	test_dir="/tmp/homeward-new-journey20-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);await frame()
	click("New_extraction");await frame()
	check(game.session_started and game.hud.panel_name=="base" and not is_instance_valid(game.hud.new_journey_confirmation),"new account starts directly")
	game.expedition.credits=123456789;game.state.level=23;game.state.skills.health=7;stored("glock17",4);game.save_game();game.show_mode_menu();await frame()
	var saved_state:Dictionary=game.state.serialize();var saved_exp:Dictionary=game.expedition.serialize();var path:String=game.save_path;var bytes:String=FileAccess.get_file_as_string(path)
	for mode in ["classic","dungeon"]:
		var other=FileAccess.open(test_dir+"/"+mode+".json",FileAccess.WRITE);other.store_string("preserved_"+mode);other.close()
	var menu:Control=game.hud.modal
	click("New_extraction");await frame()
	check(game.hud.panel_name=="intro" and is_instance_valid(game.hud.new_journey_confirmation) and game.state.serialize()==saved_state and game.expedition.serialize()==saved_exp and FileAccess.get_file_as_string(path)==bytes,"existing save opens confirmation without mutation")
	check(root.gui_get_focus_owner()==node("CancelNewExtraction") and texts("金币、装备、仓库、角色成长") and texts("只影响搜打撤"),"clear reset scope and cancel has default keyboard focus")
	if visual:
		for dimensions in [Vector2i(1024,720),Vector2i(1280,800),Vector2i(1440,900)]:
			root.size=dimensions;await frame();await capture("new_journey_confirmation")
	click("CancelNewExtraction");await frame()
	check(game.hud.modal==menu and not is_instance_valid(game.hud.new_journey_confirmation) and game.state.serialize()==saved_state and game.expedition.serialize()==saved_exp and FileAccess.get_file_as_string(path)==bytes,"cancel keeps same menu state and save bytes")
	click("New_extraction");await frame();await key_input(KEY_ESCAPE)
	check(game.hud.panel_name=="intro" and game.hud.modal==menu and not is_instance_valid(game.hud.new_journey_confirmation) and game.state.serialize()==saved_state and game.expedition.serialize()==saved_exp and FileAccess.get_file_as_string(path)==bytes,"Escape cancels without leaving menu or changing state")
	click("New_extraction");await frame();await key_input(KEY_ENTER)
	check(game.hud.panel_name=="intro" and not is_instance_valid(game.hud.new_journey_confirmation) and game.state.serialize()==saved_state and game.expedition.serialize()==saved_exp and FileAccess.get_file_as_string(path)==bytes,"default Enter cancels, never resets")
	click("New_extraction");await frame();click("ConfirmNewExtraction");await frame()
	check(game.hud.panel_name=="base" and game.state.level==1 and game.expedition.credits!=123456789 and not game.expedition.warehouse.any(func(item):return int(item.rarity)==4) and FileAccess.get_file_as_string(test_dir+"/classic.json")=="preserved_classic" and FileAccess.get_file_as_string(test_dir+"/dungeon.json")=="preserved_dungeon","explicit confirmation resets only extraction progress")
	game.save_game();bytes=FileAccess.get_file_as_string(path);game.show_mode_menu();game.authenticate_test_access("aftertide-dev");game.open_test_sandbox();game.show_mode_menu();await frame()
	var lab_state:Dictionary=game.state.serialize();var lab_exp:Dictionary=game.expedition.serialize();var fresh:Button=node("New_extraction");fresh.pressed.emit();await frame()
	check(fresh.disabled and game.test_sandbox_active() and not is_instance_valid(game.hud.new_journey_confirmation) and game.state.serialize()==lab_state and game.expedition.serialize()==lab_exp and FileAccess.get_file_as_string(path)==bytes,"sandbox blocks reset even if disabled button signal is invoked")
	game.exit_test_sandbox();await frame()
	print("NEW_JOURNEY20_%s: %d checks"%["FAILED" if failed else "OK",checks])
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
