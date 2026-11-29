extends SceneTree
## Actual main + solo local session. Only the disk writer is replaced to simulate I/O failure.
class FailureJournal:
	extends "res://scripts/net/coop_journal.gd"
	var fail_all:bool=false
	var fail_after_first:bool=false
	var writes:int=0
	func _write_atomic(data:Dictionary)->bool:
		writes+=1
		if fail_all or (fail_after_first and writes>1):return false
		return super._write_atomic(data)
var game
var checks:int=0
var failures:Array=[]
var folder:String="/tmp/homeward-coop-persistence40"
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("PERSISTENCE40 "+label)
func frame():
	for i in range(4):game.hud.refresh(.25);await process_frame
func bytes()->String:return FileAccess.get_file_as_string(game.save_path)
func data()->Dictionary:return JSON.parse_string(bytes())
func pointers(label:String):
	check(game.hud.state==game.state,label+" hud")
	check(game.hud.base_ui.state==game.state,label+" base")
	check(game.hud.base_ui.gunsmith_ui.state==game.state,label+" gunsmith")
	check(game.hud.base_ui.skin_ui.state==game.state,label+" skins")
func host(port:int):
	game.coop_host({"transport":"direct","address":"127.0.0.1","port":port,"secret":"local-persistence-fixture","name":"托管回归","operator_id":"medic"});await frame()
	check(game.coop_snapshot().phase=="lobby","actual local host lobby")
	game.coop_set_ready(true);check(game.coop_snapshot().can_start,"actual solo host ready")
func run():
	folder+="-"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"托管写盘失败验收")=="","isolated actual career")
	game.expedition.credits=100000;check(game.save_game(false),"base saved")
	var original:Dictionary=data();var original_ids:Array=original.state.inventory.map(func(entry):return entry.uid)
	var port:int=38000+OS.get_process_id()%10000
	await host(port)
	var faulty=FailureJournal.new();faulty.fail_after_first=true;game.coop.journal=faulty
	game.coop_start_raid();await frame()
	var pending:Dictionary=game.coop.journal.pending();var raid_id:String=str(game.coop.raid_id);var token:String=str(game.coop.resume_token)
	check(not pending.is_empty() and not pending.started,"prepare committed but mark-start failure leaves prestart pending")
	check(game.coop.phase!="offline" and raid_id!="" and token!="","failed abort retains phase raid token")
	var locked:String=bytes();game.coop._abort_local("再次尝试取消");check(bytes()==locked,"failed caller abort keeps exact escrow bytes")
	game.save_game(false);check(bytes()==locked,"ordinary save cannot restore gear over prestart escrow")
	check(data().state.inventory.is_empty() and data().coop_journal.pending.token==token,"no duplicate gear after aborted write failure")
	faulty.fail_after_first=false;game.coop._abort_local("恢复磁盘后取消");await frame()
	check(game.coop.phase=="lobby" and game.coop.raid_id=="","successful retry returns to lobby")
	check(data().coop_journal.pending.is_empty() and data().expedition.credits==original.expedition.credits,"prestart refund applies once")
	check(game.state.inventory.map(func(entry):return entry.uid)==original_ids,"prestart original carried UIDs restored exactly")
	pointers("after abort")
	game.coop_leave();await frame();check(not game.coop.active(),"room released after cancelled launch")
	await host(port+1)
	faulty=FailureJournal.new();game.coop.journal=faulty;game.coop_start_raid();await frame()
	check(game.coop.phase=="raid" and game.in_raid and game.coop.journal.pending().started,"actual solo room fully starts")
	raid_id=str(game.coop.raid_id);token=str(game.coop.resume_token);locked=bytes();faulty.fail_all=true
	game.coop_leave();await frame()
	check(game.coop.active() and game.coop.raid_id==raid_id and game.coop.resume_token==token,"failed leave retains active raid identity")
	check(bytes()==locked and data().state.inventory.is_empty(),"failed leave no duplicate or partial base write")
	check(game.coop.journal.pending().started,"started pending never refunded")
	game.save_game(false);check(bytes()==locked,"phase guard preserves escrow after leave failure")
	var phase:String=game.coop.phase;game.coop.phase="offline"
	check(not game.save_game(false) and bytes()==locked,"disk pending guard also protects accidental offline phase")
	game.coop.phase=phase;faulty.fail_all=false;game.coop_leave();await frame()
	check(not game.coop.active() and not game.in_raid,"retry leave succeeds after writer restored")
	var settled:Dictionary=data();check(settled.coop_journal.pending.is_empty() and raid_id in settled.coop_journal.applied,"receipt and applied marker committed together")
	check(game.state.inventory.is_empty(),"failed raid returns without rescue gear")
	check(not game.state.inventory.any(func(entry):return entry.uid in original_ids),"original gear not restored after started")
	check(settled.raid.report.lost>0 and settled.expedition.history.size()>0,"retry retains original full loss receipt/history")
	pointers("after leave")
	check(game.save_game(false) and raid_id in data().coop_journal.applied,"later normal save preserves idempotency ledger")
	game.open_base_panel("loadout");await frame();check(game.hud.inventory_grid.state==game.state,"existing grid binds restored character")
	var result={"checks":checks,"failures":failures,"directory":folder,"formal_saves_touched":false,"real_local_session":true,"failure_fixture":"override only CoopJournal._write_atomic","raid_launched":true}
	var f=FileAccess.open("/tmp/coop-persistence40-results.json",FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close();print("COOP_PERSISTENCE40 ",checks," checks / ",failures.size()," failures")
	game.coop.leave()
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures.size()>0 else 0)
