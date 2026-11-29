extends RefCounted
## Worn equipment uses the game's authored item surfaces at body-specific anchors.

const PACK_SIZES := {
	"light_pack": Vector2(18, 15),
	"hiking_pack": Vector2(20, 23),
	"reinforced_pack": Vector2(22, 24),
	"military_pack": Vector2(24, 24),
	"expedition_pack": Vector2(24, 27),
	"survey_pack": Vector2(26, 27),
	"cargo_pack": Vector2(29, 29),
}
const RIG_SIZES := {
	"light_rig": Vector2(15, 13),
	"tactical_rig": Vector2(18, 15),
	"assault_rig": Vector2(20, 17),
}

static func rear_view(direction: Vector2) -> bool:
	return direction.y < -0.5

static func paint_pack(canvas: CanvasItem, item: Dictionary, direction: Vector2) -> void:
	var id := str(item.get("id", ""))
	if not PACK_SIZES.has(id):
		return
	var size: Vector2 = PACK_SIZES[id]
	size.x *= lerpf(1.0, 0.63, absf(direction.x))
	var center := Vector2(-direction.x * (5.5 + size.x * 0.24), -12.4 - direction.y * 2.5)
	_surface(canvas, id, _centered(center, size), direction.x < -0.1, Color("b6b0a1") if rear_view(direction) else Color("aaa89a"))
	if rear_view(direction):
		_badge(canvas, item, center + Vector2(-1.0, size.y * 0.15))

static func paint_leg_protection(canvas: CanvasItem, item: Dictionary, direction: Vector2, stride: float) -> void:
	var rank := armor_rank(item)
	if rank == 0:
		return
	var spread := lerpf(5.45, 2.5, absf(direction.x))
	var size := Vector2(5.0 + rank * 0.9, 11.5 + rank * 0.68)
	for foot in 2:
		var side := foot * 2.0 - 1.0
		var center := Vector2(side * spread, 3.1 - side * stride * 0.45)
		var part := Rect2(float(foot) * 0.5, 0.37 if rank < 4 else 0.11, 0.5, 0.63 if rank < 4 else 0.78)
		var shade := Color("a6a499") if rear_view(direction) or foot == 0 else Color("cbc7b7")
		_surface(canvas, str(item.id), _centered(center, size), false, shade, part)

static func paint_torso(canvas: CanvasItem, gear: Dictionary, direction: Vector2) -> void:
	var retreating := rear_view(direction)
	var profile := lerpf(1.0, 0.56, absf(direction.x))
	var center := Vector2(direction.x * 5.1, -13.8 + direction.y * 2.2)
	var armor: Dictionary = gear.get("vest", {})
	var rank := armor_rank(armor)
	if rank > 0:
		var size := Vector2((19.0 + rank * 1.85) * profile, 14.4 + rank * 1.28)
		var shade := Color("bcb6aa") if retreating else Color("ecdfca")
		_surface(canvas, str(armor.id), _centered(center, size), direction.x < -0.1, shade)
		if not retreating:
			_badge(canvas, armor, center + Vector2(size.x * 0.23, 0.0))
	if gear.has("backpack") and not retreating:
		for side in [-1.0, 1.0]:
			var shoulder := center + Vector2(side * 6.3 * profile - direction.x * 2.1, -6.0)
			var waist := shoulder + Vector2(-side * 1.45, 10.4)
			canvas.draw_line(shoulder, waist, Color("312d26"), 1.9, true)
			canvas.draw_line(shoulder - Vector2(0.6, 0), waist - Vector2(0.6, 0), Color("867858"), 0.7, true)
	if not retreating and gear.has("rig"):
		var rig: Dictionary = gear.rig
		var id := str(rig.get("id", ""))
		var size: Vector2 = RIG_SIZES.get(id, Vector2.ZERO)
		size.x *= profile
		var low := center + Vector2(direction.x, 4.8)
		_surface(canvas, id, _centered(low, size), direction.x < -0.1, Color("dbd2c1"))
		_badge(canvas, rig, low + Vector2(0.0, size.y * 0.23))

static func paint_helmet(canvas: CanvasItem, item: Dictionary, direction: Vector2, role: String) -> void:
	var rank := armor_rank(item)
	if rank == 0:
		return
	var center := Vector2(direction.x * 2.0, -29.1 + direction.y * 1.4)
	if role in ["dualgun", "xuanwu"]:
		center.y -= 1.0
	var size := Vector2(16.0 + rank * 0.9, 11.5 + rank * 1.57)
	var rear := rear_view(direction)
	var source := Rect2(0.04, 0.0, 0.92, 0.56) if rear else Rect2(0.0, 0.0, 1.0, 0.87 if rank > 1 else 1.0)
	var shade := Color("c0bdb2") if rear else Color("ebe2d2")
	_surface(canvas, str(item.id), _centered(center, size), direction.x < -0.1, shade, source)
	if rank > 1:
		_badge(canvas, item, center + Vector2(-size.x * 0.25, -1.4))

static func armor_rank(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	return clampi(int(GameCatalog.items().get(item.get("id", ""), {}).get("armor_rank", 0)), 0, 4)

static func _badge(canvas: CanvasItem, item: Dictionary, center: Vector2) -> void:
	if GameCatalog.quality_tier(item) < 2:
		return
	var tint := GameCatalog.quality_color(item).lerp(Color("71685d"), 0.58)
	canvas.draw_rect(_centered(center, Vector2(1.9, 0.9)), tint)

static func _centered(center: Vector2, size: Vector2) -> Rect2:
	return Rect2(center - size * 0.5, size)

static func _surface(canvas: CanvasItem, id: String, target: Rect2, flipped: bool, tint: Color, fraction := Rect2(0.0, 0.0, 1.0, 1.0)) -> void:
	var atlas: Texture2D
	var grid: Vector2
	var index := -1
	var source:=Rect2()
	if id.begins_with("forge_"):
		var art:=preload("res://scripts/forge_gear_art.gd")
		atlas=art.ATLAS
		source=art.frame(GameCatalog.items().get(id,{}))
	elif ItemArt.OUTFITTER_SPRITES.has(id):
		atlas = ItemArt.OUTFITTER_ART
		grid = Vector2(4.0, 3.0)
		index = ItemArt.OUTFITTER_SPRITES[id]
	elif ItemArt.FIELD_SPRITES.has(id):
		atlas = ItemArt.FIELD_ART
		grid = Vector2(6.0, 4.0)
		index = ItemArt.FIELD_SPRITES[id]
	if not source.has_area():
		if index < 0:return
		var cell := Vector2(atlas.get_size()) / grid
		source=Rect2(Vector2(index % int(grid.x), floorf(float(index) / grid.x)) * cell, cell).grow(-3.0)
	source = Rect2(source.position + source.size * fraction.position, source.size * fraction.size)
	if not flipped:
		canvas.draw_texture_rect_region(atlas, target, source, tint, false, true)
		return
	var dimensions := Vector2(atlas.get_size())
	var first := source.position / dimensions
	var last := source.end / dimensions
	var corners := PackedVector2Array([target.position, Vector2(target.end.x, target.position.y), target.end, Vector2(target.position.x, target.end.y)])
	var mirrored := PackedVector2Array([Vector2(last.x, first.y), first, Vector2(first.x, last.y), last])
	canvas.draw_polygon(corners, PackedColorArray([tint, tint, tint, tint]), mirrored, atlas)
