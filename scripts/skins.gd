class_name SkinCollection
extends RefCounted
## Account-local skin instances. All randomness is derived from persisted pool counters.
const DRAW_PRICE:int=100000
const PITY_LIMIT:int=80
const DROP_CHANCE:float=0.01
const RewardPhrases=preload("res://scripts/reward_codes.gd")
const AMMO_WEIGHTS:Array=[54.4,23.0,11.0,6.0,4.0,1.2,0.4]
var instances:Array=[]
var pools:Dictionary={}
var selected:Dictionary={}
var codes:Dictionary={}
var used_codes:Dictionary={}
var account_seed:int=0
var next_serial:int=1
static var _definitions:Dictionary={}

static func series_defs() -> Dictionary:
	if not _definitions.is_empty():return _definitions
	var colors:Dictionary={"red":"f04c46","orange":"ef984b","yellow":"efcf64","green":"74c784","cyan":"64d6dc","blue":"6199f2","violet":"bc8eef"}
	var names:Dictionary={"red":"赤焰","orange":"橙曜","yellow":"鎏金","green":"翡翠","cyan":"青霜","blue":"苍穹","violet":"紫晶"}
	var science_names:Dictionary={"red":"赤电","orange":"橙脉","yellow":"金核","green":"翠光","cyan":"青离","blue":"蓝移","violet":"紫域"}
	var dragon_names:Dictionary={"red":"赤曜","orange":"橙烬","yellow":"金辉","green":"翠星","cyan":"青冥","blue":"蓝渊","violet":"紫宸"}
	var venom_names:Dictionary={"red":"红讯警戒","orange":"熔橘回路","yellow":"琥珀示踪","green":"苔色导流","cyan":"冷剂青","blue":"钴蓝试剂","violet":"紫雾采样"}
	var wing_names:Dictionary={"red":"草莓绒","orange":"蜜桃汽水","yellow":"柠檬奶油","green":"薄荷糖","cyan":"海盐泡泡","blue":"蓝莓云","violet":"香芋星"}
	var wing_colors:Dictionary={"red":"ef829e","orange":"f4ac8a","yellow":"ecd785","green":"85cfbb","cyan":"80d6e8","blue":"8daafd","violet":"cda0ec"}
	var sun_names:Dictionary={"red":"余烬珐琅","orange":"暮橙日纹","yellow":"黄铜日轮","green":"苔绿光棱","cyan":"海青阳刻","blue":"深蓝曜线","violet":"暮紫天光"}
	var aurora_names:Dictionary={"red":"绯帷","orange":"橘昏","yellow":"琥珀流","green":"极夜杉","cyan":"冰湾","blue":"群青帷","violet":"紫罗星"}
	var definitions:Dictionary={
		"akm_vulcan":{"name":"AK47 火神","weapon_id":"akm","skin_id":"vulcan","ammo_id":"ammo_762","hidden_variant":"halo","hidden_name":"赤环焚天","hidden_color":"ff4c44","code_prefix":"AK30","code_suffix":"VULCAN","names":names,"description":"七种熔火配色与赤红光环隐藏款。"},
		"scar_prism":{"name":"SCAR-H 虹谱","weapon_id":"scar_h","skin_id":"prism","ammo_id":"ammo_762n","hidden_variant":"diamond","hidden_name":"冰钻虹光","hidden_color":"bfeeff","code_prefix":"SC30","code_suffix":"PRISM","names":science_names,"description":"七色科幻涂装与冰蓝碎钻、淡粉虹光隐藏款。"},
		"awm_dragon":{"name":"AWM 星渊","weapon_id":"awm","skin_id":"dragon","ammo_id":"ammo_338","hidden_variant":"dragon","hidden_name":"御龙天穹","hidden_color":"bce4ff","code_prefix":"AW31","code_suffix":"DRAGON","names":dragon_names,"description":"七色星渊涂装与御龙天穹隐藏款；独立累计的 AWM 皮肤卡池。"},
		"mp5_venom":{"name":"MP5 蚀雾","weapon_id":"mp5","skin_id":"venom","ammo_id":"ammo_9mm","hidden_variant":"toxin","hidden_name":"剧毒脉冲","hidden_color":"b5fa44","code_prefix":"MP42","code_suffix":"VENOM","names":venom_names,"description":"七种试剂回路涂装。隐藏款「剧毒脉冲」采用荧绿导管与蚀雾环流。"},
		"ksg_starlace":{"name":"KSG 绒星","weapon_id":"ksg","skin_id":"starlace","ammo_id":"ammo_12g","hidden_variant":"wing","hidden_name":"甜翼星愿","hidden_color":"ffc3e0","code_prefix":"KS42","code_suffix":"STAR","names":wing_names,"colors":wing_colors,"description":"七种糖果色外观。隐藏款「甜翼星愿」配珍珠小翼、粉色星轨与飘落的羽片。"},
		"barrett_sunforge":{"name":"巴雷特 M82 日铸","weapon_id":"barrett_m82","skin_id":"sunforge","ammo_id":"ammo_50bmg","hidden_variant":"sun_crown","hidden_name":"鎏金日冕","hidden_color":"ffe089","code_prefix":"BM82","code_suffix":"SUN","names":sun_names,"description":"七种珐琅日纹涂装。隐藏款「鎏金日冕」以雕刻金身、转动的日轮和开火金芒区分。"},
		"m249_aurora":{"name":"M249 极光织带","weapon_id":"m249","skin_id":"aurora","ammo_id":"ammo_556","hidden_variant":"aurora_loom","hidden_name":"七曜流虹","hidden_color":"abf7e8","code_prefix":"MG49","code_suffix":"AURORA","names":aurora_names,"description":"极地夜空中的七种帷光搪瓷。隐藏款「七曜流虹」将七色珐琅织入弹箱，随射击绽出棱光。"}
	}
	for series in definitions:
		var definition:Dictionary=definitions[series]
		var variants:Dictionary={}
		var palette:Dictionary=definition.get("colors",colors)
		for id in palette:variants[id]={"name":definition.names[id],"color":palette[id],"hidden":false}
		variants[definition.hidden_variant]={"name":definition.hidden_name,"color":definition.hidden_color,"hidden":true}
		_definitions[series]={"name":definition.name,"weapon_id":definition.weapon_id,"skin_id":definition.skin_id,"ammo_id":definition.ammo_id,"hidden_variant":definition.hidden_variant,"code_prefix":definition.code_prefix,"code_suffix":definition.code_suffix,"variants":variants,"price":DRAW_PRICE,"chance":DROP_CHANCE,"pity":PITY_LIMIT,"hidden_chance":0.125,"description":definition.description}
	_freeze(_definitions)
	return _definitions

