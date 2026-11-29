extends RefCounted
## Challenge simulation. Attack warnings and live collisions use the same geometry.

const Rules = preload("res://scripts/boss_challenge_rules.gd")
const WaterIce = preload("res://scripts/boss_signature_water_ice.gd")
const NavalCelestial = preload("res://scripts/boss_signature_naval_celestial.gd")
const Trials = preload("res://scripts/boss_trial_patterns.gd")
const Art = preload("res://scripts/boss_attack_art.gd")
const CAST_STYLES := {"breaker":"water","frost":"frost","captain":"naval","satan":"flame","michael":"light"}
const STEP := 1.0 / 60.0
const HIT_RADIUS := 11.0
const MAX_BULLETS := 176
const DAMAGE := Rules.HIT_DAMAGE
const SPEED := [150.0, 175.0, 211.0, 244.0]
const SAFE_COLOR := Color("84e0c9")
const SAFE_FONT := preload("res://assets/NotoSansCJKsc-Regular.otf")
const BOSSES := {
	"breaker":{"color":"8be2ec","names":WaterIce.NAMES.breaker},
	"frost":{"color":"a7d5ff","names":WaterIce.NAMES.frost},
	"captain":{"color":"e5b384","names":NavalCelestial.NAMES.captain},
	"satan":{"color":"f98867","names":NavalCelestial.NAMES.satan},
	"michael":{"color":"f7e6a5","names":NavalCelestial.NAMES.michael},
}

# These staggered pairs leave a route alongside the attacks. Full-arena casts get their own turn.
const COMBO_PAIRS := {
	"breaker":[[0,4],[0,3]], "frost":[[0,1],[0,4]], "captain":[[0,2],[0,6]],
	"satan":[[0,1],[0,4]], "michael":[[2,4],[4,6]],
}
const OPENING_STEPS := [37, 36, 30, 26]
const RECOVERY_STEPS := [36, 35, 29, 24]
const CAST_PAUSE_STEPS := [15, 14, 12, 10]
const FURY_PAUSE_STEPS := [11, 10, 9, 7]
const FOLLOW_UP_ADVANCE := [.19, .19, .27, .33]
const VOLLEY_END_STEPS := [95, 94, 74, 66]
const FURY_ENTRY_STEPS := 10
const FURY_RECOVERY_STEPS := 21
const CATASTROPHE_WARNING := [0, 75, 67, 62]
const CATASTROPHE_RADIUS := [0.0, 212.0, 187.0, 161.0]
const CATASTROPHE_DURATION := [0, 32, 44, 58]

var trial_rng := RandomNumberGenerator.new()
var _attack_rng := RandomNumberGenerator.new()
var _order_rng := RandomNumberGenerator.new()
var _locked_displacement := Vector2.ZERO
var enraged := false
var _combo_active := false
var _casts_until_combo := 0
var _cast_cover := Callable()
var _attack_order := PackedInt32Array()
var _previous_attack := -1

var _boss := ""
var _difficulty := 0
var _center := Vector2.ZERO
var _emitter := Vector2.ZERO
var _frame_emitter := Vector2.INF
var _radius := 490.0
var _accent := Color.WHITE
var _form := 1
var _attack_index := 0
var _elapsed_steps := 0
var _duration := 0
var _recovery := 0
var _pause := 0
var _trial := false
var _attack_name := ""
var _events: Array[Dictionary] = []
var _bullets: Array[Dictionary] = []
var _hazards: Array[Dictionary] = []
var _accumulator := 0.0
var _frame_player := Vector2.INF
var _step_player := Vector2.INF

func setup(boss_id: String,difficulty: int,center: Vector2,radius: float,pattern_seed: int=1) -> void:
	trial_rng.seed=pattern_seed
	_attack_rng.seed=pattern_seed ^ 0x5a27b9
	_order_rng.seed=pattern_seed ^ 0x6c4c1f
	_previous_attack=-1
	enraged=false
	_boss=boss_id if BOSSES.has(boss_id) else "breaker"
	_difficulty=clampi(difficulty,0,3)
	_center=center
	_emitter=center
	_frame_emitter=Vector2.INF
	_radius=radius
	_accent=Color(str(BOSSES[_boss].color))
	_accumulator=0.0
	_frame_player=Vector2.INF
	_step_player=Vector2.INF
	_form=-1
	reset_form(1)

func reset_form(form: int) -> void:
	if _form==form:return
	_form=form
	finish()
	_attack_index=0
	_elapsed_steps=0
	_duration=0
	_pause=0
	_trial=false
	_combo_active=false
	_casts_until_combo=0 if enraged else 2
	_recovery=FURY_ENTRY_STEPS if enraged else int(OPENING_STEPS[_difficulty])
	_shuffle_attacks()
	_attack_name="第二形态 · 蓄势" if form>1 else "首领蓄势"

func finish() -> void:
	_events.clear()
	_bullets.clear()
	_hazards.clear()

func sync_player(position: Vector2) -> void:
	_frame_player=position
	_step_player=position

func attack_count() -> int:
	return Rules.ATTACK_POOLS[_difficulty].size()

func _shuffle_attacks() -> void:
	_attack_order = PackedInt32Array(Rules.ATTACK_POOLS[_difficulty])
	for index in range(_attack_order.size()-1,0,-1):
		var other := _order_rng.randi_range(0,index)
		var attack := _attack_order[index]
		_attack_order[index] = _attack_order[other]
		_attack_order[other] = attack
	if _attack_order[0]==_previous_attack:
		var other := _order_rng.randi_range(1,_attack_order.size()-1)
		_attack_order[0] = _attack_order[other]
		_attack_order[other] = _previous_attack

func start_trial() -> void:
	finish()
	_elapsed_steps=0
	_recovery=0
	_pause=0
	_trial=true
	_combo_active=false
	_attack_name=str(Trials.NAMES[_boss])

func trial_remaining() -> float:
	return float(Trials.STEPS-_elapsed_steps)*STEP if _trial else 0.0

static func cast_pause(difficulty: int,fraction: float,fury: bool=false) -> int:
	var stage := int(fraction<=.75)+int(fraction<=.50)+int(fraction<=.25)
	var delay: int = FURY_PAUSE_STEPS[difficulty] if fury else CAST_PAUSE_STEPS[difficulty]
	return maxi(3,delay-stage)

