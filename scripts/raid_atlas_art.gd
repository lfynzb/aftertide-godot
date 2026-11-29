extends RefCounted
## Paint each authored chart once. Moving player/loot markers live on other canvases.
const EastAnnex = preload("res://scripts/raid_east_annex.gd")
const AnnexArt = preload("res://scripts/raid_annex_art.gd")
const RaidArt = preload("res://scripts/lighthouse_raid_art.gd")
const DamArt = preload("res://scripts/lighthouse_dam_art.gd")
const Facades = preload("res://scripts/world_facades.gd")
const INK := Color("203039")
const PAPER := Color("e2d9bf")
const ATLASES := "res://assets/world_lighthouse/atlas/"
const DAM := {"road": Color("737e7b"), "trim": Color("c0a26a"), "mark": Color("ebd9ab")}
const ROAD := {"dam": "harbor_ground", "lab": "lab_ground", "harbor": "harbor_ground", "hell": "harbor_ground", "heaven": "lab_ground"}
const STONE_TINT := {"dam":Color("c3c4ad"), "lab":Color("a6b7ab"), "harbor":Color("b6bec0"), "hell":Color("aaa8ad"), "heaven":Color("c4cfc9")}
const FLOOR_COLOR := {"dam":Color("535b54"), "lab":Color("515f60"), "harbor":Color("4c5b62"), "hell":Color("594748"), "heaven":Color("798586")}
const EMBANKMENT := {"dam":Color("a0a08c"), "harbor":Color("85959a"), "hell":Color("793f32"), "heaven":Color("caa970")}
const TITLES := {"sluice":"三联泄洪闸", "towers":"北区冷却双塔", "star":"黄道星盘", "furnace":"中央铸炉", "chapel":"信标教堂", "crane":"赤港门吊", "freighter":"赤海号"}
static var textures: Dictionary = {}

static func texture(key: String) -> Texture2D:
	if not textures.has(key):
		var path := ATLASES + key + ".webp"
		if ResourceLoader.exists(path):
			textures[key] = load(path)
		elif FileAccess.file_exists(path):
			# Also supports immediately running an unimported development checkout.
			textures[key] = ImageTexture.create_from_image(Image.load_from_file(path))
	return textures.get(key)

static func material(canvas: Node2D, rect: Rect2, key: String, tint := Color.WHITE) -> void:
	var tile := texture(key)
	if tile:
		canvas.draw_texture_rect(tile, rect, true, tint)
	else:
		canvas.draw_rect(rect, tint)

static func _motif(canvas: Node2D, kind: String, center: Vector2, extent: Vector2, tint := Color.WHITE) -> void:
	var sprite := texture(kind)
	if sprite:
		canvas.draw_texture_rect(sprite, Rect2(center - extent * 0.5, extent), false, tint)

static func ground(canvas: Node2D, world: Node) -> void:
	var zone: String = world.zone_id
	var look: Dictionary = RaidArt.ZONES.get(zone, DAM)
	var edge: Rect2 = world.field_camera_rect()
	canvas.draw_rect(Rect2(Vector2.ZERO, world.world_size), INK)
	if world.raid_layout_version >= 3:
		canvas.draw_rect(edge,FLOOR_COLOR[zone])
		material(canvas,edge,zone+"_ground",Color(STONE_TINT[zone],.58))
	else:
		material(canvas,edge,zone+"_ground",STONE_TINT[zone])
	canvas.draw_rect(edge, Color(INK, .80), false, 8)
	var annex: Dictionary = world.annex_terrain
	if not annex.is_empty():
		var origin := Vector2(annex.left,0)
		AnnexArt.land(canvas,zone,Rect2(origin,world.world_size-origin))
	for b: Dictionary in world.buildings:
		var yard: Rect2 = b.rect.grow(23)
		canvas.draw_rect(yard.grow(2), Color(INK, .6))
		material(canvas, yard, "lab_ground", Color("a9aba1"))
	_roads(canvas, world, look)
	for water: Rect2 in world.raid_water:
		canvas.draw_rect(water.grow(12), INK)
		canvas.draw_rect(water.grow(7), EMBANKMENT.get(zone, INK))
	if zone == "heaven":
		_heaven_courtyard(canvas)
	var entry: Vector2 = world.spawn_position
	canvas.draw_arc(entry, 44, PI*.15, PI*.85, 20, look.trim, 3, true)
	canvas.draw_arc(entry, 44, PI*1.15, PI*1.85, 20, look.trim, 3, true)

