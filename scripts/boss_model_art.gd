extends RefCounted
## Five jointed challenge figures and seven separately animated regional bosses.

const FIGURES := preload("res://assets/world_lighthouse/boss_figures.webp")
const WINGS := {"frost": true, "satan": true, "michael": true}
const COLORS := {
	"breaker": Color("80d5d9"), "frost": Color("b3ebf4"), "captain": Color("e0b281"),
	"satan": Color("ee8a52"), "michael": Color("ffdfa1"),
}
# Each row has eight motion frames and eight separately articulated casting frames.
# The source silhouettes and moving parts are specific to the character.
const REGIONAL_ATLAS = preload("res://assets/world_lighthouse/regional_boss_motions.webp")
const REGIONAL := {
	"toxic":     [0,112.0,7.7,Color("c3dc78")],
	"artillery": [1,119.0,5.6,Color("e5ad6c")],
	"charger":   [2,125.0,6.4,Color("e29d66")],
	"inferno":   [3,123.0,4.8,Color("fb984e")],
	"sentinel":  [4,116.0,4.2,Color("f7d992")],
	"storm":     [5,121.0,5.9,Color("bbc6ff")],
	"seraph":    [6,134.0,4.9,Color("d0e8dc")],
}
# World-space idle extents, including the ground shadow, for the archive's responsive viewport.
const PORTRAIT_BOUNDS := {
	"breaker":Rect2(-50,-108,100,122), "frost":Rect2(-52,-108,104,122),
	"captain":Rect2(-45,-108,90,122), "satan":Rect2(-58,-109,116,123),
	"michael":Rect2(-55,-109,110,123)
}

static func archive_bounds(id:String)->Rect2:
	if not preload("res://scripts/forge_rooms.gd").profile(id).is_empty():return Rect2(-81,-122,162,139)
	if REGIONAL.has(id):
		var extent:float=REGIONAL[id][1]
		return Rect2(-extent*.48,-extent*.89-3,extent*.96,extent*.89+17)
	return PORTRAIT_BOUNDS.get(id,Rect2(-43,-52,86,68))