func tick(delta: float,player: Vector2,health_fraction: float,form: int,decoy_position: Vector2=Vector2.INF,decoy_budget: int=1,emitter_position: Vector2=Vector2.INF,cover_query: Callable=Callable()) -> Dictionary:
	if form!=_form:reset_form(form)
	var result := {"hits":[],"decoy_hits":0,"recovering":false,"action":"","heavy_attacks":[],"boss_motion":Vector2.INF,"trial_active":false}
	var elapsed := clampf(delta,0.0,0.25)
	var emitter := emitter_position if _difficulty>0 and emitter_position.is_finite() else _center
	if not _frame_emitter.is_finite():_frame_emitter=emitter
	# Blink crosses the gap instantly. Continuous walking and sprinting still use swept traces.
	if not _frame_player.is_finite() or _frame_player.distance_to(player)>elapsed*270.0+12.0:
		sync_player(player)
	var old_remainder := _accumulator
	_accumulator+=elapsed
	var offset := STEP-old_remainder
	while _accumulator>=STEP-0.00000001:
		var progress := clampf(offset/maxf(elapsed,STEP*.0001),0.0,1.0)
		var position := _frame_player.lerp(player,progress)
		_emitter=_frame_emitter.lerp(emitter,progress)
		_step(_step_player,position,health_fraction,decoy_position,maxi(0,decoy_budget-int(result.decoy_hits)),cover_query,result)
		_step_player=position
		_accumulator=maxf(0.0,_accumulator-STEP)
		offset+=STEP
	_frame_player=player
	_frame_emitter=emitter
	result.recovering=_recovery>0
	result.repositioning=_recovery>0 or _pause>0
	result.action=_attack_name
	result.trial_active=_trial
	result.cast_pose=_cast_pose()
	return result

func _cast_pose() -> float:
	if _recovery > 0:
		return 0.0
	var pose := .0
	for hazard in _hazards:
		pose=maxf(pose,.84-float(hazard.age)*.014)
	for event in _events:
		if _elapsed_steps>=int(event.get("show_at",0)):
			pose=maxf(pose,.16+.60*(1.0-clampf(float(event.at-_elapsed_steps)*STEP/.9,0.0,1.0)))
	return pose

func clear_near(position: Vector2,radius: float) -> void:
	var squared := radius*radius
	for i in range(_bullets.size()-1,-1,-1):
		if position.distance_squared_to(_bullets[i].position)<=squared:_bullets.remove_at(i)

func _step(from: Vector2,to: Vector2,fraction: float,decoy: Vector2,decoy_budget: int,cover_query: Callable,result: Dictionary) -> void:
	if _recovery>0:
		_recovery-=1
		if not _bullets.is_empty():
			_move_bullets(from,to,decoy,decoy_budget,cover_query,result)
		return
	if _pause>0:
		_pause-=1
		_move_bullets(from,to,decoy,decoy_budget,cover_query,result)
		_step_hazards(from,to,result)
		return
	if _trial:
		var event_count := _events.size()
		Trials.schedule(self,_elapsed_steps,to)
		if event_count!=_events.size():_sort_events()
	elif _elapsed_steps==0:
		_begin_attack(to,cover_query)
	_advance_cast(from,to,decoy,decoy_budget,cover_query,result)
	if _trial:
		if _elapsed_steps>=Trials.STEPS:
			finish()
			_elapsed_steps=0
			_trial=false
			enraged=true
			_casts_until_combo=0
			_recovery=FURY_ENTRY_STEPS
			_attack_name="狂暴 · 连携蓄势" if _difficulty==3 else "狂暴 · 蓄势"
		return
	if _elapsed_steps<_duration:return
	_elapsed_steps=0
	if _combo_active:
		_casts_until_combo=_order_rng.randi_range(1,2) if enraged else _order_rng.randi_range(3,4)
		_combo_active=false
	else:
		_attack_index+=1
		_casts_until_combo=maxi(0,_casts_until_combo-1)
		if _attack_index%attack_count()==0:
			_end_round()
			return
	_pause=cast_pause(_difficulty,fraction,enraged)

func _advance_cast(from: Vector2,to: Vector2,decoy: Vector2,decoy_budget: int,cover_query: Callable,result: Dictionary) -> void:
	_elapsed_steps+=1
	for event in _events:
		if int(event.at)<=_elapsed_steps or int(event.get("show_at",0))>=_elapsed_steps:continue
		if event.kind=="beam" and event.has("turn_speed"):_track_beam(event,to)
		if event.has("spin") and not event.get("hold_preview",false):_rotate_beam(event)
	while not _events.is_empty() and int(_events.front().at)<=_elapsed_steps:
		_release(_events.pop_front())
	_move_bullets(from,to,decoy,decoy_budget,cover_query,result)
	_step_hazards(from,to,result)

func _end_round() -> void:
	_clear_casts()
	_elapsed_steps=0
	_recovery=FURY_RECOVERY_STEPS if enraged else int(RECOVERY_STEPS[_difficulty])
	_attack_name="反击窗口"
	_shuffle_attacks()

func _clear_casts() -> void:
	_events.clear()
	_hazards.clear()
	for index in range(_bullets.size()-1,-1,-1):
		if not _bullets[index].get("reinforcement",false):_bullets.remove_at(index)

func _sort_events() -> void:
	_events.sort_custom(func(a: Dictionary,b: Dictionary):return int(a.at)<int(b.at))

func _begin_attack(player: Vector2,cover_query: Callable) -> void:
	var attack := _attack_order[_attack_index%attack_count()]
	var warned := roundi(float(Rules.WARNING[_difficulty])/STEP)
	var orientation := _attack_rng.randi_range(0,47)
	_combo_active=_difficulty==3 and _casts_until_combo==0 and (enraged or attack!=7)
	_duration=0
	_cast_cover=cover_query
	if _combo_active:
		_clear_casts()
		var pair: Array = COMBO_PAIRS[_boss][_order_rng.randi_range(0,1)]
		var first := _order_rng.randi_range(0,1)
		var second := 1-first
		_attack_name="连携 · %s＋%s"%[BOSSES[_boss].names[pair[first]],BOSSES[_boss].names[pair[second]]]
		_append_cast(pair[first],warned,player,orientation,0)
		# Both sets can be on the field, with their first impacts staggered.
		_append_cast(pair[second],warned,player,orientation+1,29 if enraged else 37)
	else:
		_previous_attack=attack
		_attack_name=str(BOSSES[_boss].names[attack])
		if attack==7:finish()
		_append_cast(attack,warned,player,orientation,0)
	_cast_cover=Callable()
	_sort_events()

func cast_pivot(player: Vector2,inset: float) -> Vector2:
	# Apply the same locked displacement to all elements in a cast.
	return _arena_point(player+_locked_displacement,inset)

