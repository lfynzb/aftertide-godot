extends SceneTree
const SaveIO=preload("res://scripts/save_io.gd")
const Journal=preload("res://scripts/net/coop_journal.gd")
const Profiles=preload("res://scripts/profile_manager.gd")
class FaultIO:
	extends "res://scripts/save_io.gd"
	var mode:String=""
	var stop_stage:String=""
	var deny_cleanup:bool=false
	var deny_restore:bool=false
	var readback_path:String=""
	var readback_persistent:bool=false
	func _init():windows_semantics=true
	func _checkpoint(stage:String)->bool:return stage!=stop_stage
	func _replace(source:String,target:String)->Error:
		if source.ends_with(".save40.restore") and deny_restore:return ERR_CANT_CREATE
		if source.ends_with(".save40.next"):
			if mode in ["delete_fail","delete_crash"]:
				if FileAccess.file_exists(target):DirAccess.remove_absolute(target)
				return ERR_CANT_CREATE
			var result:Error=super._replace(source,target)
			if mode=="moved_error":return ERR_CANT_CREATE
			if mode in ["readback_once","readback_blocked"]:readback_path=target;readback_persistent=mode=="readback_blocked"
			return result
		return super._replace(source,target)
	func _write_bytes(path:String,bytes:PackedByteArray)->bool:
		if mode=="torn_manifest" and path.ends_with(".save40.manifest"):
			var file=FileAccess.open(path,FileAccess.WRITE);file.store_string("{");file.close();return false
		return super._write_bytes(path,bytes)
	func _read_bytes(path:String)->PackedByteArray:
		if path==readback_path:
			if not readback_persistent:readback_path=""
			return PackedByteArray()
		return super._read_bytes(path)
	func _remove(path:String)->void:
		if not deny_cleanup:super._remove(path)
class ProfileFixture:
	extends Node
	var save_directory_override:String=""
	func coop_snapshot()->Dictionary:return {"active":false}
