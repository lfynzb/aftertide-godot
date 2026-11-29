extends RefCounted
## Locked cast geometry for the dam and cooling tower challenges.

const NAMES := {
	"breaker":["排闸泄压","深水浮雷","回流涡眼","落潮桩阵","决堤水锤","压力回汲","逆流突驰","搁浅巨舰","对涌三叠","涡眼决口"],
	"frost":["镜面折射","凝霜冰核","雪棱列阵","碎镜反照","冰封回廊","霜核裂变","回旋霜刃","绝对零度","碎镜双身","霜涡折返"],
}

const OUTLET_COUNTS := [3, 3, 5, 7]
const LOCAL_WARNING := [56, 51, 42, 35]

static func start(barrage,boss: String,attack: int,warned: int,player: Vector2,cycle: int) -> void:
	var cue := warned
	var emitter: Vector2 = barrage._emitter
	var forward := emitter.direction_to(player)
	if forward.is_zero_approx():forward=Vector2.from_angle(float(cycle)*.71)
	var aim := forward.angle()
	if attack==7:
		barrage.catastrophe(cue,player,"water" if boss=="breaker" else "frost",float(cycle)*.71)
		return
	var pivot: Vector2 = barrage.cast_pivot(player,78.0)
	var side := 1.0 if cycle%2==0 else -1.0
	if boss=="breaker":
		_water(barrage,attack,cue,pivot,emitter,aim,side)
	else:
		_ice(barrage,attack,cue,pivot,emitter,aim,side)