# Atlas coordinates in each 320px cell. Polygons overlap at the joints.
const PARTS := {
	"breaker": [
		["stride", Vector2(161, 202), [Vector2(104,164),Vector2(233,170),Vector2(263,294),Vector2(93,301)]],
		["right", Vector2(225, 107), [Vector2(211,58),Vector2(301,60),Vector2(319,251),Vector2(224,245),Vector2(218,153)]],
		["body", Vector2(160, 193), [Vector2(100,0),Vector2(224,0),Vector2(261,101),Vector2(226,200),Vector2(117,208),Vector2(88,125)]],
		["weapon", Vector2(111, 102), [Vector2(64,62),Vector2(124,70),Vector2(128,126),Vector2(112,167),Vector2(181,319),Vector2(0,319),Vector2(14,160)]],
	],
	"frost": [
		["left", Vector2(125, 91), [Vector2(23,24),Vector2(137,27),Vector2(153,88),Vector2(110,153),Vector2(87,219),Vector2(13,208)]],
		["right", Vector2(200, 97), [Vector2(193,33),Vector2(313,33),Vector2(318,229),Vector2(255,233),Vector2(220,153)]],
		["stride", Vector2(183, 190), [Vector2(109,170),Vector2(240,167),Vector2(229,309),Vector2(140,316)]],
		["body", Vector2(164, 171), [Vector2(100,0),Vector2(218,0),Vector2(252,126),Vector2(242,187),Vector2(193,209),Vector2(113,198),Vector2(73,119)]],
		["weapon", Vector2(95, 125), [Vector2(20,0),Vector2(60,0),Vector2(108,122),Vector2(123,128),Vector2(135,181),Vector2(143,320),Vector2(108,318),Vector2(77,182),Vector2(59,136)]],
	],
	"captain": [
		["stride", Vector2(163, 163), [Vector2(103,136),Vector2(230,141),Vector2(221,292),Vector2(152,294),Vector2(96,221)]],
		["right", Vector2(215, 81), [Vector2(191,59),Vector2(278,62),Vector2(306,248),Vector2(218,249),Vector2(198,134)]],
		["body", Vector2(158, 164), [Vector2(108,0),Vector2(204,0),Vector2(235,87),Vector2(212,178),Vector2(97,185),Vector2(77,104)]],
		["weapon", Vector2(101, 94), [Vector2(43,58),Vector2(111,62),Vector2(126,111),Vector2(109,146),Vector2(143,229),Vector2(197,319),Vector2(102,319),Vector2(69,236),Vector2(19,241)]],
	],
	"satan": [
		["left", Vector2(115, 91), [Vector2(0,0),Vector2(126,0),Vector2(152,62),Vector2(118,131),Vector2(84,191),Vector2(45,244),Vector2(0,223)]],
		["right", Vector2(210, 90), [Vector2(206,0),Vector2(320,0),Vector2(320,241),Vector2(255,230),Vector2(226,157),Vector2(173,87)]],
		["stride", Vector2(161, 168), [Vector2(116,151),Vector2(223,143),Vector2(247,287),Vector2(185,318),Vector2(118,318),Vector2(51,288)]],
		["body", Vector2(162, 164), [Vector2(98,0),Vector2(223,0),Vector2(226,87),Vector2(257,135),Vector2(217,204),Vector2(109,209),Vector2(68,146)]],
	],
	"michael": [
		["left", Vector2(135, 118), [Vector2(13,0),Vector2(112,0),Vector2(152,50),Vector2(146,109),Vector2(114,166),Vector2(78,236),Vector2(1,230),Vector2(0,68)]],
		["right", Vector2(194, 118), [Vector2(218,0),Vector2(315,0),Vector2(320,232),Vector2(250,251),Vector2(213,169),Vector2(169,84)]],
		["halo", Vector2(158, 64), [Vector2(105,7),Vector2(198,7),Vector2(218,57),Vector2(204,105),Vector2(119,104),Vector2(98,62)]],
		["stride", Vector2(164, 167), [Vector2(110,151),Vector2(229,146),Vector2(257,264),Vector2(185,293),Vector2(114,295),Vector2(89,232)]],
		["body", Vector2(160, 171), [Vector2(124,66),Vector2(187,62),Vector2(212,117),Vector2(223,172),Vector2(189,211),Vector2(125,211),Vector2(94,151)]],
		["weapon", Vector2(122, 123), [Vector2(106,109),Vector2(144,116),Vector2(134,191),Vector2(125,227),Vector2(124,320),Vector2(82,320),Vector2(89,224),Vector2(88,178)]],
	],
}
static var _meshes: Dictionary = {}

static func _rig(id: String) -> Array:
	if not _meshes.has(id):
		var column: int = PARTS.keys().find(id)
		var layers: Array = []
		for cut: Array in PARTS[id]:
			var pivot: Vector2 = cut[1]
			var points := PackedVector2Array()
			var uv := PackedVector2Array()
			for point: Vector2 in cut[2]:
				points.append(point-pivot)
				uv.append((point+Vector2(column*320,0))/Vector2(1600,320))
			layers.append({"part":cut[0], "pivot":pivot-Vector2(160,276), "points":points, "uv":uv})
		_meshes[id] = layers
	return _meshes[id]

