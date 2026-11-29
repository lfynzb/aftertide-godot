extends Control
## Retain terrain draw commands. Moving markers never rebuild map geometry.

const AtlasArt = preload("res://scripts/raid_atlas_art.gd")
const AMBER := Color("e8ae62")
const EXIT := Color("a4d0bf")
const BOSS_INK := Color("ff947e")

var owner_hud
var large := false
var _terrain: TerrainLayer
var _map_key: Array = []
var _marker_key: Array = []
var _boss_markers: Dictionary = {}
var _scale := Vector2.ONE
var _origin := Vector2.ZERO

class TerrainLayer extends Control:
	var map_view: Control

	func _draw() -> void:
		map_view.draw_terrain_layer(self)

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain = TerrainLayer.new()
	_terrain.map_view = self
	_terrain.show_behind_parent = true
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_terrain)
	resized.connect(refresh_markers)
	refresh_markers()

func refresh_markers() -> void:
	if not is_instance_valid(_terrain) or not is_instance_valid(owner_hud.world):
		return
	var world: IslandWorld = owner_hud.world
	var game: Node = owner_hud.game
	var map_key := [world.get_instance_id(), world.map_revision, world.raid_tier, size]
	if map_key != _map_key:
		_map_key = map_key
		var fit := minf(size.x / world.world_size.x, size.y / world.world_size.y)
		_scale = Vector2.ONE * fit
		_origin = (size - world.world_size * fit) * .5
		_terrain.queue_redraw()
		_marker_key.clear()
	var target: Dictionary = game.quest_target()
	var target_position: Vector2 = project(target.pos) if target.has("pos") else Vector2.INF
	var player: Vector2 = project(game.player_pos).snapped(Vector2(0.5, 0.5))
	var facing: Vector2 = game.player_facing
	var direction := snappedf(facing.angle(), TAU / 32.0)
	var exits: Array = game.extraction_points if game.game_mode == "extraction" and game.in_raid else []
	var key := [player, direction, target_position, exits.hash(), game.extraction_target_id]
	var bosses := _live_bosses(game.zombies)
	if key != _marker_key or bosses != _boss_markers:
		_marker_key = key
		_boss_markers = bosses
		queue_redraw()

func _live_bosses(enemies: Array) -> Dictionary:
	var result := {}
	for enemy: Dictionary in enemies:
		if enemy.get("kind","") != "boss" or enemy.get("health",0.0) <= 0.0:
			continue
		var point := project(enemy.pos).snapped(Vector2(.5,.5))
		result[enemy.id] = {"point":point,"variant":str(enemy.get("boss_variant","")),"form":int(enemy.get("boss_form",1))}
	return result

func living_boss_count() -> int:
	return _boss_markers.size()

func project(point: Vector2) -> Vector2:
	return _origin + point * _scale

