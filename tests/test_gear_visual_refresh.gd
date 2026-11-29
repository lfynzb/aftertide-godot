extends SceneTree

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

func run() -> void:
	var folder := OS.get_temp_dir().path_join("homeward-visual-refresh-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.tutorial.set_process(false)
	await frame()
	game.start_mode("extraction", false)
	await frame()
	check(not GameCatalog.items().values().any(func(item): return item.get("kind", "") == "food"), "Food is absent from the catalog.")
	check(not GameCatalog.recipes().has("stew") and not GameCatalog.builds().has("raincatcher"), "Cooking and drinking-water construction are retired.")
	var fixed_sprite_ids := {}
	for roster in [
		ItemArt.OUTFITTER_SPRITES.keys(), ItemArt.MODULE_SPRITES.keys(), ItemArt.SIGNATURE_COLLECTIBLE_SPRITES,
		ItemArt.MEME_SPRITES, ItemArt.KEEPSAKE_SPRITES, ItemArt.CONTAINER_RELICS, ItemArt.NIGHT_TREASURE_IDS,
		ItemArt.COMMON_SALVAGE_SPRITES, ItemArt.MERIDIAN_SPRITES, ItemArt.VALUABLE_SPRITES, ItemArt.HARDWARE_SPRITES,
		ItemArt.CAR_MODEL_SPRITES, ItemArt.CAR_MODEL_GOLD_RED_SPRITES, ItemArt.CAR_MODEL_RAINBOW_SPRITES,
	]:
		for sprite_id: String in roster:
			fixed_sprite_ids[sprite_id] = true
	var missing_art: Array[String] = []
	for id: String in RaidCatalog.collectibles():
		var definition: Dictionary = GameCatalog.items()[id]
		if fixed_sprite_ids.has(id) or definition.has("curio_sprite") or definition.has("trophy_sprite"):
			continue
		var symbol := ItemArt._symbol(id, definition)
		if symbol not in ItemArt.RELIC_SYMBOLS and symbol not in ItemArt.TREASURE_SYMBOLS and symbol not in ItemArt.DAILY_SYMBOLS and symbol not in ItemArt.ARCHIVE_SYMBOLS:
			missing_art.append(id)
	check(missing_art.is_empty(), "Every current collection entry has painted artwork: %s" % [missing_art])
	var old_state: Dictionary = game.state.serialize()
	old_state.hunger = 0
	old_state.thirst = 0
	old_state.inventory.append({"id":"water","uid":"old_water","qty":3})
	old_state.inventory.append({"id":"medkit","uid":"old_medical","qty":1})
	game.state.deserialize(old_state, "extraction")
	check(game.state.count_item("water") == 0 and game.state.count_item("medkit") == 1, "Old food is retired while medication survives.")
	game.state.health = 45
	game.state.tick(10.0, false, true)
	check(game.state.health == 45 and not game.state.serialize().has("hunger"), "Old hunger values cannot cause damage or return to the save.")
	game._quick_use("medical")
	check(not game.medicine_action.uid.is_empty(), "Quick healing still starts a medication.")
	game.medicine_action.cancel()

	game.open_base_panel("awakening")
	await frame()
	var direct: Node = game.hud.modal.find_child("AwakeningStage", true, false)
	var confirm: Button = game.hud.modal.find_child("OperatorAwakeningUnlock", true, false)
	check(is_instance_valid(direct) and is_instance_valid(confirm) and confirm.disabled, "Awakening has its own panel and requires a stone.")
	game.expedition.warehouse.append(game.state._entry("awaken_stone", 1, 6))
	game.hud.rebuild_current_panel()
	await frame()
	var role: Button = game.hud.modal.find_child("AwakeningRoster_monkey", true, false)
	role.pressed.emit()
	await frame()
	confirm = game.hud.modal.find_child("OperatorAwakeningUnlock", true, false)
	check(not confirm.disabled, "The selected role can awaken with a warehouse stone.")
	confirm.pressed.emit()
	await frame()
	check(game.operators.awakening_preview("monkey").owned and game.expedition.material_count(game.state, "awaken_stone") == 0, "One stone permanently awakens the selected role.")
	check(not game.operators.awakening_preview("medic").owned, "The other role is unaffected.")
	check(game.load_game() and game.operators.awakening_preview("monkey").owned, "Awakening survives a real save and reload.")

	game.deploy_raid("dam", "normal")
	var box: Dictionary = game.world.objects.filter(func(entry): return entry.type == "crate")[0]
	var snapshot: Dictionary = game._snapshot_zone()
	for record in snapshot.objects:
		if record.id == box.id:
			record.contents = [{"id":"water","qty":2}]
			record.looted = true
			record.searched = true
			break
	snapshot.drops.append({"id":"bread","qty":1,"pos":[game.player_pos.x,game.player_pos.y]})
	game._restore_zone(snapshot)
	box = game._find_object(str(box.id))
	game._ensure_container_contents(box)
	check(box.get("looted", false) and box.contents.is_empty(), "An old searched container stays empty after food is removed.")
	check(game.drops.is_empty(), "Old ground food is removed on load.")
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	await process_frame
	print("GEAR_VISUAL_REFRESH %d checks / %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func frame() -> void:
	for index in 4:
		game.hud.refresh(0.1)
		await process_frame
