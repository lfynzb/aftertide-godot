extends RefCounted
## One illustrated roster for living creatures, archive portraits and fallen enemies.

const ATLAS := preload("res://assets/world_lighthouse/field_infected.webp")
const SPECIES := {
	"zombie":0, "runner":1, "crawler":2, "spitter":3, "brute":4, "screamer":5,
	"volatile":6, "stalker":7, "binder":8, "bombardier":9, "herald":10, "flamer":11,
	"depth_flame":12, "depth_frost":13, "depth_wolf":14, "depth_pumpkin":15, "depth_blink":16,
	"depth_yeti":17, "depth_bomber":18, "depth_vampire":19, "depth_binder":20, "depth_mirror":21,
	"depth_dirge":22, "night_blade":23, "demon":24, "angel":25, "rock_thrower":26,
	"venom_mage":27, "dart_stalker":28, "night_stalker":29, "night_witch":30,
}
const HEAVY := ["brute", "depth_pumpkin", "depth_yeti", "rock_thrower"]
const RUNNERS := ["runner", "stalker", "depth_wolf", "night_stalker", "crawler"]
const FLOATING := ["depth_blink", "demon", "angel", "night_witch", "depth_dirge"]
const Gait = preload("res://scripts/enemy_gait.gd")
const GRID := 7
static var _triangles := PackedInt32Array()
static var _uvs: Dictionary = {}

static func region(kind: String) -> Rect2:
	var index: int = SPECIES.get(kind, -1)
	return Rect2((index % 8) * 256, floori(index / 8.0) * 256, 256, 256) if index >= 0 else Rect2()

static func portrait(canvas: CanvasItem, area: Rect2, kind: String, tint: Color = Color.WHITE) -> void:
	var side := minf(area.size.x, area.size.y)
	canvas.draw_texture_rect_region(ATLAS, Rect2(area.get_center() - Vector2.ONE * side * .5, Vector2.ONE * side), region(kind), tint)

static func _uv(atlas: Texture2D, source: Rect2) -> PackedVector2Array:
	if not _uvs.has(atlas):
		_uvs[atlas] = {}
	var regions: Dictionary = _uvs[atlas]
	if not regions.has(source):
		var coords := PackedVector2Array()
		var build_indices := _triangles.is_empty()
		for row in GRID:
			for col in GRID:
				var uv := Vector2(col, row) / float(GRID - 1)
				coords.append((source.position + uv * source.size) / atlas.get_size())
				if build_indices and row < GRID - 1 and col < GRID - 1:
					var i := row * GRID + col
					_triangles.append_array(PackedInt32Array([i, i + 1, i + GRID, i + GRID, i + 1, i + GRID + 1]))
		regions[source] = coords
	return regions[source]

static func pose(canvas: CanvasItem, area: Rect2, entity: Dictionary, clock: float, tint: Color = Color.WHITE) -> void:
	var heading: Vector2 = entity.get("facing", Vector2.DOWN)
	pose_region(canvas, ATLAS, region(entity.kind), area, entity, clock, heading.x < -.05, tint)

static func pose_region(canvas: CanvasItem, atlas: Texture2D, source: Rect2, area: Rect2, entity: Dictionary, clock: float, mirrored: bool, tint: Color = Color.WHITE) -> void:
	var kind: String = entity.kind
	var phase_offset := float(hash(entity.get("id", kind)) % 251) * .025
	var breath := sin(clock * 2.8 + phase_offset)
	var wind := smoothstep(0.0, .33, float(entity.get("windup", 0)))
	var phase := float(entity.get("gait_phase", 0))
	var weight := float(entity.get("gait_weight", 0))
	var direction: Vector2 = entity.get("gait_direction", Vector2.DOWN)
	if mirrored: direction.x = -direction.x
	var reach := area.size.y * (.067 if kind == "puppet_bear" else .106 if kind in RUNNERS else .075 if kind in HEAVY else .092)
	var swing := sin(phase)
	var lift := cos(phase)
	var right_foot := Gait.foot_offset(1.0, swing, lift, direction, reach * weight)
	var left_foot := Gait.foot_offset(-1.0, swing, lift, direction, reach * weight)
	if kind == "zombie":
		left_foot = left_foot * .38 - direction * reach * weight * .18
		right_foot *= 1.12
	var bob := absf(swing) * weight * area.size.y * .020
	var floating := kind in FLOATING
	var uv := _uv(atlas, source)
	var vertices := PackedVector2Array()
	vertices.resize(GRID * GRID)
	for row in GRID:
		var v := row / float(GRID - 1)
		var leg := smoothstep(.44, .92, v)
		var shoulder := 1.0 - smoothstep(.23, .78, v)
		for col in GRID:
			var u := col / float(GRID - 1)
			var point := area.position + Vector2(u, v) * area.size
			if floating:
				point.x += sin(clock * 3.1 + phase_offset + u * 2.0) * leg * 1.6
				point.y += sin(clock * 2.1 + phase_offset) + breath * (2.0*u-1.0) * shoulder * .65
			else:
				point += left_foot.lerp(right_foot, smoothstep(.35, .65, u)) * leg
				point.x -= swing * weight * shoulder * area.size.y * .016
				point.y -= bob * (1.0 - leg)
			point.y += shoulder * (.62 * breath + 2.5 * wind)
			point.x -= shoulder * wind * 1.8
			vertices[row*GRID+col] = point
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _triangles, vertices, PackedColorArray([tint]), uv, PackedInt32Array(), PackedFloat32Array(), atlas.get_rid())
