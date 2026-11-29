extends TextureRect

const PORTRAITS := preload("res://assets/ui/operators/harbor_04.png")
const OPERATORS := ["medic","weichong","monkey"]
const ADDITIONAL_OPERATORS := ["dualgun","xuanwu"]
const FIGURES := [Rect2(0,0,330,880),Rect2(330,0,303,880),Rect2(610,0,394,880),
	Rect2(1004,0,333,880),Rect2(1337,0,437,880)]
const FACES := [Rect2(69,8,205,205),Rect2(384,0,205,205),Rect2(731,4,205,205),
	Rect2(1085,0,205,205),Rect2(1431,0,205,205)]
static var portrait_regions := {}

static func texture_for(operator_id: String, full_portrait: bool) -> AtlasTexture:
	var key := operator_id + ("_full" if full_portrait else "_head")
	if portrait_regions.has(key):return portrait_regions[key]
	var order := OPERATORS + ADDITIONAL_OPERATORS
	var index := maxi(0,order.find(operator_id))
	var art := AtlasTexture.new()
	art.atlas=PORTRAITS
	art.region=FIGURES[index] if full_portrait else FACES[index]
	art.filter_clip=true
	portrait_regions[key]=art
	return art

func _init(operator_id: String = "medic", full_portrait: bool = false) -> void:
	texture=texture_for(operator_id,full_portrait)
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if full_portrait else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