static func banks_and_decks(canvas: Node2D, world: Node) -> void:
	for water: Rect2 in world.raid_water:
		canvas.draw_rect(water.grow(-3), Color(INK, .35), false, 5)
	if not world.annex_terrain.is_empty():
		AnnexArt.crossings(canvas,world.zone_id,world.annex_terrain,texture)

## Each batch retains its own actual draw bounds, so offscreen vegetation and
## architecture are culled by the renderer without rebuilding any camera lists.
static func batches(world: Node) -> Dictionary:
	var result := {}
	for bridge: Rect2 in world.raid_bridges:
		if bridge != world.raid_deck_bounds:
			add_to_batch(result,bridge.get_center(),0,"bridges",bridge)
	for i in range(world.raid_cover.size()):
		add_to_batch(result,world.raid_cover[i].get_center(),0,"cover",[i,world.raid_cover[i]])
	for d: Dictionary in world.decorations:
		if d.type not in ["furnace","chapel"]:
			add_to_batch(result,d.pos,1,"landmarks",d)
	for h: Dictionary in world.raid_hazards:
		add_to_batch(result,h.pos,1,"hazards",h)
	for shrub: Dictionary in world.shrubs:
		add_to_batch(result,shrub.pos,2,"plants",shrub)
	for b: Dictionary in world.buildings:
		add_to_batch(result,b.rect.get_center(),2,"doors",b)
	return result

static func add_to_batch(result: Dictionary, point: Vector2, layer: int, kind: String, value: Variant) -> void:
	var cell := Vector3i(floori(point.x/768),floori(point.y/768),layer)
	var batch: Dictionary = result.get_or_add(cell,{})
	var entries: Array = batch.get_or_add(kind,[])
	entries.append(value)

static func paint_batch(canvas: Node2D, world: Node, batch: Dictionary) -> void:
	var zone: String = world.zone_id
	var look: Dictionary = RaidArt.ZONES.get(zone,DAM)
	for bridge: Rect2 in batch.get("bridges",[]):
		if zone == "heaven" and bridge.size.x > bridge.size.y:
			for gap: Rect2 in world.raid_water:
				if gap.intersects(bridge):
					_cloud_arcade(canvas, bridge.intersection(gap))
		_bridge(canvas, bridge, zone, look.trim, world.road_points)
	for entry: Array in batch.get("cover",[]):
		var i: int = entry[0]
		var cover: Rect2 = entry[1]
		if zone == "lab" and cover.size.x > 180: # Tower sprites draw both foundations.
			continue
		if zone == "harbor" and cover.size.x >= 150:
			var cargo: String = ["cargo_red","cargo_blue","cargo_sage"][i%3]
			canvas.draw_rect(Rect2(cover.position+Vector2(3,5),cover.size),Color(INK,.48))
			_motif(canvas,cargo,cover.get_center(),cover.size)
		elif zone == "heaven":
			_motif(canvas,"cloister_ruin",cover.get_center(),cover.size+Vector2(9,12))
		elif zone == "dam":
			DamArt.cover(canvas, cover)
		else:
			RaidArt._draw_cover(canvas, cover, world._font, zone, i)
	for detail: Dictionary in batch.get("landmarks",[]):
		var kind: String = detail.type
		match kind:
			"star", "sluice", "towers", "crane","freighter":
				_motif(canvas, kind, detail.pos, detail.size)
			"rail_lines":
				_railway(canvas, detail.pos, detail.size.x)
			"pump":
				DamArt._draw_turbines(canvas, detail.pos)
			"decon":
				RaidArt._draw_landmark(canvas, world._font, {"type":"decontamination","pos":detail.pos}, zone)
	for hazard: Dictionary in batch.get("hazards",[]):
		_hazard(canvas,hazard)
	for shrub: Dictionary in batch.get("plants",[]):
		if zone == "heaven":
			var p: Vector2 = shrub.pos
			canvas.draw_line(p + Vector2(-4,2), p + Vector2(3,-2), Color("687975"), 2)
			if shrub.kind % 2 == 0:
				canvas.draw_circle(p + Vector2(2,-1), 2.4, Color("7397b3"))
				canvas.draw_circle(p + Vector2(-3,1), 1.8, Color("8c97ba"))
		else:
			world._draw_ground_prop(canvas, shrub.pos, shrub.kind)
	for b: Dictionary in batch.get("doors",[]):
		var r: Rect2 = b.rect
		if zone == "harbor":
			AnnexArt.loading_rails(canvas, b)
		var south := Vector2(r.get_center().x, r.end.y + 7)
		_threshold(canvas, south, look.trim)
		if b.get("through_door", false):
			_threshold(canvas, Vector2(south.x, r.position.y - 7), look.trim)

