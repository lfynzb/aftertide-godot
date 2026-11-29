extends RefCounted
## Painted skill motifs follow the same geometry and timing as their combat effects.

const Barrage := preload("res://scripts/salvage_barrage.gd")
const Art := preload("res://scripts/salvage_survival_ui_art.gd")
const INK := Color("223341")
const PAPER := Color("fff4cd")
const PROJECTILES := {"drake_spark":"drake_hearth", "drake_comet":"drake_comet", "soul":"wisp_ember",
	"ember":"wisp_ember", "echo":"wisp_echo", "octopus_ink":"octopus_net", "octopus_bubble":"octopus_bubble", "octopus_spray":"octopus_current"}

static func _stamp(c:CanvasItem, glyph:String, at:Vector2, width:float, angle:float=0.0, alpha:float=1.0, ratio:float=1.0) -> void:
	var size := Vector2(width, width * ratio)
	c.draw_set_transform(at, angle)
	c.draw_texture_rect(Art.glyph(glyph), Rect2(-size * .5, size), false, Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)

static func _star(c:CanvasItem, at:Vector2, radius:float, tint:Color, angle:float=0.0) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var ray := Vector2.from_angle(angle + i * PI * .25)
		points.append(at + ray * (radius if i % 2 == 0 else radius * .27))
	c.draw_colored_polygon(points, tint)

static func _ribbon(c:CanvasItem, spine:PackedVector2Array, width:float, tint:Color) -> void:
	if spine.size() < 2: return
	var rim := PackedVector2Array()
	var back := PackedVector2Array()
	for i in spine.size():
		var u := float(i)/float(spine.size()-1)
		var ray := spine[maxi(0,i-1)].direction_to(spine[mini(i+1,spine.size()-1)])
		var n := ray.orthogonal() * width * (.08 + .92 * sin(PI * u))
		rim.append(spine[i]+n)
		back.append(spine[i]-n)
	back.reverse()
	rim.append_array(back)
	c.draw_colored_polygon(rim, tint)
	c.draw_polyline(spine, Color(tint.lightened(.65), tint.a), maxf(1.1,width*.27), true)

static func _crest(c:CanvasItem, at:Vector2, radius:float, start:float, span:float, width:float, color:Color) -> void:
	var points:=PackedVector2Array()
	for i in 19: points.append(at + Vector2.from_angle(start + span * i / 18.0) * radius)
	_ribbon(c,points,width,color)

static func projectile(c:CanvasItem, shot:Dictionary, clock:float) -> bool:
	if shot.hostile: return false
	var family: String = shot.get("family", PROJECTILES.get(shot.kind, ""))
	if not Barrage.SALVOS.has(family): return false
	if float(shot.get("wait",0.0)) > 0.0: return true
	var at:Vector2=shot.pos
	var dir:Vector2=shot.dir
	var r:=float(shot.radius)
	var tint:Color=shot.get("color",Color("b6e8ff"))
	var inks:= {"corgi":Color("ffd98f"),"wisp":Color("aae9f8"),"drake":Color("ffad62"),"octopus":Color("c7aeff")}
	if not shot.has("color"): tint = inks.get(family.get_slice("_",0), tint)
	var tail:=PackedVector2Array()
	for i in 6:
		var u:=float(i)/5.0
		tail.append(at-dir*r*(.32+4.0*u)+dir.orthogonal()*sin(clock*11.0+u*4.1+at.x*.014)*r*u*.65)
	_ribbon(c,tail,r*.63,Color(tint,.52))
	c.draw_circle(at,r*1.57, Color(tint,.13),true,-1.0,true)
	if family in ["corgi_bark","wisp_echo"]:
		_crest(c,at-dir*r*.8,r*1.2,dir.angle()-1.2,2.4,2.8,tint)
		_crest(c,at-dir*r*1.55,r*.91,dir.angle()-1.05,2.1,1.9,PAPER)
	elif family=="wisp_chain":
		_stamp(c,family,at,r*3.7,dir.angle()+.6)
	elif family=="corgi_dash":
		_stamp(c,family,at,r*4.4,dir.angle()+.78)
	elif family in ["drake_meteor","drake_comet"]:
		_stamp(c,family,at,r*4.3,dir.angle()+2.35 if family=="drake_meteor" else dir.angle()+.76)
	else:
		_stamp(c,family,at,r*3.75,sin(clock*6.2+at.x*.015)*.20)
	return true

