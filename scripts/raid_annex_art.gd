extends RefCounted
## Roofs are registered to survey footprints. Field hazards and bridge decks
## use the very polygons which the expedition uses for navigation.
const ROOFS := preload("res://assets/world_lighthouse/atlas/annex_roof_sheet.png")
const ZONES := ["dam", "lab", "harbor", "hell", "heaven"]
const COLUMN := 229
const ROW_TOP := [30, 269, 468, 711, 901]
const BODY_TOP := [[64,63,70,64,70,68],[279,285,285,284,291,280],[546,525,522,514,527,514],[737,738,749,737,724,739],[961,984,952,962,971,949]]
const ROW_BOTTOM := [225, 444, 670, 884, 1116]
const DECK_TILE := ["lab_ground","lab_ground","harbor_ground","lab_grate","heaven_ground"]
const BANK := [Color("949377"), Color("8eac9d"), Color("b1a68e"), Color("785745"), Color("c6bfa1")]
const FLOOR := [Color("898b79"), Color("8ba092"), Color("8a8a7c"), Color("7f695a"), Color("b9b6a1")]

static func roof(canvas: Node2D, zone: String, site: Dictionary, tint: Color, secondary: Texture2D) -> bool:
	var prefix := zone + "_plan_site_"
	var key := str(site.id)
	if not key.begins_with(prefix):
		return false
	var col := key.trim_prefix(prefix).to_int() - 1
	var row := ZONES.find(zone)
	if row < 0 or col < 0 or col >= 6:
		return false
	var rect: Rect2 = site.rect
	# Retain the proportions of the roof machinery on long sheds. Their
	# corrugated bays continue on either side of the shorter plant roof.
	var bay := rect
	var roof_aspect := 1.18
	if rect.size.aspect() > 1.85:
		bay.size.x = rect.size.y * 1.65
	elif rect.size.aspect() < 0.78:
		bay.size.y = rect.size.x / 0.83
	bay.position = (rect.get_center() - bay.size * .5).round()
	if bay.size != rect.size and secondary:
		var unit := Vector2(minf(rect.size.x, rect.size.y) * roof_aspect, minf(rect.size.x, rect.size.y))
		# Repeated adjoining bays have individually flashed ridges; a single
		# horizontally stretched vent would be especially visible in the port.
		var count := maxi(1, ceili(maxf(rect.size.x / unit.x, rect.size.y / unit.y)))
		for i in range(count):
			var module := rect
			if rect.size.x > rect.size.y:
				module.size.x = rect.size.x / count
				module.position.x += i * module.size.x
			else:
				module.size.y = rect.size.y / count
				module.position.y += i * module.size.y
			canvas.draw_texture_rect(secondary, module, false, tint.darkened(.12))
	# All cells have the same physical roof baseline; antennas extend above it.
	var x := float(col * COLUMN + 19)
	var body_top := float(BODY_TOP[row][col])
	var height := float(ROW_BOTTOM[row]) - body_top
	var upper_height := body_top - float(ROW_TOP[row])
	var raised := minf(56., upper_height * bay.size.y / height)
	var light := tint.lerp(Color.WHITE, .58)
	canvas.draw_texture_rect_region(ROOFS, bay, Rect2(x, body_top,192,height), light)
	if raised > 0.:
		var crest := Rect2(bay.position-Vector2(0,raised), Vector2(bay.size.x,raised))
		canvas.draw_texture_rect_region(ROOFS,crest,Rect2(x, ROW_TOP[row], 192,upper_height),light)
	if zone == "dam" and col == 1:
		var dial := bay.position + bay.size * Vector2(.32,.42)
		canvas.draw_circle(dial+Vector2(2,3),18, Color("48483f"))
		canvas.draw_circle(dial,17,Color("987e54"))
		canvas.draw_circle(dial,14.5,Color("c7c3a4"))
		for tick in 8:
			var dir := Vector2.from_angle(PI*.76+tick*PI*.21)
			canvas.draw_line(dial+dir*10.5, dial+dir*13.5,Color("57564b"),1.3)
		canvas.draw_line(dial-Vector2(3,3),dial+Vector2(8,-8),Color("a7503e"),2)
		canvas.draw_circle(dial,2.,Color("554f41"))
	return true

