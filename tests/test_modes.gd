extends SceneTree

# Actual main scene; never reads or writes the player's normal save directory.
const SAVE_DIR := "/tmp/homeward_modes_test"
var game
var checks := 0
var failures := 0
var finished := false
var originals: Dictionary = {}
var watchdog: Timer
var classic_state: Dictionary = {}
var classic_bytes := ""
var gun_a := ""
var gun_b := ""
var searched_id := ""

func _initialize() -> void:
	watchdog = Timer.new()
	watchdog.one_shot = true
	watchdog.autostart = true
	watchdog.wait_time = 120
	root.add_child(watchdog)
	watchdog.timeout.connect(func():
		if not finished:
			check(false, "mode integration timed out after a runtime error")
			_finish())
	call_deferred("_run")

func check(condition: bool, description: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)
	return condition

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	for name in ["classic.json", "classic.json.tmp", "classic.json.pre05.bak", "classic.json.pre04.bak", "classic.json.pre03.bak", "classic.json.v1.bak", "extraction.json", "extraction.json.tmp", "extraction.json.pre05.bak", "extraction.json.pre04.bak", "extraction.json.pre03.bak", "extraction.json.coin_settings.json", "extraction.json.coin_settings.json.tmp"]:
		var path: String = SAVE_DIR + "/" + name
		originals[path] = {"exists": FileAccess.file_exists(path), "bytes": FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()}
	# The default-start regression must not inherit an earlier isolated coin-editor fixture.
	if FileAccess.file_exists(SAVE_DIR + "/extraction.json.coin_settings.json"):
		DirAccess.remove_absolute(SAVE_DIR + "/extraction.json.coin_settings.json")
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = SAVE_DIR
	game.save_path = SAVE_DIR + "/classic.json"
	root.add_child(game)
	game.set_process(false)
	_test_intro_guard()
	game.start_mode("classic", false)
	check(game.game_mode == "classic" and game.world.zone_id == "island", "classic mode begins on island")
	_test_nearby()
	_test_dual_weapons()
	_test_encumbrance()
	_test_difficulty_and_spitters()
	game.state.reset()
	game.state.level = 3
	game.state.xp = 37
	game.state.skills.carry = 2
	game.player_pos = game.world.spawn_position
	game.set_difficulty({"health": 1.0, "damage": 1.0, "speed": 1.0, "density": 1.0, "ranged": 0.15})
	game.save_game(false)
	classic_state = game.state.serialize().duplicate(true)
	_test_base()
	_test_raid_reload()
	_test_extraction()
	_test_fresh_raid_and_death()
	_test_mode_save_independence()
	_test_failed_mode_switch()
	_finish()

func _entry(id: String) -> Dictionary:
	for entry in game.state.inventory:
		if entry.id == id: return entry
	return {}

func _ensure(id: String, quantity: int = 1) -> Dictionary:
	var deficit: int = quantity - game.state.count_item(id)
	if deficit > 0: check(game.state.add_item(id, deficit), "fixture inventory has room for " + id)
	return _entry(id)

func _combat_origin() -> Vector2:
	for y in range(-180, 250, 24):
		for x in range(-180, 250, 24):
			var p: Vector2 = game.world.spawn_position + Vector2(x, y)
			if game.world.is_walkable(p, 18) and game.world.is_walkable(p + Vector2(180, 0), 18) and game._line_clear(p, p + Vector2(180, 0)):
				return p
	check(false, "open combat fixture area exists")
	return game.world.spawn_position

func _enemy(pos: Vector2, kind: String = "zombie") -> Dictionary:
	return {"id": "mode_fixture", "pos": pos, "home": pos, "kind": kind, "health": 100.0, "max_health": 100.0, "facing": Vector2.LEFT, "cooldown": 0.0, "alert": 8.0, "stun": 0.0, "phase": 0.0, "windup": 0.0, "shot_dir": Vector2.ZERO, "path": [], "repath": 0.0, "wander": 0.0}

