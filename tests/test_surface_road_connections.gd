extends SceneTree
## Regression for clipped bridge shoulders, orphan streets and roadway through a facility.
const Annex = preload("res://scripts/raid_east_annex.gd")
var issues: Array[String] = []
var road_samples := 0
var door_count := 0
var bridge_count := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := IslandWorld.new()
	root.add_child(world)
	for zone: String in Annex.DATA:
		world.generate_zone(zone,139)
		var paths := Annex.surface_roads(zone)
		if world.road_points != paths:
			issues.append(zone+" field/deployment road graphs differ")
		check_connections(zone,paths)
		for room: Dictionary in world.buildings:
			var footprint: Rect2 = room.rect
			var door := Vector2(footprint.get_center().x,footprint.end.y+10)
			var meets := paths.any(func(route: PackedVector2Array):
				return Annex.is_access_road(zone,route) and (route[0].distance_to(door)<.1 or route[-1].distance_to(door)<.1))
			if not meets:
				issues.append(zone+" missing doorway walk "+room.id)
			door_count += 1
		for path: PackedVector2Array in paths:
			check_path(world,zone,path)
		for span: Array in Annex.CROSSINGS[zone]:
			var start: Vector2 = span[0]
			var end: Vector2 = span[1]
			if gap_without_bridge(world.annex_terrain,start) or gap_without_bridge(world.annex_terrain,end):
				issues.append(zone+" bridge ends in water "+str(span))
			if not gap_without_bridge(world.annex_terrain,(start+end)*.5):
				issues.append(zone+" deck has no channel "+str(span))
			bridge_count += 1
	world.free()
	for error in issues:
		push_error(error)
	print("SURFACE_ROADS: 5 connected graphs, %d doorsteps, %d designed crossings, %d road cross-sections, %d failures"%[door_count,bridge_count,road_samples,issues.size()])
	quit(0 if issues.is_empty() else 1)

func check_path(world: Node,zone: String,path: PackedVector2Array) -> void:
	var width := 25.0 if Annex.is_access_road(zone,path) else (48.0 if zone in ["harbor","heaven"] else 43.0)
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var edge := a.direction_to(b).orthogonal()*width
		var steps := maxi(1,ceili(a.distance_to(b)/10.0))
		for k in range(steps+1):
			var p := a.lerp(b,float(k)/steps)
			road_samples += 1
			if not world.is_walkable(p,8) or world._land_depth(p+edge)>1.0 or world._land_depth(p-edge)>1.0:
				issues.append(zone+" road or shoulder blocked at "+str(p))
				return
			for room: Dictionary in world.buildings:
				if room.rect.has_point(p):
					issues.append(zone+" road crosses building "+room.id)
					return

func gap_without_bridge(terrain: Dictionary,p: Vector2) -> bool:
	return terrain.water.any(func(r):return Geometry2D.is_point_in_polygon(p,r)) and not terrain.aprons.any(func(r):return Geometry2D.is_point_in_polygon(p,r))

func check_connections(zone: String,paths: Array) -> void:
	var reached := {0:true}
	var queue := [0]
	while not queue.is_empty():
		var i: int = queue.pop_back()
		for j in paths.size():
			if not reached.has(j) and meet(paths[i],paths[j]):
				reached[j] = true
				queue.append(j)
	if reached.size()!=paths.size():
		issues.append(zone+" disconnected road or floating door approach")

func meet(left: PackedVector2Array,right: PackedVector2Array) -> bool:
	for i in range(1,left.size()):
		for j in range(1,right.size()):
			var points := Geometry2D.get_closest_points_between_segments(left[i-1],left[i],right[j-1],right[j])
			if points[0].distance_squared_to(points[1]) < .16:
				return true
	return false