static func _roads(canvas: Node2D, world: Node, look: Dictionary) -> void:
	var zone: String = world.zone_id
	var tint: Color = {"dam":Color("bbb9ae"), "lab":Color("afbbb6"), "harbor":Color("bcb6aa"), "hell":Color("bbada4"), "heaven":Color("d6d3c4")}[zone]
	var carriageway := 96. if zone in ["harbor","heaven"] else 86.
	var roads: Array[Dictionary] = []
	for route: PackedVector2Array in world.road_points:
		if route.size() < 2:
			continue
		var access: bool = world.raid_layout_version >= EastAnnex.VERSION and EastAnnex.is_access_road(zone,route)
		roads.append({"path":route, "width":50. if access else carriageway, "marked":not access})
	if roads.is_empty():
		return
	_taper_termini(roads)
	# Lay every kerb first, then pave the whole network in shared world UVs.
	# An adjoining branch covers the inside kerb automatically.
	_road_surface(canvas,roads,2.8,Color("565956"),null)
	_road_surface(canvas,roads,0.,tint,texture(ROAD[zone]))
	var paint: Color = look.mark
	paint.a = .47 if zone in ["dam","lab","harbor"] else .32
	var marks := PackedVector2Array()
	for index in roads.size():
		if not roads[index].marked:
			continue
		var route: PackedVector2Array = roads[index].path
		var travelled := 0.
		var step := 70. if zone in ["dam","harbor","lab"] else 104.
		var mark_length := 19. if zone != "heaven" else 9.
		for j in range(1,route.size()):
			var start := route[j-1]
			var end := route[j]
			var length := start.distance_to(end)
			var axis := start.direction_to(end)
			# Carry stripe phase over vertices. Keep turn vertices, junctions,
			# thresholds and shared segments clear of partial or doubled stripes.
			var d := fposmod(step*.5-travelled,step)
			while d < length:
				if d > mark_length*.5 and length-d > mark_length*.5:
					var p := start+axis*d
					if _can_mark(p,roads,index,j):
						marks.append(p-axis*mark_length*.5)
						marks.append(p+axis*mark_length*.5)
				d += step
			travelled += length
	if not marks.is_empty():
		canvas.draw_multiline(marks,paint,2.,true)

## Narrow the end of a main road where it turns directly into a doorway lane.
## The local transition avoids a wide square tongue jutting past the corner.
static func _taper_termini(roads: Array[Dictionary]) -> void:
	for i in roads.size():
		var road: Dictionary = roads[i]
		if not road.marked:
			continue
		var path: PackedVector2Array = road.path
		for end in [0,-1]:
			var node: Vector2 = path[end]
			var joins_lane := false
			var joins_trunk := false
			for j in roads.size():
				if j == i:
					continue
				var other: PackedVector2Array = roads[j].path
				if not roads[j].marked:
					if node.distance_to(other[0]) < 1. or node.distance_to(other[-1]) < 1.:
						joins_lane = true
				else:
					for k in range(1,other.size()):
						if other[k] != other[k-1] and Geometry2D.get_closest_point_to_segment(node,other[k-1],other[k]).distance_to(node) < 1.:
							joins_trunk = true
							break
			if joins_lane and not joins_trunk:
				road["narrow_start" if end==0 else "narrow_end"] = true

static func _can_mark(point: Vector2, roads: Array[Dictionary], own: int, segment: int) -> bool:
	for index in roads.size():
		var route: PackedVector2Array = roads[index].path
		var clearance := float(roads[index].width)*.5 + 9.
		if index == own and (point.distance_to(route[0]) < clearance or point.distance_to(route[-1]) < clearance):
			return false
		for j in range(1,route.size()):
			if index == own and absi(j-segment) <= 1:
				continue
			var a := route[j-1]
			var b := route[j]
			if a.is_equal_approx(b):
				continue
			if Geometry2D.get_closest_point_to_segment(point,a,b).distance_squared_to(point) < clearance*clearance:
				return false
	return true

