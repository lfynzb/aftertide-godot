extends Node2D
## The tide and combat are rendered in fixed arena coordinates, independently of the HUD.

const Sim := preload("res://scripts/salvage_survival_sim.gd")
const Gait := preload("res://scripts/enemy_gait.gd")
const PolarFx := preload("res://scripts/salvage_polar_fx.gd")
const SkillFx := preload("res://scripts/salvage_skill_fx.gd")
const PetArt := preload("res://scripts/salvage_pet_art.gd")
const DOCK_ART := preload("res://assets/ui/aftertide/tidewatch/arena.webp")
# Rectangular wood edges inside the painted rails in texture coordinates.
const ART_DECK := Rect2(0.066, 0.141, 0.870, 0.677)
const INK := Color("#182d3b")
const PALE := Color("#fbf2d4")
const DANGER := Color("#ff9678")
const ZOMBIE := Color("#98b475")
const PALETTES := {
	"zombie": Color("#98b475"), "runner": Color("#b6ce72"), "spitter": Color("#b090c7"),
	"brute": Color("#72a98b"), "boss": Color("#79979e"),
	"depth_flame": Color("#fa9570"), "depth_frost": Color("#95dfe9"),
	"depth_wolf": Color("#b3a1bf"), "depth_pumpkin": Color("#f3a259"),
	"depth_blink": Color("#ae8acb"), "depth_yeti": Color("#c3ece6"),
	"depth_bomber": Color("#e08689"), "depth_vampire": Color("#e692a9"),
	"depth_dirge": Color("#a2c0d6"), "ghost": Color("#c6d8f1"),
}
const PROJECTILE_COLORS := {
	"paw": Color("#ffe1a2"), "soul": Color("#a4f9e7"), "flame": Color("#ff9760"),
	"frost": Color("#a2def9"), "snowball": Color("#c6f2ff"), "toxin": Color("#c3e874"),
	"boss": Color("#ffac70"), "ember": Color("#ffc176"), "echo": Color("#ccb0ff"),
	"drake_spark": Color("#f3a042"), "drake_comet": Color("#ffe18e"),
	"octopus_ink": Color("#c3a5f5"), "octopus_bubble": Color("#89e8d5"), "octopus_spray": Color("#a9e8f4"),
}
var run: Sim
var clock := 0.0
var viewed_player := Vector2.ZERO
var dock := Node2D.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	dock.show_behind_parent = true
	dock.draw.connect(_draw_dock)
	add_child(dock)

func _draw() -> void:
	if run == null:
		return
	var pet_hit := false
	for visual: Dictionary in run.visuals:
		if visual.kind == "zone":
			_draw_effect(visual)
		elif visual.kind == "hit" and float(visual.life) > 0.12:
			pet_hit = true
	for drop: Dictionary in run.salvage:
		_draw_salvage(drop)
	var bodies: Array[Dictionary] = run.enemies.duplicate()
	bodies.append({"kind": "player", "pos": viewed_player})
	bodies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.y < b.pos.y)
	for body in bodies:
		if body.kind == "player":
			var travel: Vector2 = run.travel
			var bank := clampf(travel.x * 0.11, -0.11, 0.11)
			PetArt.draw_rider(self, run.role_id, viewed_player, run.facing, clock, bank, pet_hit, 1.0, travel)
		else:
			_draw_enemy(body)
	for shot: Dictionary in run.bullets:
		if not shot.hostile:
			_draw_projectile(shot)
	for visual: Dictionary in run.visuals:
		if visual.kind not in ["warning", "zone"]:
			_draw_effect(visual)
	# Keep hostile shots and danger markers legible through late-floor volleys.
	for visual: Dictionary in run.visuals:
		if visual.kind == "warning":
			_draw_effect(visual)
	for shot: Dictionary in run.bullets:
		if shot.hostile:
			_draw_projectile(shot)

func _draw_dock() -> void:
	# Leave room beyond the movement bounds for the dock's beveled corners.
	var deck := Sim.BOUNDS.grow_individual(32.0, 20.0, 32.0, 20.0)
	var art_span := deck.size / ART_DECK.size
	var art_origin := deck.position - ART_DECK.position * art_span
	dock.draw_texture_rect(DOCK_ART, Rect2(art_origin, art_span), false, Color(0.92, 0.94, 0.96))

