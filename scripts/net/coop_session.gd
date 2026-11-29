class_name CoopSession
extends Node
## The room owns the simulation; local careers own their bank and warehouse.
signal changed
const Transport=preload("res://scripts/net/coop_transport.gd")
const Combat=preload("res://scripts/net/coop_combat.gd")
const Validation=preload("res://scripts/net/coop_validation.gd")
const DISABLED_MESSAGE:String="多人合作暂时维护，请使用单人行动。已有旅程和装备继续保留。"
const CONTEXT=["paused","focus_paused","state","expedition","operators","medicine_action","player_pos","player_facing","moving","sprinting","cooldown","hurt_timer","attack_anim","reload_timer","reload_uid","focus_input_grace","hit_marker_timer","hit_marker_critical","hit_marker_kill","damage_feedback_timer","last_hit_direction","shield_feedback","kills","active_container","active_chest","extracting","extraction_progress","extraction_point","extraction_target_id","hazard_timer","raid_start_kills","raid_number","raid_entry_value","raid_entry_value_known","raid_entry_fee","raid_report"]
var game:Node
var transport:Node
var combat=Combat.new()
var codec
var journal
var actors:Dictionary={}
var local_peer_id:int=1
var bound_peer_id:int=1
var phase:String="offline"
var is_host:bool=false
var applying:bool=false
var revision:int=0
var error:String=""
var settings:Dictionary={}
var members:Dictionary={}
var map_id:String="dam"
var tier:String="normal"
var raid_id:String=""
var raid_config:Dictionary={}
var resume_token:String=""
var _wire_to_actor:Dictionary={}
var _actor_to_wire:Dictionary={}
var _inputs:Dictionary={}
var _receipts:Dictionary={}
var _ledgers:Dictionary={}
var _prepared:Dictionary={}
var _loaded:Dictionary={}
var _outbox:Array=[]
var _out_tokens:float=72000
var _fixed_accum:float=0
var _input_timer:float=0
var _snapshot_timer:float=0
var _world_timer:float=0
var _ping_timer:float=0
var _ready_timer:float=0
var _phase_deadline:float=0
var _input_seq:int=0
var _action_seq:int=0
var _server_tick:int=0
var _last_snapshot:int=-1
var _last_sync:int=0
var _world_revision:int=0
var _last_world_revision:int=-1
var _snapshot_streams:Dictionary={}
var _client_missiles:Dictionary={}
var _loadout_hash:int=0
var _local_saved:Dictionary={}
var _local_base:Dictionary={}
var _settled_local:bool=false
var _retry_left:float=0
var _retry_timer:float=0
var _closing:bool=false
var _leave_deadline:int=0
var quit_after_leave:bool=false
var test_input:Dictionary={}
var diagnostics:Dictionary={"transactions":0,"replays":0,"rejected":0,"snapshots":0,"settlements":0}

func setup(owner:Node):
	game=owner
	transport=Transport.new();add_child(transport);transport.set_process(false)
	codec=load("res://scripts/net/coop_codec.gd").new()
	journal=load("res://scripts/net/coop_journal.gd").new()
	combat.setup(game,self)
	transport.room_ready.connect(_room_ready);transport.member_joined.connect(_member_joined)
	transport.member_left.connect(_member_left);transport.message_received.connect(_message)
	transport.disconnected.connect(_disconnected);transport.connection_failed.connect(_disconnected)
	map_id=str(RaidCatalog.maps().keys()[0])

func active()->bool:return phase!="offline"
func available()->bool:return bool(ProjectSettings.get_setting("gameplay/multiplayer_enabled",false))
func active_raid()->bool:return phase in ["raid","settlement"] and not actors.is_empty()
func host_raid()->bool:return is_host and active_raid()
func blocks_local_save()->bool:return not raid_id.is_empty() and phase in ["loading","raid","settlement","disconnected"]
func live_actor_ids()->Array:
	var result:Array=[]
	for id in actors:
		if str(actors[id].get("status","alive"))=="alive" and actors[id].state.health>0:result.append(int(id))
	return result
func _change():revision+=1;changed.emit()
func _fail(message:String):error=message;game.hud.notify(message);_change()
func _capture()->Dictionary:
	var record:Dictionary={}
	for key in CONTEXT:record[key]=game.get(key)
	return record
func _apply(record:Dictionary):
	for key in CONTEXT:
		if record.has(key):game.set(key,record[key])
func push_actor(id:int)->Dictionary:
	if not actors.has(id):return {}
	var token:Dictionary={"id":bound_peer_id,"context":_capture()}
	if actors.has(bound_peer_id):actors[bound_peer_id].merge(token.context,true)
	bound_peer_id=id;_apply(actors[id]);return token
func pop_actor(token:Dictionary):
	if token.is_empty():return
	if actors.has(bound_peer_id):actors[bound_peer_id].merge(_capture(),true)
	bound_peer_id=int(token.id)
	_apply(actors[bound_peer_id] if actors.has(bound_peer_id) else token.context)
func with_actor(id:int,operation:Callable):
	var token:Dictionary=push_actor(id)
	if token.is_empty():return null
	var result=operation.call();pop_actor(token);return result
func _flush_local():
	if actors.has(bound_peer_id):actors[bound_peer_id].merge(_capture(),true)

func snapshot()->Dictionary:
	var rows:Array=[]
	for id in members:
		var row:Dictionary=members[id].duplicate(true);row.id=int(id)
		if actors.has(id):
			var actor:Dictionary=actors[id];row.health=actor.state.health;row.max_health=float(actor.get("reported_max_health",actor.state.max_health()));row.alive=actor.status=="alive";row.status=actor.status
		rows.append(row)
	rows.sort_custom(func(a,b):return int(a.id)<int(b.id))
	var room:Dictionary=transport.room_info() if transport!=null else {}
	var can_start:bool=available() and phase=="lobby" and is_host and not members.is_empty()
	for row in rows:can_start=can_start and bool(row.get("ready",false)) and bool(row.get("connected",true))
	return {"enabled":available(),"active":active(),"phase":phase,"is_host":is_host,"local_peer_id":local_peer_id,"host_id":1,"transport":str(settings.get("transport","direct")),"address":str(settings.get("address","")),"port":int(settings.get("port",27340)),"relay_url":str(settings.get("address","")),"room_code":str(room.get("room_code",settings.get("room_code",""))),"join_secret":str(room.get("join_secret",settings.get("secret",""))),"map_id":map_id,"tier":tier,"error":error,"revision":revision,"can_start":can_start,"reason":DISABLED_MESSAGE if not available() else "全员准备后由房主出击" if not can_start else "全员准备完成","members":rows,"reconnect_remaining":maxf(0,_retry_left),"personal_settled":_settled_local,"loading_remaining":maxf(0,(_phase_deadline-Time.get_ticks_msec())/1000.0)}

func _eligible()->bool:
	return game.session_started and game.game_mode=="extraction" and not game.in_raid and not game.test_sandbox_active() and not game.tutorial_active()
func connect_room(config:Dictionary,hosting:bool):
	if not available():_fail(DISABLED_MESSAGE);return
	if active() and phase!="disconnected":_fail("请先离开当前房间。");return
	if not _eligible():_fail("请从正式搜打撤避难所创建或加入房间。");return
	if not game.save_game(false):_fail("存档写入失败，未开始联机。");return
	settings=config.duplicate(true);settings.address=str(config.get("address",config.get("relay_url",""))).strip_edges()
	settings.name=str(config.get("name",game.profile_name)).strip_edges().left(24)
	settings.operator_id=str(config.get("operator_id",game.operators.selected_id))
	if not game.operators.DEFINITIONS.has(settings.operator_id):settings.operator_id="medic"
	game.operators.select(settings.operator_id)
	is_host=hosting;phase="connecting";error="";members.clear();_wire_to_actor.clear();_actor_to_wire.clear()
	var code:int=_connect_transport(hosting)
	if code!=OK:phase="offline";_fail("连接未能启动："+error_string(code))
	_change()
