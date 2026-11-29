class_name CoopTransport
extends Node
## ENet transport only. Logical IDs and validated JSON envelopes; no RPC or game state.
signal room_ready(info:Dictionary)
signal member_joined(id:int)
signal member_left(id:int,reason:String)
signal message_received(sender_id:int,channel:String,payload:Dictionary)
signal disconnected(reason:String)
signal connection_failed(reason:String)
const Protocol=preload("res://scripts/net/coop_protocol.gd")
const MAX_PACKET_BYTES:int=Protocol.MAX_PACKET_BYTES
const PROTOCOL_VERSION:String=Protocol.VERSION
var _peer:ENetMultiplayerPeer
var _mode:String=""
var _ready:bool=false
var _local_id:int=0
var _room_code:String=""
var _secret:String=""
var _members:Array=[]
var _raw_members:Dictionary={}
var _pending:Dictionary={}
var _rates:Dictionary={}
var _last_seen:Dictionary={}
var _request:Dictionary={}
var _started:int=0
var _hello_sent:bool=false
var _last_ping:int=0
var _sequence:int=0
var _received_sequence:Dictionary={}
var _queue:Array=[]
var _impairment:Dictionary={"latency":0,"jitter":0,"loss":0.0}
var _test_rng:=RandomNumberGenerator.new()
var _reliable_due:int=0
var _stats:Dictionary={"sent":0,"received":0,"sent_bytes":0,"received_bytes":0,"rejected":0,"test_dropped":0}
var _closing:bool=false
var _peer_events:Array=[]
var _links:Dictionary={}

func _process(_delta:float)->void:poll()
func _exit_tree()->void:close("离开房间")
func room_info()->Dictionary:
	return {"local_id":_local_id,"host_id":1,"members":_members.duplicate(),"room_code":_room_code,"join_secret":_secret,"ready":_ready,"mode":_mode}
func stats()->Dictionary:
	var result:Dictionary=_stats.duplicate(true);result.pending=_pending.size();result.members=_members.duplicate();result.mode=_mode
	return result
func configure_test_impairment(latency_ms:int=0,jitter_ms:int=0,loss:float=0.0,seed_value:int=1)->void:
	_impairment={"latency":clampi(latency_ms,0,3000),"jitter":clampi(jitter_ms,0,1000),"loss":clampf(loss,0,0.9)};_test_rng.seed=seed_value
func host_direct(port:int,secret:String="")->Error:
	close("切换连接")
	if port<1 or port>65535:return ERR_INVALID_PARAMETER
	_secret=secret if not secret.is_empty() else Protocol.secret()
	if not Protocol.valid_secret(_secret):return ERR_INVALID_PARAMETER
	_mode="direct_host";_peer=ENetMultiplayerPeer.new()
	var error:Error=_peer.create_server(port,12,4)
	if error!=OK:_peer=null;_mode="";return error
	_connect_signals();_local_id=1;_members=[1];_ready=true;_room_code="DIRECT";_started=Time.get_ticks_msec()
	room_ready.emit(room_info());return OK
func join_direct(address:String,port:int,secret:String)->Error:
	return _connect(address,port,"direct_client",{"op":"direct","secret":secret})
func host_relay(address:String,port:int,secret:String="")->Error:
	return _connect(address,port,"relay_host",{"op":"create","secret":secret if not secret.is_empty() else Protocol.secret()})
func join_relay(address:String,port:int,room_code:String,secret:String)->Error:
	return _connect(address,port,"relay_client",{"op":"join","room":room_code.strip_edges().to_upper(),"secret":secret})
func _connect(address:String,port:int,mode:String,request:Dictionary)->Error:
	close("切换连接")
	if address.strip_edges().is_empty() or address.length()>253 or port<1 or port>65535 or not Protocol.valid_secret(str(request.secret)):return ERR_INVALID_PARAMETER
	_mode=mode;_request=request.duplicate(true);_secret=str(request.secret);_peer=ENetMultiplayerPeer.new()
	var error:Error=_peer.create_client(address.strip_edges(),port,4)
	if error!=OK:_peer=null;_mode="";return error
	_connect_signals();_started=Time.get_ticks_msec();return OK