static func _cast_flash(c: CanvasItem, family: String, at: Vector2, direction: Vector2, radius: float, tint: Color, t: float) -> void:
	var center := at + direction * (17.0 + t * 19.0)
	var side := direction.orthogonal()
	var size := radius * (0.34 + 0.66 * sin(PI * t))
	match family:
		"wisp_ember":
			for i in 3:
				var orbit := Vector2.from_angle(i * TAU / 3.0 + t * 2.4)
				_stamp(c, family, center + orbit * size * .70, 11.0 + size * .23, orbit.angle() * .22, tint.a)
			_star(c, center, size * .52, Color(PAPER, tint.a))
		"drake_comet":
			for sign_value: float in [-1.0, 1.0]:
				var wing := PackedVector2Array([center, center - direction * size * .86 + side * sign_value * size * .64,
					center + side * sign_value * size * .36, center + direction * size * .42])
				c.draw_colored_polygon(wing, tint)
			_star(c, center, size * .74, Color(PAPER, tint.a), direction.angle())
		"octopus_bubble":
			for i in 5:
				var unit := Vector2.from_angle(i * TAU / 5.0 + t * .52)
				var bead := center + unit * size * .73
				var r := size * (.13 + .04 * (i % 3))
				c.draw_circle(bead, r, Color(tint, tint.a * .67), true, -1.0, true)
				c.draw_arc(bead, r, -PI * .85, -PI * .35, 6, Color(PAPER, tint.a), 1.4, true)

static func _cloud(c:CanvasItem, center:Vector2, radius:float, clock:float, tint:Color, alpha:float, lobes:int=7) -> void:
	for i in lobes:
		var angle:=i*TAU/lobes+clock*.29
		var ray:=Vector2.from_angle(angle)
		var p:=center+ray*radius*(.38+.13*sin(i*2.2+clock*1.4))
		c.draw_circle(p, radius*(.28+.065*sin(i+clock)),Color(tint,alpha*.36),true,-1.0,true)
		c.draw_arc(p,radius*.28,angle-.7,angle+.66,13,Color(tint.lightened(.48),alpha*.55),1.6,true)

static func _impact(c:CanvasItem, at:Vector2, radius:float, tint:Color, t:float, dir:Vector2) -> void:
	var a:=1.0-t
	var burst:=radius*(.32+1.3*t)
	_star(c,at,burst*.85,Color(PAPER,a*.95),dir.angle()+.3)
	for i in 6:
		var ray:=Vector2.from_angle(i*TAU/6.0+dir.angle())
		var p:=at+ray*burst
		c.draw_colored_polygon(PackedVector2Array([p+ray*4,p-ray*3+ray.orthogonal()*2,p-ray*2-ray.orthogonal()*2]),Color(tint,a))

