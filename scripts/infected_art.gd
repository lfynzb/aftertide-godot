extends RefCounted

const DEPTH = preload("res://scripts/depth_infected_art.gd")
const FieldGear = preload("res://scripts/operator_field_art.gd")
const Boss = preload("res://scripts/boss_model_art.gd")
const Figure = preload("res://scripts/field_infected_figure.gd")
const ATLAS_PATH := "res://assets/world_lighthouse/field_infected.webp"

static func paint(canvas: Node2D, entity: Dictionary, clock: float, tint: Color = Color.WHITE) -> bool:
	var kind: String = entity.kind
	if DEPTH.FIGURES.has(kind):
		DEPTH.paint(canvas, entity, clock)
		return true
	if not Figure.SPECIES.has(kind):return false
	var point: Vector2 = entity.pos
	var facing: Vector2 = entity.get("facing", Vector2.DOWN)
	var size := 1.26 if kind in Figure.HEAVY else 1.10 if kind in ["demon","angel"] else .99
	var leap := float(entity.get("leap_left", 0.0))
	var bounce := sin(PI * clampf(1.0 - leap / maxf(.01, float(entity.get("leap_duration",.44))),0,1)) * 68 if leap > 0.0 else 0.0
	canvas.draw_set_transform(point, 0, Vector2(size, size * .32))
	canvas.draw_circle(Vector2(0,6),14,Color("15272c",.32 if leap <= 0.0 else .16), true, -1, true)
	canvas.draw_set_transform(point - Vector2(0,bounce),0,Vector2(-size if facing.x < 0 else size,size))
	Figure.pose(canvas,Rect2(-26,-43,52,52),entity,clock,tint)
	canvas.draw_set_transform(Vector2.ZERO)
	return true

static func paint_corpse(canvas: Node2D, kind: String) -> bool:
	var hue := Color("83928c")
	if FieldGear.RAIDER_ROWS.has(kind):
		var row: int = FieldGear.RAIDER_ROWS[kind]
		canvas.draw_texture_rect_region(FieldGear.RAIDERS,Rect2(-18,-18,36,36),Rect2(0,row*FieldGear.CELL,FieldGear.CELL,FieldGear.CELL),hue)
		return true
	if Boss.PARTS.has(kind):
		var column := Boss.PARTS.keys().find(kind)
		canvas.draw_texture_rect_region(Boss.FIGURES,Rect2(-31,-25,62,50),Rect2(column*320,0,320,320),hue)
		return true
	if Boss.REGIONAL.has(kind):
		var row: int = Boss.REGIONAL[kind][0]
		canvas.draw_texture_rect_region(Boss.REGIONAL_ATLAS,Rect2(-34,-27,68,54),Rect2(0,row*192,192,192),hue)
		return true
	var roster = preload("res://scripts/depth_encounters.gd")
	if roster.FIGURES.has(kind):
		var index: int = roster.FIGURES[kind]
		canvas.draw_texture_rect_region(roster.ATLAS,Rect2(-18,-15,36,30),Rect2((index%3)*256,floori(index/3.0)*256,256,256),Color("83928c"))
		return true
	if not Figure.SPECIES.has(kind):return false
	Figure.portrait(canvas,Rect2(-16,-17,32,31),kind,Color("83928c"))
	return true

static func shockwave(canvas: CanvasItem, kind: String, origin: Vector2, tint: Color, fade: float) -> void:
	var distance := {"slam":90.0,"boss_slam":158.0,"brute_slam":108.0,"scream":140.0}
	var reach: float = distance[kind]
	var age := 1.0 - fade
	var radius := reach * age
	if kind == "scream":
		for ring in 3:
			var wave := radius - reach * ring * .13
			if wave < 1:continue
			for section in 3:
				var angle := section * TAU / 3.0 + age * .32 + ring * .19
				canvas.draw_arc(origin,wave,angle,angle+1.85,20,Color(tint,fade * (1.0 - .17 * ring)),2.5 - ring * .45,true)
		return
	canvas.draw_arc(origin,maxf(1,radius),0,TAU,42,Color(tint,fade * .7),2,true)
	for index in 9:
		var axis := Vector2.from_angle(index * TAU / 9.0 + sin(index * 1.91) * .16)
		var bend := axis.orthogonal() * (3.0 if index % 2 else -3.0)
		var tip := origin + axis * radius * (.76 + .08 * (index % 4))
		var crack := PackedVector2Array([origin + axis * radius * .32,origin + axis * radius * .54 + bend,tip])
		canvas.draw_polyline(crack, Color(tint,fade * .72), 1.8,true)
		var chip := tip - Vector2(0,sin(PI*age) * (5 + index % 3 * 3))
		canvas.draw_line(chip,chip+axis*(1.5+fade*3),Color(tint.lightened(.2),fade),1+fade*1.5,true)