func _append_cast(attack: int,warned: int,player: Vector2,orientation: int,delay: int) -> void:
	var first_event := _events.size()
	_locked_displacement=Vector2.from_angle(_attack_rng.randf_range(0.0,TAU))*_attack_rng.randf_range(12.0,40.0)
	if WaterIce.NAMES.has(_boss):
		WaterIce.start(self,_boss,attack,warned,player,orientation)
	else:
		NavalCelestial.start(self,_boss,attack,warned,player,orientation)
	var last_in_round := not _combo_active and (_attack_index+1)%attack_count()==0
	var follow_up := float(FOLLOW_UP_ADVANCE[_difficulty])+(.06 if enraged else .0)
	# Give the trapped player time to leave the eye after the surrounding current subsides.
	if _boss=="breaker" and attack==2:follow_up=.10
	for index in range(first_event,_events.size()):
		var event := _events[index]
		if event.kind=="catastrophe":
			_duration=maxi(_duration,int(event.at)+int(event.steps))
			continue
		var repeat_wait := maxi(0,int(event.at)-warned)
		var advance := 0 if event.get("fixed_timing",false) else roundi(float(repeat_wait)*follow_up)
		event.show_at=maxi(0,int(event.get("show_at",0))-advance)+delay
		event.at=int(event.at)-advance+delay
		_strengthen_cast(event)
		if event.kind=="blast" and not event.has("inner_radius") and player.distance_to(event.position)<float(event.width)+HIT_RADIUS:
			var preview := ceili((float(event.width)+HIT_RADIUS-player.distance_to(event.position))/140.0/STEP)+15
			event.at=maxi(event.at,int(event.show_at)+preview)
		var tail := int(event.get("steps",36))
		if last_in_round and event.kind=="volley":
			tail=int(VOLLEY_END_STEPS[_difficulty])
		elif last_in_round or event.get("fixed_timing",false):
			tail=maxi(24-_difficulty,tail)
		elif not last_in_round and event.kind!="boss_move" and not (event.kind=="beam" and event.has("turn_speed")):
			tail=mini(tail,24-_difficulty*2)
		_duration=maxi(_duration,int(event.at)+tail)

func _strengthen_cast(event: Dictionary) -> void:
	var reach: float = [1.18,1.18,1.25,1.32][_difficulty]
	if enraged:reach+=.06
	if not event.has("inner_radius") and not event.has("spin") and _difficulty>=2 and event.kind in ["blast","beam"]:
		event.steps=int(event.steps)+4+(_difficulty-2)*5
	match str(event.kind):
		"blast":
			event.width=float(event.width)*reach+3.0
		"beam":
			event.width=float(event.width)*reach+2.0
			if event.has("turn_speed") or event.has("velocity"):return
			var start: Vector2 = event.from
			var end: Vector2 = event.to
			var axis := start.direction_to(end)
			event.to=start+axis*minf(start.distance_to(end)*reach,_rim_distance(start,axis))
		"summon","seeker","boss_move":
			event.width=float(event.width)*reach+1.0
		"volley":
			event.bullet_bonus=1.12+maxi(0,_difficulty-1)*.35+(.48 if enraged else .0)
			var velocities: PackedVector2Array = event.velocities
			var pace := 1.15 if enraged else 1.08
			for index in range(velocities.size()):velocities[index]*=pace
			event.velocities=velocities

func _arena_point(position: Vector2,inset: float) -> Vector2:
	return _center+(position-_center).limit_length(_radius-inset)

func catastrophe(at: int,player: Vector2,style: String,heading: float) -> void:
	var radius: float = CATASTROPHE_RADIUS[_difficulty]
	var shelter := player
	var travel := 51.0+float(_difficulty)*4.0
	# Pick a nearby entrance with a direct on-foot route, including at the rim and near cover.
	for index in range(20):
		var axis := Vector2.from_angle(heading+TAU*float(index)/20.0)
		var candidate := _arena_point(player+axis*(radius+travel),116.0)
		var distance := player.distance_to(candidate)
		if distance<radius+14.0 or distance>radius+travel+1.0:continue
		var entry := player.move_toward(candidate,distance-radius+HIT_RADIUS+8.0)
		if _cast_cover.is_valid() and is_finite(float(_cast_cover.call(player,entry,12.0))):continue
		var near := Geometry2D.get_closest_point_to_segment(_emitter,player,entry)
		if near.distance_squared_to(_emitter)<38.0*38.0 and entry.distance_to(_emitter)<player.distance_to(_emitter):continue
		shelter=candidate
		break
	_events.append({"kind":"catastrophe","position":shelter,"style":style,"heading":heading,
		"width":radius,"at":maxi(at,int(CATASTROPHE_WARNING[_difficulty])),"show_at":0,
		"steps":CATASTROPHE_DURATION[_difficulty],"mesh":_catastrophe_mesh(shelter,radius-HIT_RADIUS)})

func catastrophe_active() -> bool:
	return (_events.size()==1 and _events[0].kind=="catastrophe") or (_hazards.size()==1 and _hazards[0].kind=="catastrophe")

func _fan(at: int,origin: Vector2,aim: float,spread: float,count: int,multiplier: float=1.0,slow: float=0.0) -> void:
	var positions := PackedVector2Array()
	var velocities := PackedVector2Array()
	for i in range(count):
		var direction := Vector2.from_angle(aim+lerpf(-spread*.5,spread*.5,float(i)/float(maxi(1,count-1))))
		positions.append(origin+direction*31.0)
		velocities.append(direction*float(SPEED[_difficulty])*multiplier)
	_add_volley(at,positions,velocities,slow)

func _add_volley(at: int,positions: PackedVector2Array,velocities: PackedVector2Array,slow: float=0.0,gap: float=INF,half_gap: float=0.0) -> void:
	_events.append({"kind":"volley","at":at,"position":_emitter,"positions":positions,"velocities":velocities,"slow":slow,"gap":gap,"half_gap":half_gap})

func _beam(at: int,position: Vector2,angle: float,width: float,length: int) -> void:
	var direction := Vector2.from_angle(angle)
	var start := position-direction*_rim_distance(position,-direction)
	var end := position+direction*_rim_distance(position,direction)
	_events.append({"kind":"beam","at":at,"position":position,"from":start,"to":end,"width":width,"steps":length})

func _forward_beam(at: int,position: Vector2,angle: float,width: float,length: int) -> void:
	var direction := Vector2.from_angle(angle)
	var end := position+direction*_rim_distance(position,direction)
	_events.append({"kind":"beam","at":at,"position":position,"from":position,"to":end,"width":width,"steps":length})

func _tracking_beam(at: int,position: Vector2,angle: float,width: float,length: int) -> void:
	_forward_beam(at,position,angle,width,length)
	var event: Dictionary = _events.back()
	event.angle=angle
	event.turn_speed=.18 if _form>1 else .15
	event.lock_point=position

func _track_beam(event: Dictionary,player: Vector2) -> void:
	var origin: Vector2 = event.position
	var aim := origin.direction_to(player).angle()
	var range_to_target := origin.distance_to(player)
	# Uphold a walking dodge at the rim as well as near the emitter.
	var rate := minf(float(event.turn_speed),124.0/maxf(1.0,range_to_target))
	event.angle=rotate_toward(event.angle,aim,rate*STEP)
	var direction := Vector2.from_angle(event.angle)
	event.to=origin+direction*_rim_distance(origin,direction)
	event.lock_point=origin+direction*range_to_target