func _test_nearby() -> void:
	var crate: Dictionary = game.world.get_object("island_starter")
	game.player_pos = crate.pos + Vector2(0, 48)
	var before: int = game.state.count_item("bandage")
	var listed: Array = game.nearby_items()
	var found := false
	for row in listed:
		if row.kind == "container" and row.id == crate.id:
			found = true
			check(row.contents.size() == crate.items.size(), "nearby UI lists actual typed container contents")
	check(found, "nearby list includes reachable starter container")
	check(game.state.count_item("bandage") == before, "listing nearby loot does not silently take it")
	game.open_nearby_container(crate.id)
	game.take_loot_item(0)
	check(game.state.count_item("bandage") == before + 3, "taking a real listed container row transfers its contents")
	game.hud.close_panels()
	game.player_pos = _combat_origin()
	game.drops = [{"pos": game.player_pos + Vector2(0, 30), "id": "cloth", "qty": 2}, {"pos": game.player_pos + Vector2(96, 0), "id": "water", "qty": 1}, {"pos": game.player_pos + Vector2(230, 0), "id": "bandage", "qty": 1}]
	game.world.structures = [{"pos": game.player_pos + Vector2(48, 0), "type": "wall", "rotation": 0, "health": 100}]
	var visible: Array = game.nearby_items().filter(func(row): return row.kind == "drop")
	check(visible.size() == 1 and visible[0].index == 0, "nearby ground list excludes obstructed and distant drops")
	game.take_nearby_drop(1)
	check(game.drops.size() == 3, "pickup cannot pass through a wall")
	before = game.state.count_item("cloth")
	game.take_nearby_drop(0)
	check(game.drops.size() == 2 and game.state.count_item("cloth") == before + 2, "visible ground pickup moves the real item into inventory")
	game.drops.clear()
	game.world.structures.clear()
	print("MODE_TEST nearby loot and line of sight complete")

func _key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	game._unhandled_input(event)

func _test_dual_weapons() -> void:
	game.state.reset()
	gun_a = _ensure("glock17").uid
	gun_b = _ensure("m1911").uid
	_ensure("ammo_9mm", 30)
	_ensure("ammo_45", 20)
	game.equip_weapon_slot(gun_a, "weapon")
	game.equip_weapon_slot(gun_b, "secondary")
	check(game.state.get_equipped("weapon").uid == gun_a and game.state.get_equipped("secondary").uid == gun_b, "two independent weapon slots equip different weapons")
	game.hud.close_panels()
	game.paused = false
	_key(KEY_1)
	check(game.state.active_weapon_slot == "weapon", "key 1 selects primary slot")
	game.state.get_item(gun_a).ammo = 2
	game.state.get_item(gun_b).ammo = 3
	game.zombies.clear()
	game.player_pos = _combat_origin()
	game.player_facing = Vector2.RIGHT
	game.cooldown = 0
	game.reload_timer = 0
	game._attack()
	check(game.state.get_item(gun_a).ammo == 1 and game.state.get_item(gun_b).ammo == 3, "primary attack spends only primary magazine")
	_key(KEY_2)
	game.cooldown = 0
	game._attack()
	check(game.state.active_weapon_slot == "secondary" and game.state.get_item(gun_b).ammo == 2, "key 2 selects and fires secondary weapon")
	var ammo_before: int = game.state.count_item("ammo_45")
	game._reload()
	check(game.reload_uid == gun_b and game.reload_timer > 0, "reload locks to the active secondary weapon UID")
	game._finish_reload()
	game.reload_timer = 0
	check(game.state.get_item(gun_b).ammo == 7 and game.state.count_item("ammo_45") == ammo_before - 5, "reload consumes matching ammo for active secondary")
	game.state.get_item(gun_b).ammo = 0
	game._reload()
	_key(KEY_1)
	ammo_before = game.state.count_item("ammo_45")
	game._finish_reload()
	check(game.state.count_item("ammo_45") == ammo_before and game.state.get_item(gun_b).ammo == 0, "switching slots cancels an unfinished reload without spending ammo")
	print("MODE_TEST dual weapons complete")

func _test_encumbrance() -> void:
	game.state.reset()
	for entry in game.state.inventory.duplicate():
		if entry.uid not in game.state.equipped.values(): game.state.drop_item(entry.uid)
	check(game.state.add_item("stone", 400), "pickup accepts a heavy load when grid space exists")
	check(game.state.weight() > game.state.capacity() * 2 and is_zero_approx(game.state.move_speed()), "over twice capacity immobilizes instead of rejecting pickup")
	game.player_pos = _combat_origin()
	var before: int = game.state.count_item("stone")
	game.drops = [{"pos": game.player_pos + Vector2(0, 20), "id": "stone", "qty": 1}]
	game.take_nearby_drop(0)
	check(game.drops.is_empty() and game.state.count_item("stone") == before + 1, "nearby pickup still succeeds while overloaded if a grid cell is free")
	game.state.reset()
	print("MODE_TEST encumbrance complete")