static func paint(canvas: Node2D, entity: Dictionary, clock: float) -> bool:
	if preload("res://scripts/forge_rooms.gd").paint_boss(canvas,entity,clock):return true
	var variant := str(entity.get("boss_variant",""))
	var id:=variant
	if not PARTS.has(id) and not REGIONAL.has(id):
		return false
	var point: Vector2 = entity.pos
	var direction: Vector2 = entity.get("facing", Vector2.DOWN)
	var cast := clampf(float(entity.get("visual_cast", 0.0)), 0.0, 1.0)
	if not entity.has("visual_cast"):
		var windup := float(entity.get("phase",0.0))
		if windup > 0.0:
			cast=1.0-windup/maxf(windup,float(entity.get("phase_max",1.0)))
		elif entity.has("raid_cast"):
			cast=.54+.22*sin(clock*7.0)
		elif float(entity.get("charge_time",0.0))>0.0 or int(entity.get("burst_left",0))>0:
			cast=.84
	var rebirth := float(entity.get("boss_rebirth",0.0)) > 0.0
	var enraged := bool(entity.get("visual_fury",false)) or int(entity.get("boss_form",1)) > 1
	var weight := float(entity.get("gait_weight", float(bool(entity.get("visual_stride",false)))))
	var gait_phase := float(entity.get("gait_phase",clock*5.9))
	if REGIONAL.has(variant):
		_paint_regional(canvas,variant,point,direction,cast,clock,gait_phase,weight,enraged or rebirth)
		return true
	var stride := lerpf(sin(clock*2.15),sin(gait_phase),weight)
	var fall := lerpf(sin(clock*2.15)*1.3,absf(sin(gait_phase))*2.0,weight)
	var facing := -1.0 if direction.x < -0.03 else 1.0
	var scale := 0.352
	var anticipation := smoothstep(.05,.72,cast)
	var lunge := smoothstep(.76,1.0,cast)
	var ground_offset := -9.0 if WINGS.has(id) else 0.0
	var base := point+Vector2(0,ground_offset-fall-3.8*cast)+direction.normalized()*(lunge*7.0-anticipation*2.7)
	var pivot_scale := Vector2(scale*facing,scale)
	var local_travel: Vector2 = Vector2(entity.get("gait_direction",direction)) * Vector2(facing,1.0)
	var tint: Color = COLORS[id]
	var open_wing := id == "michael" and float(entity.get("wing_open",0.0)) > 0.0
	var armor_lit := Color.WHITE
	armor_lit=armor_lit.lerp(tint.lightened(.30),.24*cast+(.12 if enraged else 0.0))
	canvas.draw_set_transform(point+Vector2(1,2),0.0,Vector2(1.0,.44))
	canvas.draw_circle(Vector2.ZERO,31.0,Color("111c20",.32))
	canvas.draw_circle(Vector2.ZERO,23.0,Color("10191f",.30))
	canvas.draw_set_transform(Vector2.ZERO)
	if WINGS.has(id):
		var wing_opens := 14.0 + 21.0*cast
		canvas.draw_arc(point, wing_opens+21.0, PI*.1, PI*.9, 24, Color(tint,.10+.22*cast), 1.7,true)
	for mesh: Dictionary in _rig(id):
		var joint: Vector2 = mesh.pivot
		var angle := 0.0
		var shift := Vector2.ZERO
		match str(mesh.part):
			"left":
				angle = (-.055 + stride*.043 - cast*.145) if WINGS.has(id) else stride*.052
				if open_wing:angle -= .17
			"right":
				angle = .055 - stride*.043 + cast*.145 if WINGS.has(id) else -stride*.046 + .105*cast
				if open_wing:angle += .17
			"weapon":
				angle = stride*.035 - .33*anticipation + .49*lunge
				shift.y = -8.5*cast
			"stride":
				angle = -.012*stride
			"halo":
				angle = .14*sin(clock*2.0) + .20*cast
			"body":
				angle = .022*stride - .075*anticipation + .12*lunge
		match id:
			"breaker":
				if mesh.part=="weapon":
					shift+=Vector2(-11*anticipation+22*lunge,10*anticipation-19*lunge)
				elif mesh.part=="body":
					angle -= local_travel.x * weight * .024 * cos(gait_phase-.75)
			"frost":
				if mesh.part=="weapon":angle-=.20*anticipation
				elif mesh.part=="body":shift.y-=4*cast
			"captain":
				if mesh.part=="weapon":angle+=-.35*anticipation+.71*lunge
				elif mesh.part=="right":angle-=.16*cast
			"satan":
				if mesh.part=="left" or mesh.part=="right":
					angle+=(1 if mesh.part=="right" else -1)*(.05*sin(clock*2.4)+.17*anticipation-.32*lunge)
			"michael":
				if mesh.part=="weapon":shift+=Vector2(-9*anticipation,-13*anticipation+22*lunge)
				elif mesh.part=="halo":shift.y-=7*cast
		var pivot := base + (joint+shift)*pivot_scale
		canvas.draw_set_transform(pivot, facing*angle, pivot_scale)
		var vertices: PackedVector2Array = mesh.points
		if mesh.part == "stride" and weight > .001 and not WINGS.has(id):
			vertices = vertices.duplicate()
			for i in vertices.size():
				var atlas_point := (vertices[i]+joint+Vector2(160,276))/320.0
				var side := 2.0*smoothstep(.43,.59,atlas_point.x)-1.0
				var leg := smoothstep(.53,.92,atlas_point.y)
				vertices[i] += preload("res://scripts/enemy_gait.gd").foot_offset(side,sin(gait_phase),cos(gait_phase),local_travel,19.0*leg*weight)
		canvas.draw_polygon(vertices, PackedColorArray([armor_lit]), mesh.uv, FIGURES)
	canvas.draw_set_transform(Vector2.ZERO)
	if cast > .12 or rebirth:
		var energy := maxf(cast,.45 if rebirth else 0.0)
		var center := point+Vector2(0,-51.0-fall)
		var width := lerpf(14.0,40.0,energy)
		_cast_insignia(canvas,id,center,width,clock,energy,tint)
		for band in range(2):
			var spin := clock*3.1+band*PI
			canvas.draw_arc(center,width+band*3.2,spin,spin+PI*.43,12,Color(tint,.55*energy),2.0,true)
		for fragment in range(5):
			var phase := fposmod(clock*(.7+fragment*.12)+fragment*.221,1.0)
			var along := Vector2.from_angle(fragment*TAU/5.0+clock*1.7)
			var spark := center+along*(13.0+phase*width)
			canvas.draw_line(spark,spark+along*(3.0+energy*7.0),Color(tint,(1.0-phase)*energy*.76),1.5,true)
	return true