func _rotate_beam(event: Dictionary) -> void:
	var origin: Vector2 = event.position
	event.angle=float(event.angle)+float(event.spin)*STEP
	var direction := Vector2.from_angle(event.angle)
	event.from=origin+direction*float(event.start_radius)
	event.to=origin+direction*_rim_distance(origin,direction)

func _rim_distance(position: Vector2,direction: Vector2) -> float:
	var offset := position-_center
	var axial := offset.dot(direction)
	var limit := _radius-10.0
	return maxf(0.0,-axial+sqrt(maxf(0.0,axial*axial+limit*limit-offset.length_squared())))

func _ring(at: int,position: Vector2,gap: float,half_gap: float,width: float) -> void:
	_events.append({"kind":"ring","at":at,"position":position,"gap":gap,"half_gap":half_gap,"width":width})

func _blast(at: int,position: Vector2,radius: float) -> void:
	_events.append({"kind":"blast","at":at,"position":position,"width":radius,"steps":21})

func _release(event: Dictionary) -> void:
	if event.kind=="volley":
		var positions: PackedVector2Array = event.positions
		var velocities: PackedVector2Array = event.velocities
		for index in range(mini(positions.size(),MAX_BULLETS-_bullets.size())):
			var radius := (5.5 if event.slow>0.0 else 4.5)+float(event.get("bullet_bonus",0.0))
			_bullets.append({"position":positions[index],"velocity":velocities[index],"radius":radius,"slow":event.slow,"style":event.get("style","")})
	else:
		event.age=0
		event.hit=false
		_hazards.append(event)

func emit_reinforcement_shot(position: Vector2,direction: Vector2,style: String,speed: float) -> void:
	if _bullets.size()>=MAX_BULLETS:return
	_bullets.append({"position":position,"velocity":direction*speed,"radius":4.0,"slow":0.0,
		"style":style,"reinforcement":true,"damage":float(DAMAGE[_difficulty])*.40})

func _move_bullets(from: Vector2,to: Vector2,decoy: Vector2,decoy_budget: int,cover_query: Callable,result: Dictionary) -> void:
	var outside := (_radius+12.0)*(_radius+12.0)
	var has_cover := cover_query.is_valid()
	for i in range(_bullets.size()-1,-1,-1):
		var bullet := _bullets[i]
		var old: Vector2 = bullet.position
		var next := old+Vector2(bullet.velocity)*STEP
		var radius := float(bullet.radius)+HIT_RADIUS
		var player_contact := _entry_fraction(old-from,next-to,radius)
		var decoy_contact := INF
		if decoy_budget>0 and decoy.is_finite():decoy_contact=_entry_fraction(old-decoy,next-decoy,radius)
		var cover_contact := float(cover_query.call(old,next,bullet.radius)) if has_cover else INF
		if cover_contact>=0.0 and cover_contact<=1.0 and cover_contact<=minf(player_contact,decoy_contact):
			_bullets.remove_at(i)
		elif decoy_contact<=1.0 and decoy_contact<=player_contact:
			result.decoy_hits+=1
			decoy_budget-=1
			_bullets.remove_at(i)
		elif player_contact<=1.0:
			result.hits.append({"damage":bullet.get("damage",DAMAGE[_difficulty]),"origin":old,"slow":bullet.slow})
			_bullets.remove_at(i)
		elif next.distance_squared_to(_center)>outside:
			_bullets.remove_at(i)
		else:
			bullet.position=next

static func _swept_collision(relative_from: Vector2,relative_to: Vector2,radius: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO,relative_from,relative_to).length_squared()<=radius*radius

static func _entry_fraction(relative_from: Vector2,relative_to: Vector2,radius: float) -> float:
	var distance := relative_from.length_squared()-radius*radius
	if distance<=0.0:return 0.0
	var motion := relative_to-relative_from
	var projection := relative_from.dot(motion)
	if projection>=0.0:return INF
	var motion_sq := motion.length_squared()
	var discriminant := projection*projection-motion_sq*distance
	if discriminant<0.0:return INF
	var contact := (-projection-sqrt(discriminant))/motion_sq
	return contact if contact<=1.0 else INF

func _step_hazards(from: Vector2,to: Vector2,result: Dictionary) -> void:
	for i in range(_hazards.size()-1,-1,-1):
		var hazard := _hazards[i]
		hazard.age+=1
		if hazard.kind=="ring":
			if _ring_radius(hazard.age)>_radius+24.0:
				_hazards.remove_at(i)
			else:
				result.heavy_attacks.append({"kind":"ring","position":hazard.position,"previous_radius":_ring_radius(hazard.age-1),"radius":_ring_radius(hazard.age),"width":hazard.width,"gap":hazard.gap,"half_gap":hazard.half_gap})
				if not hazard.hit and _ring_collision(hazard,from,to):_add_hazard_hit(hazard,result)
			continue
		if hazard.kind in ["summon","seeker","boss_move"]:
			_step_mobile(hazard,from,to,result)
		else:
			_step_area(hazard,from,to,result)
		if hazard.age>=hazard.steps or (hazard.kind in ["summon","seeker"] and hazard.hit):
			_hazards.remove_at(i)

func _step_area(hazard: Dictionary,from: Vector2,to: Vector2,result: Dictionary) -> void:
	var relative_from := from
	if hazard.kind=="catastrophe":
		if hazard.age==1:
			result.heavy_attacks.append({"kind":"blast","position":hazard.position,"width":2.0*_radius,"inner_radius":hazard.width})
	elif hazard.kind=="beam":
		var previous_start := Vector2(hazard.from)
		var previous_end := Vector2(hazard.to)
		if hazard.has("turn_speed"):_track_beam(hazard,to)
		if hazard.has("spin"):_rotate_beam(hazard)
		if hazard.has("velocity"):
			var shift := Vector2(hazard.velocity)*STEP
			hazard.from+=shift
			hazard.to+=shift
			hazard.position+=shift
			relative_from+=shift
		var travel := previous_end.distance_to(hazard.to)
		result.heavy_attacks.append({"kind":"beam","from":hazard.from,"to":hazard.to,"width":float(hazard.width)+travel})
		# A rotating ray can cross the player even if both end poses miss.
		if travel>0.0 and not hazard.has("velocity") and not hazard.hit:
			var halfway := Geometry2D.get_closest_points_between_segments(from,to,previous_start.lerp(hazard.from,.5),previous_end.lerp(hazard.to,.5))
			if halfway[0].distance_squared_to(halfway[1])<=pow(float(hazard.width)+HIT_RADIUS,2):_add_hazard_hit(hazard,result)
	else:
		result.heavy_attacks.append({"kind":"blast","position":hazard.position,"width":hazard.width,"inner_radius":hazard.get("inner_radius",0.0)})
	if not hazard.hit and _static_collision(hazard,relative_from,to):_add_hazard_hit(hazard,result)