func _connect_transport(hosting:bool)->int:
	if not available():return ERR_UNAVAILABLE
	var port:int=int(settings.get("port",27340));var secret:String=str(settings.get("secret",""))
	if settings.get("transport","direct")=="relay":
		return transport.host_relay(settings.address,port,secret) if hosting else transport.join_relay(settings.address,port,str(settings.get("room_code","")),secret)
	return transport.host_direct(port,secret) if hosting else transport.join_direct(settings.address,port,secret)
func _room_ready(info:Dictionary):
	var wire:int=int(info.local_id)
	settings.secret=str(info.get("join_secret",""));settings.room_code=str(info.get("room_code",""))
	if is_host:
		local_peer_id=1;bound_peer_id=1;phase="lobby";members[1]=_own_member();_wire_to_actor[1]=1;_actor_to_wire[1]=1
		if settings.get("transport","direct")=="direct":settings.address=_lan_address()
		_broadcast_lobby()
	else:
		_send({"kind":"hello","name":settings.get("name","队友"),"operator_id":settings.get("operator_id","medic"),"resume":resume_token,"raid":raid_id},1)
	_change()
func _lan_address()->String:
	for address in IP.get_local_addresses():
		if str(address).begins_with("192.168.") or str(address).begins_with("10."):return str(address)
	return "127.0.0.1"
func _own_member()->Dictionary:
	return {"name":settings.get("name",game.profile_name),"operator_id":game.operators.selected_id,"ready":false,"connected":true,"alive":true,"status":"整备","health":game.state.health,"max_health":game.state.max_health(),"ping_ms":0}
func _member_joined(_wire:int):pass
func _member_left(wire:int,_reason:String):
	codec.clear_sender(wire)
	_outbox=_outbox.filter(func(entry):return int(entry.target)!=wire)
	if not is_host:return
	var id:int=int(_wire_to_actor.get(wire,0));_wire_to_actor.erase(wire);_actor_to_wire.erase(id)
	if id==0:return
	if phase=="lobby":members.erase(id)
	elif actors.has(id):members[id].connected=false;actors[id].disconnected_at=Time.get_ticks_msec();_inputs[id]={}
	elif phase=="loading":_abort_launch("队友在部署前断开，已取消本次出击。")
	_broadcast_lobby()
func set_ready(value:bool):
	if phase!="lobby":return
	_loadout_hash=_loadout_signature()
	if is_host:
		members[1]=_own_member();members[1].ready=value;_broadcast_lobby()
	else:_send({"kind":"ready","value":value,"operator_id":game.operators.selected_id},1)
func set_destination(destination:String,difficulty:String):
	if not is_host or phase!="lobby" or not RaidCatalog.maps().has(destination) or difficulty not in RaidCatalog.available_tiers(destination):return
	map_id=destination;tier=difficulty
	for id in members:members[id].ready=false
	_broadcast_lobby()
func _loadout_signature()->int:return hash([game.state.inventory,game.state.equipped,game.operators.selected_id])
func _broadcast_lobby():
	if not is_host:return
	_send({"kind":"lobby","members":_member_rows(),"map_id":map_id,"tier":tier,"phase":phase})
	_change()
func _member_rows()->Array:
	var rows:Array=[]
	for id in members:
		var row:Dictionary=members[id].duplicate(true);row.id=id;rows.append(row)
	return rows

func _send(payload:Dictionary,target:int=0):
	var wire:int=int(_actor_to_wire.get(target,target)) if is_host and target!=0 else target
	var parts:Array=codec.pack(payload)
	if parts.is_empty():_fail("网络数据超出安全上限："+str(codec.last_error));return
	for part in parts:_outbox.append({"target":wire,"payload":part})
func _flush_outbox(delta:float):
	_out_tokens=minf(72000,_out_tokens+delta*(720000 if phase=="loading" else 240000))
	while not _outbox.is_empty():
		var item:Dictionary=_outbox[0];var size:int=JSON.stringify(item.payload).to_utf8_buffer().size()
		if _out_tokens<size:break
		_outbox.pop_front();_out_tokens-=size;transport.send_message("action",item.payload,int(item.target))
func _message(wire:int,channel:String,payload:Dictionary):
	if channel=="input":
		if is_host and host_raid():_accept_input(int(_wire_to_actor.get(wire,0)),payload)
		return
	if channel=="snapshot":
		if not is_host and wire==1:
			var decoded_snapshot:Dictionary=codec.feed(wire,payload)
			if decoded_snapshot.get("complete",false):_apply_snapshot(decoded_snapshot.payload)
		return
	var decoded:Dictionary=codec.feed(wire,payload)
	if not decoded.get("complete",false):return
	var data:Dictionary=decoded.get("payload",{})
	if not _valid_message(data):diagnostics.rejected+=1;return
	if is_host:_host_message(wire,data)
	elif wire==1:_client_message(data)
func _host_message(wire:int,data:Dictionary):
	var id:int=int(_wire_to_actor.get(wire,0));var kind:String=str(data.get("kind",""))
	if kind=="hello":
		if id!=0:
			_send({"kind":"welcome","id":id},id);_broadcast_lobby();return
		if phase=="lobby":
			var chosen:int=2
			while members.has(chosen):chosen+=1
			if chosen>4:return
			id=chosen;_wire_to_actor[wire]=id;_actor_to_wire[id]=wire
			members[id]={"name":str(data.get("name","队友")).left(24),"operator_id":str(data.get("operator_id","medic")),"ready":false,"connected":true,"alive":true,"status":"整备","health":100,"max_health":100,"ping_ms":0}
			_send({"kind":"welcome","id":id},id);_broadcast_lobby();return
		if active_raid():
			for candidate in actors:
				if str(data.get("resume",""))!="" and str(actors[candidate].get("token",""))==str(data.resume) and str(data.get("raid",""))==raid_id and not bool(members[candidate].get("connected",true)):
					id=int(candidate);_wire_to_actor[wire]=id;_actor_to_wire[id]=wire;members[id].connected=true;actors[id].disconnected_at=0
					_send({"kind":"welcome","id":id},id);_send_world(id,true);_broadcast_lobby();return
		_send({"kind":"rejected","message":"行动已开始，仅原队员可以重连。"},wire);return
	if id==0:return
	match kind:
		"ready":
			if phase=="lobby":members[id].ready=bool(data.get("value",false));members[id].operator_id=str(data.get("operator_id","medic"));_broadcast_lobby()
		"prepared":
			if phase=="loading" and str(data.get("raid",""))==raid_id:_accept_prepared(id,data)
		"load_ack":
			if str(data.get("raid",""))!=raid_id:return
			_loaded[id]=true
			if phase=="loading":_try_begin()
			elif active_raid():_send({"kind":"begin","raid":raid_id},id);_send_self(id)
		"intent":_execute_intent(id,data)
		"ping":_send({"kind":"pong","at":data.get("at",0)},id)
		"ping_report":members[id].ping_ms=clampi(int(data.get("ms",0)),0,9999)
		"receipt_ack":
			if str(data.get("raid",""))==raid_id and actors.has(id):actors[id].receipt_acked=true
		"leave":
			if active_raid() and actors.has(id):finish_actor(id,false,"离开队伍")
			elif phase=="loading":_abort_launch("队友退出部署，入场费用已退回。")
		"prepare_failed":
			if phase=="loading":_abort_launch(str(data.get("message","队友部署失败")))