static func effect(c:CanvasItem, fx:Dictionary, clock:float, player:Vector2) -> bool:
	var kind:String=fx.kind
	var family:String=fx.get("flavor","")
	var at:Vector2=fx.pos
	var radius:=float(fx.radius)
	var left:=clampf(float(fx.life) / maxf(float(fx.max_life),.001),0.0,1.0)
	var t:=1.0-left
	var alpha:=minf(1.0,left*3.0)
	var color:=Color(fx.color, alpha)
	var dir:Vector2=fx.get("dir",Vector2.RIGHT)
	var tip:Vector2=fx.get("end",at)
	if kind=="pet_cast":
		_cast_flash(c, family, at, dir, radius, color, t)
		return true
	if kind=="pet_impact":
		_impact(c,at,radius,color,t,dir)
		return true
	match family:
		"paw", "corgi_bark":
			var aim:=dir.angle()
			var width:=float(fx.get("angle",.91))
			for i in 3:
				var r:=radius*(.31+.18*i+.30*t)
				_crest(c,at,r,aim-width*.95,width*1.90,4.0+i*1.7,Color(color,alpha*(.48+i*.19)))
			if family=="corgi_bark": _stamp(c,family,at+dir*(23+8*t),38.0,aim,alpha)
			else: _stamp(c,"corgi_dash",at+dir*radius*(.46+.36*t),38,aim+.68,alpha)
		"corgi_dash", "corgi_dash_echo":
			var axis:=at.direction_to(tip)
			var side:=axis.orthogonal()
			for i in 3:
				var swept:=PackedVector2Array()
				for k in 14:
					var u:=k/13.0
					swept.append(at.lerp(tip,u)+side*((i-1)*radius*.52 + sin(u*PI)*radius*(.90+i*.14)))
				_ribbon(c,swept,radius*.21,Color(color.lightened(i*.16),alpha*(.68+i*.10)))
			for i in 3: _star(c,at.lerp(tip,(i+.6+t*.25)/3.5)+side*(i%2-.5)*radius,5+i,Color(PAPER,alpha*.82))
		"corgi_biscuit", "drake_meteor", "octopus_buoys":
			var shape:String=family
			if kind=="zone":
				var fuse:=clampf(t*float(fx.max_life)/(.54 if family=="drake_meteor" else .38),0,1)
				var item_at:=at
				if family=="drake_meteor": item_at+=Vector2(-80,-130)*(1.0-fuse)
				else: item_at.y-=sin(fuse*PI)*37.0
				c.draw_circle(at, radius*(.28+.57*fuse), Color(color,.11*alpha),true,-1.0,true)
				c.draw_arc(at,radius*.86,-PI*.5,-PI*.5+maxf(.04,fuse)*TAU,32,Color(color,alpha*.61),2.0,true)
				_stamp(c,shape,item_at,clampf(radius*.67,26,54),(-.6+fuse*1.18) if family=="corgi_biscuit" else 0.0,alpha)
			else:
				_scatter(c,shape,at,radius,t,color)
		"corgi_orbit", "corgi_bell", "drake_halo":
			var emblem_size:=27.0 if family=="corgi_orbit" else 35.0
			if family!="corgi_orbit": _stamp(c,family,at+Vector2(0,-19),emblem_size,sin(t*TAU)*.26,alpha)
			for j in 5:
				var a:=j*TAU/5.0+t*1.40
				var r:=radius*(.48+.50*t)
				_crest(c,at,r,a-.54,.95,4.0+3.0*sin(PI*t),Color(color,alpha*.81))
				var p:=at+Vector2.from_angle(a)*r
				if family=="drake_halo": _stamp(c,"drake_hearth",p,27.0,a+.8,alpha)
				elif family=="corgi_orbit": _stamp(c,family,p,emblem_size,a*.21,alpha)
				else: _star(c,p,7.0,Color(PAPER,alpha))
		"wisp_chain":
			var gap:=at.distance_to(tip)
			var axis:=at.direction_to(tip)
			var n:=clampi(ceili(gap/26.0),2,14)
			for j in n:
				var u:=(j+.5)/n
				var p:=at.lerp(tip,u)+axis.orthogonal()*sin(PI*u*2+t*3)*5.0
				_stamp(c,family,p,clampf(gap/n*1.5,13,37),axis.angle()+.56,alpha)
			_star(c,tip,12*alpha,Color(PAPER,alpha))
		"wisp_echo":
			for i in 4:
				var axis:=at.direction_to(tip)
				var p:=at.lerp(tip,(i+.2+t*.6)/4.0)
				_crest(c,p,12+i,axis.angle()-1.08,2.16,2.8,Color(color,left*.72))
		"wisp_lantern", "wisp_mist":
			_cloud(c,at,radius,clock,color,alpha)
			if family=="wisp_lantern":
				_stamp(c,family,at+Vector2(0,-21-6*sin(t*PI)),44, -.16+.28*t,alpha)
				for i in 8:
					var ray:=Vector2.from_angle(i*TAU/8+t*.8)
					_star(c,at+ray*radius*(1.0-.85*t),5,Color(PAPER,alpha))
			else:
				for i in 4:
					var p:=at+Vector2.from_angle(i*TAU/4.0+clock*.24)*radius*.46
					_stamp(c,"wisp_mist",p,radius*.46,0,alpha*.68)
		"drake_hearth":
			if kind=="line":
				var axis:=at.direction_to(tip)
				var curve:=PackedVector2Array([at,at.lerp(tip,.36)+axis.orthogonal()*4,at.lerp(tip,.69)-axis.orthogonal()*6,tip])
				_ribbon(c,curve,8,Color(color,alpha*.71))
			else:
				for i in 5:
					var p:=at+Vector2.from_angle(i*TAU/5.0+.7)*radius*.50
					_stamp(c,family,p,24+9*sin(clock*8+i),.13*sin(clock*5+i),alpha*.87)
		"drake_scale":
			var center:=player if kind=="pet_aura" else at
			var r:=radius if kind=="pet_aura" else radius*(.37+.63*t)
			for j in 6:
				var a:=j*TAU/6.0+clock*.87
				_stamp(c,family,center+Vector2.from_angle(a)*r,16+5*sin(PI*t), a+PI*.5,alpha)
		"octopus_net":
			_net(c,at,radius,color,clock,alpha)
		"octopus_tentacle":
			_tentacle(c,at,tip,radius,t,color)
		"octopus_current":
			var center:=player if kind=="pet_aura" else at
			for i in 4:
				var a:=i*TAU/4+t*.5+clock*.81
				var p:=center+Vector2.from_angle(a)*radius*.77
				_stamp(c,family,p,29,a-.38,alpha*.86)
		"octopus_bubble", "octopus_ink", "ember", "wisp_chain_echo", "drake_meteor_echo":
			_scatter(c,"octopus_bubble" if family.begins_with("octopus_") else "wisp_ember" if family=="ember" else "wisp_chain" if family=="wisp_chain_echo" else "drake_meteor",at,radius,t,color)
		_:
			return false
	return true

