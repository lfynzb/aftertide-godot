class_name CoopCodec
extends RefCounted
## Safe game-state codec. Explicit value tags only; never deserialize engine Objects.
const RAW_LIMIT:int=4194304
const BINARY_LIMIT:int=RAW_LIMIT+65536
const PIECE_CHARS:int=24000
const PIECE_LIMIT:int=256
const GROUPS_PER_SENDER:int=2
const TIMEOUT_MS:int=10000
const RECENT_MS:int=120000
const MAX_DEPTH:int=32
const MAX_NODES:int=300000
const TAG:String="__hw_coop_value__"
var last_error:String=""
var _groups:Dictionary={}
var _recent:Dictionary={}
var _counter:int=0
var _nonce:String=Crypto.new().generate_random_bytes(8).hex_encode()

func pack(payload:Dictionary)->Array[Dictionary]:
	last_error="";var budget:Array=[MAX_NODES]
	var safe=_encode_value(payload,0,budget)
	if not last_error.is_empty():return []
	var raw:PackedByteArray=JSON.stringify(safe).to_utf8_buffer()
	if raw.size()>RAW_LIMIT:last_error="消息原始数据超过 4MiB";return []
	if not _valid_json_depth(raw):last_error="消息 JSON 嵌套过深";return []
	var binary:PackedByteArray=raw.compress(FileAccess.COMPRESSION_ZSTD)
	if binary.is_empty() or binary.size()>BINARY_LIMIT:last_error="压缩数据无效或超限";return []
	var encoded:String=Marshalls.raw_to_base64(binary);var count:int=ceili(float(encoded.length())/PIECE_CHARS)
	if count<1 or count>PIECE_LIMIT:last_error="分片数量超限";return []
	_counter+=1;var id:String=_nonce+"_"+str(_counter);var result:Array[Dictionary]=[]
	for index in range(count):result.append({"kind":"chunk","id":id,"index":index,"count":count,"raw_bytes":raw.size(),"data":encoded.substr(index*PIECE_CHARS,PIECE_CHARS)})
	return result