var folder:String
var checks:int=0
var failures:Array=[]
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures.append(label);push_error("SAVE_IO40 "+label)
func raw(path:String,value:String):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(value);file.close()
func data(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func new_path(label:String)->String:return folder+"/"+label+".json"
func original()->Dictionary:return {"version":13,"mode":"extraction","state":{"inventory":[],"equipped":{}},"expedition":{"credits":100},"coop_journal":{"applied":["already-settled"],"aborted":[],"pending":{}}}
func recovery(path:String)->Dictionary:return SaveIO.new().recover(path)
func crash(path:String,old:Dictionary,next:Dictionary)->FaultIO:
	raw(path,JSON.stringify(old));var io=FaultIO.new();io.mode="delete_crash";io.stop_stage="replaced"
	check(not io.write_json(path,next),"simulated crash reached gap "+path.get_file())
	check(not FileAccess.file_exists(path),"destination removed in Windows gap "+path.get_file())
	return io
func run():
	folder=OS.get_temp_dir().path_join("aftertide-save-io40-"+str(OS.get_process_id()));DirAccess.make_dir_recursive_absolute(folder)
	var old:Dictionary=original();var next:Dictionary=old.duplicate(true);next.expedition.credits=200;next.coop_journal.applied.append("newly-settled")
	var path:String=new_path("normal");var io=FaultIO.new()
	check(io.write_json(path,old) and same(data(path),old),"first Windows save")
	check(io.write_json(path,next) and same(data(path),next),"replacement Windows save")
	check(DirAccess.get_files_at(folder).size()==1,"normal successful transaction leaves one file")
	for fault in ["delete_fail","moved_error","readback_once","readback_blocked"]:
		path=new_path(fault);raw(path,JSON.stringify(old));io=FaultIO.new();io.mode=fault
		var saved:bool=io.write_json(path,next)
		check(saved==(fault!="delete_fail"),"commit result matches destination "+fault)
		check(same(data(path),old if fault=="delete_fail" else next),"confirmed contents "+fault)
	path=new_path("crash");crash(path,old,next)
	check(recovery(path).ok and same(data(path),old),"fresh process restores only old committed bytes")
	check(not data(path).coop_journal.applied.has("newly-settled"),"unpublished candidate never receives credit")
	path=new_path("unavailable_restore");raw(path,JSON.stringify(old));io=FaultIO.new();io.mode="delete_fail";io.deny_restore=true
	check(not io.write_json(path,next) and not FileAccess.file_exists(path),"restore permission failure retains pending recovery")
	check(FileAccess.file_exists(path+".save40.rollback") and FileAccess.file_exists(path+".save40.transaction"),"restore failure does not delete backup or manifest")
	check(recovery(path).ok and same(data(path),old),"later retry restores full ledger")
	path=new_path("cleanup");raw(path,JSON.stringify(old));io=FaultIO.new();io.deny_cleanup=true
	check(io.write_json(path,next) and same(data(path),next),"cleanup failure still acknowledges published commit")
	check(not io.write_json(path,old) and same(data(path),next),"cannot overwrite uncleared transaction with next generation")
	check(recovery(path).get("committed",false) and same(data(path),next),"startup retains published new bytes over old backup")
	path=new_path("post_commit_crash");raw(path,JSON.stringify(old));io=FaultIO.new();io.stop_stage="replaced";io.write_json(path,next)
	check(recovery(path).get("committed",false) and same(data(path),next),"crash after install before cleanup keeps new commit")
	for fault in ["candidate_written","prepared"]:
		path=new_path("first_"+fault);io=FaultIO.new();io.stop_stage=fault
		check(not io.write_json(path,next),"first save interrupted "+fault)
		check(not recovery(path).ok and recovery(path).get("initial_uncommitted",false),"read blocks first uncommitted candidate "+fault)
		check(not FileAccess.file_exists(path),"read never promotes first temporary "+fault)
		check(FaultIO.new().write_json(path,old) and same(data(path),old),"explicit first save retry "+fault)
	for first in [false,true]:
		path=new_path("torn_manifest_"+str(first));io=FaultIO.new();io.mode="torn_manifest"
		if not first:raw(path,JSON.stringify(old))
		check(not io.write_json(path,next),"torn manifest not committed "+str(first))
		check(not FileAccess.file_exists(path+".save40.transaction"),"torn manifest never published "+str(first))
		if not first:check(recovery(path).ok and same(data(path),old),"torn staged manifest does not lock intact old save")
		else:check(recovery(path).get("initial_uncommitted",false),"torn first manifest blocks migration but allows explicit retry")
		check(FaultIO.new().write_json(path,next) and same(data(path),next),"retry torn manifest "+str(first))
	for kind in ["stale","corrupt_backup","corrupt_manifest","wrong_path","directory_target","directory_backup"]:
		path=new_path(kind);crash(path,old,next)
		match kind:
			"stale":raw(path,JSON.stringify({"newer":999}))
			"corrupt_backup":raw(path+".save40.rollback","partial")
			"corrupt_manifest":raw(path+".save40.transaction","{")
			"wrong_path":
				var record:Dictionary=data(path+".save40.transaction");record.path+="-different";raw(path+".save40.transaction",JSON.stringify(record))
			"directory_target":DirAccess.make_dir_absolute(path)
			"directory_backup":DirAccess.remove_absolute(path+".save40.rollback");DirAccess.make_dir_absolute(path+".save40.rollback")
		check(not recovery(path).ok,"fail closed "+kind)
		check(not FaultIO.new().write_json(path,next),"cannot overwrite unresolved evidence "+kind)
		if kind=="stale":check(same(data(path),{"newer":999}),"stale backup cannot roll back newer save")
	path=new_path("orphan_rollback");raw(path+".save40.rollback",JSON.stringify(old))
	check(not recovery(path).ok and not FaultIO.new().write_json(path,next),"orphan old backup cannot be used or silently discarded")
	# Recover the current directory before considering a previous-release snapshot.
	var fixture=ProfileFixture.new();fixture.save_directory_override=folder;root.add_child(fixture)
	var profiles=Profiles.new();profiles.game=fixture;profiles.save_io=FaultIO.new()
	var previous := folder.path_join("previous")
	profiles.previous_directories_override=PackedStringArray([previous])
	DirAccess.make_dir_recursive_absolute(previous)
	var compatible := next.duplicate(true)
	compatible.game_version="0.2.6";compatible.active_zone="base"
	path=profiles.path(1);raw(profiles.previous_path(1),JSON.stringify(compatible));crash(path,old,next)
	check(profiles.migrate_legacy(1).ok and same(data(path),old),"recover current slot before importing compatible 0.2.6 source")
	path=profiles.path(2);raw(profiles.previous_path(2),JSON.stringify(compatible));io=FaultIO.new();io.stop_stage="candidate_written";io.write_json(path,old)
	check(not profiles.migrate_legacy(2).ok and not FileAccess.file_exists(path),"interrupted empty slot never reimports 0.2.6")
	var rows:Array=profiles.slots();check(rows[1].initial_uncommitted and not rows[1].valid,"empty interrupted slot can offer explicit new journey")
	var unsupported := compatible.duplicate(true)
	unsupported.game_version="0.2.5"
	var source: String = profiles.previous_path(3)
	raw(source,JSON.stringify(unsupported))
	var hash_before := FileAccess.get_sha256(source)
	check(not profiles.migrate_legacy(3).copied and not FileAccess.file_exists(profiles.path(3)),"0.2.5 is below the supported snapshot version")
	check(FileAccess.get_sha256(source)==hash_before,"rejecting an older snapshot preserves its bytes")
	raw(source,JSON.stringify(compatible))
	var old_candidate := compatible.duplicate(true)
	old_candidate.expedition.credits=321
	crash(source,compatible,old_candidate)
	var transaction := source+".save40.transaction"
	var record_digest := FileAccess.get_sha256(transaction)
	var rollback_digest := FileAccess.get_sha256(source+".save40.rollback")
	check(not profiles.migrate_legacy(3).ok and not FileAccess.file_exists(profiles.path(3)),"pending old transaction is left to the earlier game")
	check(not FileAccess.file_exists(source) and FileAccess.get_sha256(transaction)==record_digest and FileAccess.get_sha256(source+".save40.rollback")==rollback_digest,"import leaves unresolved old transaction and missing source unchanged")
	check(recovery(source).ok and profiles.migrate_legacy(3).copied,"retry reads snapshot after the previous game recovers")
	check(FileAccess.get_sha256(profiles.path(3))==FileAccess.get_sha256(source),"retry takes only the verified prior commit")
	# Real journal: successful receipt and idempotency survive next ordinary-write crash.
	var state=SurvivalState.new();state.reset();state.set_progression_mode("extraction")
	var expedition=ExpeditionState.new();expedition.reset(state);expedition.credits=500
	var base={"version":13,"mode":"extraction","state":state.serialize(),"expedition":expedition.serialize(),"raid":{"active":false},"kills":0}
	path=new_path("journal");raw(path,JSON.stringify(base));var journal=Journal.new();journal.save_io=FaultIO.new()
	var prepared:Dictionary=journal.prepare("stable-receipt",path,base,base.state,10)
	check(prepared.ok and journal.mark_started("stable-receipt",prepared.token).ok,"real Windows-path journal prepare and start")
	var receipt={"token":prepared.token,"success":true,"state":base.state,"expedition_deltas":{}}
	var final:Dictionary=journal.settle("stable-receipt",receipt);check(final.ok,"real journal receipt committed")
	var newer:Dictionary=final.data.duplicate(true);newer.expedition.credits+=100;crash(path,final.data,newer)
	var fresh=Journal.new();check(fresh.bind(path).ok,"journal read restores crash gap")
	check(fresh.settle("stable-receipt",receipt).get("already_applied",false),"same receipt after recovery does not duplicate grant")
	check(data(path).expedition.credits==490 and data(path).coop_journal.pending.is_empty(),"charged coins and settled ledger recovered together")
	# POSIX stays single-file and retains existing failure behavior.
	path=new_path("posix");var posix=SaveIO.new();posix.windows_semantics=false
	check(posix.write_json(path,old) and posix.write_json(path,next) and same(data(path),next),"POSIX normal atomic rename")
	DirAccess.make_dir_absolute(path+".tmp");check(not posix.write_json(path,old) and same(data(path),next),"POSIX directory temp fails without modifying original")
	# Actual callers: recover before existence/ledger checks and explicitly retry
	# an empty slot without accidentally importing an older version's account.
	var game=load("res://main.tscn").instantiate();game.save_directory_override=folder+"/actual";DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	game.save_io=FaultIO.new();root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await process_frame
	game.profiles.save_io=FaultIO.new()
	var previous_actual := folder.path_join("previous-actual")
	game.profiles.previous_directories_override=PackedStringArray([previous_actual])
	DirAccess.make_dir_recursive_absolute(previous_actual)
	check(game.start_profile(1,false,"Windows recovery")=="","actual game creates Windows-path profile")
	path=game.profiles.path(2);io=FaultIO.new();io.stop_stage="candidate_written";io.write_json(path,old)
	raw(game.profiles.previous_path(2),JSON.stringify(compatible))
	check(game.start_profile(2,false,"explicit retry")=="" and FileAccess.file_exists(path),"actual explicit new journey retries first-save orphan")
	check(data(path).profile.name=="explicit retry" and not data(path).has("coop_journal"),"explicit new journey did not import legacy fixture")
	raw(game.profiles.previous_path(3),"{bad legacy")
	check(game.start_profile(3,false,"fresh despite bad legacy")=="","explicit new journey still allowed with malformed previous source")
	check(FileAccess.get_file_as_string(game.profiles.previous_path(3))=="{bad legacy","explicit new journey preserves malformed legacy bytes")
	path=game.save_path;var actual:Dictionary=data(path);actual.coop_journal={"applied":["already-settled"],"pending":{},"aborted":[]};raw(path,JSON.stringify(actual))
	newer=actual.duplicate(true);newer.expedition.credits+=123;crash(path,actual,newer)
	check(game.save_game(false),"actual ordinary save recovers deleted destination before saving")
	check(data(path).coop_journal.applied==["already-settled"],"ordinary save preserves recovered applied ledger")
	actual=data(path);newer=actual.duplicate(true);newer.expedition.credits+=456;crash(path,actual,newer)
	check(game.load_game() and game.expedition.credits==int(actual.expedition.credits),"actual load recovers before missing-file check")
	actual=data(path);actual.coop_journal.pending={"raid_id":"must-remain"};newer=actual.duplicate(true);newer.coop_journal.pending={};crash(path,actual,newer)
	check(not game.save_game(false) and data(path).coop_journal.pending.raid_id=="must-remain","ordinary save cannot bypass recovered pending escrow")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout
	var report={"checks":checks,"failures":failures,"directory":folder,"formal_saves_touched":false,"simulation":"injected Windows delete-before-move, interruption, readback and cleanup failures"}
	var output=FileAccess.open(folder.path_join("save-io-results.json"),FileAccess.WRITE);output.store_string(JSON.stringify(report,"  "));output.close()
	print("SAVE_IO40 ",checks," checks / ",failures.size()," failures")
	fixture.queue_free();await process_frame;quit(1 if failures.size()>0 else 0)
