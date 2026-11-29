extends RefCounted
## Health gates interrupt regular attacks with a ten-second survival pattern.

const STEPS := 600
const NAMES := {
	"breaker":"决堤 · 怒潮化身",
	"frost":"绝对零度 · 晶雨",
	"captain":"全舰警报 · 封锁甲板",
	"satan":"炼狱凌空 · 连环陨击",
	"michael":"六翼圣轮 · 光昼交替",
}

static func schedule(barrage,step: int,player: Vector2) -> void:
	var extreme: bool = barrage._difficulty == 3
	match str(barrage._boss):
		"breaker":
			var interval := 96 if extreme else 116
			if step%interval==0 and step<=480:_tide_set(barrage,step,step/interval,player,extreme)
		"frost":
			var interval := 46 if extreme else 50
			if step%interval==0 and step<=510:_crystal_rain(barrage,step,step/interval,player,extreme)
		"captain":
			var interval := 62 if extreme else 72
			if step%interval==0 and step<=510:_deck_lock(barrage,step,step/interval,player,extreme)
		"satan":
			var interval := 60 if extreme else 70
			if step%interval==0 and step<=511:_infernal_dive(barrage,step,step/interval,player,extreme)
		"michael":
			var interval := 58 if extreme else 64
			if step%interval==0 and step<=512:_solar_wheel(barrage,step,step/interval,player,extreme)

static func _tide_set(b,step: int,wave: int,player: Vector2,extreme: bool) -> void:
	# All three fronts share a dry channel, even when the middle one comes from behind.
	var axis := Vector2.from_angle(_run_angle(b)+float(wave)*PI*.37+b.trial_rng.randf_range(-.13,.13))
	var tangent := axis.orthogonal()
	var center: Vector2 = b._center
	var radius: float = b._radius
	var lane_shift: float = b.trial_rng.randf_range(80.0,101.0)*(1.0 if b.trial_rng.randi_range(0,1)==0 else -1.0)
	var lane := clampf((player-center).dot(tangent)+lane_shift,-radius*.79,radius*.79)
	var safe := center+tangent*lane
	var clearance := 84.0 if extreme else 92.0
	var cue := 31 if extreme else 35
	var spacing := 27 if extreme else 32
	var speed := 778.0 if extreme else 692.0
	var lifetime := ceili((2.0*radius+50.0)*60.0/speed)
	for pulse in range(3):
		var direction := axis*(-1.0 if pulse==1 else 1.0)
		var start := center-direction*(radius+18.0)
		var at := step+cue+pulse*spacing
		for side in [-1.0,1.0]:
			var edge := lane+float(side)*clearance
			var end := float(side)*radius
			var a := start+tangent*minf(edge,end)
			var z := start+tangent*maxf(edge,end)
			b._events.append({"kind":"beam","at":at,"position":a,"from":a,"to":z,"width":28.0 if extreme else 26.0,"steps":lifetime,
				"style":"water","velocity":direction*speed,"show_at":at-cue,"safe_gap":safe,"mark_gap":side==1.0,"trial_wave":side==1.0})

static func _crystal_rain(b,step: int,wave: int,player: Vector2,extreme: bool) -> void:
	var center: Vector2 = b._center
	var pivot := center+_drift(b,31.0,69.0)
	var angle: float = _run_angle(b)+float(wave)*PI*.17+b.trial_rng.randf_range(-.18,.18)
	var start := step+(43 if extreme else 47)
	var radius := 65.0 if extreme else 62.0
	var duration := 20 if extreme else 17
	var marker := true
	for column in range(-2,3):
		for row in range(-2,3):
			if (row+column+wave)%2!=0:continue
			var position := pivot+Vector2(column,row).rotated(angle)*172.0
			if position.distance_to(center)>float(b._radius)-46.0:continue
			_impact(b,start,position,radius,step,"frost",Vector2(-18,-115).rotated(angle*.23),duration,marker)
			marker=false
	var focus: Vector2 = b._arena_point(player+_drift(b,10.0,33.0),48.0)
	if focus.distance_to(center)>=89.0:
		_impact(b,start+15,focus,53.0,step+13,"frost",Vector2(-38,-142),duration)

