extends RefCounted
## Screen-space elevation for artwork only. Every wall and door stays at the
## surveyed ground position used by navigation, damage and saves.

const STYLES := {
	"dam": [Color("81877a"), Color("a5aa9a"), Color("485454"), Color("b19355")],
	"lab": [Color("778c84"), Color("a9b3aa"), Color("415a58"), Color("81afaa")],
	"harbor": [Color("647882"), Color("879196"), Color("3c505c"), Color("b57d55")],
	"hell": [Color("594d49"), Color("867264"), Color("372e34"), Color("a95a40")],
	"heaven": [Color("bcb8a3"), Color("e0d9bd"), Color("6a777c"), Color("b19d69")],
}
const FALLBACK := [Color("797a69"), Color("a7a189"), Color("485854"), Color("928768")]
const CHAPEL_FRONT := "res://assets/world_lighthouse/atlas/heaven_chapel_front.png"
static var chapel_texture: Texture2D

static func roof_offset(zone: String, building: Dictionary) -> Vector2:
	var footprint: Rect2 = building.rect
	var depth := clampf(footprint.size.y * 0.20, 27.0, 58.0)
	if zone == "heaven":
		depth = 68.0
		if building.get("feature", "") == "church":
			depth = 88.0
	return Vector2(-roundf(depth * 0.22), -roundf(depth))

static func _chapel_bounds(building: Dictionary) -> Rect2:
	var footprint: Rect2 = building.rect
	var width := footprint.size.x * 1.12
	var height := maxf(footprint.size.y + 90.0, width * 0.75)
	var base := footprint.end.y + 22.0
	return Rect2(Vector2(footprint.get_center().x - width * 0.5, base - height), Vector2(width, height))

static func visual_bounds(building: Dictionary, offset: Vector2) -> Rect2:
	var footprint: Rect2 = building.rect
	var top := Rect2(footprint.position + offset, footprint.size).grow(8)
	var bounds := footprint.merge(top)
	if "_plan_site_" in str(building.id):
		bounds = bounds.merge(top.grow_side(SIDE_TOP,56.0))
	if building.get("feature", "") == "church" and str(building.id).begins_with("heaven_"):
		bounds = bounds.merge(_chapel_bounds(building))
	return bounds

static func actor_bounds(feet: Vector2) -> Rect2:
	return Rect2(feet - Vector2(14, 38), Vector2(28, 46))

static func paint_chapel(canvas: Node2D, zone: String, building: Dictionary) -> bool:
	if zone != "heaven" or building.get("feature", "") != "church":
		return false
	if chapel_texture == null and ResourceLoader.exists(CHAPEL_FRONT):
		chapel_texture = load(CHAPEL_FRONT)
	if chapel_texture == null:
		return false
	canvas.draw_texture_rect(chapel_texture, _chapel_bounds(building), false)
	return true

static func paint_shadow(canvas: Node2D, building: Dictionary, offset: Vector2) -> void:
	if building.get("open_roof", false):
		return
	var footprint: Rect2 = building.rect
	var spread := absf(offset.y) * 0.42
	var far := Vector2(spread * 1.30, spread)
	var shade := Color(0.08, 0.11, 0.15, 0.21)
	for band in [1.18, 0.92, 0.64]:
		var drift: Vector2 = far * band
		canvas.draw_colored_polygon(PackedVector2Array([
			footprint.position,
			Vector2(footprint.end.x, footprint.position.y),
			Vector2(footprint.end.x, footprint.position.y) + drift,
			footprint.end + drift,
			Vector2(footprint.position.x, footprint.end.y) + drift,
			Vector2(footprint.position.x, footprint.end.y),
		]), shade)

static func paint_walls(canvas: Node2D, zone: String, building: Dictionary, offset: Vector2) -> void:
	var colors: Array = STYLES.get(zone, FALLBACK)
	var footprint: Rect2 = building.rect
	var segment := Rect2(Vector2(footprint.position.x, footprint.end.y + offset.y), Vector2(footprint.size.x, -offset.y))
	var left := segment.position
	var right := Vector2(footprint.end.x, left.y)
	var top_right := Vector2(footprint.end.x, footprint.position.y)
	canvas.draw_colored_polygon(PackedVector2Array([top_right + offset, top_right, footprint.end, footprint.end + offset]), colors[2])
	canvas.draw_colored_polygon(PackedVector2Array([left + Vector2(offset.x, 0), right + Vector2(offset.x, 0), footprint.end, Vector2(left.x, footprint.end.y)]), colors[0])
	canvas.draw_line(Vector2(left.x, footprint.end.y - 3), footprint.end - Vector2(0, 3), colors[2], 7)
	canvas.draw_line(left + Vector2(offset.x, 1), right + Vector2(offset.x, 1), colors[1], 5)
	if zone in ["harbor", "lab"]:
		var seams := PackedVector2Array()
		for x in range(int(left.x + 10), int(right.x - 8), 12):
			seams.append(Vector2(x, left.y + 4))
			seams.append(Vector2(x + 2, footprint.end.y - 6))
		canvas.draw_multiline(seams, Color(colors[2], 0.27), 2)
	else:
		_paint_stone_courses(canvas, segment, colors)
	var spacing := 66 if zone == "heaven" else 72
	var window_height := maxf(13.0, -offset.y * 0.65)
	for x in range(int(left.x + spacing * 0.5), int(right.x - spacing * 0.3), spacing):
		if absf(x - footprint.get_center().x) < 61.0:
			continue
		var p := Vector2(x, footprint.end.y - window_height - 9.0)
		if zone == "heaven":
			_paint_arch_window(canvas, p, Vector2(25.0, window_height))
		else:
			_paint_window(canvas, p, window_height, colors)