func _connect_signals()->void:
	# ENet emits inside its C++ poll loop. Closing/freeing it from that callback
	# invalidates the native iteration; defer all mutations until poll returns.
	_peer.peer_connected.connect(func(raw:int):_peer_events.append({"connected":true,"id":raw,"link":_peer.get_peer(raw)}))
	_peer.peer_disconnected.connect(func(raw:int):_peer_events.append({"connected":false,"id":raw}))
func _peer_connected(raw:int,link:ENetPacketPeer)->void:
	if link==null or link.get_state()!=ENetPacketPeer.STATE_CONNECTED:return
	_links[raw]=link
	var now:int=Time.get_ticks_msec();_last_seen[raw]=now;_rates[raw]={}
	if _mode=="direct_host":_pending[raw]=now
func _peer_disconnected(raw:int)->void:
	if _closing:return
	_links.erase(raw)
	if _mode!="direct_host":_finish("主机或中继连接已断开",not _ready);return
	_pending.erase(raw);_last_seen.erase(raw);_rates.erase(raw)
	if not _raw_members.has(raw):return
	var logical:int=int(_raw_members[raw]);_raw_members.erase(raw);_members.erase(logical)
	_clear_sender(logical)
	_broadcast_members("left",logical,"成员断开连接");member_left.emit(logical,"成员断开连接")
func close(reason:String="离开房间")->void:
	if _peer!=null and _peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		var packet:Dictionary=Protocol.envelope("closed" if _mode=="direct_host" else "leave");packet.reason=reason.left(120)
		if _mode=="direct_host":
			for raw in _raw_members:_send_now(int(raw),packet,0)
		else:_send_now(1,packet,0)
	_reset()
func _reset()->void:
	_closing=true
	if _peer!=null:_peer.close()
	_peer=null;_ready=false;_local_id=0;_mode="";_room_code="";_secret="";_members.clear();_raw_members.clear();_pending.clear();_rates.clear();_last_seen.clear();_queue.clear();_request.clear();_hello_sent=false;_received_sequence.clear();_sequence=0;_reliable_due=0;_last_ping=0;_links.clear();_peer_events.clear()
	_closing=false
func _finish(reason:String,failed:bool=false)->void:
	_reset()
	if failed:connection_failed.emit(reason)
	else:disconnected.emit(reason)
func send_message(channel:String,payload:Dictionary,target_id:int=0)->bool:
	if not _ready or not Protocol.CHANNELS.has(channel):return false
	if _local_id!=1 and target_id not in [0,1]:return false
	if _local_id==1 and target_id!=0 and (target_id==1 or target_id not in _members):return false
	var packet:Dictionary=Protocol.envelope("data");packet.channel=channel;packet.payload=payload;packet.target=target_id;packet.seq=_sequence+1
	if Protocol.encode(packet).is_empty():return false
	_sequence+=1
	if _mode=="direct_host":
		packet.sender=1
		for raw in _raw_members:
			if target_id==0 or int(_raw_members[raw])==target_id:_schedule(int(raw),packet,int(Protocol.CHANNELS[channel]))
	else:_schedule(1,packet,int(Protocol.CHANNELS[channel]))
	return true
func _schedule(raw:int,packet:Dictionary,channel:int)->void:
	if channel>=2 and _test_rng.randf()<float(_impairment.loss):_stats.test_dropped+=1;return
	var delay:int=maxi(0,int(_impairment.latency)+_test_rng.randi_range(-int(_impairment.jitter),int(_impairment.jitter)))
	if delay==0:_send_now(raw,packet,channel);return
	var due:int=Time.get_ticks_msec()+delay
	if channel in [0,1]:due=maxi(due,_reliable_due+1);_reliable_due=due
	_queue.append({"raw":raw,"packet":packet.duplicate(true),"channel":channel,"due":due})
