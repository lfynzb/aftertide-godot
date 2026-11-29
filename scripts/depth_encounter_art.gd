extends RefCounted

const Encounter=preload("res://scripts/depth_encounters.gd")

static func paint(canvas:CanvasItem,entity:Dictionary,clock:float) -> void:
	var kind:String=entity.kind
	var index:int=Encounter.FIGURES[kind]
	var pos:Vector2=entity.pos
	var preview:bool=entity.get("archive_preview",false)
	if preview and kind==Encounter.MASTER:
		_sprite(canvas,Encounter.FIGURES[Encounter.BEAR],pos+Vector2(20,2),53,false)
		pos+=Vector2(-14,0)
	var size:float=[65,64,77,68,78,61][index]
	var facing:Vector2=entity.get("facing",Vector2.DOWN)
	var poised:float=float(entity.get("windup",0))
	canvas.draw_set_transform(pos,0,Vector2(1,.35))
	canvas.draw_circle(Vector2.ZERO,size*.20,Color("101819",.46))
	canvas.draw_set_transform(Vector2.ZERO)
	var bob:=sin(clock*2.5+index)*.55
	if kind==Encounter.BEAR:
		_bear(canvas,index,entity,pos,facing,size,bob,poised,clock)
		return
	var side := -1.0 if facing.x < -.1 else 1.0
	var cast := smoothstep(0.0,.35,poised)
	var breath := sin(clock*2.7 + index)
	var base_pose := pos+Vector2(0,bob)
	var stretch := Vector2(1+cast*.035,1-cast*.04)
	if kind==Encounter.MEDIC or kind==Encounter.MASTER:
		base_pose.y -= cast*4.0
		stretch.y += cast*.10
	elif kind==Encounter.BLINDER:
		base_pose.x -= side*cast*3.0
	elif kind==Encounter.CORE:
		stretch += Vector2.ONE*(.018+.014*breath)
	_sprite(canvas,index,base_pose,size,side<0,stretch,entity,clock)
	var hand := pos+Vector2(side*15,-size*.48)
	match kind:
		Encounter.GUARD:
			var center:=base_pose+Vector2(side*11.2,-25.8)
			var trace:=PackedVector2Array()
			for i in 11:
				var angle:=clock*.7+i*.15
				trace.append(center+Vector2(side*(cos(angle)*4.1+sin(angle)*1.15),sin(angle)*10.8))
			canvas.draw_polyline(trace,Color("93eced",.74),1.1,true)
		Encounter.MASTER:
			if poised <= 0:return
			for thread in 3:
				var root := hand + Vector2((thread-1)*4,-8)
				var tip := root + Vector2(side*(8+thread*6),21+4*sin(clock*5+thread))
				var control := root.lerp(tip,.48) + Vector2(-side*3,2)
				canvas.draw_polyline(PackedVector2Array([root,control,tip]),Color("efd9a5",.48+.22*cast),1.2,true)
		Encounter.MEDIC:
			if poised <= 0:return
			for petal in 5:
				var axis:=Vector2.from_angle(clock*.8+petal*TAU/5)
				var key:=hand+axis*(4+cast*5)
				canvas.draw_colored_polygon(PackedVector2Array([hand,key+axis.orthogonal()*1.9,key+axis*3,key-axis.orthogonal()*1.9]),Color("d1e9a8",.83))
		Encounter.BLINDER:
			if poised <= 0:return
			for bubble in 4:
				var age:=fposmod(clock*1.65+bubble*.25,1)
				var drop:=hand+Vector2(sin(age*5+bubble)*4,-age*15)
				canvas.draw_circle(drop,1+2*age,Color("9bcc89",(1-age)*.86),true,-1,true)
		Encounter.CORE:
			for mote in 3:
				var age:=fposmod(clock*.94+mote/3.0,1)
				var axis:=Vector2.from_angle(clock*.55+age*1.9+mote*TAU/3)
				var point:=pos+Vector2(0,-26)+axis*(16-age*9)
				canvas.draw_line(point,point+axis.orthogonal()*3,Color("d5b8d9",sin(PI*age)*.59),1.5,true)