static func _paint_regional(canvas: Node2D, variant: String, point: Vector2, direction: Vector2, cast: float, clock: float, phase: float, weight: float, fury: bool) -> void:
	var profile:Array=REGIONAL[variant]
	var row:=int(profile[0])
	var extent:=float(profile[1])
	var tint:Color=profile[3]
	var hover:=variant in ["sentinel","storm","seraph"]
	var action_time:=clock*float(profile[2])+row*.63
	var cycle:=action_time if hover else phase*(8.0/TAU) if weight>.05 else 0.0
	var lift:float=4+sin(cycle*.65)*2.2 if hover else absf(sin(cycle))*1.1
	var facing:=-1.0 if direction.x<-.03 else 1.0
	var anticipation:=smoothstep(.05,.68,cast)
	var thrust:=smoothstep(.72,1.0,cast)
	var body:=point+Vector2(0,-lift)+direction.normalized()*(thrust*5-anticipation*1.5)
	canvas.draw_set_transform(point+Vector2(0,2),0,Vector2(1,.35))
	canvas.draw_circle(Vector2.ZERO,extent*(.23 if hover else .29),Color("101a1e",.22))
	canvas.draw_circle(Vector2.ZERO,extent*(.16 if hover else .20),Color("101a1e",.27))
	canvas.draw_set_transform(body,0,Vector2(facing,1))
	var column:=posmod(floori(cycle),8)
	if cast>.12:
		column=8+posmod(floori(action_time*.6+cast*5.0),8)
	var source:=Rect2(column*192,row*192,192,192)
	var area:=Rect2(-extent*.5,-extent*.89,extent,extent)
	canvas.draw_texture_rect_region(REGIONAL_ATLAS,area,source,Color.WHITE.lerp(tint,.12*cast+(.07 if fury else 0.0)))
	if cast>.16:
		_regional_cast(canvas,variant,area,tint,cast,clock)
	canvas.draw_set_transform(Vector2.ZERO)