static func _water(barrage,attack: int,cue: int,pivot: Vector2,emitter: Vector2,aim: float,side: float) -> void:
	var forward := Vector2.from_angle(aim)
	var across := forward.orthogonal()
	match attack:
		0:
			# Parallel jets keep walking lanes between them even when more gates open.
			var speed: float = barrage.SPEED[barrage._difficulty]*1.08
			var outlets: int = OUTLET_COUNTS[barrage._difficulty]
			var half_outlets := floori(float(outlets)*.5)
			var center: Vector2 = barrage._center
			var radius: float = barrage._radius
			for pulse in range(6 if barrage._difficulty==3 else 5):
				var positions := PackedVector2Array()
				var velocities := PackedVector2Array()
				var spacing := minf(73.0 if pulse%2==0 else 88.0,(radius-28.0)/float(half_outlets+1))
				var max_rail := radius-26.0-spacing*float(half_outlets)
				var offset := clampf((emitter-center).dot(across),-max_rail,max_rail)
				for outlet in range(-half_outlets,half_outlets+1):
					var lane := center+across*(offset+float(outlet)*spacing)
					var reach: float = barrage._rim_distance(lane,-forward)
					var nose := maxf(-reach+12.0,minf((emitter-center).dot(forward)+32.0,reach-12.0))
					positions.append(lane+forward*nose)
					velocities.append(forward*speed)
				_volley(barrage,cue+pulse*(10 if barrage._difficulty>=2 else 12),positions,velocities,"water")
		1:
			# Moored mines stay in place after surfacing, making circling back unsafe.
			_impact(barrage,cue,pivot,34.0,"water",94)
			for mine in range(4):
				var direction := Vector2.from_angle(aim+side*(.55+mine*PI*.5))
				var point: Vector2 = barrage._arena_point(pivot+direction*128.0,47.0)
				_impact(barrage,cue+mine*14+19,point,29.0,"water",78)
		2:
			# An annular current leaves a calm eye, then its central pressure pocket bursts.
			var eye: Vector2 = barrage._arena_point(pivot,173.0)
			var vortex := _impact(barrage,cue,eye,157.0,"water",94)
			vortex.inner_radius=117.0
			vortex.mechanic="vortex"
			_impact(barrage,cue+156,eye,65.0,"water",24)
		3:
			# Rows of hydraulic piles rise from alternating sides of a dry switchback aisle.
			for row in range(3):
				var free_column := -1 if row%2==0 else 1
				for column in range(-1,2):
					if column==free_column:continue
					var at := pivot+forward*float(row-1)*104.0+across*float(column)*111.0
					var point: Vector2 = barrage._arena_point(at,47.0)
					_impact(barrage,cue+row*34,point,38.0,"water",40)
		4:
			# The water hammer marks a finite reach, followed by pressure at its far end.
			var point: Vector2 = barrage._arena_point(pivot+forward*42.0,51.0)
			_line(barrage,cue,emitter+forward*24.0,point,29.0,"water",28)
			_impact(barrage,cue+34,point,56.0,"water",26)
			for offset in [-1.0,1.0]:
				var vent: Vector2 = barrage._arena_point(point+across*float(offset)*115.0,45.0)
				_impact(barrage,cue+68,vent,33.0,"water",20)
		5:
			# Intake droplets converge from marked drains, then pressure vents away again.
			var positions := PackedVector2Array()
			var velocities := PackedVector2Array()
			var radius := 204.0
			var intake_speed := 164.0
			for drain in range(12):
				var direction := Vector2.from_angle(aim+side*(.78+drain*(TAU-1.56)/11.0))
				var point: Vector2 = barrage._arena_point(pivot+direction*radius,26.0)
				positions.append(point)
				velocities.append(point.direction_to(pivot)*intake_speed)
			_volley(barrage,cue,positions,velocities,"water")
			_impact(barrage,cue+80,pivot,44.0,"water",21)
			var outgoing := PackedVector2Array()
			var outbound := PackedVector2Array()
			for vent in range(9):
				var direction := Vector2.from_angle(aim+side*(.76+vent*(TAU-1.52)/8.0))
				outgoing.append(pivot+direction*19.0)
				outbound.append(direction*182.0)
			_volley(barrage,cue+94,outgoing,outbound,"water")
		6:
			# Lock a path through the player, then reverse parallel to the first wake.
			var endpoint: Vector2 = barrage._arena_point(pivot+forward*128.0,24.0)
			var escape := across*side
			var bend: Vector2 = barrage._arena_point(endpoint+escape*86.0,25.0)
			var back: Vector2 = barrage._arena_point(emitter+escape*86.0,25.0)
			var first := maxi(cue,42)
			_dash(barrage,first,emitter,endpoint,26.0,21,"water")
			if endpoint.distance_to(bend)>14.0:
				_dash(barrage,first+30,endpoint,bend,19.0,10,"water")
			_dash(barrage,first+56,bend,back,22.0,23,"water")
		8:
			_tidal_crossing(barrage,cue,pivot,forward,side)
		9:
			# Lateral pressure waves seal the outside of the vortex, then the core collapses.
			var eye: Vector2 = barrage._arena_point(pivot,185.0)
			var first := maxi(cue,46)
			var vortex := _impact(barrage,first,eye,149.0,"water",51)
			vortex.inner_radius=114.0
			vortex.mechanic="vortex"
			vortex.show_at=0
			vortex.fixed_timing=true
			for wing in [-1.0,1.0]:
				var offset := across*float(wing)*176.0
				var start: Vector2 = barrage._arena_point(eye+offset-forward*184.0,21.0)
				var end: Vector2 = barrage._arena_point(eye+offset+forward*184.0,21.0)
				_line(barrage,first+34,start,end,20.0,"water",34)
			# The last warning starts after the current falls, so a player in the eye can run clear.
			var core := _impact(barrage,first+112,eye,68.0,"water",25)
			core.show_at=first+52
			core.fixed_timing=true