static func series_for_weapon(weapon_id:String) -> String:
	for series in series_defs():
		if str(series_defs()[series].weapon_id)==weapon_id:return str(series)
	return ""

static func variant_count() -> int:
	var count := 0
	for entry in series_defs().values():count+=entry.variants.size()
	return count

static func _freeze(value) -> void:
	if value is Dictionary:
		for child in value.values():_freeze(child)
		value.make_read_only()
	elif value is Array:
		for child in value:_freeze(child)
		value.make_read_only()

func _init():reset()

func reset(seed_value:int=0) -> void:
	account_seed=clampi(seed_value,1,2147483646) if seed_value!=0 else randi_range(1,2147483646)
	instances=[];pools={};selected={};codes={};used_codes={};next_serial=1
	for series in series_defs():pools[series]={"since_skin":0,"total_pulls":0,"skin_hits":0,"natural_hits":0,"pity_hits":0}
	_ensure_codes()

func _ensure_codes() -> void:
	var definitions:Dictionary=codes_defs()
	for code in definitions:
		if not codes.has(code):codes[code]=definitions[code].duplicate(true)

static func codes_defs() -> Dictionary:
	var result:Dictionary={}
	for series in series_defs():
		for variant in series_defs()[series].variants:
			var code:String=str(series_defs()[series].code_prefix)+"-"+str(variant).to_upper()+"-"+str(series_defs()[series].code_suffix)
			result[code]={"series":series,"variant":variant}
	for code in currency_codes():result[code]=currency_codes()[code].duplicate(true)
	for code in RewardPhrases.public_codes():result[code]=RewardPhrases.public_codes()[code].duplicate()
	return result

static func currency_codes()->Dictionary:
	# Native coin units: do not pass these rewards through legacy Economy.amount().
	# Codes are stable; usage is recorded separately in each profile's used_codes.
	return {
		"COIN32-MILLION":{"kind":"currency","credits":1000000,"name":"百万金币补给"},
		"COIN32-TENMILLION":{"kind":"currency","credits":10000000,"name":"千万金币补给"},
		"COIN32-HUNDREDMILLION":{"kind":"currency","credits":100000000,"name":"亿万金币补给"},
		"COIN32-BILLION":{"kind":"currency","credits":1000000000,"name":"十亿金币补给"},
		"COIN40-200M":{"kind":"currency","credits":200000000,"name":"2 亿金币补给"},
		"COIN40-300M":{"kind":"currency","credits":300000000,"name":"3 亿金币补给"},
		"COIN40-500M":{"kind":"currency","credits":500000000,"name":"5 亿金币补给"},
		"COIN40-800M":{"kind":"currency","credits":800000000,"name":"8 亿金币补给"}
	}

