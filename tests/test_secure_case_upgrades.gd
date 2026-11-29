extends SceneTree

class FailingSave:
	extends "res://scripts/save_io.gd"
	func write_json(_path: String, _data: Dictionary) -> bool:
		return false

const CORE := ExpeditionState.SECURE_CASE_CORE
const CORNER := Vector2i(4, SurvivalState.SECURE_FIRST_ROW + 4)
var game: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		return
	failures += 1
	push_error(label)

func refresh_panel() -> void:
	game.hud.refresh(.20)
	await process_frame

func run() -> void:
	var directory := "/tmp/homeward-secure-upgrades-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1, false, "保险箱扩容验收").is_empty(), "Create the isolated account")
	await case_upgrades()
	check_full_case_capacity()
	await check_raid_and_reload()
	await check_sandbox_isolation()
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.20).timeout
	game.queue_free()
	await process_frame
	print("SECURE_CASE_UPGRADES %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)

func case_upgrades() -> void:
	var state: SurvivalState = game.state
	var bank: ExpeditionState = game.expedition
	var legacy := state.serialize()
	legacy.erase("secure_case_level")
	var loaded := SurvivalState.new()
	loaded.deserialize(legacy, "extraction")
	check(loaded.secure_grid_size() == Vector2i(3, 3), "Retain the 3×3 base in legacy saves")
	game.open_base_panel("secure_storage")
	await refresh_panel()
	var upgrade: Button = game.hud.modal.find_child("SecureStorageUpgrade", true, false)
	check(upgrade != null and upgrade.disabled and not game.upgrade_secure_case(), "An empty account cannot purchase an upgrade")
	var credits := bank.credits
	var core := state._entry(CORE, 2, 5)
	check(state.receive_entry(core), "Receive a stock of carried cores")
	bank.warehouse.append(state._entry(CORE, 3, 5))
	bank.revision += 1

	game.open_base_panel("secure_storage")
	await refresh_panel()
	upgrade = game.hud.modal.find_child("SecureStorageUpgrade", true, false)
	check(upgrade != null and not upgrade.disabled, "Owning a core enables the on-screen action")
	if upgrade != null:
		upgrade.pressed.emit()
	check(state.secure_grid_size() == Vector2i(4, 3) and bank.material_count(state, CORE) == 4, "The button consumes one core and expands only the first column")
	check(state.count_item(CORE) == 2, "An available warehouse core pays the next upgrade first")
	await refresh_panel()
	var capacity: Label = game.hud.modal.find_child("SecureStorageCapacity", true, false)
	check(capacity != null and "12 格" in capacity.text, "The paid dimensions appear immediately")

	var original_save: Object = game.save_io
	var state_before := state.serialize()
	var bank_before := bank.serialize()
	game.save_io = FailingSave.new()
	check(not game.upgrade_secure_case(), "An unsaved upgrade fails")
	game.save_io = original_save
	check(state.serialize() == state_before and bank.serialize() == bank_before, "A failed write restores the exact capacity, stock, and layout")

	for dimensions: Vector2i in [Vector2i(4, 4), Vector2i(5, 4), Vector2i(5, 5)]:
		var before := bank.material_count(state, CORE)
		check(game.upgrade_secure_case() and state.secure_grid_size() == dimensions, "Purchase the next case size " + str(dimensions))
		check(bank.material_count(state, CORE) == before - 1 and bank.credits == credits, "Each successful step spends only one core")
	check(state.count_item(CORE) == 1, "The final step can draw from the carried stock")
	check(not game.upgrade_secure_case() and bank.material_count(state, CORE) == 1, "Ordinary cores cannot pay the first deep-case upgrade")
	await refresh_panel()
	upgrade = game.hud.modal.find_child("SecureStorageUpgrade", true, false)
	check(upgrade != null and upgrade.disabled and "2 枚深舱锁芯" in upgrade.text, "Deep-case materials are visible after ordinary upgrades")
	var price := bank.sale_value(state.get_item(core.uid))
	game.sell_selected_items([core.uid])
	check(price == 500000 and bank.credits == credits + price and bank.material_count(state, CORE) == 0, "Surplus cores sell for 500,000 through the normal inventory route")

func check_full_case_capacity() -> void:
	var state := SurvivalState.new()
	state.set_progression_mode("extraction")
	state.secure_case_level = 1
	var pack := state._entry("survey_pack", 1, 4)
	check(state.receive_entry(pack), "Receive a 3×4 item while the case is 4×3")
	var packed := state.get_item(pack.uid)
	check(state.item_is_secured(packed) and bool(packed.rotated), "Automatic organization can rotate that item into a non-square case")
	state.inventory.clear()
	state.secure_case_level = 4
	var bag := state.backpack_grid_size()
	for y in bag.y:
		for x in bag.x:
			add_fixture_cell(state, Vector2i(x, y))
	for y in 5:
		for x in 5:
			var cell := Vector2i(x, SurvivalState.SECURE_FIRST_ROW + y)
			if cell != CORNER:
				add_fixture_cell(state, cell)
	var chip := state._entry("plugin_armor", 1, 0)
	check(state.max_insertable_quantity(chip) == 1, "The loot capacity probe sees the final cell of a fully upgraded case")
	check(state.insert_entry_at(chip, CORNER, false), "Manual transfer reaches the newly expanded final corner")
	check(state.secure_items().size() == 25 and state.max_insertable_quantity(chip) == 0, "All 25 cells are valid without accepting a 26th")

func add_fixture_cell(state: SurvivalState, cell: Vector2i) -> void:
	var item := state._entry("plugin_damage", 1, 0)
	item.grid_x = cell.x
	item.grid_y = cell.y
	state.inventory.append(item)

func check_raid_and_reload() -> void:
	var state: SurvivalState = game.state
	state.set_auto_organize(false)
	var recovered := state._entry("plugin_armor", 1, 3)
	check(state.insert_entry_at(recovered, CORNER, false), "Place an owned item in the new slot")
	check(game.save_game(false) and game.load_game(), "The case level is persisted by the normal save route")
	check(state.secure_grid_size() == Vector2i(5, 5) and state.item_is_secured(state.get_item(recovered.uid)), "Reload restores both capacity and upgraded slot")
	game.open_base_panel("loadout")
	await refresh_panel()
	var grid: InventoryGrid = game.hud.inventory_grid
	check(is_instance_valid(grid), "The loadout opens its real inventory grid")
	if is_instance_valid(grid):
		var rect := grid.section_rect("secure")
		check(rect.size.is_equal_approx(Vector2.ONE * 5.0 * grid.cell_size), "The loadout renders all five rows and columns")
		var pointer := grid.get_global_transform() * (rect.position + Vector2.ONE * 4.5 * grid.cell_size)
		check(grid.cell_at_global(pointer) == CORNER, "Drop hit-testing reaches the new corner")
	game.deploy_raid("dam", "normal")
	check(game.in_raid and not game.upgrade_secure_case(), "The case cannot be expanded in an active raid")
	game.return_after_death()
	check(not game.in_raid and state.secure_grid_size() == Vector2i(5, 5), "Death keeps the paid account upgrade")
	check(state.item_is_secured(state.get_item(recovered.uid)), "Death recovers the item in the expanded cell")
	check(game.start_profile(2, false, "独立保险箱").is_empty() and state.secure_grid_size() == Vector2i(3, 3), "A different profile starts at base capacity")
	await process_frame
	check(game.start_profile(1, true).is_empty() and state.secure_grid_size() == Vector2i(5, 5), "The original profile retains the paid size")
	await process_frame

func check_sandbox_isolation() -> void:
	var state: SurvivalState = game.state
	var before := state.secure_grid_size()
	game.test_lab.authenticated = true
	game.test_lab.start()
	await process_frame
	check(game.test_lab.active and state.secure_grid_size() == Vector2i(5, 5) and game.expedition.forge_locks==5, "Temporary testing supplies both expansion steps")
	check(game.upgrade_secure_case() and state.secure_grid_size()==Vector2i(5,6), "Test account can expand to 30 cells")
	check(game.upgrade_secure_case() and state.secure_grid_size()==Vector2i(6,6), "Test account can expand to 36 cells")
	var previous_stock:int=game.expedition.material_count(state, CORE)
	check(not game.upgrade_secure_case() and game.expedition.material_count(state, CORE)==previous_stock, "The max-size test case cannot spend any extra cores")
	game.test_lab.finish()
	check(not game.test_lab.active and state.secure_grid_size() == before, "Leaving temporary testing restores account capacity")
	await process_frame