func _client_message(data:Dictionary):
	match str(data.get("kind","")):
		"welcome":
			local_peer_id=int(data.id);bound_peer_id=local_peer_id;_retry_left=0
			if phase=="disconnected":phase="loading"
		"lobby":
			members.clear()
			for row in data.get("members",[]):members[int(row.id)]=row
			map_id=str(data.map_id);tier=str(data.tier)
			if phase in ["connecting","lobby"]:phase="lobby"
			_change()
		"prepare":_prepare_local(data)
		"abort":_abort_local(str(data.get("message","部署取消")))
		"world":_receive_world(data)
		"begin":
			if str(data.get("raid",""))==raid_id:phase="raid";game.paused=false;game.hud.close_panels();_change()
		"sync":_receive_sync(data)
		"event":combat.receive_event(data.get("event",{}))
		"receipt":_commit_receipt(data.get("receipt",{}))
		"end":_end_raid_local()
		"rejected":_disconnected(str(data.get("message","无法加入")))
		"pong":
			var ms:int=maxi(0,Time.get_ticks_msec()-int(data.get("at",0)))
			if members.has(local_peer_id):members[local_peer_id].ping_ms=ms
			_send({"kind":"ping_report","ms":ms},1)

func start_raid():
	if not available():_fail(DISABLED_MESSAGE);return
	if not snapshot().can_start:return
	raid_id="coop_%s"%Crypto.new().generate_random_bytes(12).hex_encode()
	raid_config={"kind":"prepare","raid":raid_id,"map":map_id,"tier":tier,"seed":int(Time.get_unix_time_from_system())^Time.get_ticks_msec(),"party":members.size(),"fee":RaidCatalog.entry_fee(map_id,tier)}
	phase="loading";_phase_deadline=Time.get_ticks_msec()+45000;_prepared.clear();_loaded.clear();_receipts.clear();_ledgers.clear();_settled_local=false;_local_settled_data.clear()
	_send(raid_config);_prepare_local(raid_config);_change()
func _prepare_local(config:Dictionary):
	if phase not in ["lobby","loading"]:return
	# Save the base before entering escrow; no warehouse data is sent across the network.
	var old_phase:String=phase;phase="lobby";var old_raid:String=raid_id;raid_id=""
	var saved:bool=game.save_game(false);phase=old_phase;raid_id=old_raid
	if not saved:_prepare_error("基地进度未能保存。");return
	var base=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	if not base is Dictionary:_prepare_error("基地存档无法读取。");return
	if not game.state.overflow_items().is_empty():_prepare_error("待整理物品尚未放好。");return
	raid_id=str(config.raid);raid_config=config.duplicate(true);map_id=str(config.map);tier=str(config.tier)
	var result:Dictionary=journal.prepare(raid_id,game.save_path,base,game.state.serialize(),int(config.fee))
	if not result.get("ok",false):_prepare_error(str(result.get("message","出击托管失败")));return
	resume_token=str(result.token);_local_base=base;_local_saved=game.state.serialize();_settled_local=false;_local_settled_data.clear();_action_seq=0;_input_seq=0
	game.expedition.credits-=int(config.fee);phase="loading";_change()
	var ready:Dictionary={"kind":"prepared","raid":raid_id,"token":resume_token,"state":_local_saved,"operator_id":game.operators.selected_id,"raid_number":game.raid_number+1,"kills":game.kills}
	if is_host:_accept_prepared(1,ready)
	else:_send(ready,1)
func _prepare_error(message:String):
	if is_host:_abort_launch(message)
	else:_send({"kind":"prepare_failed","message":message},1)
	_fail(message)
func _accept_prepared(id:int,data:Dictionary):
	if _prepared.has(id):return
	var state_data=data.get("state",{})
	if not _valid_loadout(state_data) or str(data.get("token","")).length()<16:_abort_launch("队友配装数据无效，取消出击。");return
	_prepared[id]=data.duplicate(true)
	if _prepared.size()==members.size():_build_raid()
func _valid_loadout(data)->bool:
	return Validation.valid_loadout(data)

func _build_raid():
	actors.clear();combat.start_raid(int(raid_config.party));game.in_raid=true
	game.raid_tier=tier;game.world_seed=int(raid_config.seed);game.raid_uid=raid_id;game.raid_elapsed=0;game.raid_relay_active=false
	# Spawning/scaling must already see a host raid; no simulation until loaded barrier.
	phase="raid"
	for id in _prepared:actors[id]=_new_actor(int(id),_prepared[id])
	bound_peer_id=1;_apply(actors[1]);game._bind_state_ui();game._switch_raid_world(map_id,true)
	var spawn:Vector2=game.player_pos
	for id in actors:
		actors[id].player_pos=game._safe_actor_point(spawn+Vector2(80*((int(id)-1)%2),80*((int(id)-1)/2)),12)
		actors[id].hurt_timer=1.5
	_apply(actors[1]);game._refresh_extraction_points()
	for id in actors:actors[id].extraction_point=game.extraction_point;actors[id].extraction_target_id=game.extraction_target_id
	var loot_rng:=RandomNumberGenerator.new();loot_rng.seed=game.world_seed
	for object in game.world.objects:
		if object.type!="crate":continue
		object.items=RaidCatalog.roll_loot(object.get("items",[]),str(object.get("loot_kind","house")),map_id,tier,loot_rng,0,false,str(object.get("appearance","")))
		object.erase("contents");game._ensure_container_contents(object)
		for entry in object.get("contents",[]):game._source_key(entry)
	phase="loading";_fixed_accum=0;_server_tick=0;_world_revision=0
	var locked:Dictionary=journal.mark_started(raid_id,resume_token)
	if not locked.get("ok",false):_abort_launch("房主无法提交出击记录。");return
	_loaded[1]=true
	for id in actors:
		_set_appearance(int(id))
		if int(id)!=1:_send_world(int(id))
	_try_begin();_change()
func _new_actor(id:int,prepared:Dictionary)->Dictionary:
	var record:Dictionary=_capture().duplicate()
	var personal=SurvivalState.new();personal.deserialize(prepared.state,"extraction")
	# Keep imported careers independent even when their old item_1 identifiers overlap.
	var remap:Dictionary={}
	for entry in personal.inventory:
		var old:String=str(entry.uid);entry.uid="%s_p%d_%s"%[raid_id,id,old.right(80)];remap[old]=entry.uid
	for slot in personal.equipped:personal.equipped[slot]=remap.get(personal.equipped[slot],"")
	personal.uid_prefix=raid_id+"_p%d_"%id
	var plugin_number:int=0
	for entry in personal.inventory:
		for plugin in entry.get("plugin_instances",[]):
			plugin_number+=1;plugin.uid=personal.uid_prefix+"installed_%d"%plugin_number
	var bank=ExpeditionState.new();bank.deserialize({"credits":0});bank.begin_raid(int(prepared.raid_number))
	var op=load("res://scripts/operators.gd").new();op.game=game;op.select(str(prepared.get("operator_id","medic")));game.add_child(op)
	var medicine=load("res://scripts/medicine_action.gd").new();medicine.game=game
	record.merge({"paused":false,"focus_paused":false,"id":id,"state":personal,"expedition":bank,"operators":op,"medicine_action":medicine,"player_pos":Vector2.ZERO,"player_facing":Vector2.RIGHT,"moving":false,"sprinting":false,"cooldown":0.0,"hurt_timer":1.5,"attack_anim":0.0,"reload_timer":0.0,"reload_uid":"","kills":int(prepared.get("kills",0)),"raid_start_kills":int(prepared.get("kills",0)),"raid_number":int(prepared.raid_number),"raid_entry_value":personal.carried_value(),"raid_entry_fee":int(raid_config.fee),"raid_entry_value_known":true,"raid_report":{},"extracting":false,"extraction_progress":0.0,"hazard_timer":0.0,"active_container":"","active_chest":-1,"status":"alive","token":str(prepared.token),"ack_seq":-1,"last_input":Time.get_ticks_msec(),"disconnected_at":0,"receipt_acked":false},true)
	return record
