extends RefCounted

const Figure = preload("res://scripts/field_infected_figure.gd")
const RULES = preload("res://scripts/depth_infected.gd")
const FIGURES := {"depth_flame":0,"depth_frost":1,"depth_wolf":2,"depth_pumpkin":3,"depth_blink":4,
	"depth_yeti":5,"depth_bomber":6,"depth_vampire":7,"depth_binder":8,"depth_mirror":9,RULES.MAGIC:10}
const ACCENTS := {"depth_flame":Color("ffac68"),"depth_frost":Color("c3e5ed"),"depth_wolf":Color("e8c584"),
	"depth_pumpkin":Color("f6a44d"),"depth_blink":Color("c39adb"),"depth_yeti":Color("d0e9ea"),
	"depth_bomber":Color("edaa6d"),"depth_vampire":Color("d87a89"),"depth_binder":Color("c6bb93"),"depth_mirror":Color("ace1ce"),
	RULES.MAGIC:Color("96ccaa")}

static func region(kind:String)->Rect2:
	return Figure.region(kind)

static func paint_portrait(canvas:CanvasItem,area:Rect2,kind:String,tint:Color=Color.WHITE)->void:
	Figure.portrait(canvas,area,kind,tint)

static func paint_magic_aura(canvas:CanvasItem,center:Vector2,clock:float,radius:float=RULES.MAGIC_RADIUS)->void:
	var tint:Color=ACCENTS[RULES.MAGIC]
	canvas.draw_arc(center,radius,0,TAU,70,Color(tint,.19),1.0,true)
	for index in 3:
		var progress:=fposmod(clock*.70+index/3.0,1.0)
		var wave_radius:=lerpf(24.0,radius,progress)
		var alpha:float=sin(PI*progress)*.18
		for section in 4:
			var start:=section*PI*.5+clock*.25+index*.72
			canvas.draw_arc(center,wave_radius,start,start+.78,14,Color(tint,alpha),1.6,true)

static func _shard(canvas:CanvasItem,tip:Vector2,axis:Vector2,length:float,width:float,tint:Color)->void:
	var side:=axis.orthogonal()*width
	var shoulder:=tip-axis*length*.57
	var bottom:=tip-axis*length
	canvas.draw_colored_polygon(PackedVector2Array([tip,shoulder+side,bottom,shoulder-side]),tint.darkened(.33))
	canvas.draw_colored_polygon(PackedVector2Array([tip,shoulder+side,bottom]),tint)
	canvas.draw_line(tip,bottom,tint.lightened(.26),1.0,true)

static func paint(canvas:Node2D,entity:Dictionary,clock:float)->void:
	var kind:String=entity.kind
	var pos:Vector2=entity.pos
	var heading:Vector2=entity.get("facing",Vector2.DOWN)
	var casting:=float(entity.get("windup",0))>0.0
	var moving:=float(entity.get("gait_weight",0))>.02
	var step:=sin(float(entity.get("gait_phase",0)))
	var scale:=1.28 if kind=="depth_yeti" else 1.13 if kind=="depth_pumpkin" else 1.0
	var mirror:=-1.0 if heading.x<-.05 else 1.0
	var breath:=sin(clock*2.4+float(hash(entity.get("id",kind))%37)*.16)
	var bounce:=absf(step)*.8 if moving and not casting else 0.0
	var rect:=Rect2(-28,-49,56,60)
	var accent:Color=ACCENTS[kind]
	canvas.draw_set_transform(pos,0,Vector2(scale,scale*.35))
	canvas.draw_circle(Vector2(0,4),15,Color("122023",.38),true,-1,true)
	if kind=="depth_blink" and (casting or moving):
		var trail:=heading*maxf(2.0,7.0 if casting else 3.0)
		for index in [2,1]:
			canvas.draw_set_transform(pos-trail*index,0,Vector2(mirror*scale,scale))
			Figure.portrait(canvas,rect,kind,Color("a77ab7",.24/float(index)))
	canvas.draw_set_transform(pos-Vector2(0,bounce),0,Vector2(mirror*scale,scale*(1+breath*.011)))
	Figure.pose(canvas,rect,entity,clock)
	match kind:
		"depth_flame":
			var nozzle:=Vector2(18,-23)
			var flicker:=.5+.5*sin(clock*15)
			canvas.draw_circle(nozzle,2.4+flicker*1.8,Color(accent,.20),true,-1,true)
			canvas.draw_line(nozzle,nozzle+Vector2(2+flicker*3,-1),accent.lightened(.25),1.3,true)
		"depth_frost","depth_mirror":
			for index in 3:
				var phase:=clock*(1.4 if kind=="depth_mirror" else .56)+index*TAU/3
				var center:=Vector2(cos(phase)*(24 if casting else 19),-28+sin(phase)*12)
				_shard(canvas,center,Vector2.from_angle(-PI*.52+sin(phase)*.4),9 if casting else 5,2,accent)
		"depth_pumpkin":
			canvas.draw_circle(Vector2(-4,-31),1.4,Color(accent.lightened(.34),.6+breath*.3))
			canvas.draw_circle(Vector2(5,-31),1.4,Color(accent.lightened(.34),.6+breath*.3))
		"depth_bomber":
			var wick:=Vector2(18,-33)
			for index in 3:
				var phase:=clock*10+index*TAU/3
				canvas.draw_line(wick+Vector2.from_angle(phase)*2,wick+Vector2.from_angle(phase)*(4+absf(step)*2),accent,1.2,true)
		"depth_vampire":
			if casting:
				for index in 4:
					var phase:=clock*4.2+index*PI*.5
					_shard(canvas,Vector2(cos(phase)*18,-15+sin(phase)*12),Vector2.UP,6,1.6,accent)
	canvas.draw_set_transform(Vector2.ZERO)
	if kind==RULES.MAGIC and float(entity.get("alert",0))>0:paint_magic_aura(canvas,pos,clock)
	if kind=="depth_mirror" and float(entity.get("mirror_guard",0))>0:
		var forward:=heading.normalized()
		if forward.is_zero_approx():forward=Vector2.RIGHT
		var center:=pos-Vector2(0,9)
		var points:=PackedVector2Array()
		for index in 6:points.append(center+forward.rotated(lerpf(-1.13,1.13,index/5.0))*28)
		canvas.draw_colored_polygon(points,Color(accent,.22))
		canvas.draw_polyline(points,Color(accent,.9),2.2,true)
		for index in range(1,5):canvas.draw_line(points[index],center+forward*18,Color(accent,.52),1,true)