static func _ice(barrage,attack: int,cue: int,pivot: Vector2,emitter: Vector2,aim: float,side: float) -> void:
	var forward := Vector2.from_angle(aim)
	var across := forward.orthogonal()
	match attack:
		0:
			# A linked mirror path is exposed before each segment lights in sequence.
			var first: Vector2 = barrage._arena_point(pivot-forward*112.0+across*side*130.0,36.0)
			var second: Vector2 = barrage._arena_point(pivot+forward*92.0-across*side*134.0,36.0)
			var end: Vector2 = barrage._arena_point(pivot+forward*165.0+across*side*109.0,36.0)
			_line(barrage,cue,emitter,first,11.0,"frost",21)
			_line(barrage,cue+28,first,second,12.0,"frost",23)
			_line(barrage,cue+56,second,end,11.0,"frost",21)
		1:
			# A cold core is a sustained slow field. Escaping before it forms avoids its shards.
			var core := _impact(barrage,cue,pivot,59.0,"frost",78)
			core.slow=1.1
			var positions := PackedVector2Array()
			var velocities := PackedVector2Array()
			var shards := 8+maxi(0,int(barrage._difficulty)-1)*2
			for shard in range(shards):
				var direction := Vector2.from_angle(aim+side*(.82+shard*(TAU-1.64)/float(shards-1)))
				positions.append(pivot+direction*20.0)
				velocities.append(direction*161.0)
			_volley(barrage,cue+48,positions,velocities,"frost",.75)
		2:
			# Paired pillars freeze the sides of an aisle, while a third row changes its exit.
			for row in range(3):
				for column in [-1.0,1.0]:
					var point: Vector2 = barrage._arena_point(pivot+forward*float(row-1)*106.0+across*float(column)*94.0,46.0)
					_impact(barrage,cue+row*27,point,35.0,"frost",48)
			_impact(barrage,cue+80,pivot+forward*106.0,30.0,"frost",26)
		3:
			# Four mirrors return a broader fan as the difficulty rises.
			var rays: int = OUTLET_COUNTS[barrage._difficulty]
			for mirror in range(4):
				var point: Vector2 = barrage._arena_point(pivot+Vector2.from_angle(aim+mirror*PI*.5+side*.35)*213.0,29.0)
				var toward := point.direction_to(pivot)
				var positions := PackedVector2Array()
				var velocities := PackedVector2Array()
				for ray in range(rays):
					positions.append(point)
					velocities.append(toward.rotated((float(ray)-float(rays-1)*.5)*.10)*187.0)
				_volley(barrage,cue+mirror*28,positions,velocities,"frost",.65)
		4:
			# Mirror walls hold a narrow corridor open. A delayed core makes staying still unsafe.
			for wall in [-1.0,1.0]:
				var offset := across*float(wall)*96.0
				var start: Vector2 = barrage._arena_point(pivot-forward*215.0+offset,24.0)
				var end: Vector2 = barrage._arena_point(pivot+forward*215.0+offset,24.0)
				_line(barrage,cue,start,end,16.0,"frost",116)
			var core := _impact(barrage,cue+71,pivot,42.0,"frost",29)
			core.slow=.8
		5:
			# Four cold mines split into perpendicular shard jets when they expire.
			# The jet directed into the locked central shadow is omitted.
			for mine in range(4):
				var offset := Vector2.from_angle(aim+mine*PI*.5+side*PI*.25)*151.0
				var point: Vector2 = barrage._arena_point(pivot+offset,46.0)
				var at := cue+mine*20
				var core := _impact(barrage,at,point,31.0,"frost",46)
				core.slow=.6
				var shadow := point.direction_to(pivot)
				for pulse in range(2):
					var positions := PackedVector2Array()
					var velocities := PackedVector2Array()
					for jet in range(4):
						var direction := Vector2.from_angle(aim+jet*PI*.5)
						if direction.dot(shadow)>.55:continue
						positions.append(point+direction*22.0)
						velocities.append(direction*173.0)
					_volley(barrage,at+46+pulse*11,positions,velocities,"frost",.7)
		6:
			# The blade reflects off the rim. The two marked ice rails share the bounce point.
			var angle := aim+side*.23
			_seeker_bounce(barrage,maxi(cue,40),emitter,Vector2.from_angle(angle),2,18.0,640.0)
		8:
			# Both crystal doubles shoot, then rotate their blades toward a shared location.
			var pair_center: Vector2 = barrage._arena_point(pivot,194.0)
			for mirror in [-1.0,1.0]:
				var source := pair_center+across*float(mirror)*150.0-forward*75.0
				var crossing := pair_center+forward*68.0
				var direction := source.direction_to(crossing)
				var end: Vector2 = source+direction*barrage._rim_distance(source,direction)
				_line(barrage,maxi(cue,43),source,end,18.0,"frost",29)
				var second := direction.rotated(float(mirror)*.43)
				_line(barrage,maxi(cue,43)+48,source,source+second*barrage._rim_distance(source,second),22.0,"frost",37)
		9:
			# A broader cyclone bounces three times. Each new leg has a visible locked path.
			var origin: Vector2 = barrage._arena_point(pivot-forward*135.0+across*side*75.0,32.0)
			_seeker_bounce(barrage,maxi(cue,44),origin,origin.direction_to(pivot).rotated(side*.12),4,31.0,940.0)