func _set_appearance(id:int):
	var actor:Dictionary=actors[id];var gear:Dictionary={}
	for slot in actor.state.equipped:gear[slot]=actor.state.get_equipped(slot).duplicate(true)
	gear.weapon=actor.state.get_active_weapon().duplicate(true)
	var appearance:Dictionary={"name":members[id].name,"gear":gear,"operator_id":actor.operators.selected_id,"active_weapon_slot":actor.state.active_weapon_slot}
	actor.appearance=appearance;combat.set_appearance(id,appearance)
func _send_world(id:int,reconnect:bool=false):
	_flush_local()
	var players:Array=[]
	for other in actors:players.append({"id":other,"appearance":actors[other].get("appearance",{}),"status":actors[other].status})
	_send({"kind":"world","raid":raid_id,"config":raid_config,"zone":game._snapshot_zone(),"players":players,"self":actors[id].state.serialize(),"self_meta":_actor_meta(id),"reconnect":reconnect,"elapsed":game.raid_elapsed,"relay":game.raid_relay_active,"world_revision":_world_revision},id)
func _receive_world(data:Dictionary):
	if str(data.get("raid",""))!=raid_id or not blocks_local_save():return
	var locked:Dictionary=journal.mark_started(raid_id,resume_token)
	if not locked.get("ok",false):_fail("本地无法提交出击记录，请检查磁盘。 ");return
	combat.start_raid(int(data.config.party));game.in_raid=true;game.raid_tier=tier;game.world_seed=int(data.config.seed);game.raid_uid=raid_id
	game._switch_raid_world(map_id,true);game._restore_zone(data.zone);game._build_navigation()
	_restore_state(data.self);game.raid_elapsed=float(data.elapsed);game.raid_relay_active=bool(data.relay)
	actors.clear()
	for row in data.players:
		var id:int=int(row.id)
		if id==local_peer_id:actors[id]=_capture();actors[id].id=id;actors[id].status=str(row.status)
		else:
			var other=SurvivalState.new();other.reset();actors[id]={"id":id,"state":other,"player_pos":Vector2.ZERO,"status":str(row.status),"operator_state":{}}
		combat.set_appearance(id,row.appearance)
	_apply_meta(data.self_meta);_flush_local();game._refresh_extraction_points();phase="loading";_last_snapshot=-1;_last_sync=0;_snapshot_streams.clear();_client_missiles.clear();_last_world_revision=int(data.world_revision)
	game._snap_field_camera(game.player_pos)
	_send({"kind":"load_ack","raid":raid_id},1);_change()
func _try_begin():
	if _loaded.size()!=actors.size():return
	phase="raid";_phase_deadline=0;_send({"kind":"begin","raid":raid_id});game.hud.close_panels();game.paused=false;_change()
func _abort_launch(reason:String):
	_send({"kind":"abort","message":reason});_abort_local(reason)
func _abort_local(reason:String):
	var result:Dictionary=journal.abort(raid_id,resume_token) if raid_id!="" and not journal.pending().is_empty() else {"ok":true}
	if not result.get("ok",false):
		_fail(reason+" 出击记录未能取消，继续保留装备托管。")
		if not _lose_local("部署中断"):return
		_restore_base(_local_settled_data)
	else:
		if result.has("data"):_restore_base(result.data)
	_cleanup_actors();raid_id="";resume_token="";phase="lobby";game.in_raid=false
	for id in members:members[id].ready=false
	_fail(reason)

var _inventory_hashes:Dictionary={}
var _object_hashes:Dictionary={}
var _sync_serial:int=0
var _local_settled_data:Dictionary={}
var _end_sent:bool=false

func tick(delta:float):
	if not active():return
	transport.poll();_flush_outbox(delta)
	if _leave_deadline>0:
		if Time.get_ticks_msec()>=_leave_deadline:_close_room()
		return
	_ping_timer+=delta
	if _ping_timer>=2:
		_ping_timer=0
		if not is_host and phase!="disconnected":_send({"kind":"ping","at":Time.get_ticks_msec()},1)
	if phase=="lobby":
		_ready_timer+=delta
		if _ready_timer>.4:
			_ready_timer=0
			if members.get(local_peer_id,{}).get("ready",false) and _loadout_signature()!=_loadout_hash:set_ready(false)
		return
	if phase=="loading":
		if is_host and _phase_deadline>0 and Time.get_ticks_msec()>_phase_deadline:_abort_launch("队伍加载超时，未完成的行动已结束。")
		return
	if phase=="disconnected":
		_retry_left-=delta;_retry_timer-=delta
		if _retry_left<=0:_lose_local("连接中断");leave();return
		if _retry_timer<=0:
			_retry_timer=5;_connect_transport(false)
		return
	if not active_raid():return
	_input_timer+=delta
	if _input_timer>=1.0/30.0:
		_input_timer=fmod(_input_timer,1.0/30.0);_input_seq+=1
		var input:Dictionary=_sample_input();input.seq=_input_seq;input.client_time=Time.get_ticks_msec()
		if is_host:_accept_input(local_peer_id,input)
		else:transport.send_message("input",input,1);_inputs[local_peer_id]=input
	if is_host:
		_flush_local();_fixed_accum=minf(_fixed_accum+delta,.1)
		while _fixed_accum>=1.0/60.0:
			_fixed_accum-=1.0/60.0;_server_step(1.0/60.0)
		_snapshot_timer+=delta;_world_timer+=delta
		if _snapshot_timer>=1.0/15.0:_snapshot_timer=fmod(_snapshot_timer,1.0/15.0);_send_snapshots()
		if _world_timer>=.5:_world_timer=0;_sync_world();_sync_inventories();_check_end()
	else:
		if actors.get(local_peer_id,{}).get("status","")=="alive":combat.predict_local(_inputs.get(local_peer_id,{}),minf(delta,.1));_flush_local()
		for projectile in game.projectiles:
			if projectile.get("pos") is Vector2:projectile.pos+=projectile.get("velocity",Vector2.ZERO)*delta
		game.operators.queue_redraw()
	game._tick_effects(delta,is_host)
	game.world.set_player_position(game.player_pos);game._update_interaction()

func _sample_input()->Dictionary:
	if not test_input.is_empty():return test_input.duplicate(true)
	var blocked:bool=game.hud.is_panel_open() or game.focus_paused or actors.get(local_peer_id,{}).get("status","")!="alive"
	var move:=Vector2.ZERO
	if not blocked:move=game.movement_input().rotated(game.camera.rotation)
	var aim:Vector2=(game.get_global_mouse_position()-game.player_pos).normalized()
	return {"move":[move.x,move.y],"aim":[aim.x,aim.y],"fire":not blocked and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),"aiming":not blocked and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),"sprint":not blocked and game.action_held("sprint")}
func _accept_input(id:int,data:Dictionary):
	if not actors.has(id) or actors[id].status!="alive" or not _number(data.get("seq",null)):return
	var seq:int=int(data.get("seq",-1))
	if seq<=int(_inputs.get(id,{}).get("seq",-1)) or seq>2147483640:return
	var move:Vector2=Combat.vector(data.get("move",[])).limit_length(1)
	var aim:Vector2=Combat.vector(data.get("aim",[]),Vector2.RIGHT).normalized()
	_inputs[id]={"move":[move.x,move.y],"aim":[aim.x,aim.y],"fire":bool(data.get("fire",false)),"sprint":bool(data.get("sprint",false)),"aiming":bool(data.get("aiming",false)),"seq":seq,"client_time":int(data.get("client_time",0))}
	actors[id].last_input=Time.get_ticks_msec()
