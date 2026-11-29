extends SceneTree
const Journal=preload("res://scripts/net/coop_journal.gd")
class FailureJournal:
	extends "res://scripts/net/coop_journal.gd"
	var fail:bool=true
	func _write_atomic(data:Dictionary)->bool:
		return false if fail else super._write_atomic(data)
var checks:int=0
var failures:Array=[]
var directory:String="/tmp/homeward-coop-journal40"
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures.append(label);push_error("JOURNAL40 "+label)
func write(path:String,data:Dictionary):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(data));file.close()
func read(path:String)->Dictionary:return JSON.parse_string(FileAccess.get_file_as_string(path))
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func fixture()->Dictionary:
	var state=SurvivalState.new();state.reset();state.set_progression_mode("extraction");state.skills.health=3;state.health=25;state.stamina=7
	var expedition=ExpeditionState.new();expedition.reset(state);expedition.credits=12345
	var stash:Dictionary=state._entry("m4a1",1,0);expedition.warehouse.append(stash)
	return {"version":13,"currency_version":32,"game_version":"4.0.0","profile":{"slot":1,"name":"Journal fixture"},"mode":"extraction","active_zone":"base","state":state.serialize(),"expedition":expedition.serialize(),"raid":{"active":false,"uid":"","report":{}},"zones":{"base":{"unchanged":true}},"difficulty":{"health":1}}
func receipt(raid:String,prepared:Dictionary,original:Dictionary,success:bool=true)->Dictionary:
	var state:Dictionary=original.state.duplicate(true);state.level+=1;state.xp+=12;state.skill_points+=2;state.skills.health=20;state.health=-5;state.uid_prefix="coop_fixture_p1_"
	return {"token":prepared.token,"success":success,"state":state,"history":{"raid_id":"host_wrong_id","map_id":"dam","kills":5,"duration":124},"report":{"success":not success,"kills":5,"reason":"test","raid":9},"expedition_deltas":{"collection_discoveries":{"common_enamel_mug":{"count":1,"first_raid":1,"tier":"normal"}},"collection_log":{"common_enamel_mug":{"count":1,"first_raid":1,"tier":"normal"}} if success else {}}}