static func _deck_lock(b,step: int,wave: int,player: Vector2,extreme: bool) -> void:
	var heading: float = _run_angle(b)+float(wave)*PI*.44+b.trial_rng.randf_range(-.19,.19)
	var axis := Vector2.from_angle(heading)
	var tangent := axis.orthogonal()
	var center: Vector2 = b._center
	var radius: float = b._radius
	var aisle_width: float = b.trial_rng.randf_range(150.0,160.0)
	var aisle_shift: float = b.trial_rng.randf_range(-22.0,22.0)
	var safe_lane := clampi(roundi(((player-center).dot(tangent)-aisle_shift)/aisle_width),-3,3)
	var guide_drawn := false
	for lane in range(-3,4):
		if lane==safe_lane:continue
		var coordinate := float(lane)*aisle_width+aisle_shift
		if absf(coordinate)>=radius-8.0:continue
		var point := center+tangent*coordinate
		var reach := sqrt(maxf(0.0,radius*radius-point.distance_squared_to(center)))
		var start := point-axis*reach
		var end := point+axis*reach
		var at := step+(39 if extreme else 43)+absi(lane-safe_lane)*3
		var deck := {"kind":"beam","at":at,"position":start,"from":start,"to":end,
			"width":59.0 if extreme else 56.0,"steps":25 if extreme else 23,"style":"naval","show_at":step,"band":true}
		if not guide_drawn:
			deck.safe_lane=center+tangent*clampf(float(safe_lane)*aisle_width+aisle_shift,-radius+12.0,radius-12.0)
			guide_drawn=true
		b._events.append(deck)
	var target: Vector2 = b._arena_point(player+tangent*b.trial_rng.randf_range(-21.0,21.0),42.0)
	var rail := (target-center).dot(tangent)
	var reach := sqrt(maxf(0.0,radius*radius-rail*rail))
	var facing := axis if b.trial_rng.randi_range(0,1)==0 else -axis
	if reach+(target-center).dot(facing)<175.0:facing=-facing
	var origin := center-facing*reach+tangent*rail
	var torpedo_speed := 515.0 if extreme else 486.0
	var launch := step+(52 if extreme else 54)
	var flight_steps := mini(STEPS-launch,ceili(2.0*reach*60.0/torpedo_speed))
	var endpoint := origin+facing*minf(2.0*reach,torpedo_speed*float(flight_steps)/60.0)
	b._events.append({"kind":"seeker","at":launch,"position":origin,"velocity":facing*torpedo_speed,
		"width":18.0 if extreme else 16.0,"steps":flight_steps,"target":endpoint,"style":"naval","show_at":step+11,"trial_wave":true})

static func _infernal_dive(b,step: int,wave: int,player: Vector2,extreme: bool) -> void:
	var center: Vector2 = b._center
	var near_rim := player.distance_to(center)>float(b._radius)*.77
	var focus: Vector2 = b._arena_point(player+_drift(b,9.0,31.0),88.0 if near_rim else 52.0)
	var approach: float = b.trial_rng.randf_range(.28,1.10)*(1.0 if wave%2==0 else -1.0)
	var angle := center.direction_to(focus).angle()+PI+approach
	var origin := center+Vector2.from_angle(angle)*float(b._radius)*.82
	var dive := 37 if extreme else 41
	var flight := 17 if extreme else 19
	var impact := step+dive+flight
	b._events.append({"kind":"boss_move","at":step+dive,"position":origin,"from":origin,"to":focus,
		"steps":flight,"width":27.0 if extreme else 25.0,"style":"flame","show_at":step,"trial_wave":true})
	_impact(b,impact,focus,99.0 if extreme else 96.0,step,"flame",Vector2(28,-156),19)
	var vector := origin.direction_to(focus).orthogonal()
	for side in [-1.0,1.0]:
		var spread: float = b.trial_rng.randf_range(133.0,153.0)
		var offset := vector*float(side)*spread
		if near_rim:offset+=focus.direction_to(center)*82.0
		var spot: Vector2 = b._arena_point(focus+offset,63.0)
		_impact(b,impact+18,spot,53.0 if extreme else 50.0,step+30,"flame",Vector2(-20*float(side),-81),18)

static func _solar_wheel(b,step: int,wave: int,player: Vector2,extreme: bool) -> void:
	var center: Vector2 = b._center+Vector2.from_angle(_run_angle(b))*49.0+_drift(b,9.0,31.0)
	var sign := -1.0 if (wave+int(b.trial_rng.seed)%2)%2!=0 else 1.0
	var spokes := 4 if wave%3==2 or (extreme and wave%3==1) else 3
	# A player near the rim covers less angle at the same walking speed.
	var rotation_room := .11*clampf((center.distance_to(player)-240.0)/200.0,0.0,1.0)
	var angle := center.direction_to(player).angle()-sign*(float(b.trial_rng.randf_range(.59,.73))+rotation_room)
	var rotation := sign*((.73 if extreme else .67)+wave*.012)
	var cue := 37 if extreme else 41
	for spoke in range(spokes):
		var facing := angle+spoke*TAU/float(spokes)
		var direction := Vector2.from_angle(facing)
		b._events.append({"kind":"beam","at":step+cue,"position":center,"from":center+direction*53.0,
			"to":center+direction*b._rim_distance(center,direction),"angle":facing,"width":21.0 if extreme else 19.0,
			"spin":rotation,"crown":spoke==0,"hold_preview":true,"start_radius":53.0,
			"steps":52 if extreme else 56,"style":"light","show_at":step,"trial_wave":spoke==0})

static func _run_angle(b) -> float:
	# Derive the arena alignment once conceptually. Neighboring run seeds rotate by a widely spaced angle.
	return float(posmod(int(b.trial_rng.seed)%4099*1327,4099))*TAU/4099.0

static func _drift(b,minimum: float,maximum: float) -> Vector2:
	return Vector2.from_angle(b.trial_rng.randf_range(0.0,TAU))*b.trial_rng.randf_range(minimum,maximum)

static func _impact(b,at: int,position: Vector2,width: float,show: int,style: String,fall: Vector2,duration: int,marker: bool=false) -> void:
	b._events.append({"kind":"blast","at":at,"position":position,"width":width,"steps":duration,
		"style":style,"show_at":show,"fall":fall,"trial_wave":marker})
