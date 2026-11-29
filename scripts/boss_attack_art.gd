extends RefCounted
## Textured skill bodies and particles sit inside legible collision previews.

const ATLAS := preload("res://assets/world_lighthouse/boss_attack_fx.png")
const CELL := 128.0
const COLUMNS := {"water":0,"frost":1,"naval":2,"flame":3,"light":4}
const INKS := {
	"water":Color("c8faff"),"frost":Color("b5e7ff"),"naval":Color("ffbf74"),
	"flame":Color("ff984e"),"light":Color("ffe89e"),
}

static func _ink(style: String,alpha: float) -> Color:
	return Color(INKS.get(style,Color.WHITE),clampf(alpha,0.0,1.0))

static func _sprite(canvas: CanvasItem,style: String,row: int,center: Vector2,size: Vector2,turn: float,alpha: float,flip: float=1.0) -> void:
	var source := Rect2(float(COLUMNS.get(style,0))*CELL+1.0,float(row)*CELL+1.0,CELL-2.0,CELL-2.0)
	canvas.draw_set_transform(center,turn,Vector2(1.0,flip))
	canvas.draw_texture_rect_region(ATLAS,Rect2(-size*.5,size),source,Color(1.0,1.0,1.0,clampf(alpha,0.0,1.0)))
	canvas.draw_set_transform(Vector2.ZERO)

## Each boss gathers a different silhouette just before release. Keep hollow safe zones clear.
static func cast_marker(canvas: CanvasItem, center: Vector2, style: String, charge: float, alpha: float, size: float) -> void:
	if not COLUMNS.has(style) or size < 3.0:return
	var radius := size * lerpf(1.0,.48,charge)
	var color := _ink(style,alpha)
	var core := _ink(style,alpha*.48)
	match style:
		"water":
			for i in 3:
				var angle := i*TAU/3 + charge*2.7
				var axis := Vector2.from_angle(angle)
				canvas.draw_arc(center+axis*radius*.34,radius*.61,angle-.8,angle+1.8,12,color,1.4,true)
				canvas.draw_circle(center+axis*radius*.93,1.3+charge,core,true,-1,true)
		"frost":
			for i in 6:
				var axis := Vector2.from_angle(i*TAU/6)
				var joint := center+axis*radius*.46
				canvas.draw_line(center+axis*2,center+axis*radius,color,1.5,true)
				for side in [-1,1]:
					canvas.draw_line(joint,joint+axis.rotated(side*.62)*radius*.30,color,1,true)
		"naval":
			for i in 4:
				var axis := Vector2.from_angle(i*PI*.5+PI*.25)
				var corner := center+axis*radius
				canvas.draw_polyline(PackedVector2Array([corner-axis.rotated(.75)*radius*.55,corner,corner-axis.rotated(-.75)*radius*.55]),color,2,true)
			canvas.draw_circle(center,1.0+charge*1.8,color)
		"flame":
			for i in 4:
				var axis := Vector2.from_angle(i*PI*.5 + charge*1.7)
				var edge := center+axis*radius
				var tongue := PackedVector2Array([edge,center+axis.rotated(.56)*radius*.48,center+axis.orthogonal()*1.8,center+axis.rotated(.12)*radius*.52])
				canvas.draw_colored_polygon(tongue,color)
		"light":
			for i in 4:
				var axis := Vector2.from_angle(i*PI*.5)
				var extent := radius*(1.14 if i%2 else .74)
				var jewel := PackedVector2Array([center+axis*extent,center+axis*extent*.28+axis.orthogonal()*2,center,center+axis*extent*.28-axis.orthogonal()*2])
				canvas.draw_colored_polygon(jewel,color)
			canvas.draw_arc(center,radius*.58,0,TAU,25,core,1.4,true)