static func _dash(barrage,at: int,origin: Vector2,end: Vector2,width: float,length: int,style: String) -> void:
	barrage._events.append({"kind":"boss_move","at":at,"position":origin,"from":origin,"to":end,"width":width,
		"steps":length,"style":style,"show_at":_show_at(barrage,at),"fixed_timing":true})

static func _tidal_crossing(barrage,cue: int,pivot: Vector2,forward: Vector2,side: float) -> void:
	var cross := forward.orthogonal()
	var center: Vector2 = barrage._center
	var radius: float = barrage._radius
	var lane := clampf((pivot-center).dot(cross)+side*75.0,-radius*.72,radius*.72)
	var half_gap := 83.0
	var speed := 760.0
	var steps := ceili((radius*2.0+42.0)/speed*60.0)
	for pulse in range(3):
		var direction := forward*(-1.0 if pulse==1 else 1.0)
		var origin := center-direction*(radius+18.0)
		var at := maxi(cue,42)+pulse*31
		for flank in [-1.0,1.0]:
			var edge := lane+float(flank)*half_gap
			var start := origin+cross*minf(edge,float(flank)*radius)
			var end := origin+cross*maxf(edge,float(flank)*radius)
			barrage._events.append({"kind":"beam","at":at,"position":start,"from":start,"to":end,"width":19.0,
				"steps":steps,"style":"water","velocity":direction*speed,"show_at":_show_at(barrage,at),
				"safe_gap":center+cross*lane,"mark_gap":flank>0.0,"fixed_timing":true})

static func _seeker_bounce(barrage,at: int,origin: Vector2,direction: Vector2,legs: int,width: float,speed: float) -> void:
	for leg in range(legs):
		var reach: float = barrage._rim_distance(origin,direction)
		var steps := maxi(1,ceili(reach/speed*60.0))
		var endpoint := origin+direction*reach
		barrage._events.append({"kind":"seeker","at":at,"position":origin,"velocity":direction*(reach*60.0/float(steps)),
			"target":endpoint,"width":width,"steps":steps,"style":"frost","show_at":_show_at(barrage,at),"fixed_timing":true})
		if legs==4 and leg>0:
			var positions := PackedVector2Array()
			var velocities := PackedVector2Array()
			for offset in [-.39,.39]:
				var shard := direction.rotated(float(offset))
				positions.append(origin+shard*14.0)
				velocities.append(shard*202.0)
			_volley(barrage,at+8,positions,velocities,"frost",.55)
			barrage._events.back().fixed_timing=true
		var normal: Vector2 = Vector2(barrage._center).direction_to(endpoint)
		origin=endpoint
		direction=direction.bounce(normal)
		at+=steps+3

static func _show_at(barrage,at: int) -> int:
	return maxi(0,at-int(LOCAL_WARNING[barrage._difficulty]))

static func _impact(barrage,at: int,position: Vector2,radius: float,style: String,length: int) -> Dictionary:
	var point: Vector2 = barrage._arena_point(position,radius+14.0)
	var event := {"kind":"blast","at":at,"position":point,"width":radius,"steps":length,"style":style,"show_at":_show_at(barrage,at)}
	barrage._events.append(event)
	return event

static func _line(barrage,at: int,origin: Vector2,end: Vector2,width: float,style: String,length: int) -> void:
	barrage._events.append({"kind":"beam","at":at,"position":origin,"from":origin,"to":end,"width":width,"steps":length,"style":style,"summon":style=="frost","show_at":_show_at(barrage,at)})

static func _volley(barrage,at: int,positions: PackedVector2Array,velocities: PackedVector2Array,style: String,slow: float=0.0) -> void:
	barrage._events.append({"kind":"volley","at":at,"position":positions[0],"positions":positions,"velocities":velocities,"slow":slow,"gap":INF,"half_gap":0.0,"style":style,"summon":style=="frost","show_at":_show_at(barrage,at)})
