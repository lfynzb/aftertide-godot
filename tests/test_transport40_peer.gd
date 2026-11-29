extends SceneTree
const T=preload("res://scripts/net/coop_transport.gd")
const P=preload("res://scripts/net/coop_protocol.gd")
const Codec=preload("res://scripts/net/coop_codec.gd")
var codec=Codec.new()
var transport
var options:Dictionary={}
var report:Dictionary={"ready":false,"actions":[],"acks":[],"inputs":0,"snapshots":0,"joined":[],"left":[],"failure":"","disconnected":"","sender_errors":0,"large_received":0,"large_ack":false,"codec_errors":[],"stale_target_packets":0}
var started:int=0
var ready_at:int=0
var last_input:int=0
var last_snapshot:int=0
var sent_actions:bool=false
var ending:bool=false
var raw_attack:bool=false
func _initialize():call_deferred("run")
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:options[arg.substr(2).get_slice("=",0)]=arg.substr(arg.find("=")+1)
	started=Time.get_ticks_msec();transport=T.new();root.add_child(transport)
	transport.room_ready.connect(_ready_room);transport.message_received.connect(_message)
	transport.member_joined.connect(func(id):report.joined.append(id))
	transport.member_left.connect(_member_left)
	transport.connection_failed.connect(func(reason):report.failure=reason;finish())
	transport.disconnected.connect(func(reason):report.disconnected=reason;finish())
	if options.has("latency"):transport.configure_test_impairment(int(options.latency),int(options.get("jitter",0)),float(options.get("loss",0)),42)
	var mode:String=options.get("mode","direct");var role:String=options.get("role","client");var port:int=int(options.get("port",28740));var secret:String=options.get("secret","test-secret-40");var error:Error
	if role=="host":error=transport.host_direct(port,secret) if mode=="direct" else transport.host_relay("127.0.0.1",port,secret)
	else:error=transport.join_direct("127.0.0.1",port,secret) if mode=="direct" else transport.join_relay("127.0.0.1",port,options.get("room",""),secret)
	if error!=OK:report.failure="start_error_"+str(error);finish()
	elif options.get("attack","")=="version":transport._request.v="invalid-40"
	elif options.get("attack","")=="hello_type":transport._request.secret=true
func _member_left(id:int,reason:String):
	report.left.append({"id":id,"reason":reason})
	if options.get("mode","")!="relay" or options.get("role","")!="host":return
	# Reproduce packets queued before a leave notice, reaching relay after removal.
	# Raw transmission intentionally bypasses the host's already updated member list.
	for channel in ["action","snapshot"]:
		var packet:Dictionary=P.envelope("data");packet.channel=channel;packet.payload={"stale_target":true};packet.target=id
		transport._sequence+=1;packet.seq=transport._sequence
		_raw(packet,int(P.CHANNELS[channel]));report.stale_target_packets+=1
func _ready_room(info:Dictionary):
	report.ready=true;report.info=info;ready_at=Time.get_ticks_msec()
	if options.has("ready-file"):
		var f:=FileAccess.open(options["ready-file"],FileAccess.WRITE);f.store_string(JSON.stringify(info));f.close()
func _message(sender:int,channel:String,payload:Dictionary):
	if options.get("role","")=="host":
		if sender<2 or sender>4:report.sender_errors+=1
		if channel=="action":
			if payload.get("kind","")=="chunk":
				var decoded:Dictionary=codec.feed(sender,payload)
				if not decoded.error.is_empty():report.codec_errors.append(decoded.error)
				if decoded.complete:
					report.large_received+=1
					transport.send_message("action",{"large_ack":decoded.payload.pos==Vector2(123.25,-45.5) and str(decoded.payload.noise).length()>300000},sender)
				return
			report.actions.append({"sender":sender,"tag":payload.get("tag",""),"index":payload.get("index",-1)})
			transport.send_message("action",{"ack":payload.get("index",-1),"tag":payload.get("tag","")},sender)
		if channel=="input":report.inputs+=1
	else:
		if sender!=1:report.sender_errors+=1
		if channel=="action":
			if payload.has("large_ack"):report.large_ack=bool(payload.large_ack)
			else:report.acks.append(int(payload.get("ack",-1)))
		if channel=="snapshot":report.snapshots+=1
func _process(_delta:float)->bool:
	if transport==null or ending:return false
	var now:int=Time.get_ticks_msec();var host:bool=options.get("role","")=="host"
	if report.ready:
		if not host and not sent_actions:
			sent_actions=true
			if options.get("attack","") in ["spoof","target","oversize","variant","badseq"]:
				var packet:Dictionary=P.envelope("data");packet.channel="action";packet.payload={"evil":true};packet.seq=1;packet.target=1
				if options.attack=="spoof":packet.sender=1
				elif options.attack=="target":packet.target=3
				elif options.attack=="badseq":packet.seq={"value":1}
				if options.attack=="oversize":_raw_bytes(PackedByteArray("x".repeat(32769).to_utf8_buffer()),1)
				elif options.attack=="variant":_raw_bytes(var_to_bytes({"type":"Object","class":"Node"}),1)
				else:_raw(packet,1)
			else:
				for index in range(10):transport.send_message("action",{"index":index,"tag":options.get("tag","client")})
				if options.get("large","")=="yes":
					var pieces:Array=codec.pack({"pos":Vector2(123.25,-45.5),"noise":Marshalls.raw_to_base64(Crypto.new().generate_random_bytes(240000))})
					for piece in pieces:transport.send_message("action",piece)
		if host and now-last_snapshot>40:
			last_snapshot=now;transport.send_message("snapshot",{"tick":now,"pos":[10,20]})
		elif not host and now-last_input>25 and options.get("attack","").is_empty():
			last_input=now;transport.send_message("input",{"tick":now,"move":[1,0],"tag":options.get("tag","")})
		var leave_after:float=float(options.get("leave-after",0))
		if leave_after>0 and now-ready_at>leave_after*1000.0:finish();return false
	if options.has("close-file") and FileAccess.file_exists(options["close-file"]):finish();return false
	if now-started>float(options.get("timeout",25))*1000.0:report.failure="worker_timeout";finish()
	return false
func _raw(packet:Dictionary,channel:int=0):_raw_bytes(JSON.stringify(packet).to_utf8_buffer(),channel)
func _raw_bytes(bytes:PackedByteArray,channel:int):
	if transport._peer==null:return
	transport._peer.set_target_peer(1);transport._peer.transfer_channel=channel;transport._peer.transfer_mode=P.mode_for(channel);transport._peer.put_packet(bytes)
func finish():
	if ending:return
	ending=true
	if transport!=null:report.stats=transport.stats();transport.close()
	report.elapsed_ms=Time.get_ticks_msec()-started
	if options.has("out"):
		var f:=FileAccess.open(options.out,FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print("PEER40_RESULT ",JSON.stringify(report));quit()
