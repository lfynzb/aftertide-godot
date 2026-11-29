class_name CoopJournal
extends RefCounted
## Single-file local escrow. No transport, RPC, account migration or external journal.
## Each instance is bound to one profile path. Pending escrow and its rollback image
## are committed with the gear debit, so a crash cannot leave a separate refund file.
const VERSION:int=40
const MAX_IDS:int=128
var base_path:String=""
var save_io=preload("res://scripts/save_io.gd").new()

func bind(path:String)->Dictionary:
	base_path=path
	return _read()

func prepare(raid_id:String,path:String,base_data:Dictionary,carried_state:Dictionary,fee:int)->Dictionary:
	base_path=path
	if not _valid_id(raid_id):return _error("行动编号无效。")
	if fee<0:return _error("入场费无效。")
	var loaded:Dictionary=_read()
	if not loaded.ok:return loaded
	var disk:Dictionary=loaded.data;var ledger:Dictionary=_ledger(disk)
	if raid_id in ledger.applied:return _error("该行动已结算，不能重复准备。")
	if raid_id in ledger.aborted:return _error("该准备已取消，请创建新的行动编号。")
	var pending:Dictionary=ledger.pending
	if not pending.is_empty():
		if str(pending.get("raid_id",""))==raid_id:return _success(disk,{"already_prepared":true,"token":pending.token,"carried_state":pending.carried_state.duplicate(true)})
		return _error("当前存档已有尚未处理的合作行动。")
	if not _same(disk,base_data):return _error("本机存档已改变，请先保存并重新准备。")
	if str(disk.get("mode",""))!="extraction" or bool(disk.get("raid",{}).get("active",false)):return _error("只能从搜打撤基地准备合作行动。")
	if not _valid_state(carried_state):return _error("携行数据无效，未扣除装备或金币。")
	if not _same(carried_state,disk.state):return _error("携行数据与已保存的角色不一致。")
	if int(disk.expedition.get("credits",0))<fee:return _error("账户金币不足以支付入场费。")
	var next:Dictionary=disk.duplicate(true)
	var token:String=Crypto.new().generate_random_bytes(24).hex_encode()
	pending={"raid_id":raid_id,"token":token,"started":false,"fee":fee,"prepared_at":int(Time.get_unix_time_from_system()),"original_base":disk.duplicate(true),"carried_state":carried_state.duplicate(true)}
	ledger.pending=pending;next.coop_journal=ledger
	next.expedition.credits=int(disk.expedition.get("credits",0))-fee
	next.state.inventory=[];next.state.equipped=_empty_equipped(disk.state.get("equipped",{}));next.state.shield=0;next.state.shield_recharge_delay=0.0
	var saved:Dictionary=_commit(next)
	if saved.ok:saved.token=token;saved.carried_state=carried_state.duplicate(true)
	return saved

func abort(raid_id:String,token:String="")->Dictionary:
	var loaded:Dictionary=_read()
	if not loaded.ok:return loaded
	var data:Dictionary=loaded.data;var ledger:Dictionary=_ledger(data)
	if raid_id in ledger.aborted:return _success(data,{"already_aborted":true})
	var pending:Dictionary=ledger.pending
	var error:String=_pending_error(pending,raid_id,token)
	if not error.is_empty():return _error(error)
	if bool(pending.get("started",false)):return _error("行动已经开始，不能退款或恢复带入装备。")
	if not pending.get("original_base") is Dictionary:return _error("原始准备记录损坏，未修改存档。")
	var restored:Dictionary=pending.original_base.duplicate(true)
	ledger.pending={};_remember(ledger.aborted,raid_id);restored.coop_journal=ledger
	return _commit(restored)

func mark_started(raid_id:String,token:String="")->Dictionary:
	var loaded:Dictionary=_read()
	if not loaded.ok:return loaded
	var data:Dictionary=loaded.data;var ledger:Dictionary=_ledger(data);var pending:Dictionary=ledger.pending
	var error:String=_pending_error(pending,raid_id,token)
	if not error.is_empty():return _error(error)
	if bool(pending.get("started",false)):return _success(data,{"already_started":true})
	pending.started=true;pending.started_at=int(Time.get_unix_time_from_system());ledger.pending=pending;data.coop_journal=ledger
	return _commit(data)