func _server_step(delta:float):
	var previous_applying:bool=applying;applying=true
	_server_tick+=1;game.raid_elapsed+=delta
	for id in live_actor_ids():
		var input:Dictionary=_inputs.get(id,{})
		if Time.get_ticks_msec()-int(actors[id].last_input)>350:input={}
		combat.tick_actor(id,input,delta)
	if not live_actor_ids().is_empty():game._update_enemies(delta);game._tick_projectiles(delta)
	for id in actors.keys():
		if actors[id].status!="alive":continue
		with_actor(id,func():
			if game.state.health<=0:finish_actor(id,false,"阵亡");return
			if game.raid_remaining()<=0:finish_actor(id,false,"行动超时");return
			game.hazard_timer-=delta
			if game.hazard_timer<=0:
				game.hazard_timer=1.5
				for hazard in game.world.raid_hazards:
					if game.player_pos.distance_to(hazard.pos)<float(hazard.radius):game._hurt_player(float(hazard.damage),-1,"vest",0,hazard.pos);break
			if game.extracting:
				if game.player_pos.distance_to(game.extraction_point)>95 or game.state.health<=0 or not game._relay_ready():game.extracting=false;game.extraction_progress=0
				else:
					game.extraction_progress+=delta
					if game.extraction_progress>=5:finish_actor(id,true,"成功撤离")
		)
		if int(actors[id].get("disconnected_at",0))>0 and Time.get_ticks_msec()-int(actors[id].disconnected_at)>60000:finish_actor(id,false,"断线超时")

	applying=previous_applying

func _player_rows()->Array:
	_flush_local();var rows:Array=[]
	for id in actors:
		var a:Dictionary=actors[id];var st:SurvivalState=a.state
		rows.append({"peer_id":id,"player_pos":Combat.wire(a.player_pos),"player_facing":Combat.wire(a.player_facing),"moving":a.moving,"sprinting":a.sprinting,"attack_anim":a.attack_anim,"reload_timer":a.reload_timer,"hurt_timer":a.hurt_timer,"damage_feedback_timer":a.damage_feedback_timer,"health":st.health,"max_health":st.max_health(),"shield":st.shield,"shield_recharge_delay":st.shield_recharge_delay,"stamina":st.stamina,"ack_seq":a.ack_seq,"operator_state":a.operators.serialize(),"status":a.status,"extracting":a.extracting,"extraction_progress":a.extraction_progress,"medicine":dict_medicine(a.medicine_action),"weapon_ammo":ammo_snapshot(st),"shot_reveal":combat.reveal_remaining(id) if combat.has_method("reveal_remaining") else 0.0})
	return rows
func _send_snapshots():
	var rows:Array=_player_rows()
	for id in actors:
		if int(id)==1 or not _actor_to_wire.has(id):continue
		var origin:Vector2=actors[id].player_pos;var enemies:Array=[];var missiles:Array=[]
		for index in range(game.zombies.size()):
			var z:Dictionary=game.zombies[index]
			if z.pos.distance_squared_to(origin)>2200*2200:continue
			enemies.append([index,snappedf(z.pos.x,.1),snappedf(z.pos.y,.1),z.facing.x,z.facing.y,z.health,z.max_health,z.get("shield",0),z.get("shield_max",0),z.get("windup",0),z.get("phase",0),z.get("boss_action","idle"),z.get("leashing",false),z.get("charge_time",0),0,z.get("attack_counter",0),z.get("phase_max",1),z.get("alert",0)])
			var extra:Dictionary={}
			for key in ["shot_dir","aim_point","leap_target","leap_origin","charge_dir"]:
				if z.get(key) is Vector2:extra[key]=Combat.wire(z[key])
			for key in ["leap_left","leap_duration","rush_left","lunge_time","muzzle_flash","burst_left","boss_stage","target_peer_id","ghost_phase","ghost_left","ghost_swing"]:
				if z.has(key):extra[key]=z[key]
			enemies.back().append(extra)
			if enemies.size()>=160:break
		for p in game.projectiles:
			if p.pos.distance_squared_to(origin)>1600*1600:continue
			missiles.append(_visual_wire(p))
			if missiles.size()>=100:break
		var base:Dictionary={"tick":_server_tick,"time":game.raid_elapsed,"raid":raid_id,"relay":game.raid_relay_active}
		_send_snapshot_groups(int(id),base,"players",rows,2)
		_send_snapshot_groups(int(id),base,"enemies",enemies,8)
		for index in range(missiles.size()):missiles[index]._net_index=index
		base.projectile_count=missiles.size()
		_send_snapshot_groups(int(id),base,"projectiles",missiles,8)
		diagnostics.snapshots+=1
func _send_snapshot_groups(id:int,base:Dictionary,field:String,rows:Array,group_size:int):
	if rows.is_empty():_send_snapshot_part(id,base,field,[],0);return
	for offset in range(0,rows.size(),group_size):_send_snapshot_part(id,base,field,rows.slice(offset,offset+group_size),offset)
func _send_snapshot_part(id:int,base:Dictionary,field:String,rows:Array,offset:int):
	var payload:Dictionary=base.duplicate();payload.stream=field+"_%d"%offset;payload[field]=rows
	var packets:Array=codec.pack(payload)
	if packets.size()!=1 or JSON.stringify(packets[0]).to_utf8_buffer().size()>1120:
		if rows.size()>1:
			var half:int=rows.size()/2;_send_snapshot_part(id,base,field,rows.slice(0,half),offset);_send_snapshot_part(id,base,field,rows.slice(half),offset+half)
		return
	transport.send_message("snapshot",packets[0],int(_actor_to_wire[id]))

func _visual_wire(record:Dictionary)->Dictionary:
	var result:Dictionary={}
	for key in ["pos","velocity","direction","origin","center","from","to"]:
		if record.get(key) is Vector2:result[key]=Combat.wire(record[key])
	for key in ["kind","life","max_life","radius","range","width","damage","warmup","delay","angle","speed","length","active","tier","max","inner_radius","max_radius","gap_angle","gap_half","style","warning_label"]:
		if record.has(key) and (record[key] is String or record[key] is float or record[key] is int or record[key] is bool):result[key]=record[key]
	if record.get("color") is Color:result.color=record.color.to_html()
	return result
func _visual_read(record:Dictionary)->Dictionary:
	var result:Dictionary=record.duplicate(true)
	for key in ["pos","velocity","direction","origin","center","from","to"]:
		if result.has(key):result[key]=Combat.vector(result[key])
	if result.has("color"):result.color=Color.from_string(str(result.color),Color.WHITE)
	return result
