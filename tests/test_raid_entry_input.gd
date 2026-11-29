extends SceneTree

var game
var checks := 0
var failures := 0
const Directions := {KEY_W:Vector2.UP,KEY_A:Vector2.LEFT,KEY_S:Vector2.DOWN,KEY_D:Vector2.RIGHT}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func send_key(key: Key, value: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func walk(direction: Key, label: String) -> void:
	var before: Vector2 = game.player_pos
	send_key(direction,true)
	game._process(.034)
	send_key(direction,false)
	var axis: Vector2 = Directions[direction]
	check(axis.dot(Vector2(game.player_pos)-before)>0.5,label)

func run() -> void:
	var directory := OS.get_temp_dir().path_join("aftertide-raid-input-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(directory)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	if DisplayServer.get_name()!="headless":
		root.grab_focus()
		await process_frame
	check(game.start_profile(1,false,"出击输入验收").is_empty(),"open real profile")
	game.expedition.credits = 5000000
	game.expedition.no_return_map_ranks.dam=10
	game.expedition.forge_progress.dam=10
	game.hud.close_panels()
	game.open_base_panel("home")
	var field := LineEdit.new()
	var loadout: Control = game.hud.modal
	loadout.add_child(field)
	field.grab_focus()
	check(root.gui_get_focus_owner()==field,"loadout owns keyboard before deployment")
	game.deploy_raid("dam","no_return",8)
	check(game.in_raid and not game.hud.is_panel_open() and not loadout.visible,"deployment dismisses modal immediately")
	check(root.gui_get_focus_owner()!=field,"closed modal releases keyboard before next frame")
	game.zombies.clear()
	if DisplayServer.get_name()!="headless" and root.has_focus():
		game._on_focus_exited()
		check(game.focus_paused,"model a focus signal lost during scene transition")
		walk(KEY_D,"stale focus pause recovered when game window has focus")
		check(not game.focus_paused,"stale focus state cleared")
	else:
		game._on_focus_exited()
		var paused_pos: Vector2 = game.player_pos
		send_key(KEY_D,true)
		game._process(.034)
		send_key(KEY_D,false)
		check(game.player_pos==paused_pos,"actual focus pause blocks movement")
		game._on_focus_entered()
	for key: Key in Directions:
		walk(key,"WASD works after deployment")
	var room_id := "dam_forge_5"
	var entrance: Dictionary = game.world.get_object(room_id+"_entrance")
	game.player_pos=entrance.pos
	check(game._change_forge_room(room_id,entrance.pos).begins_with("已进入"),"enter forge room")
	game.zombies.clear()
	walk(KEY_W,"room entry releases field input")
	var blocked := (game.world.raid_cover[0] as Rect2).get_center()
	game.player_pos = blocked
	check(not game.world.is_walkable(blocked,12.0),"model blocked room entry or loaded player position")
	send_key(KEY_D,true)
	game._process(.034)
	send_key(KEY_D,false)
	check(game.world.is_walkable(game.player_pos,12.0) and game.player_pos.distance_to(blocked)<240.0,"recover to nearby walkable room position")
	game.raid_status.apply_stun()
	var stunned: Vector2 = game.player_pos
	send_key(KEY_W,true)
	game._process(.034)
	check(game.player_pos==stunned,"authored stun still blocks movement")
	game._process(1.0)
	send_key(KEY_W,false)
	check(not game.raid_status.is_stunned(),"input correction does not extend stun")
	check(game.save_game(false) and game.load_game(),"resume inside the room")
	game.zombies.clear()
	var entry: Vector2 = game.world.spawn_position
	game.player_pos=entry
	walk(KEY_D,"WASD after loading the room")
	for audio_player in game.audio.voices+game.audio.music_players:
		audio_player.stop()
		audio_player.stream=null
	game.queue_free()
	await process_frame
	print("RAID ENTRY INPUT %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