func settle(raid_id:String,receipt:Dictionary)->Dictionary:
	var loaded:Dictionary=_read()
	if not loaded.ok:return loaded
	var data:Dictionary=loaded.data;var ledger:Dictionary=_ledger(data)
	if raid_id in ledger.applied:return _success(data,{"already_applied":true})
	var pending:Dictionary=ledger.pending
	if not receipt.get("token") is String or str(receipt.token).is_empty():return _error("结算凭据缺少本机行动令牌。")
	var error:String=_pending_error(pending,raid_id,str(receipt.token))
	if not error.is_empty():return _error(error)
	if not bool(pending.get("started",false)):return _error("行动尚未开始，不能发放结算。")
	if not receipt.get("success") is bool:return _error("结算缺少明确结果。")
	if not pending.get("original_base") is Dictionary:return _error("原始准备记录损坏。")
	var final:Dictionary=receipt.get("state",{}) if receipt.get("state") is Dictionary else {}
	if not _valid_state(final):return _error("结算携行数据无效。")
	var original:Dictionary=pending.original_base
	var next:Dictionary=data.duplicate(true);var state:Dictionary=original.state.duplicate(true)
	# Local growth, options, flags and account state are never replaced by host data.
	for key in ["inventory","equipped","active_weapon_slot","level","xp","skill_points","next_uid","day_time","uid_prefix"]:
		if final.has(key):state[key]=final[key].duplicate(true) if final[key] is Array or final[key] is Dictionary else final[key]
	for key in ["level","xp","skill_points","next_uid","day_time"]:
		if state.get(key,0) is not int and state.get(key,0) is not float:return _error("角色数值无效。")
		if not is_finite(float(state.get(key,0))) or float(state.get(key,0))<0:return _error("角色数值超出范围。")
	state.level=maxi(int(original.state.get("level",1)),int(state.get("level",1)))
	state.skill_points=maxi(int(original.state.get("skill_points",0)),int(state.get("skill_points",0)))
	state.next_uid=maxi(int(original.state.get("next_uid",1)),int(state.get("next_uid",1)))
	if not state.get("uid_prefix","") is String or str(state.get("uid_prefix","")).length()>180:return _error("物品命名空间无效。")
	if not receipt.success:state.inventory=[];state.equipped=_empty_equipped(state.equipped)
	if not _no_warehouse_collisions(state.inventory,next.expedition.get("warehouse",[])):return _error("结算物品编号与本机仓库冲突，未合并物品。")
	var deltas=receipt.get("expedition_deltas",{})
	if not deltas is Dictionary:return _error("结算增量格式无效。")
	for key in deltas:
		if key not in ["collection_log","collection_discoveries"]:return _error("结算不得覆盖金币、仓库、皮肤或基地账户数据。")
		if not deltas[key] is Dictionary:return _error("收藏增量格式无效。")
		if key=="collection_log" and not receipt.success and not deltas[key].is_empty():return _error("未撤离不能增加带出收藏。")
		for id in deltas[key]:
			var record=deltas[key][id]
			if not record is Dictionary or not _positive_count(record.get("count",0)):return _error("收藏增量数量无效。")
			if not GameCatalog.collectible_defs().has(str(id)):return _error("未知收藏品不能进入账户。")
			if not next.expedition.get(key) is Dictionary:next.expedition[key]={}
			var current:Dictionary=next.expedition[key].get(id,{})
			next.expedition[key][id]={"count":int(current.get("count",0))+int(record.count),"first_raid":int(current.get("first_raid",record.get("first_raid",1))),"tier":str(current.get("tier",record.get("tier","normal")))}
	var restored_state=SurvivalState.new();restored_state.deserialize(state,"extraction")
	if not receipt.success:
		state.active_weapon_slot="weapon"
	state.health=restored_state.max_health();state.stamina=restored_state.max_stamina();state.shield=restored_state.max_shield();state.shield_recharge_delay=0.0;state.buffs={};next.state=state
	next.expedition.pending_coins=0;next.expedition.pending_collections={}
	if receipt.has("history"):
		if not receipt.history is Dictionary:return _error("战绩格式无效。")
		var history:Dictionary=receipt.history.duplicate(true);history.raid_id=raid_id;history.success=receipt.success
		if not next.expedition.get("history") is Array:next.expedition.history=[]
		if not next.expedition.get("history_ids") is Dictionary:next.expedition.history_ids={}
		if not next.expedition.history_ids.has(raid_id):
			next.expedition.history.push_front(history);next.expedition.history_ids[raid_id]=true
			if next.expedition.history.size()>100:next.expedition.history.resize(100)
	if receipt.has("report") and not receipt.report is Dictionary:return _error("行动报告格式无效。")
	if not next.get("raid") is Dictionary:next.raid={}
	next.raid.active=false;next.raid.uid=raid_id;next.raid.report=receipt.get("report",{}).duplicate(true);next.raid.report.success=receipt.success
	next.raid.number=maxi(int(next.raid.get("number",0)),int(next.raid.report.get("raid",0)))
	next.kills=int(original.get("kills",0))+maxi(0,int(next.raid.report.get("kills",0)))
	next.active_zone="base"
	ledger.pending={};_remember(ledger.applied,raid_id);next.coop_journal=ledger
	return _commit(next)