static func wear_name(wear:float) -> String:
	if wear<0.07:return "崭新出厂"
	if wear<0.15:return "略有磨损"
	if wear<0.38:return "久经战场"
	if wear<0.45:return "破损不堪"
	return "战痕累累"

static func wear_label(wear:float) -> String:return "%s · %.3f"%[wear_name(wear),clampf(wear,0.001,0.999)]

static func preview_skin(series:String,variant:String,wear:float=0.05) -> Dictionary:
	if not series_defs().has(series) or not series_defs()[series].variants.has(variant):return {}
	var definition:Dictionary=series_defs()[series]
	return {"id":definition.skin_id,"series":series,"variant":variant,"wear":clampf(wear,0.001,0.999),"hidden":bool(definition.variants[variant].hidden)}

func inventory(series:String="") -> Array:
	var result:Array=[]
	for instance in instances:
		if series=="" or instance.series==series:result.append(instance.duplicate(true))
	return result

func get_instance(uid:String) -> Dictionary:
	for instance in instances:
		if str(instance.uid)==uid:return instance
	return {}

func quote(series:String,count:int=1) -> Dictionary:
	var valid:bool=series_defs().has(series) and count in [1,10]
	var pity:int=int(pools.get(series,{}).get("since_skin",0))
	return {"ok":valid,"credits":DRAW_PRICE*count if valid else 0,"count":count,"pity":pity,"guarantee_in":PITY_LIMIT-pity,"series":series,"chance":DROP_CHANCE,"hidden_chance":0.125,"ammo_weights":AMMO_WEIGHTS.duplicate(),"ammo_qty":30,"message":"" if valid else "请选择独立卡池与单抽或十连。"}

func _new_instance(series:String,variant:String,wear:float,source:String) -> Dictionary:
	var instance:Dictionary=preview_skin(series,variant,wear)
	instance.uid="skin_%d_%d"%[account_seed,next_serial];instance.serial=next_serial;instance.source=source
	next_serial+=1;instances.append(instance);selected[series]=str(instance.uid)
	return instance.duplicate(true)

func roll(series:String,count:int=1) -> Array:
	if not quote(series,count).ok:return []
	var rewards:Array=[]
	for index in range(count):
		var pool:Dictionary=pools[series]
		var random:=RandomNumberGenerator.new();random.seed=account_seed+absi(series.hash())+(int(pool.total_pulls)+1)*104729
		var natural:bool=random.randf()<DROP_CHANCE
		var guaranteed:bool=int(pool.since_skin)>=PITY_LIMIT-1
		pool.total_pulls+=1
		if natural or guaranteed:
			var variants:Array=series_defs()[series].variants.keys()
			var variant:String=str(variants[random.randi_range(0,variants.size()-1)])
			var instance:Dictionary=_new_instance(series,variant,snappedf(random.randf_range(0.001,0.999),0.001),"draw")
			pool.since_skin=0;pool.skin_hits+=1
			pool.natural_hits+=1 if natural else 0;pool.pity_hits+=1 if not natural else 0
			rewards.append({"kind":"skin","instance":instance,"pity":guaranteed and not natural})
		else:
			pool.since_skin+=1
			var roll_value:float=random.randf()*100.0;var tier:int=AMMO_WEIGHTS.size()-1
			for quality in range(AMMO_WEIGHTS.size()):
				roll_value-=float(AMMO_WEIGHTS[quality])
				if roll_value<0:tier=quality;break
			rewards.append({"kind":"ammo","item":{"id":series_defs()[series].ammo_id,"qty":30,"rarity":tier}})
	return rewards

func redemption_codes() -> Array:
	var result:Array=[]
	for code in codes:
		var row:Dictionary=codes[code].duplicate(true);row.code=code;row.used=bool(used_codes.get(code,false));result.append(row)
	return result