func _test_difficulty_and_spitters() -> void:
	game.player_pos = _combat_origin()
	var z := _enemy(game.player_pos + Vector2(100, 0))
	z.health = 25
	game.zombies = [z]
	game.set_difficulty({"health": 2.0, "damage": 2.0, "speed": 1.5, "ranged": 0.0})
	check(is_equal_approx(z.max_health, 200.0) and is_equal_approx(z.health, 50.0), "health difficulty preserves an already damaged enemy fraction")
	game.hurt_timer = 0
	game.state.health = 100
	var expected: float = 10.0 * 2.0 * (1.0 - game.state.armor())
	game._hurt_player(10)
	check(is_equal_approx(game.state.health, 100.0 - expected), "damage difficulty and equipped armor both affect incoming damage")
	game._spawn_enemies()
	var count: int = game.zombies.size()
	game.set_difficulty({"density": 2.0, "ranged": 0.25})
	check(game.zombies.size() == count, "density slider does not duplicate enemies immediately")
	game._spawn_enemies()
	check(game.zombies.size() >= count * 1.8, "density affects the next enemy population")
	check(game.zombies.filter(func(e): return e.kind == "boss").size() == 1, "density does not duplicate the island boss")
	game.set_difficulty({"health": 1.0, "damage": 1.0, "speed": 1.0, "density": 1.0, "ranged": 0.15})
	game.player_pos = _combat_origin()
	z = _enemy(game.player_pos + Vector2(140, 0), "spitter")
	game.zombies = [z]
	game.projectiles.clear()
	game._update_enemies(0.05)
	check(z.windup > 0.8 and game.projectiles.is_empty(), "spitter telegraphs before creating a projectile")
	var locked: Vector2 = z.shot_dir
	game._update_enemies(0.86)
	check(game.projectiles.size() == 1 and z.cooldown > 3, "spitter releases a projectile after windup and enters cooldown")
	if not game.projectiles.is_empty(): check(game.projectiles[0].velocity.normalized().is_equal_approx(locked), "acid projectile follows locked windup direction")
	game.zombies.clear()
	game.projectiles = [{"pos": game.player_pos + Vector2(100, 0), "velocity": Vector2(-240, 0), "life": 2.0, "radius": 7.0, "color": Color.GREEN}]
	game.world.structures = [{"pos": game.player_pos + Vector2(48, 0), "type": "wall", "rotation": 0, "health": 100}]
	game.hurt_timer = 0
	var health: float = game.state.health
	game._tick_projectiles(0.6)
	check(game.projectiles.is_empty() and game.state.health == health, "swept acid projectile is stopped by a wall before reaching player")
	game.world.structures.clear()
	game.projectiles = [{"pos": game.player_pos + Vector2(100, 0), "velocity": Vector2(-240, 0), "life": 2.0, "radius": 7.0, "color": Color.GREEN}]
	game.hurt_timer = 0
	game._tick_projectiles(0.6)
	check(game.projectiles.is_empty() and game.state.health < health, "unobstructed acid projectile damages player exactly once")
	print("MODE_TEST difficulty and acid combat complete")

