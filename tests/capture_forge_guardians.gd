extends SceneTree
## Run with the graphical Godot binary, --script res://tests/capture_forge_guardians.gd.
## The current travel save and all render inputs are isolated from the player's own save.
const Rooms := preload("res://scripts/forge_rooms.gd")
const OUTPUT := "res://screenshots/forge-guardians"
var game
var failed := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The room capture needs a rendering display driver.")
		quit(1)
		return
	AudioServer.set_bus_mute(0,true)
	var save_dir := OS.get_temp_dir().path_join("aftertide-room-capture-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(save_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	root.size = Vector2i(1280, 800)
	root.content_scale_size = root.size
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = save_dir
	root.add_child(game)
	game.set_process(false)
	await process_frame
	game.start_mode("extraction", false)
	if game.hud.panel_name == "training_offer":
		game.hud.answer_training_offer(false)
	game.expedition.credits = 15000000
	for zone: String in Rooms.ZONES:
		game.expedition.forge_progress[zone] = 10
		game.expedition.no_return_map_ranks[zone] = 10
		game.deploy_raid(zone, "no_return", 10)
		for chapter: int in [5,10]:
			var room := Rooms.room_id(zone, chapter)
			game.hud.close_panels()
			var door: Dictionary = game.world.get_object(room+"_entrance")
			if door.is_empty():
				push_error("Missing entrance "+room)
				failed = true
				continue
			game.player_pos = door.pos
			game._interact()
			await capture(room)
			game.player_pos = Rooms.RETURN_POINT
			game._interact()
		game.raid_relay_active = true
		game._finish_extraction()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.queue_free()
	await create_timer(0.12).timeout
	quit(1 if failed else 0)

func capture(room: String) -> void:
	var boss: Dictionary = game._forge_room_boss(room)
	if game.world.forge_room != room or boss.is_empty():
		push_error("Missing room or guardian "+room)
		failed = true
		return
	game.player_pos = game._safe_point(Vector2(848,660))
	game.world.set_player_position(game.player_pos)
	game.player_facing = game.player_pos.direction_to(boss.pos)
	var settings: Dictionary = game._combat_settings()
	# Use the actual boss update for both tracking and casting. Each screenshot freezes a real windup.
	var target_cast := 2 if room in ["lab_forge_10","hell_forge_10","heaven_forge_10"] else 1
	for frame in range(900):
		game._update_boss(boss, 1.0/60.0, settings)
		if float(boss.get("forge_timer",0.0)) <= 0.0: continue
		if int(boss.forge_sequence) >= target_cast: break
		if not boss.get("forge_disabled",false):
			var lever: Dictionary = game.world.get_object(room+"_control_"+str(int(boss.forge_sequence)%2))
			Rooms.use_control(game,lever)
	var tell: float = boss.get("forge_timer",0.0)
	if tell <= 0.0:
		push_error("No live warning in "+room)
		failed = true
		return
	game._update_boss(boss, tell*0.57, settings)
	game.hud.close_panels()
	for notification in game.hud.notifications:
		notification.node.queue_free()
	game.hud.notifications.clear()
	game.hud.toast_box.hide()
	game.focus_paused = false
	game.paused = false
	game.camera.zoom = Vector2.ONE
	game._snap_field_camera(Vector2(820,610))
	game._update_interaction()
	game.hud.refresh(1)
	game.actors.queue_redraw()
	game.world.queue_redraw()
	game.world._canopy.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var filename := OUTPUT.path_join(room+".jpg")
	var saved := root.get_texture().get_image().save_jpg(filename,0.9)
	if saved != OK:
		push_error("Could not save "+filename)
		failed = true
	print("Captured ",room,"  ",boss.get("forge_move",""),"  ",filename)