static func _regional_cast(canvas:Node2D,id:String,area:Rect2,tint:Color,energy:float,clock:float)->void:
	var center:=area.get_center()
	var side:=area.size.x
	var ink:=Color(tint,energy*.79)
	if energy > .55:
		_regional_release(canvas,id,center,side,tint,smoothstep(.55,.96,energy),clock)
	match id:
		"toxic":
			for i in 5:
				var age:=fposmod(clock*(.85+i*.07)+i*.39,1.0)
				var p:=center+Vector2((i-2)*side*.10+sin(i*2+age*4)*2,-side*(.17+age*.26))
				canvas.draw_arc(p,1.4+age*2.7,.3,5.8,12,Color(tint,(1.0-age)*ink.a),1.15,true)
		"artillery":
			for i in 2:
				var flash:=pow(maxf(0,cos(clock*9+i*PI)),3)*energy
				var p:=center+Vector2((-.15 if i==0 else .19)*side,-side*.32)
				canvas.draw_line(p,p+Vector2(4,-9)*flash,Color(tint,flash),2.2,true)
				canvas.draw_circle(p,1.5+flash*1.5,Color("ffeaca",flash),true,-1,true)
		"charger":
			var anchor:=center+Vector2(-.29,.19)*side
			for i in 4:
				var t:=fposmod(clock*2+i*.27,1.0)
				var at:=anchor+Vector2(-t*13,(i-2)*3+t*7)
				canvas.draw_line(at,at+Vector2(-3,2),Color(tint,ink.a*(1.0-t)),1.4,true)
		"inferno":
			for i in 7:
				var age:=fposmod(clock*(.8+.04*i)+i*.211,1.0)
				var p:=center+Vector2((i-3)*side*.032+sin(i+age*TAU)*2,-side*(.13+.35*age))
				canvas.draw_line(p,p+Vector2(1,-3),Color(tint,ink.a*(1-age)),1.6,true)
		"sentinel":
			var w:=side*(.21+.07*energy)
			var points:=PackedVector2Array()
			for i in 4:points.append(center+Vector2.from_angle(i*TAU/3+clock*.45)*w)
			canvas.draw_polyline(points,ink,1.1,true)
		"storm":
			var staff:=center+Vector2(-.23,-.22)*side
			for i in 2:
				var phase:=floorf(clock*10)*1.9+i*2.6
				var tip:=staff+Vector2((-1 if i==0 else 1)*side*.14,-side*.13)
				var path:=PackedVector2Array([staff,staff.lerp(tip,.31)+Vector2(2.8*sin(phase),2),staff.lerp(tip,.57)+Vector2(-4,1.8*cos(phase)),tip])
				canvas.draw_polyline(path,ink,1.45,true)
		"seraph":
			for flank in [-1,1]:
				var origin:=center+Vector2(float(flank)*side*.32,.1*side)
				var t:=fposmod(clock*1.6+float(flank)*.25,1)
				var tail:=origin+Vector2(0,side*.20)
				canvas.draw_line(origin.lerp(tail,t),origin.lerp(tail,minf(1,t+.28)),Color(tint,energy*(1-t)),1.8,true)