static func paint_charge(canvas:Node2D,entity:Dictionary)->void:
	var kind:String=entity.kind
	var point:Vector2=entity.pos
	var heading:Vector2=entity.get("shot_dir",Vector2.RIGHT)
	var target:Vector2=entity.get("aim_point",point)
	var reach:float=RULES.ATTRIBUTES[kind][0]
	var tint:Color=ACCENTS[kind]
	match kind:
		RULES.MAGIC:
			pass
		"depth_flame","depth_frost","depth_mirror":
			var half:=.18 if kind=="depth_frost" else .34
			canvas.draw_arc(point,reach,heading.angle()-half,heading.angle()+half,16,Color(tint,.52),1.5,true)
			for sign_value in [-1,1]:
				canvas.draw_line(point,point+heading.rotated(half*sign_value)*reach,Color(tint,.41),1.5,true)
		"depth_blink","depth_binder","depth_bomber":
			canvas.draw_arc(target,18,0,TAU,22,Color(tint,.8),2,true)
			for i in 4:
				var axis:=Vector2.from_angle(i*PI*.5)
				canvas.draw_line(target+axis*16,target+axis*24,tint,2,true)
		"depth_pumpkin":
			canvas.draw_arc(point,77,0,TAU,36,Color(tint,.55),1.5,true)
		_:
			canvas.draw_line(point+heading*16,point+heading*reach,Color(tint,.48),1.5,true)

static func projectile(canvas:Node2D,shot:Dictionary,clock:float)->void:
	var kind:String=shot.kind
	var point:Vector2=shot.pos
	var axis:Vector2=shot.velocity.normalized()
	var radius:float=shot.radius
	var tint:Color=shot.color
	if kind=="depth_snowball":
		var turn:=clock*7.0+point.x*.016
		canvas.draw_circle(point,radius,Color("526f81"),true,-1,true)
		canvas.draw_circle(point-Vector2(radius*.075,radius*.095),radius*.91,Color("a3bbc4"),true,-1,true)
		canvas.draw_arc(point,radius*.84,PI*1.06,PI*1.80,14,Color("e1ede6"),maxf(1,radius*.13),true)
		for index in 5:
			var at:=point+Vector2.from_angle(turn+index*TAU/5)*radius*.52
			canvas.draw_arc(at,radius*.21,turn+index,turn+index+1.5,5,Color("718d9d"),maxf(1,radius*.095),true)
		return
	match kind:
		"depth_ember":
			var flame:=PackedVector2Array([point+axis*4,point-axis*3+axis.orthogonal()*6,point-axis*25,point-axis*13-axis.orthogonal()*2,point-axis*17-axis.orthogonal()*5,point-axis*4-axis.orthogonal()*4])
			canvas.draw_colored_polygon(flame,Color("e67d47",.93))
			canvas.draw_line(point-axis*11,point,Color("ffe0a1"),3.4,true)
		"depth_ice","depth_shard":
			canvas.draw_line(point-axis*23,point-axis*4,Color(tint,.36),4,true)
			_shard(canvas,point+axis*6,axis,18,5,tint)
		"depth_blood":
			for i in range(3):
				var u:=i/3.0
				canvas.draw_circle(point-axis*(4+i*5)+axis.orthogonal()*sin(clock*12+i)*2,5.5-u*4,Color(tint,.92-u*.55),true,-1,true)
			_shard(canvas,point+axis*5,axis,10,4,Color("ffd2c8"))

