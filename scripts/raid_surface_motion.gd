extends RefCounted
## One retained mesh per watercourse. The GPU animates only its visible area.
const Atlas := preload("res://scripts/raid_atlas_art.gd")
const SurfaceShader := preload("res://scripts/raid_surface_motion.gdshader")
const MATERIAL_KEYS := ["dam_water","dam_water","harbor_water","hell_lava","heaven_cloud","dam_water"]
const KIND := {"dam":0, "lab":1, "harbor":2, "hell":3, "heaven":4}

static func build(parent: Node2D, world: Node) -> void:
	var kind: int = KIND[world.zone_id]
	var materials := {}
	for water: Rect2 in world.raid_water:
		var r := water.grow(-3)
		var direction := Vector2.DOWN
		if kind == 2:
			direction = Vector2(.92,.39)
		elif kind == 3 and r.size.x > r.size.y:
			direction = Vector2.RIGHT
		_surface(parent, PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),
				kind, materials, direction)
	var annex: Dictionary = world.annex_terrain
	for i in range(annex.get("water",[]).size()):
		var default_flow := Vector2(.92,.39) if kind == 2 else Vector2.DOWN
		_surface(parent, annex.water[i], kind, materials, default_flow, annex.flows[i])
	for hazard: Dictionary in world.raid_hazards:
		var chemical: bool = hazard.get("kind","") != "heat"
		_surface(parent, Atlas.hazard_outline(hazard), 5 if chemical else 3,
				materials, Vector2(.42,-.91))

static func _surface(parent: Node2D, outline: PackedVector2Array, kind: int, materials: Dictionary,
		default_direction: Vector2, axis := PackedVector2Array()) -> void:
	if not materials.has(kind):
		var paint := ShaderMaterial.new()
		paint.shader = SurfaceShader
		paint.set_shader_parameter("surface_art",Atlas.texture(MATERIAL_KEYS[kind]))
		paint.set_shader_parameter("kind",kind)
		materials[kind] = paint
	var mesh := Polygon2D.new()
	mesh.material = materials[kind]
	mesh.polygon = outline
	# Polygon2D uploads custom UVs only when a texture is assigned. Its UV API
	# expects pixels and divides by the texture size before sending to the GPU.
	mesh.texture = mesh.material.get_shader_parameter("surface_art")
	var uv_scale := mesh.texture.get_size()
	var flow := PackedVector2Array()
	var fallback := default_direction.normalized()
	for vertex in outline:
		var direction := fallback
		var best := INF
		for i in range(1,axis.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(vertex,axis[i-1],axis[i])
			var distance := vertex.distance_squared_to(nearest)
			if distance < best:
				best = distance
				direction = axis[i-1].direction_to(axis[i])
		flow.append(direction * uv_scale)
	mesh.uv = flow
	parent.add_child(mesh)
