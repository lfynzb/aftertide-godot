extends RefCounted
## Shared wire format: JSON only. Never call bytes_to_var / get_var on network data.
const VERSION:String="hw-coop-40-1"
const MAX_PACKET_BYTES:int=32768
const MAX_MEMBERS:int=4
const MAX_DEPTH:int=16
const MAX_NODES:int=12000
const CHANNELS:Dictionary={"action":1,"input":2,"snapshot":3}
const HANDSHAKE_MS:int=8000
const IDLE_MS:int=18000
const CONTROL:int=0

static func secret()->String:return Crypto.new().generate_random_bytes(16).hex_encode()
static func valid_secret(value:String)->bool:return value.length()>=4 and value.to_utf8_buffer().size()<=128
static func mode_for(channel:int)->int:return MultiplayerPeer.TRANSFER_MODE_RELIABLE if channel in [0,1] else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
static func encode(packet:Dictionary)->PackedByteArray:
	var budget:Array=[MAX_NODES]
	if not _safe_value(packet,0,budget):return PackedByteArray()
	var result:PackedByteArray=JSON.stringify(packet).to_utf8_buffer()
	return result if result.size()<=MAX_PACKET_BYTES else PackedByteArray()
static func decode(bytes:PackedByteArray)->Dictionary:
	if bytes.size()<2 or bytes.size()>MAX_PACKET_BYTES:return {}
	# Reject excessive nesting before entering the JSON parser, including mixed arrays/objects.
	var depth:int=0;var quoted:bool=false;var escaped:bool=false
	for byte in bytes:
		if quoted:
			if escaped:escaped=false
			elif byte==92:escaped=true
			elif byte==34:quoted=false
		elif byte==34:quoted=true
		elif byte in [91,123]:
			depth+=1
			if depth>MAX_DEPTH:return {}
		elif byte in [93,125]:
			depth-=1
			if depth<0:return {}
	if quoted or depth!=0:return {}
	var json:=JSON.new()
	if json.parse(bytes.get_string_from_utf8())!=OK or not json.data is Dictionary:return {}
	var data:Dictionary=json.data;var budget:Array=[MAX_NODES]
	if not _safe_value(data,0,budget):return {}
	return data
static func _safe_value(value,depth:int,budget:Array)->bool:
	budget[0]-=1
	if depth>MAX_DEPTH or int(budget[0])<0:return false
	if value is Dictionary:
		for key in value:
			if (not key is String and not key is StringName) or str(key).length()>128 or not _safe_value(value[key],depth+1,budget):return false
		return true
	if value is Array:
		for child in value:
			if not _safe_value(child,depth+1,budget):return false
		return true
	if value is String or value is StringName:return str(value).to_utf8_buffer().size()<=MAX_PACKET_BYTES
	if value is float:return is_finite(value)
	return value==null or value is bool or value is int
static func envelope(kind:String)->Dictionary:return {"v":VERSION,"type":kind}
static func valid_wire(packet:Dictionary,channel:int,mode:int)->bool:
	if str(packet.get("v",""))!=VERSION:return false
	if packet.get("type") is not String:return false
	if str(packet.type)=="data":
		var name:String=str(packet.get("channel",""))
		if not _integer(packet.get("seq"),1,9007199254740991):return false
		if packet.has("target") and not _integer(packet.target,0,4):return false
		if packet.has("sender") and not _integer(packet.sender,1,4):return false
		return CHANNELS.has(name) and int(CHANNELS[name])==channel and mode==mode_for(channel) and packet.get("payload") is Dictionary
	if channel!=CONTROL or mode!=MultiplayerPeer.TRANSFER_MODE_RELIABLE:return false
	match packet.type:
		"hello":
			if not packet.get("op") is String or packet.op not in ["direct","create","join"] or not packet.get("secret") is String:return false
			return valid_secret(packet.secret) and (not packet.has("room") or _text(packet.room,16))
		"welcome":return _integer(packet.get("id"),1,4) and _members(packet.get("members")) and _text(packet.get("room"),16)
		"members":return _members(packet.get("members")) and _integer(packet.get("id"),1,4) and packet.get("event") is String and packet.event in ["joined","left"] and _text(packet.get("reason",""),120)
		"ping","pong":return true
		"reject","closed","leave":return _text(packet.get("reason",""),120)
	return false
static func _text(value,maximum:int)->bool:return value is String and value.length()<=maximum
static func _members(value)->bool:
	if not value is Array or value.is_empty() or value.size()>MAX_MEMBERS:return false
	var seen:Dictionary={}
	for id in value:
		if not _integer(id,1,4) or seen.has(int(id)):return false
		seen[int(id)]=true
	return true
static func _integer(value,minimum:int,maximum:int)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and float(value)>=minimum and float(value)<=maximum

static func allow_rate(record:Dictionary,bytes:int,now:int,host:bool=false,authenticated:bool=true,relay_aggregate:bool=false)->bool:
	if now-int(record.get("window",0))>=1000:record.window=now;record.packets=0;record.bytes=0
	record.packets=int(record.get("packets",0))+1;record.bytes=int(record.get("bytes",0))+bytes
	var packets:int=1200 if host else 360
	var bandwidth:int=2097152 if host else 1048576
	# Only a room host receiving from its relay uses this: three separately limited clients.
	if host and relay_aggregate:bandwidth=3145728
	if not authenticated:packets=16;bandwidth=65536
	return bytes>=0 and int(record.packets)<=packets and int(record.bytes)<=bandwidth
