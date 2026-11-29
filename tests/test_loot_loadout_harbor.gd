extends "res://tests/test_inventory_alignment42.gd"

func node(id: String) -> Control:
	return game.hud.modal.find_child(id, true, false)

func click(point: Vector2) -> void:
	root.warp_mouse(point)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await frame()

func click_control(control: Control) -> void:
	if not is_instance_valid(control):
		check(false, "expected clickable control is missing")
		return
	await click(control.get_global_rect().get_center())

func loot_key_for(uid: String) -> String:
	for record in game.hud.external_grid.records:
		if str(record.item.get("uid", "")) == uid:return str(record.key)
	return ""

func has_full_item_detail() -> bool:
	return is_instance_valid(node("MoreItemDetails")) or not game.hud.inventory_detail.find_children("*", "", true, false).filter(func(child): return child is GameHUD.ItemIcon).is_empty()

func run() -> void:
	directory = "/tmp/homeward-loot-loadout-%d" % OS.get_process_id()
	native = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(directory)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	game.tutorial.set_process(false)
	await frame()
	check(game.start_profile(1, false, "配装点击回归") == "", "temporary profile created")
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot] = ""
	var rifle := wear("weapon", "scar_h", 25)
	var reserve := wear("secondary", "awm", 30)
	var helmet := wear("helmet", "ballistic_helmet", 20)
	wear("backpack", "cargo_pack")
	wear("rig", "siege_rig")
	game.open_base_panel("loadout")
	await frame()
	var ui: BaseUI = game.hud.base_ui
	check(ui.quick_page == "detail" and has_full_item_detail(), "loadout starts with item detail")
	await click_control(node("LoadoutRoute_shop"))
	check(ui.quick_page == "shop", "shop tab opens purchase explicitly")
	await click_control(node("SelectWeaponArt_secondary"))
	check(ui.quick_page == "detail" and game.hud.selected_uid == reserve.uid and has_full_item_detail(), "weapon art click returns shop to matching gun details")
	await click_control(node("LoadoutRoute_ammo"))
	check(ui.quick_page == "ammo", "ammo tab opens direct purchasing")
	var gear: Control = game.hud.equipment_targets.helmet
	var icon: Control = gear.find_children("*", "", true, false).filter(func(child): return child is GameHUD.ItemIcon)[0]
	await click_control(icon)
	check(ui.quick_page == "detail" and game.hud.selected_uid == helmet.uid and has_full_item_detail(), "armor icon click returns ammo tab to matching gear details")
	await click_control(node("SelectEquipment_weapon"))
	check(ui.quick_page == "detail" and game.hud.selected_uid == rifle.uid, "weapon name click displays matching gun details")
	await capture("loadout")
	await click_control(node("SelectEquipment_legs"))
	check(ui.quick_page == "shop" and ui.selected_slot == "legs" and game.hud.selected_uid == "", "empty slot still opens appropriate shopping")

	game.deploy_raid("dam", "normal")
	var loot_gun: Dictionary = make("mp5", 12)
	var loot_med: Dictionary = make("bandage", 0, 1)
	var box: Dictionary = game.world.add_loot_bag("harbor_loot_actions", game.player_pos, [loot_gun,loot_med], "行动物资箱")
	game.active_container = str(box.id)
	game.hud.selected_uid = ""
	game.hud.close_panels()
	game.hud.toggle_panel("loot")
	await frame()
	check(game.hud.inventory_detail == node("LootSelectionActions"), "loot uses compact action area")
	check(game.hud.equipment_targets.size() == 7 and game.hud.external_grid.dimensions == Vector2i(8,10), "loot keeps existing targets and slot geometry")
	var key := loot_key_for(str(loot_gun.uid))
	var container: ExternalItemGrid = game.hud.external_grid
	var display := container.display_record_for(key)
	if display.is_empty():
		check(false, "loot fixture weapon is absent from the visible grid")
		quit(1)
		return
	var point: Vector2 = container.get_global_transform()*container.record_rect(display).get_center()
	await click(point)
	check(game.hud.selected_external_key == key and not has_full_item_detail(), "clicking gun from loot avoids long gun inspector")
	check(is_instance_valid(node("TakeExternalItem")) and is_instance_valid(node("EquipExternal_secondary")), "taking and direct equip buttons remain")
	await capture("loot_external")
	await click_control(node("EquipExternal_secondary"))
	check(game.state.get_equipped("secondary").uid == loot_gun.uid and game.state.get_item(reserve.uid).uid == reserve.uid, "button equips loot gun and keeps displaced gun")
	await click_control(node("SelectWeaponArt_secondary"))
	check(game.hud.selected_uid == loot_gun.uid and not has_full_item_detail(), "clicking carried weapon in loot keeps actions-only layout")
	check(is_instance_valid(node("DepositContainer_" + str(loot_gun.uid))), "carried gear retains quick deposit action")
	await capture("loot_carried")
	await click_control(node("DepositContainer_" + str(loot_gun.uid)))
	key = loot_key_for(str(loot_gun.uid))
	check(game.state.get_item(loot_gun.uid).is_empty() and not key.is_empty(), "deposit moves same instance into open container")
	var target: Vector2 = game.hud.equipment_targets.secondary.get_global_rect().get_center()
	check(game.hud.try_external_source_drop("loot", key, target, false), "gear target allows dragging the same weapon back")
	await frame()
	check(game.state.get_equipped("secondary").uid == loot_gun.uid and game.hud.external_grid.record_for(key).is_empty(), "drag did not duplicate equipment")
	game.hud.close_panels()
	game.hud.toggle_panel("inventory")
	game.hud._select_grid_item(str(loot_gun.uid))
	await frame()
	check(has_full_item_detail(), "ordinary inventory still presents complete weapon information")

	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	await create_timer(0.15).timeout
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.queue_free()
	await process_frame
	print("HARBOR_LOOT_LOADOUT ", checks, " checks / ", failures.size(), " failures | ", directory)
	quit(0 if failures.is_empty() else 1)
