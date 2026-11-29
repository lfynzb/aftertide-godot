extends SceneTree

class FailingSave extends "res://scripts/save_io.gd":
	func write_json(_path: String, _data: Dictionary) -> bool:
		return false

var game
var checks := 0
var failures := 0
var visual := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func frames() -> void:
	for step in range(4):
		game.hud.refresh(0.2)
		await process_frame

func left_button(pressed: bool, position: Vector2) -> InputEventMouseButton:
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = pressed
	input.position = position
	return input

func gun() -> Dictionary:
	return game.state.get_equipped("weapon")

func carried(id: String, tier: int = 0, favorite: bool = false) -> Dictionary:
	var item: Dictionary = game.state._entry(id, 1, tier)
	item.favorite = favorite
	check(game.state.receive_entry(item), "fixture has room for " + id)
	return game.state.get_item(str(item.uid))

func find_carried(id: String) -> Dictionary:
	for item: Dictionary in game.state.inventory:
		if item.id == id:return item
	return {}

func fill_bag() -> void:
	var dims: Vector2i = game.state.backpack_grid_size()
	var ammo_id: String = game.state.catalog[gun().id].ammo_type
	for y in range(dims.y):
		for x in range(dims.x):
			var item: Dictionary = game.state._entry(ammo_id, 60, 0)
			item.grid_x = x
			item.grid_y = y
			game.state.inventory.append(item)