## Segments are rectangles. Each turn gets only its exposed circular sector.
## The radius stays bounded even if two roads double back at an acute angle.
static func road_triangles(roads: Array[Dictionary], shoulder: float) -> Dictionary:
	var vertices := PackedVector2Array()
	var indices := PackedInt32Array()
	for road: Dictionary in roads:
		var route: PackedVector2Array = road.path
		var radius := float(road.width)*.5 + shoulder
		var door_radius := 25.+shoulder
		var previous_axis := Vector2.ZERO
		for j in range(1,route.size()):
			var a := route[j-1]
			var b := route[j]
			var length := a.distance_to(b)
			if length < .1:
				continue
			var axis := a.direction_to(b)
			var normal := axis.orthogonal()
			var span_start := a
			var span_end := b
			if j==1 and road.get("narrow_start",false):
				span_start = a+axis*minf(68.,length*.45)
				_pave_segment(vertices,indices,a,span_start,normal,door_radius,radius)
				_round_join(vertices,indices,a,-normal*door_radius,PI)
			if j==route.size()-1 and road.get("narrow_end",false):
				span_end = b-axis*minf(68.,length*.45)
				_pave_segment(vertices,indices,span_end,b,normal,radius,door_radius)
				_round_join(vertices,indices,b,normal*door_radius,PI)
			_pave_segment(vertices,indices,span_start,span_end,normal,radius,radius)
			if previous_axis != Vector2.ZERO:
				var turn := previous_axis.angle_to(axis)
				if absf(turn) > .001:
					var edge := previous_axis.orthogonal()*signf(turn)*radius
					_round_join(vertices,indices,a,edge,turn)
			previous_axis = axis
	return {"vertices":vertices,"indices":indices}

static func _pave_segment(vertices: PackedVector2Array, indices: PackedInt32Array, a: Vector2, b: Vector2, normal: Vector2, start_width: float, end_width: float) -> void:
	var first := vertices.size()
	vertices.append_array(PackedVector2Array([a-normal*start_width,b-normal*end_width,b+normal*end_width,a+normal*start_width]))
	indices.append_array(PackedInt32Array([first,first+1,first+2,first,first+2,first+3]))

static func _round_join(vertices: PackedVector2Array, indices: PackedInt32Array, center: Vector2, edge: Vector2, turn: float) -> void:
	var first := vertices.size()
	var slices := maxi(1,ceili(absf(turn)*5.))
	vertices.append(center)
	for slice in range(slices+1):
		vertices.append(center+edge.rotated(turn*float(slice)/slices))
		if slice:
			indices.append_array(PackedInt32Array([first,first+slice,first+slice+1]))

static func _road_surface(canvas: Node2D, roads: Array[Dictionary], shoulder: float, tint: Color, tile: Texture2D) -> void:
	var mesh := road_triangles(roads,shoulder)
	var vertices: PackedVector2Array = mesh.vertices
	var indices: PackedInt32Array = mesh.indices
	if indices.is_empty():
		return
	var uv := PackedVector2Array()
	var tile_rid := RID()
	if tile:
		tile_rid = tile.get_rid()
		for vertex in vertices:
			uv.append(vertex/256.)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,vertices,PackedColorArray([tint]),uv,PackedInt32Array(),PackedFloat32Array(),tile_rid)

static func _bridge(canvas: Node2D, r: Rect2, zone: String, trim: Color, roads: Array) -> void:
	var deck: String = "heaven_ground" if zone == "heaven" else "lab_grate"
	canvas.draw_rect(Rect2(r.position + Vector2(3,4),r.size),Color(INK,.32))
	if zone in ["dam","harbor","hell"]:
		DamArt._surface(canvas, "metal" if zone == "hell" else "concrete", r, Color("a8b8bd") if zone == "dam" else Color("c9b8a8"))
	else:
		material(canvas,r,deck,Color("bfccc4"))
	var horizontal := r.size.x >= r.size.y
	var u := Vector2.RIGHT if horizontal else Vector2.DOWN
	var v := Vector2.DOWN if horizontal else Vector2.RIGHT
	var length := maxf(r.size.x,r.size.y)
	var width := minf(r.size.x,r.size.y)
	for d in range(26,int(length)-10,56):
		var seam := r.position+u*d
		canvas.draw_line(seam+v*8,seam+v*(width-8),Color(INK,.43),2)
	for side in [4.,width-4.]:
		var start: Vector2 = r.position+v*side
		for span: Vector2 in _guardrail_spans(start,u,length,roads):
			var a: Vector2 = start + u*span.x
			var b: Vector2 = start + u*span.y
			canvas.draw_line(a,b,INK,4.,true)
			canvas.draw_line(a-v,b-v,trim.darkened(.18),1.4,true)
			for d in range(9,int(span.y-span.x),55):
				canvas.draw_circle(a+u*d,2.,trim)

