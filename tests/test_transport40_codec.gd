extends SceneTree
const Codec=preload("res://scripts/net/coop_codec.gd")
const Protocol=preload("res://scripts/net/coop_protocol.gd")
var checks:int=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("CODEC40 "+label)
func _initialize():call_deferred("run")
func finish_payload(receiver,packets:Array,sender:int=1)->Dictionary:
	var result:Dictionary={}
	for packet in packets:result=receiver.feed(sender,JSON.parse_string(JSON.stringify(packet)))
	return result
func malformed_chunk(raw:PackedByteArray,id:String="badraw")->Dictionary:
	return {"kind":"chunk","id":id,"index":0,"count":1,"raw_bytes":raw.size(),"data":Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD))}
func run():
	var started:int=Time.get_ticks_msec();var writer:=Codec.new();var reader:=Codec.new()
	var payload:Dictionary={"kind":"initial","pos":Vector2(1.25,-24.5),"cell":Vector2i(-2147483648,2147483647),"color":Color(.1,.2,.3,.4),"nested":[{"zombie":Vector2(12,16),"attrs":{"value":.12,"name":"中文😀"}}],"name":&"safe"}
	var packets:Array=writer.pack(payload);check(not packets.is_empty(),"pack full primitive/vector/color state")
	var result:Dictionary=finish_payload(reader,packets)
	check(result.complete and result.error.is_empty(),"complete compressed JSON state")
	check(result.payload.pos==payload.pos and result.payload.cell==payload.cell,"Vector2 and signed Vector2i exact")
	check(result.payload.color.is_equal_approx(payload.color) and result.payload.nested[0].zombie==Vector2(12,16),"Color and nested vectors restored")
	check(reader.stats().groups==0,"complete group released")
	check(not reader.feed(1,packets[0]).complete and not reader.last_error.is_empty(),"complete message replay never emitted twice")
	# Incompressible text exercises multiple large transport-safe pieces, out of order.
	var random_bytes:PackedByteArray=Crypto.new().generate_random_bytes(220000)
	var large:Dictionary={"kind":"initial","noise":Marshalls.raw_to_base64(random_bytes),"actors":[]}
	for i in range(900):large.actors.append({"id":"enemy_"+str(i),"pos":Vector2(i*10,i*7),"hp":100.5,"item":{"id":"m4a1","upgrade":25,"attachments":{"optic":"scope_8x"}}})
	packets=writer.pack(large);check(packets.size()>8,"real multi-piece world payload")
	for packet in packets:
		var envelope:Dictionary=Protocol.envelope("data");envelope.channel="action";envelope.payload=packet;envelope.target=1;envelope.seq=1
		check(not Protocol.encode(envelope).is_empty(),"chunk envelope within actual 32KiB wire limit "+str(packet.index))
	var second:Dictionary=reader.feed(2,packets[1]);check(not second.complete and second.error.is_empty(),"out-of-order first fragment accepted")
	check(reader.feed(2,packets[1]).error.is_empty() and reader.stats().groups==1,"same duplicate fragment uses no extra group")
	for i in range(packets.size()-1,-1,-1):
		result=reader.feed(2,packets[i])
		if result.complete:break
	check(result.complete and result.payload.noise==large.noise and result.payload.actors.size()==900,"all large data reassembled exactly")
	check(result.payload.actors[899].pos==large.actors[899].pos,"large reconstructed vector survives")
	var a:Array=writer.pack(large);var b:Array=writer.pack(large);var c:Array=writer.pack(large)
	reader.clear();reader.feed(1,a[0]);reader.feed(1,b[0]);check(not reader.feed(1,c[0]).error.is_empty(),"third concurrent group denied")
	check(reader.feed(2,c[0]).error.is_empty(),"independent sender may use own group")
	reader.clear_sender(1);check(reader.stats().groups==1,"member disconnect clears only its groups")
	reader.clear();check(reader.stats().groups==0,"room teardown clears all buffers")
	reader.feed(1,a[0]);var conflict:Dictionary=a[0].duplicate(true);conflict.data="A".repeat(conflict.data.length())
	check(not reader.feed(1,conflict).error.is_empty() and reader.stats().groups==0,"conflicting duplicate atomically aborts group")
	check(not reader.feed(1,a[0]).error.is_empty(),"aborted ID cannot restart immediately")
	reader.clear();reader.feed(1,a[0]);conflict=a[1].duplicate(true);conflict.raw_bytes+=1
	check(not reader.feed(1,conflict).error.is_empty(),"same ID inconsistent raw size rejected")
	reader.clear();reader.feed(1,a[0])
	for group in reader._groups.values():group.started=Time.get_ticks_msec()-Codec.TIMEOUT_MS-1
	check(reader.stats().groups==0 and not reader.feed(1,a[1]).error.is_empty(),"ten-second timeout releases and tombstones group")
	for field in ["count","index","raw_bytes","data","id","kind"]:
		for bad in [null,true,[],{},-1,1.5]:
			var malformed:Dictionary=writer.pack({"x":1})[0];malformed[field]=bad
			check(not reader.feed(1,malformed).error.is_empty(),"invalid metadata "+field+" "+str(bad))
	for pair in [["count",257],["count",0],["raw_bytes",Codec.RAW_LIMIT+1],["data","A".repeat(24004)],["data","ab$c"],["data","===A"],["id","bad/path"]]:
		var malformed:Dictionary=writer.pack({"x":1})[0];malformed[pair[0]]=pair[1]
		check(not reader.feed(1,malformed).error.is_empty(),"limit guard "+str(pair[0])+" "+str(pair[1]).left(20))
	for sender in [-1,0,5,999]:check(not reader.feed(sender,writer.pack({"x":1})[0]).error.is_empty(),"invalid logical sender "+str(sender))
	for value in [Node.new(),Vector3.ONE,Callable(),INF,NAN,PackedByteArray([1])]:
		check(writer.pack({"bad":value}).is_empty() and not writer.last_error.is_empty(),"never encodes Objects/unapproved value type "+str(typeof(value)))
		if value is Node:value.free()
	check(writer.pack({"too_large":"x".repeat(Codec.RAW_LIMIT)}).is_empty(),"original size limit checked before compressible bomb")
	check(writer.pack({Codec.TAG:"Object","script":"evil.gd"}).is_empty(),"reserved type tags cannot be supplied by encoder callers")
	var malformed_raw:Array=['{"__hw_coop_value__":"Object","value":[1,2]}','{"x":{"__hw_coop_value__":"Vector2i","value":[1.5,2]}}','{"x":{"__hw_coop_value__":"Vector2","value":["x",2]}}','{"x":{"__hw_coop_value__":"Vector2","value":[1e300,2]}}','{"x":'+"[".repeat(40)+"0"+"]".repeat(40)+"}","[]"]
	for i in range(malformed_raw.size()):check(not reader.feed(1,malformed_chunk(str(malformed_raw[i]).to_utf8_buffer(),"invalid_json_"+str(i))).error.is_empty(),"unsafe decoded JSON rejected "+str(i))
	# A misdeclared raw length cannot allocate beyond the bounded destination.
	var wrong:Dictionary=malformed_chunk('{"safe":1}'.to_utf8_buffer(),"raw_length");wrong.raw_bytes=120
	check(not reader.feed(1,wrong).error.is_empty(),"declared raw length verified exactly")
	var report:Dictionary={"checks":checks,"failures":failures,"large_chunks":packets.size(),"elapsed_ms":Time.get_ticks_msec()-started,"formal_save_io":false}
	var file:=FileAccess.open("/tmp/transport40-codec.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print("CODEC40 ",checks," checks ",failures.size()," failures");quit(0 if failures.is_empty() else 1)
