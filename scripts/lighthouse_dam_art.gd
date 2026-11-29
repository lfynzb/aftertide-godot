extends RefCounted
## Visual materials and landmarks for the first raid. All coordinates come from IslandWorld.

const Architecture = preload("res://scripts/world_art30.gd")
const ATLAS_PATH := "res://assets/world_lighthouse/dam_materials.png"
const INK := Color("172630")
const EDGE := Color("8197a2")
const STEEL := Color("4a626f")
const AMBER := Color("ddb16c")
const SIGNAL := Color("f5d79b")
const FOAM := Color("7caebf")
const SECTOR_CODES := {
	"dam_gatehouse":"G-01", "dam_dorm":"W-02", "dam_canteen":"W-03",
	"dam_west_pump":"P-01", "dam_east_pump":"P-02", "dam_control":"C-01",
	"dam_substation":"E-01", "dam_security":"S-01", "dam_service":"W-04",
	"dam_overlook":"E-02", "dam_spillway":"E-03", "dam_emergency":"M-01",
	"dam_dispatch_east":"C-02",
}
static var _materials: Dictionary = {}
static var _loaded := false
static var _light: GradientTexture2D

static func _load_materials() -> void:
	if _loaded:
		return
	_loaded = true
	var atlas: Image
	if ResourceLoader.exists(ATLAS_PATH):
		var source := load(ATLAS_PATH) as Texture2D
		atlas = source.get_image()
	elif FileAccess.file_exists(ATLAS_PATH):
		atlas = Image.load_from_file(ATLAS_PATH)
	if not atlas or atlas.is_empty():
		return
	var half := atlas.get_size() / 2
	var materials := ["asphalt", "concrete", "water", "metal"]
	for index in range(materials.size()):
		var start := Vector2i(index % 2, index / 2) * half
		var tile := atlas.get_region(Rect2i(start, half))
		tile.resize(384, 384, Image.INTERPOLATE_NEAREST)
		_materials[materials[index]] = ImageTexture.create_from_image(tile)

static func _surface(canvas: Node2D, material: String, bounds: Rect2, tint := Color.WHITE) -> void:
	_load_materials()
	var texture: Texture2D = _materials.get(material)
	if texture:
		canvas.draw_texture_rect(texture, bounds, true, tint)
	else:
		var fallback: Color = {"asphalt": STEEL.darkened(0.25), "concrete": STEEL.lightened(0.2), "water": Color("204052"), "metal": STEEL}.get(material, INK)
		canvas.draw_rect(bounds, fallback * tint)

static func ground(canvas: Node2D, world: Node) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, world.world_size), Color("112935"))
	var land: Rect2 = world.field_camera_rect()
	Architecture.material(canvas, "dam", "ground", land, Color("3c4e4b"), Color("a8b5bc"))
	canvas.draw_rect(land, Color("5f7b88"), false, 12)
	# Aprons and road surfaces share the same collision-free walkable geometry.
	for building in world.buildings:
		var apron: Rect2 = building.rect.grow(34)
		canvas.draw_rect(apron.grow(5), INK)
		_surface(canvas, "concrete", apron, Color("aebac3"))
		canvas.draw_line(apron.position, Vector2(apron.end.x, apron.position.y), Color("758890"), 2)
	var canal: Rect2 = world.raid_water[1]
	for x in [canal.position.x - 47, canal.end.x + 13]:
		_surface(canvas, "concrete", Rect2(x, canal.position.y, 34, canal.size.y), Color("8196a3"))
	_draw_roads(canvas, world.road_points)
	for water in world.raid_water:
		_draw_water(canvas, water, world.raid_bridges)

static func fittings(canvas: Node2D, world: Node) -> void:
	_draw_sluices(canvas, world)
	for index in range(world.raid_bridges.size()):
		_draw_bridge(canvas, world.raid_bridges[index], world._font, index)
	for basin in world.decorations:
		if basin.type == "turbines":
			_draw_turbines(canvas, basin.pos)
	for shrub in world.shrubs:
		world._draw_ground_prop(canvas, shrub.pos, shrub.kind)
	for i in range(world.buildings.size()):
		var b: Dictionary = world.buildings[i]
		_draw_entrance(canvas, world._font, b, i)
	var first_route: PackedVector2Array = world.road_points[0]
	_draw_entry(canvas, world._font, world.spawn_position, first_route[0].direction_to(first_route[1]))