static func beam(canvas: CanvasItem,event: Dictionary,style: String,alpha: float) -> void:
	var start: Vector2 = event.from
	var finish: Vector2 = event.to
	var direction := start.direction_to(finish)
	var length := start.distance_to(finish)
	if length<=.1:return
	var width := float(event.width)
	var elapsed := float(event.age)/60.0
	var rolling := style=="water" and event.has("velocity")
	var span := 124.0 if rolling else 210.0
	var count := maxi(1,ceili(length/span))
	var fraction := length/float(count)
	var depth := maxf(46.0,width*4.4) if rolling else maxf(27.0,width*3.0)
	var flow := direction.orthogonal()
	var flip := 1.0
	if rolling:flip=1.0 if flow.dot(event.velocity)>0.0 else -1.0
	for segment in range(count):
		var center := start+direction*(fraction*(float(segment)+.5))
		if rolling:center-=flow*(depth*.14*flip)
		_sprite(canvas,style,0,center,Vector2(fraction+2.0,depth),direction.angle(),alpha,flip)
	if not rolling:
		_beam_particles(canvas,style,start,finish,width,elapsed,alpha)
	if rolling:
		var wake := Vector2(event.velocity).normalized()
		for index in range(count*2):
			var point := start+direction*(length*(float(index)+.33)/float(count*2))
			var drift := fposmod(elapsed*3.2+index*.271,1.0)
			point-=wake*(9.0+drift*44.0)
			var drift_color := _ink("water",alpha*(1.0-drift)*.78)
			canvas.draw_line(point,point-direction*lerpf(3.0,11.0,drift)-wake*4.0,drift_color,1.7,true)
	elif style=="light":
		canvas.draw_line(start,finish,_ink(style,alpha*.82),maxf(2.0,width*.18),true)
		for index in range(3):
			var along := fposmod(elapsed*1.9+float(index)/3.0,1.0)
			_sprite(canvas,"light",1,start.lerp(finish,along),Vector2(32.0,25.0),elapsed*3.0,alpha*.70*sin(along*PI))
		if event.get("crown",false) or event.has("turn_speed"):
			var origin: Vector2 = event.position
			_sprite(canvas,"light",1,origin,Vector2.ONE*105.0,elapsed*2.4,alpha*.88)
			_sprite(canvas,"light",1,origin,Vector2.ONE*60.0,-elapsed*3.1,alpha*.72)

static func _beam_particles(canvas: CanvasItem,style: String,start: Vector2,finish: Vector2,width: float,elapsed: float,alpha: float) -> void:
	var axis := start.direction_to(finish)
	var across := axis.orthogonal()
	for index in range(5):
		var phase := fposmod(elapsed*(1.55 if style=="light" else .92)+index*.237,1.0)
		var point := start.lerp(finish,phase)+across*width*sin(index*2.31+elapsed*8.7)*.62
		var shine := alpha*(.30+.64*sin(phase*PI))
		if style=="frost":
			var shard := PackedVector2Array([point-axis*6.0,point+across*2.2,point+axis*8.0,point-across*2.2])
			canvas.draw_colored_polygon(shard,_ink(style,shine))
		else:
			var spark := axis*(7.0 if style=="light" else 3.5)
			canvas.draw_line(point-spark,point+spark,_ink(style,shine),1.5,true)
			canvas.draw_line(point-across*2.0,point+across*2.0,_ink(style,shine*.68),1.0,true)