static func _paint_stone_courses(canvas: Node2D, face: Rect2, colors: Array) -> void:
	var courses := PackedVector2Array()
	var joints := PackedVector2Array()
	for y in range(int(face.position.y + 7), int(face.end.y - 5), 10):
		courses.append(Vector2(face.position.x + 4, y))
		courses.append(Vector2(face.end.x - 6, y))
		var offset := 17 * (int(y / 10) % 2)
		for x in range(int(face.position.x) + 15 + offset, int(face.end.x - 10), 35):
			joints.append(Vector2(x, y))
			joints.append(Vector2(x, minf(y + 9, face.end.y - 4)))
	canvas.draw_multiline(courses, Color(colors[2], 0.35), 1)
	canvas.draw_multiline(joints, Color(colors[2], 0.28), 1)

static func _paint_window(canvas: Node2D, p: Vector2, height: float, colors: Array) -> void:
	var opening := Rect2(p - Vector2(17, 0), Vector2(34, height))
	canvas.draw_rect(opening.grow(2), colors[2])
	canvas.draw_rect(opening.grow(-2), Color("2e4954"))
	canvas.draw_line(opening.position + Vector2(2, 2), Vector2(opening.end.x - 2, opening.position.y + 2), Color(colors[1], 0.55), 2)
	for x in [-6, 6]:
		canvas.draw_line(p + Vector2(x, 1), p + Vector2(x, height - 1), colors[0], 2)
	canvas.draw_line(Vector2(opening.position.x - 2, opening.end.y), opening.end + Vector2(2, 0), colors[1], 2)

static func _paint_arch_window(canvas: Node2D, p: Vector2, extent: Vector2) -> void:
	var half := extent.x * 0.5
	var knee := extent.y * 0.28
	var profile := PackedVector2Array([
		p + Vector2(-half, extent.y), p + Vector2(-half, knee), p + Vector2(-half * 0.56, knee * 0.5),
		p, p + Vector2(half * 0.56, knee * 0.5), p + Vector2(half, knee), p + Vector2(half, extent.y),
	])
	canvas.draw_colored_polygon(profile, Color("405b68"))
	profile.append(profile[0])
	canvas.draw_polyline(profile, Color("e6d9b6"), 3, true)
	canvas.draw_line(p + Vector2(0, knee * 0.35), p + Vector2(0, extent.y - 2), Color("a9a993"), 2)
	for step in [0.47, 0.73]:
		canvas.draw_line(p + Vector2(-half + 2, extent.y * step), p + Vector2(half - 2, extent.y * step), Color("839ba0"), 1)

static func paint_entrance(canvas: Node2D, zone: String, building: Dictionary, offset: Vector2) -> void:
	var footprint: Rect2 = building.rect
	var base := Vector2(footprint.get_center().x, footprint.end.y)
	var colors: Array = STYLES.get(zone, FALLBACK)
	var height := absf(offset.y) * 0.82
	if zone == "heaven":
		_paint_arch_window(canvas, base - Vector2(0, height), Vector2(65, height))
		for side in [-1, 1]:
			paint_flag(canvas, base + Vector2(float(side) * 69, offset.y + 10.0), minf(36.0, height * 0.75))
	else:
		canvas.draw_rect(Rect2(base - Vector2(34, height), Vector2(68, height)), colors[1])
		canvas.draw_rect(Rect2(base - Vector2(29, height - 4), Vector2(58, height - 4)), Color("202e34"))
		canvas.draw_line(base - Vector2(28, 2), base + Vector2(28, -2), colors[3], 3)

static func paint_flag(canvas: Node2D, top: Vector2, height: float) -> void:
	var half := height * 0.28
	var cloth := PackedVector2Array([
		top + Vector2(-half, 0), top + Vector2(half, 0), top + Vector2(half, height),
		top + Vector2(0, height * 0.80), top + Vector2(-half, height),
	])
	canvas.draw_colored_polygon(cloth, Color("2d5075"))
	canvas.draw_colored_polygon(PackedVector2Array([cloth[0], top + Vector2(-half * 0.45, 0), top + Vector2(-half * 0.53, height * 0.90), cloth[4]]), Color("4a6990"))
	cloth.append(cloth[0])
	canvas.draw_polyline(cloth, Color("c6a464"), 1, true)
	canvas.draw_line(top - Vector2(half + 4, 1), top + Vector2(half + 4, -1), Color("b19257"), 2)
	var center := top + Vector2(0, height * 0.43)
	for arm in range(4):
		var ray := Vector2.from_angle(arm * PI * 0.5)
		canvas.draw_line(center, center + ray * height * 0.13, Color("ecd796"), 1.6)
