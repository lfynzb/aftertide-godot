extends RefCounted

const ICON_PATHS := {
	"smoke":[[Vector2(5,25),Vector2(12,25),Vector2(17,19),Vector2(24,20),Vector2(29,14),Vector2(35,14)],[Vector2(5,32),Vector2(16,32),Vector2(22,27),Vector2(32,27)],[Vector2(9,17),Vector2(15,17),Vector2(21,11),Vector2(28,11)]],
	"move":[[Vector2(19,8),Vector2(32,20),Vector2(19,32)],[Vector2(8,8),Vector2(21,20),Vector2(8,32)]],
	"health":[[Vector2(14,7),Vector2(26,7),Vector2(26,14),Vector2(33,14),Vector2(33,26),Vector2(26,26),Vector2(26,33),Vector2(14,33),Vector2(14,26),Vector2(7,26),Vector2(7,14),Vector2(14,14),Vector2(14,7)]],
	"stamina":[[Vector2(23,4),Vector2(8,23),Vector2(18,23),Vector2(16,36),Vector2(32,17),Vector2(21,17),Vector2(23,4)]],
	"carry":[[Vector2(8,32),Vector2(8,13),Vector2(32,13),Vector2(32,32),Vector2(8,32)],[Vector2(15,13),Vector2(15,8),Vector2(25,8),Vector2(25,13)],[Vector2(8,21),Vector2(32,21)],[Vector2(18,20),Vector2(18,25),Vector2(22,25),Vector2(22,20)]],
	"damage":[[Vector2(20,4),Vector2(20,13)],[Vector2(20,27),Vector2(20,36)],[Vector2(4,20),Vector2(13,20)],[Vector2(27,20),Vector2(36,20)]],
	"blink":[[Vector2(24,11),Vector2(33,20),Vector2(24,29)],[Vector2(30,20),Vector2(13,20)],[Vector2(9,10),Vector2(16,10)],[Vector2(5,30),Vector2(12,30)]],
	"shield":[[Vector2(20,6),Vector2(32,10),Vector2(31,22),Vector2(27,29),Vector2(20,34),Vector2(13,29),Vector2(9,22),Vector2(8,10),Vector2(20,6)],[Vector2(15,20),Vector2(19,24),Vector2(26,16)]],
	"charges":[[Vector2(16,8),Vector2(8,20),Vector2(16,32)],[Vector2(24,8),Vector2(32,20),Vector2(24,32)],[Vector2(20,12),Vector2(20,28)]],
	"pistol":[[Vector2(4,12),Vector2(36,12),Vector2(36,19),Vector2(25,19),Vector2(22,31),Vector2(16,31),Vector2(17,19),Vector2(4,19),Vector2(4,12)],[Vector2(24,19),Vector2(24,23),Vector2(20,23)]],
	"recovery":[[Vector2(34,18),Vector2(34,9),Vector2(27,9)],[Vector2(6,22),Vector2(6,31),Vector2(13,31)],[Vector2(21,10),Vector2(15,21),Vector2(22,21),Vector2(19,30),Vector2(27,19),Vector2(20,19)]],
	"clone":[[Vector2(7,30),Vector2(7,25),Vector2(12,21),Vector2(22,21),Vector2(28,25),Vector2(28,30),Vector2(7,30)],[Vector2(28,20),Vector2(34,25),Vector2(34,30)]],
	"blast":[[Vector2(20,5),Vector2(23,16),Vector2(34,11),Vector2(28,21),Vector2(35,28),Vector2(24,26),Vector2(20,35),Vector2(17,25),Vector2(5,29),Vector2(12,21),Vector2(6,10),Vector2(17,16),Vector2(20,5)]],
	"range":[[Vector2(16,6),Vector2(6,6),Vector2(6,16)],[Vector2(24,6),Vector2(34,6),Vector2(34,16)],[Vector2(6,24),Vector2(6,34),Vector2(16,34)],[Vector2(24,34),Vector2(34,34),Vector2(34,24)]]
}

