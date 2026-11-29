extends SceneTree
## Exercise protected carry through the real loot, inventory, save and failure routes.

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func run() -> void:
	var profile_dir := "/tmp/homeward-secure-61-" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(profile_dir)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = profile_dir
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	await process_frame
	await process_frame
	check(game.start_profile(1, false, "保险箱验证").is_empty(), "isolated profile starts")
	var state: SurvivalState = game.state
	state.inventory.clear()
	for slot in state.equipped:
		state.equipped[slot] = ""
	check(state.secure_grid_size() == Vector2i(3, 3), "new expedition case has nine cells")
	check(state.receive_and_equip({"id": "hiking_pack", "qty": 1, "rarity": 0}, "backpack").ok, "field pack")
	check(state.receive_and_equip({"id": "tactical_rig", "qty": 1, "rarity": 0}, "rig").ok, "field rig")

	for row in 9:
		check(state.receive_entry(state._entry("bandage", 1, 0)), "cheap stock %d" % row)
	check(state.secure_items().size() == 9, "inexpensive belongings occupy the available case")
	var bound_weapon := state._entry("glock17", 1, 6)
	bound_weapon.upgrade=100
	var unbound_price := GameCatalog.item_value(bound_weapon)
	bound_weapon.bound=true
	check(unbound_price>GameCatalog.item_value(state.secure_items()[0]) and game.expedition.sale_value(bound_weapon)==0, "high nominal value can have zero shop resale")
	check(state.receive_entry(bound_weapon) and not state.item_is_secured(state.get_item(bound_weapon.uid)), "secure organizer ranks by the actual sale quote")
	var rare := state._entry("stellar_tear", 1, 5)
	check(state.receive_entry(rare), "rare treasure is carried")
	check(state.item_is_secured(state.get_item(rare.uid)), "new treasure displaces cheaper supplies")
	check(state.count_item("bandage") == 9 and state.secure_items().size() == 6, "replaced supplies move to ordinary cells with no loss")
	check(state.secure_value() >= GameCatalog.item_value(rare), "protected value counts whole entries")

	var snapshot := state.serialize()
	var saved := SurvivalState.new()
	saved.deserialize(snapshot, "extraction")
	check(saved.item_is_secured(saved.get_item(rare.uid)), "serialization retains protected identity and placement")
	var legacy := snapshot.duplicate(true)
	legacy.auto_organize = false
	for entry: Dictionary in legacy.inventory:
		if int(entry.grid_y) >= SurvivalState.SECURE_FIRST_ROW:
			entry.grid_x = -2
			entry.grid_y = -2
	saved.deserialize(legacy, "extraction")
	check(saved.get_item(rare.uid).id == rare.id and saved.count_item("bandage") == 9, "old layout keeps every original item")
	check(saved.get_item(rare.uid).grid_y >= 0, "old unplaced fixture is recovered")

	state.set_auto_organize(false)
	var safe_item := state.get_item(rare.uid)
	var safe_position := Vector2i(safe_item.grid_x, safe_item.grid_y)
	check(state.apply_bag_expansion(str(state.equipped.backpack)), "backpack expands without moving secure cells")
	check(Vector2i(safe_item.grid_x, safe_item.grid_y) == safe_position, "rig-row shift cannot move secure cells")
	check(not state.can_place(rare.uid, Vector2i(2, SurvivalState.SECURE_FIRST_ROW + 2), false), "case rejects overflow")
	var loose := state._entry("knife",1,0)
	var bag_height := state.backpack_grid_size().y
	check(state.insert_entry_at(loose,Vector2i(6,bag_height),false),"a compatible non-supply item can be dropped into the rig")
	check(state.get_item(loose.uid).grid_y==bag_height,"manual rig placement uses its actual row")
	check_rig_sorting()
	check_retired_rigs()

	game.open_base_panel("loadout")
	game.hud.refresh(.2)
	await process_frame
	var grid: InventoryGrid = game.hud.inventory_grid
	if not is_instance_valid(grid):
		check(false, "loadout grid opens (%s/%s)" % [game.hud.panel_name, game.hud.base_ui.tab])
		quit(1)
		return
	var rig := grid.section_rect("rig")
	var secure := grid.section_rect("secure")
	check(secure.has_area() and secure.position.x >= rig.end.x and is_equal_approx(secure.position.y, rig.position.y), "case renders beside the rig")
	var point: Vector2 = grid.get_global_transform() * (secure.position + Vector2.ONE * (grid.cell_size * 0.5))
	check(grid.cell_at_global(point) == Vector2i(0, SurvivalState.SECURE_FIRST_ROW), "case routes pointer to its actual cells")
	var viewports := [Vector2(656, 450), Vector2(1040, 630), Vector2(350, 330)]
	for available: Vector2 in viewports:
		for strategy: String in ["stacked", "split"]:
			var pack := Vector2i(16, 20)
			var rig_dims := Vector2i(16, 10)
			var safe := Vector2i(3, 3)
			var cell_size := InventoryGrid.fitted_cell_size(pack, rig_dims, available, strategy, 52, safe)
			var layout := InventoryGrid.layout_size(pack, rig_dims, floorf(cell_size), strategy, safe)
			check(layout.x <= available.x and layout.y <= available.y, "grid fits %s %s" % [available, strategy])

	game.open_base_panel("secure_storage")
	game.hud.refresh(.2)
	await process_frame
	var upgrade = game.hud.modal.find_child("SecureStorageUpgrade", true, false)
	check(upgrade != null and upgrade.disabled, "growth route previews an unavailable upgrade")
	check(state.secure_grid_size() == Vector2i(3, 3), "preview does not grant capacity")
	var retained := state.secure_items().map(func(item):return str(item.uid))
	game.deploy_raid("dam", "normal")
	check(game.in_raid, "raid deploys with case")
	var field_item := state._entry("m4a1", 1, 0)
	check(state.receive_entry(field_item) and not state.item_is_secured(state.get_item(field_item.uid)), "ordinary field loot goes to the backpack")
	game.return_after_death()
	check(not game.in_raid and state.inventory.size() == retained.size(), "death preserves only secure contents")
	check(state.get_item(field_item.uid).is_empty() and state.get_equipped("backpack").is_empty(), "ordinary loot and worn gear are still lost")
	check(state.item_is_secured(state.get_item(rare.uid)), "death retains the protected treasure")
	check(int(game.raid_report.secure_groups) == retained.size() and int(game.raid_report.carried_value) == state.secure_value(), "settlement accounts for recovered property")
	check(game.load_game(), "the settled profile can be reloaded")
	check(game.state.get_item(rare.uid).id == rare.id, "protected UID persists on disk")

	for reason: String in ["abandon", "timeout"]:
		game.open_base_panel("home")
		game.deploy_raid("dam", "normal")
		check(game.in_raid, "retry deploys for " + reason)
		if reason == "abandon":
			game.abandon_raid()
		else:
			game.raid_elapsed = 99999
			game._tick_raid(.01)
		check(not game.in_raid and game.state.item_is_secured(game.state.get_item(rare.uid)), "security applies to " + reason)
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("SECURE_STORAGE_61 %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_rig_sorting() -> void:
	var state := SurvivalState.new()
	state.reset()
	state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	state.set_progression_mode("classic")
	check(state.receive_and_equip({"id":"tactical_rig","qty":1,"rarity":0},"rig").ok,"rig priority fixture")
	var stock := state._entry("ammo_9mm",12,0)
	var medicine := state._entry("bandage",1,0)
	var weapon := state._entry("knife",1,0)
	for entry: Dictionary in [stock,medicine,weapon]:check(state.receive_entry(entry),"inventory item "+str(entry.id))
	check(state.auto_sort(),"mixed inventory organizes")
	var rig_row := state.backpack_grid_size().y
	check(int(state.get_item(stock.uid).grid_y)>=rig_row and int(state.get_item(medicine.uid).grid_y)>=rig_row,"ammo and medicine receive the first rig cells")
	check(int(state.get_item(weapon.uid).grid_y)<rig_row,"other loot prefers available backpack cells")

func check_retired_rigs() -> void:
	var state := SurvivalState.new()
	state.reset()
	var markets := ExpeditionState.shop_offers()
	for id: String in GameCatalog.RETIRED_RIGS:
		check(not state.catalog.has(id) and not markets.has(id),"retired rig no longer offered: "+id)
	state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	var wearing := state._entry("assault_rig",1,4)
	wearing.id="siege_rig"
	wearing.upgrade=26
	wearing.favorite=true
	wearing.plugins=["plugin_grid"]
	state.inventory.append(wearing)
	state.equipped.rig=wearing.uid
	for index in range(86):
		var loot := state._entry("bandage",1,0)
		loot.grid_x=index%14
		loot.grid_y=5+index/14
		state.inventory.append(loot)
	var loaded := SurvivalState.new()
	loaded.deserialize(state.serialize(),"extraction")
	var migrated := loaded.get_equipped("rig")
	check(migrated.id=="assault_rig" and migrated.uid==wearing.uid,"old rig converts in the same equipped slot and UID")
	check(migrated.upgrade==26 and migrated.favorite and "plugin_grid" in migrated.plugins,"migration retains enhancements, chips and favorite status")
	check(loaded.count_item("bandage")==86,"old large rig goods survive downsizing and overflow")
	var nested_loot := {"items":[["modular_rig",1,4,23]]}
	game._migrate_retired_items(nested_loot)
	check(nested_loot.items[0]==["assault_rig",1,4,23],"old chest goods keep enhancement on model conversion")
