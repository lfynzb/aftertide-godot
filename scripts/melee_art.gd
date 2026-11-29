extends RefCounted

const Combat := preload("res://scripts/melee_combat.gd")
# Both atlases face right and share a grip position for the operator pose.
const ATLAS := preload("res://assets/weapons/melee.png")
const TILE := Vector2i(88, 64)
const ORIGIN := Vector2(0, 32)
const GRIP_DISTANCE := 13.0
const LightsaberModes := preload("res://scripts/lightsaber_modes.gd")
const LIGHTSABER_ID := LightsaberModes.WEAPON_ID
const LIGHTSABER_EMITTER := 29.0
const LIGHTSABER_ICON_TIP := 118.0
const DETAILED_ATLAS := preload("res://assets/weapons/relic_melee.png")
const DETAILED_TILE := Vector2i(352, 184)
const DETAILED_ORIGIN := Vector2(44, 100)
const DETAILED_HELD_SCALE := 0.5
const DETAILED_SOURCE := {
	"reaper_scythe": Rect2i(31, 20, 264, 116),
	"angel_sword": Rect2i(371, 38, 270, 121),
	"tidegate_anchor": Rect2i(729, 36, 250, 127),
	"frostline_lance": Rect2i(1091, 78, 292, 43),
	"redtide_cutlass": Rect2i(1437, 40, 244, 91),
	"war_hammer": Rect2i(1804, 75, 104, 49),
	"katana": Rect2i(2156, 90, 140, 19),
}
# Upright icon centers and heights in cells, aligned with their inventory silhouettes.
const GRID_POSES := {
	"war_hammer": Vector3(0.71, 2.00, 2.72),
	"tidegate_anchor": Vector3(0.81, 1.72, 2.86),
	"reaper_scythe": Vector3(1.00, 2.49, 4.16),
	"angel_sword": Vector3(0.70, 1.89, 2.72),
}
const SOURCE := {
	"crowbar": Rect2i(3,20,40,18), "knife": Rect2i(92,26,37,13),
	"axe": Rect2i(180,21,43,23), "spear": Rect2i(266,26,67,12),
	"bat": Rect2i(3,89,49,15), "machete": Rect2i(93,88,47,15),
	"fire_axe": Rect2i(180,81,45,28), "halberd": Rect2i(90,143,71,30),
}

static func paint_icon(canvas: CanvasItem, area: Rect2, id: String, rotated: bool, alpha: float, grid_cell: float = 0.0, saber_mode: String = "white") -> void:
	if id==LIGHTSABER_ID:
		var upright := not rotated and area.size.y>area.size.x
		var bounds := Vector2(22.0,LIGHTSABER_ICON_TIP) if upright else Vector2(LIGHTSABER_ICON_TIP,22.0)
		var fit := .90*minf(area.size.x/bounds.x,area.size.y/bounds.y)
		var angle := -PI*.5 if upright else 0.0
		canvas.draw_set_transform(area.get_center()-Vector2.from_angle(angle)*LIGHTSABER_ICON_TIP*fit*.5,angle,Vector2.ONE*fit)
		_paint_lightsaber(canvas,LIGHTSABER_ICON_TIP,.5,alpha,LightsaberModes.profile({"saber_mode":saber_mode}).color)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var atlas := DETAILED_ATLAS if DETAILED_SOURCE.has(id) else ATLAS
	var source: Rect2i = DETAILED_SOURCE.get(id, SOURCE.get(id, SOURCE.crowbar))
	var upright := not rotated and area.size.y > area.size.x
	var model_size := Vector2(source.size)
	var display_size := Vector2(model_size.y, model_size.x) if upright else model_size
	var scale_factor := 0.90 * minf(area.size.x / display_size.x, area.size.y / display_size.y)
	var position := area.get_center()
	if grid_cell > 0.0 and GRID_POSES.has(id):
		var pose: Vector3 = GRID_POSES[id]
		var center := Vector2(pose.x, pose.y)
		if rotated:
			center = Vector2(area.size.x / grid_cell - pose.y, pose.x)
		position = area.position + center * grid_cell
		scale_factor = pose.z * grid_cell / model_size.x
		upright = not rotated
	canvas.draw_set_transform(position, -PI / 2.0 if upright else 0.0, Vector2.ONE * scale_factor)
	canvas.draw_texture_rect_region(atlas, Rect2(-model_size / 2.0, model_size), Rect2(source), Color(1,1,1,alpha))
	canvas.draw_set_transform(Vector2.ZERO)

static func sweep_sign(aim: float) -> float:
	return 1.0 if cos(aim) > 0.0001 else -1.0

static func held_pose(origin: Vector2, aim: float, stats: Dictionary, attack: float) -> Transform2D:
	# The artwork points right. Mirror its edge and the swing together on the left.
	var mirror := sweep_sign(aim)
	var swing := aim + mirror * (Combat.pose_angle(stats, aim, attack) - aim)
	var extension := Vector2.from_angle(swing) * Combat.pose_extension(stats, attack)
	if stats.get("melee_signature","")=="forge_thunder" and attack>0.0:
		var phase := 1.0-clampf(attack/Combat.ATTACK_TIME,0.0,1.0)
		var drop := smoothstep(.20,.30,phase)*(1.0-smoothstep(.57,.94,phase))
		extension+=Vector2.DOWN*10.0*drop
	return Transform2D(swing, Vector2(1.0, mirror), 0.0, origin + extension)