func _send_now(raw:int,packet:Dictionary,channel:int)->bool:
	if _peer==null or _peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:return false
	if _mode=="direct_host" and raw not in _last_seen:return false
	if not _links.has(raw) or _links[raw].get_state()!=ENetPacketPeer.STATE_CONNECTED:return false
	var bytes:PackedByteArray=Protocol.encode(packet)
	if bytes.is_empty():return false
	_peer.set_target_peer(raw);_peer.transfer_channel=channel;_peer.transfer_mode=Protocol.mode_for(channel)
	var ok:bool=_peer.put_packet(bytes)==OK
	if ok:_stats.sent+=1;_stats.sent_bytes+=bytes.size()
	return ok
func poll()->void:
	if _peer==null:return
	var now:int=Time.get_ticks_msec()
	_peer.poll()
	if _peer==null:return
	var events:Array=_peer_events.duplicate();_peer_events.clear()
	for event in events:
		if _peer==null:return
		if event.connected:_peer_connected(int(event.id),event.link)
		else:_peer_disconnected(int(event.id))
	if _peer==null:return
	if _peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:_finish("无法连接或连接已断开",not _ready);return
	if not _hello_sent and _mode!="direct_host" and _peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		var hello:Dictionary=Protocol.envelope("hello");hello.merge(_request);_send_now(1,hello,0);_hello_sent=true
	if not _ready and now-_started>Protocol.HANDSHAKE_MS:_finish("连接或入房验证超时",true);return
	var processed:int=0
	while _peer!=null and _peer.get_available_packet_count()>0 and processed<512:
		var raw:int=_peer.get_packet_peer();var channel:int=_peer.get_packet_channel();var mode:int=_peer.get_packet_mode();var bytes:PackedByteArray=_peer.get_packet();processed+=1
		# Application ENet packet payload only: excludes UDP/IP/ENet headers/retries.
		_stats.received_bytes+=bytes.size()
		var packet:Dictionary=Protocol.decode(bytes)
		if not _rates.has(raw):_rates[raw]={}
		var authenticated:bool=_raw_members.has(raw) if _mode=="direct_host" else _ready
		if not Protocol.allow_rate(_rates[raw],bytes.size(),now,_mode!="direct_host",authenticated,_mode=="relay_host") or not Protocol.valid_wire(packet,channel,mode):
			_reject(raw,"协议不匹配或数据包无效");continue
		_last_seen[raw]=now;_stats.received+=1
		if _mode=="direct_host":_receive_direct(raw,packet)
		else:_receive_server(packet)
	if _peer==null:return
	for entry in _queue.duplicate():
		if now>=int(entry.due):_queue.erase(entry);_send_now(int(entry.raw),entry.packet,int(entry.channel))
	for raw in _pending.keys():
		if now-int(_pending[raw])>Protocol.HANDSHAKE_MS:_reject(int(raw),"入房验证超时")
	if _ready and now-_last_ping>=3000:
		_last_ping=now
		if _mode!="direct_host":_send_now(1,Protocol.envelope("ping"),0)
	for raw in _last_seen.keys():
		if now-int(_last_seen[raw])>Protocol.IDLE_MS:
			if _mode=="direct_host":_reject(int(raw),"连接超时")
			else:_finish("主机或中继连接超时");return
func _reject(raw:int,reason:String)->void:
	_stats.rejected+=1
	if _mode!="direct_host":_finish(reason,not _ready);return
	var packet:Dictionary=Protocol.envelope("reject");packet.reason=reason;_send_now(raw,packet,0)
	if _peer!=null:_peer.disconnect_peer(raw)
	_peer_disconnected(raw)
