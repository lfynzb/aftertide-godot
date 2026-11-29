extends SceneTree

var game: Node
var screenshots: bool = false

func _initialize() -> void:
	screenshots = "--visual" in OS.get_cmdline_user_args()
	call_deferred("run")

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-grid-ui05"
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	game.hud.close_panels()
	game.state.add_item("military_pack")
	var pack_uid := _uid("military_pack")
	assert(pack_uid != "")
	game.state.use_item(pack_uid)
	game.state.add_item("m4a1", 1, 4)
	game.state.add_item("red_dot")
	game.state.add_item("plugin_damage")
	game.state.add_item("axe")
	var gun_uid := _uid("m4a1")
	assert(gun_uid != "")
	game.hud.selected_uid = gun_uid
	game.hud.toggle_panel("inventory")
	game.hud.refresh(0.3)
	await process_frame
	await process_frame
	var grid: InventoryGrid = game.hud.inventory_grid
	assert(is_instance_valid(grid))
	assert(game.state.grid_size() == Vector2i(12,10))
	var item: Dictionary = game.state.get_item(gun_uid)
	var start := grid._cell_position(Vector2i(item.grid_x,item.grid_y))+Vector2.ONE*grid.cell_size*0.5
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	grid._gui_input(press)
	assert(grid.selected_uid == gun_uid, "Click did not select gun")
	var motion := InputEventMouseMotion.new()
	motion.position = start + Vector2(12,0)
	grid._gui_input(motion)
	assert(grid.dragging, "Drag threshold did not start drag")
	var rotate := InputEventKey.new()
	rotate.pressed = true
	rotate.keycode = KEY_R
	grid._input(rotate)
	assert(grid.drag_rotated, "R did not rotate carried item")
	var target := Vector2i(10,4)
	assert(game.state.can_place(gun_uid,target,true), "Expected empty target invalid")
	grid.pointer = grid._cell_position(target)+Vector2.ONE*grid.cell_size*0.1
	game.hud.equipment_targets.clear()
	grid._finish_drag()
	item = game.state.get_item(gun_uid)
	assert(int(item.grid_x) == target.x and int(item.grid_y) == target.y and item.rotated, "Drop did not persist rotated position")
	game.hud.refresh(0.3)
	await process_frame
	await process_frame
	assert(not game.state.can_place(gun_uid, Vector2i(12,10),true), "Out-of-grid drop incorrectly allowed")
	await capture("inventory_grid")
	game.hud.close_panels()
	game.hud.toggle_panel("inventory")
	await process_frame
	item = game.state.get_item(gun_uid)
	assert(int(item.grid_x) == target.x and int(item.grid_y) == target.y and item.rotated, "Closing inventory changed placement")
	game.hud.close_panels()
	game.hud.toggle_panel("intro")
	await process_frame
	await capture("intro_campaign")
	game.hud.close_panels()
	var crate: Dictionary = {}
	for object in game.world.objects:
		if object.get("type", "") == "crate":
			crate = object
			break
	game.player_pos=crate.pos+Vector2(0,16)
	game._loot(crate)
	await process_frame
	await process_frame
	await capture("loot_grid")
	var first: Dictionary = game.loot_items()[0].duplicate(true)
	var before: int = game.state.count_item(first.id)
	game.take_loot_item(0)
	assert(game.state.count_item(first.id) > before, "Loot take failed")
	game.hud.close_panels()
	var overflow: Dictionary = game.state.get_item(_uid("axe"))
	overflow.grid_x = -2
	overflow.grid_y = -2
	game.hud.selected_uid = overflow.uid
	game.hud.toggle_panel("inventory")
	await process_frame
	await process_frame
	assert(game.state.overflow_items().size() == 1)
	await capture("inventory_overflow")
	grid = game.hud.inventory_grid
	grid.begin_external_drag(overflow.uid)
	assert(grid.dragging and grid.pending_uid == overflow.uid)
	game.hud.equipment_targets.clear()
	grid.pointer = grid._cell_position(Vector2i(6,5))+Vector2.ONE*grid.cell_size*0.1
	grid._finish_drag()
	assert(game.state.overflow_items().is_empty(), "Overflow tray cannot return item to grid")
	game.hud.close_panels()
	game.dialogue_title = "父亲留下的录音"
	game.dialogue_text = "小舟，如果你听得到，就先来临江市。我们会在那里等你。"
	game.hud.toggle_panel("dialogue")
	await process_frame
	await capture("dialogue")
	game.hud.close_panels()
	game.hud.journal_tab = "map"
	game.hud.toggle_panel("journal")
	await process_frame
	await process_frame
	await capture("region_map")
	_test_core_guard()
	print("GRID_UI_OK: select, drag threshold, R rotation, persisted drop, bounds, reopen, loot, dialogue")
	quit()

func _uid(id: String) -> String:
	for item in game.state.inventory:
		if item.id == id: return item.uid
	return ""

func capture(filename: String) -> void:
	if not screenshots: return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/%s.png" % filename)

func _test_core_guard() -> void:
	game.hud.close_panels()
	game.state.reset()
	game.state.add_item("military_pack")
	game.state.use_item(_uid("military_pack"))
	game.state.add_item("mosin",1,4)
	game.state.use_item(_uid("mosin"))
	game.state.add_item("glock17",1,4)
	game.state.add_item("tech_core")
	var selected: String = _uid("glock17")
	var old_weapon: String = _uid("mosin")
	var core: String = _uid("tech_core")
	assert(selected != "" and core != "")
	game.state.auto_organize=false
	for i in range(200):
		if not game.state.add_item("plugin_damage"):break
	game.hud._upgrade_selected_gun(selected,core)
	assert(game.state.equipped.weapon == old_weapon, "Full bag should block weapon swap")
	assert(not game.state.get_item(old_weapon).expanded, "Core upgraded wrong equipped weapon")
	assert(game.state.count_item("tech_core") == 1, "Core consumed despite selected equip failing")
