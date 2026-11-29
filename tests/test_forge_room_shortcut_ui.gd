extends SceneTree

const Rooms:=preload("res://scripts/forge_rooms.gd")
var game
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func press(id:String)->bool:
	var button:=game.hud.modal.find_child(id,true,false) as Button
	if not is_instance_valid(button) or button.disabled:
		check(false,"missing button "+id)
		return false
	button.pressed.emit()
	return true

func frame()->void:
	game.hud.refresh(.3)
	await process_frame
	await process_frame

func run()->void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-room-ui-%d"%OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	await frame()
	game.start_mode("extraction",false)
	if game.hud.panel_name=="training_offer":game.hud.answer_training_offer(false)
	game.open_base_panel("home")
	check(game.hud.modal.find_child("HarborTestForgeRooms",true,false)==null,"formal lobby")
	game.open_base_panel("test_forge_rooms")
	check(game.hud.base_ui.tab=="home","formal route guard")
	game.test_lab.authenticated=true
	game.test_lab.start()
	if "--visual" in OS.get_cmdline_user_args():root.size=Vector2i(1024,768)
	press("HarborTestForgeRooms")
	await frame()
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	game._unhandled_input(esc)
	await frame()
	check(game.hud.base_ui.tab=="home" and game.test_sandbox_active(),"escape to sandbox lobby")
	press("HarborTestForgeRooms")
	await frame()
	for zone:String in Rooms.ZONES:
		press("PracticeMap_"+zone)
		await frame()
		for chapter:int in [5,10]:
			var id:=Rooms.room_id(zone,chapter)
			var enter:=game.hud.modal.find_child("EnterPractice_"+id,true,false) as Button
			if not is_instance_valid(enter):
				check(false,id+" chooser")
				continue
			check(enter.accessibility_name.contains(Rooms.ROOMS[id][0]),id+" guardian caption")
			if zone=="lab" and chapter==5 and "--visual" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/aftertide-practice-ui.png")
			enter.pressed.emit()
			check(game.is_test_forge_room() and game.world.forge_room==id and game.raid_depth==chapter,id+" room/depth")
			check(game.hud.panel_name=="" and not game._forge_room_boss(id).is_empty(),id+" combat")
			game.hud.refresh(.3)
			check(game.hud.raid_boss_count_label.text=="练习首领   0 / 1",id+" room-only HUD")
			game.hud.toggle_panel("pause")
			press("AbandonRaid")
			var end:=game.hud.modal.find_child("ConfirmAbandonRaid",true,false) as Button
			check(is_instance_valid(end) and end.text=="结束练习",id+" exit confirmation")
			press("ConfirmAbandonRaid")
			await frame()
			check(not game.in_raid and game.hud.base_ui.tab=="test_forge_rooms",id+" back to chooser")
	game.exit_test_sandbox()
	game.open_base_panel("home")
	await frame()
	check(game.hud.modal.find_child("HarborTestForgeRooms",true,false)==null,"exit sandbox hides shortcut")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.3).timeout
	print("Forge shortcut UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