func _draw_salvage(drop: Dictionary) -> void:
	var at: Vector2 = drop.pos
	var gem := at + Vector2(0.0, sin(clock * 4.0 + float(drop.amount)) * 2.0)
	draw_circle(at + Vector2(0, 4), 8.0, Color("#243945", 0.46), true, -1.0, true)
	var shape := PackedVector2Array([gem + Vector2(0, -7), gem + Vector2(6, -1), gem + Vector2(0, 7), gem + Vector2(-6, -1)])
	_inked(shape, Color("#f3cb89"), 1.8)
	draw_line(gem + Vector2(-4, -1), gem + Vector2(0, -5), Color("#fff1be"), 1.8, true)

func _draw_enemy(body: Dictionary) -> void:
	var at: Vector2 = body.pos
	var kind := str(body.kind)
	var radius := float(body.radius)
	var warning := float(body.get("warning", 0.0))
	var aim: Vector2 = body.get("aim", Vector2.RIGHT)
	var phased := bool(body.get("phased", false))
	if warning > 0.0:
		_draw_enemy_warning(at, kind, radius, warning, aim)
	var scale_value := clampf(radius / 17.0, 0.75, 1.85)
	var blend := 0.31 if phased else 1.0
	draw_set_transform(at + Vector2(0, 4.0), 0.0, Vector2(scale_value, scale_value * 0.48))
	draw_circle(Vector2.ZERO, 16.0, Color("#1b303b", 0.55 * blend), true, -1.0, true)
	Gait.sample(body, clock)
	var airborne := kind in ["ghost", "depth_blink", "depth_dirge"]
	var phase := float(body.gait_phase)
	var weight := float(body.gait_weight)
	var bob := sin(clock * 4.0 + at.x*.02)*2.2 if airborne else -absf(sin(phase))*1.65*weight
	draw_set_transform(at + Vector2(0.0, bob), 0.0, Vector2.ONE * scale_value)
	var base: Color = PALETTES.get(kind, ZOMBIE)
	if float(body.get("flash", 0.0)) > 0.0:
		base = base.lerp(Color("#ffe3b5"), 0.65)
	var paint := Color(base, blend)
	if not airborne:
		var boss := kind == "boss"
		var foot_span := 15.0 if boss else 8.0
		var foot_radius := 7.7 if boss else 4.7
		for side: float in [-1.0, 1.0]:
			var hip := Vector2(side * foot_span, 1.0)
			var foot := hip + Vector2(0.0, 8.0 if boss else 6.0)
			foot += Gait.foot_offset(side, sin(phase), cos(phase), body.gait_direction, weight * (7.0 if boss else 5.5))
			draw_line(hip, foot, Color(INK, blend), foot_radius * 1.4, true)
			_disc(foot, foot_radius, paint.darkened(.27))
	if kind == "boss":
		var enraged := float(body.health) < float(body.max_health) * 0.45
		_draw_cartoon_boss(paint, warning, enraged)
	else:
		_draw_infected_body(kind, paint)
		_draw_infected_details(kind, paint, aim.x)
	draw_set_transform(Vector2.ZERO)
	if kind in ["boss", "brute", "depth_yeti"]:
		var bar_y := at.y - 42.0 * scale_value if kind == "boss" else at.y - 27.0 * scale_value
		var bar := Rect2(Vector2(at.x - radius, bar_y), Vector2(radius * 2.0, 4.0))
		draw_rect(bar.grow(1.2), INK)
		bar.size.x *= clampf(float(body.health) / maxf(1.0, float(body.max_health)), 0.0, 1.0)
		draw_rect(bar, Color("#f3b589") if kind == "boss" else Color("#dcdeaa"))