func _receive_direct(raw:int,packet:Dictionary)->void:
	var type:String=str(packet.type)
	if not _raw_members.has(raw):
		if type!="hello" or str(packet.get("op",""))!="direct" or not packet.get("secret") is String or str(packet.get("secret","")).sha256_text()!=_secret.sha256_text():_reject(raw,"入房口令错误");return
		if _members.size()>=4:_reject(raw,"房间已满，最多四人");return
		var logical:int=2
		while logical in _members:logical+=1
		_raw_members[raw]=logical;_members.append(logical);_pending.erase(raw)
		var welcome:Dictionary=Protocol.envelope("welcome");welcome.id=logical;welcome.members=_members.duplicate();welcome.room="DIRECT"
		_send_now(raw,welcome,0);_broadcast_members("joined",logical,"");member_joined.emit(logical);return
	if type=="ping":_send_now(raw,Protocol.envelope("pong"),0);return
	if type=="leave":_reject(raw,"成员离开");return
	if type!="data" or packet.has("sender") or int(packet.get("target",0)) not in [0,1]:_reject(raw,"不允许伪造来源或向其他成员发送");return
	_deliver(int(_raw_members[raw]),packet)
func _broadcast_members(event:String,logical:int,reason:String)->void:
	var packet:Dictionary=Protocol.envelope("members");packet.members=_members.duplicate();packet.event=event;packet.id=logical;packet.reason=reason
	for raw in _raw_members:_send_now(int(raw),packet,0)
func _receive_server(packet:Dictionary)->void:
	match str(packet.type):
		"welcome":
			if _ready:_finish("重复入房响应");return
			var id:int=int(packet.get("id",0));var members:Array=_read_members(packet.get("members",[]))
			if id<1 or id>4 or id not in members or 1 not in members:_finish("房间成员数据无效",true);return
			if (_mode=="relay_host" and id!=1) or (_mode!="relay_host" and id==1):_finish("主机身份验证失败",true);return
			_local_id=id;_members=members.duplicate();_room_code=str(packet.get("room",""));_ready=true;room_ready.emit(room_info())
		"members":
			if not _ready:return
			var members:Array=_read_members(packet.get("members",[]))
			if _local_id not in members or 1 not in members:_finish("房间成员数据无效");return
			var old:Array=_members.duplicate();_members=members.duplicate()
			for id in _members:
				if id not in old:member_joined.emit(int(id))
			for id in old:
				if id not in _members:_clear_sender(int(id));member_left.emit(int(id),str(packet.get("reason","成员离开")))
		"data":
			if not _ready:return
			var sender:int=int(packet.get("sender",0))
			# A reliable membership notice may arrive after an unreliable first input.
			if sender not in _members or sender==_local_id or (_local_id!=1 and sender!=1):_stats.rejected+=1;return
			_deliver(sender,packet)
		"reject":_finish(str(packet.get("reason","入房失败")),not _ready)
		"closed":_finish(str(packet.get("reason","主机已关闭房间")),not _ready)
		"pong":pass
		_:_finish("不支持的服务器消息",not _ready)
func _deliver(sender:int,packet:Dictionary)->void:
	var channel:String=str(packet.channel);var key:String=str(sender)+":"+channel;var sequence:int=int(packet.get("seq",0))
	if sequence<=0 or sequence<=int(_received_sequence.get(key,0)):return
	_received_sequence[key]=sequence
	message_received.emit(sender,channel,packet.payload.duplicate(true))
func _clear_sender(sender:int)->void:
	for channel in Protocol.CHANNELS:_received_sequence.erase(str(sender)+":"+str(channel))
func _read_members(value)->Array:
	var result:Array=[]
	if not value is Array or value.size()>4:return result
	for member in value:
		if (not member is int and not member is float) or float(member)!=floorf(float(member)):return []
		var id:int=int(member)
		if id<1 or id>4 or id in result:return []
		result.append(id)
	return result
