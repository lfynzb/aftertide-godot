extends RefCounted
## Unpainted side and overhead profiles share one trim-packed atlas and model-specific sockets.
const Index = preload("res://scripts/factory_model_index.gd")
const ATLAS = preload("res://assets/weapons/factory_models.webp")
const NORMAL_ORDER = ["barrel","stock","magazine","body"]
const OVER_ORDER = ["barrel","stock","body","magazine"]

static func has_model(id: String) -> bool:
	return Index.MODELS.has(id)

static func paint(canvas: CanvasItem, id: String, view: String, parts: Dictionary, alpha: float = 1.0) -> bool:
	if not has_model(id):
		return false
	var model: Dictionary = Index.MODELS[id]
	var layers: Dictionary = model[view]
	var order: Array = OVER_ORDER if model.mounts[8] in ["upper", "heel"] else NORMAL_ORDER
	for slot in order:
		if not layers.has(slot) or parts.has(slot):
			continue
		var row: Array = layers[slot]
		var source := Rect2(row[0], row[1], row[2], row[3])
		var target := Rect2(Vector2(row[4],row[5]) * 2.0 - Vector2(500,250), source.size * 2.0)
		canvas.draw_texture_rect_region(ATLAS, target, source, Color(1,1,1,alpha), false, true)
	return true

static func grip_points(id: String) -> PackedVector2Array:
	var model: Dictionary = Index.MODELS.get(id,{})
	if model.is_empty():
		return PackedVector2Array([Vector2(90,22),Vector2(-150,-28)])
	var m: Array = model.mounts
	var pistol: bool = m[8] == "heel"
	var palm: float = float(m[5]) + 5.0 if m[5] else float(m[2]) - 6.0
	var support: float = palm - 8.0 if pistol else lerpf(m[0],m[1],0.53)
	var y := 73.0 if pistol else 60.5 if m[5] else 53.5
	return PackedVector2Array([_point(palm,y),_point(support,y-2.5 if pistol else 52.0)])

static func _point(x: float, y: float) -> Vector2:
	return Vector2(x*4.0-500.0, y*4.0-250.0)

static func _rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_point(x,y), Vector2(w,h)*4.0)

static func art_bounds(id: String, view: String) -> Rect2:
	var values: Array = Index.MODELS[id][view+"_bounds"]
	return Rect2(values[0],values[1],values[2],values[3])

static func part_rect(id: String, slot: String, view: String, item_id: String, riser: bool) -> Rect2:
	var m: Array = Index.MODELS[id].mounts
	var front: float = m[0]
	var fore: float = lerpf(front,m[1],0.56)
	var stock: float = m[2]-2
	var rail: float = m[3]
	var seat: float = m[4]
	var mag: float = m[6]
	var top := view=="top"
	var pistol: bool = m[8]=="heel"
	match slot:
		"optic":
			var width := 29.0 if pistol else 50.0
			var height := 11.0 if top else 13.0 if pistol else 17.0
			return _rect(rail-width*.5,62.5-height*.5 if top else seat-height-(4 if riser else 0)+1,width,height)
		"riser":
			var width := 25.0 if pistol else 41.0
			return _rect(rail-width*.5,56.5 if top else seat-4,width,12 if top else 6)
		"grip": return _rect(fore-6,55 if top else 52,14,14 if top else 26)
		"magazine":
			match str(m[8]):
				"upper": return _rect(29,56 if top else 36,136,13 if top else 9)
				"tube","twintube": return _rect(5,64 if top else 54,m[1]-4,7)
				"heel": return _rect(mag-8,58 if top else 98,22,9)
			var width := 35.0 if item_id=="drum_mag" or m[8]=="belt" else 19.0
			return _rect(mag-width*.5,53 if top else 54,width,19 if top else 23 if item_id=="quick_mag" else 31)
		"stock": return _rect(stock,55 if top else 41,249-stock,16 if top else 31)
		"barrel": return _rect(0,60 if top else 46,maxf(front+2.0,8.0),5.5)
		"muzzle":
			var length := 26.0 if "suppressor" in item_id else 13.0
			return _rect(1-length,58.5 if top else 45,length,8)
		"light": return _rect(fore-12,52 if top else 50,24,8)
		"laser": return _rect(fore-6,65 if top else 46,19,8)
	return Rect2()