func _apply_snapshot(data:Dictionary):
	if not active_raid() or str(data.get("raid",""))!=raid_id:return
	var stream:String=str(data.get("stream","all"))
	if int(data.get("tick",-1))<=int(_snapshot_streams.get(stream,-1)):return
	_snapshot_streams[stream]=int(data.tick)
	_last_snapshot=maxi(_last_snapshot,int(data.tick));game.raid_elapsed=maxf(game.raid_elapsed,float(data.time));game.raid_relay_active=bool(data.relay)
	var rows:Array=data.get("players",[])
	if not rows.is_empty():combat.ingest_snapshot(rows,float(data.time))
	for row in rows:
		var id:int=int(row.peer_id)
		if not actors.has(id):continue
		actors[id].status=str(row.status);actors[id].player_pos=Combat.vector(row.player_pos);actors[id].operator_state=row.operator_state
		actors[id].state.health=float(row.health);actors[id].reported_max_health=float(row.max_health)
		if id==local_peer_id:
			game.state.health=float(row.health);game.state.shield=float(row.shield);game.state.shield_recharge_delay=clampf(float(row.get("shield_recharge_delay",0.0)),0.0,SurvivalState.SHIELD_RECHARGE_DELAY);game.state.stamina=float(row.stamina)
			game.reload_timer=float(row.reload_timer);game.hurt_timer=float(row.hurt_timer);game.extracting=bool(row.extracting);game.extraction_progress=float(row.extraction_progress)
			game.operators.deserialize(row.operator_state)
			for ammo in row.get("weapon_ammo",[]):
				var gun:Dictionary=game.state.get_item(str(ammo.get("uid","")))
				if gun.is_empty():continue
				gun.ammo=int(ammo.ammo);gun.ammo_rarity=int(ammo.ammo_rarity)
				if bool(ammo.get("forge_internal_ammo",false)):gun.forge_internal_ammo=true
				else:gun.erase("forge_internal_ammo")
			var m:Dictionary=row.get("medicine",{});game.medicine_action.uid=str(m.get("uid",""));game.medicine_action.item_name=str(m.get("name",""));game.medicine_action.remaining=float(m.get("remaining",0));game.medicine_action.duration=float(m.get("duration",0))
	for row in data.get("enemies",[]):
		var index:int=int(row[0])
		if index<0 or index>=game.zombies.size() or row.size()<18:continue
		var z:Dictionary=game.zombies[index];z.pos=Vector2(row[1],row[2]);z.facing=Vector2(row[3],row[4]);z.health=row[5];z.max_health=row[6];z.shield=row[7];z.shield_max=row[8];z.windup=row[9];z.phase=row[10];z.boss_action=row[11];z.leashing=row[12];z.charge_time=row[13];z.attack_counter=row[15];z.phase_max=row[16];z.alert=row[17]
		if row.size()>18:
			for key in row[18]:z[key]=Combat.vector(row[18][key]) if row[18][key] is Array else row[18][key]
	if data.has("projectiles"):
		for missile in data.projectiles:
			var index:int=int(missile.get("_net_index",0))
			if int(data.tick)>=int(_client_missiles.get(index,{}).get("tick",-1)):_client_missiles[index]={"data":_visual_read(missile),"tick":int(data.tick),"time":float(data.time)}
		for index in _client_missiles.keys():
			if int(index)>=int(data.get("projectile_count",0)) or game.raid_elapsed-float(_client_missiles[index].time)>.3:_client_missiles.erase(index)
		game.projectiles.clear()
		for record in _client_missiles.values():game.projectiles.append(record.data)
	_flush_local()
func _actor_meta(id:int)->Dictionary:
	var a:Dictionary=actors[id];var result:Dictionary={}
	for key in ["kills","raid_start_kills","raid_number","raid_entry_value","raid_entry_value_known","raid_entry_fee","active_container","active_chest","extraction_target_id","extracting","extraction_progress","reload_timer","reload_uid","status"]:result[key]=a.get(key)
	result.player_pos=Combat.wire(a.player_pos);result.player_facing=Combat.wire(a.player_facing);result.extraction_point=Combat.wire(a.extraction_point);result.operator_state=a.operators.serialize()
	return result
func _apply_meta(meta:Dictionary):
	for key in ["kills","raid_start_kills","raid_number","raid_entry_value","raid_entry_value_known","raid_entry_fee","active_container","active_chest","extraction_target_id","extracting","extraction_progress","reload_timer","reload_uid"]:
		if meta.has(key):game.set(key,meta[key])
	for key in ["player_pos","player_facing","extraction_point"]:
		if meta.has(key):game.set(key,Combat.vector(meta[key]))
	if meta.has("operator_state"):game.operators.deserialize(meta.operator_state)
func _restore_state(data:Dictionary):
	# Preserve manual slot placement when a server-confirmed inventory arrives.
	var snapshot:Dictionary=data.duplicate(true);var auto:bool=bool(snapshot.get("auto_organize",true));snapshot.auto_organize=false
	game.state.deserialize(snapshot,"extraction");game.state.auto_organize=auto
	game._bind_state_ui()
func _send_self(id:int,action:int=0,message:String=""):
	_flush_local();_sync_serial+=1;_set_appearance(id)
	var a:Dictionary=actors[id];var payload:Dictionary={"kind":"sync","raid":raid_id,"serial":_sync_serial,"state":a.state.serialize(),"meta":_actor_meta(id),"action":action,"message":message,"appearance":{"id":id,"data":a.appearance}}
	_inventory_hashes[id]=hash([a.state.inventory,a.state.equipped,a.state.buffs,a.medicine_action.uid,a.state.active_weapon_slot])
	if id==local_peer_id:
		if message!="":game.hud.notify(message)
		game._bind_state_ui();game.hud.rebuild_current_panel()
	else:_send(payload,id)
	_send({"kind":"sync","raid":raid_id,"appearance":{"id":id,"data":a.appearance}})
func _receive_sync(data:Dictionary):
	if str(data.get("raid",""))!=raid_id:return
	if data.has("appearance"):
		var look:Dictionary=data.appearance;combat.set_appearance(int(look.id),look.data)
	if data.has("state") and int(data.get("serial",0))>_last_sync:
		_last_sync=int(data.serial);_restore_state(data.state)
		var meta:Dictionary=data.get("meta",{}).duplicate();meta.erase("player_pos");meta.erase("player_facing");_apply_meta(meta);_flush_local()
		if str(data.get("message",""))!="":game.hud.notify(str(data.message))
		if data.get("open",false):game.hud.toggle_panel("loot")
		else:game.hud.rebuild_current_panel()
	if data.has("objects"):
		for row in data.objects:
			var object:Dictionary=game._find_object(str(row.id))
			if object.is_empty() and row.get("dynamic_loot",false):object=game.world.add_loot_bag(str(row.id),Combat.vector(row.pos),row.get("contents",[]),str(row.get("name","队员背包")))
			if not object.is_empty():
				for key in ["contents","looted","searched","items","enemy_recovery_version"]:
					if row.has(key):object[key]=row[key]
		if data.has("drops"):
			game.drops=data.drops
			for drop in game.drops:drop.pos=Combat.vector(drop.pos)
		if data.has("corpses"):
			game.corpses=data.corpses
			for corpse in game.corpses:corpse.pos=Combat.vector(corpse.pos)
		game.world.queue_redraw()
		if game.hud.panel_name in ["loot","inventory"]:game.hud.rebuild_current_panel()
func _sync_inventories():
	_flush_local()
	for id in actors:
		if actors[id].status!="alive":continue
		var a:Dictionary=actors[id];var signature:int=hash([a.state.inventory,a.state.equipped,a.state.buffs,a.medicine_action.uid,a.state.active_weapon_slot])
		if signature!=int(_inventory_hashes.get(id,-1)):_send_self(id)
func _sync_world(force:bool=false):
	var changed_objects:Array=[]
	for object in game.world.objects:
		if object.type!="crate":continue
		for entry in object.get("contents",[]):game._source_key(entry)
		var signature:int=hash([object.get("contents",[]),object.get("looted",false),object.get("searched",false)])
		if not force and int(_object_hashes.get(object.id,-1))==signature:continue
		_object_hashes[object.id]=signature
		var row:Dictionary={"id":object.id,"looted":object.get("looted",false),"searched":object.get("searched",false),"contents":object.get("contents",[]).duplicate(true)}
		if object.get("dynamic_loot",false):row.dynamic_loot=true;row.pos=Combat.wire(object.pos);row.name=object.get("name","战利品背包")
		changed_objects.append(row)
	var d:Array=[];var c:Array=[]
	for drop in game.drops:
		game._source_key(drop)
		var row:Dictionary=drop.duplicate(true);row.pos=Combat.wire(drop.pos);d.append(row)
	for corpse in game.corpses:c.append({"pos":Combat.wire(corpse.pos),"kind":corpse.kind,"angle":corpse.angle})
	var signature:int=hash([d,c]);var extra_changed:bool=signature!=int(_object_hashes.get("__ground",-1));_object_hashes["__ground"]=signature
	if changed_objects.is_empty() and not extra_changed and not force:return
	_world_revision+=1
	_send({"kind":"sync","raid":raid_id,"objects":changed_objects,"drops":d,"corpses":c,"world_revision":_world_revision})

func broadcast_event(event:Dictionary):
	if not host_raid():return
	_send({"kind":"event","event":event})

