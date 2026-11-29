extends RefCounted

const HeldArt = preload("res://scripts/held_weapon_art.gd")
const EDGE := Color("241c22")
const BRASS := Color("b17a4d")
const GOLD := Color("f5bf6d")
const IVORY := Color("ffdf9a")
const CORE := Color("a64238")
const BARREL_DISTANCE := 39.0
const SIDE_SPACING := 9.0
const RECOIL := 2.8

static func shot_origin(side: float,attack: float=.25) -> Vector2:
	return Vector2(BARREL_DISTANCE-_recoil(attack),side*SIDE_SPACING)

static func muzzle_world(position: Vector2,angle: float,side: float,attack: float=.25) -> Vector2:
	return HeldArt.aim_transform(position+HeldArt.POSE_OFFSET,angle,angle)*shot_origin(side,attack)

static func _recoil(attack: float) -> float:
	return clampf(attack/.25,0,1)*RECOIL

static func paint_icon(canvas: CanvasItem,area: Rect2,alpha: float) -> void:
	var scale := minf(area.size.x/52.0,area.size.y/34.0)
	canvas.draw_set_transform(area.get_center()+Vector2(-22,-3)*scale,-.16,Vector2.ONE*scale)
	_pistol(canvas,0.0,alpha)
	canvas.draw_set_transform(area.get_center()+Vector2(-12,3)*scale,.14,Vector2.ONE*scale)
	_pistol(canvas,0.0,alpha)
	canvas.draw_set_transform(Vector2.ZERO)

static func paint_held(canvas: CanvasItem,position: Vector2,angle: float,coat: Color,skin: Color,attack: float,firing_side: float) -> void:
	var pose := HeldArt.aim_transform(position+HeldArt.POSE_OFFSET,angle,angle)
	var cross_sign := HeldArt.cross_axis_sign(angle)
	canvas.draw_set_transform(Vector2.ZERO)
	for side: float in [-1.0,1.0]:
		var firing := side==firing_side
		var recoil := _recoil(attack) if firing else 0.0
		var grip := pose*Vector2(BARREL_DISTANCE-22.0-recoil,side*SIDE_SPACING)
		var shoulder := position+Vector2(side*7.0*cross_sign,-15.0+side)
		var elbow := shoulder.lerp(grip,.52)+Vector2(0,4.0)
		canvas.draw_polyline(PackedVector2Array([shoulder,elbow,grip]),EDGE,7,true)
		canvas.draw_polyline(PackedVector2Array([shoulder,elbow,grip]),coat,5,true)
		canvas.draw_set_transform_matrix(HeldArt.aim_transform(grip,angle,angle))
		_pistol(canvas,attack if firing else 0.0,1.0)
		canvas.draw_rect(Rect2(-2,-1,6,5),EDGE)
		canvas.draw_rect(Rect2(-1,-1,4,3),skin.darkened(.16))
		canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_set_transform(position)

static func _pistol(canvas: CanvasItem,attack: float,alpha: float) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-5,-5),Vector2(18,-5),Vector2(22,-2),Vector2(22,2),Vector2(15,4),Vector2(5,4),Vector2(1,10),Vector2(-5,10),Vector2(-3,3),Vector2(-6,3)]),Color(EDGE,alpha))
	canvas.draw_rect(Rect2(-4,-4,24,4),Color(BRASS,alpha))
	canvas.draw_rect(Rect2(-3,-4,20,2),Color(GOLD,alpha))
	canvas.draw_rect(Rect2(17,-2,4,3),Color(IVORY,alpha))
	canvas.draw_rect(Rect2(-1,1,16,2),Color("5b4034",alpha))
	canvas.draw_rect(Rect2(-3,4,4,5),Color("583439",alpha))
	canvas.draw_line(Vector2(2,-2),Vector2(15,-2),Color("ff795c",alpha),1)
	canvas.draw_rect(Rect2(2,-1,6,3),Color(CORE,alpha))
	canvas.draw_rect(Rect2(3,-1,4,1),Color(IVORY,alpha))
	if attack>.15:
		var flash := clampf((attack-.15)/.10,0,1.0)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(21,-1),Vector2(29,-7),Vector2(28,-2),Vector2(38,0),Vector2(27,2),Vector2(29,7),Vector2(21,1)]),Color("f79948",flash*.9))
		canvas.draw_rect(Rect2(21,-1,10,2),Color("fff0bc",flash))