func _draw_enemy_warning(at: Vector2, kind: String, radius: float, warning: float, aim: Vector2) -> void:
	var progress := clampf(warning / (0.79 if kind == "boss" else 0.55), 0.04, 1.0)
	var rim := Color(DANGER, 0.85)
	draw_arc(at, radius + 7.0, -PI / 2.0, TAU * progress - PI / 2.0, 34, rim, 2.2, true)
	if kind in ["boss", "spitter", "depth_flame", "depth_frost", "depth_yeti"]:
		var length := 171.0 if kind == "boss" else 108.0
		draw_dashed_line(at + aim * (radius + 7.0), at + aim * length, Color(rim, 0.48), 2.0, 9.0, true, true)

func _draw_infected_body(kind: String, paint: Color) -> void:
	var dark := paint.darkened(0.24)
	match kind:
		"runner", "depth_wolf":
			var ears := PackedVector2Array([Vector2(-20, -28), Vector2(-7, -17), Vector2(9, -19), Vector2(20, -28), Vector2(17, -9), Vector2(17, 3), Vector2(0, 9), Vector2(-17, 2)])
			_inked(ears, paint, 2.6)
			draw_line(Vector2(-17, -21), Vector2(-12, -12), dark, 2.7, true)
			draw_line(Vector2(16, -21), Vector2(11, -12), dark, 2.7, true)
		"ghost", "depth_blink":
			var sheet := PackedVector2Array([Vector2(-18, 6), Vector2(-15, -13), Vector2(-9, -23), Vector2(2, -26), Vector2(12, -22), Vector2(17, -13), Vector2(16, -4), Vector2(20, 6), Vector2(12, 8), Vector2(5, 4), Vector2(-2, 10), Vector2(-8, 6), Vector2(-14, 10)])
			_inked(sheet, paint, 2.4)
			draw_arc(Vector2(1, -15), 9.0, PI + 0.22, TAU - 0.24, 12, Color(PALE, paint.a * 0.56), 1.5, true)
		"brute", "depth_yeti":
			_disc(Vector2(-14, -2), 10.0, dark)
			_disc(Vector2(14, -2), 10.0, dark)
			_disc(Vector2(0, -9), 16.0, paint)
			for side in [-1.0, 1.0]:
				draw_line(Vector2(side * 18.0, -4.0), Vector2(side * 21.0, 0.0), Color(PALE, 0.64), 1.7, true)
				draw_line(Vector2(side * 15.0, -2.0), Vector2(side * 17.0, 2.0), Color(PALE, 0.64), 1.7, true)
		"depth_pumpkin":
			for part: Vector3 in [Vector3(-10, -7, 10), Vector3(10, -7, 10), Vector3(0, -9, 13)]:
				_disc(Vector2(part.x, part.y), part.z, paint)
			draw_polyline(PackedVector2Array([Vector2(0, -22), Vector2(0, -28), Vector2(7, -29)]), Color("#8fc988"), 4.4, true)
			draw_arc(Vector2(2, -24), 9.0, PI + 0.62, TAU - 0.46, 14, Color("#c0d680"), 2.1, true)
		"depth_vampire":
			var cloak := PackedVector2Array([Vector2(-24, -18), Vector2(-10, -10), Vector2(10, -10), Vector2(24, -18), Vector2(18, 4), Vector2(0, 10), Vector2(-18, 4)])
			_inked(cloak, Color("#5f526c"), 2.8)
			_disc(Vector2(0, -10), 13.0, paint)
			draw_line(Vector2(-18, -12), Vector2(-10, -4), Color("#f5a8a2"), 1.8, true)
			draw_line(Vector2(18, -12), Vector2(10, -4), Color("#f5a8a2"), 1.8, true)
		"depth_dirge":
			var hood := PackedVector2Array([Vector2(-15, 6), Vector2(-18, -13), Vector2(0, -28), Vector2(18, -13), Vector2(15, 6), Vector2(0, 9)])
			_inked(hood, dark, 2.6)
			_disc(Vector2(0, -10), 10.0, paint, 1.5)
		_:
			_disc(Vector2(0, -10), 15.0, paint)
			draw_arc(Vector2(-3, -12), 10.0, PI + 0.24, PI * 1.56, 11, Color(PALE, 0.42), 1.8, true)