static func glyph(canvas: CanvasItem, bounds: Rect2, id: String, ink: Color) -> bool:
	if not ICON_PATHS.has(id):
		return false
	var scale := minf(bounds.size.x,bounds.size.y)/40.0
	var origin := bounds.get_center()-Vector2.ONE*20.0*scale
	for path: Array in ICON_PATHS[id]:
		var vertices := PackedVector2Array()
		for point: Vector2 in path:
			vertices.append(origin+point*scale)
		canvas.draw_polyline(vertices,ink,maxf(1.0,2.0*scale),true)
	if id == "damage":
		canvas.draw_arc(bounds.get_center(),8.0*scale,0,TAU,22,ink,2.0*scale,true)
	elif id == "clone":
		canvas.draw_arc(origin+Vector2(17,12)*scale,5.0*scale,0,TAU,20,ink,1.8*scale,true)
		canvas.draw_arc(origin+Vector2(27,12)*scale,5.0*scale,-PI/2,PI/2,12,ink,1.8*scale,true)
	elif id == "range":
		canvas.draw_arc(bounds.get_center(),5.0*scale,0,TAU,20,ink,1.8*scale,true)
	return true

static func backdrop(canvas: CanvasItem, size: Vector2, id: String, accent: Color) -> void:
	match id:
		"medic":_field_kit(canvas,size,accent)
		"weichong":_phase_array(canvas,size,accent)
		"monkey":_staff(canvas,size,accent)
		"dualgun":_armory(canvas,size,accent)
		"xuanwu":_shell(canvas,size,accent)

static func _field_kit(canvas: CanvasItem, size: Vector2, accent: Color) -> void:
	var body := Rect2(size*Vector2(.17,.31),size*Vector2(.66,.41))
	var handle := Rect2(size*Vector2(.34,.21),size*Vector2(.32,.18))
	_plate(canvas,handle,accent,22)
	_plate(canvas,handle.grow(-10),accent,15)
	_plate(canvas,body.grow(15),accent,28)
	_plate(canvas,body,accent,23)
	_plate(canvas,body.grow(-13),accent,15)
	for side in [.23,.77]:
		var x := body.position.x+body.size.x*float(side)
		canvas.draw_line(Vector2(x,body.position.y+10),Vector2(x,body.end.y-10),Color(accent,.22),2.0,true)
		_plate(canvas,Rect2(Vector2(x-14,body.position.y-12),Vector2(28,25)),accent,5)
	var cross_size := minf(body.size.x,body.size.y)*.48
	var cross_center := body.get_center()
	canvas.draw_circle(cross_center,cross_size*.56,Color(accent,.075),true,-1.0,true)
	canvas.draw_arc(cross_center,cross_size*.56,0,TAU,42,Color(accent,.21),1.2,true)
	glyph(canvas,Rect2(cross_center-Vector2.ONE*cross_size*.5,Vector2.ONE*cross_size),"health",Color(accent,.30))

static func _phase_array(canvas: CanvasItem, size: Vector2, accent: Color) -> void:
	var bounds := Rect2(size*Vector2(.16,.23),size*Vector2(.68,.48))
	var center := bounds.get_center()
	for step in range(3):
		var start := bounds.position+Vector2(step*22,step*15)
		var finish := bounds.end-Vector2(step*22,step*15)
		var points := PackedVector2Array([Vector2(start.x,center.y),Vector2(start.x+bounds.size.x*.23,finish.y),Vector2(finish.x-bounds.size.x*.28,finish.y),Vector2(finish.x,center.y),Vector2(finish.x-bounds.size.x*.28,start.y),Vector2(start.x+bounds.size.x*.23,start.y),Vector2(start.x,center.y)])
		if step==0:
			var fill := points.duplicate()
			fill.remove_at(fill.size()-1)
			canvas.draw_colored_polygon(fill,Color(accent,.08))
		canvas.draw_polyline(points,Color(accent,.28-.05*step),1.5,true)
	for offset in [-1,1]:
		var a := center+Vector2(bounds.size.x*float(offset)*.42,-27)
		var b := center+Vector2(bounds.size.x*float(offset)*.49,-27)
		canvas.draw_line(a,b,Color(accent,.4),2.0,true)
	var mark := Vector2.ONE*minf(90.0,bounds.size.y*.42)
	glyph(canvas,Rect2(center-mark*.5,mark),"blink",Color(accent,.32))

