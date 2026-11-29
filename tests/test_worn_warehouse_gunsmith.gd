extends SceneTree

class FailingSave extends "res://scripts/save_io.gd":
	func write_json(_path: String, _data: Dictionary) -> bool:
		return false

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func frames() -> void:
	for index in range(5):
		game.hud.refresh(0.25)
		await process_frame

func button(name: String) -> Button:
	return game.hud.modal.find_child(name, true, false) as Button

func click(name: String) -> bool:
	var control := button(name)
	if not is_instance_valid(control) or control.disabled:
		return false
	control.pressed.emit()
	return true

func drag_from(control: Control, point: Vector2, fallback: Callable) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = control.get_global_rect().get_center()
	var grid: InventoryGrid = game.hud.inventory_grid
	if DisplayServer.get_name() == "headless":
		control.gui_input.emit(down)
		check(grid.external_press, "Equipped asset exposes a drag gesture.")
		fallback.call()
		grid.cancel_drag()
		return
	root.warp_mouse(down.position)
	await process_frame
	root.push_input(down, true)
	await process_frame
	check(grid.external_press, "Real mouse-down arms equipped item drag.")
	root.warp_mouse(point)
	await process_frame
	var move := InputEventMouseMotion.new()
	move.position = point
	move.relative = point - down.position
	root.push_input(move, true)
	await process_frame
	check(grid.dragging, "A pointer crosses the drag threshold outside the equipment card.")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = point
	root.push_input(release, true)

