extends RefCounted
## Static 2D art for the four raid sectors beyond Tidal Dam.

const Architecture = preload("res://scripts/world_art30.gd")
const ATLAS_PATH := "res://assets/world_lighthouse/raid_materials.png"
const ZONES := {
	"lab": {"prefix":"GT", "road":Color("879ba0"), "trim":Color("81cbd0"), "mark":Color("cbebe1"), "ground":Color("adbbb6")},
	"harbor": {"prefix":"RC", "road":Color("637880"), "trim":Color("dca65a"), "mark":Color("efd398"), "ground":Color("a3aeb7")},
	"hell": {"prefix":"HF", "road":Color("857474"), "trim":Color("d67a4d"), "mark":Color("e9ab73"), "ground":Color("9fa0ab")},
	"heaven": {"prefix":"HE", "road":Color("d1d0b9"), "trim":Color("b6a173"), "mark":Color("f5efd2"), "ground":Color("c1cdd0")},
}
const CAPTIONS := {
	"lab_tower":"灰塔遥测", "decontamination":"净化通道", "harbor_crane":"港区吊装", "freighter":"赤海号",
	"hell_furnace":"高温熔炉", "heaven_spire":"棱镜节点",
}
static var _tiles: Dictionary = {}
static var _atlas_loaded := false

static func _load_tiles() -> void:
	if _atlas_loaded:
		return
	_atlas_loaded = true
	var image: Image
	if ResourceLoader.exists(ATLAS_PATH):
		var texture := load(ATLAS_PATH) as Texture2D
		image = texture.get_image()
	elif FileAccess.file_exists(ATLAS_PATH):
		image = Image.load_from_file(ATLAS_PATH)
	if image == null or image.is_empty():
		return
	var dimension := image.get_size() / 2
	var names := ["concrete", "harbor", "hell", "heaven"]
	for index in range(names.size()):
		var offset := Vector2i(index % 2, index / 2) * dimension
		var tile := image.get_region(Rect2i(offset, dimension))
		tile.resize(384, 384, Image.INTERPOLATE_NEAREST)
		_tiles[names[index]] = ImageTexture.create_from_image(tile)

static func _surface(canvas: Node2D, tile: String, rect: Rect2, tint: Color, fallback: Color) -> void:
	_load_tiles()
	var texture: Texture2D = _tiles.get(tile)
	if texture:
		canvas.draw_texture_rect(texture, rect, true, tint)
	else:
		canvas.draw_rect(rect, fallback)

static func ground(canvas: Node2D, world: Node) -> void:
	var zone: String = world.zone_id
	var look: Dictionary = ZONES[zone]
	var palette := Architecture.palette(zone)
	var terrain: Rect2 = world.field_camera_rect()
	canvas.draw_rect(Rect2(Vector2.ZERO, world.world_size), palette[0].darkened(0.22))
	Architecture.material(canvas, zone, "ground", terrain, palette[0], look.ground)
	canvas.draw_rect(terrain, Color(look.trim, 0.32), false, 5)
	for building: Dictionary in world.buildings:
		var bounds: Rect2 = building.rect.grow(28)
		canvas.draw_rect(bounds.grow(4), palette[0])
		_surface(canvas, "concrete", bounds, look.road.lightened(0.18), palette[1])
	_draw_roads(canvas, world.road_points, look, palette[0])
	for water: Rect2 in world.raid_water:
		_draw_water(canvas, water, world.raid_bridges, zone)

static func fittings(canvas: Node2D, world: Node) -> void:
	var zone: String = world.zone_id
	var look: Dictionary = ZONES[zone]
	var palette := Architecture.palette(zone)
	for index in range(world.raid_bridges.size()):
		_draw_bridge(canvas, world.raid_bridges[index], world._font, look, palette[0], index)
	for index in range(world.raid_cover.size()):
		_draw_cover(canvas, world.raid_cover[index], world._font, zone, index)
	for detail: Dictionary in world.decorations:
		_draw_landmark(canvas, world._font, detail, zone)
	for shrub: Dictionary in world.shrubs:
		world._draw_ground_prop(canvas, shrub.pos, shrub.kind)
	Architecture.static_details(canvas, world)
	for index in range(world.buildings.size()):
		var building: Dictionary = world.buildings[index]
		var footprint: Rect2 = building.rect
		var door := Vector2(footprint.get_center().x, footprint.end.y)
		canvas.draw_line(door + Vector2(-38, 13), door + Vector2(38, 13), look.trim, 2)
		if building.get("open_roof",false):
			_plate(canvas,world._font,door+Vector2(-108,21),216,building.label,look.trim,palette[0])
		else:
			_plate(canvas,world._font,door+Vector2(-40,21),80,_sector(zone,index),look.trim,palette[0])
	var entry: Vector2 = world.spawn_position
	var pad := Rect2(entry - Vector2(86, 52), Vector2(172, 104))
	_surface(canvas, "concrete", pad, look.road.lightened(0.13), palette[1])
	canvas.draw_rect(pad, look.trim, false, 3)
	canvas.draw_arc(entry, 33, 0, TAU, 24, look.mark, 3)
	canvas.draw_polyline(PackedVector2Array([entry + Vector2(-9, 13), entry + Vector2(10, 0), entry + Vector2(-9, -13)]), look.mark, 4)
	_plate(canvas, world._font, entry + Vector2(-72, 58), 144, "行动进入点", look.trim, palette[0])

