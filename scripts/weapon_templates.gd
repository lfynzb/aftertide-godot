class_name WeaponTemplates
extends RefCounted
## All art uses one canonical 1000×500 space, muzzle left. Templates describe mounts, not stats.
const Factory := preload("res://scripts/factory_weapon_art.gd")
const Mounts := preload("res://scripts/skin_mount_geometry.gd")
const SLOTS=["optic","grip","muzzle","stock","magazine","light","laser","riser","barrel"]
const ORDER=["stock","barrel","muzzle","magazine","grip","riser","light","laser","optic"]

static func skin(entry:Dictionary)->Dictionary:
	var value=entry.get("weapon_skin",{})
	if value is Dictionary and not value.is_empty():return value
	return entry if entry.has("series") else {}

static func weapon_id(entry:Dictionary)->String:
	var appearance:Dictionary=skin(entry)
	var id:String=entry.get("id","")
	if id.begins_with("forge_"):id=GameCatalog.items().get(id,{}).get("art_parent",id)
	return str(SkinCollection.series_defs().get(appearance.get("series",""),{}).get("weapon_id",id))

static func style(entry:Dictionary)->String:
	var appearance:Dictionary=skin(entry)
	if appearance.is_empty():return ""
	var hidden:bool=bool(appearance.get("hidden",false))
	match str(appearance.get("series","")):
		"akm_vulcan":return "halo" if hidden else "vulcan"
		"scar_prism":return "diamond" if hidden else "prism"
		"awm_dragon":return "dragon" if hidden else "star"
		"mp5_venom":return "toxin" if hidden else "venom"
		"ksg_starlace":return "wing" if hidden else "starlace"
		"barrett_sunforge":return "sun_crown" if hidden else "sunforge"
		"m249_aurora":return "aurora_loom" if hidden else "aurora"
	return ""

static func tint(entry:Dictionary)->Color:
	var appearance:Dictionary=skin(entry)
	var series:Dictionary=SkinCollection.series_defs().get(appearance.get("series",""),{})
	return Color(str(series.get("variants",{}).get(appearance.get("variant",""),{}).get("color","89c3cc")))

static func rect(entry:Dictionary,slot:String,view:String="side")->Rect2:
	var id:String=weapon_id(entry);var parts:Dictionary=entry.get("attachments",{})
	var awm:bool=id=="awm";var scar:bool=id=="scar_h"
	var center:Vector2=Vector2(100 if awm else 10 if scar else 0,0)
	var item_id:String=str(parts.get(slot,""))
	var finish:=style(entry)
	if finish.is_empty() and Factory.has_model(id):
		return Factory.part_rect(id,slot,view,item_id,parts.has("riser"))
	if Mounts.SIDE.has(finish):
		return Mounts.part_rect(finish,slot,view,item_id,parts.has("riser"))
	if id=="barrett_m82":
		var barrett := _barrett_rect(slot,view,item_id,parts.has("riser"))
		if barrett.has_area():return barrett
	if id in ["mp5","ksg"]:
		var compact := _compact_rect(id,slot,view,item_id,parts.has("riser"))
		if compact.has_area():return compact
	if view=="top":
		match slot:
			"optic":return Rect2(center+Vector2(-100,-27),Vector2(190,54))
			"riser":return Rect2(center+Vector2(-97,-32),Vector2(190,64))
			"grip":return Rect2(-245 if not awm else -140,-63,95,126)
			"magazine":return Rect2(center+Vector2(-65,-86 if item_id=="drum_mag" else -55),Vector2(135,172 if item_id=="drum_mag" else 110))
			"stock":return Rect2(205 if awm else 180,-73,295,146)
			"barrel":return Rect2(-485,-23,300 if awm else 270,46)
			"muzzle":
				var length:float=120 if "suppressor" in item_id else 76
				return Rect2(-485-length+8,-31,length,62)
			"light":return Rect2(-267,-89,130,58)
			"laser":return Rect2(-185,37,100,50)
	else:
		var shift:Vector2=Vector2(60 if awm else 0,0)
		match slot:
			"optic":return Rect2(shift+Vector2(-125,-150-(18 if parts.has("riser") else 0)),Vector2(240,82))
			"riser":return Rect2(shift+Vector2(-86,-93),Vector2(180,52))
			"grip":return Rect2(-238 if not awm else -145,-20,78,155)
			"magazine":return Rect2(Vector2(100 if awm else 30 if id=="akm" else 0,0)+Vector2(-112,5),Vector2(180 if item_id=="drum_mag" else 105,190 if item_id!="quick_mag" else 130))
			"stock":return Rect2(200,-95 if not awm else -80,300,170 if not awm else 165)
			"barrel":return Rect2(-505,-64,280 if awm else 260,52)
			"muzzle":
				var length:float=125 if "suppressor" in item_id else 78
				return Rect2(-505-length+8,-73,length,70)
			"light":return Rect2(-295,-29,130,55)
			"laser":return Rect2(-190,-64,95,48)
	return Rect2()

