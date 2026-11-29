extends "res://scripts/world.gd"
func reference_walkable(p: Vector2, radius: float = 12.0, include_structures: bool = true) -> bool:
	if zone_id=="dungeon":
		for corner in [Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(-radius,radius),Vector2(radius,radius)]:
			if _land_depth(p+corner)>0.975:return false
	var on_dock := dock_rect.has_area() and dock_rect.size.x > radius * 2 and dock_rect.size.y > radius * 2 and dock_rect.grow(-radius).has_point(p)
	if not on_dock and _land_depth(p) > 0.975:
		return false
	for cover in raid_cover:
		if cover.grow(radius).has_point(p): return false
	for b in _building_cells.get(Vector2i(p / 128), []):
		var r: Rect2 = b.rect
		if not r.grow(radius).has_point(p):
			continue
		var walls := [Rect2(r.position, Vector2(r.size.x, 12)), Rect2(r.position, Vector2(12, r.size.y)), Rect2(r.position + Vector2(r.size.x - 12, 0), Vector2(12, r.size.y)), Rect2(r.position + Vector2(0, r.size.y - 12), Vector2(r.size.x / 2 - 40, 12)), Rect2(r.position + Vector2(r.size.x / 2 + 40, r.size.y - 12), Vector2(r.size.x / 2 - 40, 12))]
		for wall in walls:
			if wall.grow(radius).has_point(p):
				return false
	var cell := Vector2i(p / 128)
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o in _resource_cells.get(cell + Vector2i(x, y), []):
				if not o.looted and p.distance_squared_to(o.pos) < pow(radius + (10.0 if o.type == "tree" else 14.0), 2):
					return false
	if not include_structures:
		return true
	for s in structures:
		var st: String = s.get("type", "")
		if st in ["workbench", "chest", "raincatcher"]:
			var furniture_size := Vector2(40, 32)
			if int(s.get("rotation", 0)) % 2 == 1:
				furniture_size = Vector2(32, 40)
			if Rect2(s.pos - furniture_size / 2, furniture_size).grow(radius).has_point(p):
				return false
		if st in ["wall", "wood_wall", "stone_wall", "window", "door"]:
			if st == "door" and s.get("opened", false):
				continue
			var wall_size := Vector2(48, 12)
			var rot: float = float(s.get("rotation", 0)) * PI / 2.0
			if abs(sin(rot)) > 0.5:
				wall_size = Vector2(12, 48)
			if Rect2(s.pos - wall_size / 2, wall_size).grow(radius).has_point(p):
				return false
	return true