## A road entering the long side of a landing needs a break in the railing.
static func _guardrail_spans(start: Vector2, axis: Vector2, length: float, roads: Array) -> PackedVector2Array:
	var openings: Array[Vector2] = []
	for route: PackedVector2Array in roads:
		for i in range(1,route.size()):
			var travel := route[i-1].direction_to(route[i])
			if absf(axis.cross(travel)) < .01:
				continue
			var crossing: Variant = Geometry2D.segment_intersects_segment(start,start+axis*length,route[i-1],route[i])
			if crossing != null:
				var position := axis.dot(Vector2(crossing)-start)
				var half_width := 50./absf(axis.cross(travel))
				openings.append(Vector2(maxf(0.,position-half_width),minf(length,position+half_width)))
	openings.sort()
	var spans := PackedVector2Array()
	var cursor := 0.
	for opening in openings:
		if opening.x > cursor+5.:
			spans.append(Vector2(cursor,opening.x))
		cursor = maxf(cursor,opening.y)
	if length > cursor+5.:
		spans.append(Vector2(cursor,length))
	return spans

static func _cloud_arcade(canvas: Node2D, bridge: Rect2) -> void:
	var count := maxi(1, roundi(bridge.size.x / 108.0))
	var bay := bridge.size.x / count
	var edge := Vector2(bridge.position.x, bridge.end.y - 5.0)
	canvas.draw_rect(Rect2(edge + Vector2(5, 0), Vector2(bridge.size.x - 10, 19)), Color("7a8890"))
	for index in range(count):
		var center := edge + Vector2((index + 0.5) * bay, 57.0)
		var half := bay * 0.48
		var inner := half - 9.0
		var skin := Color("b9b5a1")
		for segment in range(8):
			var a := PI + PI * segment / 8.0
			var b := PI + PI * (segment + 1) / 8.0
			var left := Vector2.from_angle(a)
			var right := Vector2.from_angle(b)
			canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(left.x * half, left.y * 48.0),
				center + Vector2(right.x * half, right.y * 48.0),
				center + Vector2(right.x * inner, right.y * 37.0),
				center + Vector2(left.x * inner, left.y * 37.0),
			]), skin.lightened(0.16) if segment < 4 else skin)
			canvas.draw_line(center + Vector2(left.x * half, left.y * 48.0), center + Vector2(left.x * inner, left.y * 37.0), Color("7f837a"), 1.4)
		var pillar := edge + Vector2(bay * index, 12)
		canvas.draw_rect(Rect2(pillar - Vector2(4, 0), Vector2(14, 85)), Color("939b97"))
		canvas.draw_rect(Rect2(pillar - Vector2(5, 0), Vector2(6, 85)), Color("d5cdb5"))
		for joint in range(21, 80, 16):
			canvas.draw_line(pillar + Vector2(-4, joint), pillar + Vector2(9, joint), Color("768082"), 1)
		if index > 0:
			Facades.paint_flag(canvas, pillar + Vector2(3, 5), 33.0)
	canvas.draw_rect(Rect2(edge + Vector2(0, 9), Vector2(bridge.size.x, 6)), Color("e0d6b7"))

static func _heaven_courtyard(canvas: Node2D) -> void:
	# Ground plantings and broken paving leave the existing lanes fully walkable.
	var gardens := [
		Rect2(2760, 2580, 217, 76), Rect2(3540, 2430, 274, 78),
		Rect2(2718, 3130, 118, 137), Rect2(3508, 3244, 240, 93),
	]
	for index in range(gardens.size()):
		var bed: Rect2 = gardens[index]
		canvas.draw_rect(Rect2(bed.position + Vector2(5, 7), bed.size), Color(INK, 0.25))
		canvas.draw_rect(bed.grow(7), Color("c0c2ad"))
		material(canvas, bed, "dam_ground", Color("8d9f73"))
		canvas.draw_rect(bed.grow(4), Color("e3d9bb"), false, 3)
		for flower in range(46):
			var x := fposmod(flower * 48.25 + index * 22.0, bed.size.x - 12.0)
			var y := fposmod(flower * 31.12 + index * 13.0, bed.size.y - 12.0)
			var p := bed.position + Vector2(x + 6, y + 6)
			canvas.draw_line(p - Vector2(1, 3), p + Vector2(1, 5), Color("576f67"), 1.5)
			canvas.draw_rect(Rect2(p - Vector2(2.5, 3), Vector2(5, 3)), Color("7f9bb9") if flower % 3 == 0 else Color("9aa7c6"))
			if flower % 4 == 1:
				canvas.draw_rect(Rect2(p + Vector2(2, 0), Vector2(4, 2)), Color("d3cbac"))