static func land(canvas: Node2D, zone: String, bounds: Rect2) -> void:
	match zone:
		"lab":
			for yard in [Rect2(.08,.10,.79,.26), Rect2(.17,.56,.78,.29)]:
				var r := Rect2(bounds.position + bounds.size * yard.position, bounds.size * yard.size)
				_nursery(canvas, r)
		"harbor":
			for band in [.12,.33,.56,.78]:
				for row in range(3):
					for col in range(4):
						var origin := Vector2(.052 + col*.068, band + row*.019)
						var bay := Rect2(bounds.position+bounds.size*origin, bounds.size*Vector2(.054,.012))
						canvas.draw_rect(bay, Color("baaa87",.50), false, 2)
						canvas.draw_line(bay.position, bay.position + Vector2(13,0), Color("c3a369"), 4)
		"hell":
			var contour := PackedVector2Array()
			var center := bounds.position + bounds.size * Vector2(.50,.49)
			for coord in [Vector2(.26,.41),Vector2(.35,.315),Vector2(.58,.322),Vector2(.735,.406),Vector2(.755,.537),Vector2(.66,.646),Vector2(.47,.679),Vector2(.30,.589)]:
				contour.append(bounds.position + bounds.size * coord)
			canvas.draw_colored_polygon(contour, Color("b29879",.16))
			for factor in [1.,.92,.85]:
				var ring := PackedVector2Array()
				for vertex in contour:
					ring.append(center + (vertex-center)*factor)
				_edge(canvas,ring,Color("9b8070",.5),3)
		"heaven":
			var at := bounds.position + bounds.size * Vector2(.84,.86)
			for radius in [.066,.096,.12]:
				canvas.draw_arc(at, bounds.size.x*radius, 0, TAU, 120, Color("a6946b", .75), 4, true)
			for tick in range(48):
				var axis := Vector2.from_angle(tick*TAU/48.)
				var end := at + axis*bounds.size.x*.12
				canvas.draw_line(end-axis*(18. if tick%6 == 0 else 6.), end, Color("e0d4ac"),2)

## Transfer rails run beside the plate shop and crane shed on their loading aprons.
static func loading_rails(canvas: Node2D, site: Dictionary) -> void:
	if site.id not in ["harbor_plan_site_3", "harbor_plan_site_4"]:
		return
	var wall: Rect2 = site.rect
	var top := wall.position + Vector2(-36, 8)
	var length := wall.size.y - 16
	for y in range(4, int(length), 15):
		canvas.draw_rect(Rect2(top + Vector2(-4, y), Vector2(25, 3)), Color("554c40"))
	for offset in [0.0, 17.0]:
		var start := top + Vector2(offset, 0)
		var end := start + Vector2.DOWN * length
		canvas.draw_line(start, end, Color("565348"), 4)
		canvas.draw_line(start + Vector2.RIGHT, end + Vector2.RIGHT, Color("a8a79a"), 1)
	for y in [0.0, length]:
		canvas.draw_rect(Rect2(top + Vector2(-3, y - 2), Vector2(23, 4)), Color("a0794f"))