func _step_mobile(hazard: Dictionary,from: Vector2,to: Vector2,result: Dictionary) -> void:
	var previous: Vector2 = hazard.position
	var now := previous
	match str(hazard.kind):
		"summon":
			now=previous.move_toward(hazard.target,float(hazard.speed)*STEP)
		"seeker":
			var velocity: Vector2 = hazard.velocity
			if int(hazard.age)<=int(hazard.get("track_steps",0)):
				var heading := rotate_toward(velocity.angle(),previous.direction_to(to).angle(),float(hazard.turn_speed)*STEP)
				velocity=Vector2.from_angle(heading)*velocity.length()
				hazard.velocity=velocity
			now=previous+velocity*STEP
		"boss_move":
			now=Vector2(hazard.from).lerp(hazard.to,float(hazard.age)/float(hazard.steps))
			result.boss_motion=now
			result.heavy_attacks.append({"kind":"beam","from":previous,"to":now,"width":hazard.width})
	hazard.position=now
	if not hazard.hit and _swept_collision(from-previous,to-now,float(hazard.width)+HIT_RADIUS):
		_add_hazard_hit(hazard,result)

func _add_hazard_hit(hazard: Dictionary,result: Dictionary) -> void:
	hazard.hit=true
	var heavy: bool = hazard.kind not in ["summon","seeker"]
	var multiplier := 1.55 if hazard.kind=="catastrophe" else (1.4 if heavy else 1.0)
	result.hits.append({"damage":float(DAMAGE[_difficulty])*multiplier,"origin":hazard.position,"slow":float(hazard.get("slow",0.0))})

func _static_collision(hazard: Dictionary,from: Vector2,to: Vector2) -> bool:
	var width := float(hazard.width)+HIT_RADIUS
	if hazard.kind=="catastrophe":
		var safe := float(hazard.width)-HIT_RADIUS
		return maxf(from.distance_squared_to(hazard.position),to.distance_squared_to(hazard.position))>safe*safe
	if hazard.kind=="blast":
		var point: Vector2 = hazard.position
		var first := from-point
		var last := to-point
		var inner := maxf(0.0,float(hazard.get("inner_radius",0.0))-HIT_RADIUS)
		return maxf(first.length_squared(),last.length_squared())>=inner*inner and _swept_collision(first,last,width)
	var beam_from: Vector2 = hazard.from
	var beam_to: Vector2 = hazard.to
	var nearest := Geometry2D.get_closest_points_between_segments(from,to,beam_from,beam_to)
	return nearest[0].distance_squared_to(nearest[1])<=width*width

func _ring_radius(age: int) -> float:
	return 38.0+age*STEP*float(SPEED[_difficulty])*1.38

func _ring_collision(hazard: Dictionary,from: Vector2,to: Vector2) -> bool:
	var origin: Vector2 = hazard.position
	var offset_from := from-origin
	var offset_to := to-origin
	var error_from := offset_from.length()-_ring_radius(hazard.age-1)
	var error_to := offset_to.length()-_ring_radius(hazard.age)
	var width := float(hazard.width)+HIT_RADIUS
	if minf(error_from,error_to)>width or maxf(error_from,error_to)<-width:return false
	var ratio := clampf(error_from/(error_from-error_to),0.0,1.0) if absf(error_from-error_to)>0.0001 else .5
	var angle := offset_from.lerp(offset_to,ratio).angle()
	return absf(wrapf(angle-float(hazard.gap),-PI,PI))>=float(hazard.half_gap)

func paint(canvas: CanvasItem) -> void:
	for warning in _events:_paint_warning(canvas,warning)
	for hazard in _hazards:_paint_hazard(canvas,hazard)
	_paint_wave_channels(canvas)
	var halo := Color(_accent,.27)
	var core := _accent.lightened(.72)
	for bullet in _bullets:
		var pos: Vector2 = bullet.position
		var radius: float = bullet.radius
		var style := str(bullet.get("style",""))
		if Art.COLUMNS.has(style):
			Art.bolt(canvas,style,pos,bullet.velocity,radius)
			continue
		var trail := Vector2(bullet.velocity).normalized()*(radius+6.0)
		canvas.draw_line(pos-trail,pos,halo,radius*1.56,true)
		canvas.draw_circle(pos,radius+3.0,halo)
		canvas.draw_circle(pos,radius,_accent)
		canvas.draw_circle(pos,radius*.48,core)

func _paint_warning(canvas: CanvasItem,event: Dictionary) -> void:
	if _elapsed_steps<int(event.get("show_at",0)):return
	var countdown := float(int(event.at)-_elapsed_steps)
	var preview := float(int(event.at)-int(event.get("show_at",0)))*STEP if event.has("show_at") else float(Rules.WARNING[_difficulty])
	var urgency := 1.0-clampf(countdown*STEP/maxf(STEP,preview),0.0,1.0)
	var opacity := .28+urgency*.56
	var style: String = event.get("style",CAST_STYLES.get(_boss,""))
	if event.kind == "volley" and event.has("position"):
		Art.cast_marker(canvas,event.position,style,urgency,opacity,21.0)
	elif event.kind == "blast" and float(event.get("inner_radius",0.0)) <= 0:
		Art.cast_marker(canvas,event.position,style,urgency,opacity,minf(24.0,float(event.width)*.41))
	match str(event.kind):
		"volley":
			var positions: PackedVector2Array = event.positions
			var velocities: PackedVector2Array = event.velocities
			if is_finite(float(event.gap)):
				_paint_ring(canvas,event.position,78.0,4.5,event.gap,event.half_gap,opacity)
			if event.get("summon",false):_paint_summon(canvas,event,opacity,false)
			for i in range(positions.size()):
				var point := positions[i]
				var direction := velocities[i].normalized()
				var end := point+direction*_rim_distance(point,direction)
				canvas.draw_dashed_line(point,end,Color(_accent,opacity*.42),1.2+float(event.get("bullet_bonus",0.0)),10.0,true)
				canvas.draw_line(point,point+direction*(54.0+urgency*42.0),Color(_accent,opacity*.46),1.35,true)
				canvas.draw_circle(point,3.0,Color(_accent,opacity))
		"beam":
			_paint_beam(canvas,event,opacity,false)
			if event.get("crown",false) or event.get("signature","")=="anchor":Art.spin_preview(canvas,event,opacity)
			if event.has("turn_speed"):_paint_tracking_tell(canvas,event,opacity)
			if event.get("summon",false):_paint_summon(canvas,event,opacity,false)
			if event.has("velocity"):_paint_wave_route(canvas,event,opacity)
		"blast":
			_paint_blast_warning(canvas,event,urgency,opacity)
		"catastrophe":
			_paint_catastrophe(canvas,event,urgency,false)
		"boss_move":
			_paint_beam(canvas,event,opacity,false)
			_paint_falling_shape(canvas,Vector2(event.from),Vector2(-24,-92),12.0,opacity,1.0-urgency,str(event.get("style","flame")))
		"summon","seeker":
			_paint_mobile(canvas,event,opacity,false)
			var start: Vector2 = event.position
			var goal: Vector2 = event.get("target",start+Vector2(event.get("velocity",Vector2.ZERO)).limit_length(132.0))
			canvas.draw_dashed_line(start,goal,Color(_accent,opacity),1.5,8.0,true)
		"ring":
			var origin: Vector2 = event.position
			_paint_ring(canvas,origin,81.0,9.0,event.gap,event.half_gap,opacity)
			var start := origin+Vector2.from_angle(event.gap)*55.0
			var end := origin+Vector2.from_angle(event.gap)*(_radius-26.0)
			canvas.draw_dashed_line(start,end,Color(SAFE_COLOR,opacity*.61),1.5,9.0,true)
	NavalCelestial.paint_signature(canvas,event,urgency,false)