func run():
	directory+="-"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(directory)
	var path:String=directory+"/profile1.json";var original:Dictionary=fixture();write(path,original)
	var journal=Journal.new();check(journal.bind(path).ok,"bind existing profile")
	var before:String=FileAccess.get_file_as_string(path)
	check(not journal.prepare("raid-a",path,original,original.state,-1).ok,"reject negative fee")
	check(not journal.prepare("raid-a",path,original,original.state,12346).ok,"reject unaffordable fee")
	var stale:Dictionary=original.duplicate(true);stale.expedition.credits+=1
	check(not journal.prepare("raid-a",path,stale,stale.state,100).ok,"reject stale base snapshot")
	check(FileAccess.get_file_as_string(path)==before,"validation failures do not write")
	var immutable:Dictionary=original.duplicate(true)
	var prepared:Dictionary=journal.prepare("raid-a",path,original,original.state,100)
	check(prepared.ok,"prepare successful")
	check(same(original,immutable),"prepare does not mutate caller dictionary")
	var escrow:Dictionary=read(path);check(escrow.expedition.credits==12245,"fee debit exact")
	check(escrow.state.inventory.is_empty() and escrow.state.equipped.values().all(func(v):return v==""),"carried gear removed in same commit")
	check(same(escrow.expedition.warehouse,original.expedition.warehouse) and same(escrow.expedition.skins,original.expedition.skins),"warehouse and skins preserved")
	check(same(escrow.coop_journal.pending.original_base,original) and same(escrow.coop_journal.pending.carried_state,original.state),"rollback original and carried snapshot are inside same JSON")
	check(prepared.token.length()==48 and prepared.token==escrow.coop_journal.pending.token,"private token durable")
	check(journal.prepare("raid-a",path,original,original.state,100).get("already_prepared",false),"prepare idempotent no second charge")
	check(not journal.prepare("raid-other",path,escrow,original.state,100).ok,"one pending raid per profile")
	check(not journal.abort("raid-a","bad-token").ok,"wrong abort token rejected")
	var aborted:Dictionary=journal.abort("raid-a",prepared.token);check(aborted.ok,"prestart abort successful")
	check(same(aborted.data.state,original.state) and same(aborted.data.expedition,original.expedition),"abort restores gear account exactly")
	check(journal.abort("raid-a",prepared.token).get("already_aborted",false),"abort idempotent")
	check(not journal.prepare("raid-a",path,aborted.data,aborted.data.state,100).ok,"aborted ID cannot be reused")
	prepared=journal.prepare("raid-b",path,aborted.data,aborted.data.state,100);check(prepared.ok,"new raid after abort")
	check(not journal.settle("raid-b",receipt("raid-b",prepared,original)).ok,"settlement before started rejected")
	check(journal.mark_started("raid-b",prepared.token).ok,"mark started persists")
	check(journal.mark_started("raid-b",prepared.token).get("already_started",false),"started marker idempotent")
	check(not journal.abort("raid-b",prepared.token).ok,"started cannot refund")
	var resumed=Journal.new();check(resumed.bind(path).ok and resumed.pending().started,"new process instance binds started escrow")
	check(read(path).state.inventory.is_empty(),"disconnect/bind does not return gear")
	var final:Dictionary=receipt("raid-b",prepared,original)
	var wrong:Dictionary=final.duplicate(true);wrong.token="bad";check(not resumed.settle("raid-b",wrong).ok,"wrong settle token rejected")
	for forbidden in ["credits","warehouse","skins","stations","history"]:
		wrong=final.duplicate(true);wrong.expedition_deltas[forbidden]={};check(not resumed.settle("raid-b",wrong).ok,"deny account delta "+forbidden)
	wrong=final.duplicate(true);wrong.state.inventory.append(wrong.state.inventory[0].duplicate(true));check(not resumed.settle("raid-b",wrong).ok,"duplicate final UID rejected")
	wrong=final.duplicate(true);wrong.state.inventory.append(original.expedition.warehouse[0].duplicate(true));check(not resumed.settle("raid-b",wrong).ok,"warehouse UID collision rejected")
	wrong=final.duplicate(true);wrong.expedition_deltas.collection_log.common_enamel_mug.count=-1;check(not resumed.settle("raid-b",wrong).ok,"negative collection delta rejected")
	var paid:Dictionary=read(path);var settled:Dictionary=resumed.settle("raid-b",final);check(settled.ok,"settlement succeeds")
	var committed:Dictionary=read(path)
	check(same(committed.state.inventory,original.state.inventory),"gear replaces empty escrow never appends duplicate")
	check(committed.state.skills.health==3 and committed.state.health==130 and committed.state.stamina==100,"local skills preserved and vitals restored")
	check(committed.state.uid_prefix=="coop_fixture_p1_" and committed.raid.number==9 and committed.kills==5,"namespace raid counter and kills persist")
	check(committed.state.level==original.state.level+1 and committed.state.xp==original.state.xp+12,"raid XP retained")
	check(committed.expedition.credits==paid.expedition.credits and same(committed.expedition.warehouse,original.expedition.warehouse) and same(committed.expedition.skins,original.expedition.skins),"settle preserves charged base credits warehouse skins")
	check(committed.expedition.collection_log.common_enamel_mug.count==1 and committed.expedition.collection_discoveries.common_enamel_mug.count==1,"only specified collection deltas merged")
	check(committed.expedition.history[0].raid_id=="raid-b" and committed.raid.report.success and committed.raid.report.kills==5,"history and report committed")
	check(committed.coop_journal.pending.is_empty() and "raid-b" in committed.coop_journal.applied,"applied marker same commit")
	before=FileAccess.get_file_as_string(path);check(resumed.settle("raid-b",final).get("already_applied",false),"duplicate receipt acknowledged")
	check(before==FileAccess.get_file_as_string(path),"duplicate receipt does not write or grant twice")
	prepared=resumed.prepare("raid-loss",path,committed,committed.state,50);check(prepared.ok and resumed.mark_started("raid-loss",prepared.token).ok,"failure raid start")
	var loss:Dictionary=receipt("raid-loss",prepared,committed,false)
	check(resumed.settle("raid-loss",loss).ok,"failure receipt committed")
	var failed:Dictionary=read(path);check(failed.state.inventory.is_empty(),"failure discards carried gear")
	check(failed.state.equipped.backpack=="" and failed.state.equipped.weapon=="","failed settlement clears equipped slots")
	var failure_before:String=FileAccess.get_file_as_string(path);check(resumed.settle("raid-loss",loss).get("already_applied",false) and failure_before==FileAccess.get_file_as_string(path),"failure replay does not modify the record")
	check(failed.expedition.collection_log.common_enamel_mug.count==1 and failed.expedition.collection_discoveries.common_enamel_mug.count==2,"failure retains discovery but no extracted collection")
	# Inject atomic write failures at each phase, then retry without losing the pending token.
	var bad=FailureJournal.new();var fail_path:String=directory+"/failure.json";write(fail_path,original);before=FileAccess.get_file_as_string(fail_path)
	check(not bad.prepare("fail",fail_path,original,original.state,100).ok and before==FileAccess.get_file_as_string(fail_path),"failed prepare is fully atomic")
	bad.fail=false;prepared=bad.prepare("fail",fail_path,original,original.state,100);before=FileAccess.get_file_as_string(fail_path);bad.fail=true
	check(not bad.abort("fail",prepared.token).ok and before==FileAccess.get_file_as_string(fail_path),"failed abort preserves escrow")
	check(not bad.mark_started("fail",prepared.token).ok and before==FileAccess.get_file_as_string(fail_path),"failed start preserves prestart state")
	bad.fail=false;bad.mark_started("fail",prepared.token);before=FileAccess.get_file_as_string(fail_path);bad.fail=true;final=receipt("fail",prepared,original)
	check(not bad.settle("fail",final).ok and before==FileAccess.get_file_as_string(fail_path),"failed settlement keeps original pending and no partial credit")
	bad.fail=false;check(bad.settle("fail",final).ok,"same receipt can retry after write failure")
	# Retained idempotency window and profile isolation; no production save is opened.
	var cycle_path:String=directory+"/cycle.json";write(cycle_path,original);var cycle=Journal.new()
	for i in range(131):
		var cycle_base:Dictionary=read(cycle_path);var id:String="cycle-%d"%i;var p:Dictionary=cycle.prepare(id,cycle_path,cycle_base,cycle_base.state,0)
		check(p.ok and cycle.mark_started(id,p.token).ok,"cycle prepare/start "+str(i))
		var r:Dictionary=receipt(id,p,cycle_base);r.expedition_deltas={};check(cycle.settle(id,r).ok,"cycle settle "+str(i))
	var cycled:Dictionary=read(cycle_path);check(cycled.coop_journal.applied.size()==128 and not "cycle-0" in cycled.coop_journal.applied and "cycle-130" in cycled.coop_journal.applied,"applied ledger bounded to 128")
	check(cycled.expedition.history.size()==100,"history bounded to 100")
	check(same(read(path),failed),"other profile unchanged during 131 settlements")
	check(DirAccess.get_files_at(directory).size()==3,"no separate pending/refund journal file")
	var result={"checks":checks,"failures":failures,"directory":directory,"formal_saves_touched":false,"single_commit_escrow":true,"ledger_max":128}
	var report=FileAccess.open("/tmp/coop-journal40-results.json",FileAccess.WRITE);report.store_string(JSON.stringify(result,"  "));report.close()
	print("COOP_JOURNAL40 ",checks," checks / ",failures.size()," failures");quit(1 if failures.size()>0 else 0)