static func paint_held(canvas: CanvasItem, id: String, clock: float, reach: float = 0.0, saber_mode: String = "white") -> void:
	var forge_model: Dictionary=GameCatalog.items().get(id,{})
	if forge_model.has("forge_region"):
		preload("res://scripts/forge_gear_art.gd").paint_blade(canvas,forge_model,reach)
		return
	if id==LIGHTSABER_ID:
		_paint_lightsaber(canvas,lightsaber_tip(reach),.5+.5*sin(clock*18.0),1.0,LightsaberModes.profile({"saber_mode":saber_mode}).color)
		return
	var detailed := DETAILED_SOURCE.has(id)
	var source: Rect2i = DETAILED_SOURCE.get(id, SOURCE.get(id, SOURCE.crowbar))
	var tile := DETAILED_TILE if detailed else TILE
	var position := Vector2(source.position % tile) - (DETAILED_ORIGIN if detailed else ORIGIN)
	var scale_factor := DETAILED_HELD_SCALE if detailed else 1.0
	var display := Rect2(position * scale_factor, Vector2(source.size) * scale_factor)
	canvas.draw_texture_rect_region(DETAILED_ATLAS if detailed else ATLAS, display, Rect2(source))
	if detailed:
		_paint_relic_light(canvas, id, clock)

static func lightsaber_tip(reach: float) -> float:
	return maxf(LIGHTSABER_EMITTER+12.0,reach)

static func _paint_lightsaber(canvas: CanvasItem,tip: float,pulse: float,alpha: float,tint: Color) -> void:
	var emitter := Vector2(LIGHTSABER_EMITTER,0.0)
	var tip_point := Vector2(tip,0.0)
	canvas.draw_line(emitter,tip_point,Color(tint.darkened(.26),alpha*(.28+.13*pulse)),15.0,true)
	canvas.draw_line(emitter,tip_point,Color(tint,alpha*.72),8.0,true)
	canvas.draw_colored_polygon(PackedVector2Array([emitter+Vector2(0,-3),Vector2(tip-5,-1.9),tip_point,Vector2(tip-5,1.9),emitter+Vector2(0,3)]),Color(tint.lerp(Color.WHITE,.58),alpha))
	canvas.draw_line(emitter,tip_point,Color("ffffff",alpha*.91),1.35,true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,-3),Vector2(4,-5),Vector2(20,-5),Vector2(24,-7),Vector2(29,-7),Vector2(31,-4),Vector2(31,4),Vector2(29,7),Vector2(24,7),Vector2(20,5),Vector2(4,5),Vector2(0,3)]),Color("0e1921",alpha))
	canvas.draw_line(Vector2(3,-3.1),Vector2(23,-3.1),Color("95b9bd",alpha*.90),1.5,true)
	canvas.draw_line(Vector2(3,3.0),Vector2(23,3.0),Color("498088",alpha),1.3,true)
	for x in [6.0,9.5,17.0,20.5]:
		canvas.draw_line(Vector2(x,-2.0),Vector2(x,2.3),Color("425460",alpha),1.4,true)
	canvas.draw_circle(Vector2(25.5,0),5.0,Color("34616b",alpha))
	canvas.draw_circle(Vector2(26.8,0),2.7,Color(tint,alpha*(.65+.35*pulse)))

static func _paint_relic_light(canvas: CanvasItem, id: String, clock: float) -> void:
	var pulse := 0.5 + 0.5 * sin(clock * 4.0)
	match id:
		"angel_sword":
			canvas.draw_circle(Vector2(36, 0), 5.0, Color("c6e9df", 0.08 + pulse * 0.08))
			var shine := fposmod(clock * 0.73, 1.0)
			var light := Vector2(55.0 + shine * 65.0, sin(shine * PI) * -1.5)
			var intensity := sin(shine * PI)
			canvas.draw_line(light - Vector2(7, 0), light + Vector2(3, 0), Color("effff1", intensity * 0.7), 1.3, true)
			canvas.draw_line(light - Vector2(0, 3), light + Vector2(0, 3), Color("efecc2", intensity * 0.52), 1.0, true)
		"reaper_scythe":
			canvas.draw_circle(Vector2(107, 0), 7.0, Color("e05e4c", 0.08 + pulse * 0.13))
			for index in range(3):
				var phase := fposmod(clock * 0.6 + float(index) / 3.0, 1.0)
				var edge := Vector2(66.0 + float(index) * 15.0, -29.0 - float(index) * 3.0)
				var ember := edge + Vector2(-phase * 5.0, -phase * 8.0)
				canvas.draw_line(ember, ember + Vector2(2, 2), Color("ff9e77", sin(phase * PI) * 0.48), 1.25, true)
		"tidegate_anchor":
			canvas.draw_circle(Vector2(65, 0), 6.0, Color("88dbbb", 0.05 + pulse * 0.15))
		"frostline_lance":
			var shine := fposmod(clock * 0.95, 1.0)
			var light := Vector2(48.0 + shine * 67.0, 0.0)
			canvas.draw_line(light - Vector2(5, 0), light + Vector2(3, 0), Color("a4effb", sin(shine * PI) * 0.64), 1.0, true)
		"redtide_cutlass":
			canvas.draw_circle(Vector2(27, 0), 4.0, Color("efa782", 0.04 + pulse * 0.12))