static func _staff(canvas: CanvasItem, size: Vector2, accent: Color) -> void:
	var foot := size*Vector2(.10,.66)
	var tip := size*Vector2(.90,.25)
	var direction := foot.direction_to(tip)
	var rim := direction.orthogonal()
	canvas.draw_line(foot,tip,Color("2a2927",.84),30.0,true)
	canvas.draw_line(foot-rim*14.0,tip-rim*14.0,Color(accent,.34),1.5,true)
	canvas.draw_line(foot+rim*14.0,tip+rim*14.0,Color(accent,.34),1.5,true)
	canvas.draw_line(foot,tip,Color(accent,.20),4.0,true)
	for segment in [.0,.045,.095,.155,.825,.89,.945,1.0]:
		var point := foot.lerp(tip,float(segment))
		canvas.draw_line(point-rim*19.0,point+rim*19.0,Color(accent,.45),2.2,true)
	for band in [.02,.13,.86,.98]:
		var start := foot.lerp(tip,float(band))
		canvas.draw_line(start,start+direction*14.0,Color(accent,.28),26.0,true)
	for sign_value in [-1.0,1.0]:
		var center := (foot+tip)*.5+rim*float(sign_value)*33.0
		canvas.draw_arc(center,44.0,-PI/2.0-.64,PI/2.0+.64,24,Color(accent,.14),1.4,true)

static func _plate(canvas: CanvasItem, rect: Rect2, accent: Color, corners: int) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color=Color(accent,.055)
	shape.border_color=Color(accent,.25)
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(corners)
	shape.corner_detail=8
	canvas.draw_style_box(shape,rect)

static func _armory(canvas: CanvasItem,size: Vector2,accent: Color) -> void:
	var center := size*Vector2(.5,.40)
	var radius := minf(size.x,size.y)*.28
	canvas.draw_arc(center,radius,0,TAU,50,Color(accent,.17),1.5,true)
	canvas.draw_arc(center,radius*.83,0,TAU,50,Color(accent,.1),1,true)
	for sign_value in [-1.0,1.0]:
		var start := center+Vector2(float(sign_value)*size.x*.22,-radius*.36)
		var end := center+Vector2(float(sign_value)*size.x*.055,radius*.23)
		var normal := start.direction_to(end).orthogonal()
		var rail := PackedVector2Array([start-normal*11,end-normal*11,end+normal*11,start+normal*11])
		canvas.draw_colored_polygon(rail,Color(accent,.12))
		rail.append(rail[0])
		canvas.draw_polyline(rail,Color(accent,.3),1.4,true)
		canvas.draw_line(end,end+Vector2(float(sign_value)*19,42),Color(accent,.20),15,true)
		for ring in [.12,.21,.30]:
			var at := start.lerp(end,float(ring))
			canvas.draw_line(at-normal*11,at+normal*11,Color(accent,.34),1.7,true)

static func _shell(canvas: CanvasItem,size: Vector2,accent: Color) -> void:
	var center := size*Vector2(.5,.45)
	var span := Vector2(size.x*.34,size.y*.275)
	var shape := PackedVector2Array([
		center+Vector2(0,-span.y),center+Vector2(span.x,-span.y*.43),
		center+Vector2(span.x*.79,span.y*.49),center+Vector2(0,span.y),
		center+Vector2(-span.x*.79,span.y*.49),center+Vector2(-span.x,-span.y*.43)])
	canvas.draw_colored_polygon(shape,Color(accent,.075))
	for point in shape:
		canvas.draw_line(point,center,Color(accent,.21),1.1,true)
	shape.append(shape[0])
	canvas.draw_polyline(shape,Color(accent,.33),2,true)
	for amount in [.52,.80]:
		var inset := PackedVector2Array()
		for point in shape:inset.append(center.lerp(point,float(amount)))
		canvas.draw_polyline(inset,Color(accent,.21),1.25,true)
	glyph(canvas,Rect2(center-Vector2(32,32),Vector2(64,64)),"shield",Color(accent,.30))
