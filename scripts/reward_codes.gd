class_name RewardCodes
extends RefCounted
## Offline, deterministic reward phrases. Caesar substitution + base32 is an
## encoding, not server-side security. The checksum catches mistyped codes.
const ALPHABET:String="ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
const PREFIX:String="GW41"
const MAX_COINS:int=2000000000
const MAX_CARDS:int=10000
const HIDDEN_SKIN_VARIANTS := {"akm_vulcan":"halo","scar_prism":"diamond","awm_dragon":"dragon","mp5_venom":"toxin","ksg_starlace":"wing","barrett_sunforge":"sun_crown","m249_aurora":"aurora_loom"}
const Cars := preload("res://scripts/car_collectibles.gd")
const VEHICLE_PREFIX := "GW86-CAR-"
const PUBLIC_PACKAGES := {
	"GW86-CHIP-GOLD":{"kind":"gold_car_chip","name":"金色强化芯片补给"},
	"GW86-CHIP-RED":{"kind":"red_car_chip","name":"红色强化芯片补给"},
	"GW86-MELEE":{"kind":"melee_bundle","name":"全近战补给包"},
}
const TEST_PACKAGES := {
	"TEST86-CARS":{"kind":"test_cars","title":"全车辆测试包","description":"补齐汽车模型和参赛车辆。金色和红色强化芯片各补足 99 枚。"},
	"TEST86-MELEE":{"kind":"test_melee","title":"全近战测试包","description":"补齐全近战，五把首领专属武器各备一把 +50。"},
}
static var _public_codes: Dictionary = {}

static func generate(kind:String,amount:int=0,series:String="",variant:String="")->Dictionary:
	if kind=="vehicle":
		var code := _vehicle_code(series)
		if not series.begins_with("car_") or not public_codes().has(code):return {"ok":false,"message":"请选择有效的汽车型号。"}
		return _package_code(code)
	for code: String in PUBLIC_PACKAGES:
		if PUBLIC_PACKAGES[code].kind==kind:return _package_code(code)
	var phrase:String=""
	match kind:
		"currency":
			if amount<1 or amount>MAX_COINS:return {"ok":false,"message":"金币数量需为1–20亿的整数。"}
			phrase="get_coin_%d"%amount
		"protection":
			if amount<1 or amount>MAX_CARDS:return {"ok":false,"message":"保护卡数量需为1–10000的整数。"}
			phrase="baohuquan%d"%amount
		"skin":
			if not valid_skin(series,variant):return {"ok":false,"message":"请选择有效的枪皮款式。"}
			phrase="skin_"+series+"_"+variant
		_:return {"ok":false,"message":"无效奖励类型。"}
	var body:String=_base32(_shift(phrase,1).to_utf8_buffer())
	var packed:String=body+_checksum(phrase)
	var groups:PackedStringArray=[]
	for index in range(0,packed.length(),5):groups.append(packed.substr(index,5))
	return {"ok":true,"code":PREFIX+"-"+"-".join(groups),"phrase":phrase,"kind":kind,"amount":amount,"series":series,"variant":variant,"key":"phrase41:"+phrase}

static func valid_skin(series:String,variant:String)->bool:
	return HIDDEN_SKIN_VARIANTS.has(series) and variant in ["red","orange","yellow","green","cyan","blue","violet",HIDDEN_SKIN_VARIANTS.get(series,"")]

static func decode(raw:String)->Dictionary:
	if raw.length()>180:return {"ok":false,"message":"兑换码过长。"}
	var normalized:=raw.strip_edges().to_upper()
	if public_codes().has(normalized):return _package_code(normalized)
	var code:String=normalized.replace("-","").replace(" ","").replace("\n","").replace("\r","").replace("\t","")
	if not code.begins_with(PREFIX) or code.length()<PREFIX.length()+11:return {"ok":false,"message":"兑换码格式无效。"}
	var packed:String=code.substr(PREFIX.length());var body:String=packed.left(-10);var checksum:String=packed.right(10)
	var decoded:PackedByteArray=_unbase32(body)
	if decoded.is_empty() or _base32(decoded)!=body:return {"ok":false,"message":"兑换码字符无效。"}
	var phrase:String=_shift(decoded.get_string_from_utf8(),-1)
	if _checksum(phrase)!=checksum:return {"ok":false,"message":"兑换码校验失败，请重新复制完整代码。"}
	var result:Dictionary={}
	if phrase.begins_with("get_coin_"):
		var number:String=phrase.trim_prefix("get_coin_")
		if number.is_valid_int():result=generate("currency",number.to_int())
	elif phrase.begins_with("baohuquan"):
		var number:String=phrase.trim_prefix("baohuquan")
		if number.is_valid_int():result=generate("protection",number.to_int())
	else:
		for series in HIDDEN_SKIN_VARIANTS:
			var start:String="skin_"+series+"_"
			if phrase.begins_with(start):result=generate("skin",0,series,phrase.trim_prefix(start));break
	if not result.get("ok",false) or result.get("phrase","")!=phrase:return {"ok":false,"message":"奖励密语无效。"}
	return result

static func public_codes() -> Dictionary:
	if _public_codes.is_empty():
		_public_codes = PUBLIC_PACKAGES.duplicate(true)
		for row: Array in Cars.MODEL_ROWS:
			var id: String = row[0]
			_public_codes[_vehicle_code(id)] = {"kind":"vehicle","series":id,"name":"汽车模型 · "+str(row[1])}
	return _public_codes

static func _vehicle_code(id: String) -> String:
	return VEHICLE_PREFIX+id.trim_prefix("car_").to_upper()

static func _package_code(code: String) -> Dictionary:
	var package: Dictionary = public_codes()[code]
	return {"ok":true,"code":code,"kind":package.kind,"key":code,"phrase":package.name,"amount":0,"series":package.get("series",""),"variant":""}

static func _checksum(phrase:String)->String:return ("aftertide-public-dev|"+phrase).sha256_text().left(10).to_upper()

static func _shift(text:String,step:int)->String:
	var result:String=""
	for ch in text:
		var n:int=ch.unicode_at(0)
		if n>=97 and n<=122:n=97+posmod(n-97+step,26)
		elif n>=48 and n<=57:n=48+posmod(n-48+step,10)
		result+=String.chr(n)
	return result

static func _base32(bytes:PackedByteArray)->String:
	var buffer:int=0;var bits:int=0;var result:String=""
	for byte in bytes:
		buffer=(buffer<<8)|byte;bits+=8
		while bits>=5:
			bits-=5;result+=ALPHABET[(buffer>>bits)&31]
		buffer&=(1<<bits)-1
	if bits>0:result+=ALPHABET[(buffer<<(5-bits))&31]
	return result

static func _unbase32(text:String)->PackedByteArray:
	var buffer:int=0;var bits:int=0;var result:=PackedByteArray()
	for ch in text:
		var index:int=ALPHABET.find(ch)
		if index<0:return PackedByteArray()
		buffer=(buffer<<5)|index;bits+=5
		if bits>=8:
			bits-=8;result.append((buffer>>bits)&255)
		buffer&=(1<<bits)-1
	if buffer!=0:return PackedByteArray()
	return result