func _draw_infected_details(kind: String, paint: Color, gaze: float) -> void:
	var eyes_y := -11.0
	var eye_accent := PALE
	match kind:
		"zombie":
			var patch := PackedVector2Array([Vector2(-10, -23), Vector2(0, -24), Vector2(-1, -16), Vector2(-11, -16)])
			_inked(patch, Color("#e1d09e"), 1.5)
			draw_line(Vector2(-6, -22), Vector2(-6, -17), Color("#9c825f"), 1.2, true)
		"spitter":
			_disc(Vector2(0, 2), 7.5, Color("#a6d37d"), 1.5)
			draw_circle(Vector2(-3, 0), 2.3, Color("#f0f6bb"), true, -1.0, true)
		"depth_flame":
			_fire(Vector2(0, -17), Color("#ff9e5e"))
			draw_circle(Vector2(-13, -1), 3.2, Color("#ffd28a"), true, -1.0, true)
			draw_circle(Vector2(13, -1), 3.2, Color("#ffd28a"), true, -1.0, true)
		"depth_frost":
			for side in [-1.0, 1.0]:
				var horn := PackedVector2Array([Vector2(side * 3.0, -20), Vector2(side * 8.0, -32), Vector2(side * 12.0, -28), Vector2(side * 13.0, -20)])
				_inked(horn, Color("#bbf1f4"), 1.7)
			eye_accent = Color("#dbf8ff")
		"depth_wolf":
			draw_line(Vector2(-19, 2), Vector2(-24, 5), Color("#d7c6ca"), 2.3, true)
			draw_line(Vector2(19, 2), Vector2(24, 5), Color("#d7c6ca"), 2.3, true)
			eye_accent = Color("#ffc88c")
		"depth_pumpkin":
			eye_accent = Color("#ffda79")
		"depth_blink":
			var mark := PackedVector2Array([Vector2(-5, -22), Vector2(2, -24), Vector2(-1, -20), Vector2(5, -20), Vector2(-3, -15), Vector2(-1, -19)])
			draw_colored_polygon(mark, Color("#eee1ff"))
		"depth_yeti":
			var horns := Color("#799cbb")
			draw_polyline(PackedVector2Array([Vector2(-15, -14), Vector2(-22, -22), Vector2(-23, -28)]), horns, 4.0, true)
			draw_polyline(PackedVector2Array([Vector2(15, -14), Vector2(22, -22), Vector2(23, -28)]), horns, 4.0, true)
			eye_accent = Color("#dff7ff")
		"depth_bomber":
			_disc(Vector2(8, 1), 9.0, Color("#535d72"), 1.7)
			draw_polyline(PackedVector2Array([Vector2(11, -6), Vector2(14, -13), Vector2(18, -15)]), Color("#efd099"), 2.0, true)
			var sparkle := 3.1 + sin(clock * 13.0) * 1.2
			draw_circle(Vector2(18, -15), sparkle, Color("#ffba86"), true, -1.0, true)
			draw_line(Vector2(6, 1), Vector2(11, 1), Color("#f6b88d"), 1.6, true)
		"depth_vampire":
			eye_accent = Color("#ffb9b7")
		"depth_dirge":
			eye_accent = Color("#bdeefe")
			_draw_music_note(Vector2(-14, -27 + sin(clock * 4.0) * 3.0), Color("#b7e5ee"))
			_draw_music_note(Vector2(16, -21 + sin(clock * 4.0 + 1.6) * 3.0), Color("#b7e5ee", 0.82))
		"ghost":
			eye_accent = Color("#cbe9ff")
	_draw_eyes(Vector2(0.0, eyes_y), gaze, eye_accent, paint.a)
	if kind == "depth_pumpkin":
		var grin := PackedVector2Array([Vector2(-10, -4), Vector2(-5, -2), Vector2(0, -3), Vector2(5, -2), Vector2(10, -4), Vector2(6, 1), Vector2(0, 3), Vector2(-6, 1)])
		_inked(grin, Color("#fce399"), 1.6)
	elif kind == "depth_vampire":
		for x in [-6.0, 6.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2, -3), Vector2(x + 2, -3), Vector2(x, 2)]), PALE)
	elif kind not in ["spitter", "depth_bomber"]:
		draw_arc(Vector2(0.0, -1.0), 4.5, PI + 0.15, TAU - 0.15, 12, Color(INK, paint.a), 1.7, true)