func request_action(operation:String,args:Array=[])->bool:
	if applying:return false
	if phase in ["loading","disconnected"]:return true
	if not active_raid():return false
	if actors.get(local_peer_id,{}).get("status","")!="alive":return true
	_action_seq+=1
	var data:Dictionary={"kind":"intent","raid":raid_id,"request":_action_seq,"op":operation,"args":args,"container":game.active_container}
	if is_host:_execute_intent(local_peer_id,data)
	else:_send(data,1)
	return true
func _execute_intent(id:int,data:Dictionary):
	if not host_raid() or str(data.get("raid",""))!=raid_id or not actors.has(id) or actors[id].status!="alive":return
	var request:int=int(data.get("request",0));var ledger:Dictionary=_ledgers.get(id,{"last":0,"requests":{}})
	if request<=0:return
	if request<=int(ledger.last):
		diagnostics.replays+=1;_send_self(id,request,"操作已确认，未重复执行。");return
	if request>int(ledger.last)+1024:diagnostics.rejected+=1;return
	ledger.last=request;_ledgers[id]=ledger
	var op:String=str(data.get("op",""));var args:Array=data.get("args",[]) if data.get("args",[]) is Array else []
	if args.size()>6:return
	var known:Dictionary={"use_inventory_item":1,"drop_inventory_item":1,"move_inventory_item":3,"rotate_inventory_item":1,"auto_sort_inventory":0,"unequip_slot":1,"select_weapon_slot":1,"equip_weapon_slot":2,"install_mod":2,"remove_mod":2,"select_ammo_tier":2,"toggle_item_favorite":1,"receive_external_item":5,"store_container_item":4,"take_all_loot":0,"_reload":0,"_quick_use":1,"cancel_medicine":0,"_interact":0,"use_operator_skill":0,"open_container":1,"auto_organize":1}
	known["cycle_lightsaber_mode"]=0
	if not known.has(op) or args.size()!=int(known[op]) or not _valid_args(op,args):diagnostics.rejected+=1;return
	var window:int=Time.get_ticks_msec()/1000
	if int(actors[id].get("intent_window",0))!=window:actors[id].intent_window=window;actors[id].intent_count=0
	actors[id].intent_count=int(actors[id].get("intent_count",0))+1
	if int(actors[id].intent_count)>30:diagnostics.rejected+=1;return
	var message:String=""
	with_actor(id,func():
		applying=true
		game.active_container=str(data.get("container",""))
		if op in ["receive_external_item","store_container_item","take_all_loot"]:
			if (op=="receive_external_item" and args[0]!="loot") or not game._source_accessible("loot"):applying=false;return
		if op=="open_container":
			var object:Dictionary=game._find_object(str(args[0]))
			if str(args[0])==game.GROUND_LOOT:game.active_container=game.GROUND_LOOT
			elif not object.is_empty() and object.type=="crate" and game.player_pos.distance_to(object.pos)<=160 and game._line_clear(game.player_pos,object.pos):game.active_container=str(object.id);game._ensure_container_contents(object);_open_panel_for(id)
		elif op=="_interact":_interact_authoritative(id)
		elif op=="use_operator_skill":
			var input:Dictionary=_inputs.get(id,{})
			var direction:Vector2=Combat.vector(input.get("move",[]));game.operators.activate(direction if direction.length_squared()>.01 else game.player_facing)
		elif op=="auto_organize":game.state.auto_organize=bool(args[0]);game.state.auto_sort()
		else:
			if op in ["move_inventory_item","receive_external_item","store_container_item"]:
				var index:int=1 if op!="receive_external_item" else 2
				if not args[index] is Array or args[index].size()!=2:applying=false;return
				args[index]=Vector2i(int(args[index][0]),int(args[index][1]))
			game.callv(op,args)
		applying=false
	)
	diagnostics.transactions+=1;_send_self(id,request,message);_sync_world()
func _interact_authoritative(id:int):
	var exit:Dictionary=game._nearest_extraction()
	if not exit.is_empty() and game.player_pos.distance_to(exit.pos)<95:
		if game._relay_ready():game.extraction_point=exit.pos;game.extraction_target_id=str(exit.id);game.extracting=true;game.extraction_progress=0
		return
	for drop in game.drops:
		if game.player_pos.distance_to(drop.pos)<65 and game._line_clear(game.player_pos,drop.pos):game.active_container=game.GROUND_LOOT;_open_panel_for(id);return
	var object:Dictionary=game.world.interaction_at(game.player_pos,84)
	if object.is_empty():return
	if object.type=="raid_relay":game.raid_relay_active=true
	elif object.type=="crate":game.active_container=str(object.id);game._ensure_container_contents(object);_open_panel_for(id)
func _open_panel_for(id:int):
	if id==local_peer_id:game.hud.toggle_panel("loot")
	else:
		_flush_local();_sync_serial+=1
		_send({"kind":"sync","raid":raid_id,"serial":_sync_serial,"state":game.state.serialize(),"meta":_actor_meta(id),"open":true},id)

func finish_bound(success:bool,reason:String):
	if host_raid():finish_actor(bound_peer_id,success,reason)
func finish_actor(id:int,success:bool,reason:String):
	if not host_raid() or not actors.has(id) or actors[id].status!="alive":return
	with_actor(id,func():
		game._record_raid_result(success,reason)
		var carried:int=game.state.carried_value()
		var collected:Dictionary=game.expedition.settle_raid(success,game.raid_number,tier,game.state.inventory)
		var protected: Array = game.state.secure_items()
		var retained: int = carried if success else game.state.secure_value()
		var report:Dictionary={"success":success,"kills":game.kills-game.raid_start_kills,"duration":game.raid_elapsed,"earned":0,"banked":0,"lost":carried-retained,"entry_value":game.raid_entry_value,"entry_value_known":true,"entry_fee":game.raid_entry_fee,"net_value":retained-game.raid_entry_value-game.raid_entry_fee,"carried_value":retained,"secure_groups":protected.size(),"new_collections":collected.get("new_collections",[]),"raid":game.raid_number,"map":map_id,"tier":tier,"reason":reason}
		if not success:
			var contents:Array=[]
			for entry in game.state.inventory:
				if game.state.item_is_secured(entry):continue
				var item:Dictionary=entry.duplicate(true);item._container_player_item=true;item.raid_found=0;contents.append(item)
			if not contents.is_empty():game.world.add_loot_bag(raid_id+"_player_%d"%id,game.player_pos,contents,str(members[id].name)+"的遗留背包")
			game.state.inventory=protected
			for slot in game.state.equipped:game.state.equipped[slot]=""
		game.extracting=false;game.extraction_progress=0;game.medicine_action.cancel();actors[id].status="extracted" if success else "dead"
		var history:Dictionary=game.expedition.history[0] if not game.expedition.history.is_empty() else {}
		var receipt:Dictionary={"raid_id":raid_id,"token":actors[id].token,"success":success,"state":game.state.serialize(),"report":report,"history":history,"expedition_deltas":{"collection_log":game.expedition.collection_log.duplicate(true),"collection_discoveries":game.expedition.collection_discoveries.duplicate(true)}}
		_receipts[id]=receipt
	)
	if id==local_peer_id:_commit_receipt(_receipts[id]);actors[id].receipt_acked=_settled_local
	else:_send({"kind":"receipt","receipt":_receipts[id]},id)
	_send_self(id);_sync_world();_broadcast_lobby()
func _commit_receipt(receipt:Dictionary):
	if str(receipt.get("raid_id",""))!=raid_id:return
	var result:Dictionary=journal.settle(raid_id,receipt)
	if not result.get("ok",false):_fail(str(result.get("message","结算写入失败，请保留游戏并重试。")));return
	_settled_local=true;_local_settled_data=result.data;diagnostics.settlements+=1
	game.raid_report=receipt.get("report",{});phase="settlement"
	if actors.has(local_peer_id):actors[local_peer_id].status="extracted" if receipt.get("success",false) else "dead"
	if not is_host:_send({"kind":"receipt_ack","raid":raid_id},1)
	game.hud.notify("个人结算已保存，等待队友撤离。仍在战场中的队友继续行动。")
	_change()
