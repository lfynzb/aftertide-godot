extends RefCounted

const ForgeArt := preload("res://scripts/forge_gear_art.gd")
const NYX_SCYTHE := {"forge_region":"heaven","forge_part":"melee"}
const MeleeArt := preload("res://scripts/melee_art.gd")
const Patterns := preload("res://scripts/forge_melee_patterns.gd")
const Combat := preload("res://scripts/melee_combat.gd")
const HeldArt := preload("res://scripts/held_weapon_art.gd")

static func paint(canvas: CanvasItem,effect: Dictionary,alpha: float) -> void:
	if str(effect.get("signature","")).begins_with("forge_") and effect.kind in ["melee_slash","melee_thrust"]:
		_forge_attack(canvas,effect,alpha)
		return
	match str(effect.kind):
		"melee_slash":
			if effect.get("signature","")=="lightsaber":
				_lightsaber_slash(canvas,effect,alpha)
				return
			_slash(canvas,effect,alpha)
			match str(effect.get("signature","")):
				"hammer_sparks":_hammer_sparks(canvas,effect,alpha)
				"steel_crescent":_steel_crescent(canvas,effect,alpha)
		"melee_thrust":_thrust(canvas,effect,alpha)
		"angel_wave":_light_wave(canvas,effect,alpha)
		"reaper_soul":_soul(canvas,effect,alpha)
		"tide_surge":_tide_surge(canvas,effect,alpha)
		"frost_shards":_frost_shards(canvas,effect,alpha)
		"ember_cross":_ember_cross(canvas,effect,alpha)

