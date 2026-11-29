extends RefCounted
## Each release reads compatible older journeys as snapshots of the same slot.
const SAVE_GENERATION:String="v40_r2"
const PREVIOUS_USER_DIRECTORIES := ["余潮信标-0.5", "余潮信标-0.4", "余潮信标-0.3.1", "余潮信标-0.3", "归途：雾岸"]
var game:Node
var previous_directories_override := PackedStringArray()
var migration_errors:Dictionary={}
var save_io=preload("res://scripts/save_io.gd").new()
const Economy=preload("res://scripts/expedition.gd")
func path(slot:int)->String:
	var base:String=game.save_directory_override+"/extraction_"+SAVE_GENERATION if game.save_directory_override!="" else "user://homebound_extraction_"+SAVE_GENERATION
	return base+_slot_suffix(slot)
func previous_directories() -> PackedStringArray:
	if not previous_directories_override.is_empty():
		return previous_directories_override
	var result := PackedStringArray()
	if game.save_directory_override.is_empty():
		var parent := OS.get_user_data_dir().get_base_dir()
		for name: String in PREVIOUS_USER_DIRECTORIES:
			result.append(parent.path_join(name))
	return result
func previous_path(slot: int, directory: String = "") -> String:
	if not directory.is_empty():
		return directory.path_join("homebound_extraction_"+SAVE_GENERATION+_slot_suffix(slot))
	var sources := previous_directories()
	return "" if sources.is_empty() else previous_path(slot, sources[0])
func _slot_suffix(slot: int) -> String:
	return ("" if slot==1 else "_slot%d"%slot)+".json"
func _parse(raw:String):
	var parser=JSON.new()
	return parser.data if parser.parse(raw)==OK else null
func _valid(data)->bool:
	if not data is Dictionary or not data.get("state") is Dictionary or not data.get("expedition",{}) is Dictionary or not data.get("raid",{}) is Dictionary or data.get("mode") != "extraction":
		return false
	var version = data.get("version")
	return (version is int or version is float) and is_finite(version) and version == int(version) and int(version) in range(1, 15)
func _compatible_previous(data) -> bool:
	if not _valid(data) or int(data.version) != 13:
		return false
	if str(data.get("active_zone", "")) not in ["base", "dam", "lab", "harbor", "hell", "heaven"]:
		return false
	if not data.get("expedition") is Dictionary or not data.get("zones", {}) is Dictionary or not data.get("operators", {}) is Dictionary:
		return false
	var version := str(data.get("game_version", "")).split(".")
	if version.size() not in [2, 3] or version[0] != "0":
		return false
	var patch := "0" if version.size() == 2 else version[2]
	if not patch.is_valid_int() or str(int(patch)) != patch or int(patch) < 0:
		return false
	return version[1] in ["3", "4", "5"] or (version[1] == "2" and int(patch) >= 6)
func _coop_active()->bool:
	return game.has_method("coop_snapshot") and bool(game.coop_snapshot().get("active",false))
func migrate_legacy(slot:int)->Dictionary:
	# Never replace an existing current slot, even when its JSON is invalid.
	if slot<1 or slot>3:return {"ok":false,"message":"无效存档位置。"}
	var recovered:Dictionary=save_io.recover(path(slot))
	if not recovered.ok:recovered.recovery_error=true;return recovered
	var target := path(slot)
	if FileAccess.file_exists(target):
		return {"ok":true,"copied":false}
	for directory: String in previous_directories():
		var source := previous_path(slot, directory)
		var transaction := source+".save40.transaction"
		# A newer interrupted slot takes priority over an older snapshot.
		if FileAccess.file_exists(transaction):
			return {"ok":false,"message":"旧版存档写入未完成，请用旧版恢复并退出后再导入。"}
		if not FileAccess.file_exists(source):
			continue
		var bytes := FileAccess.get_file_as_bytes(source)
		if FileAccess.file_exists(transaction):
			return {"ok":false,"message":"旧版存档正在写入，请退出旧版后重试。"}
		if _compatible_previous(_parse(bytes.get_string_from_utf8())):
			if not save_io.write_bytes(target,bytes):
				return {"ok":false,"recovery_error":true,"message":"旧存档复制失败，请检查当前版本的存档目录。"}
			return {"ok":true,"copied":true}
	return {"ok":true,"copied":false}

