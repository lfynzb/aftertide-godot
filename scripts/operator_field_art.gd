extends RefCounted
## Sprite details shared by the player and the Monkey's projection.

const STYLES := {
	"medic": {"coat": Color("bec6ac"), "skin": Color("dfbd9a")},
	"weichong": {"coat": Color("3d5c69"), "skin": Color("b0a693")},
	"monkey": {"coat": Color("965a36"), "skin": Color("d0a171")},
	"dualgun": {"coat": Color("876847"), "skin": Color("c09775")},
	"xuanwu": {"coat": Color("536c59"), "skin": Color("cba47f")},
}

const FIGURES:=preload("res://assets/world_lighthouse/operator_figures.webp")
const Raider := preload("res://scripts/raider_field_art.gd")
const RAIDERS := Raider.ATLAS
const RAIDER_ROWS := Raider.ROWS
const CARDINALS := preload("res://assets/world_lighthouse/operator_cardinals.webp")
const Equipment := preload("res://scripts/operator_equipment_art.gd")
const CELL:=240
const FIGURE_COLUMNS:={"medic":0,"weichong":1,"monkey":2,"dualgun":3,"xuanwu":4}
const HARBOR_TRIM := {
	"medic": Color("bb5b48"), "weichong": Color("76a3a0"), "monkey": Color("b98a50"),
	"dualgun": Color("bd9458"), "xuanwu": Color("829482")
}
const DRAW_RECT := Rect2(-26.0, -39.0, 52.0, 52.0)
const STEP_ANGLE := PI / 4.0

static func octant(facing: Vector2) -> int:
	return 2 if facing.is_zero_approx() else posmod(roundi(facing.angle() / STEP_ANGLE), 8)

static func heading(facing: Vector2) -> Vector2:
	return Vector2.from_angle(octant(facing) * STEP_ANGLE)

static func paint_figure(canvas: CanvasItem, role: String, at: Vector2, facing: Vector2, stride: float, tint: Color = Color.WHITE, gear: Dictionary = {}, travel: Vector2 = Vector2.ZERO, sprint: bool = false, recoil: float = 0.0, reload_pose: float = 0.0, clock: float = 0.0) -> void:
	if RAIDER_ROWS.has(role):
		var entity := {"kind": role, "pos": at, "facing": facing, "gait_phase": asin(clampf(stride / 3.0,-1,1)), "gait_weight": minf(absf(stride),1.0), "gait_direction": travel, "muzzle_flash": recoil}
		Raider.paint(canvas,entity,gear,clock,tint)
		return
	var index := octant(facing)
	var direction := Vector2.from_angle(index * STEP_ANGLE)
	var diagonal := index % 2 == 1
	var row := int(direction.y < 0.0) if diagonal else 0 if index == 2 else 2 if index == 6 else 1
	var source := Rect2(int(FIGURE_COLUMNS.get(role,0)) * CELL, row * CELL, CELL, CELL)
	var texture := FIGURES if diagonal else CARDINALS
	var side := -1.0 if index >= 3 and index <= 5 else 1.0
	var forward := facing.normalized()
	var motion := travel.normalized()
	var lean := stride*.009*direction.x + (motion.x*.065 if sprint else 0.0) + reload_pose*.035*direction.x
	var kick := smoothstep(.07,.25,recoil)*1.8
	var breathing := sin(clock*2.4)*.33 if absf(stride)<.1 else 0.0
	var pose := at + motion*(1.5 if sprint else 0.0) - forward*kick + Vector2(0,breathing-absf(stride)*.38+reload_pose*1.65)
	var pack: Dictionary = gear.get("backpack", {})
	var helmet: Dictionary = gear.get("helmet", {})
	var helmet_rank := Equipment.armor_rank(helmet)
	var head_trim := (10.0 + helmet_rank * 6.0) if helmet_rank > 0 else 0.0
	var backpack_in_front := Equipment.rear_view(direction)
	if not pack.is_empty() and not backpack_in_front:
		canvas.draw_set_transform(pose, lean)
		Equipment.paint_pack(canvas, pack, direction)
	canvas.draw_set_transform(pose, lean, Vector2(side, 1.0))
	if absf(stride) > 0.1:
		_paint_stride(canvas, texture, source, travel if not travel.is_zero_approx() else direction, stride, side, tint, head_trim)
	else:
		var cut := Vector2(0.0, head_trim)
		var offset := cut * DRAW_RECT.size.y / CELL
		canvas.draw_texture_rect_region(texture, Rect2(DRAW_RECT.position + offset, DRAW_RECT.size - offset), Rect2(source.position + cut, source.size - cut), tint)
	_paint_harbor_trim(canvas,role,index,tint)
	if not gear.is_empty():
		canvas.draw_set_transform(pose, lean)
		Equipment.paint_leg_protection(canvas, gear.get("legs", {}), direction, stride)
		Equipment.paint_torso(canvas, gear, direction)
		if not pack.is_empty() and backpack_in_front:
			Equipment.paint_pack(canvas, pack, direction)
		Equipment.paint_helmet(canvas, helmet, direction, role)
	canvas.draw_set_transform(at)