static func _draw_roads(canvas: Node2D, paths: Array) -> void:
	# Bodies first, then lane markings. A junction never gets an overlapping outer curb.
	for line in paths:
		var width := 90.0 if line.size() > 2 else 50.0
		canvas.draw_polyline(line, INK, width + 12)
	for line in paths:
		var width := 90.0 if line.size() > 2 else 50.0
		canvas.draw_polyline(line, Color("4c5963"), width)
		for index in range(line.size() - 1):
			var start: Vector2 = line[index]
			var end: Vector2 = line[index + 1]
			var delta := end - start
			var length := delta.length()
			if length < 2:
				continue
			canvas.draw_set_transform(start, delta.angle())
			_surface(canvas, "asphalt", Rect2(0, -width * 0.5, length, width))
			canvas.draw_set_transform(Vector2.ZERO)
	var lane_marks := PackedVector2Array()
	var side_marks := PackedVector2Array()
	for line in paths:
		if line.size() <= 2:
			continue
		for index in range(line.size() - 1):
			var start: Vector2 = line[index]
			var end: Vector2 = line[index + 1]
			var distance := start.distance_to(end)
			var direction := start.direction_to(end)
			var normal := direction.orthogonal()
			for offset in range(28, int(distance) - 34, 66):
				var at := start + direction * offset
				lane_marks.append(at)
				lane_marks.append(at + direction * 28)
			for side in [-1, 1]:
				var edge: Vector2 = normal * side * 41
				side_marks.append(start + edge + direction * 13)
				side_marks.append(end + edge - direction * 13)
	if not side_marks.is_empty():
		canvas.draw_multiline(side_marks, Color("acb9bb", 0.60), 1.4)
	if not lane_marks.is_empty():
		canvas.draw_multiline(lane_marks, Color("d6b16e", 0.68), 2.6)

static func _draw_water(canvas: Node2D, bounds: Rect2, bridges: Array) -> void:
	canvas.draw_rect(bounds.grow(13), INK)
	_surface(canvas, "concrete", bounds.grow(9), Color("a3b0b7"))
	_surface(canvas, "water", bounds)
	canvas.draw_rect(bounds.grow(-2), Color("577a89", 0.64), false, 2.0)
	canvas.draw_rect(Rect2(bounds.position, Vector2(bounds.size.x, 6)), Color("102432", 0.92))
	canvas.draw_rect(Rect2(bounds.position, Vector2(6, bounds.size.y)), Color("112733", 0.88))
	var edge_froth := PackedVector2Array()
	for y in range(int(bounds.position.y + 14), int(bounds.end.y - 8), 31):
		for x in [bounds.position.x + 8, bounds.end.x - 13]:
			var at := Vector2(x + y % 5, y)
			edge_froth.append(at)
			edge_froth.append(at + Vector2(1, 9 + y % 7))
	if not edge_froth.is_empty():
		canvas.draw_multiline(edge_froth, Color(FOAM, 0.43), 2)
	# Amber shore posts mark genuinely blocked water edges. Leave bridge approaches open.
	for y in range(int(bounds.position.y + 28), int(bounds.end.y - 12), 66):
		for x in [bounds.position.x - 5, bounds.end.x + 5]:
			var point := Vector2(x, y)
			if bridges.any(func(bridge: Rect2) -> bool: return bridge.grow(13).has_point(point)):
				continue
			canvas.draw_rect(Rect2(point - Vector2(3, 6), Vector2(7, 14)), INK)
			canvas.draw_rect(Rect2(point - Vector2(2, 6), Vector2(4, 5)), AMBER.darkened(0.12))

