extends Node
## Bounded ENet room router. The game host (logical 1), not this router, owns gameplay.
const Protocol=preload("res://scripts/net/coop_protocol.gd")
const MAX_ROOMS:int=32
const MAX_CONNECTIONS:int=160
const MAX_PER_IP:int=16
const MAX_ROOMS_PER_IP:int=4
const MAX_TRACKED_IPS:int=2048
var peer:ENetMultiplayerPeer
var rooms:Dictionary={}
var clients:Dictionary={}
var admissions:Dictionary={}
var counters:Dictionary={"accepted":0,"rejected":0,"forwarded":0,"rooms_created":0,"host_closed":0,"stale_targets":0}
var _last_cleanup:int=0
var _peer_events:Array=[]

func start(port:int=28740,bind_address:String="*")->Error:
	if peer!=null:return ERR_ALREADY_IN_USE
	peer=ENetMultiplayerPeer.new();peer.set_bind_ip(bind_address)
	var error:Error=peer.create_server(port,MAX_CONNECTIONS,4)
	if error!=OK:peer=null;return error
	peer.peer_connected.connect(func(id:int):_peer_events.append({"connected":true,"id":id,"link":peer.get_peer(id)}))
	peer.peer_disconnected.connect(func(id:int):_peer_events.append({"connected":false,"id":id}))
	return OK
func stop()->void:
	if peer!=null:peer.close()
	peer=null;clients.clear();rooms.clear();_peer_events.clear()
func _exit_tree()->void:stop()
func _process(_delta:float)->void:poll()
func _connected(id:int,link:ENetPacketPeer)->void:
	if peer==null:return
	if link==null or link.get_state()!=ENetPacketPeer.STATE_CONNECTED:return
	var address:String=link.get_remote_address();var now:int=Time.get_ticks_msec()
	if not admissions.has(address) and admissions.size()>=MAX_TRACKED_IPS:
		counters.rejected+=1;peer.disconnect_peer(id);return
	if not admissions.has(address):admissions[address]={"window":now,"count":0}
	var admission:Dictionary=admissions[address]
	if now-int(admission.window)>60000:admission.window=now;admission.count=0
	admission.count+=1
	var existing:int=0
	for client in clients.values():
		if client.address==address:existing+=1
	clients[id]={"address":address,"connected":now,"seen":now,"room":"","logical":0,"rate":{},"link":link}
	if existing>=MAX_PER_IP or int(admission.count)>120:_reject(id,"连接数量过多，请稍后重试")
func _disconnected(id:int)->void:
	if not clients.has(id):return
	var room_code:String=str(clients[id].room);var logical:int=int(clients[id].logical)
	clients.erase(id)
	if not rooms.has(room_code):return
	var room:Dictionary=rooms[room_code]
	if logical==1:
		counters.host_closed+=1;rooms.erase(room_code)
		var survivors:Array=room.members.keys()
		for raw in survivors:
			if int(raw)==id or not clients.has(raw):continue
			var closed:Dictionary=Protocol.envelope("closed");closed.reason="主机已断开，房间关闭";_send(int(raw),closed,0)
			clients[raw].room="";clients[raw].logical=0
			if clients[raw].link.get_state()==ENetPacketPeer.STATE_CONNECTED:peer.disconnect_peer(int(raw))
		return
	room.members.erase(id);_members(room_code,"left",logical,"成员断开连接")
func _reject(id:int,reason:String)->void:
	counters.rejected+=1
	var packet:Dictionary=Protocol.envelope("reject");packet.reason=reason;_send(id,packet,0)
	if peer!=null and clients.has(id):peer.disconnect_peer(id)
	_disconnected(id)
func _send(id:int,packet:Dictionary,channel:int)->bool:
	if peer==null or not clients.has(id):return false
	if clients[id].link.get_state()!=ENetPacketPeer.STATE_CONNECTED:return false
	var bytes:PackedByteArray=Protocol.encode(packet)
	if bytes.is_empty():return false
	peer.set_target_peer(id);peer.transfer_channel=channel;peer.transfer_mode=Protocol.mode_for(channel)
	return peer.put_packet(bytes)==OK