static func _forge_attack(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	if attack.signature=="forge_frost":
		_forge_frost(canvas,attack,alpha)
		return
	var phase := 1.0-alpha
	var opacity := smoothstep(0.0,.07,phase)*(1.0-smoothstep(.80,1.0,phase))
	if opacity<.01:return
	# Triangulate the thin trails close to zero to preserve their detail far from map origin.
	var origin: Vector2 = attack.pos
	canvas.draw_set_transform(origin)
	if attack.signature=="forge_thunder":
		_forge_quake(canvas,attack,phase,opacity)
	else:
		_forge_tracks(canvas,attack,phase,opacity)
	canvas.draw_set_transform(Vector2.ZERO)

static func _forge_tracks(canvas: CanvasItem,attack: Dictionary,phase: float,opacity: float) -> void:
	var lines: Array = attack.tracks if attack.has("tracks") else Patterns.segments(attack)
	var local := Transform2D(0.0,-Vector2(attack.pos))
	var width := Patterns.width(attack)
	for lane in range(lines.size()):
		var front := Patterns.sweep_fraction(attack,lane,phase)
		if front<.002 and attack.signature!="forge_dark":continue
		var line: PackedVector2Array = local*PackedVector2Array(lines[lane])
		match str(attack.signature):
			"forge_gale":
				var finish := Patterns.window(attack,lane).y
				var blade_alpha := opacity*(1.0-smoothstep(finish,finish+.24,phase))
				if blade_alpha>.01:_wind_blade(canvas,line,front,width,lane,blade_alpha)
			"forge_fire":_magma_fault(canvas,line,front,width,lane,opacity)
			"forge_dark":
				if front>=.002:_returning_scythe(canvas,line,front,width,opacity)
				var flight := Patterns.window(attack,lane)
				if phase>=flight.x and phase<flight.y:
					_flying_scythe(canvas,attack,Vector2(attack.pos)+Patterns.point_at(line,front),front)

static func _forge_quake(canvas: CanvasItem,attack: Dictionary,phase: float,opacity: float) -> void:
	var center := Patterns.hammer_center(attack)-Vector2(attack.pos)
	var radius := Patterns.hammer_radius(attack)
	var fraction := Patterns.sweep_fraction(attack,0,phase)
	var angle: float = attack.direction.angle()
	var charge := minf(radius*.18,20.0)
	if fraction<.002:
		var windup := clampf(phase/maxf(.01,Patterns.window(attack,0).x),0,1)
		for i in range(4):
			var ray := Vector2.from_angle(angle+TAU*i/4.0)
			var a := center+ray*charge*(1.85-.75*windup)
			canvas.draw_line(a+ray*charge*.34,a,Color("ffdf94",opacity*.85),2.0,true)
		return
	var front := maxf(1.0,radius*fraction)
	var ring_ink := Color("eea340",opacity*.74)
	var flash := opacity*(1.0-smoothstep(.06,.60,fraction))
	canvas.draw_circle(center,charge*(.56+.44*fraction),Color("4b3434",opacity*.8))
	_hammer_fractures(canvas,center,radius,front,angle,opacity*(1.0-.3*fraction))
	canvas.draw_arc(center,front,0,TAU,70,Color("ad711f",opacity*.32),clampf(radius*.055,4,12),true)
	canvas.draw_arc(center,front,0,TAU,70,Color("fff0b8",opacity*.94),2.8,true)
	for i in range(9):
		var arc_start := angle+i*TAU/9.0
		var inner := front*(.83+.04*sin(i*3.1))
		canvas.draw_arc(center,inner,arc_start+.10,arc_start+.59,9,ring_ink,2.0,true)
		if fraction<.16:continue
		var ray := Vector2.from_angle(arc_start+.31)
		var dust := center+ray*(front-4.5)
		var chip := clampf(radius*.024,1.6,5.0)
		var flank := ray.orthogonal()*chip
		canvas.draw_colored_polygon(PackedVector2Array([dust+ray*chip,dust+flank*1.6,dust-ray*chip*1.8,dust-flank*.55]),Color("ac815c",opacity*.84))
	if flash>.01:
		canvas.draw_line(center+Vector2.LEFT*charge,center+Vector2.RIGHT*charge,Color("fff9d5",flash),2.2,true)
		canvas.draw_line(center+Vector2.UP*charge*1.45,center+Vector2.DOWN*charge*.6,Color("fff9d5",flash),2.8,true)

# Sample the same centerline traversed by the damage front. The distance
# between the first and last sample determines the visible blade trail.
static func _trail(line: PackedVector2Array,from: float,to: float,steps: int) -> PackedVector2Array:
	var samples := PackedVector2Array()
	for i in range(steps+1):
		samples.append(Patterns.point_at(line,lerpf(from,to,float(i)/steps)))
	return samples

static func _wind_blade(canvas: CanvasItem,line: PackedVector2Array,front: float,width: float,lane: int,opacity: float) -> void:
	var back := maxf(0,front-.54)
	var spine := _trail(line,back,front,12)
	var side := 1.0 if lane==0 else -1.0
	var edge := PackedVector2Array()
	var plumage := PackedVector2Array()
	for i in range(spine.size()):
		var t := i/12.0
		var tangent := spine[maxi(0,i-1)].direction_to(spine[mini(12,i+1)])
		var normal := tangent.orthogonal()*side
		var bevel := width*sin(t*PI)*minf(1.0,front*7.0)
		var tip := spine[i]+normal*bevel*.38
		edge.append(tip)
		var notch := .36 if i%3==0 else .82
		plumage.append(spine[i]-normal*bevel*notch)
	if spine[0].distance_squared_to(spine[12])<1.0:return
	var feather := edge.duplicate()
	for i in range(11,0,-1):feather.append(plumage[i])
	canvas.draw_colored_polygon(feather,Color("8be6bc",opacity*.72))
	canvas.draw_polyline(edge,Color("e9ffef",opacity*.98),2.6,true)
	canvas.draw_polyline(plumage,Color("5eafa5",opacity*.82),1.5,true)
	for i in [4,7,10]:
		canvas.draw_line(plumage[i-1],spine[i+1],Color("edffdc",opacity*.78),1.3,true)
	if back>.01:
		var wake := _trail(line,maxf(0,back-.18),back,6)
		canvas.draw_polyline(wake,Color("b3f4dc",opacity*.46),1.8,true)

static func _magma_fault(canvas: CanvasItem,line: PackedVector2Array,front: float,width: float,lane: int,opacity: float) -> void:
	var path := PackedVector2Array()
	var sparks := PackedVector2Array()
	for i in range(13):
		var t := minf(i/12.0,front)
		var base := Patterns.point_at(line,t)
		var tangent := Patterns.point_at(line,maxf(0.0,t-.02)).direction_to(Patterns.point_at(line,minf(1.0,t+.02)))
		var normal := tangent.orthogonal()
		var jag := 0.0
		if i>0:
			var prev := 0.0 if i==1 else sin((i-1+lane*2)*2.31)
			var next := 0.0 if i==12 else sin((i+lane*2)*2.31)
			jag=lerpf(prev,next,t*12.0-(i-1))*width*.23
		path.append(base+normal*jag)
		if i%3==2 and t<float(front):
			sparks.append(base+normal*width*sin(i+lane))
		if t>=front:break
	canvas.draw_polyline(path,Color("3b2026",opacity*.95),clampf(width*.9,5,21),true)
	canvas.draw_polyline(path,Color("c34929",opacity*.90),clampf(width*.54,3.6,13),true)
	canvas.draw_polyline(path,Color("ffbc57",opacity),clampf(width*.16,1.8,4.5),true)
	for i in range(2,path.size()-1,3):
		var tangent := path[i-1].direction_to(path[i+1])
		var face := tangent.orthogonal()*(1.0 if (i+lane)%2==0 else -1.0)
		var joint := path[i]
		var lip := joint+face*width*.35
		var stone := joint+face*width*.87-tangent*width*.48
		var tip := joint+tangent*width*.64+face*width*.40
		canvas.draw_colored_polygon(PackedVector2Array([lip,stone,tip]),Color("79513e",opacity*.92))
		canvas.draw_line(lip,tip,Color("f4964c",opacity*.83),1.4,true)
	var head := path[path.size()-1]
	var flare := opacity*(1.0-smoothstep(.87,1.0,front))
	if flare>.01:
		canvas.draw_circle(head,minf(width*.42,8.0),Color("fff1ac",flare*.94))
	for i in range(sparks.size()):
		var age := clampf(front-float(i*3+2)/12.0,0,1)
		var spark := sparks[i]+Vector2(sin(i*4.2+lane)*width*.55,-width*(.3+age*1.45))
		var size := minf(4.0,width*.20)*(1.0-age*.64)
		canvas.draw_colored_polygon(PackedVector2Array([spark+Vector2.UP*size*1.8,spark+Vector2.RIGHT*size,spark+Vector2.DOWN*size,spark+Vector2.LEFT*size*.7]),Color("ffcc6a",opacity*(1.0-age*.6)))

static func _returning_scythe(canvas: CanvasItem,line: PackedVector2Array,front: float,width: float,opacity: float) -> void:
	var ribbon := _trail(line,maxf(0.0,front-.32),front,16)
	var edge := PackedVector2Array()
	var bevel := PackedVector2Array()
	var bulk := minf(1.0,front*8.0)
	for i in range(17):
		var t := i/16.0
		var tangent := ribbon[maxi(0,i-1)].direction_to(ribbon[mini(16,i+1)])
		var half_blade := sin(PI*t)*width*bulk
		edge.append(ribbon[i]+tangent.orthogonal()*half_blade*.79)
		bevel.append(ribbon[i]-tangent.orthogonal()*half_blade*.57)
	if ribbon[0].distance_squared_to(ribbon[16])<1.0:return
	var blade := edge.duplicate()
	for i in range(15,0,-1):blade.append(bevel[i])
	canvas.draw_colored_polygon(blade,Color("21182f",opacity*.98))
	canvas.draw_polyline(edge,Color("ac80d6",opacity*.56),4.8,true)
	canvas.draw_polyline(edge,Color("f7e1ff",opacity*.96),2.1,true)
	canvas.draw_polyline(bevel,Color("a786c2",opacity*.87),1.5,true)
	var head := ribbon[16]
	var glint := minf(11.0,width*.49)
	canvas.draw_line(head-Vector2.DOWN*glint,head+Vector2.DOWN*glint,Color("f3dcff",opacity),1.5,true)
	canvas.draw_line(head-Vector2.RIGHT*glint*.7,head+Vector2.RIGHT*glint*.7,Color("f3dcff",opacity),1.3,true)
	if front>.33:
		var afterimage := _trail(line,maxf(0.0,front-.55),front-.32,9)
		canvas.draw_polyline(afterimage,Color("ac7bd5",opacity*.43),2.0,true)

static func _flying_scythe(canvas: CanvasItem,attack: Dictionary,head: Vector2,front: float) -> void:
	var aim: float = attack.direction.angle()
	var turn := smoothstep(0.0,.14,front)*(1.0-smoothstep(.86,1.0,front))
	var angle := aim-TAU*front+PI*turn
	var length := clampf(float(attack.reach)-5.0,58.0,155.0)
	# The blade leads the orbit. Transfer its pivot back to the grip as it returns.
	var grip := head+HeldArt.HANDHELD_OFFSET*(1.0-turn)-Vector2.from_angle(angle)*length*.65*turn
	canvas.draw_set_transform(grip,angle,Vector2(1.0,MeleeArt.sweep_sign(aim)))
	ForgeArt.paint_blade(canvas,NYX_SCYTHE,float(attack.reach))
	canvas.draw_set_transform(Vector2.ZERO)

# Ground cracks stay fixed as the pressure front spreads past them.
static func _hammer_fractures(canvas: CanvasItem,center: Vector2,radius: float,front: float,angle: float,opacity: float) -> void:
	for i in range(7):
		var ray := Vector2.from_angle(angle+TAU*i/7.0+.11*sin(i*3.0))
		var side := ray.orthogonal()
		var length := radius*(.36+.12*sin(1.0+i*3.7))
		var path := PackedVector2Array([center])
		var crack := PackedVector2Array([
			center+ray*length*.34+side*length*.05,
			center+ray*length*.60-side*length*.10,
			center+ray*length,
		])
		for point in crack:
			if point.distance_to(center)>front:
				var last := path[path.size()-1]
				path.append(last.move_toward(point,maxf(0.0,front-last.distance_to(center))))
				break
			path.append(point)
		canvas.draw_polyline(path,Color("352739",opacity*.92),4.5,true)
		canvas.draw_polyline(path,Color("fff0ac",opacity*.88),1.6,true)
		if front>=length*.72:
			var fork := crack[1]+(ray-side*.86)*length*.17
			canvas.draw_line(crack[1],fork,Color("e8ad52",opacity*.81),1.4,true)

static func _forge_frost(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	var origin: Vector2 = attack.pos
	var axis: Vector2 = attack.direction
	var reach := float(attack.reach)
	var ink: Color = attack.color
	var phase := 1.0-alpha
	var veil := smoothstep(0.0,.21,phase)*alpha
	if veil<.018:return
	var launch_radius := 19.0+phase*32.0
	canvas.draw_arc(origin,launch_radius,axis.angle()-.95,axis.angle()+.95,18,Color(ink,veil*.62),1.6,true)
	for index in range(5):
		var angle := axis.angle()+lerpf(-.88,.88,index/4.0)
		var ray := Vector2.from_angle(angle)
		canvas.draw_line(origin+ray*(launch_radius-4.0),origin+ray*(launch_radius+5.0),Color(ink,veil*.50),1.8,true)
	_forge_frost_lance(canvas,origin,axis,reach,float(attack.half_width),ink,phase,veil)

static func _forge_frost_lance(canvas: CanvasItem,origin: Vector2,axis: Vector2,reach: float,width: float,ink: Color,phase: float,veil: float) -> void:
	var flank := axis.orthogonal()
	var travel := lerpf(.17,1.0,smoothstep(.04,.49,phase))
	for prong in [-1,0,1]:
		var offset := flank*width*float(prong)*.71
		var root := origin+offset*.22+axis*reach*.10
		var tip := origin+offset+axis*reach*(travel-float(abs(prong))*.11*travel)
		var shoulder := root.lerp(tip,.66)
		var bevel := flank*width*(.12+veil*.44)*(1.0-float(abs(prong))*.25)
		var ridge := shoulder.lerp(tip,.28)+bevel*.15
		canvas.draw_colored_polygon(PackedVector2Array([root,shoulder+bevel,tip,shoulder-bevel]),Color("245773",veil*.86))
		canvas.draw_colored_polygon(PackedVector2Array([root,shoulder+bevel,tip,ridge]),Color(ink.lightened(.42),veil*.79))
		canvas.draw_colored_polygon(PackedVector2Array([shoulder-bevel,ridge,tip]),Color("b5f5ff",veil*.68))
		canvas.draw_line(root.lerp(tip,.27),tip,Color(ink,veil*.33),8.5,true)
		canvas.draw_line(ridge,tip,Color("efffff",veil),2.3,true)
	for index in range(11):
		var row := float(index)/10.0
		var wave := sin(float(index)*5.18)
		var spot := origin+axis*reach*travel*(.24+row*.74)+flank*width*wave*(.4+phase*.5)
		var flake := flank*(2.0+index%3*2.0)
		canvas.draw_colored_polygon(PackedVector2Array([spot-axis*8,spot+flake,spot+axis*10,spot-flake]),Color("e1fbff",veil*(.52+row*.36)))

static func _lightsaber_slash(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	var progress := 1.0-alpha
	var aim: float = attack.direction.angle()
	var mirror := MeleeArt.sweep_sign(aim)
	var arc_cos := cos(float(attack.arc))
	var sweep := {"melee_arc_cos":arc_cos}
	var angle := aim+mirror*(Combat.pose_angle(sweep,aim,alpha*Combat.ATTACK_TIME)-aim)
	var previous := minf(1.0,alpha+0.10)
	var tail := aim+mirror*(Combat.pose_angle(sweep,aim,previous*Combat.ATTACK_TIME)-aim)
	var reach := float(attack.reach)
	var origin: Vector2 = attack.pos+HeldArt.HANDHELD_OFFSET
	var tint: Color = attack.color
	var glow := sin(progress*PI)
	var start := minf(tail,angle)
	var finish := maxf(tail,angle)
	if finish-start<.01:return
	canvas.draw_arc(origin,reach,start,finish,12,Color(tint,glow*.54),9.0,true)
	canvas.draw_arc(origin,reach,start,finish,12,Color(tint.lerp(Color.WHITE,.5),glow*.86),3.1,true)
	canvas.draw_arc(origin,reach*.93,start,finish,10,Color(tint,glow*.24),2.2,true)

static func _slash(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	var origin: Vector2 = attack.pos
	var angle: float = attack.direction.angle()
	var reach := float(attack.reach)
	var span := float(attack.arc)
	var tint: Color = attack.color
	var progress := Combat.sweep_progress(1.0-alpha)
	canvas.draw_arc(origin,reach,angle-span,angle+span,26,Color(tint,alpha*.26),2,true)
	if progress<=0.0:return
	var side := MeleeArt.sweep_sign(angle)
	var edge := lerpf(-span,span,progress)
	var tail := maxf(-span,edge-span*.95)
	var edge_angle := angle+edge*side
	var tail_angle := angle+tail*side
	canvas.draw_arc(origin,reach,minf(tail_angle,edge_angle),maxf(tail_angle,edge_angle),22,Color(tint,alpha*.86),3,true)
	var inner_edge := angle+edge*side*.96
	var inner_tail := angle+tail*side*.90
	canvas.draw_arc(origin,reach*.94,minf(inner_tail,inner_edge),maxf(inner_tail,inner_edge),18,Color(tint,alpha*.30),5,true)
	var tip := origin+Vector2.from_angle(edge_angle)*reach
	var brush := Vector2.from_angle(edge_angle).orthogonal()
	canvas.draw_line(tip-brush*4,tip+brush*3,Color("fff4c9",alpha*.85),2,true)

static func _thrust(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	var origin: Vector2 = attack.pos
	var end: Vector2 = attack.end
	var axis: Vector2 = attack.direction
	var side := axis.orthogonal()*float(attack.half_width)
	var start := origin+axis*minf(float(attack.reach)*.20,26.0)
	var point := end-axis*minf(float(attack.reach)*.09,12.0)
	canvas.draw_colored_polygon(PackedVector2Array([start+side*.28,point+side*.76,end,point-side*.76,start-side*.28]),Color(attack.color,alpha*.22))
	canvas.draw_line(start,end,Color(attack.color,alpha*.91),3,true)
	canvas.draw_line(point-axis*16,end,Color("fff9dc",alpha),2,true)
	canvas.draw_line(end-side*.32,end+side*.32,Color(attack.color,alpha*.48),1,true)

static func _hammer_sparks(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	var origin: Vector2 = attack.pos
	var axis: Vector2 = attack.direction
	var reach := float(attack.reach)
	var progress := 1.0-alpha
	var impact := origin+axis*reach*.65
	canvas.draw_arc(impact,reach*(.13+.21*progress),axis.angle()-PI,axis.angle()+PI,20,Color("f1a654",alpha*.75),3,true)
	for index in range(9):
		var ray := axis.rotated((float(index)-4.0)*.41)
		var point := impact+ray*reach*(.10+progress*.16)
		canvas.draw_line(point-ray*7.0,point,Color("ffdb8d",alpha*.85),2,true)

static func _steel_crescent(canvas: CanvasItem,attack: Dictionary,alpha: float) -> void:
	var angle: float = attack.direction.angle()
	var reach := float(attack.reach)
	var span := float(attack.arc)
	var progress := Combat.sweep_progress(1.0-alpha)
	if progress<=0.0:return
	var side := MeleeArt.sweep_sign(angle)
	var edge := lerpf(-span,span,progress)
	var echo := maxf(-span,edge-.78)
	var start := angle+minf(echo*side,edge*side)
	var finish := angle+maxf(echo*side,edge*side)
	canvas.draw_arc(attack.pos,reach*.86,start,finish,22,Color("6dceef",alpha*.72),5,true)
	canvas.draw_arc(attack.pos,reach*.89,start,finish,22,Color("e4f7ff",alpha*.85),1.5,true)

static func _wave_point(wave: Dictionary,lateral: float,trail: float=0.0) -> Vector2:
	var origin: Vector2 = wave.pos
	var axis: Vector2 = wave.direction
	var progress := maxf(0.0,float(wave.travel)-lateral*lateral*float(wave.curve)-trail)
	var offset := axis*progress+axis.orthogonal()*lateral*float(wave.half_width)
	return origin+offset.limit_length(float(wave.reach_limit))

static func _crest(wave: Dictionary,trail: float=0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(17):
		points.append(_wave_point(wave,lerpf(-1.0,1.0,float(index)/16.0),trail))
	return points

static func _wave_alpha(wave: Dictionary) -> float:
	return minf(clampf(float(wave.life)/.12,0,1),clampf(float(wave.travel)/19.0,0,1))

static func _tide_surge(canvas: CanvasItem,wave: Dictionary,alpha: float) -> void:
	var glow := _wave_alpha(wave)
	if glow<=.01:return
	var crest := _crest(wave)
	var band := crest.duplicate()
	for index in range(15,0,-1):
		var u := lerpf(-1.0,1.0,float(index)/16.0)
		band.append(_wave_point(wave,u,sqrt(1.0-u*u)*37.0))
	if float(wave.travel)>48.0:
		canvas.draw_colored_polygon(band,Color("236e99",glow*.59))
	canvas.draw_polyline(_crest(wave,24.0),Color("4ba7a4",glow*.61),5,true)
	canvas.draw_polyline(crest,Color("4fbbd7",glow*.50),14,true)
	canvas.draw_polyline(crest,Color("99ffdd",glow*.88),5,true)
	for index in range(10):
		var u := lerpf(-.94,.94,float(index)/9.0)
		var drift := fposmod(float(wave.travel)*.038+float(index)*.37,1.0)
		var dot := _wave_point(wave,u,5.0+drift*38.0)
		canvas.draw_circle(dot,lerpf(3.0,1.0,drift),Color("d7fff0",alpha*glow*.92))

static func _frost_shards(canvas: CanvasItem,wave: Dictionary,alpha: float) -> void:
	var glow := _wave_alpha(wave)
	if glow<=.01:return
	var axis: Vector2 = wave.direction
	var prism := PackedVector2Array([_wave_point(wave,-.92,38.0),_wave_point(wave,0),_wave_point(wave,.92,38.0),_wave_point(wave,0,95.0)])
	if float(wave.travel)>48.0:
		canvas.draw_colored_polygon(prism,Color("5398dc",glow*.37))
	canvas.draw_line(_wave_point(wave,0,91.0),_wave_point(wave,0),Color("b3e9ff",glow*.56),7,true)
	canvas.draw_line(_wave_point(wave,0,54.0),_wave_point(wave,0),Color("f5ffff",glow*.95),2,true)
	canvas.draw_polyline(_crest(wave),Color("b2ecff",glow*.40),2,true)
	for index in range(7):
		var u := (float(index)-3.0)*.30
		var tip := _wave_point(wave,u,8.0+absf(u)*24.0)
		var base := _wave_point(wave,u,32.0+absf(u)*27.0)
		if tip.distance_squared_to(base)<6.0:continue
		var across := axis.orthogonal()*lerpf(5.0,1.0,absf(u))
		canvas.draw_colored_polygon(PackedVector2Array([tip,base+across,base-axis*3.0,base-across]),Color("c7faff",glow*alpha*.9))

static func _ember_cross(canvas: CanvasItem,wave: Dictionary,alpha: float) -> void:
	var glow := _wave_alpha(wave)
	if glow<=.01:return
	canvas.draw_polyline(_crest(wave),Color("ff974d",glow*.44),2,true)
	for tilt in [-1.0,1.0]:
		var arc := PackedVector2Array()
		for index in range(11):
			var u := (float(index)/5.0-1.0)
			arc.append(_wave_point(wave,u,.5+20.0*(1.0+u*float(tilt))))
		canvas.draw_polyline(arc,Color("951e32",glow*.60),14,true)
		canvas.draw_polyline(arc,Color("f05737",glow*.82),7,true)
		canvas.draw_polyline(arc,Color("ffd3a6",glow*.95),1.8,true)
	for index in range(8):
		var u := lerpf(-.85,.85,float(index)/7.0)
		var drift := fposmod(float(wave.travel)*.048+index*.41,1.0)
		canvas.draw_line(_wave_point(wave,u,29.0+drift*40.0),_wave_point(wave,u,35.0+drift*48.0),Color("ffac65",alpha*glow*.8),2,true)

static func _light_wave(canvas: CanvasItem,wave: Dictionary,alpha: float) -> void:
	var tint: Color = wave.color
	var intensity := _wave_alpha(wave)
	if intensity<=.01:return
	var crest := _crest(wave)
	for side in [-1.0,1.0]:
		for index in range(7):
			var u := float(side)*lerpf(.10,.96,float(index)/6.0)
			var base := _wave_point(wave,u,3.0)
			var tip := _wave_point(wave,u,24.0+float(6-index)*4.5)
			var root := _wave_point(wave,u-float(side)*.11,17.0)
			if base.distance_squared_to(tip)>4.0:
				canvas.draw_colored_polygon(PackedVector2Array([base,root,tip]),Color("efb557",intensity*.54))
			canvas.draw_line(base,tip,Color("fff0ba",alpha*intensity*.90),1.7,true)
	canvas.draw_polyline(crest,Color("cead56",intensity*.48),15,true)
	canvas.draw_polyline(crest,Color(tint,intensity*.94),6,true)
	canvas.draw_polyline(crest,Color("fffcea",intensity),2.5,true)

static func _soul(canvas: CanvasItem,soul: Dictionary,alpha: float) -> void:
	if float(soul.get("delay",0.0))>0.0:return
	var head: Vector2 = soul.head
	var direction: Vector2 = soul.direction
	var trail: PackedVector2Array = soul.trail
	if not trail.is_empty():
		var recent := trail[trail.size()-1]
		if recent.distance_squared_to(head)>.01:direction=recent.direction_to(head)
	var side := direction.orthogonal()
	var ink: Color = soul.color
	var ribbon := PackedVector2Array()
	var phase := float(soul.max)-float(soul.life)
	for index in range(trail.size()):
		var scale_factor := float(index+1)/float(trail.size()+1)
		ribbon.append(trail[index]+side*sin(phase*32.0+index*.91)*(5.0*scale_factor))
	ribbon.append(head)
	if ribbon.size()>1:
		canvas.draw_polyline(ribbon,Color("5e1931",alpha*.68),12,true)
		canvas.draw_polyline(ribbon,Color(ink,alpha*.74),3,true)
	var shadow := head-direction*13.0
	var wisp := PackedVector2Array([
		head+direction*8.0,head+side*6.0,shadow+side*3.0,
		shadow-direction*9.0,shadow-side*3.0,head-side*6.0,
	])
	canvas.draw_circle(head,10,Color(ink,alpha*.17))
	canvas.draw_colored_polygon(wisp,Color("211019",alpha*.90))
	canvas.draw_polyline(PackedVector2Array([shadow+side*4.0,head+side*7.0,head+direction*8.0,head-side*7.0,shadow-side*4.0]),Color(ink,alpha*.91),2,true)
	for eye_side in [-1.0,1.0]:
		canvas.draw_circle(head+direction*2.0+side*float(eye_side)*2.1,1.5,Color("ffe3ad",alpha))