func _draw_eyes(at: Vector2, gaze: float, accent: Color, alpha: float, spacing: float = 6.0) -> void:
	for side in [-1.0, 1.0]:
		var eye := at + Vector2(side * spacing, 0.0)
		draw_circle(eye, 4.5, Color(INK, alpha), true, -1.0, true)
		draw_circle(eye + Vector2(clampf(gaze, -1.0, 1.0), 0.0), 2.45, Color(accent, alpha), true, -1.0, true)
		draw_circle(eye + Vector2(0.5, -1.0), 0.8, Color("#fffdf2", alpha), true, -1.0, true)

func _draw_music_note(at: Vector2, color: Color) -> void:
	draw_circle(at, 2.4, color, true, -1.0, true)
	draw_polyline(PackedVector2Array([at + Vector2(2, 0), at + Vector2(2, -8), at + Vector2(6, -6)]), color, 1.5, true)

func _draw_cartoon_boss(paint: Color, warning: float, enraged: bool) -> void:
	# Barnacled armor, anchor-shaped crown, and a bolted copper bell form one silhouette.
	for side in [-1.0, 1.0]:
		_disc(Vector2(side * 25.0, -9.0), 11.0, paint.darkened(0.20))
		draw_arc(Vector2(side * 25.0, -10.0), 7.0, PI + 0.15, TAU - 0.12, 16, Color("#b9c7aa"), 1.7, true)
	var hull := PackedVector2Array([Vector2(-23, 3), Vector2(-21, -16), Vector2(-15, -26), Vector2(15, -26), Vector2(21, -16), Vector2(23, 3), Vector2(10, 11), Vector2(-10, 11)])
	_inked(hull, paint, 3.1)
	var hat := PackedVector2Array([Vector2(-25, -19), Vector2(-20, -34), Vector2(-11, -29), Vector2(0, -41), Vector2(11, -29), Vector2(20, -34), Vector2(25, -19), Vector2(11, -22), Vector2(0, -20), Vector2(-11, -22)])
	_inked(hat, Color("#344b62"), 3.0)
	draw_line(Vector2(-16, -23), Vector2(16, -23), Color("#d9b482"), 1.8, true)
	_disc(Vector2(0, -31), 5.1, Color("#f0b778"), 1.7)
	draw_arc(Vector2(0, -31), 2.4, 0.12, PI - 0.12, 10, INK, 1.2, true)
	draw_line(Vector2(0, -34), Vector2(0, -29), INK, 1.2, true)
	draw_arc(Vector2(0, -4), 14.0, 0.15, PI - 0.15, 21, paint.lightened(0.27), 1.9, true)
	var glow := Color("#ffca83") if warning <= 0.0 else Color("#ff866c")
	if enraged:
		glow = Color("#ff8a82")
		for side in [-1.0, 1.0]:
			var crack := PackedVector2Array([Vector2(side * 12.0, -19), Vector2(side * 18.0, -15), Vector2(side * 16.0, -8), Vector2(side * 21.0, -4)])
			draw_polyline(crack, Color(glow, 0.45 + sin(clock * 8.0) * 0.16), 3.4, true)
			draw_polyline(crack, glow, 1.2, true)
	_draw_eyes(Vector2(0, -12), 0.0, glow, 1.0, 8.1)
	draw_arc(Vector2(0, 1), 7.4, PI + 0.16, TAU - 0.16, 14, INK, 2.4, true)
	draw_rect(Rect2(-4.5, -4.0, 3.3, 3.7), Color("#f7e3ae"))
	draw_rect(Rect2(1.2, -4.0, 3.3, 3.7), Color("#f7e3ae"))
	for x in [-17.0, 17.0]:
		draw_circle(Vector2(x, 1.5), 2.5, Color("#c6a172"), true, -1.0, true)