static func _paint_harbor_trim(canvas: CanvasItem, role: String, index: int, tint: Color) -> void:
	if not HARBOR_TRIM.has(role):return
	var color: Color = HARBOR_TRIM[role] * tint
	var rear := index in [5,6,7]
	var shoulder := Vector2(-5 if index in [2,6] else -3,-17)
	match role:
		"medic":
			var cape_edge := PackedVector2Array([shoulder-Vector2(4,2),shoulder+Vector2(8,-1),
				shoulder+Vector2(5,2),shoulder+Vector2(-3,4)])
			canvas.draw_colored_polygon(cape_edge,color)
			if not rear:canvas.draw_line(shoulder+Vector2(2,2),shoulder+Vector2(3,6),color.darkened(.22),2.0)
		"weichong":
			if not rear:canvas.draw_line(shoulder+Vector2(4,-7),shoulder+Vector2(9,-7),Color("caa56a")*tint,1.35)
		"monkey":
			canvas.draw_line(shoulder+Vector2(-2,13),shoulder+Vector2(8,11),color,2.0)
		"dualgun":
			canvas.draw_line(shoulder+Vector2(-2,3),shoulder+Vector2(-3,13),color,2.0)
		"xuanwu":
			canvas.draw_line(shoulder+Vector2(-4,2),shoulder+Vector2(0,1),color,2.3)
			if index in [2,6]:canvas.draw_line(shoulder+Vector2(9,1),shoulder+Vector2(13,2),color,2.3)

static func _paint_stride(canvas: CanvasItem, texture: Texture2D, source: Rect2, travel: Vector2, stride: float, side: float, tint: Color, head_trim: float) -> void:
	const JOINT := 196.0
	var pixels := DRAW_RECT.size.x / CELL
	var cut := Vector2(0.0, head_trim)
	var torso := Rect2(source.position + cut, Vector2(CELL, JOINT - head_trim))
	canvas.draw_texture_rect_region(texture, Rect2(DRAW_RECT.position + cut * pixels, torso.size * pixels), torso, tint)
	# Keep the hip edge and centre seam shared so the boot swing never paints a second silhouette.
	var swing := Vector2(travel.x * side, travel.y * .68 - .33) * stride * 2.0
	var atlas_size := texture.get_size()
	var colors := PackedColorArray([tint])
	for foot in 2:
		var left := foot * CELL * .5
		var right := left + CELL * .5
		var corners := [Vector2(left, JOINT), Vector2(right, JOINT), Vector2(right, CELL), Vector2(left, CELL)]
		var uv := PackedVector2Array()
		var vertices := PackedVector2Array()
		for corner: Vector2 in corners:
			uv.append((source.position + corner) / atlas_size)
			vertices.append(DRAW_RECT.position + corner * pixels)
		if foot == 0:
			vertices[3] += swing
		else:
			vertices[2] -= swing
		canvas.draw_polygon(vertices, colors, uv, texture)

static func paint_monkey_echo(canvas: CanvasItem, at: Vector2, direction: Vector2, alpha: float) -> void:
	var side := 1.0 if direction.x >= 0.0 else -1.0
	canvas.draw_circle(at+Vector2(0,9),17.0,Color("291e23",alpha*0.4))
	paint_figure(canvas,"monkey",at,direction,0,Color("ffe4aa",alpha))
	var stick_from := Vector2(side*18,-34)
	var stick_to := Vector2(side*27,15)
	canvas.draw_line(stick_from,stick_to,Color("493326",alpha),5.0,true)
	canvas.draw_line(stick_from,stick_to,Color("b58a46",alpha),3.0,true)
	for progress in [0.0,0.08,0.88,0.96]:
		var band := stick_from.lerp(stick_to,progress)
		canvas.draw_line(band-Vector2(2,0),band+Vector2(2,0),Color("f9d980",alpha),2.0)
	canvas.draw_set_transform(Vector2.ZERO)
