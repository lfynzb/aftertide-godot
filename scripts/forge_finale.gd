extends RefCounted
## Attack scores for the five inner foundries. All positions are locked when a score starts.

const ROTATIONS := {
	"dam_forge_10": ["sluice","undertow","knell"],
	"lab_forge_10": ["reflux","bellows","exhale"],
	"harbor_forge_10": ["live_rail","derrick","switchyard"],
	"hell_forge_10": ["die_hammer","crucible","tongs"],
	"heaven_forge_10": ["afterimage","refraction","eclipse"],
}
# Each entry holds the names and warning durations of its beats, then the recovery window.
const SCORES := {
	"sluice": [["开闸泄洪"],[1.55],1.53],
	"undertow": [["横潮错口"],[1.40],1.45],
	"knell": [["沉钟落点","钟浪外扩"],[1.44,1.10],1.81],
	"reflux": [["备用肺回流"],[1.55],1.80],
	"bellows": [["双肺换气"],[1.38],1.63],
	"exhale": [["负压环","肺泡破裂"],[1.48,1.10],1.85],
	"live_rail": [["压载电轨"],[1.42],1.51],
	"derrick": [["错位落钩"],[1.43],1.58],
	"switchyard": [["纵轨送电","横闸换相"],[1.46,1.12],1.53],
	"die_hammer": [["铸锤砸模"],[1.55],1.70],
	"crucible": [["三槽浇铸"],[1.42],1.51],
	"tongs": [["长钳夹坯","铸锤定形"],[1.42,1.12],1.81],
	"afterimage": [["昨日光路"],[1.50],1.62],
	"refraction": [["棱镜折射"],[1.38],1.53],
	"eclipse": [["星环合拢","日蚀贯星"],[1.47,1.12],1.83],
}
const RAIL_X := [391,674,977,1237]

static func next_move(room:String, sequence:int) -> String:
	var choices:Array=ROTATIONS[room]
	return choices[posmod(sequence-1,choices.size())]

static func cast_name(move:String, beat:int) -> String:
	return SCORES[move][0][beat]

static func warning(move:String, beat:int, low:bool) -> float:
	return float(SCORES[move][1][beat])-(.14 if low else 0.0)

static func recovery(move:String, low:bool) -> float:
	return float(SCORES[move][2])-(.16 if low else 0.0)

static func has_followup(move:String, beat:int) -> bool:
	return beat+1<SCORES[move][0].size()

static func _point(value:Array) -> Vector2:
	return Vector2(value[0],value[1])

static func _line(a:Vector2,b:Vector2,width:float) -> Array:
	return [a.x,a.y,b.x,b.y,width]

static func _disc(p:Vector2,radius:float) -> Array:
	return _line(p,p,radius)

static func _ring(shapes:Array,center:Vector2,radius:float,width:float,gap_dir:float) -> void:
	# A missing sixth of the ring points toward the open floor. The opening is wider than the player.
	const EDGES := 20
	var start:=gap_dir+PI/6.0
	var angle:=TAU-PI/3.0
	for i in EDGES:
		var a:=center+Vector2.from_angle(start+angle*i/EDGES)*radius
		var b:=center+Vector2.from_angle(start+angle*(i+1)/EDGES)*radius
		shapes.append(_line(a,b,width))

static func _nearest_rail(x:float) -> int:
	var best:=0
	for i in range(1,RAIL_X.size()):
		if absf(RAIL_X[i]-x)<absf(RAIL_X[best]-x):best=i
	return best

static func _rail(shapes:Array,index:int,width:float) -> void:
	var x:float=RAIL_X[posmod(index,RAIL_X.size())]
	shapes.append(_line(Vector2(x,220),Vector2(x,1020),width))