func _fire(at: Vector2, tint: Color) -> void:
	var shape := PackedVector2Array([at + Vector2(-7, 3), at + Vector2(-5, -7), at + Vector2(-1, -4), at + Vector2(2, -17), at + Vector2(8, -9), at + Vector2(8, 3), at + Vector2(1, 7)])
	_inked(shape, tint, 1.6)
	draw_circle(at + Vector2(2, 1), 3.7, Color("#ffe09b"), true, -1.0, true)

func _disc(at: Vector2, radius: float, tint: Color, border: float = 2.4) -> void:
	draw_circle(at, radius + border, Color(INK, tint.a), true, -1.0, true)
	draw_circle(at, radius, tint, true, -1.0, true)

func _inked(points: PackedVector2Array, tint: Color, border: float) -> void:
	draw_colored_polygon(points, tint)
	points.append(points[0])
	draw_polyline(points, Color(INK, tint.a), border, true)

func _draw_projectile(shot: Dictionary) -> void:
	if PolarFx.projectile(self,shot,clock): return
	if SkillFx.projectile(self, shot, clock): return
	var at: Vector2 = shot.pos
	var dir: Vector2 = shot.dir
	var radius: float = shot.radius
	var kind := str(shot.get("kind", ""))
	var color: Color = PROJECTILE_COLORS.get(kind, DANGER if shot.hostile else Color("#ffe0a0"))
	if kind.begins_with("drake_"):
		var tail := at - dir * radius * 4.0
		var wing := dir.orthogonal() * radius
		draw_colored_polygon(PackedVector2Array([tail, at + wing, at + dir * radius, at - wing]), Color(color, 0.45))
		draw_line(tail, at, color, radius * 0.64, true)
		draw_circle(at, radius * 0.46, PALE, true, -1.0, true)
		return
	if kind.begins_with("octopus_"):
		draw_circle(at, radius, Color(color, 0.30), true, -1.0, true)
		draw_arc(at, radius, 0.0, TAU, 22, Color(color, 0.88), 1.55, true)
		draw_arc(at, radius * 0.69, 3.37, 4.93, 13, PALE, 1.45, true)
		draw_circle(at - dir * radius * 2.0, radius * 0.22, Color(color, 0.57), true, -1.0, true)
		return
	var length := clampf(radius * 4.0, 11.0, 24.0)
	draw_line(at - dir * length, at, Color(color, 0.47), radius, true)
	if shot.hostile:
		_disc(at, radius, color, 1.4)
		draw_circle(at - Vector2(1, 1) * radius * 0.23, radius * 0.45, Color(PALE, 0.85), true, -1.0, true)
		if kind == "snowball":
			draw_arc(at, radius * 0.76, 0.0, PI * 1.55, 20, Color("#6ebbd5", 0.89), 1.7, true)
	else:
		draw_circle(at, radius + 3.5, Color(color, 0.18), true, -1.0, true)
		draw_circle(at, radius, color, true, -1.0, true)
		draw_circle(at, radius * 0.42, PALE, true, -1.0, true)

func _draw_effect(effect: Dictionary) -> void:
	if PolarFx.effect(self,effect,clock): return
	if SkillFx.effect(self, effect, clock, viewed_player): return
	var at: Vector2 = effect.pos
	var alpha := clampf(float(effect.life) / maxf(0.01, float(effect.max_life)), 0.0, 1.0)
	var radius := float(effect.radius)
	var tint: Color = effect.get("color", Color("#ffdaad"))
	var flavor := str(effect.get("flavor", ""))
	match str(effect.kind):
		"warning":
			_draw_telegraph(at, radius, tint, alpha, effect)
		"zone":
			_draw_skill_zone(at, radius, tint, alpha, flavor)
		"line":
			_draw_skill_line(at, effect.get("end", at), radius, tint, alpha, flavor)
		"cone", "swing":
			_draw_sweep(at, effect, tint, radius, alpha)
		"pet_aura":
			_draw_pet_aura(radius, tint, alpha, flavor)
		"hit":
			var expansion := radius * (1.40 - alpha * 0.5)
			for index in range(5):
				var dir := Vector2.from_angle((index + fposmod(at.x, 7.0) / 7.0) * TAU / 5.0)
				draw_line(at + dir * expansion * 0.50, at + dir * expansion, Color(tint, alpha * 0.85), 2.2, true)
			draw_circle(at, radius * 0.30, Color(PALE, alpha * 0.78), true, -1.0, true)
		"defeat":
			for index in 5:
				var direction := Vector2.from_angle(index * TAU / 5.0 + radius)
				var drift := radius * (1.7 - alpha) * direction
				draw_circle(at + drift, radius * alpha * 0.19, Color(tint, alpha * 0.77), true, -1.0, true)
		_:
			var growth := radius * (1.16 - alpha * 0.32)
			draw_circle(at, growth, Color(tint, alpha * 0.09), true, -1.0, true)
			draw_arc(at, growth, 0.0, TAU, 48, Color(tint, alpha * 0.83), 2.9, true)
			draw_arc(at, growth * 0.77, 0.65, 4.45, 32, Color(PALE, alpha * 0.55), 1.3, true)
			if flavor.begins_with("drake_") or flavor.begins_with("octopus_") or flavor == "wisp_chain_echo":
				_draw_skill_motes(at, growth, tint, alpha, flavor)