static func _draw_roads(canvas: Node2D, paths: Array, look: Dictionary, dark: Color) -> void:
	# All marks are baked into the terrain canvas after generation.
	var lanes := PackedVector2Array()
	var edges := PackedVector2Array()
	for route in paths:
		var width := 88.0 if route.size() > 2 else 49.0
		canvas.draw_polyline(route, dark, width + 12)
	for route in paths:
		var width := 88.0 if route.size() > 2 else 49.0
		canvas.draw_polyline(route, look.road, width)
		for index in range(route.size() - 1):
			var start: Vector2 = route[index]
			var end: Vector2 = route[index + 1]
			var length := start.distance_to(end)
			if length < 2:
				continue
			var forward := start.direction_to(end)
			canvas.draw_set_transform(start, forward.angle())
			_surface(canvas, "concrete", Rect2(0, -width / 2, length, width), look.road, look.road)
			canvas.draw_set_transform(Vector2.ZERO)
			if route.size() <= 2 or length < 42:
				continue
			for side in [-1, 1]:
				var inset := forward.orthogonal() * (width * 0.5 - 6.0) * float(side)
				edges.append(start + inset + forward * 15)
				edges.append(end + inset - forward * 15)
			for distance in range(28, int(length) - 29, 59):
				var mark := start + forward * float(distance)
				lanes.append(mark)
				lanes.append(mark + forward * 22)
	if not edges.is_empty():
		canvas.draw_multiline(edges, Color(look.trim, 0.62), 2)
	if not lanes.is_empty():
		canvas.draw_multiline(lanes, Color(look.mark, 0.64), 2.5)

static func _draw_water(canvas: Node2D, bounds: Rect2, bridges: Array, zone: String) -> void:
	var look: Dictionary = ZONES[zone]
	var palette := Architecture.palette(zone)
	canvas.draw_rect(bounds.grow(14), palette[0])
	_surface(canvas, "concrete", bounds.grow(10), look.road, palette[1])
	_surface(canvas, zone, bounds, Color.WHITE, palette[1].darkened(0.35))
	canvas.draw_rect(bounds.grow(-3), Color(palette[0], 0.85), false, 5)
	# Keep all shore posts outside the existing traversable bridge footprints.
	for edge in [Rect2(bounds.position, Vector2(bounds.size.x, 0)), Rect2(Vector2(bounds.position.x, bounds.end.y), Vector2(bounds.size.x, 0)), Rect2(bounds.position, Vector2(0, bounds.size.y)), Rect2(Vector2(bounds.end.x, bounds.position.y), Vector2(0, bounds.size.y))]:
		var tangent: Vector2 = edge.size.normalized()
		for offset in range(28, int(edge.size.length()) - 20, 74):
			var p: Vector2 = edge.position + tangent * offset
			if bridges.any(func(bridge: Rect2) -> bool: return bridge.grow(15).has_point(p)):
				continue
			canvas.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 9)), palette[0])
			canvas.draw_rect(Rect2(p - Vector2(3, 4), Vector2(6, 3)), look.trim)