static func shapes(z:Dictionary,control:Vector2) -> Array:
	var move:=str(z.forge_move)
	var beat:=int(z.get("forge_beat",0))
	var target:=_point(z.forge_target)
	var origin:=_point(z.forge_origin)
	var axis:=origin.direction_to(target)
	if axis.length_squared()<.01:axis=Vector2.DOWN
	var across:=axis.orthogonal()
	var center:=Vector2(820,630)
	var gap:=target.angle_to_point(center)
	var side:=1.0 if int(z.forge_sequence)%2==1 else -1.0
	var hazards:Array=[]
	match move:
		"sluice":
			var lane:=clampi(roundi((target.x-335.0)/327.0),0,3)
			for i:int in [lane,(lane+2)%4]:
				var x:=335.0+327.0*i
				hazards.append(_line(Vector2(x,230),Vector2(x,1020),88))
		"undertow":
			# Opposite banks break at different heights, with a pass between the two crests.
			var seam:=clampf(target.x+side*116.0,410,1230)
			hazards.append(_line(Vector2(210,target.y),Vector2(seam-66,target.y),44))
			hazards.append(_line(Vector2(seam+66,target.y+side*78),Vector2(1430,target.y+side*78),44))
		"knell":
			if beat==0:hazards.append(_disc(target,94))
			else:_ring(hazards,target,144,24,gap)
		"reflux":
			hazards.append(_line(control,origin,39))
			hazards.append(_disc(target,76))
		"bellows":
			# Respirators on opposite walls converge on the locked patient marker.
			for from:Vector2 in [Vector2(365,382),Vector2(1275,382)]:
				var direction:=from.direction_to(target)
				hazards.append(_line(from,from+direction*1050,29))
		"exhale":
			if beat==0:_ring(hazards,target,120,27,gap)
			else:hazards.append(_disc(target,83))
		"live_rail":
			var rail:=_nearest_rail(target.x)
			_rail(hazards,rail,62)
			_rail(hazards,rail+2,36)
		"derrick":
			for offset:Vector2 in [Vector2.ZERO,Vector2(160,-90),Vector2(-160,90)]:
				hazards.append(_disc(target+Vector2(side*offset.x,offset.y),65 if offset!=Vector2.ZERO else 83))
		"switchyard":
			if beat==0:
				var rail:=_nearest_rail(target.x)
				_rail(hazards,rail,49)
				_rail(hazards,rail+1,49)
			else:
				var y:=clampf(target.y,253,984)
				hazards.append(_line(Vector2(213,y),Vector2(1427,y),39))
		"die_hammer":
			hazards.append(_disc(target,76))
			for sign_value:int in [-1,1]:
				hazards.append(_line(target,target+across*sign_value*205,19))
		"crucible":
			for i:int in [-1,0,1]:
				var dir:=axis.rotated(i*.41)
				hazards.append(_line(origin,origin+dir*970,27))
		"tongs":
			if beat==0:
				for i:int in [-1,1]:
					hazards.append(_line(origin+across*i*162,target+across*i*53+axis*96,32))
			else:hazards.append(_disc(target,79))
		"afterimage":
			var trail:Array=z.get("forge_shadow_path",[])
			for i in range(1,trail.size()):
				var last:=_point(trail[i-1])
				var next:=_point(trail[i])
				if last.distance_squared_to(next)>1:hazards.append(_line(last,next,41))
			if hazards.is_empty():hazards.append(_disc(target,55))
		"refraction":
			# A dogleg mirror ray has a visible turning point; the second leg stays locked.
			var mirror:=Vector2(1170 if side>0 else 470,clampf((target.y+origin.y)*.5,340,850))
			hazards.append(_line(origin,mirror,35))
			hazards.append(_line(mirror,mirror+mirror.direction_to(target)*1100,35))
		"eclipse":
			if beat==0:_ring(hazards,target,149,25,gap)
			else:
				for angle:float in [0.0,PI/3.0,PI*2.0/3.0]:
					var ray:=axis.rotated(angle)*385
					hazards.append(_line(target-ray,target+ray,22))
	return hazards

static func paint_signal(canvas:CanvasItem,z:Dictionary,room:String,control:Vector2,progress:float,tint:Color,hit:bool) -> void:
	# Small animated machinery marks distinguish the five sources even in a monochrome warning.
	var target:=_point(z.forge_target)
	var origin:=_point(z.forge_origin)
	var ink:=Color(tint.lightened(.32),.93 if hit else .72)
	var pulse:=clampf(progress,0,1)
	match room:
		"dam_forge_10":
			# Three descending tide chevrons on the locked channel.
			var x:=target.x
			if z.forge_move=="sluice":x=335+327*clampi(roundi((x-335.0)/327),0,3)
			for i in 3:
				var p:=Vector2(x,target.y-28+i*14+pulse*18)
				canvas.draw_polyline(PackedVector2Array([p+Vector2(-12,-5),p,p+Vector2(12,-5)]),ink,2,true)
		"lab_forge_10":
			# A line of oxygen bubbles travels FROM the interruptible lung TO the boss.
			for i in 5:
				var p:=control.lerp(origin,fposmod(pulse+i*.2,1.0))
				canvas.draw_arc(p,3.0+i%2,0,TAU,12,ink,1.5,true)
		"harbor_forge_10":
			# Opposing crane brackets close on the locked load during the warning.
			var p:=target
			if z.forge_move!="derrick":p.x=RAIL_X[_nearest_rail(p.x)]
			for sign_value:int in [-1,1]:
				var h:=sign_value*(21.0-9.0*pulse)
				canvas.draw_polyline(PackedVector2Array([p+Vector2(h*.5,-9),p+Vector2(h,-9),p+Vector2(h,9),p+Vector2(h*.5,9)]),ink,2.2,true)
		"hell_forge_10":
			# The pair of glowing die faces compress around the stamped metal.
			for sign_value:int in [-1,1]:
				var p:=target+Vector2(0,sign_value*(20.0-11.0*pulse))
				canvas.draw_line(p-Vector2(9,0),p+Vector2(9,0),ink,3.5,true)
				canvas.draw_line(p+Vector2(-4,sign_value*4),p+Vector2(4,sign_value*4),ink,2,true)
		"heaven_forge_10":
			# A four-point star contracts along the echo or the mirror that bends the ray.
			var p:=target
			if z.forge_move=="refraction":
				p=Vector2(1170 if int(z.forge_sequence)%2==1 else 470,clampf((target.y+origin.y)*.5,340,850))
			var r:=17.0-5.0*pulse
			var star:=PackedVector2Array()
			for i in 8:star.append(p+Vector2.from_angle(i*TAU/8.0)*(r if i%2==0 else 3.5))
			canvas.draw_colored_polygon(star,ink)