func pending()->Dictionary:
	var loaded:Dictionary=_read()
	return _ledger(loaded.data).pending.duplicate(true) if loaded.ok else {}

func _pending_error(record:Dictionary,raid_id:String,token:String)->String:
	if record.is_empty() or str(record.get("raid_id",""))!=raid_id:return "找不到此行动的本机准备记录。"
	if not token.is_empty() and token!=str(record.get("token","")):return "行动令牌不匹配。"
	return ""
func _valid_id(value:String)->bool:return not value.is_empty() and value.length()<=160 and not "\n" in value and not "\r" in value
func _positive_count(value)->bool:return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and int(value)>0 and int(value)<=1000000
func _empty_equipped(source:Dictionary)->Dictionary:
	var result:Dictionary={"weapon":"","secondary":"","helmet":"","vest":"","backpack":"","rig":"","legs":""}
	for key in source:result[key]=""
	return result
func _valid_state(state:Dictionary)->bool:
	if not state.get("inventory") is Array or not state.get("equipped") is Dictionary:return false
	var ids:Dictionary={}
	for item in state.inventory:
		if not item is Dictionary or not item.get("id") is String or not GameCatalog.items().has(item.id):return false
		if not item.get("uid") is String or item.uid.is_empty() or ids.has(item.uid) or not _positive_count(item.get("qty",0)):return false
		ids[item.uid]=true
	for key in state.equipped:
		if not state.equipped[key] is String:return false
		if state.equipped[key]!="" and not ids.has(state.equipped[key]):return false
	return true
func _no_warehouse_collisions(items:Array,warehouse:Array)->bool:
	var ids:Dictionary={}
	for item in warehouse:
		if item is Dictionary:ids[str(item.get("uid",""))]=true
	for item in items:
		if ids.has(str(item.get("uid",""))):return false
	return true
func _same(a:Dictionary,b:Dictionary)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ledger(data:Dictionary)->Dictionary:
	var raw=data.get("coop_journal",{})
	if not raw is Dictionary:raw={}
	return {"version":VERSION,"pending":raw.get("pending",{}).duplicate(true) if raw.get("pending") is Dictionary else {},"applied":raw.get("applied",[]).duplicate() if raw.get("applied") is Array else [],"aborted":raw.get("aborted",[]).duplicate() if raw.get("aborted") is Array else []}
func _remember(ids:Array,raid_id:String)->void:
	if not raid_id in ids:ids.append(raid_id)
	while ids.size()>MAX_IDS:ids.pop_front()
func _read()->Dictionary:
	var recovered:Dictionary=save_io.recover(base_path)
	if not recovered.ok:return _error(str(recovered.message))
	if base_path.is_empty() or not FileAccess.file_exists(base_path):return _error("本机旅程存档不存在。")
	var file=FileAccess.open(base_path,FileAccess.READ)
	if file==null:return _error("本机旅程存档无法读取。")
	var value=JSON.parse_string(file.get_as_text());file.close()
	if not value is Dictionary or not value.get("state") is Dictionary or not value.get("expedition") is Dictionary:return _error("本机旅程存档格式损坏。")
	return _success(value)
func _commit(data:Dictionary)->Dictionary:
	if not _write_atomic(data):return _error("合作存档提交失败，原记录或恢复副本已保留，请重试。")
	return _success(data)
func _write_atomic(data:Dictionary)->bool:
	return save_io.write_json(base_path,data)
func _error(message:String)->Dictionary:return {"ok":false,"message":message}
func _success(data:Dictionary,extra:Dictionary={})->Dictionary:
	var result:Dictionary={"ok":true,"message":"","data":data.duplicate(true)};result.merge(extra,true);return result