func _paint_hazard(canvas: CanvasItem,hazard: Dictionary) -> void:
	match str(hazard.kind):
		"ring":
			_paint_ring(canvas,hazard.position,_ring_radius(hazard.age),float(hazard.width)*2.0,hazard.gap,hazard.half_gap,.87)
		"beam":
			_paint_beam(canvas,hazard,.88,true)
			if hazard.get("summon",false):_paint_summon(canvas,hazard,.92,true)
			if hazard.has("turn_speed"):
				var strength := .42+sin(float(hazard.age)*.34)*.10
				canvas.draw_circle(hazard.position,27.0,Color(_accent,strength))
				canvas.draw_arc(hazard.position,24.0,0.0,TAU,36,_accent.lightened(.32),2.0,true)
		"blast":
			var pos: Vector2 = hazard.position
			var radius: float = hazard.width
			var elapsed := float(hazard.age)/float(hazard.steps)
			var alpha := lerpf(1.0,.56,elapsed) if int(hazard.steps)>27 else lerpf(1.0,.27,elapsed)
			var inner := float(hazard.get("inner_radius",0.0))
			_paint_area_fill(canvas,pos,radius,inner,Color(_accent,.46*alpha))
			canvas.draw_arc(pos,radius,0,TAU,40,Color(_accent.lightened(.28),.93*alpha),3.2,true)
			if inner>0.0:canvas.draw_arc(pos,inner,0.0,TAU,44,Color(SAFE_COLOR,.76),2.0,true)
			var style := str(hazard.get("style",""))
			if Art.COLUMNS.has(style):Art.impact(canvas,hazard,style,alpha)
		"catastrophe":
			_paint_catastrophe(canvas,hazard,float(hazard.age)/float(hazard.steps),true)
		"summon","seeker":
			_paint_mobile(canvas,hazard,.95,true)
		"boss_move":
			Art.dive(canvas,hazard,.93)
	NavalCelestial.paint_signature(canvas,hazard,clampf(float(hazard.age)/maxf(1.0,float(hazard.get("steps",1))),0.0,1.0),true)

func _catastrophe_mesh(shelter: Vector2,safe: float) -> Dictionary:
	# Render the hazard up to the playable rim, with the same safe boundary as the swept collision.
	var rim := _radius-HIT_RADIUS
	var offset := shelter-_center
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	for index in range(64):
		var axis := Vector2.from_angle(TAU*float(index)/64.0)
		var axial := offset.dot(axis)
		var edge := maxf(safe,-axial+sqrt(maxf(0.0,axial*axial+rim*rim-offset.length_squared())))
		points.append(shelter+axis*safe)
		points.append(shelter+axis*edge)
		var first := index*2
		var next := (first+2)%128
		for corner: int in [first,first+1,next+1,first,next+1,next]:indices.append(corner)
	return {"points":points,"indices":indices}

func _paint_catastrophe(canvas: CanvasItem,event: Dictionary,progress: float,live: bool) -> void:
	var shelter: Vector2 = event.position
	var safe: float = float(event.width)-HIT_RADIUS
	var ink := Color(_accent,lerpf(.12,.25,progress) if not live else lerpf(.48,.20,progress))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),event.mesh.indices,event.mesh.points,PackedColorArray([ink]))
	Art.catastrophe(canvas,event,_center,_radius,progress,live)
	canvas.draw_circle(shelter,safe,Color(SAFE_COLOR,.07),true,-1.0,true)
	canvas.draw_arc(shelter,safe,0.0,TAU,64,Color(SAFE_COLOR,.92),2.4,true)
	var exit := _step_player.move_toward(shelter,maxf(0.0,_step_player.distance_to(shelter)-safe+10.0))
	if not live and _step_player.distance_squared_to(shelter)>safe*safe and exit.is_finite():
		var axis := _step_player.direction_to(exit)
		var edge := exit-axis*4.0
		canvas.draw_dashed_line(_step_player+axis*12.0,edge,Color(SAFE_COLOR,.82),2.1,7.0,true)
		canvas.draw_colored_polygon(PackedVector2Array([exit,edge-axis*9.0+axis.orthogonal()*6.0,edge-axis*9.0-axis.orthogonal()*6.0]),SAFE_COLOR)
	canvas.draw_string(SAFE_FONT,shelter+Vector2(-28,5),"安全区",HORIZONTAL_ALIGNMENT_CENTER,56,16,Color("d7f8e6"))

func _paint_blast_warning(canvas: CanvasItem,event: Dictionary,urgency: float,opacity: float) -> void:
	var position: Vector2 = event.position
	var radius: float = event.width
	var inner := float(event.get("inner_radius",0.0))
	_paint_area_fill(canvas,position,radius,inner,Color(_accent,.10+urgency*.13))
	canvas.draw_arc(position,radius,0,TAU,45,Color(_accent,opacity),2.0,true)
	if event.has("fall"):
		var progress_radius := radius*lerpf(.27,.97,urgency)
		canvas.draw_arc(position,progress_radius,0,TAU,42,Color(_accent,opacity),2.5,true)
		_paint_falling_shape(canvas,position,event.fall,radius*.22,opacity,1.0-urgency,str(event.style))
	elif inner>0.0:
		canvas.draw_arc(position,inner,0,TAU,44,Color(SAFE_COLOR,opacity),2.0,true)
	else:
		canvas.draw_arc(position,radius*.76,-PI*.5,TAU*urgency-PI*.5,39,Color(_accent,opacity),2.6,true)
		canvas.draw_line(position-Vector2(8,0),position+Vector2(8,0),Color(_accent,opacity),2.0,true)
		canvas.draw_line(position-Vector2(0,8),position+Vector2(0,8),Color(_accent,opacity),2.0,true)
		_paint_impact_signature(canvas,event,opacity,false)