func _draw_skill_zone(at: Vector2, radius: float, tint: Color, alpha: float, flavor: String) -> void:
	draw_circle(at, radius, Color(tint, 0.13), true, -1.0, true)
	draw_arc(at, radius, 0.0, TAU, 48, Color(tint, 0.62 * alpha), 2.3, true)
	draw_arc(at, radius * 0.82, clock, clock + TAU * 0.69, 42, Color(tint, 0.36 * alpha), 1.55, true)
	match flavor:
		"drake_meteor":
			var core := at + Vector2(-91.0, -156.0) * alpha
			var streak := core + Vector2(-44.0, -63.0)
			draw_line(streak, core, Color(tint, 0.66), 12.0, true)
			draw_line(streak, core, Color(PALE, 0.92), 4.0, true)
			draw_circle(core, 11.0 + 6.0 * (1.0 - alpha), Color(tint, 0.72), true, -1.0, true)
			draw_circle(core, 5.5, Color(PALE, 0.92), true, -1.0, true)
		"drake_hearth", "octopus_buoys":
			_draw_skill_motes(at, radius * 0.68, tint, alpha, flavor)
		"octopus_net", "octopus_current":
			for index in 3:
				var rotation := -clock * 2.2 + float(index) * TAU / 3.0
				var trail := PackedVector2Array()
				for step in 9:
					var u := float(step) / 8.0
					trail.append(at + Vector2.from_angle(rotation + u * 1.7) * radius * lerpf(0.12, 0.91, u))
				draw_polyline(trail, Color(tint, alpha * 0.52), 2.0, true)

func _draw_skill_line(at: Vector2, end: Vector2, radius: float, tint: Color, alpha: float, flavor: String) -> void:
	if flavor.begins_with("corgi_dash") or flavor == "octopus_tentacle":
		var direction := at.direction_to(end)
		var normal := direction.orthogonal()
		var count := 3 if flavor.begins_with("corgi_dash") else 1
		var highlight := alpha * (0.86 if flavor != "corgi_dash_echo" else 0.98)
		for lane in count:
			var offset := (float(lane) - float(count - 1) * 0.5) * radius * 0.61
			var ribbon := PackedVector2Array()
			for point in 12:
				var u := float(point) / 11.0
				var arc := sin(u * PI) * (radius * 0.42 if count == 1 else radius * 0.23)
				ribbon.append(at.lerp(end, u) + normal * (offset + arc))
			var width := radius * (0.48 if count == 1 else 0.16)
			draw_polyline(ribbon, Color(tint, highlight * 0.32), width * 2.1, true)
			draw_polyline(ribbon, Color(tint, highlight), width, true)
			draw_polyline(ribbon, Color(PALE, highlight * 0.78), 1.5, true)
			if count == 1:
				for point in range(2, 12, 2):
					draw_circle(ribbon[point] + normal * width * 0.18, width * 0.21, Color(PALE, highlight * 0.66), true, -1.0, true)
		return
	draw_line(at, end, Color(tint, alpha * 0.28), 8.5, true)
	draw_line(at, end, Color(tint, alpha), 2.7, true)
	draw_circle(end, radius * 0.48, Color(PALE, alpha * 0.76), true, -1.0, true)

