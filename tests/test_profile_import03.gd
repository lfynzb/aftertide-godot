extends SceneTree
## Pass --source= paths for saves written by the original 0.2.6–0.2.8 and 0.3 executables.

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	_test.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func _test() -> void:
	var sources: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="):
			sources.append(arg.trim_prefix("--source="))
	if sources.size() != 4:
		push_error("Provide the 0.2.6, 0.2.7, 0.2.8 and 0.3 packaged fixtures in version order.")
		quit(1)
		return

	var directory := OS.get_temp_dir().path_join("aftertide-exact-import03-" + str(OS.get_process_id()))
	var current := directory.path_join("current")
	var previous := directory.path_join("previous")
	DirAccess.make_dir_recursive_absolute(current)
	DirAccess.make_dir_recursive_absolute(previous)
	var game = load("res://main.tscn").instantiate()
	game.save_directory_override = current
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.profiles.previous_directories_override = PackedStringArray([previous])
	var original_digests: Array[String] = []
	var payloads: Array[Dictionary] = []
	_check(FileAccess.get_file_as_bytes(game.profiles.path(1)).is_empty(), "0.3.1 starts with an empty isolated directory")
	for offset in 3:
		var source := sources[offset]
		var version := "0.2.%d" % (6 + offset)
		var payload = JSON.parse_string(FileAccess.get_file_as_string(source))
		if not payload is Dictionary or payload.get("game_version") != version:
			push_error("Wrong or missing release fixture for " + version)
			quit(1)
			return
		payloads.append(payload)
		original_digests.append(FileAccess.get_sha256(source))
		_check(DirAccess.copy_absolute(source, game.profiles.previous_path(offset + 1)) == OK, version + " staged previous-release fixture")

	var rows: Array = game.profile_slots()
	for offset in 3:
		var slot := offset + 1
		var payload := payloads[offset]
		var version: String = payload.game_version
		var source: String = game.profiles.previous_path(slot)
		var destination: String = game.profiles.path(slot)
		_check(rows[offset].valid and FileAccess.get_sha256(destination) == original_digests[offset], version + " imported to matching slot byte-exactly")
		_check(game.start_profile(slot, true).is_empty() and game.save_path == destination, version + " continues from the 0.3.1 path")
		_check(game.in_raid == bool(payload.raid.active) and game.world.zone_id == payload.active_zone, version + " restores the action and zone")
		_check(game.expedition.credits == int(payload.expedition.credits), version + " preserves the wallet")
		var expected_weapon: Dictionary = {}
		for item in payload.state.inventory:
			if item.get("id") == "angel_sword" and item.has("element"):
				expected_weapon = item
		var restored_weapon: Dictionary = game.state.get_item(str(expected_weapon.get("uid", "")))
		_check(not expected_weapon.is_empty() and restored_weapon.get("element") == expected_weapon.element and int(restored_weapon.get("element_stage", 0)) == int(expected_weapon.element_stage), version + " restores weapon attunement")
		game.expedition.credits += slot
		_check(game.save_game(false), version + " writes its loaded progress to the new directory")
		var latest = JSON.parse_string(FileAccess.get_file_as_string(destination))
		_check(latest is Dictionary and latest.get("game_version") == "0.3.1" and int(latest.expedition.credits) == int(payload.expedition.credits) + slot, version + " becomes a 0.3.1 save after saving")
		_check(FileAccess.get_sha256(source) == original_digests[offset] and FileAccess.get_sha256(sources[offset]) == original_digests[offset], version + " leaves the old directory and original fixture unchanged")

	var version_03 = JSON.parse_string(FileAccess.get_file_as_string(sources[3]))
	_check(version_03 is Dictionary and version_03.get("game_version") == "0.3", "the fourth fixture was written by version 0.3")
	var previous_03 := directory.path_join("previous-03")
	DirAccess.make_dir_recursive_absolute(previous_03)
	var staged_03: String = game.profiles.previous_path(1, previous_03)
	_check(DirAccess.copy_absolute(sources[3], staged_03) == OK, "0.3 staged in its own directory")
	var current_digest := FileAccess.get_sha256(game.profiles.path(1))
	game.profiles.previous_directories_override = PackedStringArray([previous_03, previous])
	game.profile_slots()
	_check(FileAccess.get_sha256(game.profiles.path(1)) == current_digest, "a current slot is kept when both previous directories exist")
	game.session_started = false
	game.save_directory_override = directory.path_join("fresh-current")
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	rows = game.profile_slots()
	var digest_03 := FileAccess.get_sha256(sources[3])
	_check(rows[0].valid and FileAccess.get_sha256(game.profiles.path(1)) == digest_03, "0.3 takes priority over the older snapshot in the same slot")
	_check(rows[1].valid and FileAccess.get_sha256(game.profiles.path(2)) == original_digests[1], "an older release can supply a slot missing from 0.3")
	_check(game.start_profile(1, true).is_empty() and game.save_game(false), "continues and saves a migrated 0.3 journey")
	var saved_031 = JSON.parse_string(FileAccess.get_file_as_string(game.profiles.path(1)))
	_check(saved_031 is Dictionary and saved_031.get("game_version") == "0.3.1", "the 0.3 journey writes the new release marker")
	_check(FileAccess.get_sha256(staged_03) == digest_03, "continuing the 0.3 journey preserves its original file")

	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	game.queue_free()
	await create_timer(0.1).timeout
	print("PROFILE_IMPORT03 ", JSON.stringify({"checks":checks,"errors":failures,"directory":directory,"release_runner":OS.has_feature("release"),"os":OS.get_name()}))
	quit(1 if not failures.is_empty() else 0)
