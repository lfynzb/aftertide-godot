extends SceneTree
const P=preload("res://scripts/net/coop_protocol.gd")
const T=preload("res://scripts/net/coop_transport.gd")
var checks:int=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error(label)
func _initialize():call_deferred("run")
func run():
	var original:Dictionary={"v":P.VERSION,"type":"data","channel":"action","payload":{"string":"测试😀","ints":[1,-2,0],"bool":true,"nothing":null,"nested":{"value":1.25}},"seq":1}
	check(P.decode(P.encode(original))==JSON.parse_string(JSON.stringify(original)),"JSON primitive roundtrip")
	for value in [Vector2.ONE,Node.new(),PackedByteArray([1,2]),INF,NAN]:
		check(P.encode({"bad":value}).is_empty(),"no object/variant/nonfinite encode "+str(typeof(value)))
		if value is Node:value.free()
	check(P.decode(var_to_bytes({"unsafe":"not json"})).is_empty(),"Godot variant wire format never decoded")
	for text in ["{", "[]", "null", "\"x\"", '{"a":NaN}', '{"a":Infinity}', "[".repeat(1000)+"]".repeat(1000), "{".repeat(40000)]:check(P.decode(text.to_utf8_buffer()).is_empty(),"bad JSON rejected length "+str(text.length()))
	check(P.encode({"x":"a".repeat(P.MAX_PACKET_BYTES)}).is_empty(),"oversized encode rejected")
	var packet:Dictionary=P.envelope("hello")
	packet.op="direct";packet.secret="test-secret"
	check(P.valid_wire(packet,0,MultiplayerPeer.TRANSFER_MODE_RELIABLE),"control on reliable channel zero")
	check(not P.valid_wire(packet,1,MultiplayerPeer.TRANSFER_MODE_RELIABLE),"control cannot enter action channel")
	packet.v="old";check(not P.valid_wire(packet,0,MultiplayerPeer.TRANSFER_MODE_RELIABLE),"version mismatch")
	for control in [{"type":"welcome","id":1,"members":[1,2],"room":"DIRECT"},{"type":"members","id":2,"members":[1,2],"event":"joined","reason":""}]:
		control.v=P.VERSION;check(P.valid_wire(control,0,P.mode_for(0)),"valid control "+str(control.type))
		for key in control:
			if key in ["v","type"]:continue
			for bad in [null,true,{},[],1.5]:
				var malformed:Dictionary=control.duplicate(true);malformed[key]=bad
				check(not P.valid_wire(malformed,0,P.mode_for(0)),"typed control "+str(control.type)+" "+str(key)+" "+str(bad))
	for channel in P.CHANNELS:
		var number:int=int(P.CHANNELS[channel]);var message:Dictionary=P.envelope("data");message.channel=channel;message.payload={};message.seq=1
		check(P.valid_wire(message,number,P.mode_for(number)),"declared channel matches "+channel)
		check(not P.valid_wire(message,0,P.mode_for(number)),"channel spoof denied "+channel)
	for key in ["seq","target","sender"]:
		for bad in [null,true,{},[],"1",1.5,INF,-1]:
			var message:Dictionary=P.envelope("data");message.channel="action";message.payload={};message.seq=1;message[key]=bad
			check(not P.valid_wire(message,1,P.mode_for(1)),"numeric envelope type guarded "+key+str(bad))
	var secret:String=P.secret();check(secret.length()==32 and secret!=P.secret(),"cryptographic unique default join secret")
	check(P.valid_secret(secret) and not P.valid_secret("") and not P.valid_secret("x".repeat(129)),"secret bounds")
	var rate:Dictionary={}
	for index in range(360):check(P.allow_rate(rate,100,1000),"bounded rate accepted "+str(index))
	check(not P.allow_rate(rate,100,1000),"excess packets rejected")
	check(P.allow_rate(rate,100,2001),"next rate window recovers")
	check(not P.allow_rate({},1048577,1000),"client bandwidth bounded")
	var host_rate:Dictionary={}
	for index in range(1200):check(P.allow_rate(host_rate,1200,1000,true),"authenticated host MTU snapshot packet "+str(index))
	check(not P.allow_rate(host_rate,1200,1000,true),"host 1201st packet rejected")
	check(not P.allow_rate({},2097153,1000,true),"host byte cap remains 2MiB")
	check(P.allow_rate({},3145728,1000,true,true,true),"relay host can receive three separately limited 1MiB streams")
	check(not P.allow_rate({},3145729,1000,true,true,true),"relay aggregated inbound still bounded at 3MiB")
	check(not P.allow_rate({},65537,1000,true,false,true),"aggregate flag never raises unauthenticated budget")
	var pending:Dictionary={}
	for index in range(16):check(P.allow_rate(pending,100,1000,true,false),"unverified connection handshake allowance "+str(index))
	check(not P.allow_rate(pending,100,1000,true,false),"unverified connection cannot claim host allowance")
	check(not P.allow_rate({},65537,1000,false,false),"unverified byte cap 64KiB")
	var transport:=T.new();check(not transport.send_message("action",{}),"offline send rejected");check(transport.join_direct("",1,"abcd")==ERR_INVALID_PARAMETER,"invalid address rejected");check(transport.host_direct(0)==ERR_INVALID_PARAMETER,"invalid port rejected");transport.free()
	var report:Dictionary={"checks":checks,"failures":failures};var f:=FileAccess.open("/tmp/transport40-protocol.json",FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close()
	print("TRANSPORT40_PROTOCOL ",checks," checks ",failures.size()," failures");quit(0 if failures.is_empty() else 1)