static func _scatter(c:CanvasItem,family:String,at:Vector2,radius:float,t:float,color:Color) -> void:
	var alpha:=color.a
	var r:=radius*(.25+.78*t)
	c.draw_circle(at,r,Color(color,.11*alpha),true,-1.0,true)
	for i in 7:
		var angle:=i*TAU/7.0+.42
		var p:=at+Vector2.from_angle(angle)*r
		_crest(c,at,r,angle-.35,.54,3.8,Color(color,alpha*.75))
		if i%2==0: _stamp(c,family,p,10.0+(1.0-t)*9.0,angle+t,alpha)
		else: _star(c,p,6.0+t*3,Color(PAPER,alpha),angle)

static func _net(c:CanvasItem, at:Vector2, radius:float, tint:Color, clock:float, alpha:float) -> void:
	var r:=radius*.84
	c.draw_circle(at,r,Color(tint,alpha*.15),true,-1.0,true)
	for i in 3:
		var a:=clock*.34+i*TAU/3.0
		_crest(c,at,r,a,1.89,3.2,Color(tint,alpha*.69))
		var axis:=Vector2.from_angle(a)
		for j in range(-1,2):
			var mid:=at+axis.orthogonal()*r*j*.38
			var span:=r*(.9 if j==0 else .73)
			c.draw_line(mid-axis*span,mid+axis*span,Color(tint.lightened(.32),alpha*.67),2.0,true)
		_stamp(c,"octopus_buoys",at+axis*r,18,a,alpha)

static func _tentacle(c:CanvasItem, at:Vector2, tip:Vector2, radius:float, t:float, color:Color) -> void:
	var axis:=at.direction_to(tip)
	var side:=axis.orthogonal()
	var spine:=PackedVector2Array()
	for j in 19:
		var u:=j/18.0
		spine.append(at.lerp(tip,u)+side*sin(PI*u)*sin(u*5.8 + t*2.0)*radius*.53)
	_ribbon(c,spine,radius*.62,Color(INK,color.a*.84))
	_ribbon(c,spine,radius*.50,color)
	for i in range(2,17,2):
		var u:=i/18.0
		var size:=2.1+sin(PI*u)*3.0
		var p:=spine[i]+side*radius*.18*sin(PI*u)
		c.draw_circle(p,size,Color(PAPER,color.a),true,-1.0,true)
		c.draw_circle(p,size*.45,Color(color.darkened(.44),color.a),true,-1.0,true)