func redeem(raw_code:String) -> Dictionary:
	var code:String=raw_code.strip_edges().to_upper()
	if code.begins_with(RewardPhrases.PREFIX) or RewardPhrases.public_codes().has(code):
		var reward:Dictionary=RewardPhrases.decode(raw_code)
		if not reward.get("ok",false):return reward
		var key:String=str(reward.key)
		if bool(used_codes.get(key,false)):return {"ok":false,"message":"此兑换码已在本存档使用。"}
		var result:Dictionary={"ok":true,"kind":reward.kind}
		match str(reward.kind):
			"currency":result.credits=int(reward.amount);result.message="兑换成功：获得 %d 金币。"%int(reward.amount)
			"protection":result.amount=int(reward.amount);result.message="兑换成功：%d 张强化保护卡已放入仓库。"%int(reward.amount)
			"vehicle":
				result.car_id=str(reward.series)
				result.message="已领取汽车模型。"
			"gold_car_chip","red_car_chip","melee_bundle":result.message="已领取补给。"
			"skin":
				var random:=RandomNumberGenerator.new();random.seed=account_seed+absi(key.hash())+410116
				result.instance=_new_instance(str(reward.series),str(reward.variant),snappedf(random.randf_range(0.001,0.5),0.001),"redeem")
				result.message="兑换成功：皮肤已加入收藏。"
		used_codes[key]=true
		return result
	if not codes.has(code):return {"ok":false,"message":"兑换码无效，请检查输入。"}
	if bool(used_codes.get(code,false)):return {"ok":false,"message":"此兑换码已在本存档使用。"}
	var definition:Dictionary=codes[code]
	if currency_codes().has(code):
		used_codes[code]=true
		return {"ok":true,"kind":"currency","credits":int(currency_codes()[code].credits),"message":"兑换成功：获得 %d 金币。"%int(currency_codes()[code].credits)}
	var random:=RandomNumberGenerator.new();random.seed=account_seed+absi(code.hash())+301239
	var instance:Dictionary=_new_instance(str(definition.series),str(definition.variant),snappedf(random.randf_range(0.001,0.5),0.001),"redeem")
	used_codes[code]=true
	return {"ok":true,"kind":"skin","message":"兑换成功：皮肤已加入收藏。","instance":instance}

func serialize() -> Dictionary:
	return {"version":1,"account_seed":account_seed,"next_serial":next_serial,"instances":instances.duplicate(true),"pools":pools.duplicate(true),"selected":selected.duplicate(true),"codes":codes.duplicate(true),"used_codes":used_codes.duplicate(true)}

func deserialize(data:Dictionary) -> void:
	if data.is_empty():reset();return
	reset(clampi(int(data.get("account_seed",1)),1,2147483646))
	instances=[];selected={};next_serial=maxi(1,int(data.get("next_serial",1)))
	var seen:Dictionary={}
	var source=data.get("instances",[])
	if source is Array:
		for raw in source:
			if not raw is Dictionary:continue
			var series:String=str(raw.get("series",""));var variant:String=str(raw.get("variant",""))
			if not series_defs().has(series) or not series_defs()[series].variants.has(variant):continue
			var instance:Dictionary=preview_skin(series,variant,float(raw.get("wear",0.5)))
			var uid:String=str(raw.get("uid",""));var serial:int=maxi(1,int(raw.get("serial",next_serial)))
			if uid=="" or seen.has(uid):continue
			instance.uid=uid;instance.serial=serial;instance.source=str(raw.get("source","legacy"));instances.append(instance);seen[uid]=true;next_serial=maxi(next_serial,serial+1)
	var saved_pools=data.get("pools",{})
	for series in pools:
		var record=saved_pools.get(series,{}) if saved_pools is Dictionary else {}
		if record is Dictionary:
			for key in pools[series]:pools[series][key]=maxi(0,int(record.get(key,0)))
			pools[series].since_skin=clampi(int(pools[series].since_skin),0,PITY_LIMIT-1)
	var saved_selected=data.get("selected",{})
	if saved_selected is Dictionary:
		for series in saved_selected:
			var instance:Dictionary=get_instance(str(saved_selected[series]))
			if not instance.is_empty() and instance.series==series:selected[series]=str(instance.uid)
	# Fixed public content codes, with redemption tracked independently for each save.
	var saved_codes=data.get("codes",{})
	if saved_codes is Dictionary:
		for code in saved_codes:
			var record=saved_codes[code]
			if record is Dictionary and series_defs().has(str(record.get("series",""))) and series_defs()[record.series].variants.has(str(record.get("variant",""))):codes[str(code)]=record.duplicate(true)
	used_codes={}
	var used=data.get("used_codes",{})
	if used is Dictionary:
		for code in used:
			if bool(used[code]):used_codes[str(code)]=true