func _test_base() -> void:
	game.start_mode("extraction", false)
	classic_bytes = FileAccess.get_file_as_string(SAVE_DIR + "/classic.json")
	check(game.game_mode == "extraction" and game.world.zone_id == "base" and not game.in_raid, "extraction mode starts safely in physical base")
	check(game.zombies.is_empty() and game.expedition.credits == 300000 and not game.expedition.warehouse.is_empty(), "new extraction profile receives one base starter supply allotment")
	check(not game.expedition.stations.get("weapon_bench", false), "weapon workshop begins unbuilt")
	var wood_before: int = game.expedition.material_count(game.state, "wood")
	var initial_coins: int = game.expedition.credits
	var station_cost: int = game.expedition.station_defs().weapon_bench.cost.credits
	game.build_base_station("weapon_bench")
	check(game.expedition.stations.get("weapon_bench", false) and game.expedition.credits == initial_coins - station_cost, "base construction spends credits and enables workshop")
	check(game.expedition.material_count(game.state, "wood") == wood_before, "base construction charges only gold and does not require materials")
	var money: int = game.expedition.credits
	game.build_base_station("weapon_bench")
	check(game.expedition.credits == money, "rebuilding an already built workshop does not charge twice")
	game.build_base_station("med_bench")
	var count_before: int = game.expedition.material_count(game.state, "bandage")
	var carried_before: int = game.state.count_item("bandage")
	if check(game.has_method("craft_base_item"), "base crafting entry point exists"):
		game.craft_base_item("bandage")
		check(game.expedition.material_count(game.state, "bandage") == count_before + 2, "built medical station creates bandages with gold")
		check(game.state.count_item("bandage") == carried_before, "base-crafted output goes to warehouse without rearranging carried grid")
	gun_a = _ensure("glock17").uid
	gun_b = _ensure("m1911").uid
	game.equip_weapon_slot(gun_a, "weapon")
	game.equip_weapon_slot(gun_b, "secondary")
	game.state.get_item(gun_a).ammo = 9
	game.state.get_item(gun_b).ammo = 5
	game.enhance_item(gun_a)
	check(game.state.get_item(gun_a).upgrade == 1, "constructed weapon workshop upgrades selected equipped weapon")
	var immediately_saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_DIR + "/extraction.json"))
	var persisted_gun: Dictionary = _entry_in(immediately_saved.state.inventory, gun_a)
	check(persisted_gun.get("upgrade", 0) == 1, "base enhancement is persisted immediately while its panel is paused")
	var selected: Dictionary = _ensure("canned_fish", 2)
	var untouched: Dictionary = _ensure("apple")
	var quest: Dictionary = _ensure("family_letter")
	var price: int = game.expedition.sale_value(selected)
	money = game.expedition.credits
	var untouched_uid: String = untouched.uid
	game.sell_selected_items([selected.uid, selected.uid, gun_a, quest.uid])
	check(game.expedition.credits == money + price and game.state.get_item(selected.uid).is_empty(), "explicit selected sale pays once despite duplicate selection")
	check(not game.state.get_item(untouched_uid).is_empty(), "sale preserves unselected inventory")
	check(not game.state.get_item(gun_a).is_empty() and game.state.count_item("family_letter") == 1, "sale rejects equipped gear and quest items")
	game.store_base_item(untouched_uid)
	immediately_saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_DIR + "/extraction.json"))
	check(not _entry_in(immediately_saved.expedition.warehouse, untouched_uid).is_empty() and _entry_in(immediately_saved.state.inventory, untouched_uid).is_empty(), "base storage transfer is atomically persisted before closing the paused panel")
	game.hud.close_panels()
	print("MODE_TEST base construction, crafting, enhancement and explicit sales complete")

func _test_raid_reload() -> void:
	var carry: Dictionary = game.state.serialize().duplicate(true)
	game.deploy_raid("dam")
	check(game.in_raid and game.world.zone_id == "dam" and game.world_seed != 42, "deployment creates a fresh seeded raid")
	check(game.state.serialize() == carry, "deployment carries exact equipment, magazines, upgrades and inventory")
	var crate: Dictionary = {}
	for candidate in game.world.objects:
		if candidate.type == "crate" and candidate.get("items", []).size() >= 2:
			crate = candidate
			break
	if not check(not crate.is_empty(), "raid provides a container with multiple physical loot rows for partial-search regression"): return
	searched_id = crate.id
	game.player_pos = crate.pos + Vector2(0, 45)
	game.open_nearby_container(crate.id)
	game.take_loot_item(0)
	game.hud.close_panels()
	var remainder: Array = crate.get("contents", []).duplicate(true)
	check(crate.get("searched", false) and not remainder.is_empty(), "raid container records a real partial search")
	var unopened: Dictionary = {}
	for candidate in game.world.objects:
		if candidate.type == "crate" and candidate.id != searched_id:
			unopened = candidate
			break
	var unopened_id: String = unopened.id
	var rolled: Array = unopened.items.duplicate(true)
	var seed_value: int = game.world_seed
	game.select_weapon_slot("secondary")
	game.save_game(false)
	carry = game.state.serialize().duplicate(true)
	game.state.get_item(gun_a).upgrade = 0
	game.state.get_item(gun_b).ammo = 0
	game.world.mark_looted(unopened.id)
	game.load_game()
	check(game.in_raid and game.world_seed == seed_value and game.world.zone_id == "dam", "midraid reload restores mode, active region and seed")
	check(_equivalent(game.state.serialize(), carry, "midraid survivor"), "midraid reload preserves both weapon slots, active slot, ammo and enhancement")
	check(_equivalent(game.world.get_object(searched_id).get("contents", []), remainder, "remaining contents"), "midraid reload preserves exact remaining searched loot")
	check(_equivalent(game.world.get_object(unopened_id).items, rolled, "unopened loot") and not game.world.get_object(unopened_id).looted, "midraid reload preserves unopened rolled loot and its unlooted state")
	check(FileAccess.get_file_as_string(SAVE_DIR + "/classic.json") == classic_bytes, "raid autosaves leave classic save untouched")
	print("MODE_TEST fresh raid and midraid persistence complete")

