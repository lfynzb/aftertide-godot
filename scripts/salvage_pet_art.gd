extends RefCounted
## The rogue-mode companions ride a single floating sprite with a shared animated cloud.

const Pets := preload("res://scripts/pet_catalog.gd")
const CLOUD_INK := Color("#244461")

static func draw_rider(canvas: CanvasItem, pet_id: String, at: Vector2, facing: Vector2, clock: float, riding_bank: float = 0.0, hit: bool = false, size: float = 1.0, travel: Vector2 = Vector2.ZERO) -> void:
	var portrait := Pets.texture(pet_id)
	if portrait == null:
		return
	var rides_high := pet_id == "wisp" or pet_id == "octopus"
	var accent := Pets.color(pet_id)
	var lift := sin(clock * 3.3) * 2.0
	var bottom := at + Vector2(0.0, -2.0 + lift * size)
	canvas.draw_set_transform(at + Vector2(0.0, 5.0 * size), 0.0, Vector2(size, size * 0.44))
	canvas.draw_circle(Vector2.ZERO, 25.0, Color("#152b37", 0.65), true, -1.0, true)
	canvas.draw_arc(Vector2.ZERO, 25.0, 0.0, TAU, 40, Color(accent, 0.78), 2.7, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if not travel.is_zero_approx():
		for index in 3:
			var age := fposmod(clock * 1.7 + index / 3.0, 1.0)
			var drift := travel * (-21.0 - age * 33.0) + Vector2(0.0, -4.0 + cos(age * 5.0) * 5.0)
			canvas.draw_circle(bottom + drift * size, (5.0 - age * 3.5) * size, Color("#e1f7fa", (1.0 - age) * 0.72), true, -1.0, true)
	var mirror := -1.0 if facing.x < -0.16 else 1.0
	canvas.draw_set_transform(bottom + Vector2(0.0, -12.0 * size), riding_bank * 0.65, Vector2(size * mirror, size))
	var tint := Color("#ffc1bd") if hit else Color.WHITE
	canvas.draw_texture_rect(portrait, Rect2(-35.0, -47.0 if rides_high else -52.0, 70.0, 70.0), false, tint)
	canvas.draw_set_transform(bottom, riding_bank, Vector2.ONE * size)
	_draw_cloud(canvas, accent)
	canvas.draw_set_transform(Vector2.ZERO)

static func _draw_cloud(canvas: CanvasItem, accent: Color) -> void:
	var shade := Color("#7fb6cf").lerp(accent, 0.32)
	# The rounded lower edge leaves the pet's face and forelegs above the cloud.
	for part: Vector3 in [Vector3(-20, -1, 9), Vector3(-9, -4, 12), Vector3(4, -1, 11), Vector3(15, -2, 10), Vector3(23, 0, 7)]:
		canvas.draw_circle(Vector2(part.x, part.y + 1.8), part.z + 2.2, CLOUD_INK, true, -1.0, true)
	for part: Vector3 in [Vector3(-20, -1, 9), Vector3(-9, -4, 12), Vector3(4, -1, 11), Vector3(15, -2, 10), Vector3(23, 0, 7)]:
		canvas.draw_circle(Vector2(part.x, part.y + 0.9), part.z, shade, true, -1.0, true)
	for part: Vector3 in [Vector3(-20, -3, 8), Vector3(-9, -7, 10), Vector3(4, -4, 10), Vector3(15, -4, 9), Vector3(22, -2, 6)]:
		canvas.draw_circle(Vector2(part.x, part.y), part.z, Color("#e1f3ee").lerp(accent, 0.12), true, -1.0, true)
	canvas.draw_arc(Vector2(-9, -6), 7.0, PI + 0.18, TAU - 0.27, 14, Color("#ffffee", 0.93), 2.2, true)
	canvas.draw_arc(Vector2(15, -3), 5.0, PI + 0.15, TAU - 0.30, 12, Color("#ffffee", 0.85), 1.5, true)
	canvas.draw_line(Vector2(-9, 12), Vector2(8, 12), Color(accent, 0.77), 2.0, true)