static func impact(canvas: CanvasItem,event: Dictionary,style: String,alpha: float) -> void:
	var origin: Vector2 = event.position
	var radius := float(event.width)
	var age := float(event.age)/60.0
	var progress := clampf(float(event.age)/float(event.steps),0.0,1.0)
	var angle := origin.x*.031+origin.y*.015
	var inner := float(event.get("inner_radius",0.0))
	if inner>0.0:
		for index in range(9):
			var rotation := index*TAU/9.0-age*1.45
			var point := origin+Vector2.from_angle(rotation)*(radius+inner)*.5
			_sprite(canvas,style,0,point,Vector2(radius*.52,(radius-inner)*.92),rotation+PI*.5,alpha*.9)
		return
	var scale := radius*2.0*lerpf(.73,1.12,pow(progress,.35))
	_sprite(canvas,style,1,origin,Vector2.ONE*scale,angle+age*.95,alpha)
	if style=="frost":
		for index in range(5):
			var ray := Vector2.from_angle(angle+index*TAU/5.0)
			var center := origin+ray*radius*lerpf(.18,.61,progress)
			_sprite(canvas,"frost",0,center,Vector2(radius*.86,radius*.27),ray.angle(),alpha*(1.0-progress*.38))
	elif style in ["naval","flame"]:
		var flash := maxf(0.0,1.0-age*7.0)
		_sprite(canvas,style,1,origin,Vector2.ONE*radius*.93,-angle,alpha*flash)
	if radius<35.0:return
	for index in range(9):
		var ray := Vector2.from_angle(angle+index*TAU/9.0)
		var distance := radius*lerpf(.16,.88,progress)*(.71+.25*sin(index*5.97))
		var point := origin+ray*distance
		var size := lerpf(4.0,1.5,progress)*(1.0+float(index%3)*.33)
		canvas.draw_polygon(PackedVector2Array([point+ray*size*1.8,point+ray.orthogonal()*size,
			point-ray*size,point-ray.orthogonal()*size*.6]),PackedColorArray([_ink(style,alpha*(1.0-progress*.65))]))

static func deck_flare(canvas: CanvasItem,point: Vector2,width: float,angle: float,phase: float,alpha: float) -> void:
	var pulse := .75+.22*sin(phase)
	_sprite(canvas,"naval",1,point,Vector2(width*1.48,width*1.94)*pulse,angle+sin(phase*.58),alpha)
	var spark := point+Vector2.from_angle(angle)*width*sin(phase)*.35
	_sprite(canvas,"flame",1,spark,Vector2.ONE*width*.71,-phase,alpha*.42)

static func falling(canvas: CanvasItem,origin: Vector2,fall: Vector2,radius: float,style: String,alpha: float,lift: float) -> void:
	var point := origin+fall*lift
	var turn := fall.angle()
	var falloff := 1.0-lift*.45
	_sprite(canvas,style,0,point+fall.normalized()*radius*1.75,Vector2(radius*5.7,radius*2.4),turn,alpha*.85*falloff)
	_sprite(canvas,style,1,point,Vector2.ONE*radius*3.0,turn+lift*2.2,alpha*falloff)
	var gleam := _ink(style,alpha*.83)
	var side := fall.normalized().orthogonal()*radius*.75
	canvas.draw_polygon(PackedVector2Array([point-fall.normalized()*radius*1.25,point+side,point+fall.normalized()*radius*.91,point-side]),
		PackedColorArray([gleam,_ink(style,alpha*.49),gleam,_ink(style,alpha*.29)]))

static func dive(canvas: CanvasItem,event: Dictionary,alpha: float) -> void:
	var origin: Vector2 = event.position
	var direction := Vector2(event.from).direction_to(event.to)
	var side := direction.orthogonal()
	var elapsed := float(event.age)/60.0
	var style := str(event.get("style","flame"))
	if direction.is_zero_approx():
		_sprite(canvas,style,1,origin,Vector2(100,100),elapsed*3.0,alpha)
		return
	_sprite(canvas,style,0,origin-direction*49.0,Vector2(131.0,34.0),direction.angle(),alpha)
	for sign in [-1.0,1.0]:
		var wing := side*float(sign)
		_sprite(canvas,style,0,origin-direction*35.0+wing*25.0,Vector2(97.0,32.0),
			direction.angle()+float(sign)*sin(.38+elapsed*10.0)*.46,alpha)
		_sprite(canvas,style,1,origin-direction*15.0+wing*26.0,Vector2(80.0,45.0),direction.angle()-float(sign)*.54,alpha*.64)