func _test_extraction() -> void:
	game.player_pos = game.extraction_point
	game.hud.close_panels()
	game._interact()
	game._tick_raid(2)
	check(game.extracting and is_equal_approx(game.extraction_progress, 2.0), "calling extraction starts a timed hold")
	game.hurt_timer = 0
	game._hurt_player(1)
	check(not game.extracting and is_zero_approx(game.extraction_progress), "incoming damage cancels extraction hold")
	game._interact()
	game._tick_raid(1)
	game.player_pos = game.extraction_point + Vector2(100, 0)
	game._tick_raid(0.1)
	check(not game.extracting and is_zero_approx(game.extraction_progress), "leaving the extraction radius cancels progress")
	game.player_pos = game.extraction_point
	game._interact()
	game.kills = game.raid_start_kills + 2
	var money: int = game.expedition.credits
	game._tick_raid(4.9)
	check(game.in_raid and game.extracting, "extraction cannot finish before five seconds")
	game._tick_raid(0.11)
	check(not game.in_raid and game.world.zone_id == "base" and game.raid_report.get("success", false), "five-second hold returns to base with successful settlement")
	check(game.expedition.credits == money, "successful extraction retains physical loot without minting account coins")
	game._finish_extraction()
	check(game.expedition.credits == money, "repeated finish call cannot mint settlement credits")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_DIR + "/extraction.json"))
	check(saved is Dictionary and saved.active_zone == "base" and not saved.raid.active and saved.raid.report.success, "successful settlement is saved before showing results")
	check(game.state.get_item(gun_a).upgrade == 1 and game.state.get_item(gun_b).ammo == 5, "successful extraction preserves upgraded dual loadout")
	game.hud.close_panels()
	print("MODE_TEST cancellation and successful extraction complete")

func _test_fresh_raid_and_death() -> void:
	var previous_raid: int = game.raid_number
	game.deploy_raid("dam")
	var crate: Dictionary = game.world.get_object(searched_id)
	check(game.raid_number == previous_raid + 1 and not crate.looted and not crate.get("searched", false) and not crate.has("contents"), "next raid replenishes containers instead of restoring the previous run")
	check(game.state.get_item(gun_a).upgrade == 1, "fresh raid retains carried upgrades")
	game.state.level = 7
	game.state.xp = 41
	game.state.skills.carry = 3
	var warehouse: Array = game.expedition.warehouse.duplicate(true)
	var money: int = game.expedition.credits
	game.state.health = 0
	game.return_after_death()
	check(game.world.zone_id == "base" and not game.in_raid and not game.raid_report.success, "death returns to base with a failed settlement")
	check(game.state.get_item(gun_a).is_empty() and game.state.get_item(gun_b).is_empty(), "death loses carried upgraded weapons")
	check(game.expedition.warehouse == warehouse and game.expedition.credits == money, "death preserves all warehouse items and existing credits")
	check(game.state.level == 7 and game.state.xp == 41 and game.state.skills.carry == 3, "death preserves character progression")
	check(game.state.inventory.size() == 2 and game.state.health == 100 and game.state.count_item("light_pack") == 1 and game.state.count_item("crowbar") == 1, "death grants a minimal functional rescue loadout")
	var bound := true
	for item in game.state.inventory: bound = bound and bool(item.get("bound", false))
	check(bound, "rescue equipment is bound")
	game.sell_selected_items(game.state.inventory.map(func(item): return item.uid))
	check(game.expedition.credits == money and game.state.inventory.size() == 2, "rescue equipment cannot be sold for repeatable free credits")
	check(FileAccess.get_file_as_string(SAVE_DIR + "/classic.json") == classic_bytes, "extraction deaths do not alter classic campaign progress")
	print("MODE_TEST fresh runs, death losses and safe warehouse complete")

