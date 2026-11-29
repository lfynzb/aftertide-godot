extends SceneTree
## Exercise the public UI and save namespace in source and unpacked native releases.

var game
var failures: Array[String] = []
var checks := 0
var screenshot_dir := ""
var profile_dir := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func frames() -> void:
	for i in 5:
		game.hud.refresh(0.20)
		await process_frame

func snapshot(label: String) -> void:
	if screenshot_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(screenshot_dir.path_join(label + ".png")) == OK, label + " screenshot")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="): profile_dir = arg.trim_prefix("--profile=")
		if arg.begins_with("--art="): screenshot_dir = arg.trim_prefix("--art=")
	if profile_dir.is_empty():
		profile_dir = OS.get_temp_dir().path_join("aftertide-official-qa-" + str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(profile_dir)
	if not screenshot_dir.is_empty(): DirAccess.make_dir_recursive_absolute(screenshot_dir)
	check(str(ProjectSettings.get_setting("application/config/name")) == "余潮信标", "release name")
	check(str(ProjectSettings.get_setting("application/config/version")) == "0.3.1", "release version")
	check(OS.get_user_data_dir().replace("\\","/").ends_with("/Godot/app_userdata/余潮信标-0.3.1"), "isolated 0.3.1 save location " + OS.get_user_data_dir())
	for art in ["beacon","radio-log","outfitter"]:
		check(ResourceLoader.exists("res://assets/ui/aftertide/"+art+".jpg"), "included artwork " + art)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = profile_dir
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	await frames()
	await snapshot("title")
	check(game.hud.modal.find_child("StartGame",true,false) != null, "title start control")
	check(game.start_profile(1,false,"正式版验收").is_empty(),"create isolated slot")
	game.hud.close_panels()
	game.state.receive_and_equip({"id":"m4a1","qty":1,"upgrade":10,"rarity":2},"weapon")
	game.expedition.history=[{"map":"dam","map_name":"潮汐水坝","tier":"black","success":true,"duration":231,"entry_value_known":true,"net_value":5070}]
	var base = game.hud.base_ui
	var tracked_pages := ["home","deploy","workshop","elemental","history","skin_pool","racing","growth","car_collection","warehouse","collection","achievements","bestiary","boss_challenge","shop"]
	for resolution: Vector2i in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1080),Vector2i(3840,2160)]:
		# Use a logical desktop viewport even when the test host's monitor is smaller.
		root.content_scale_size = resolution
		root.size = resolution
		await frames()
		for route: String in tracked_pages:
			game.open_base_panel(route)
			await frames()
			var expected := "loadout" if route == "deploy" else route
			check(base.tab == expected and game.hud.modal.find_child("HarborPage_"+expected,true,false) != null, "route "+route)
			var sheet: Control = game.hud.modal.find_child("ModalSheet",true,false)
			var visible := root.get_visible_rect()
			check(sheet != null and visible.grow(2.0).encloses(sheet.get_global_rect()), "%s frame at %s: %s within %s" % [route,resolution,sheet.get_global_rect() if sheet else Rect2(),visible])
			if resolution == Vector2i(1280,720) and route in ["history","deploy","skin_pool","racing","workshop"]:
				await snapshot(route)
			if route == "workshop":
				check(game.hud.modal.find_child("WorkshopEquipped_主武器",true,false) != null and game.hud.modal.find_child("InstalledChip_weapon_0",true,false) != null,"shared workshop selectors")
			if route == "history":
				var info: Control = game.hud.modal.find_child("InfoButton",true,false)
				check(info != null,"report information anchor")
				if info != null:
					info.mouse_entered.emit()
					await frames()
					var note: Control = game.hud.modal.get_node_or_null("HarborInformation")
					check(note != null and visible.grow(2).encloses(note.get_global_rect()),"hover note bounds at "+str(resolution))
					info.mouse_exited.emit()
					await create_timer(0.24).timeout
					await frames()
					check(game.hud.modal.get_node_or_null("HarborInformation") == null,"hover note automatically dismissed")
	game.expedition.credits = 87654
	check(game.save_game(false), "save isolated slot")
	game.expedition.credits = 0
	check(game.load_game() and game.expedition.credits == 87654,"reload isolated slot")
	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	game.queue_free()
	await process_frame
	await process_frame
	var result := {"os":OS.get_name(),"release":OS.has_feature("release"),"checks":checks,"errors":failures}
	var out := FileAccess.open(profile_dir.path_join("official-qa.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(result,"  "))
	out.close()
	print("OFFICIAL RELEASE ",JSON.stringify(result))
	quit(int(not failures.is_empty()))