func poll()->void:
	if peer==null:return
	peer.poll()
	var events:Array=_peer_events.duplicate();_peer_events.clear()
	for event in events:
		if event.connected:_connected(int(event.id),event.link)
		else:_disconnected(int(event.id))
	if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:return
	var now:int=Time.get_ticks_msec();var processed:int=0
	while peer.get_available_packet_count()>0 and processed<2048:
		var id:int=peer.get_packet_peer();var channel:int=peer.get_packet_channel();var mode:int=peer.get_packet_mode();var bytes:PackedByteArray=peer.get_packet();processed+=1
		if not clients.has(id):continue
		var client:Dictionary=clients[id]
		if not Protocol.allow_rate(client.rate,bytes.size(),now,int(client.logical)==1,int(client.logical)>0):_reject(id,"发送速率超出限制");continue
		var packet:Dictionary=Protocol.decode(bytes)
		if not Protocol.valid_wire(packet,channel,mode):_reject(id,"协议版本或数据包格式不匹配");continue
		client.seen=now;counters.accepted+=1
		if str(client.room).is_empty():
			if packet.type!="hello":_reject(id,"必须先完成入房验证")
			else:_hello(id,packet)
			continue
		match str(packet.type):
			"ping":_send(id,Protocol.envelope("pong"),0)
			"leave":
				peer.disconnect_peer(id);_disconnected(id)
			"data":_route(id,packet,channel)
			_:_reject(id,"已入房，不能重复握手或发送管理命令")
	if now-_last_cleanup<1000:return
	_last_cleanup=now
	for id in clients.keys():
		var client:Dictionary=clients[id]
		if (str(client.room).is_empty() and now-int(client.connected)>Protocol.HANDSHAKE_MS) or now-int(client.seen)>Protocol.IDLE_MS:_reject(int(id),"连接超时")
	for address in admissions.keys():
		if now-int(admissions[address].window)>60000:admissions.erase(address)
func _new_code()->String:
	const ALPHABET:String="23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
	for attempt in range(64):
		var random:PackedByteArray=Crypto.new().generate_random_bytes(8);var code:String=""
		for index in range(8):code+=ALPHABET[int(random[index])%ALPHABET.length()]
		if not rooms.has(code):return code
	return ""
func _hello(id:int,packet:Dictionary)->void:
	if not packet.get("secret") is String:_reject(id,"入房口令无效");return
	var password:String=str(packet.get("secret",""))
	if not Protocol.valid_secret(password):_reject(id,"入房口令无效");return
	var op:String=str(packet.get("op",""));var room_code:String=str(packet.get("room","")).to_upper();var logical:int=1
	if op=="create":
		var hosted:int=0
		for room in rooms.values():
			if room.address==clients[id].address:hosted+=1
		if rooms.size()>=MAX_ROOMS or hosted>=MAX_ROOMS_PER_IP:_reject(id,"中继房间已满，请稍后重试");return
		room_code=_new_code()
		if room_code.is_empty():_reject(id,"暂时无法创建房间");return
		rooms[room_code]={"host":id,"members":{},"password_hash":password.sha256_text(),"address":clients[id].address}
		counters.rooms_created+=1
	elif op=="join":
		if not rooms.has(room_code) or str(rooms[room_code].password_hash)!=password.sha256_text():_reject(id,"房间码或口令错误");return
		var used:Array=rooms[room_code].members.values()
		if used.size()>=Protocol.MAX_MEMBERS:_reject(id,"房间已满，最多四人");return
		logical=2
		while logical in used:logical+=1
	else:_reject(id,"不支持的入房操作");return
	clients[id].room=room_code;clients[id].logical=logical;rooms[room_code].members[id]=logical
	var welcome:Dictionary=Protocol.envelope("welcome");welcome.id=logical;welcome.room=room_code;welcome.members=rooms[room_code].members.values()
	_send(id,welcome,0);_members(room_code,"joined",logical,"")
func _members(code:String,event:String,logical:int,reason:String)->void:
	if not rooms.has(code):return
	var packet:Dictionary=Protocol.envelope("members");packet.members=rooms[code].members.values();packet.event=event;packet.id=logical;packet.reason=reason
	for id in rooms[code].members:_send(int(id),packet,0)
func _route(id:int,packet:Dictionary,channel:int)->void:
	var client:Dictionary=clients[id];var room:Dictionary=rooms.get(str(client.room),{})
	if room.is_empty() or packet.has("sender") or not packet.get("target",0) is float and not packet.get("target",0) is int:_reject(id,"来源或目标无效");return
	var sender:int=int(client.logical);var target:int=int(packet.get("target",0));var destinations:Array=[]
	if sender==1:
		# The host may have queued snapshots/actions before a member's leave notice
		# arrives. A now-vacant legal logical ID is stale routing, not source spoofing.
		# valid_wire already rejects targets outside 0..4. Never kick the room host.
		if target!=0 and target not in room.members.values():counters.stale_targets+=1;return
		for raw in room.members:
			if int(raw)!=id and (target==0 or int(room.members[raw])==target):destinations.append(raw)
	else:
		if target not in [0,1]:_reject(id,"客户端只能向主机发送游戏数据");return
		destinations.append(room.host)
	var forwarded:Dictionary=Protocol.envelope("data");forwarded.sender=sender;forwarded.channel=str(packet.channel);forwarded.seq=packet.get("seq",0);forwarded.payload=packet.payload
	for raw in destinations:
		if _send(int(raw),forwarded,channel):counters.forwarded+=1