static func _draw_sluices(canvas: Node2D, world: Node) -> void:
	# Style the fixed dam edge between reservoir and canal; the painted deck stays traversable.
	var wall := Rect2(950, 1120, 1600, 47)
	canvas.draw_rect(wall.grow(6), INK)
	_surface(canvas, "concrete", wall, Color("c5cbd1"))
	canvas.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 8)), EDGE)
	canvas.draw_rect(Rect2(950, 1154, 1600, 13), Color("283c48"))
	for x in [1220, 1450, 1680, 1910, 2140]:
		var bay := Rect2(x, 1039, 111, 112)
		canvas.draw_rect(Rect2(bay.position + Vector2(7, 8), bay.size), Color(INK, 0.85))
		_surface(canvas, "concrete", bay, Color("9aadb8"))
		canvas.draw_rect(Rect2(x + 11, 1052, 89, 63), INK)
		_surface(canvas, "metal", Rect2(x + 16, 1057, 79, 53), Color("7d9caf"))
		canvas.draw_rect(Rect2(x + 11, 1116, 89, 6), EDGE)
		for bolt_x in [x + 17, x + 94]:
			canvas.draw_rect(Rect2(bolt_x - 3, 1128, 7, 4), AMBER)
			canvas.draw_rect(Rect2(bolt_x - 2, 1129, 4, 2), SIGNAL)
		canvas.draw_string(world._font, Vector2(x + 38, 1144), "闸 %02d" % (int((x - 1220) / 230) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, SIGNAL)
	_plate(canvas, world._font, Vector2(1521, 1141), Vector2(154, 25), "潮汐水坝 · 调度闸", 13)

static func _draw_bridge(canvas: Node2D, bounds: Rect2, font: Font, index: int) -> void:
	canvas.draw_rect(Rect2(bounds.position + Vector2(0, 10), bounds.size), Color(INK, 0.64))
	canvas.draw_rect(bounds, INK)
	_surface(canvas, "concrete", bounds.grow(-5), Color("bbc7d0"))
	var center := bounds.get_center()
	var seams := PackedVector2Array()
	for x in range(int(bounds.position.x + 36), int(bounds.end.x - 14), 54):
		seams.append(Vector2(x, bounds.position.y + 10))
		seams.append(Vector2(x, bounds.end.y - 10))
	canvas.draw_multiline(seams, Color(INK, 0.65), 2)
	for y in [bounds.position.y + 7, bounds.end.y - 8]:
		canvas.draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), STEEL.darkened(0.24), 5)
		canvas.draw_line(Vector2(bounds.position.x + 3, y - 1), Vector2(bounds.end.x - 3, y - 1), AMBER.darkened(0.24), 2)
		for x in range(int(bounds.position.x + 13), int(bounds.end.x - 4), 36):
			canvas.draw_rect(Rect2(x, y - 5, 5, 10), STEEL.lightened(0.22))
	for direction in [-1, 1]:
		var at := Vector2(center.x + 110 * direction, center.y)
		canvas.draw_polyline(PackedVector2Array([at + Vector2(-11 * direction, -12), at + Vector2(3 * direction, 0), at + Vector2(-11 * direction, 12)]), AMBER, 3)
	canvas.draw_string(font, center + Vector2(-31, 7), "桥 %02d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SIGNAL)

static func _draw_turbines(canvas: Node2D, origin: Vector2) -> void:
	for index in range(3):
		var at := origin + Vector2(index * 100, 0)
		var foundation := Rect2(at - Vector2(40, 38), Vector2(80, 80))
		_surface(canvas, "concrete", foundation, Color("a7b4bc"))
		canvas.draw_rect(foundation, Color(INK, 0.8), false, 3)
		_draw_vent(canvas, at, 28.0)

static func _draw_entry(canvas: Node2D, font: Font, at: Vector2, forward: Vector2) -> void:
	var bounds := Rect2(at - Vector2(92, 65), Vector2(184, 130))
	_surface(canvas, "concrete", bounds, Color("a2afb6"))
	canvas.draw_rect(bounds, STEEL.lightened(0.22), false, 3)
	canvas.draw_arc(at, 42, 0, TAU, 24, AMBER, 3)
	var side := forward.orthogonal() * 14
	canvas.draw_polyline(PackedVector2Array([at - forward * 9 - side, at + forward * 9, at - forward * 9 + side]), SIGNAL, 4)
	_plate(canvas, font, at + Vector2(-83, 70), Vector2(166, 24), "南岸 · 行动进入点", 15)

static func _draw_entrance(canvas: Node2D, font: Font, b: Dictionary, index: int) -> void:
	var r: Rect2 = b.rect
	var door := Vector2(r.get_center().x, r.end.y)
	var apron := Rect2(door - Vector2(45, 4), Vector2(90, 30))
	_surface(canvas, "concrete", apron, Color("c4c3ba"))
	canvas.draw_line(door + Vector2(-38, 21), door + Vector2(38, 21), Color(AMBER, 0.62), 2)
	for side in [-1,1]:
		var foot := door + Vector2(side * 50, 8)
		canvas.draw_rect(Rect2(foot - Vector2(3, 4), Vector2(7, 19)), INK)
		canvas.draw_rect(Rect2(foot - Vector2(3, 4), Vector2(7, 5)), AMBER)
	_draw_lamp(canvas, door + Vector2(-54 if index % 2 == 0 else 54, 7))
	var code := _code(b)
	_plate(canvas, font, door + Vector2(-38, 29), Vector2(76, 22), code, 13)

static func _draw_lamp(canvas: Node2D, at: Vector2) -> void:
	if not _light:
		var falloff := Gradient.new()
		falloff.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
		falloff.colors = PackedColorArray([Color("ffc778", 0.34), Color("e29e57", 0.16), Color("d48032", 0.0)])
		_light = GradientTexture2D.new()
		_light.gradient = falloff
		_light.width = 96
		_light.height = 96
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5, 0.5)
		_light.fill_to = Vector2(1.0, 0.5)
	canvas.draw_texture_rect(_light, Rect2(at - Vector2(49, 33), Vector2(100, 94)), false)
	canvas.draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), INK)
	canvas.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 5)), SIGNAL)