func draw_terrain_layer(layer: CanvasItem) -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var world: IslandWorld = owner_hud.world
	var data: Dictionary = world.get_map_data()
	layer.draw_rect(Rect2(Vector2.ZERO, size), Color("142838"))
	var outline := PackedVector2Array()
	for point in world.island_polygon:
		outline.append(project(point))
	if outline.size() >= 3:
		layer.draw_colored_polygon(outline, Color("273d48"))
		outline.append(outline[0])
		layer.draw_polyline(outline, Color("526875"), 1.0)
	var grid := PackedVector2Array()
	for x in range(0, int(size.x), 24):
		grid.append(Vector2(x, 0))
		grid.append(Vector2(x, size.y))
	for y in range(0, int(size.y), 24):
		grid.append(Vector2(0, y))
		grid.append(Vector2(size.x, y))
	if not grid.is_empty():
		layer.draw_multiline(grid, Color(0.53, 0.68, 0.68, 0.13))
	for road in data.get("roads", []):
		var points := PackedVector2Array()
		for point: Vector2 in road:
			points.append(project(point))
		if points.size() > 1:
			layer.draw_polyline(points, Color("8c9b9e"), 2.0 if large else 1.0)
	for water: Rect2 in world.raid_water:
		layer.draw_rect(Rect2(project(water.position), water.size * _scale), {"hell":Color("743f33"), "heaven":Color("577c89")}.get(world.zone_id,Color("173c50")))
	# The v4 eastern basins have curved banks. Project the field's retained
	# polygons just like the original rectangular water and bridge shapes.
	if not world.annex_terrain.is_empty():
		var pools := Color("743f33") if world.zone_id == "hell" else (Color("577c89") if world.zone_id == "heaven" else Color("173c50"))
		for key: String in ["water", "aprons", "decks"]:
			var tint := pools if key == "water" else Color("b0a58b")
			for shape: PackedVector2Array in world.annex_terrain[key]:
				var points := PackedVector2Array()
				for vertex: Vector2 in shape:
					points.append(project(vertex))
				if not Geometry2D.triangulate_polygon(points).is_empty():
					layer.draw_colored_polygon(points,tint)
	for bridge: Rect2 in world.raid_bridges:
		if bridge == world.raid_deck_bounds:
			var hull := PackedVector2Array()
			for vertex in world.raid_deck_outline:
				hull.append(project(vertex))
			layer.draw_colored_polygon(hull,Color("a5a696"))
		else:
			layer.draw_rect(Rect2(project(bridge.position), bridge.size * _scale), Color("b0a58b"))
	if not world.contract_job.is_empty():
		var site:=world.contract_job
		var shortcut:=world.Jobs.bridge(site)
		if shortcut.has_area():layer.draw_rect(Rect2(project(shortcut.position),shortcut.size*_scale),Color("91d6bc"))
		match str(site.zone):
			"lab":
				layer.draw_circle(project(world.Jobs.SPILL),98.0*_scale.x,Color("7b9148"))
			"harbor":
				var crate:=world.Jobs.cover_bounds(site)
				layer.draw_rect(Rect2(project(crate.position),crate.size*_scale),Color("b98063"))
			"hell":
				for point:Vector2 in world.Jobs.CHILLS:
					layer.draw_circle(project(point),85.0*_scale.x,Color("c97b51") if world.Jobs.hot_lane(site,point) else Color("81bfaa"))
			"heaven":
				if float(site.shade)>0:layer.draw_circle(project(world.Jobs.COURT),148.0*_scale.x,Color("ab91b9"))
	for hazard: Dictionary in world.raid_hazards:
		var ring := PackedVector2Array()
		for step in range(24):
			ring.append(project(Vector2(hazard.pos) + Vector2.from_angle(step * TAU / 24.0) * float(hazard.radius)))
		layer.draw_colored_polygon(ring, Color("754735") if hazard.get("kind","") == "heat" else Color("455c31"))
		ring.append(ring[0])
		layer.draw_polyline(ring, Color("78994e"))
	for building: Dictionary in world.buildings:
		if building.has("rect"):
			var footprint: Rect2 = building.rect
			var block := Rect2(project(footprint.position), footprint.size * _scale)
			layer.draw_rect(block, Color("415965"))
			layer.draw_rect(block, Color("6a8490"), false, 1.0)
	var font := get_theme_font("font", "Label")
	for landmark: Dictionary in data.get("landmarks", []):
		if not AtlasArt.TITLES.has(landmark.type):
			continue
		var here := project(landmark.pos)
		var r := 4.0 if large else 2.0
		var diamond := PackedVector2Array([here-Vector2(0,r),here+Vector2(r,0),here+Vector2(0,r),here-Vector2(r,0),here-Vector2(0,r)])
		layer.draw_polyline(diamond, AMBER, 1.4)
		if large:
			_chart_label(layer,font,here+Vector2(5,10),AtlasArt.TITLES[landmark.type],AMBER)
	var index := 0
	for poi: Dictionary in data.get("pois", []):
		index += 1
		var point: Vector2 = project(poi.pos)
		if poi.get("label","") in ["EXTRACTION","BOSS"]:
			continue # The marker layer owns active exits and living enemies.
		if poi.get("label","")=="CONTRACT":
			var radius:=6.0 if large else 3.7
			layer.draw_polyline(PackedVector2Array([point+Vector2.UP*radius,point+Vector2.RIGHT*radius,point+Vector2.DOWN*radius,point+Vector2.LEFT*radius,point+Vector2.UP*radius]),Color("64e3cb"),2.0)
			if large:_chart_label(layer,font,point+Vector2(7,-8),str(poi.name),Color("9ffbe6"))
			continue
		if poi.get("label","") == "RELAY":
			layer.draw_arc(point, 4.0 if large else 2.5, PI,TAU,12,Color("a5d2c5"),1.4)
		else:
			layer.draw_rect(Rect2(point - Vector2(1,1), Vector2(2,2)),Color("bea786"))
		if large:
			layer.draw_string(font, point + Vector2(8, -5), "%02d" % index, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ebeadf"))
	layer.draw_rect(Rect2(Vector2.ZERO, size), Color("5c707c"), false, 1.0)

func _chart_label(layer: CanvasItem, font: Font, at: Vector2, title: String, ink: Color) -> void:
	var w := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	var pos := Vector2(clampf(at.x,4,maxf(4,size.x-w-4)),clampf(at.y,13,maxf(13,size.y-4)))
	layer.draw_string_outline(font,pos,title,HORIZONTAL_ALIGNMENT_LEFT,-1,11,3,Color("1d3038"))
	layer.draw_string(font,pos,title,HORIZONTAL_ALIGNMENT_LEFT,-1,11,ink)

func _draw() -> void:
	if _marker_key.is_empty():
		return
	var font := get_theme_font("font", "Label")
	var game: Node = owner_hud.game
	if game.game_mode == "extraction" and game.in_raid:
		for point: Dictionary in game.extraction_points:
			var position: Vector2 = project(point.pos)
			var selected: bool = point.id == game.extraction_target_id
			draw_rect(Rect2(position - Vector2(4, 4), Vector2(8, 8)), EXIT if selected else EXIT.darkened(0.33), false, 1.5)
			if large:
				var title: String = point.get("name", "撤离")
				var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var label := Vector2(clampf(position.x + 9, 5, size.x - width - 5), clampf(position.y + 5, 15, size.y - 5))
				draw_string(font, label, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, EXIT)
	var target: Vector2 = _marker_key[2]
	if target.is_finite():
		draw_circle(target, 7.0 if large else 4.0, AMBER, false, 1.5)
	for marker: Dictionary in _boss_markers.values():
		_draw_boss(marker,font)
	var player: Vector2 = _marker_key[0]
	var angle: float = _marker_key[1]
	var arrow := PackedVector2Array([
		player + Vector2(7, 0).rotated(angle),
		player + Vector2(-4, 4).rotated(angle),
		player + Vector2(-2, 0).rotated(angle),
		player + Vector2(-4, -4).rotated(angle),
	])
	draw_circle(player, 8.0, Color(0.07, 0.13, 0.17, 0.9))
	draw_colored_polygon(arrow, Color("ffe3ab"))
	for marker: Dictionary in _boss_markers.values():
		if player.distance_squared_to(marker.point)<100.0:
			# Keep the player arrow and the boss visible when they share a map pixel.
			draw_arc(player,9.5,0.0,TAU,24,BOSS_INK,1.8,true)
			break

func _draw_boss(marker: Dictionary, font: Font) -> void:
	var radius := 7.0 if large else 5.0
	var point: Vector2 = marker.point.clamp(Vector2.ONE * radius,size - Vector2.ONE * radius)
	var diamond := PackedVector2Array([point + Vector2.UP*radius,point + Vector2.RIGHT*radius,point + Vector2.DOWN*radius,point + Vector2.LEFT*radius])
	draw_colored_polygon(diamond, Color("661f25"))
	diamond.append(diamond[0])
	draw_polyline(diamond,BOSS_INK,1.8,true)
	draw_circle(point,radius*.30,Color("ffe2c4"))
	if large:
		var label := str(RaidCatalog.boss_profile(marker.variant).name) if not str(marker.variant).is_empty() else "首领"
		if marker.form > 1:label += " Ⅱ"
		_chart_label(self,font,point + Vector2(radius+3,-3),label,BOSS_INK)