func run() -> void:
	var folder := "/tmp/homeward-harbor-attachments-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1, false, "配件拖放") == "", "isolated profile starts")
	game.state.inventory.clear()
	game.expedition.warehouse.clear()
	game.state.auto_organize = false
	for slot in game.state.equipped:game.state.equipped[slot] = ""
	var rifle: Dictionary = game.state._entry("scar_h", 1, 0)
	rifle.attachments = {"optic": "red_dot"}
	rifle.attachment_rarities = {"optic": 4}
	rifle.attachment_favorites = {"optic": true}
	rifle.grid_x = -1
	rifle.grid_y = -1
	game.state.inventory.append(rifle)
	game.state.equipped.weapon = rifle.uid
	var part := carried("scope_4x", 3, true)
	game.open_base_panel("loadout")
	await frames()
	game.hud._select_grid_item(str(rifle.uid))
	await frames()
	var grid: InventoryGrid = game.hud.inventory_grid
	var start := grid._item_rect(part).get_center()
	var optic: Control = game.hud.inventory_detail.find_child("AttachmentSlot_%s_optic" % rifle.uid, true, false)
	check(is_instance_valid(optic), "inspected rifle shows optic target")
	grid._gui_input(left_button(true, start))
	await frames()
	check(game.hud.selected_uid == rifle.uid and is_instance_valid(optic), "mouse-down preserves the inspected slot")
	var motion := InputEventMouseMotion.new()
	motion.position = start + Vector2(8,0)
	grid._gui_input(motion)
	check(grid.dragging, "module drag starts from normal mouse events")
	var rotate := InputEventKey.new()
	rotate.keycode = KEY_R
	rotate.pressed = true
	grid._input(rotate)
	check(grid.dragging and grid.drag_rotated, "module drag still supports R rotation")
	var target := optic.get_global_rect().get_center()
	if visual:
		root.warp_mouse(target)
		await process_frame
		grid._input(left_button(false, target))
	else:
		check(game.hud.try_external_item_drop(str(part.uid), target, true), "carried optic release chooses selected socket")
		grid.cancel_drag()
	await frames()
	check(gun().attachments.optic == "scope_4x" and gun().attachment_rarities.optic == 3 and gun().attachment_favorites.optic, "incoming optic retains tier and lock")
	var old := find_carried("red_dot")
	check(not old.is_empty() and old.rarity == 4 and old.favorite, "occupied mount returns original optic with rarity and lock")
	check(game.state.get_item(str(part.uid)).is_empty(), "source instance consumed exactly once")
	grid = game.hud.inventory_grid
	start = grid._item_rect(old).get_center()
	grid._gui_input(left_button(true, start))
	grid._gui_input(left_button(false, start))
	await frames()
	check(game.hud.selected_uid == old.uid, "click without drag still opens selected module details")

	var stored: Dictionary = game.state._entry("vertical_grip", 1, 2)
	game.expedition.warehouse.append(stored)
	game.expedition.revision += 1
	game.open_base_panel("warehouse")
	game.hud.base_ui.warehouse_filter = "attachment"
	await frames()
	game.hud._select_grid_item(str(rifle.uid))
	await frames()
	var warehouse: ExternalItemGrid = game.hud.base_ui.warehouse_grid
	var grip: Control = game.hud.inventory_detail.find_child("AttachmentSlot_%s_grip" % rifle.uid, true, false)
	var detail_scroll: ScrollContainer = game.hud.inventory_detail.get_parent()
	detail_scroll.ensure_control_visible(grip)
	await frames()
	var warehouse_point := warehouse.record_rect(warehouse.display_record_for(str(stored.uid))).get_center()
	warehouse._gui_input(left_button(true, warehouse_point))
	await frames()
	check(game.hud.selected_uid == rifle.uid and is_instance_valid(grip), "warehouse part press preserves inspected socket")
	motion.position = warehouse_point + Vector2(8, 0)
	warehouse._gui_input(motion)
	check(warehouse.dragging, "warehouse module drag starts from normal mouse events")
	target = grip.get_global_rect().get_center()
	if visual:
		root.warp_mouse(target)
		await process_frame
		warehouse._input(left_button(false, target))
	else:
		check(game.hud.try_external_source_drop("warehouse", str(stored.uid), target, false), "warehouse source installs into the selected rifle")
		warehouse.cancel_drag()
	await frames()
	check(gun().attachments.grip == "vertical_grip" and game.expedition.warehouse.is_empty(), "warehouse part consumed exactly once")
	var depot_rifle: Dictionary = game.state._entry("scar_h",1,0)
	SurvivalState.replace_mounted_attachment(depot_rifle,"optic",{"id":"scope_8x","rarity":5,"favorite":false})
	game.expedition.warehouse.append(depot_rifle)
	check(game.transfer_gun_attachment(str(rifle.uid),str(depot_rifle.uid),"optic"),"installed attachment transfers from a warehouse weapon")
	var stored_gun: Dictionary = game.expedition._find(game.state,str(depot_rifle.uid))
	check(gun().attachments.optic == "scope_8x" and stored_gun.attachments.optic == "scope_4x", "warehouse transfer swaps the occupied mounts")
	check(game.transfer_gun_attachment(str(rifle.uid),str(depot_rifle.uid),"optic") and gun().attachment_favorites.optic,
		"opposite transfer restores the incoming mount rarity and lock")

	# Fixed in-raid container shared by all of the following tests.
	game.deploy_raid("dam", "normal")
	check(game.in_raid, "attachment test enters the real raid mode")
	game.state.inventory = [gun()]
	fill_bag()
	var box := {"id": "harbor_mount_test", "type": "crate", "name": "配件箱", "pos": game.player_pos, "contents": [], "looted": false, "searched": false}
	game.world.objects.append(box)
	game.active_container = str(box.id)
	var muzzle_part: Dictionary = game.state._entry("suppressor", 1, 5)
	muzzle_part.favorite = true
	var next_optic: Dictionary = game.state._entry("scope_8x", 1, 5)
	box.contents = [muzzle_part, next_optic]
	game.hud.close_panels()
	game.hud.toggle_panel("loot")
	await frames()
	var gun_card: Vector2 = game.hud.equipment_targets.weapon.get_global_rect().get_center()
	var key: String = game._source_key(muzzle_part)
	check(game.state.occupied_cells() == 30, "backpack is full before direct mount")
	check(game.hud.external_drop_preview(muzzle_part, gun_card, false), "direct compatible onto gear card previews correctly")
	if visual:
		var loot: ExternalItemGrid = game.hud.external_grid
		var loot_point := loot.record_rect(loot.display_record_for(key)).get_center()
		loot._gui_input(left_button(true, loot_point))
		motion.position = loot_point + Vector2(8, 0)
		loot._gui_input(motion)
		check(loot.dragging, "container module drag starts from normal mouse events")
		root.warp_mouse(gun_card)
		await process_frame
		loot._input(left_button(false, gun_card))
	else:
		check(game.hud.try_external_source_drop("loot", key, gun_card, false), "empty socket mounts directly from external box without a free cell")
	await frames()
	check(gun().attachments.muzzle == "suppressor" and gun().attachment_rarities.muzzle == 5 and gun().attachment_favorites.muzzle, "external installation carries rarity and lock")
	check(box.contents.size() == 1 and box.contents[0].id == "scope_8x", "successful drop consumes precisely one source")
	check(not game.receive_external_item("loot", key, Vector2i(-1, -1), false, "", str(rifle.uid)), "repeated source key cannot duplicate item")
	key = game._source_key(next_optic)
	gun_card = game.hud.equipment_targets.weapon.get_global_rect().get_center()
	check(game.hud.try_external_source_drop("loot", key, gun_card, false), "full backpack can exchange an occupied mount directly from loot")
	check(gun().attachments.optic == "scope_8x" and box.contents.size() == 1 and box.contents[0].id == "scope_4x", "displaced optic remains in the external source when the backpack is full")
	check(int(box.contents[0].rarity) == 3 and bool(box.contents[0].favorite), "external exchange preserves the previous optic tier and favorite state")

	key = game._source_key(box.contents[0])
	var returned_size: Vector2i = game.state.item_size({"id": "scope_4x"})
	for x in range(returned_size.x):
		game.state.inventory.pop_back()
	var previous: Dictionary = game.state.serialize()
	var save = game.save_io
	game.save_io = FailingSave.new()
	check(not game.receive_external_item("loot", key, Vector2i(-1, -1), false, "", str(rifle.uid)), "storage writer failure cancels direct attachment")
	game.save_io = save
	check(game.state.serialize() == previous and box.contents.size() == 1 and box.contents[0].id == "scope_4x", "failed save restores gun, source, bag and progress")
	check(game.receive_external_item("loot", key, Vector2i(-1, -1), false, "", str(rifle.uid)), "retried swap succeeds when there is room")
	old = find_carried("scope_8x")
	check(gun().attachments.optic == "scope_4x" and old.rarity == 5 and box.contents.is_empty(), "external swap returns precise metadata and empties source")
	check(game.load_game() and gun().attachments.optic == "scope_4x", "completed swap persists through ordinary raid reload")
	check(gun().attachment_favorites.optic, "favorite remains locked after reload")

	var enemy: Dictionary = game.state._entry("scar_h", 1, 0)
	SurvivalState.replace_mounted_attachment(enemy,"optic",{"id":"red_dot","rarity":4,"favorite":true})
	var loot := {"id":"attachment_mount_test","type":"crate","name":"敌人背包","pos":game.player_pos,"contents":[enemy],"looted":false,"searched":true}
	game.world.objects.append(loot)
	game.active_container = loot.id
	game.hud.close_panels()
	game.hud.toggle_panel("loot")
	await frames()
	key=game._source_key(enemy)
	game.hud._select_external_record("loot",key)
	await frames()
	var enemy_slot: Control = game.hud.inventory_detail.find_child("AttachmentSlot_%s_optic" % key,true,false)
	check(is_instance_valid(enemy_slot), "loot selection shows a draggable part without the weapon details")
	var mounted_payload := {"kind":"attachment","uid":key,"socket":"optic","external_source":"loot"}
	var enemy_part: Dictionary = game.hud.mounted_module(key,"attachment","optic","loot")
	gun_card=game.hud.equipment_targets.weapon.get_global_rect().get_center()
	check(game.hud.module_drag_preview(mounted_payload,enemy_part,gun_card), "mounted enemy part previews on equipped gun")
	check(game.hud.finish_module_drag(mounted_payload,enemy_part,gun_card), "enemy mounted optic transfers without taking the host weapon")
	check(gun().attachments.optic == "red_dot" and gun().attachment_favorites.optic and loot.contents.size() == 1 and enemy.attachments.optic == "scope_4x",
		"full bag returns the preceding mount to a compatible source and keeps both weapon identities")

	var secondary: Dictionary = game.state._entry("scar_h",1,0)
	SurvivalState.replace_mounted_attachment(secondary,"optic",{"id":"scope_4x","rarity":3,"favorite":false})
	secondary.grid_x = -1
	secondary.grid_y = -1
	game.state.inventory.append(secondary)
	game.state.equipped.secondary=secondary.uid
	await frames()
	var source_slot: Control=game.hud.equipment_targets.secondary.find_child("AttachmentSlot_%s_optic" % secondary.uid,true,false)
	check(is_instance_valid(source_slot), "second weapon exposes its installed part as a drag source")
	if is_instance_valid(source_slot):
		source_slot.gui_input.emit(left_button(true,source_slot.size*.5))
		game.hud.rebuild_current_panel()
		await frames()
		check(is_instance_valid(source_slot) and game.hud.module_drag.source!=null, "panel refresh defers while a mounted source holds the mouse")
		game.hud.module_drag.cancel()
	var owned_payload := {"kind":"attachment","uid":secondary.uid,"socket":"optic","external_source":""}
	var owned_part: Dictionary = game.hud.mounted_module(str(secondary.uid),"attachment","optic")
	gun_card=game.hud.equipment_targets.weapon.get_global_rect().get_center()
	previous=game.state.serialize()
	game.save_io=FailingSave.new()
	check(not game.hud.finish_module_drag(owned_payload,owned_part,gun_card) and game.state.serialize() == previous,
		"mounted transfer rolls back both guns when saving fails")
	game.save_io=save
	check(game.hud.finish_module_drag(owned_payload,owned_part,gun_card), "equipped gun swap works from socket onto gun card")
	secondary=game.state.get_equipped("secondary")
	check(gun().attachments.optic == "scope_4x" and secondary.attachments.optic == "red_dot" and secondary.attachment_favorites.optic,
		"occupied gun-to-gun swap returns the previous optic to its compatible source")

	game.state.inventory = [gun(),secondary]
	fill_bag()
	SurvivalState.replace_mounted_attachment(gun(),"magazine",{"id":"extended_mag","rarity":2,"favorite":true})
	var loaded := int(GameCatalog.weapon_stats(gun()).magazine)
	gun().ammo=loaded
	gun().ammo_rarity=4
	var reload_part: Dictionary = game.state._entry("quick_mag",1,3)
	loot.contents=[reload_part]
	check(game.receive_external_item("loot",game._source_key(reload_part),Vector2i(-1,-1),false,"",str(rifle.uid)),
		"full bag can swap to a smaller loot magazine")
	var unloaded := 0
	var returned_mag: Dictionary = {}
	for item: Dictionary in loot.contents:
		if item.id=="extended_mag":returned_mag=item
		if item.id==game.state.catalog[gun().id].ammo_type and int(item.rarity)==4:unloaded+=int(item.qty)
	check(gun().attachments.magazine == "quick_mag" and unloaded==loaded-int(gun().ammo) and unloaded>0,
		"shrink returns the exact number and quality of rounds to the source when carrying space is full")
	check(bool(returned_mag.get("favorite",false)), "smaller loot magazine returns the original favorite part")

	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	await create_timer(0.15).timeout
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	print("HARBOR_ATTACHMENT_DRAG ", "windowed" if visual else "headless", " | ", checks, " checks / ", failures, " failures | ", folder)
	quit(1 if failures else 0)