static func _nursery(canvas: Node2D, r: Rect2) -> void:
	var cut := minf(r.size.x,r.size.y)*.12
	var outline := PackedVector2Array([r.position+Vector2(cut,0),Vector2(r.end.x-cut,r.position.y),Vector2(r.end.x,r.position.y+cut),r.end-Vector2(0,cut),r.end-Vector2(cut,0),Vector2(r.position.x+cut,r.end.y),Vector2(r.position.x,r.end.y-cut),r.position+Vector2(0,cut)])
	canvas.draw_colored_polygon(outline, Color("749580",.55))
	_edge(canvas,outline,Color("a6b29a"),4)
	for col in range(6):
		for v in [.255,.724]:
			var at := r.position+r.size*Vector2(.13+col*.145,v)
			var bed := Rect2(at-r.size*Vector2(.034,.14),r.size*Vector2(.068,.28))
			canvas.draw_rect(bed,Color("6b7967"))
			canvas.draw_rect(bed.grow(-5),Color("465e52"))
			for j in range(8):
				var y := lerpf(bed.position.y+10,bed.end.y-10,j/7.)
				var start := Vector2(bed.position.x+8,y)
				var end := Vector2(bed.end.x-8,y-2)
				canvas.draw_line(start,end,Color("819782"),6)
				canvas.draw_line(start-Vector2(0,2),end-Vector2(0,2),Color("9da789"),1.5)
				for x in range(4,int(end.x-start.x),14):
					var stem := start + Vector2(x, (x%3)-1)
					canvas.draw_circle(stem-Vector2(1,2),3.6,Color("849875"))
					canvas.draw_circle(stem+Vector2(3,1),3.1,Color("63866a"))
					canvas.draw_line(stem,stem+Vector2(3,-4),Color("afbb8a"),1.8)

static func _edge(canvas: Node2D, path: PackedVector2Array, color: Color, width: float) -> void:
	var ring := path.duplicate()
	ring.append(path[0])
	canvas.draw_polyline(ring,color,width,true)

static func crossings(canvas: Node2D, zone: String, terrain: Dictionary, texture_lookup: Callable) -> void:
	var row := ZONES.find(zone)
	if row < 0:
		return
	var deck: Texture2D = texture_lookup.call(DECK_TILE[row])
	var apron: Texture2D = texture_lookup.call("heaven_ground" if zone=="heaven" else "lab_ground")
	for polygon: PackedVector2Array in terrain.get("water", []):
		_edge(canvas,polygon,BANK[row].darkened(.32),2.)
	for polygon: PackedVector2Array in terrain.get("aprons", []):
		_surfaced(canvas,polygon,apron,FLOOR[row])
		_edge(canvas,polygon,BANK[row].darkened(.25),1.5)
	for polygon: PackedVector2Array in terrain.get("decks", []):
		_surfaced(canvas,polygon,deck, FLOOR[row].lightened(.22))
		_deck_seams(canvas,polygon,BANK[row])

static func _deck_seams(canvas: Node2D, polygon: PackedVector2Array, trim: Color) -> void:
	# Intersect plate joints with the actual deck, so no guardrail or tie
	# extends onto the river or cuts across a nearby landing.
	var bounds := Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:
		bounds=bounds.expand(p)
	var center := bounds.get_center()
	# The first two surveyed corners are on the same side of the span.
	var axis := polygon[0].direction_to(polygon[1])
	var normal := axis.orthogonal()
	var reach := bounds.size.length()*.51
	# Parapets follow the long sides only; a transverse rail at the approach
	# makes an otherwise connected crossing look barricaded.
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i+1)%polygon.size()]
		if absf(a.direction_to(b).dot(axis)) < .82 or a.distance_squared_to(b) < 16.:
			continue
		canvas.draw_line(a,b,trim.darkened(.48),3.5,true)
		canvas.draw_line(a+Vector2(-.5,-.5),b+Vector2(-.5,-.5),trim,1.,true)
	for index in range(-ceili(reach/30.),ceili(reach/30.)+1):
		var midpoint := center+axis*index*30.
		var beam := PackedVector2Array([midpoint-normal*reach,midpoint+normal*reach])
		for seam: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(beam,polygon):
			if seam.size()<2 or seam[0].distance_squared_to(seam[-1])<25.:
				continue
			canvas.draw_line(seam[0],seam[-1],Color("2f393b",.47),1.4,true)
			for edge in [seam[0],seam[-1]]:
				var rivet: Vector2 = edge.move_toward((seam[0]+seam[-1])*.5,5.)
				canvas.draw_circle(rivet,1.25,trim.darkened(.10))

static func _surfaced(canvas: Node2D, polygon: PackedVector2Array, texture: Texture2D, tint: Color) -> void:
	var uv := PackedVector2Array()
	for vertex in polygon:
		uv.append(vertex/256.)
	canvas.draw_polygon(polygon,PackedColorArray([tint]),uv,texture)