static func _regional_release(canvas: Node2D, id: String, center: Vector2, size: float, tint: Color, power: float, clock: float) -> void:
	var light := Color(tint.lightened(.25),power*.75)
	match id:
		"toxic":
			for i in 3:
				var age := fposmod(clock*1.2+i/3.0,1)
				var bubble := center+Vector2(sin(age*4+i*2)*10,(.17-age*.58)*size)
				canvas.draw_circle(bubble,(2.7+age*4)*power,Color(tint,(1-age)*.34*power),true,-1,true)
				canvas.draw_arc(bubble,(2.7+age*4)*power,3.2,4.9,8,light,1,true)
		"artillery":
			for flank in [-1.0,1.0]:
				var muzzle := center+Vector2(flank*.17,-.32)*size
				var flash := pow(maxf(0,sin(clock*11+flank)),3)*power
				if flash < .08:continue
				var length := (7+flash*12)
				var axis := Vector2(flank*.18,-1).normalized()
				canvas.draw_colored_polygon(PackedVector2Array([muzzle-axis.orthogonal()*3,muzzle+axis*length,muzzle+axis.orthogonal()*3]),Color("ffdc9e",flash))
		"charger":
			for flank in [-1.0,1.0]:
				var foot := center + Vector2(flank*.24,.34)*size
				var age := fposmod(clock*1.5+flank*.26,1)
				canvas.draw_arc(foot,(2+age*10)*power,PI*.16,PI*.94,12,Color(tint,(1-age)*power),1.6,true)
		"inferno":
			for i in 3:
				var age := fposmod(clock*1.3+i*.33,1)
				var start := center+Vector2((i-1)*.13,-.12)*size
				var left := Vector2(4*(1-age),0)
				var tip := start+Vector2(sin(clock*7+i)*4,-size*(.11+.19*age))
				canvas.draw_colored_polygon(PackedVector2Array([start-left,tip,start+left]),Color(tint,power*(1-age)*.70))
		"sentinel":
			for i in 3:
				var axis := Vector2.from_angle(i*TAU/3+clock*.45)
				var tri := center+axis*(.21+.07*power)*size
				canvas.draw_line(tri-axis.orthogonal()*3,tri+axis.orthogonal()*3,light,2,true)
				canvas.draw_line(tri-axis*3,tri+axis*5,light,2,true)
		"storm":
			var start := center+Vector2(-.23,-.22)*size
			var bolt := PackedVector2Array([start])
			for i in range(1,6):
				var jitter := sin(floorf(clock*12)*3.8+i*8.16)
				bolt.append(start+Vector2(i*3.8+jitter*4,-i*3.3))
			canvas.draw_polyline(bolt,Color(tint,power*.23),5,true)
			canvas.draw_polyline(bolt,light,1.4,true)
		"seraph":
			for flank in [-1.0,1.0]:
				var axis := Vector2(flank*.65,1).normalized()
				for i in 3:
					var root := center + Vector2(flank*(.22+.08*i),.03+i*.027)*size
					var tip := root+axis*(8+i*2)*power
					canvas.draw_colored_polygon(PackedVector2Array([root,tip,root+Vector2(flank*2.8,-3)]),light)

static func _cast_insignia(canvas: Node2D, id: String, center: Vector2, radius: float, clock: float, energy: float, tint: Color) -> void:
	var ink := Color(tint,energy*.72)
	match id:
		"breaker":
			for row in 2:
				var crest := PackedVector2Array()
				for n in 15:
					var u := n/14.0
					crest.append(center+Vector2((u-.5)*radius*1.65,10+row*4+sin(u*TAU*1.6-clock*5.0+row)*3.2))
				canvas.draw_polyline(crest,ink,1.5,true)
		"frost":
			for n in 6:
				var ray := Vector2.from_angle(n*TAU/6.0+clock*.26)
				var shard := center+ray*radius
				var side := ray.orthogonal()*2.5
				canvas.draw_colored_polygon(PackedVector2Array([shard+ray*5,shard+side,shard-ray*8,shard-side]),ink)
		"captain":
			var hub := center+Vector2(0,-8)
			for n in 8:
				var spoke := Vector2.from_angle(n*PI*.25+clock*.8)
				canvas.draw_line(hub+spoke*radius*.46,hub+spoke*radius*.68,ink,2,true)
			canvas.draw_arc(hub,radius*.54,0,TAU,28,ink,1.7,true)
		"satan":
			for n in 5:
				var phase := fposmod(clock*1.4+n*.21,1.0)
				var ember := center+Vector2((n-2)*7+sin(clock*2+n)*2,-phase*radius)
				canvas.draw_colored_polygon(PackedVector2Array([ember+Vector2(-2,4),ember+Vector2(1,-6),ember+Vector2(3,3)]),Color(tint,(1.0-phase)*energy))
		"michael":
			var halo := center-Vector2(0,radius*.52)
			canvas.draw_arc(halo,radius*.48,0,TAU,32,ink,1.5,true)
			for n in 4:
				var ray := Vector2.from_angle(n*PI*.5)
				canvas.draw_line(halo+ray*radius*.53,halo+ray*radius*.72,ink,1.4,true)