static func _bear(canvas:CanvasItem,index:int,entity:Dictionary,pos:Vector2,facing:Vector2,size:float,bob:float,windup:float,clock:float) -> void:
	var launch:=clampf(windup/Encounter.BEAR_WINDUP,0.0,1.0)
	var sweep:=clampf(float(entity.get("bear_swing",0.0))/Encounter.BEAR_SWING_TIME,0.0,1.0)
	var crouch:=sin(PI*.62*(1.0-launch)) if launch>0.0 else 0.0
	var pose:=pos+Vector2(0.0,bob+5.0*crouch)-facing*7.0*crouch+facing*17.0*sweep
	_sprite(canvas,index,pose,size,facing.x<-.1,Vector2(1.0+.08*sweep,1.0-.13*crouch+.11*sweep),entity,clock)
	var angle:=facing.angle()
	if launch>0.0:
		var reach:=Encounter.BEAR_ATTACK_RANGE
		var edge:=Encounter.BEAR_ATTACK_HALF_ANGLE
		var warning:=Color("eeb982",.28+.4*(1.0-launch))
		canvas.draw_arc(pos,reach,angle-edge,angle+edge,26,warning,2.0,true)
		for side:float in [-edge,edge]:
			canvas.draw_line(pos+facing.rotated(side)*21.0,pos+facing.rotated(side)*reach,warning,1.15,true)
	elif sweep>0.0:
		for claw:int in 3:
			var trace_radius:=Encounter.BEAR_ATTACK_RANGE-float(claw)*8.0
			var trail_angle:=angle+lerpf(.52,-.55,sweep)+float(claw)*.11
			canvas.draw_arc(pos,trace_radius,trail_angle-.75,trail_angle+.48,20,Color("b95e49",.68*sweep),7.0,true)
			canvas.draw_arc(pos,trace_radius,trail_angle-.62,trail_angle+.48,20,Color("ffddae",sweep),2.0,true)

static func _sprite(canvas:CanvasItem,index:int,pos:Vector2,size:float,flipped:bool,stretch:Vector2=Vector2.ONE,entity:Dictionary={},clock:float=0.0) -> void:
	canvas.draw_set_transform(pos,0,Vector2(-stretch.x if flipped else stretch.x,stretch.y))
	var cell:=Vector2((index%3)*256,floori(index/3.0)*256)
	var area:=Rect2(-size*.5,-size*.87,size,size)
	var source:=Rect2(cell,Vector2(256,256))
	if float(entity.get("gait_weight",0))>.001:
		preload("res://scripts/field_infected_figure.gd").pose_region(canvas,Encounter.ATLAS,source,area,entity,clock,flipped)
	else:
		canvas.draw_texture_rect_region(Encounter.ATLAS,area,source)
	canvas.draw_set_transform(Vector2.ZERO)

static func field(canvas:CanvasItem,shot:Dictionary,clock:float) -> void:
	var center:Vector2=shot.pos
	if shot.kind==Encounter.TOXIN:
		var dir:Vector2=shot.velocity.normalized()
		for i in range(5,0,-1):
			var drift:=dir.orthogonal()*sin(clock*9+i*.7)*i*.75
			canvas.draw_circle(center-dir*i*4+drift,6-i*.55,Color("7bc5ab",.52-i*.06))
		canvas.draw_circle(center,6.7,Color("346f59"))
		canvas.draw_circle(center-Vector2(1.5,1.5),3.8,Color("c1eac7"))
		return
	if shot.kind==Encounter.FIELD:
		var pulse:=1.0-clampf(float(shot.get("pulse",1)),0,1)
		canvas.draw_circle(center,Encounter.FIELD_RADIUS,Color("729e72",.10))
		canvas.draw_arc(center,Encounter.FIELD_RADIUS,0,TAU,76,Color("b7d189",.47),1.7,true)
		canvas.draw_arc(center,lerpf(15,Encounter.FIELD_RADIUS,pulse),0,TAU,64,Color("c3ed9c",.36*(1-pulse)),2.4,true)
		for i in 9:
			var angle:=i*TAU/9+clock*.09
			var at:=center+Vector2.from_angle(angle)*(99+sin(i*3.6)*20)
			for k in 3:
				var petal:=Vector2.from_angle(k*TAU/3-clock*.7)
				canvas.draw_line(at+petal,at+petal*5,Color("cce1a6",.70),2.5,true)
		return
	var progress:=clampf(1.0-float(shot.life)/2,0,1)
	canvas.draw_circle(center,Encounter.PULL_RADIUS,Color("2e2038",.11))
	canvas.draw_arc(center,Encounter.PULL_RADIUS,0,TAU,85,Color("a394af",.31),1.6,true)
	canvas.draw_circle(center,Encounter.BLAST_RADIUS,Color("47374e",.12+.24*progress))
	canvas.draw_arc(center,Encounter.BLAST_RADIUS,0,TAU,74,Color("e3b8dc",.52+.43*progress),2.1,true)
	for i in 6:
		var path:=PackedVector2Array()
		for j in 28:
			var part:=j/27.0
			var angle:=i*TAU/6+clock*1.8+part*2.05
			path.append(center+Vector2.from_angle(angle)*lerpf(12,Encounter.PULL_RADIUS-11,part))
		canvas.draw_polyline(path,Color("ad97bc",.27+.21*progress),2,true)
	canvas.draw_circle(center,9+progress*11,Color("181623",.79))
	canvas.draw_arc(center,12+progress*11,0,TAU,32,Color("e1c4ef",.69),2,true)