static func blast_warning(canvas:Node2D,shot:Dictionary,clock:float)->void:
	var style:String=shot.style
	var point:Vector2=shot.pos
	var radius:float=shot.radius
	var progress:=clampf(1.0-float(shot.life)/maxf(.001,float(shot.max)),0,1)
	var tint:Color=shot.color
	canvas.draw_circle(point,radius,Color(tint,.075+.1*progress),true,-1,true)
	canvas.draw_arc(point,radius,0,TAU,32,Color(tint,.88),1.6,true)
	match style:
		"depth_bind":
			for chain in 6:
				var axis:=Vector2.from_angle(chain*TAU/6)
				for link in 4:
					var p:=point+axis*(radius-5-link*(2.0+progress*4.0))
					canvas.draw_arc(p,3,axis.angle(),axis.angle()+TAU,6,tint,1.5,true)
		"depth_snowburst":
			for i in 9:
				var axis:=Vector2.from_angle(i*TAU/9+.2)
				_shard(canvas,point+axis*(8+progress*(radius-11)),axis,5+progress*8,2.8,tint)
		"depth_bomb":
			var p:=point-Vector2(0,22*(1-progress))
			canvas.draw_circle(p,9,Color("272b2e"),true,-1,true)
			canvas.draw_arc(p,7,PI,PI*1.75,7,Color("9e9989"),2,true)
			canvas.draw_line(p+Vector2(3,-7),p+Vector2(6,-12),Color("d4ba86"),2,true)
			canvas.draw_circle(p+Vector2(6,-12),2+absf(sin(clock*18)),Color("ffb059"),true,-1,true)
		"depth_pumpkin","depth_blink":
			var count:=8 if style=="depth_pumpkin" else 4
			for i in count:
				var axis:=Vector2.from_angle(i*TAU/count+.15)
				var end:=point+axis*(radius-5)
				if style=="depth_pumpkin":
					var stem:=point+axis*radius*(1.0-.82*progress)
					canvas.draw_polyline(PackedVector2Array([end,end.lerp(stem,.55)+axis.orthogonal()*4,stem]),Color("adb575"),2.0,true)
				else:
					_shard(canvas,end-axis*radius*progress*.55,-axis,10,3,tint)

static func snowburst(canvas:CanvasItem,point:Vector2,fade:float)->void:
	for index in 12:
		var axis:=Vector2.from_angle(index*TAU/12+sin(index)*.16)
		var distance:=8+(1-fade)*(26+index%4*8)
		var tip:=point+axis*distance
		_shard(canvas,tip,axis,4+fade*7,fade*2+.4,Color(Color("cddee5"),fade))

static func impact(canvas:CanvasItem,kind:String,point:Vector2,tint:Color,fade:float)->void:
	if kind=="depth_snowburst":
		snowburst(canvas,point,fade)
		return
	var age:=1.0-fade
	match kind:
		"depth_bomb":
			for index in 8:
				var axis:=Vector2.from_angle(index*TAU/8+.14)
				var center:=point+axis*(5+age*34)
				canvas.draw_circle(center,2+fade*(5+index%3),Color(Color("655b51"),fade*.7),true,-1,true)
				canvas.draw_line(center,center+axis*7,Color(tint,fade),1.8,true)
			canvas.draw_arc(point,6+34*age,0,TAU,28,Color(tint,fade),2.4,true)
		"depth_blink":
			for index in 6:
				var axis:=Vector2.from_angle(index*TAU/6+.25)
				var tip:=point+axis*(6+age*36)
				_shard(canvas,tip,axis,5+fade*14,2.3,Color(tint,fade))
		"depth_bind","depth_pumpkin":
			for index in 6:
				var axis:=Vector2.from_angle(index*TAU/6+.15)
				if kind=="depth_bind":
					for link in 4:
						var center:=point+axis*(3+link*(2+age*1.6))+axis.orthogonal()*sin(link)*2
						canvas.draw_arc(center,2.2+age,0,TAU,7,Color(tint,fade),1.4,true)
				else:
					var tip:=point+axis*(12+48*age)
					_shard(canvas,tip,axis,4+9*fade,3,Color(Color("b9af68"),fade))