func _paint_area_fill(canvas: CanvasItem,position: Vector2,radius: float,inner: float,color: Color) -> void:
	if inner>0.0:
		canvas.draw_arc(position,(radius+inner)*.5,0,TAU,48,color,radius-inner,true)
	else:
		canvas.draw_circle(position,radius,color)

func _paint_falling_shape(canvas: CanvasItem,position: Vector2,fall: Vector2,radius: float,opacity: float,lift: float,style: String) -> void:
	Art.falling(canvas,position,fall,radius,style,opacity,lift)

func _paint_beam(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	if event.get("band",false):
		_paint_deck_band(canvas,event,opacity,live)
		return
	var start: Vector2 = event.from
	var end: Vector2 = event.to
	var width: float = event.width
	var direction := start.direction_to(end)
	var side := direction.orthogonal()*width
	var tint: Color = event.get("tint",_accent)
	if str(event.get("style",""))=="light":
		var outline:=Color("403951",opacity*.80)
		if live:
			canvas.draw_line(start+side,end+side,outline,2.4,true)
			canvas.draw_line(start-side,end-side,outline,2.4,true)
		else:
			canvas.draw_dashed_line(start+side,end+side,outline,3.8,10.0,true)
			canvas.draw_dashed_line(start-side,end-side,outline,3.8,10.0,true)
	canvas.draw_line(start,end,Color(tint,opacity*(.22 if live else .13)),width*2.0,true)
	if live:
		var style := str(event.get("style",""))
		if Art.COLUMNS.has(style):
			Art.beam(canvas,event,style,opacity)
		else:
			canvas.draw_line(start,end,Color(tint.lightened(.75),opacity),maxf(2.0,width*.36),true)
	else:
		canvas.draw_dashed_line(start+side,end+side,Color(tint,opacity),1.6,10.0,true)
		canvas.draw_dashed_line(start-side,end-side,Color(tint,opacity),1.6,10.0,true)
		canvas.draw_dashed_line(start,end,Color(tint.lightened(.4),opacity*.65),1.0,15.0,true)

func _paint_deck_band(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	var start: Vector2 = event.from
	var end: Vector2 = event.to
	var along := start.direction_to(end)
	var across := along.orthogonal()
	var span := start.distance_to(end)
	var tint := Color("f2b878",opacity)
	var width := float(event.width)
	canvas.draw_line(start,end,Color(tint,opacity*(.34 if live else .12)),width*2.0,true)
	for sign in [-1.0,1.0]:
		var edge := across*float(sign)*width
		canvas.draw_dashed_line(start+edge,end+edge,tint,2.0,14.0,true)
	var count := maxi(1,ceili(span/56.0))
	for index in range(count):
		var phase := float(int(event.get("age",0))+index*7)*.28
		var at := start.lerp(end,(float(index)+.5)/float(count))
		if live:
			Art.deck_flare(canvas,at,width,along.angle(),phase,opacity)
		else:
			canvas.draw_line(at-across*width*.85-along*12.0,at+across*width*.85+along*12.0,Color(tint,opacity*.34),2.0,true)
	if event.has("safe_lane"):
		var safe: Vector2 = event.safe_lane
		canvas.draw_dashed_line(safe-along*_radius,safe+along*_radius,Color(SAFE_COLOR,opacity*.57),2.2,14.0,true)

func _paint_wave_route(canvas: CanvasItem,event: Dictionary,opacity: float) -> void:
	var start: Vector2 = event.from
	var end: Vector2 = event.to
	var travel: Vector2 = Vector2(event.velocity)*STEP*float(event.steps)
	var direction := travel.normalized()
	var across := direction.orthogonal()
	for index in range(5):
		var point := start.lerp(end,float(index)/4.0)
		canvas.draw_dashed_line(point,point+travel,Color(_accent,opacity*.28),1.1,14.0,true)
		for arrow in range(4):
			var tip := point+travel*(float(arrow)+.5)/4.0
			canvas.draw_polyline(PackedVector2Array([tip-direction*8+across*5,tip,tip-direction*8-across*5]),Color(_accent,opacity*.66),1.5,true)

func _paint_wave_channels(canvas: CanvasItem) -> void:
	if _boss!="breaker":return
	var channels: Dictionary = {}
	for warning in _events:
		if warning.get("mark_gap",false) and _elapsed_steps>=int(warning.show_at):
			_add_wave_channel(channels,warning,.58)
	for hazard in _hazards:
		if hazard.get("mark_gap",false):_add_wave_channel(channels,hazard,.76)
	for channel: Vector4 in channels:
		_paint_wave_gap(canvas,Vector2(channel.x,channel.y),Vector2(channel.z,channel.w),float(channels[channel]))

func _add_wave_channel(channels: Dictionary,event: Dictionary,alpha: float) -> void:
	var safe: Vector2 = event.safe_gap
	var axis := Vector2(event.velocity).normalized()
	if axis.x<-.0001 or (absf(axis.x)<.0001 and axis.y<0.0):axis=-axis
	channels[Vector4(safe.x,safe.y,axis.x,axis.y)]=alpha

func _paint_wave_gap(canvas: CanvasItem,safe: Vector2,direction: Vector2,alpha: float) -> void:
	var side := direction.orthogonal()
	var reach := sqrt(maxf(0.0,_radius*_radius-safe.distance_squared_to(_center)))
	canvas.draw_dashed_line(safe-direction*reach,safe+direction*reach,Color(SAFE_COLOR,alpha*.5),2.0,15.0,true)
	for index in range(-5,6):
		var mark := safe+direction*float(index)*76.0
		if mark.distance_to(_center)>_radius-15.0:continue
		var diamond := PackedVector2Array([mark-direction*7.0,mark+side*5.5,mark+direction*7.0,mark-side*5.5,mark-direction*7.0])
		canvas.draw_polyline(diamond,Color(SAFE_COLOR,alpha),2.1,true)

func _paint_mobile(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	var origin: Vector2 = event.position
	var style := str(event.get("style",""))
	if live and Art.COLUMNS.has(style):Art.mobile_wake(canvas,event,style,opacity)
	if event.kind=="seeker":
		var along := Vector2(event.velocity).normalized()
		var side := along.orthogonal()
		var naval := style=="naval"
		var tint := Color("f5c887",opacity) if naval else Color("fff8df",opacity)
		var length := 20.0 if naval else 16.0
		var shape := PackedVector2Array([origin+along*length,origin-along*6+side*5,origin-along*10,origin-along*6-side*5,origin+along*length])
		canvas.draw_circle(origin,float(event.width)+2.0,Color(_accent,opacity*.27))
		canvas.draw_colored_polygon(shape,Color(_accent,opacity*.72))
		canvas.draw_polyline(shape,tint,1.4,true)
		canvas.draw_line(origin-side*8-along*6,origin+side*8-along*6,tint,2.2,true)
		if live:canvas.draw_line(origin-along*11,origin-along*31,Color(_accent,opacity*.62),3.2,true)
		return
	_paint_summon(canvas,event,opacity,live)
	if style!="flame" or not live:return
	var along := origin.direction_to(event.target)
	if along.is_zero_approx():along=Vector2.DOWN
	var side := along.orthogonal()
	var trot := sin(float(event.age)*.31)*3.0
	var soot := Color("663330",opacity)
	canvas.draw_circle(origin,10.0,soot)
	for sign in [-1.0,1.0]:
		var flank := side*float(sign)
		canvas.draw_colored_polygon(PackedVector2Array([origin+flank*5+along*4,origin+flank*9+along*16,
			origin+flank*10+along*1]),Color("ffd2a2",opacity))
		canvas.draw_line(origin+flank*5-along*5,origin+flank*6-along*(12.0+trot*float(sign)),soot,3.8,true)
		canvas.draw_circle(origin+flank*3+along*3,1.65,Color("fff3be",opacity))

func _paint_summon(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	if event.get("projection",false):
		NavalCelestial.paint_projection(canvas,event,opacity,live)
		return
	var origin: Vector2 = event.position
	var style := str(event.get("style",""))
	var tint: Color = event.get("tint",_accent)
	var phase := float(_elapsed_steps)*.04
	var size := 13.0 if live else 10.0+sin(phase*2.0)*2.0
	canvas.draw_circle(origin,size+6.0,Color(tint,opacity*.12))
	match style:
		"water":
			canvas.draw_rect(Rect2(origin-Vector2(12,20),Vector2(24,40)),Color("1f5369",opacity*.8))
			for lane in range(3):canvas.draw_line(origin+Vector2(-10,-13+lane*13),origin+Vector2(10,-13+lane*13),Color(tint,opacity),2,true)
		"frost":
			var crystal := PackedVector2Array([origin-Vector2(0,22),origin+Vector2(11,0),origin+Vector2(0,22),origin-Vector2(11,0),origin-Vector2(0,22)])
			canvas.draw_colored_polygon(crystal,Color("568cae",opacity*.65))
			canvas.draw_polyline(crystal,Color("d7f5ff",opacity),1.8,true)
			canvas.draw_line(origin-Vector2(0,17),origin+Vector2(0,17),Color(tint,opacity),1.2,true)
		"naval":
			canvas.draw_arc(origin,size,0.0,TAU,24,Color(tint,opacity),2.2,true)
			for index in range(4):
				var spoke := Vector2.from_angle(index*PI*.5)
				canvas.draw_line(origin+spoke*8,origin+spoke*19,Color(tint,opacity),2.5,true)
		"flame":
			var seal := PackedVector2Array()
			for index in range(6):seal.append(origin+Vector2.from_angle(phase+index*TAU*2.0/5.0)*size)
			canvas.draw_polyline(seal,Color("ffa067",opacity),2.0,true)
			canvas.draw_arc(origin,size+5,0,TAU,32,Color("e67d68",opacity*.73),1.5,true)
			canvas.draw_colored_polygon(PackedVector2Array([origin-Vector2(6,0),origin-Vector2(2,12),origin+Vector2(7,0),origin+Vector2(0,6)]),Color("fff0ba",opacity*.9))
		_:
			var diamond := PackedVector2Array([origin-Vector2(0,size*1.7),origin+Vector2(size*.57,0),origin+Vector2(0,size*1.7),origin-Vector2(size*.57,0),origin-Vector2(0,size*1.7)])
			canvas.draw_colored_polygon(diamond,Color(tint,opacity*.24))
			canvas.draw_polyline(diamond,Color("fff6d8",opacity),1.6,true)
			for wing in [-1.0,1.0]:
				canvas.draw_polyline(PackedVector2Array([origin+Vector2(wing*5,2),origin+Vector2(wing*19,-10),origin+Vector2(wing*12,8)]),Color(tint,opacity*.84),1.6,true)

func _paint_impact_signature(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	var origin: Vector2 = event.position
	var radius := float(event.width)
	var style := str(event.get("style",""))
	match style:
		"water":
			for band in range(3):
				var offset := float(band)*radius*.21
				var lift := float(event.get("age",0))*1.3 if live else 0.0
				canvas.draw_arc(origin-Vector2(0,lift),radius-offset,PI*.1,PI*.9,15,Color("b1edff",opacity*.7),2.2,true)
		"frost":
			for shard in range(5):
				var angle := shard*TAU/5.0
				var direction := Vector2.from_angle(angle)
				var side := direction.orthogonal()
				canvas.draw_colored_polygon(PackedVector2Array([origin+direction*radius,origin+direction*radius*.25+side*6,origin+direction*radius*.2-side*6]),Color("caeeff",opacity*.76))
		"naval":
			canvas.draw_arc(origin,radius*.53,0,TAU,24,Color("f2cd91",opacity),1.4,true)
			for side in [-1.0,1.0]:
				canvas.draw_line(origin+Vector2(float(side)*(radius+5),0),origin+Vector2(float(side)*(radius-8),0),Color("ffe6ba",opacity),2.0,true)
		"flame":
			var points := PackedVector2Array()
			for index in range(6):points.append(origin+Vector2.from_angle(index*TAU*2.0/5.0-PI*.5)*radius*.75)
			canvas.draw_polyline(points,Color("ffd6ad",opacity*.75),2.0,true)

func _paint_tracking_tell(canvas: CanvasItem,event: Dictionary,opacity: float) -> void:
	var aim: Vector2 = event.lock_point
	var light := Color(_accent.lightened(.36),maxf(.45,opacity))
	var phase := float(_elapsed_steps)*.075
	canvas.draw_arc(event.position,24.0,phase,phase+TAU*.78,36,light,2.3,true)
	canvas.draw_arc(aim,20.0,0.0,TAU,36,light,2.0,true)
	for index in range(4):
		var direction := Vector2.from_angle(index*PI*.5)
		canvas.draw_line(aim+direction*13.0,aim+direction*26.0,light,2.2,true)

func _paint_ring(canvas: CanvasItem,origin: Vector2,radius: float,width: float,gap: float,half_gap: float,opacity: float) -> void:
	canvas.draw_arc(origin,radius,gap+half_gap,gap+TAU-half_gap,64,Color(_accent,opacity*.58),width,true)
	canvas.draw_arc(origin,radius,gap+half_gap,gap+TAU-half_gap,64,Color(_accent.lightened(.46),opacity),1.7,true)
	canvas.draw_arc(origin,radius,gap-half_gap,gap+half_gap,24,Color(SAFE_COLOR,opacity*.73),2.2,true)
	for angle in [gap-half_gap,gap+half_gap]:
		var direction := Vector2.from_angle(float(angle))
		canvas.draw_line(origin+direction*(radius-9.0),origin+direction*(radius+9.0),Color(SAFE_COLOR,opacity),2.3,true)