static func hazard_outline(hazard: Dictionary) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for index in range(48):
		var angle := TAU*index/48
		var edge: float = hazard.radius*(.935+.034*sin(5*angle)+.028*cos(7*angle))
		outline.append(hazard.pos+Vector2.from_angle(angle)*edge)
	return outline

static func _hazard(canvas: Node2D, hazard: Dictionary) -> void:
	var center: Vector2 = hazard.pos
	var radius: float = hazard.radius
	var hot: bool = hazard.get("kind","") == "heat"
	var rim := Color("ba7e48") if hot else Color("91aa61")
	canvas.draw_arc(center,radius,0,TAU,56,Color("392d29",.48) if hot else Color("424e38",.62),4,true)
	for segment in range(6):
		var angle := TAU*segment/6
		canvas.draw_arc(center,radius,angle,angle+.52,8,rim,2,true)

static func _railway(canvas: Node2D, start: Vector2, length: float) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var ties := PackedVector2Array()
	for d in range(0,int(length)+1,24):
		var x := float(d)/length
		var p := start + Vector2(d, -118*sin(x*PI))
		var normal := Vector2(118*PI*cos(x*PI)/length,1).normalized()
		left.append(p-normal*15)
		right.append(p+normal*15)
		ties.append(p-normal*23)
		ties.append(p+normal*23)
	canvas.draw_multiline(ties,Color("635747"),7)
	for rail in [left,right]:
		canvas.draw_polyline(rail,INK,6)
		canvas.draw_polyline(rail,Color("b4ad96"),2)

static func _threshold(canvas: Node2D, p: Vector2, brass: Color) -> void:
	canvas.draw_line(p-Vector2(38,0),p+Vector2(38,0),Color("404740"),5)
	for x in range(-32,33,12):
		canvas.draw_line(p+Vector2(x,-2),p+Vector2(x+5,2),brass,2)

static func through_threshold(canvas: Node2D, b: Dictionary) -> void:
	if b.get("through_door", false):
		var r: Rect2 = b.rect
		var top := Vector2(r.get_center().x,r.position.y)
		material(canvas,Rect2(top-Vector2(43,2),Vector2(86,21)),"lab_ground",Color("aeb1a4"))
		_threshold(canvas,top+Vector2(0,10),Color("baac82"))

static func roof(canvas: Node2D, world: Node, b: Dictionary, index: int) -> void:
	var r: Rect2 = b.rect
	var zone: String = world.zone_id
	var skin := zone + "_roof"
	if b.profile == "medical" or b.profile == "house":
		skin = "utility_roof"
	elif b.profile == "farm":
		skin = "lab_roof"
	elif zone == "lab":
		skin = "utility_roof" if b.profile == "tech" else "dam_roof"
	canvas.draw_rect(Rect2(r.position+Vector2(8,12),r.size),Color(INK,.55))
	canvas.draw_rect(r.grow(3),INK)
	var tint: Color = [Color("d5d3c4"),Color("c7cfd1"),Color("c2bcb3"),Color("c0c6b9")][index%4]
	if zone == "hell" and skin != "hell_roof":
		tint = Color("a39288")
	if not AnnexArt.roof(canvas,zone,b,tint,texture(skin)):
		_motif(canvas,skin,r.get_center(),r.size,tint)
	for detail: Dictionary in world.decorations:
		if detail.type in ["furnace","chapel"] and r.has_point(detail.pos):
			_motif(canvas,detail.type,detail.pos,detail.size,Color("bdad9a") if zone == "hell" and detail.type == "chapel" else Color.WHITE)
	# A small physical nameplate at the entry rather than a floating box above the roof.
	var font: Font = world._font
	var label_width := minf(r.size.x-36,font.get_string_size(b.label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+22)
	var plate := Rect2(Vector2(r.position.x+9,r.end.y-28),Vector2(label_width,21))
	canvas.draw_rect(plate,Color("23343a",.94))
	canvas.draw_line(plate.position,plate.position+Vector2(0,21),Color("c6a874"),3)
	canvas.draw_string(font,plate.position+Vector2(9,16),b.label,HORIZONTAL_ALIGNMENT_LEFT,label_width-14,15,PAPER)