static func _code(b: Dictionary) -> String:
	if b.has("feature"):
		return {"military":"M-02", "research":"R-01", "launch":"L-01"}.get(b.feature, "T-01")
	return SECTOR_CODES.get(b.id, "T-01")

static func _plate(canvas: Node2D, font: Font, pos: Vector2, size: Vector2, caption: String, font_size: int) -> void:
	canvas.draw_rect(Rect2(pos, size), INK)
	canvas.draw_rect(Rect2(pos, Vector2(3, size.y)), AMBER)
	canvas.draw_rect(Rect2(pos + Vector2(3, 0), Vector2(size.x - 3, 1)), EDGE)
	canvas.draw_string(font, pos + Vector2(9, (size.y + font_size) * 0.5 - 3), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 14, font_size, SIGNAL)

static func room(canvas: Node2D, world: Node, b: Dictionary) -> void:
	var r: Rect2 = b.rect
	var inside := r.grow(-9)
	canvas.draw_rect(r, INK)
	_surface(canvas, "concrete", inside, Color("b2c0c9"))
	canvas.draw_rect(inside.grow(-5), Color("2b3b44", 0.56), false, 3)
	for wall in b.collision_walls:
		_surface(canvas, "metal", wall, Color("bacbd2"))
		canvas.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 2)), EDGE)
	var threshold := Vector2(r.get_center().x, r.end.y - 7)
	canvas.draw_line(threshold + Vector2(-39, 0), threshold + Vector2(39, 0), STEEL, 3)
	for side in [-1, 1]:
		var post := threshold + Vector2(side * 41, -5)
		canvas.draw_rect(Rect2(post - Vector2(3, 8), Vector2(6, 17)), INK)
		canvas.draw_rect(Rect2(post - Vector2(3, 6), Vector2(6, 10)), AMBER)
	for top in [r.position.y + 58, r.position.y + 139]:
		canvas.draw_rect(Rect2(r.position.x + 3, top, 7, 34), Color("8cb5bd"))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + 12, top), Vector2(r.position.x + 12, top + 33), Vector2(r.position.x + 90, top + 57), Vector2(r.position.x + 90, top + 33)]), Color("a5c8ce", 0.12))
	if b.has("feature"):
		world._draw_feature20(canvas, b)
		return
	for side in [-1,1]:
		var point := Vector2(r.get_center().x + side*27, r.end.y - 19)
		canvas.draw_dashed_line(point,point-Vector2(0,r.size.y*0.33),Color(AMBER,0.55),2,12)