func _draw_skill_motes(at: Vector2, radius: float, tint: Color, alpha: float, flavor: String) -> void:
	var fiery := flavor.begins_with("drake_")
	for index in 8:
		var direction := Vector2.from_angle(index * TAU / 8.0 + radius + clock * 0.8)
		var mote := at + direction * radius * lerpf(0.85, 1.12, 1.0 - alpha)
		if fiery:
			draw_line(mote - direction * 5.0, mote + direction * 4.0, Color(tint, alpha * 0.88), 2.8, true)
			draw_circle(mote, 1.6, Color(PALE, alpha * 0.94), true, -1.0, true)
		else:
			draw_circle(mote, 2.0 + float(index % 3), Color(tint, alpha * 0.58), false, 1.3, true)

func _draw_pet_aura(radius: float, tint: Color, alpha: float, flavor: String) -> void:
	if flavor == "drake_scale":
		for index in 6:
			var turn := clock * 1.9 + index * TAU / 6.0
			draw_arc(viewed_player, radius, turn, turn + 0.54, 11, Color(tint, lerpf(0.34, 0.78, alpha)), 3.0, true)
	else:
		var trail := viewed_player - run.travel * 33.0
		var turn := (-run.travel).angle()
		draw_arc(trail, radius, turn - 0.88, turn + 0.88, 24, Color(tint, lerpf(0.26, 0.84, alpha)), 3.1, true)

func _draw_telegraph(at: Vector2, radius: float, tint: Color, alpha: float, effect: Dictionary) -> void:
	var danger := tint.lerp(DANGER, 0.52)
	if effect.has("end"):
		var end: Vector2 = effect.end
		var side := at.direction_to(end).orthogonal() * radius
		draw_colored_polygon(PackedVector2Array([at + side, at - side, end - side, end + side]), Color(danger, 0.12))
		draw_dashed_line(at + side, end + side, Color(danger, 0.72), 2.1, 9.0, true, true)
		draw_dashed_line(at - side, end - side, Color(danger, 0.72), 2.1, 9.0, true, true)
		return
	if effect.has("angle"):
		var direction: Vector2 = effect.dir
		var aim := direction.angle()
		var half := float(effect.angle)
		var points := PackedVector2Array([at])
		for index in range(25):
			points.append(at + Vector2.from_angle(lerpf(aim - half, aim + half, index / 24.0)) * radius)
		draw_colored_polygon(points, Color(danger, 0.11 + (1.0 - alpha) * 0.08))
		points.append(at)
		draw_polyline(points, Color(danger, 0.76), 2.1, true)
		return
	draw_circle(at, radius, Color(danger, 0.085 + (1.0 - alpha) * 0.12), true, -1.0, true)
	draw_arc(at, radius, 0.0, TAU, 44, Color(danger, 0.8), 2.1, true)
	draw_arc(at, radius * (0.44 + 0.53 * alpha), 0.0, TAU, 38, Color(danger, 0.52), 1.55, true)

func _draw_sweep(at: Vector2, effect: Dictionary, tint: Color, radius: float, alpha: float) -> void:
	var direction: Vector2 = effect.get("dir", effect.get("direction", Vector2.RIGHT))
	var angle := direction.angle()
	var half := float(effect.get("angle", effect.get("arc", 0.7)))
	var outer := radius * lerpf(0.80, 1.0, 1.0 - alpha)
	var points := PackedVector2Array([at])
	for index in range(25):
		points.append(at + Vector2.from_angle(lerpf(angle - half, angle + half, index / 24.0)) * outer)
	draw_colored_polygon(points, Color(tint, 0.18 * alpha))
	draw_arc(at, outer, angle - half, angle + half, 26, Color(tint, 0.89 * alpha), 4.0, true)
	draw_arc(at, outer * 0.89, angle - half * 0.85, angle + half * 0.55, 21, Color(PALE, 0.61 * alpha), 1.45, true)