static func _draw_bridge(canvas: Node2D, bounds: Rect2, font: Font, look: Dictionary, dark: Color, index: int) -> void:
	canvas.draw_rect(Rect2(bounds.position + Vector2(4, 8), bounds.size), Color(dark, 0.68))
	canvas.draw_rect(bounds, dark)
	_surface(canvas, "concrete", bounds.grow(-4), look.road.lightened(0.14), look.road)
	var horizontal := bounds.size.x >= bounds.size.y
	var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
	var across := Vector2.DOWN if horizontal else Vector2.RIGHT
	var length := bounds.size.x if horizontal else bounds.size.y
	var width := bounds.size.y if horizontal else bounds.size.x
	var start := bounds.get_center() - axis * length / 2
	var seams := PackedVector2Array()
	for distance in range(40, int(length) - 17, 60):
		var mark := start + axis * distance
		seams.append(mark - across * (width * 0.5 - 7))
		seams.append(mark + across * (width * 0.5 - 7))
	if not seams.is_empty():
		canvas.draw_multiline(seams, Color(dark, 0.65), 2)
	for side in [-1, 1]:
		var rail := start + across * (width * 0.5 - 7) * float(side)
		canvas.draw_line(rail, rail + axis * length, dark, 8)
		canvas.draw_line(rail, rail + axis * length, look.trim, 2.5)
		for offset in range(20, int(length), 44):
			var post := rail + axis * offset
			canvas.draw_rect(Rect2(post - Vector2(3, 4), Vector2(6, 8)), look.road.lightened(0.2))
	canvas.draw_string(font, bounds.get_center() + Vector2(-29, 6), "桥 %02d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, look.mark)

static func _draw_cover(canvas: Node2D, bounds: Rect2, font: Font, zone: String, index: int) -> void:
	var look: Dictionary = ZONES[zone]
	var palette := Architecture.palette(zone)
	canvas.draw_rect(Rect2(bounds.position + Vector2(5, 7), bounds.size), Color(palette[0], 0.64))
	canvas.draw_rect(bounds, palette[0])
	var inset := bounds.grow(-4)
	if zone!="harbor" or bounds.size.x<150:
		_surface(canvas,"concrete",inset,look.road,palette[1])
		canvas.draw_line(inset.position+Vector2(3,3),Vector2(inset.end.x-3,inset.position.y+3),look.road.lightened(0.2),2)
		for x in range(int(inset.position.x)+7,int(inset.end.x)-14,22):
			var low := Vector2(x,inset.end.y-3)
			canvas.draw_line(low,low+Vector2(12,-10),look.trim.darkened(0.10),3)
		return
	var tint: Color = [Color("97b7c9"), Color("dbbc9c"), Color("a9bd89"), Color("c5b9b7")][index % 4]
	Architecture.material(canvas, zone, "roof", inset, palette[1], tint)
	canvas.draw_rect(Rect2(inset.position, Vector2(inset.size.x, 3)), look.trim)
	for x in range(int(inset.position.x + 7), int(inset.end.x - 8), 11):
		canvas.draw_line(Vector2(x, inset.position.y + 6), Vector2(x, inset.end.y - 4), Color(palette[0], 0.52), 2)
	canvas.draw_rect(Rect2(inset.end - Vector2(17, inset.size.y), Vector2(10, inset.size.y)), palette[0])
	canvas.draw_string(font, inset.position + Vector2(18, 27), _sector(zone, index), HORIZONTAL_ALIGNMENT_LEFT, inset.size.x - 24, 13, look.mark)

static func _sector(zone: String, index: int) -> String:
	return "%s-%02d" % [ZONES[zone].prefix, index + 1]

static func _plate(canvas: Node2D, font: Font, point: Vector2, width: float, text: String, tint: Color, dark: Color) -> void:
	canvas.draw_rect(Rect2(point, Vector2(width, 24)), dark)
	canvas.draw_rect(Rect2(point, Vector2(3, 24)), tint)
	canvas.draw_string(font, point + Vector2(9, 17), text, HORIZONTAL_ALIGNMENT_LEFT, width - 14, 13, tint.lightened(0.29))

static func room(canvas: Node2D, world: Node, building: Dictionary) -> void:
	Architecture.room(canvas, world, building, false)
	if building.has("feature"):
		world._draw_feature20(canvas, building)
		return
	var bounds: Rect2 = building.rect
	var look: Dictionary = ZONES[world.zone_id]
	var outline := bounds.grow(-23)
	canvas.draw_rect(outline, Color(look.trim, 0.46), false, 2)
	var interior := bounds.get_center()
	match str(world.zone_id):
		"lab", "harbor":
			for side in [-1, 1]:
				var at := Vector2(interior.x + side * 27, bounds.end.y-20)
				canvas.draw_dashed_line(at,at-Vector2(0,bounds.size.y*0.33),Color(look.trim,0.46),2,12)
		"hell":
			_seal(canvas, interior, 42, look.trim, true)
		"heaven":
			_seal(canvas, interior, 44, look.trim, false)

static func roof(canvas: Node2D, world: Node, building: Dictionary, index: int) -> void:
	var zone: String = world.zone_id
	var look: Dictionary = ZONES[zone]
	var palette := Architecture.palette(zone)
	var bounds: Rect2 = building.rect.grow(4)
	canvas.draw_rect(Rect2(bounds.position + Vector2(10, 15), bounds.size), Color(palette[0], 0.54))
	canvas.draw_rect(bounds.grow(2), palette[0])
	var tint: Color = [Color("bfcbd4"), Color("d1bbb0"), Color("acbfc8")][index % 3]
	Architecture.material(canvas, zone, "roof", bounds.grow(-5), palette[1], tint)
	canvas.draw_rect(bounds.grow(-5), Color(look.trim, 0.49), false, 2)
	canvas.draw_rect(Rect2(Vector2(bounds.position.x + 5, bounds.end.y - 10), Vector2(bounds.size.x - 10, 5)), palette[0])
	var center := bounds.get_center()
	match zone:
		"lab":
			for side in [-1, 1]:
				var at := Vector2(center.x + side * 43, bounds.position.y + 61)
				_machine(canvas, at, 28, look.trim, palette)
				canvas.draw_line(at + Vector2(0, 25), at + Vector2(0, 58), palette[0], 8)
				canvas.draw_line(at + Vector2(0, 25), at + Vector2(0, 58), palette[1], 3)
		"harbor":
			for stripe in range(-1, 2):
				var y := center.y + stripe * 37
				canvas.draw_line(Vector2(bounds.position.x + 9, y), Vector2(bounds.end.x - 9, y), palette[0], 8)
				canvas.draw_line(Vector2(bounds.position.x + 10, y - 2), Vector2(bounds.end.x - 10, y - 2), Color(look.trim, 0.49), 2)
			_machine(canvas, bounds.position + Vector2(bounds.size.x - 42, 49), 24, look.trim, palette)
		"hell":
			_seal(canvas, center - Vector2(0, 9), 60, look.trim, true)
			for side in [-1, 1]:
				_machine(canvas, center + Vector2(side * bounds.size.x * 0.31, -26), 25, Color("ee8654"), palette)
		"heaven":
			_seal(canvas, center - Vector2(0, 7), 61, look.mark, false)
			for side in [-1, 1]:
				var at := center + Vector2(side * bounds.size.x * 0.29, -8)
				var glass := Rect2(at - Vector2(19, 47), Vector2(38, 94))
				canvas.draw_rect(glass, palette[0])
				canvas.draw_rect(glass.grow(-4), Color("588c9d"))
				canvas.draw_line(at - Vector2(0, 42), at + Vector2(0, 42), look.mark, 2)
	var code_shade := palette[2] as Color
	canvas.draw_string(world._font, bounds.position + Vector2(19, 35), _sector(zone, index), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(code_shade, 0.89))
	_plate(canvas, world._font, Vector2(bounds.position.x + 12, bounds.end.y - 38), minf(bounds.size.x - 24, 235), building.label, look.trim, palette[0])

static func _machine(canvas: Node2D, center: Vector2, radius: float, glow: Color, palette: Array) -> void:
	var bounds := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	canvas.draw_rect(bounds, palette[0])
	canvas.draw_rect(bounds.grow(-3), palette[1])
	canvas.draw_circle(center, radius * 0.75, palette[0])
	canvas.draw_arc(center, radius * 0.68, 0, TAU, 20, Color(glow, 0.8), 2)
	for index in range(4):
		var tip := Vector2.from_angle(index * PI / 2 + 0.55) * radius * 0.55
		canvas.draw_line(center, center + tip, palette[2], 4)
	canvas.draw_circle(center, radius * 0.17, glow)

static func _seal(canvas: Node2D, center: Vector2, radius: float, color: Color, angular: bool) -> void:
	var sides := 8 if angular else 32
	canvas.draw_arc(center, radius, PI / 4, TAU + PI / 4, sides, Color(color, 0.84), 3)
	canvas.draw_arc(center, radius * 0.74, PI / 4, TAU + PI / 4, sides, Color(color, 0.62), 2)
	for index in range(8):
		var direction := Vector2.from_angle(index * TAU / 8)
		canvas.draw_line(center + direction * radius * 0.7, center + direction * (radius + 10), Color(color, 0.77), 2)
	canvas.draw_colored_polygon(PackedVector2Array([center - Vector2(0, radius * 0.52), center + Vector2(radius * 0.25, 0), center + Vector2(0, radius * 0.52), center - Vector2(radius * 0.25, 0)]), Color(color, 0.56))

static func _draw_landmark(canvas: Node2D, font: Font, detail: Dictionary, zone: String) -> void:
	var point: Vector2 = detail.pos
	var kind: String = detail.type
	var look: Dictionary = ZONES[zone]
	var palette := Architecture.palette(zone)
	match kind:
		"lab_tower":
			var station := Rect2(point - Vector2(61, 74), Vector2(122, 146))
			canvas.draw_rect(station.grow(5), palette[0])
			_surface(canvas, "concrete", station, look.road, palette[1])
			for offset in [-32, 33]:
				var at := point + Vector2(0, offset)
				_machine(canvas, at, 28, look.trim, palette)
			canvas.draw_line(point + Vector2(-53, 0), point + Vector2(53, 0), look.trim, 4)
		"decontamination":
			for index in range(3):
				var module := Rect2(point + Vector2(index * 40 - 60, -34), Vector2(31, 68))
				canvas.draw_rect(module, palette[0])
				canvas.draw_rect(module.grow(-3), look.road)
				canvas.draw_rect(Rect2(module.position + Vector2(5, 13), Vector2(21, 5)), look.trim)
		"harbor_crane":
			var footing := Rect2(point - Vector2(39, 43), Vector2(78, 86))
			canvas.draw_rect(footing, palette[0])
			_surface(canvas, "concrete", footing.grow(-4), look.road, palette[1])
			for offset in [-24, 24]:
				var rail := point + Vector2(0, offset)
				canvas.draw_line(rail + Vector2(10, 9), rail + Vector2(225, 9), Color("131c21", 0.45), 15)
				canvas.draw_line(rail, rail + Vector2(214, 0), palette[0], 13)
				canvas.draw_line(rail, rail + Vector2(214, 0), look.trim, 6)
			for index in range(7):
				var beam := point + Vector2(13 + index * 28, -23)
				canvas.draw_line(beam, beam + Vector2(19, 46), look.trim.darkened(0.22), 4)
			canvas.draw_rect(Rect2(point + Vector2(167, -25), Vector2(34, 50)), palette[0])
			canvas.draw_rect(Rect2(point + Vector2(170, -20), Vector2(27, 28)), Color("89beca"))
		"freighter":
			var hull := Rect2(point + Vector2(-150, -255), Vector2(300, 680))
			canvas.draw_colored_polygon(PackedVector2Array([hull.position + Vector2(0, 57), hull.position + Vector2(150, -35), hull.position + Vector2(300, 57), hull.end, Vector2(hull.position.x, hull.end.y)]), Color("1c2936"))
			_surface(canvas, "concrete", hull.grow(-10), Color("9ba3a2"), palette[1])
			canvas.draw_rect(hull.grow(-10), Color("b49c76"), false, 4)
			for y in [96, 166, 237]:
				for x in [-116, 44]:
					var rack := Rect2(point + Vector2(x, y), Vector2(70, 37))
					canvas.draw_rect(rack, Color("30454f"), false, 3)
					canvas.draw_line(rack.position, rack.end, Color(look.trim, 0.53), 2)
		"rail_lines":
			var sleepers := PackedVector2Array()
			for x in range(0, 3900, 36):
				sleepers.append(point + Vector2(x, -9))
				sleepers.append(point + Vector2(x, 44))
			canvas.draw_multiline(sleepers, Color("665a51"), 7)
			for y in [0, 34]:
				canvas.draw_line(point + Vector2(0, y), point + Vector2(3900, y), Color("b0a292"), 4)
			return
		"hell_furnace":
			var pad := Rect2(point - Vector2(76, 63), Vector2(152, 123))
			canvas.draw_rect(pad.grow(4), palette[0])
			Architecture.material(canvas, zone, "roof", pad, palette[1])
			_seal(canvas, point, 36, Color("ee8751"), true)
			for offset in [-53, 53]:
				_machine(canvas, point + Vector2(offset, -27), 18, Color("ff9357"), palette)
				canvas.draw_line(point + Vector2(offset, 0), point + Vector2(offset, 49), Color("e6a26f"), 3)
		"heaven_spire":
			canvas.draw_circle(point + Vector2(6, 10), 61, Color(palette[0], 0.39))
			canvas.draw_circle(point, 57, Color("b9c5c1"))
			_seal(canvas, point, 43, look.mark, false)
			var jewel := PackedVector2Array([point + Vector2(0, -34), point + Vector2(25, -2), point + Vector2(0, 40), point - Vector2(25, 0)])
			canvas.draw_colored_polygon(jewel, Color("638a9c"))
			canvas.draw_colored_polygon(PackedVector2Array([jewel[0], point + Vector2(2, 0), jewel[2], jewel[3]]), Color("c4e2db"))
	if CAPTIONS.has(kind):
		var sign_offset := Vector2(-48, 76)
		if kind == "freighter":
			sign_offset.y = 349
		_plate(canvas, font, point + sign_offset, 110, CAPTIONS[kind], look.trim, palette[0])
