extends SceneTree

const Scope := preload("res://scripts/scope_camera.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks+=1
	if not condition:
		failures+=1
		push_error(description)

func run() -> void:
	var folder := "/tmp/homeward-camera-music65-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var game: Node = load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.audio.set_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"战场视野与配乐验收").is_empty(),"temporary profile opens")
	check_ranges()
	check_scopes()

	for zone: String in RaidCatalog.maps():
		game.audio.set_scene(zone)
		check(game.audio.music_target==zone and game.audio.music_cache.has(zone),"regional exploration cue "+zone)
		game.audio.set_scene(zone,"combat")
		var stream: AudioStreamWAV = game.audio.music_cache.get(zone+"_combat")
		check(game.audio.music_target==zone+"_combat" and stream!=null,"regional combat cue "+zone)
		if stream!=null:
			check(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and is_equal_approx(stream.get_length(),game.audio.music_cache[zone].get_length()),"pairs share phase and loop length "+zone)

	game.deploy_raid("dam","normal")
	game.paused=false
	game.hud.close_panels()
	var baseline: float = game.effective_camera_zoom()
	var wheel := InputEventMouseButton.new()
	wheel.pressed=true
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	game._unhandled_input(wheel)
	check(game.field_zoom_step==0 and is_equal_approx(game.effective_camera_zoom(),baseline),"wheel-down at maximum view cannot expand it")
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	for ignored in range(20):game._unhandled_input(wheel)
	check(game.field_zoom_step==4 and game.effective_camera_zoom()>baseline,"wheel-up chooses a narrower view and stops at the last step")
	game.hud.toggle_panel("inventory")
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	game._unhandled_input(wheel)
	check(game.field_zoom_step==4,"inventory scroll leaves the field zoom unchanged")
	game.hud.close_panels()
	for ignored in range(20):game._unhandled_input(wheel)
	check(game.field_zoom_step==0 and is_equal_approx(game.effective_camera_zoom(),baseline),"zoom-out returns to the prior maximum")

	game.zombies=[{"kind":"runner","health":50.0,"pos":game.player_pos+Vector2(60,0),"alert":1.0}]
	game.music_scene_timer=0.0
	game._update_music(0.5)
	check(game.audio.music_target=="dam_combat","nearby engaged enemies cue the map's alert arrangement")
	game.zombies.clear()
	game._update_music(1.0)
	check(game.audio.music_target=="dam_combat","short gaps in combat keep the alert music")
	game._update_music(5.0)
	check(game.audio.music_target=="dam","leaving combat resumes exploration music")
	game.abandon_raid()
	game.hud.close_panels()
	check(game.start_boss_challenge("breaker",0),"challenge launches")
	game._update_music(1.0)
	check(game.audio.music_target=="challenge","standalone challenge uses the new score immediately")

	var arena=game.boss_challenge_run
	var window_size := Vector2(1440,900)
	var original_arena_zoom: float = arena.camera_zoom(window_size)
	game.field_zoom_step=4
	check(arena.camera_zoom(window_size)>original_arena_zoom,"challenge also allows voluntary tighter zoom")
	var focus: Vector2 = arena.camera_position(window_size,arena.center+Vector2(700,250))
	var visible := window_size/float(arena.camera_zoom(window_size))
	var view := Rect2(focus-visible*0.5,visible)
	var border := Rect2(arena.center-Vector2.ONE*arena.RADIUS,Vector2.ONE*arena.RADIUS*2.0)
	check(border.grow(.01).encloses(view),"zoomed-in arena view still stops at the arena boundary")

	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.queue_free()
	await process_frame
	print("FIELD_CAMERA_MUSIC65 %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func check_ranges() -> void:
	for id: String in GameCatalog.weapon_models():
		var model: Dictionary = GameCatalog.weapon_models()[id]
		var stats := GameCatalog.weapon_stats({"id":id})
		if stats.gun_class=="sniper":
			check(is_equal_approx(stats.range,float(model.range)) and stats.view_range>model.view_range and stats.view_range<=2.0,"sniper keeps range and gains view "+id)
		else:
			check(is_equal_approx(stats.range,float(model.range)*0.8),"non-sniper range decreases by 20% "+id)
	for id in ["katana","compound_bow","angel_sword"]:
		var definition: Dictionary = GameCatalog.items()[id]
		check(is_equal_approx(GameCatalog.weapon_stats({"id":id}).range,float(definition.range)*0.8),"global range modifier includes "+id)

func check_scopes() -> void:
	var view := Rect2(Vector2.ZERO,Vector2(1440,900))
	var cursor := Vector2(view.end.x, view.get_center().y)
	var sight := Scope.offset(cursor,view,1.0,"scope_8x")
	var sniper := Scope.offset(cursor,view,1.0,"scope_8x",true)
	check(sight.x>view.size.x*0.25 and sniper.x>sight.x and sniper.x<view.size.x*0.4,"optic and sniper aim can pan farther within the viewport")
	check(Scope.offset(view.get_center(),view,1.0,"scope_8x",true).is_zero_approx(),"centred aim does not move the camera")