func _test_mode_save_independence() -> void:
	var rescue_state: Dictionary = game.state.serialize().duplicate(true)
	var warehouse: Array = game.expedition.warehouse.duplicate(true)
	game.start_mode("classic", true)
	check(game.game_mode == "classic" and game.world.zone_id == "island" and _equivalent(game.state.serialize(), classic_state, "classic survivor"), "continuing classic restores its independent survivor and campaign")
	game.state.level = 9
	game.save_game(false)
	game.start_mode("extraction", true)
	check(game.game_mode == "extraction" and game.world.zone_id == "base" and game.state.serialize() == rescue_state, "continuing extraction restores its separate survivor after classic changes")
	check(game.expedition.warehouse == warehouse, "switching modes preserves extraction warehouse exactly")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_DIR + "/classic.json"))
	check(saved.state.level == 9 and saved.mode == "classic", "extraction resume cannot overwrite the classic save file")
	print("MODE_TEST independent mode saves complete")

func _finish() -> void:
	if finished: return
	finished = true
	watchdog.stop()
	for path in originals:
		var prior: Dictionary = originals[path]
		if prior.exists:
			var file = FileAccess.open(path, FileAccess.WRITE)
			if file != null: file.store_buffer(prior.bytes); file.close()
		elif FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("MODE_INTEGRATION_RESULT: %d checks, %d failures" % [checks, failures])
	watchdog.queue_free()
	if is_instance_valid(game):
		if game.get("audio") != null:
			for voice in game.audio.voices:
				voice.stop()
				voice.stream = null
			game.audio.sounds.clear()
		game.queue_free()
	await create_timer(0.25).timeout
	quit(0 if failures == 0 else 1)


func _equivalent(a, b, path: String = "") -> bool:
	# JSON numbers are decoded as floats; compare persisted meaning, not Variant number tags.
	if (a is int or a is float) and (b is int or b is float): return is_equal_approx(float(a), float(b))
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			print("DATA_DIFF keys ", path, ": ", a.keys(), " vs ", b.keys())
			return false
		for key in a:
			if not b.has(key) or not _equivalent(a[key], b[key], path + "/" + str(key)): return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			print("DATA_DIFF length ", path, ": ", a.size(), " vs ", b.size())
			return false
		for i in range(a.size()):
			if not _equivalent(a[i], b[i], path + "/" + str(i)): return false
		return true
	if a != b: print("DATA_DIFF value ", path, ": ", a, " vs ", b)
	return a == b


func _entry_in(entries: Array, uid: String) -> Dictionary:
	for entry in entries:
		if str(entry.get("uid", "")) == uid: return entry
	return {}

func _test_failed_mode_switch() -> void:
	# Valid mode/version header but unreadable region exercises failure after preflight.
	var target_path := SAVE_DIR + "/classic.json"
	var original := FileAccess.get_file_as_string(target_path)
	var broken := JSON.stringify({"version": 3, "mode": "classic", "active_zone": "missing_region", "state": {}})
	var file = FileAccess.open(target_path, FileAccess.WRITE)
	file.store_string(broken)
	file.close()
	var previous_path: String = game.save_path
	var previous_state: Dictionary = game.state.serialize().duplicate(true)
	game.start_mode("classic", true)
	check(game.save_path == previous_path and game.game_mode == "extraction" and game.world.zone_id == "base" and _equivalent(game.state.serialize(), previous_state), "failed mode load preserves current survivor, mode and save destination")
	game.save_game(false)
	check(FileAccess.get_file_as_string(target_path) == broken, "saving after a failed mode switch cannot overwrite the other mode file")
	file = FileAccess.open(target_path, FileAccess.WRITE)
	file.store_string(original)
	file.close()
	print("MODE_TEST failed load isolation and immediate base persistence complete")


func _test_intro_guard() -> void:
	var path := SAVE_DIR + "/classic.json"
	var existed := FileAccess.file_exists(path)
	var original := FileAccess.get_file_as_string(path) if existed else ""
	var sentinel := "existing classic survivor progress -- must remain unchanged before mode selection"
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(sentinel)
	file.close()
	_key(KEY_F5)
	_key(KEY_ESCAPE)
	game._tick_game(61.0)
	game.save_game(false)
	game.hud.close_panels()
	game._process(0.1)
	check(not game.session_started and game.hud.panel_name == "intro" and FileAccess.get_file_as_string(path) == sentinel, "unselected intro ignores F5/ESC/game ticks and restores its menu without overwriting existing classic progress")
	if existed:
		file = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(original)
		file.close()
	else: DirAccess.remove_absolute(path)

func _raid_crate(index: int) -> Dictionary:
	var crates: Array = game.world.objects.filter(func(o): return o.type == "crate")
	return crates[index]
