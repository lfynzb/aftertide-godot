extends RefCounted

const SaveIO := preload("res://scripts/save_io.gd")
const Sim := preload("res://scripts/salvage_survival_sim.gd")
const FILE_NAME := "rogue-survival-records.json"
const MAX_FLOOR := 20
const MAX_DIFFICULTY := 5

var _path := ""
var _pets: Dictionary = {}
var _save_io := SaveIO.new()

func load_from(directory: String = "", previous_directories: PackedStringArray = []) -> void:
	_path = ("user://" if directory.is_empty() else directory).path_join(FILE_NAME)
	_pets.clear()
	var recovery := _save_io.recover(_path)
	if not recovery.ok:
		return
	if recovery.exists:
		_pets = _read_records(_path)
		return
	for previous_directory: String in previous_directories:
		var source := previous_directory.path_join(FILE_NAME)
		var transaction := source + ".save40.transaction"
		if FileAccess.file_exists(transaction):
			return
		if not FileAccess.file_exists(source):
			continue
		var snapshot := _read_records(source)
		if FileAccess.file_exists(transaction) or FileAccess.file_exists(_path):
			return
		if snapshot.is_empty():
			continue
		if _write_pets(snapshot):
			_pets = snapshot
		return

static func _read_records(path: String) -> Dictionary:
	var document = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not document is Dictionary or document.get("version") != 1 or not document.get("pets") is Dictionary:
		return {}
	var result := {}
	for pet_id in Sim.ROLES:
		var entry = document.pets.get(pet_id)
		if entry is Dictionary and entry.get("cleared") is bool and (entry.get("floor") is float or entry.get("floor") is int):
			result[pet_id] = _normalize(entry)
	return result

func get_pet(pet_id: String) -> Dictionary:
	return _pets.get(pet_id, {"floor": 0, "cleared": false, "difficulty": 0, "time": 0.0}).duplicate()

func record_run(run) -> bool:
	if _path.is_empty() or not Sim.ROLES.has(run.role_id) or run.phase not in ["victory", "defeat"]:
		return false
	var previous := get_pet(run.role_id)
	var updated := previous.duplicate()
	var won: bool = run.phase == "victory"
	updated.floor = maxi(previous.floor, MAX_FLOOR if won else clampi(run.wave-1, 0, MAX_FLOOR-1))
	if won:
		var difficulty := clampi(run.difficulty, 0, MAX_DIFFICULTY)
		var elapsed := maxf(0.0, run.elapsed)
		if not previous.cleared or difficulty > previous.difficulty:
			updated.cleared = true
			updated.difficulty = difficulty
			updated.time = elapsed
		elif difficulty == previous.difficulty and (previous.time <= 0.0 or elapsed < previous.time):
			updated.time = elapsed
	if updated == previous:
		return true
	var next := _pets.duplicate()
	next[run.role_id] = updated
	if not _write_pets(next):
		return false
	_pets = next
	return true

func _write_pets(pets: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_path.get_base_dir())) != OK:
		return false
	return _save_io.write_json(_path, {"version": 1, "pets": pets})

static func _normalize(entry: Dictionary) -> Dictionary:
	var floor_number := clampi(_whole_number(entry.get("floor")), 0, MAX_FLOOR)
	var cleared: bool = entry.get("cleared") == true and floor_number == MAX_FLOOR
	var seconds = entry.get("time")
	return {
		"floor": floor_number,
		"cleared": cleared,
		"difficulty": clampi(_whole_number(entry.get("difficulty")), 0, MAX_DIFFICULTY) if cleared else 0,
		"time": maxf(0.0, float(seconds)) if cleared and (seconds is float or seconds is int) and is_finite(seconds) else 0.0,
	}

static func _whole_number(value) -> int:
	return int(value) if (value is int or value is float) and is_finite(value) else 0
