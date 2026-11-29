extends SceneTree
## Reproduce the survey-tower hairpin independently of the map seed.
const Art := preload("res://scripts/raid_atlas_art.gd")

var checks := 0
var failures := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error(reason)
		failures += 1

func _initialize() -> void:
	var folded := PackedVector2Array([Vector2.ZERO,Vector2(240,0),Vector2(27,9),Vector2(27,9),Vector2(210,19)])
	var stroke: Array[Dictionary] = [{"path":folded,"width":86.}]
	var mesh := Art.road_triangles(stroke,2.8)
	for vertex in mesh.vertices:
		var clearance := INF
		for i in range(1,folded.size()):
			if folded[i] == folded[i-1]:
				continue
			var nearest := Geometry2D.get_closest_point_to_segment(vertex,folded[i-1],folded[i])
			clearance = minf(clearance, nearest.distance_to(vertex))
		check(clearance <= 45.81, "Road mesh extends beyond the shoulder at "+str(vertex))
	for i in range(1,folded.size()):
		if folded[i] == folded[i-1]:
			continue
		for t in [.1,.32,.55,.78,.95]:
			var sample := folded[i-1].lerp(folded[i],float(t))
			var paved := false
			for j in range(0, mesh.indices.size(),3):
				var triangle := PackedVector2Array([mesh.vertices[mesh.indices[j]],mesh.vertices[mesh.indices[j+1]],mesh.vertices[mesh.indices[j+2]]])
				if Geometry2D.is_point_in_polygon(sample,triangle):
					paved = true
					break
			check(paved,"Missing pavement at "+str(sample))
	var avenue := PackedVector2Array([Vector2(-160,0),Vector2(160,0)])
	var branch := PackedVector2Array([Vector2.ZERO,Vector2(0,140)])
	var junction: Array[Dictionary] = [{"path":avenue,"width":86.},{"path":branch,"width":50.}]
	check(not Art._can_mark(Vector2.ZERO,junction,0,1),"Paint continues across T junction")
	check(not Art._can_mark(Vector2(0,30),junction,1,1),"Paint crosses the mouth of a side road")
	check(Art._can_mark(Vector2(80,0),junction,0,1),"Centre stripe missing on open trunk")
	var loading_lane := PackedVector2Array([Vector2(160,0),Vector2(160,106)])
	junction.append({"path":loading_lane,"width":50.,"marked":false})
	junction[0].marked = true
	junction[1].marked = false
	Art._taper_termini(junction)
	check(junction[0].get("narrow_end",false) and not junction[0].get("narrow_start",false),"Only the main road ending at the loading lane tapers")
	var tapered: Array[Dictionary] = [junction[0]]
	for p in Art.road_triangles(tapered,0.).vertices:
		if p.x >= 160.: check(Vector2(p).distance_to(Vector2(160,0)) < 25.01,"Apron end cap exceeds lane width")
	var ramp := PackedVector2Array([Vector2(140,-62),Vector2(140,55)])
	var second_ramp := PackedVector2Array([Vector2(168,-62),Vector2(168,70)])
	var rails := Art._guardrail_spans(Vector2.ZERO,Vector2.RIGHT,320.,[ramp,second_ramp])
	check(rails.size()==2 and rails[0].is_equal_approx(Vector2(0,90)) and rails[1].is_equal_approx(Vector2(218,320)),"Railings cut across overlapping road entrances")
	check(Art._guardrail_spans(Vector2.ZERO,Vector2.RIGHT,320.,[]) == PackedVector2Array([Vector2(0,320)]),"Bridge with no side approach loses its guardrail")
	print("ROAD_SURFACE %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)
