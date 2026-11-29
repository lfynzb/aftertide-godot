extends RefCounted
## Small, high-contrast silhouettes for the snow crew and postal fleet.

const Content := preload("res://scripts/salvage_polar_post.gd")
const INK := Color("253950")
const PAPER := Color("fff4d8")
static var STAR := PackedVector2Array([Vector2(1,0),Vector2(.29,.22),Vector2(.31,.95),Vector2(-.12,.34),Vector2(-.82,.59),Vector2(-.39,0),Vector2(-.82,-.59),Vector2(-.12,-.34),Vector2(.31,-.95),Vector2(.29,-.22)])
static var ICE := PackedVector2Array([Vector2(1.7,0),Vector2(-.45,-.89),Vector2(-1.0,-.10),Vector2(-.65,.66)])
static var MAIL := PackedVector2Array([Vector2(-1.18,-.72),Vector2(1.18,-.72),Vector2(1.18,.72),Vector2(-1.18,.72)])
static var MOON := PackedVector2Array([Vector2(-.18,-1.3),Vector2(.63,-.82),Vector2(.96,-.15),Vector2(.90,.41),Vector2(.52,.98),Vector2(-.32,1.33),Vector2(.04,.69),Vector2(.17,.20),Vector2(.10,-.42)])
static func shape(canvas: CanvasItem, points: PackedVector2Array, tint: Color) -> void:
	canvas.draw_colored_polygon(points,tint)
	var outline := points.duplicate()
	outline.append(outline[0])
	canvas.draw_polyline(outline,INK,.15,true)

static func projectile(canvas: CanvasItem, shot: Dictionary, clock: float) -> bool:
	var key: String = shot.kind
	if not Content.SPECS.has(key): return false
	if float(shot.get("wait",0)) > 0: return true
	var at: Vector2 = shot.pos
	var direction: Vector2 = shot.dir
	var r := float(shot.radius)
	var tint: Color = Content.SPECS[key][2]
	var last := at - direction * r * 2.8
	canvas.draw_circle(last,r * .42, Color(tint,.37),true,-1,true)
	canvas.draw_set_transform(at,direction.angle(),Vector2.ONE*r)
	match key:
		"penguin_snow":
			canvas.draw_circle(Vector2.ZERO,1.2,INK,true,-1,true)
			canvas.draw_circle(Vector2.ZERO,1.02,tint,true,-1,true)
			canvas.draw_arc(Vector2.ZERO,.67,clock*7,clock*7+3.6,12,Color("86c8e4"),.21,true)
		"rabbit_letter":
			shape(canvas,MAIL,Color("fff0d8"))
			canvas.draw_polyline(PackedVector2Array([MAIL[0],Vector2(.01,.22),MAIL[1]]),Color("a14767"),.17,true)
			canvas.draw_circle(Vector2(.02,.13),.26,Color("f7778f"),true,-1,true)
		"rabbit_crescent": shape(canvas,MOON,tint)
		"rabbit_star","rabbit_orbit":
			shape(canvas,STAR,tint)
			canvas.draw_circle(Vector2.ZERO,.26,PAPER,true,-1,true)
		_:
			shape(canvas,ICE,tint)
			canvas.draw_line(ICE[2],ICE[0],PAPER,.16,true)
	canvas.draw_set_transform(Vector2.ZERO)
	return true

static func effect(canvas: CanvasItem, fx: Dictionary, clock: float) -> bool:
	var key := str(fx.get("flavor",""))
	if not Content.SPECS.has(key): return false
	var at: Vector2 = fx.pos
	var radius := float(fx.radius)
	var t := 1.0 - clampf(float(fx.life) / maxf(.01,float(fx.max_life)),0.0,1.0)
	var color: Color = Content.SPECS[key][2]
	if fx.kind == "signal_lamp":
		canvas.draw_arc(at,radius * .82,clock*3,clock*3+TAU*.85,22,Color(color,1-t),2,true)
		canvas.draw_circle(at,radius * .45,Color("ffdb8f",1-t),true,-1,true)
	elif fx.kind == "zone" and key == "rabbit_stamp":
		canvas.draw_circle(at,radius,Color(color,.13),true,-1,true)
		for fraction in [.67,.88]: canvas.draw_arc(at,radius * fraction,0,TAU,40,Color(color,.87),2,true)
		canvas.draw_set_transform(at - Vector2(0,(1-t)*15),-.28,Vector2.ONE * radius * .4)
		shape(canvas,STAR,Color("ffb6a2"))
		canvas.draw_set_transform(Vector2.ZERO)
	elif fx.kind == "zone":
		canvas.draw_arc(at,radius,0,TAU,28,Color("80dcfb",.65),1.6,true)
		canvas.draw_set_transform(at + Vector2(0,sin(clock*6)*2),-.22,Vector2(radius*.48,radius*.29))
		shape(canvas,ICE,Color("9de8f1"))
		canvas.draw_set_transform(Vector2.ZERO)
		canvas.draw_circle(at-Vector2(0,6),4+2*t,Color("ffb571"),true,-1,true)
	else:
		for i in 6:
			var dir := Vector2.from_angle(i*TAU/6 + at.x)
			canvas.draw_set_transform(at + dir * radius * (.18+t*.9),dir.angle(),Vector2.ONE * maxf(.6,radius*.19*(1-t)))
			shape(canvas,ICE if key.begins_with("penguin") else STAR,color)
		canvas.draw_set_transform(Vector2.ZERO)
	return true