func slots()->Array:
	var rows:Array=[]
	for slot in range(1,4):
		var migration:Dictionary=migrate_legacy(slot)
		if not migration.ok:migration_errors[slot]=migration.message
		else:migration_errors.erase(slot)
		var file:String=path(slot);var exists:bool=FileAccess.file_exists(file)
		var raw=_parse(FileAccess.get_file_as_string(file)) if exists else null
		var valid:bool=migration.ok and _valid(raw)
		var meta:Dictionary=raw.get("profile",{}) if valid and raw.get("profile",{}) is Dictionary else {}
		var state:Dictionary=raw.get("state",{}) if valid else {};var economy:Dictionary=raw.get("expedition",{}) if valid else {}
		var operator: Dictionary = raw.get("operators",{}) if valid and raw.get("operators",{}) is Dictionary else {}
		rows.append({"slot":slot,"exists":exists,"valid":valid,"name":str(meta.get("name","旅程 %d"%slot)),"level":int(state.get("level",1)),"operator_id":str(operator.get("id","medic")),"coins":int(economy.get("credits",0)) if valid else 0,"modified":int(meta.get("saved_at",FileAccess.get_modified_time(file) if exists else 0)),"zone":str(raw.get("active_zone","base")) if valid else "base","in_raid":bool(raw.get("raid",{}).get("active",false)) if valid else false,"migration_error":str(migration_errors.get(slot,"")),"initial_uncommitted":bool(migration.get("initial_uncommitted",false)),"recovery_error":bool(migration.get("recovery_error",false))})
	return rows
func clean_name(value:String,slot:int)->String:
	var result:String=value.strip_edges().replace("\n"," ").replace("\r"," ").substr(0,24)
	return "旅程 %d"%slot if result.is_empty() else result
func start(slot:int,continue_save:bool=true,display_name:String="")->String:
	if slot<1 or slot>3:return "请选择 1–3 号存档。"
	if _coop_active():return "合作房间中不能切换或替换旅程，请先离开房间。"
	if game.test_sandbox_active() or game.tutorial_active():return "请先退出临时测试或训练。"
	var row:Dictionary=slots()[slot-1]
	if row.get("recovery_error",false) and (continue_save or not row.get("initial_uncommitted",false)):return str(row.migration_error)
	if continue_save and not row.valid:return str(row.get("migration_error","")) if not str(row.get("migration_error","")).is_empty() else "该位置没有可读取的搜打撤存档。"
	if game.session_started and not game.save_game(false):return "当前进度保存失败，未切换存档。"
	var previous_panel:String=game.hud.panel_name
	var old_slot:int=game.active_profile_slot;var old_name:String=game.profile_name;var old_started:bool=game.session_started;var old_path:String=game.save_path
	var target:String=path(slot)
	if not continue_save and row.exists:
		var archive:String=target+".replaced_%d_%d.bak"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
		if not game._backup_original_save(archive,FileAccess.get_file_as_string(target)):return "旧旅程备份失败，已取消替换。"
	game.cancel_medicine();game.active_profile_slot=slot;game.profile_name=clean_name(str(row.name) if continue_save else display_name,slot);game.session_started=false
	game._start_extraction_raw("extraction",continue_save)
	var ok:bool=game.session_started and game.save_path==target
	if ok and not continue_save:ok=game.save_game(false)
	if not ok:
		game.active_profile_slot=old_slot;game.profile_name=old_name;game.save_path=old_path;game.session_started=old_started
		if old_started:
			game.load_game()
			if previous_panel=="intro":game.hud.toggle_panel("intro")
			elif not game.in_raid:game.open_base_panel("home")
		else:game.hud.toggle_panel("intro")
		return "存档未能创建或读取，原旅程已保留。"
	return ""
func rename(slot:int,value:String)->String:
	if slot<1 or slot>3:return "无效存档位置。"
	if _coop_active():return "合作房间中不能修改旅程名称，请先离开房间。"
	if game.test_sandbox_active() or game.tutorial_active():return "临时测试和训练中不能修改正式存档。"
	var row:Dictionary=slots()[slot-1]
	if not row.valid:return "请先创建此旅程。"
	var title:String=clean_name(value,slot)
	if game.session_started and slot==game.active_profile_slot:
		var old:String=game.profile_name;game.profile_name=title
		if not game.save_game(false):game.profile_name=old;return "名称保存失败。"
	else:
		var data:Dictionary=_parse(FileAccess.get_file_as_string(path(slot)))
		data.profile={"slot":slot,"name":title,"saved_at":int(Time.get_unix_time_from_system())}
		if not game._write_json_atomic(path(slot),data):return "名称保存失败。"
	return "存档已命名为「%s」。"%title
