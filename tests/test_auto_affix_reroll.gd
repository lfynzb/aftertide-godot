extends SceneTree

const Catalog := preload("res://scripts/catalog.gd")
var game
var folder: String
var gun_uid: String
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	folder = "/tmp/homeward-auto-affix-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1, false, "自动洗练验收").is_empty(), "Isolated profile opens")
	check(game.affix_confirm_qualities() == [5, 6], "An old preferences file defaults to both high qualities")
	check(game.set_affix_confirm_qualities([6]).is_empty(), "Choose rainbow-only confirmation")
	var saved_preferences: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("user_settings.json")))
	check(game.user_preferences.normalize(saved_preferences).affix_confirm_qualities == [6], "Reminder choice round-trips through local settings")

	var gun: Dictionary = game.state._entry("m4a1", 1, 0)
	gun.upgrade = 50
	gun_uid = gun.uid
	check(game.state.receive_entry(gun), "Reroll fixture fits the starter inventory")
	game.state.use_item(gun_uid)
	select_gear()
	check(game.state.get_equipped("weapon").uid == gun_uid, "Selected equipment is worn")
	game.expedition.credits = 30000000
	check_duplicate_rainbow()
	check_continuing_targets()
	check_save_failure_and_navigation()
	check_mounted_chip()
	print("AUTO_AFFIX_REROLL %d checks / %d failures" % [checks, failures])
	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	game.queue_free()
	await process_frame
	await process_frame
	quit(int(failures != 0))

func check_duplicate_rainbow() -> void:
	var existing := affix("damage", 6)
	set_affixes([existing, affix("precision", 5), affix("range", 6), affix("damage", 0), affix("reload", 1)])
	var protected: Array = game.affix_reroll_protected(equipped(), false)
	check(protected.size() == 2 and protected[0].index == 0 and protected[1].index == 2, "Red is not protected when only rainbow is enabled")
	var target := {"id":"damage", "rarity":6}
	find_seed([0], 1, target)
	var coins: int = game.expedition.credits
	var rolls: int = game.expedition._roll_counter
	check(game.start_auto_affix(gun_uid, -1, {0:target, 1:target}).is_empty(), "Same exact target can be requested in two slots")
	var pending: Dictionary = game.auto_affix_status(gun_uid, -1)
	check(pending.status == "confirm" and pending.matched == [0] and equipped().affix_locks == [0], "Auto-lock existing matching rainbow, then pause over unrelated rainbow")
	check(pending.protected.size() == 1 and pending.protected[0].index == 2, "Confirmation lists only the unlocked row affected")
	game.reroll_item_all(gun_uid)
	check(game.start_auto_affix(gun_uid, -1, {2:target}) != "" and game.expedition.credits == coins and game.expedition._roll_counter == rolls, "Pausing and rejecting another job or manual roll spends no coins")
	game.set_affix_confirm_qualities([5, 6])
	check(not game.resume_auto_affix(gun_uid, -1).is_empty() and game.auto_affix_status(gun_uid, -1).protected.size() == 2, "Enabling another protected quality requires a fresh review before an overwrite")
	game.set_affix_confirm_qualities([6])
	check(game.resume_auto_affix(gun_uid, -1).is_empty(), "Resume one reviewed overwrite")
	game.auto_affix.tick(1.0)
	var result: Dictionary = game.auto_affix_status(gun_uid, -1)
	check(result.status == "complete" and result.attempts == 1 and result.spent == coins - game.expedition.credits, "Exact goal arrives on the paid roll and ends the batch")
	check(equipped().affixes[0] == existing and equipped().affixes[1].id == "damage" and equipped().affixes[1].rarity == 6 and equipped().affix_locks == [0, 1], "Repeated rainbow damage remains in the correct independently locked slots")
	check(game.load_game(), "Reload finished job from disk")
	select_gear()
	check(equipped().affixes[0] == existing and equipped().affixes[1].id == "damage" and equipped().affix_locks == [0, 1], "Duplicate rarity, value and locks survive a real save and reload")

func check_continuing_targets() -> void:
	game.set_affix_confirm_qualities([])
	set_affixes([affix("range", 0), affix("precision", 0), affix("range", 1), affix("reload", 0), affix("reload", 1)])
	var first := {"id":"damage", "rarity":-1}
	var second := {"id":"fire_rate", "rarity":-1}
	var first_hit := find_seed([], 0, first, 1, second)
	var coins: int = game.expedition.credits
	check(game.start_auto_affix(gun_uid, -1, {0:first, 1:second}).is_empty(), "Start two unsatisfied targets")
	until_stopped(gun_uid, -1)
	var result: Dictionary = game.auto_affix_status(gun_uid, -1)
	check(result.status == "complete" and result.attempts > 1 and result.spent == coins - game.expedition.credits, "Job keeps paying for actual attempts until the second target arrives")
	check(equipped().affixes[0] == first_hit and equipped().affixes[1].id == "fire_rate" and equipped().affix_locks == [0, 1], "First match survives later rerolls in the same job")
	check(game.start_auto_affix(gun_uid, -1, {0:{"id":"precision", "rarity":-1}}).contains("已锁定"), "A conflicting preexisting lock requires the player to unlock it")