func _check_end():
	if not host_raid():return
	var done:bool=true
	for id in actors:
		if actors[id].status=="alive":done=false
		elif not bool(actors[id].get("receipt_acked",false)) and _receipts.has(id):
			if id==local_peer_id:_commit_receipt(_receipts[id]);actors[id].receipt_acked=_settled_local
			else:_send({"kind":"receipt","receipt":_receipts[id]},id)
			if members[id].get("connected",false):done=false
	if done and not _end_sent:
		_end_sent=true;_send({"kind":"end","raid":raid_id});_end_raid_local()
func _end_raid_local():
	if not _settled_local:return
	var data:Dictionary=_local_settled_data.duplicate(true)
	_cleanup_actors();raid_id="";resume_token="";phase="lobby";_restore_base(data)
	for id in members:members[id].ready=false;members[id].alive=true;members[id].status="整备"
	game.hud.toggle_panel("settlement");_change()
	if is_host:_broadcast_lobby()
func _restore_base(data:Dictionary):
	game.in_raid=false;game.raid_uid="";game.raid_elapsed=0;game.world_seed=42
	game.state=SurvivalState.new();game.state.deserialize(data.get("state",{}),"extraction")
	game.expedition=ExpeditionState.new();game.expedition.deserialize(data.get("expedition",{}))
	game.operators=load("res://scripts/operators.gd").new();game.operators.game=game;game.add_child(game.operators);game.operators.deserialize(data.get("operators",{}));game.operators.reset_combat()
	game.operators.apply_talent_stats()
	game.medicine_action=load("res://scripts/medicine_action.gd").new();game.medicine_action.game=game
	game.raid_report=data.get("raid",{}).get("report",{});game.raid_number=int(data.get("raid",{}).get("number",game.raid_number));game.kills=int(data.get("kills",game.kills))
	game.zone_states=data.get("zones",{}).duplicate(true);game._switch_raid_world("base",false);game._bind_state_ui()
func _cleanup_actors():
	for id in actors:
		var op=actors[id].get("operators")
		if is_instance_valid(op) and op!=game.operators:op.queue_free()
	actors.clear();_inputs.clear();_inventory_hashes.clear();_object_hashes.clear();_prepared.clear();_loaded.clear();_end_sent=false;_last_snapshot=-1;_last_sync=0;_snapshot_streams.clear();_client_missiles.clear()
func _lose_local(reason:String)->bool:
	if raid_id=="" or _settled_local:return true
	if _receipts.has(local_peer_id):
		_commit_receipt(_receipts[local_peer_id])
		return _settled_local
	var pending:Dictionary=journal.pending()
	if pending.is_empty():return false
	if not pending.get("started",false):
		var aborted:Dictionary=journal.abort(raid_id,resume_token)
		if aborted.get("ok",false):_local_settled_data=aborted.data;_settled_local=true
		return _settled_local
	var receipt:Dictionary={"raid_id":raid_id,"token":resume_token,"success":false,"state":game.state.serialize(),"report":{"success":false,"reason":reason,"map":map_id,"tier":tier,"duration":game.raid_elapsed,"new_collections":[],"earned":0,"banked":0,"lost":game.state.carried_value(),"kills":0,"raid":game.raid_number},"expedition_deltas":{}}
	var result:Dictionary=journal.settle(raid_id,receipt)
	if result.get("ok",false):_settled_local=true;_local_settled_data=result.data
	else:_fail("中断行动尚未写入，请检查存档目录后重试退出。")
	return _settled_local
func _disconnected(reason:String):
	if _closing or phase=="offline":return
	if not raid_id.is_empty() and not _settled_local and not is_host:
		phase="disconnected";_retry_left=60 if _retry_left<=0 else _retry_left;_retry_timer=3
		error=reason+"；尝试重连，最多 60 秒。角色仍留在战场。";_change();return
	if not raid_id.is_empty():_lose_local(reason)
	leave();_fail(reason)
func leave():
	if _closing or _leave_deadline>0:return
	if host_raid():
		for id in actors.keys():
			if actors[id].status=="alive":finish_actor(id,false,"房主结束行动")
	if not raid_id.is_empty() and not _settled_local:
		if not is_host:_send({"kind":"leave"},1)
		if not _lose_local("离开队伍"):return
	if not raid_id.is_empty() and members.size()>1:
		# Let reliable receipts and the orderly departure reach the relay before closing ENet.
		_leave_deadline=Time.get_ticks_msec()+2000
		error="正在保存结算并关闭合作房间…";_change();return
	_close_room()
func _close_room():
	_closing=true;_leave_deadline=0
	if not _local_settled_data.is_empty():_restore_base(_local_settled_data)
	_cleanup_actors();transport.close("房主结束房间" if is_host else "离开房间");codec.clear();_outbox.clear();members.clear();_wire_to_actor.clear();_actor_to_wire.clear()
	phase="offline";raid_id="";resume_token="";is_host=false;local_peer_id=1;bound_peer_id=1;_settled_local=false;_local_settled_data.clear();_closing=false
	game.in_raid=false;_change()
	if quit_after_leave:game.get_tree().quit()

func recover_interrupted_save()->bool:
	var bound:Dictionary=journal.bind(game.save_path)
	if not bound.get("ok",false):return true
	var pending:Dictionary=journal.pending()
	if pending.is_empty():return true
	var id:String=str(pending.raid_id);var token:String=str(pending.token)
	var result:Dictionary
	if not pending.get("started",false):result=journal.abort(id,token)
	else:result=journal.settle(id,{"token":token,"success":false,"state":pending.carried_state,"report":{"success":false,"reason":"上次合作行动中断","new_collections":[],"earned":0,"banked":0,"lost":0,"kills":0,"duration":0,"raid":0,"map":"dam","tier":"normal"},"expedition_deltas":{}})
	if not result.get("ok",false):game.hud.notify("上次合作行动记录无法恢复，原文件保持不变。");return false
	game.hud.notify("已恢复基地。上次未开始的合作行动已退款；已开始的中断行动按撤离失败处理。")
	return true

func dict_medicine(medicine)->Dictionary:
	var result:Dictionary=medicine.progress();result.uid=medicine.uid;return result
func ammo_snapshot(st:SurvivalState)->Array:
	var result:Array=[]
	for slot in ["weapon","secondary"]:
		var gun:Dictionary=st.get_equipped(slot)
		if gun.is_empty():continue
		var record:Dictionary={"uid":gun.uid,"ammo":gun.get("ammo",0),"ammo_rarity":gun.get("ammo_rarity",0)}
		if bool(gun.get("forge_internal_ammo",false)):record.forge_internal_ammo=true
		result.append(record)
	return result

func _valid_args(op:String,args:Array)->bool:
	return Validation.valid_intent(op,args)

func _number(value)->bool:
	return (value is int or value is float) and is_finite(float(value)) and absf(float(value))<9007199254740991.0
func _valid_message(data:Dictionary)->bool:
	if not data.get("kind") is String:return false
	for key in ["request","at","ms","raid_number","kills","id","serial","elapsed","world_revision","party","fee","seed"]:
		if data.has(key) and not _number(data[key]):return false
	for key in ["raid","name","operator_id","resume","token","op","container","map_id","tier","message"]:
		if data.has(key) and (not data[key] is String or str(data[key]).length()>1024):return false
	for key in ["state","self","self_meta","config","zone","meta","receipt","event","appearance"]:
		if data.has(key) and not data[key] is Dictionary:return false
	for key in ["args","members","players","objects","drops","corpses"]:
		if data.has(key) and not data[key] is Array:return false
	return true