static func _barrett_rect(slot: String,view: String,item_id: String,riser: bool) -> Rect2:
	if view=="top":
		match slot:
			"optic":return Rect2(-34,-28,190,56)
			"riser":return Rect2(-44,-30,190,60)
			"stock":return Rect2(224,-61,268,122)
			"barrel":return Rect2(-491,-24,317,48)
	else:
		match slot:
			"optic":return Rect2(-82,-181-(18 if riser else 0),250,82)
			"riser":return Rect2(-68,-111,212,53)
			"magazine":return Rect2(-68,25,173 if item_id=="drum_mag" else 119,156 if item_id!="quick_mag" else 121)
			"stock":return Rect2(224,-54,268,155)
			"barrel":return Rect2(-499,-63,316,56)
			"grip":return Rect2(-224,-3,77,140)
	return Rect2()

static func _compact_rect(id: String,slot: String,view: String,item_id: String,riser: bool) -> Rect2:
	var ksg := id=="ksg"
	if view=="top":
		match slot:
			"stock":return Rect2(364 if ksg else 252,-56,136 if ksg else 248,112)
			"barrel":return Rect2(-485,-23,255 if ksg else 219,46)
			"magazine":
				if ksg:return Rect2(-405,34,275,38)
			"grip":return Rect2(-302,-73,108,146)
	else:
		match slot:
			"stock":return Rect2(394 if ksg else 244,-63,108 if ksg else 255,143)
			"barrel":return Rect2(-499,-64,263 if ksg else 227,52)
			"magazine":
				if ksg:return Rect2(-394,48,275,68)
				return Rect2(-174,13,162 if item_id=="drum_mag" else 106,180 if item_id!="quick_mag" else 128)
			"optic":return Rect2(-142,-181-(19 if riser else 0),230,84)
			"riser":return Rect2(-120,-115,178,43)
			"grip":return Rect2(-301,1,81,133)
			"light":return Rect2(-324,-36,124,49)
			"laser":return Rect2(-246,-64,94,44)
	return Rect2()

static func anchors(entry:Dictionary,view:String="side")->Dictionary:
	var result:Dictionary={}
	for slot in SLOTS:result[slot]=rect(entry,slot,view).get_center()
	return result

static func bounds(entry:Dictionary,view:String="side")->Rect2:
	var id := weapon_id(entry)
	var box := Rect2(-510,-250,1020,500)
	if skin(entry).is_empty() and Factory.has_model(id):
		box = Factory.art_bounds(id,view)
	for slot in entry.get("attachments",{}):box=box.merge(rect(entry,str(slot),view))
	return box.grow(20)

static func held_length(entry:Dictionary)->float:
	var id:String=weapon_id(entry);var category:String=str(GameCatalog.items().get(id,{}).get("gun_class","ar"))
	if category=="pistol":return 29.0
	if category=="smg":return 51.0
	return 82.0 if id in ["awm","barrett_m82"] else 72.0 if category in ["sniper","dmr"] else 64.0