static func catastrophe(canvas: CanvasItem,event: Dictionary,center: Vector2,radius: float,progress: float,live: bool) -> void:
	var style: String = event.style
	var shelter: Vector2 = event.position
	var axis := center.direction_to(shelter)
	if axis.is_zero_approx():axis=Vector2.from_angle(event.heading)
	if style=="water":
		var side := axis.orthogonal()
		var path := center-axis*(radius*.39)
		var point := path+side*lerpf(-radius*.88,radius*.70,(1.0+progress)*.5 if live else progress*.5)
		_ship(canvas,point,side.angle(),lerpf(.96,.16,progress) if live else lerpf(.21,.73,progress))
		return
	for index in range(10):
		var heading: float = float(event.heading)+TAU*float(index)/10.0
		var point := center+Vector2.from_angle(heading)*radius*(.64 if index%2==0 else .80)
		if point.distance_to(shelter)<float(event.width)+32.0:continue
		var fade := 1.0-progress if live else .40+progress*.43
		match style:
			"light":
				if live:_sprite(canvas,style,1,point,Vector2.ONE*(102.0+progress*135.0),heading,fade*.68)
				_holy_sword(canvas,point+Vector2(-20,-144)*(1.0-progress) if not live else point,heading*.10-.36,fade)
			"frost":
				var surge := (1.0-progress)*.8+.2 if live else .46+progress*.54
				_sprite(canvas,style,0,point,Vector2(124.0,53.0)*surge,heading,fade)
				_sprite(canvas,style,0,point+Vector2(-9,-26),Vector2(105.0,44.0)*surge,heading-.8,fade*.73)
				if live:_sprite(canvas,style,1,point,Vector2.ONE*(108.0+progress*105.0),heading+progress,fade*.77)
			"naval":
				if live:
					deck_flare(canvas,point,48.0,heading,progress*17.0,fade)
				else:
					falling(canvas,point,Vector2(-41,-95),24.0,style,fade,1.0-progress)
			"flame":
				var direction := Vector2.from_angle(heading)
				var span := 72.0+progress*104.0
				_sprite(canvas,style,0,point+direction*24.0,Vector2(span,46.0),heading,fade)
				canvas.draw_arc(point,32.0+progress*9.0,heading-.8,heading+2.8,22,_ink(style,fade*.78),2.5,true)
				if live:_sprite(canvas,style,1,point,Vector2.ONE*142.0,heading,fade*.64)

static func _ship(canvas: CanvasItem,point: Vector2,heading: float,alpha: float) -> void:
	for side in [-1.0,1.0]:
		_sprite(canvas,"water",0,point+Vector2(-53.0,side*42.0).rotated(heading),Vector2(320.0,76.0),heading-side*.14,alpha*.8)
	canvas.draw_set_transform(point,heading)
	var hull := PackedVector2Array([Vector2(-141,-24),Vector2(-104,-42),Vector2(79,-39),Vector2(150,0),Vector2(79,39),Vector2(-104,42),Vector2(-141,24)])
	canvas.draw_colored_polygon(hull,Color("122737",alpha))
	var deck := PackedVector2Array([Vector2(-126,-19),Vector2(-99,-32),Vector2(74,-30),Vector2(130,0),Vector2(74,30),Vector2(-99,32),Vector2(-126,19)])
	canvas.draw_colored_polygon(deck,Color("49616b",alpha))
	for x in range(-118,91,16):
		var edge := 27.0 if x<66 else 20.0
		canvas.draw_line(Vector2(x,-edge),Vector2(x,edge),Color("192933",alpha*.48),1.4)
	hull.append(hull[0])
	canvas.draw_polyline(hull,Color("a4d7df",alpha*.66),2.8,true)
	canvas.draw_rect(Rect2(-55,-21,66,47),Color("182a33",alpha))
	canvas.draw_rect(Rect2(-54,-25,64,40),Color("668490",alpha))
	canvas.draw_rect(Rect2(-52,-18,58,30),Color("3d535e",alpha))
	for y in range(-16,12,8):
		canvas.draw_line(Vector2(-22,y),Vector2(3,y),Color("b2e3e9",alpha*.81),2.1,true)
	for position in [-72.0,28.0,61.0]:
		canvas.draw_circle(Vector2(position,3),14.0,Color("182b35",alpha))
		canvas.draw_circle(Vector2(position,0),12.0,Color("566c78",alpha))
		canvas.draw_line(Vector2(position,2),Vector2(position+39.0,2),Color("1d313e",alpha),7.0,true)
		canvas.draw_line(Vector2(position,0),Vector2(position+39.0,0),Color("91a7ad",alpha),3.0,true)
	for x in range(-96,84,20):
		for y in [-35.0,35.0]:
			canvas.draw_circle(Vector2(x,y),2.1,Color("ffdf9c",alpha))
	canvas.draw_set_transform(Vector2.ZERO)