func check_save_failure_and_navigation() -> void:
	set_affixes([affix("range", 0), affix("precision", 0), affix("range", 1), affix("reload", 0), affix("reload", 1)])
	var goals := {0:{"id":"damage", "rarity":-1}}
	var coins: int = game.expedition.credits
	var rolls: int = game.expedition._roll_counter
	var before: Dictionary = equipped().duplicate(true)
	var official_path: String = game.save_path
	game.save_path = folder.path_join("missing/unsupported.json")
	check(game.start_auto_affix(gun_uid, -1, goals).is_empty(), "Start a transaction whose save will fail")
	game.auto_affix.tick(1.0)
	var failed: Dictionary = game.auto_affix_status(gun_uid, -1)
	check(failed.status == "stopped" and failed.message.contains("存档写入失败") and failed.attempts == 0, "Failed save stops and rolls back the whole batch")
	check(game.expedition.credits == coins and game.expedition._roll_counter == rolls and equipped() == before, "Rollback restores wallet, deterministic roll counter and the equipped item")
	game.save_path = official_path
	check(game.start_auto_affix(gun_uid, -1, goals).is_empty(), "Can immediately restart after the write failure")
	game.hud.base_ui.navigate("warehouse")
	game.auto_affix.tick(1.0)
	check(game.auto_affix_status(gun_uid, -1).status == "stopped" and game.expedition._roll_counter == rolls, "Leaving the workshop before the next attempt stops spending")
	select_gear()
	game.expedition.credits = 0
	check(game.start_auto_affix(gun_uid, -1, goals).is_empty(), "Inspect a goal with an empty wallet")
	check(game.auto_affix_status(gun_uid, -1).message.contains("金币不足") and game.expedition._roll_counter == rolls, "The automatic job stops without charging an unaffordable roll")
	game.expedition.credits = coins

func check_mounted_chip() -> void:
	var chip: Dictionary = game.state._entry("plugin_damage", 1, 3)
	check(game.state.receive_entry(chip) and game.install_chip(gun_uid, chip.uid).ok, "A mounted firearm chip can be selected in the workshop")
	game.hud.base_ui.inspect_installed_chip(gun_uid, 0)
	var mounted: Dictionary = game.expedition._installed_equipment_chip(game.state, gun_uid, 0)
	var original: Dictionary = mounted.plugin_affixes[0].duplicate(true)
	var wanted := "damage" if mounted.plugin_affixes[1].id != "damage" else "fire_rate"
	check(game.start_auto_affix(gun_uid, 0, {0:{"id":original.id, "rarity":-1}, 1:{"id":wanted, "rarity":-1}}).is_empty(), "Mounted chip uses its native pool and slot count")
	until_stopped(gun_uid, 0)
	var result: Dictionary = game.auto_affix_status(gun_uid, 0)
	mounted = game.expedition._installed_equipment_chip(game.state, gun_uid, 0)
	check(result.status == "complete" and result.attempts > 0 and mounted.uid == chip.uid, "Mounted chip finish keeps its identity")
	check(mounted.plugin_locks == [0, 1] and mounted.plugin_affixes[0] == original and mounted.plugin_affixes[1].id == wanted, "Mounted chip locks the existing match and the newly rerolled one")

func select_gear() -> void:
	game.open_base_panel("workshop")
	game.hud.base_ui.workshop_page = "equipment"
	game.hud.base_ui.workshop_uid = gun_uid

func equipped() -> Dictionary:
	return game.state.get_item(gun_uid)

func set_affixes(values: Array) -> void:
	equipped().affixes = values
	equipped().affix_locks = []

func affix(id: String, quality: int) -> Dictionary:
	var row := {"id":id, "rarity":quality, "value":float(Catalog.affixes()[id].min) * Catalog.AFFIX_QUALITY_SCALES[quality]}
	Catalog.normalize_affix(row)
	return row

func find_seed(locks: Array, index: int, goal: Dictionary, different_index: int = -1, different_goal: Dictionary = {}) -> Dictionary:
	var bank: ExpeditionState = game.expedition
	var item := equipped()
	var price := bank.gear_reroll_cost_preview(game.state, gun_uid, locks)
	for seed in range(24000):
		bank._roll_counter = seed
		var next: Array = bank._roll_group_affixes(item, price, false, gun_uid).affixes
		if next[index].id == goal.id and (goal.rarity == -1 or next[index].rarity == goal.rarity):
			if different_index == -1 or next[different_index].id != different_goal.id:
				return next[index]
	check(false, "Fixture found a deterministic matching next roll")
	return {}

func until_stopped(uid: String, chip_index: int) -> void:
	for batch in range(100):
		if game.auto_affix_status(uid, chip_index).status != "running":
			return
		game.auto_affix.tick(1.0)

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)