func feed(sender:int,chunk:Dictionary)->Dictionary:
	last_error="";var now:int=Time.get_ticks_msec();_expire(now)
	if sender<1 or sender>4:return _error("发送者无效")
	var id_value=chunk.get("id",null)
	if not id_value is String or id_value.length()<1 or id_value.length()>64:return _error("分片标识无效")
	var id:String=str(id_value)
	for character in id:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-":return _error("分片标识无效")
	var key:String=str(sender)+":"+id
	if _recent.has(key):return _error("重复或已终止的消息")
	if not chunk.get("kind") is String or str(chunk.kind)!="chunk":return _reject(key,"未知分片格式",now)
	for field in ["index","count","raw_bytes"]:
		var number=chunk.get(field,null)
		if (not number is int and not number is float) or not is_finite(float(number)) or float(number)!=floorf(float(number)):return _reject(key,"分片数值无效",now)
	var index:int=int(chunk.index);var count:int=int(chunk.count);var raw_bytes:int=int(chunk.raw_bytes);var data=chunk.get("data",null)
	if count<1 or count>PIECE_LIMIT or index<0 or index>=count or raw_bytes<2 or raw_bytes>RAW_LIMIT:return _reject(key,"分片大小或数量超限",now)
	if not data is String or data.is_empty() or data.length()>PIECE_CHARS or data.length()%4!=0:return _reject(key,"分片编码长度无效",now)
	if index<count-1 and data.length()!=PIECE_CHARS:return _reject(key,"中间分片长度无效",now)
	var padding:bool=false
	for character in data:
		if character=="=":padding=true
		elif padding or not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+/":return _reject(key,"分片编码字符无效",now)
	if ("=" in data and index!=count-1) or data.ends_with("==="):return _reject(key,"分片填充无效",now)
	if not _groups.has(key):
		var active:int=0
		for existing in _groups.values():
			if int(existing.sender)==sender:active+=1
		if active>=GROUPS_PER_SENDER:return _error("同一成员同时接收的消息过多")
		_groups[key]={"sender":sender,"started":now,"count":count,"raw_bytes":raw_bytes,"parts":{},"characters":0}
	var group:Dictionary=_groups[key]
	if int(group.count)!=count or int(group.raw_bytes)!=raw_bytes:return _reject(key,"同标识分片描述冲突",now)
	if group.parts.has(index):
		if group.parts[index]!=data.to_ascii_buffer():return _reject(key,"重复分片内容冲突",now)
		return {"complete":false,"payload":{},"error":""}
	# ASCII buffers avoid retaining four-byte-per-codepoint Strings for all groups.
	group.parts[index]=data.to_ascii_buffer();group.characters+=data.length()
	if int(group.characters)>ceili(float(BINARY_LIMIT)/3.0)*4:return _reject(key,"压缩消息总量超限",now)
	if group.parts.size()<count:return {"complete":false,"payload":{},"error":""}
	var pieces:PackedStringArray=[]
	for position in range(count):pieces.append(group.parts[position].get_string_from_utf8())
	var binary:PackedByteArray=Marshalls.base64_to_raw("".join(pieces))
	_groups.erase(key);_remember(key,now)
	if binary.is_empty() or binary.size()>BINARY_LIMIT:return _error("压缩消息无效")
	# Fixed destination size, validated before decompression: no unbounded expansion API.
	var raw:PackedByteArray=binary.decompress(raw_bytes,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=raw_bytes:return _error("消息解压大小不匹配")
	if not _valid_json_depth(raw):return _error("消息 JSON 嵌套过深或结构无效")
	var parser:=JSON.new()
	if parser.parse(raw.get_string_from_utf8())!=OK or not parser.data is Dictionary:return _error("消息 JSON 解析失败")
	var budget:Array=[MAX_NODES];var restored=_decode_value(parser.data,0,budget)
	if not last_error.is_empty() or not restored is Dictionary:return _error(last_error if not last_error.is_empty() else "消息根必须是字典")
	return {"complete":true,"payload":restored,"error":""}

func clear_sender(sender:int)->void:
	for key in _groups.keys():
		if int(_groups[key].sender)==sender:_groups.erase(key)
	for key in _recent.keys():
		if str(key).begins_with(str(sender)+":"):_recent.erase(key)
func clear()->void:_groups.clear();_recent.clear();last_error=""
func stats()->Dictionary:
	_expire(Time.get_ticks_msec());var characters:int=0
	for group in _groups.values():characters+=int(group.characters)
	return {"groups":_groups.size(),"recent":_recent.size(),"buffered_characters":characters}
func _expire(now:int)->void:
	for key in _groups.keys():
		if now-int(_groups[key].started)>TIMEOUT_MS:_groups.erase(key);_remember(str(key),now)
	for key in _recent.keys():
		if now-int(_recent[key])>RECENT_MS:_recent.erase(key)
func _remember(key:String,now:int)->void:
	_recent[key]=now
	# One hostile member cannot evict another member's replay guard.
	var prefix:String=key.get_slice(":",0)+":";var same_sender:Array=[]
	for existing in _recent:
		if str(existing).begins_with(prefix):same_sender.append(existing)
	while same_sender.size()>128:_recent.erase(same_sender.pop_front())
func _reject(key:String,message:String,now:int)->Dictionary:
	_groups.erase(key);_remember(key,now);return _error(message)
func _error(message:String)->Dictionary:
	last_error=message;return {"complete":false,"payload":{},"error":message}
func _budget(depth:int,budget:Array)->bool:
	budget[0]-=1
	if depth>MAX_DEPTH or int(budget[0])<0:last_error="消息结构过深或节点过多";return false
	return true
func _encode_value(value,depth:int,budget:Array):
	if not _budget(depth,budget):return null
	if value is Vector2 or value is Vector2i:
		if not is_finite(float(value.x)) or not is_finite(float(value.y)):last_error="向量数值无效";return null
		return {TAG:"Vector2i" if value is Vector2i else "Vector2","value":[value.x,value.y]}
	if value is Color:
		for component in [value.r,value.g,value.b,value.a]:
			if not is_finite(component):last_error="颜色数值无效";return null
		return {TAG:"Color","value":[value.r,value.g,value.b,value.a]}
	if value is Dictionary:
		if value.has(TAG):last_error="消息使用了保留的网络类型标签";return null
		var result:Dictionary={}
		for key in value:
			if (not key is String and not key is StringName) or str(key).length()>256:last_error="字典键必须是短字符串";return null
			result[str(key)]=_encode_value(value[key],depth+1,budget)
			if not last_error.is_empty():return null
		return result
	if value is Array:
		var result:Array=[]
		for child in value:
			result.append(_encode_value(child,depth+1,budget))
			if not last_error.is_empty():return null
		return result
	if value is String or value is StringName:
		if str(value).length()>RAW_LIMIT:last_error="字符串过长";return null
		return str(value)
	if value is float and not is_finite(value):last_error="不允许非有限数值";return null
	if value==null or value is bool or value is int or value is float:return value
	last_error="不支持的网络类型："+str(typeof(value));return null
func _decode_value(value,depth:int,budget:Array):
	if not _budget(depth,budget):return null
	if value is Dictionary:
		if value.has(TAG):
			var kind:String=str(value[TAG]);var components=value.get("value",null);var expected:int=4 if kind=="Color" else 2
			if kind not in ["Vector2","Vector2i","Color"] or value.size()!=2 or not components is Array or components.size()!=expected:last_error="网络类型标签无效";return null
			for component in components:
				if (not component is float and not component is int) or not is_finite(float(component)) or absf(float(component))>3.402823466e38:last_error="网络类型分量无效";return null
			if kind=="Vector2":return Vector2(float(components[0]),float(components[1]))
			if kind=="Color":return Color(float(components[0]),float(components[1]),float(components[2]),float(components[3]))
			for component in components:
				if float(component)!=floorf(float(component)) or float(component)<-2147483648 or float(component)>2147483647:last_error="整数向量超限";return null
			return Vector2i(int(components[0]),int(components[1]))
		var result:Dictionary={}
		for key in value:
			if not key is String or key.length()>256:last_error="字典键无效";return null
			result[key]=_decode_value(value[key],depth+1,budget)
			if not last_error.is_empty():return null
		return result
	if value is Array:
		var result:Array=[]
		for child in value:
			result.append(_decode_value(child,depth+1,budget))
			if not last_error.is_empty():return null
		return result
	if value is float and not is_finite(value):last_error="数值无效";return null
	if value==null or value is String or value is bool or value is int or value is float:return value
	last_error="未知数据类型";return null
func _valid_json_depth(bytes:PackedByteArray)->bool:
	var depth:int=0;var quoted:bool=false;var escaped:bool=false
	for byte in bytes:
		if quoted:
			if escaped:escaped=false
			elif byte==92:escaped=true
			elif byte==34:quoted=false
		elif byte==34:quoted=true
		elif byte in [91,123]:depth+=1
		elif byte in [93,125]:depth-=1
		if depth<0 or depth>MAX_DEPTH:return false
	return not quoted and depth==0