static func _holy_sword(canvas: CanvasItem,point: Vector2,heading: float,alpha: float) -> void:
	_sprite(canvas,"light",0,point-Vector2(0,47),Vector2(137.0,45.0),heading+PI*.5,alpha*.76)
	canvas.draw_set_transform(point,heading)
	var blade := PackedVector2Array([Vector2(-10,-61),Vector2(10,-61),Vector2(7,-17),Vector2(0,11),Vector2(-7,-17)])
	canvas.draw_colored_polygon(blade,Color("fff1b9",alpha))
	canvas.draw_line(Vector2.ZERO,Vector2(0,-60),Color("fffaf0",alpha),2.6,true)
	canvas.draw_polyline(PackedVector2Array([Vector2(-23,-72),Vector2(0,-64),Vector2(23,-72)]),Color("dca357",alpha),5,true)
	canvas.draw_line(Vector2(0,-64),Vector2(0,-87),Color("ba8d45",alpha),7,true)
	canvas.draw_circle(Vector2(0,-87),5.0,Color("ffe6a0",alpha))
	canvas.draw_set_transform(Vector2.ZERO)

static func bolt(canvas: CanvasItem,style: String,point: Vector2,velocity: Vector2,radius: float) -> void:
	var along := velocity.normalized()
	_sprite(canvas,style,0,point-along*radius*.9,Vector2(radius*5.7,radius*3.3),along.angle(),.93)
	var across := along.orthogonal()
	if style in ["light","frost"]:
		var tip := PackedVector2Array([point+along*radius,point+across*radius*.55,point-along*radius,point-across*radius*.55])
		canvas.draw_colored_polygon(tip,_ink(style,.96))
		canvas.draw_line(point-along*radius,point+along*radius*.86,_ink(style,.72).lightened(.45),1.0,true)
	else:
		canvas.draw_circle(point,radius*.53,_ink(style,.93))
		canvas.draw_line(point-along*radius*.8,point-along*radius*1.96,_ink(style,.52),maxf(1.0,radius*.26),true)

static func mobile_wake(canvas: CanvasItem,event: Dictionary,style: String,alpha: float) -> void:
	var origin: Vector2 = event.position
	var velocity: Vector2 = event.get("velocity",Vector2.ZERO)
	var age := float(event.age)/60.0
	if velocity.length_squared()>1.0:
		var direction := velocity.normalized()
		var length := float(event.width)*4.0+18.0
		_sprite(canvas,style,0,origin-direction*length*.53,Vector2(length,23.0+sin(age*21.0)*4.0),
			direction.angle(),alpha*.84)
	else:
		var reach := float(event.width)*3.4
		_sprite(canvas,style,1,origin,Vector2.ONE*reach,age*2.1,alpha*.54)

static func spin_preview(canvas: CanvasItem,event: Dictionary,alpha: float) -> void:
	var origin: Vector2 = event.position
	var start := float(event.angle)
	var spin := float(event.spin)
	var end := start+spin*float(event.steps)/60.0
	var tint := _ink(str(event.get("style","light")),alpha*.91)
	canvas.draw_arc(origin,53.0,minf(start,end),maxf(start,end),18,tint,2.1,true)
	var radial := Vector2.from_angle(end)
	var tangent := radial.orthogonal()*signf(spin)
	var tip := origin+radial*53.0
	canvas.draw_colored_polygon(PackedVector2Array([tip+tangent*5.5,tip-tangent*4.0+radial*4.0,
		tip-tangent*4.0-radial*4.0]),tint)