static func roof(canvas: Node2D, world: Node, b: Dictionary) -> void:
	var r: Rect2 = b.rect.grow(3)
	canvas.draw_rect(Rect2(r.position + Vector2(12, 17), r.size), Color(INK, 0.68))
	canvas.draw_rect(r.grow(2), INK)
	var tint: Color = {"blue":Color("b4c7d4"), "brown":Color("cbb9aa"), "red":Color("d3ab9c"), "olive":Color("abb7a8")}.get(b.color, Color("b4c7d4"))
	_surface(canvas, "metal", r.grow(-4), tint)
	canvas.draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(r.size.x - 8, 2)), EDGE)
	canvas.draw_rect(Rect2(r.position + Vector2(4, r.size.y - 9), Vector2(r.size.x - 8, 7)), STEEL.darkened(0.37))
	for y in range(int(r.position.y + 49), int(r.end.y - 24), 68):
		canvas.draw_line(Vector2(r.position.x + 7, y), Vector2(r.end.x - 7, y), Color(INK, 0.73), 3)
		canvas.draw_line(Vector2(r.position.x + 8, y - 2), Vector2(r.end.x - 8, y - 2), Color(EDGE, 0.56), 1)
	var vent := Vector2(r.end.x - 50, r.position.y + 46)
	_draw_vent(canvas, vent, 22.0)
	canvas.draw_rect(Rect2(vent + Vector2(-6, 18), Vector2(12, r.size.y - 94)), STEEL.darkened(0.25))
	canvas.draw_rect(Rect2(vent + Vector2(-6, 18), Vector2(3, r.size.y - 94)), EDGE.darkened(0.15))
	canvas.draw_string(world._font, r.position + Vector2(23, 75), _code(b), HORIZONTAL_ALIGNMENT_LEFT, -1, 50, Color("c3c9c4", 0.66))
	if b.profile in ["tech", "fuel"]:
		for x in [0, 48]:
			var panel := Rect2(r.get_center() + Vector2(x - 46, -45), Vector2(40, 65))
			canvas.draw_rect(panel, INK)
			canvas.draw_rect(panel.grow(-3), Color("386277"))
			for row in range(5):
				var pos := panel.position + Vector2(4, row * 11 + 7)
				canvas.draw_line(pos, pos + Vector2(32, 0), Color("89aebd"), 2)
	_plate(canvas, world._font, Vector2(r.position.x + 12, r.end.y - 38), Vector2(minf(r.size.x - 24, 245.0), 27), b.label, 15)

static func _draw_vent(canvas: Node2D, at: Vector2, radius: float) -> void:
	var side := Vector2.ONE * radius
	canvas.draw_rect(Rect2(at - side, side * 2), INK)
	canvas.draw_rect(Rect2(at - side + Vector2(2, 1), side * 2 - Vector2(5, 5)), STEEL)
	canvas.draw_circle(at, radius * 0.74, INK)
	canvas.draw_arc(at, radius * 0.73, 0, TAU, 16, EDGE, 2)
	for i in range(5):
		var tip := Vector2.from_angle(i * TAU / 5 + 0.21) * radius * 0.62
		canvas.draw_line(at, at + tip, STEEL.lightened(0.23), 4)
	canvas.draw_circle(at, radius * 0.17, EDGE)

static func cover(canvas: Node2D, r: Rect2) -> void:
	canvas.draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(INK, 0.69))
	canvas.draw_rect(r, INK)
	_surface(canvas, "concrete", r.grow(-3), Color("8a9696"))
	canvas.draw_line(r.position+Vector2(6,7),Vector2(r.end.x-6,r.position.y+7),EDGE,2)
	for x in range(int(r.position.x)+12,int(r.end.x)-14,22):
		var low := Vector2(x,r.end.y-6)
		canvas.draw_line(low,low+Vector2(12,-10),AMBER.darkened(0.20),3)
