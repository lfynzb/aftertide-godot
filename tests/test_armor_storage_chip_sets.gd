extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
const Loot = preload("res://scripts/raid_catalog.gd")
const NEW_CHIPS = ["plugin_impact_damper", "plugin_shield_restart", "plugin_load_stabilizer"]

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

func run() -> void:
	check_equipped_effects()
	check_battlefield_loot()
	await check_test_inventory()
	print("ARMOR_STORAGE_CHIP_SETS %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)

func wear(state: SurvivalState, id: String) -> Dictionary:
	var entry := state._entry(id, 1, 6)
	check(state.receive_entry(entry), "Receive " + id)
	check(state.use_item(entry.uid).begins_with("已装备"), "Equip " + id)
	return entry

func check_equipped_effects() -> void:
	var state := SurvivalState.new()
	state.set_progression_mode("extraction")
	var vest := wear(state, "plate_carrier")
	var rig := wear(state, "assault_rig")
	var reduction := state.buff_damage_reduction()
	var targets := [vest, vest, rig]
	for index in NEW_CHIPS.size():
		var chip := state._entry(NEW_CHIPS[index], 1, 0)
		check(state.receive_entry(chip), "Receive " + str(chip.id))
		var incompatible: Dictionary = rig if index < 2 else vest
		check(not Catalog.plugin_compatible(incompatible, chip.id, chip), "Enforce compatible equipment group for " + str(chip.id))
		check(state.install_plugin(targets[index].uid, chip.uid).begins_with("已安装"), "Install " + str(chip.id))
	check(is_equal_approx(state.buff_damage_reduction(), reduction + 0.03), "Impact damper adds three percentage points of damage reduction")
	state.absorb_damage(10.0)
	check(is_equal_approx(state.shield_recharge_delay, 2.1), "A hit starts the shorter shield recharge wait")
	var loaded := SurvivalState.new()
	loaded.deserialize(state.serialize(), "extraction")
	check(is_equal_approx(loaded.shield_recharge_wait(), 2.1), "The saved chip retains its native recharge effect")
	check(is_equal_approx(state.encumbrance_multiplier(), 1.0), "The stabilizer leaves an unencumbered player at full speed")
	# The load fixture isolates movement math from the capacity of physical item grids.
	var weight_fixture := state._entry("fuel", 1, 0)
	state.inventory.append(weight_fixture)
	weight_fixture.qty = roundi(state.capacity() * 1.4 / state.entry_weight(weight_fixture))
	var raw_speed := clampf(2.0 - state.weight() / state.capacity(), 0.0, 1.0)
	check(raw_speed > 0.0 and raw_speed < 1.0 and is_equal_approx(state.encumbrance_multiplier(), raw_speed * (1.0 + 0.20 * (1.0 - raw_speed))), "The stabilizer softens overloaded movement")
	weight_fixture.qty *= 2
	check(is_zero_approx(state.encumbrance_multiplier()), "The stabilizer cannot bypass the hard weight limit")
	state.challenge_kit = true
	check(is_equal_approx(state.shield_recharge_wait(), 2.4) and is_equal_approx(state.buff_damage_reduction(), 0.0), "Challenge mode still excludes equipment chip benefits")

func check_battlefield_loot() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 934133
	var crate_chips: Dictionary = {}
	var boss_chips: Dictionary = {}
	for draw in range(500):
		for stack in Loot.roll_loot([], "chips", "heaven", "no_return", dice, 5):
			crate_chips[str(stack.id) if stack is Dictionary else str(stack[0])] = true
		var chip := Loot.boss_chip_entry(6, dice)
		boss_chips[str(chip.get("id", ""))] = true
	for id in NEW_CHIPS:
		check(crate_chips.has(id), "The chip-crate pool can drop " + id)
		check(boss_chips.has(id), "The boss chip pool can drop " + id)

func check_test_inventory() -> void:
	var folder := "/tmp/homeward-chip-sets-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var game: Node = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.start_profile(1, false, "全槽芯片验收").is_empty(), "Start an isolated profile")
	game.test_lab.authenticated = true
	game.test_lab.start()
	check(game.test_lab.active, "Open temporary testing")
	for slot in ["helmet", "vest", "legs", "backpack", "rig"]:
		var item: Dictionary = game.state.get_equipped(slot)
		var chips := Catalog.installed_plugins(item)
		var group := Catalog.equipment_group(item)
		var compatible: bool = chips.all(func(chip): return Catalog.plugin_group(chip) == group)
		var distinct: Array = []
		for chip in chips:
			if chip.id not in distinct:
				distinct.append(chip.id)
		check(chips.size() == 5 and distinct.size() == 5 and compatible, slot + " has five distinct compatible mounted chips")
	var base: RefCounted = game.hud.base_ui
	base.warehouse_filter = "chip"
	base._warehouse_model()
	for id in NEW_CHIPS:
		check(base.warehouse_rows.any(func(entry): return entry.id == id and entry.rarity == 6), "The warehouse chip filter includes " + id)
	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	game.queue_free()
	await process_frame