func run() -> void:
	var folder := "/tmp/homeward-worn-warehouse-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1, false, "身体装备和仓库") == "", "Isolated profile opens.")
	if game.hud.panel_name == "training_offer":
		game.hud.answer_training_offer(false)
	game.state.inventory.clear()
	game.expedition.warehouse.clear()
	game.state.auto_organize = false
	for slot in game.state.equipped:
		game.state.equipped[slot] = ""
	var gun: Dictionary = game.state._entry("scar_h", 1, 3)
	var helmet: Dictionary = game.state._entry("ballistic_helmet", 1, 3)
	for spec in [["weapon", gun], ["helmet", helmet]]:
		var item: Dictionary = spec[1]
		item.grid_x = -1
		item.grid_y = -1
		game.state.inventory.append(item)
		game.state.equipped[spec[0]] = item.uid
	game.open_base_panel("loadout")
	await frames()
	var grid: InventoryGrid = game.hud.inventory_grid
	var cell := Vector2i(1, 1)
	var destination := grid.get_global_transform() * (grid.section_rect("backpack").position + (Vector2(cell) + Vector2(0.5, 0.5)) * grid.cell_size)
	await drag_from(button("SelectWeaponArt_weapon"), destination, func(): game.move_inventory_item(gun.uid, cell, false))
	await frames()
	check(game.state.equipped.weapon == "" and gun.grid_x == cell.x and gun.grid_y == cell.y, "Gear drops into the exact chosen empty bag cells.")
	check(click("Unequip_helmet"), "Unequip button exists beside the helmet.")
	await frames()
	check(game.state.equipped.helmet == "" and helmet.grid_x >= 0, "Unequip button moves armor to a free bag position.")

	for index in range(25):
		game.expedition.warehouse.append(game.state._entry("scar_h", 1, 0))
	game.state.equip_weapon(gun.uid, "weapon")
	game.open_base_panel("warehouse")
	var base: BaseUI = game.hud.base_ui
	base.warehouse_filter = "ammo"
	base.warehouse_query = "unrelated search"
	await frames()
	var warehouse: ExternalItemGrid = base.warehouse_grid
	var warehouse_point := warehouse.get_global_transform() * Vector2(warehouse.cell_size / 2, InventoryGrid.HEADER_HEIGHT + warehouse.cell_size / 2)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("before-transfer.png"))
	await drag_from(button("WarehouseWorn_weapon"), warehouse_point, func(): game.hud.try_external_item_drop(gun.uid, warehouse_point))
	await frames()
	check(game.state.get_equipped("weapon").is_empty() and game.state.get_item(gun.uid).is_empty(), "Warehouse drag removes the worn gear from its old owner.")
	check(base.warehouse_filter == "weapon" and base.warehouse_query.is_empty(), "Successful transfer reveals the destination category and clears excluding search.")
	check(base.warehouse_page > 0 and not base.warehouse_grid.display_record_for(gun.uid).is_empty(), "Transferred weapon is visible on the exact populated page.")
	check(base.warehouse_grid.selected_key == gun.uid and button("WarehouseWorn_weapon").text == "主", "Selection points to the new record and the worn slot is empty.")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("equipment-transfer.png"))

	var rig: Dictionary = game.state._entry("assault_rig", 1, 3)
	rig.grid_x = -1
	rig.grid_y = -1
	game.state.equipped.rig = rig.uid
	game.state.inventory.append(rig)
	var loose: Dictionary = game.state._entry("ammo_9mm", 60, 0)
	loose.grid_x = 0
	loose.grid_y = game.state.backpack_grid_size().y
	game.state.inventory.append(loose)
	var original := JSON.stringify(game.state.serialize())
	check(not game.store_base_item(rig.uid) and JSON.stringify(game.state.serialize()) == original, "Manual packing protects supplies in a removed rig.")
	var disk: RefCounted = game.save_io
	game.save_io = FailingSave.new()
	check(not game.store_base_item(helmet.uid) and JSON.stringify(game.state.serialize()) == original and game.state.get_item(helmet.uid).uid == helmet.uid, "Failed save restores carried item and never publishes the warehouse transfer.")
	game.save_io = disk

	var old: Dictionary = game.state._entry("plugin_damage", 1, 2)
	old.favorite = true
	var candidate: Dictionary = game.state._entry("plugin_speed", 1, 3)
	var armor_chip: Dictionary = game.state._entry("plugin_armor", 1, 3)
	game.expedition.warehouse.append_array([old, candidate, armor_chip])
	check(bool(game.install_chip(gun.uid, old.uid).ok), "Warehouse gun accepts a compatible installed chip.")
	game.open_base_panel("gunsmith")
	base.gunsmith_ui.gun_uid = gun.uid
	await frames()
	check(click("ChipSlot_%s_0" % gun.uid), "The modification page selects the installed chip socket.")
	check(game.hud.modal.find_child("GunsmithCandidates", true, false).find_child("GunsmithChip_"+candidate.uid, true, false) != null, "Compatible replacement is listed in the shared right panel.")
	check(button("GunsmithChip_"+armor_chip.uid) == null and not is_instance_valid(game.hud.chip_picker), "Incompatible armor chip and old affix popup stay out of the weapon workbench.")
	check(click("GunsmithChip_"+candidate.uid), "Click the compatible chip.")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("chip-replacement.png"))
	game.save_io = FailingSave.new()
	check(click("GunsmithInstall"), "Replace using the right action.")
	await frames()
	check(GameCatalog.installed_plugins(game.expedition._find(game.state, gun.uid))[0].uid == old.uid, "Failed chip replacement preserves the original socket.")
	game.save_io = disk
	check(click("GunsmithChip_"+candidate.uid) and click("GunsmithInstall"), "Retry replacement.")
	await frames()
	var fitted: Dictionary = GameCatalog.installed_plugins(game.expedition._find(game.state, gun.uid))[0]
	check(fitted.uid == candidate.uid and game.expedition._find(game.state, old.uid).favorite, "New chip takes the chosen socket and the displaced chip retains identity and lock.")
	check(click("GunsmithRemove"), "The same side pane can remove that chip.")
	await frames()
	check(GameCatalog.installed_plugins(game.expedition._find(game.state, gun.uid)).is_empty() and not game.expedition._find(game.state,candidate.uid).is_empty(), "Removing a chip returns it to the warehouse.")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("gunsmith.png"))
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	disk = null
	await create_timer(0.15).timeout
	game.queue_free()
	await process_frame
	await process_frame
	print("WORN_WAREHOUSE_GUNSMITH ", checks, " checks / ", failures, " failures | ", folder)
	quit(0 if failures == 0 else 1)
