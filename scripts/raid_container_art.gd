extends RefCounted

const ART_PATH := "res://assets/world_lighthouse/containers.png"
const COMMON_SPRITES := {
	"secure":0,
	"weapon":1,"weapons":1,"police":1,"armory":1,
	"medicine":2,"medical":2,
	"house":3,"office":3,"documents":3,"archive":3,
	"ammo":4,"ammunition":4,"fuel":4,"farm":4,"relief":4,
	"tech":5,"tools":5,"chip":5,"chips":5,"electronics":5,
	"armor":6,"gear":6,"equipment":6,"wardrobe":6,
}
const SIGNATURE_SPRITES := {"dam":7,"lab":8,"harbor":9,"hell":10,"heaven":11}
const SIGNATURE_COLORS := {"dam":"69acd1","lab":"ab9de6","harbor":"dc9876","hell":"d17c64","heaven":"dcc38c"}
const MODEL_NAMES := [
	"保险柜","武器箱","医疗柜","档案柜","补给箱","技术箱","装具柜",
	"潮汐调度箱","灰塔样本箱","赤港保税箱","熔狱封存箱","天穹圣物匣"
]
const BAG_NAME := "战利品包"
static var _atlas: Texture2D

static func sprite_index(object: Dictionary, map_id: String) -> int:
	if object.get("type","crate")!="crate" or object.get("dynamic_loot",false) or not SIGNATURE_SPRITES.has(map_id):return -1
	var kind := str(object.get("loot_kind",""))
	if kind=="signature":return SIGNATURE_SPRITES[map_id]
	if kind=="tools" and object.get("appearance","")=="supply":return 4
	return COMMON_SPRITES.get(kind,4)

static func display_name(object: Dictionary, map_id: String) -> String:
	if object.get("dynamic_loot",false):return BAG_NAME
	var index:=sprite_index(object,map_id)
	if index>=0:return MODEL_NAMES[index]
	var look:=str(object.get("appearance","supply"))
	if map_id=="base":
		if look in ["weapons","locker"]:return "武器柜"
		if look in ["medical","fridge"]:return "医疗柜"
	match look:
		"weapons":return "武器柜"
		"locker","wardrobe":return "装具柜"
		"medical":return "医疗柜"
		"fridge":return "冷藏柜"
		"cabinet":return "储物柜"
		"safe","signature":return "保险柜"
		"relief_shelf","produce":return "物资架"
		"electronics":return "电子设备柜"
		"tools":return "工具箱"
		"fuel":return "燃料桶"
		"loot_bag":return BAG_NAME
		_:return "补给箱"

static func paint(canvas: CanvasItem, object: Dictionary, map_id: String) -> bool:
	var index:=sprite_index(object,map_id)
	if index<0:return false
	if _atlas==null:
		if not ResourceLoader.exists(ART_PATH):return false
		_atlas=load(ART_PATH)
	var signature := index>=7
	var cell := Vector2(_atlas.get_size())/Vector2(4,3)
	var source := Rect2(Vector2(index%4,int(index/4))*cell,cell).grow(-3)
	var position: Vector2=object.pos
	var dimensions := Vector2(64,62) if signature else Vector2(56,54)
	var frame := Rect2(position-dimensions*.5,dimensions)
	var tint := Color("a0a5a4") if object.get("looted",false) else Color.WHITE
	canvas.draw_texture_rect_region(_atlas,frame,source,tint,false,true)
	if signature and not object.get("looted",false):
		var highlight := Color(SIGNATURE_COLORS[map_id])
		canvas.draw_rect(Rect2(position+Vector2(-17,25),Vector2(34,2)),Color(highlight,0.72))
	return true
