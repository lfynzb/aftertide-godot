extends SceneTree
## Inspect the four rendered corners, including the first frame after entering a new map.
const Yard := preload("res://scripts/training_yard.gd")
const SIZES := [Vector2i(1024,768), Vector2i(1280,720), Vector2i(1920,810)]
var game
var view := SubViewport.new()
var checks := 0
var errors: Array[String] = []
var capture_path := ""

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)

func visible_inside(bounds: Rect2, context: String) -> void:
	var camera_to_world := view.canvas_transform.affine_inverse()
	var pixels := Vector2(view.size)
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var actual := camera_to_world*(uv*pixels)
		expect(bounds.grow(.02).has_point(actual), "%s %s corner %s outside %s" % [context,pixels,actual,bounds])

func input_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func aim(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = Vector2(4,4)
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	view.push_input(event,true)

func tick(delta := .08) -> void:
	game._process(delta)
	game.camera.force_update_scroll()

func edges(bounds: Rect2, label: String) -> void:
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var point := bounds.grow(-19.0).position + uv*bounds.grow(-19.0).size
		game.player_pos = point
		game.camera.position = point
		tick()
		visible_inside(bounds,label)

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):capture_path=arg.trim_prefix("--capture=")
	view.size=SIZES[1]
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-camera-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	view.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	expect(game.start_profile(1,false,"视野验收").is_empty(),"isolated profile")
	game.start_tutorial()
	visible_inside(Rect2(Vector2.ZERO,Yard.SIZE),"training first frame")
	game.hud.close_panels()
	game.focus_paused=true
	var kit: Dictionary = game.state.receive_and_equip({"id":"barrett_m82","qty":1,"rarity":6,"attachments":{"optic":"prism_optic"}},"weapon")
	expect(kit.get("ok",false) and float(game.state.weapon_stats().view_range)>1.7,"long-range optic equipped")
	for size: Vector2i in SIZES:
		view.size=size
		await process_frame
		visible_inside(Rect2(Vector2.ZERO,Yard.SIZE),"training resize before tick")
		for zoom_step in [0,4]:
			game.field_zoom_step=zoom_step
			for i in 16:tick()
			edges(Rect2(Vector2.ZERO,Yard.SIZE),"training wheel %d"%zoom_step)
	game.tutorial.finish(false,false)
	expect(game.start_boss_challenge("breaker",0,"standard"),"boss arena entered")
	var arena:=Rect2(Vector2(game.boss_challenge_run.center)-Vector2.ONE*game.boss_challenge_run.RADIUS,Vector2.ONE*2*game.boss_challenge_run.RADIUS)
	visible_inside(arena,"boss entry")
	game.focus_paused=true
	for size: Vector2i in SIZES:
		view.size=size
		await process_frame
		visible_inside(arena,"boss resize")
		edges(arena,"boss edge")
	game.boss_challenge_run.stop("结束镜头验收",false)
	game.hud.close_panels()
	game.in_raid=true
	game.world_seed=202020
	game._switch_raid_world("dam",true)
	game.zombies.clear()
	game.focus_paused=true
	var ground:=Rect2(Vector2(128,128),Vector2(game.world.world_size)-Vector2(256,256))
	visible_inside(ground,"dam entry")
	for size: Vector2i in SIZES:
		view.size=size
		await process_frame
		visible_inside(ground,"dam resize")
		edges(ground,"dam corners")
	game.field_zoom_step=0
	view.size=SIZES[1]
	await process_frame
	game.player_pos=game._safe_point(Vector2(310,1430))
	game.camera.position=game.player_pos
	game.focus_paused=false
	game.hud.close_panels()
	for i in 16:tick()
	var center:Vector2=game.camera.get_screen_center_position()
	var start:Vector2=game.player_pos
	input_key(KEY_A,true)
	for i in 12:tick(.033)
	input_key(KEY_A,false)
	expect(start.x-game.player_pos.x>35.0 and absf(center.x-game.camera.get_screen_center_position().x)<1.0,"left movement key moves the player after camera stops")
	var pixel_position: Vector2=view.canvas_transform*Vector2(game.player_pos)
	expect(pixel_position.x>0.0 and pixel_position.x<view.size.x*.25,"the player remains visible at the side")
	var scope_kit: Dictionary = game.state.receive_and_equip({"id":"m24","qty":1,"rarity":6,"attachments":{"optic":"prism_optic"}},"weapon")
	game.state.active_weapon_slot="weapon"
	expect(scope_kit.get("ok",false),"long-range weapon equipped in the raid")
	aim(true)
	expect(not game.scope_camera_offset(game.camera.zoom.x).is_zero_approx(),"right-button aim applies a camera offset")
	tick()
	visible_inside(ground,"aiming towards left edge")
	aim(false)
	if not capture_path.is_empty() and DisplayServer.get_name() != "headless":
		game.field_zoom_step=4
		for i in 12:tick()
		game.hud.refresh(1.0)
		game.actors.queue_redraw()
		game.world.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var captured := view.get_texture().get_image()
		expect(captured.save_png(capture_path)==OK,"camera screenshot saved")
	game.player_pos=game._safe_point(ground.get_center())
	for i in 22:tick()
	expect(game.camera.get_screen_center_position().distance_to(game.player_pos)<1.5,"inland camera returns to the player")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	view.queue_free()
	await process_frame
	print("CAMERA_VIEWPORT ",JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
