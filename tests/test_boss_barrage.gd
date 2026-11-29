extends SceneTree

const Barrage = preload("res://scripts/boss_barrage.gd")
const ChallengeRun = preload("res://scripts/boss_challenge_run.gd")
const Trials = preload("res://scripts/boss_trial_patterns.gd")
const Rules = preload("res://scripts/boss_challenge_rules.gd")
const START := Vector2(232,0)
const DURATION := 48.0
var _checks := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(value: bool,label: String) -> void:
	_checks+=1
	if value:return
	_failed+=1
	push_error(label)

func _run() -> void:
	for boss in Barrage.BOSSES:
		for difficulty in range(4):
			var forms := [1,2] if difficulty==3 and boss in ["satan","michael"] else [1]
			for form in forms:
				var label := "%s/%d/%d"%[boss,difficulty,form]
				var base := _timeline(boss,difficulty,form,60)
				_expect(base==_timeline(boss,difficulty,form,30) and base==_timeline(boss,difficulty,form,120),label+" fixed timestep 30/60/120fps")
				_test_round(boss,difficulty,form,label)
				for fraction in [.90,.60,.30]:
					for radius in [232.0,443.0]:
						for heading in range(4):
							var position := Vector2.from_angle(heading*PI*.5)*float(radius)
							_expect(_has_walking_route(boss,difficulty,form,position,fraction),
								label+" walking route at %.2f, distance %.0f and heading %d"%[fraction,radius,heading])
	_test_geometry()
	_test_cover_impacts()
	_test_moving_emitter()
	_test_tracking_beam()
	_test_signature_warnings()
	_test_catastrophe()
	_test_cast_tempo()
	_test_random_order()
	_test_trials()
	_test_varied_geometry_and_fury()
	print("BOSS_BARRAGE %d checks / %d failures"%[_checks,_failed])
	quit(0 if _failed==0 else 1)

func _timeline(boss: String,difficulty: int,form: int,fps: int) -> Array:
	var barrage := Barrage.new()
	barrage.setup(boss,difficulty,Vector2.ZERO,490.0)
	var trace := []
	var dealt := 0.0
	for frame in range(int(DURATION*fps)):
		var step := barrage.tick(1.0/float(fps),START,0.25,form)
		for hit in step.hits:dealt+=float(hit.damage)
		if frame%fps==fps-1:
			trace.append([step.action,step.recovering,barrage._elapsed_steps,barrage._bullets.size(),barrage._hazards.size(),snappedf(dealt,0.001)])
	return trace

func _has_walking_route(boss: String,difficulty: int,form: int,position: Vector2,fraction: float) -> bool:
	var start := Barrage.new()
	start.setup(boss,difficulty,Vector2.ZERO,490.0)
	start.reset_form(form)
	start._recovery=0
	var emitter := Vector2.ZERO if difficulty==0 else Vector2(90,-60)
	if difficulty==3:return _walk_round_with_turns(start,position,fraction,emitter)
	return _walk_round(start,position,fraction,emitter)

func _walk_round_with_turns(initial: RefCounted,start: Vector2,fraction: float,boss_position: Vector2) -> bool:
	# Overlapping casts can need more than one change of direction.
	for preferred_radius in [235.0,310.0,155.0]:
		var barrage := _copy(initial)
		var position := start
		var emitter := boss_position
		var move := Vector2.ZERO
		for frame in range(3600):
			if frame%10==0:
				var best := _trial_forecast(barrage,position,emitter,move,fraction,preferred_radius)
				if best>1.0:
					var options := [Vector2.ZERO]
					for heading in range(16):options.append(Vector2.from_angle(TAU*float(heading)/16.0))
					if barrage.catastrophe_active():
						var shelter: Dictionary = barrage._events[0] if not barrage._events.is_empty() else barrage._hazards[0]
						options.append(position.direction_to(shelter.position))
					for direction: Vector2 in options:
						var score := _trial_forecast(barrage,position,emitter,direction,fraction,preferred_radius)
						if score<best:
							best=score
							move=direction
			position=_walk_position(position,move*140.0*Barrage.STEP,emitter)
			var step: Dictionary = barrage.tick(Barrage.STEP,position,fraction,barrage._form,Vector2.INF,0,emitter)
			if Vector2(step.boss_motion).is_finite():emitter=step.boss_motion
			if not step.hits.is_empty():break
			if barrage._attack_index>=barrage.attack_count():return true
	return false

func _walk_round(initial: RefCounted,position: Vector2,fraction: float,emitter: Vector2) -> bool:
	# Search normal-walk lines at 22.5° increments, with a turn at each cast.
	# Carry the resulting attack state forward through a complete round.
	if initial._attack_index>=initial.attack_count():return true
	var attack: int = initial._attack_index
	var vortex: bool = initial._boss=="breaker" and initial._attack_order[attack%initial.attack_count()]==2
	for choice in range(85 if vortex else 17):
		var direction := choice%17
		var strategy := int(choice/17)
		var hold := 151 if strategy==1 else 0
		var pause_at := 590 if strategy<2 else 28+(strategy-2)*13
		var velocity := Vector2.ZERO if direction==16 else Vector2.from_angle(TAU*direction/16.0)*140.0
		var current := position
		var current_emitter := emitter
		var barrage := _copy(initial)
		for step_index in range(590):
			var elapsed: int = barrage._elapsed_steps
			var move := velocity if elapsed>=hold and elapsed<pause_at else Vector2.ZERO
			if strategy>=2 and elapsed>=151:
				var eye := Vector2.INF
				for event: Dictionary in barrage._events:
					if event.get("kind")=="blast":eye=event.position
				if eye.is_finite():move=eye.direction_to(current)*140.0
			current=_walk_position(current,move*Barrage.STEP,current_emitter)
			var step: Dictionary = barrage.tick(Barrage.STEP,current,fraction,barrage._form,Vector2.INF,0,current_emitter)
			if Vector2(step.boss_motion).is_finite():current_emitter=step.boss_motion
			if not step.hits.is_empty():break
			if barrage._attack_index!=attack:
				if _walk_round(barrage,current,fraction,current_emitter):return true
				break
	return false

func _copy(original: RefCounted) -> RefCounted:
	var result := Barrage.new()
	for key in ["_boss","_difficulty","_center","_emitter","_frame_emitter","_radius","_accent","_form","_attack_index","_elapsed_steps","_duration","_recovery","_pause","_trial","_attack_name","_accumulator","_frame_player","_step_player","_casts_until_combo","_combo_active","_attack_order","_previous_attack","enraged","_locked_displacement"]:
		result.set(key,original.get(key))
	result.trial_rng.seed=original.trial_rng.seed
	result.trial_rng.state=original.trial_rng.state
	result._attack_rng.state=original._attack_rng.state
	result._order_rng.state=original._order_rng.state
	result._bullets=original._bullets.duplicate(true)
	result._hazards=original._hazards.duplicate(true)
	result._events=original._events.duplicate(true)
	return result

func _walk_position(position: Vector2,motion: Vector2,emitter: Vector2) -> Vector2:
	var destination := (position+motion).limit_length(478.0)
	var relative := destination-emitter
	if relative.length_squared()<ChallengeRun.BOSS_BODY_RADIUS*ChallengeRun.BOSS_BODY_RADIUS:
		destination=emitter+(Vector2.DOWN if relative.is_zero_approx() else relative.normalized())*ChallengeRun.BOSS_BODY_RADIUS
	return destination.limit_length(478.0)

func _test_round(boss: String,difficulty: int,form: int,label: String) -> void:
	var barrage := Barrage.new()
	barrage.setup(boss,difficulty,Vector2.ZERO,490.0)
	barrage.reset_form(form)
	barrage._recovery=0
	var names: Array[String] = []
	var pauses := true
	var previous_attack := 0
	for frame in range(3600):
		var result := barrage.tick(Barrage.STEP,START,.30,form)
		if result.recovering:break
		if not names.has(result.action):names.append(result.action)
		if barrage._attack_index!=previous_attack:
			pauses=pauses and barrage._pause==Barrage.cast_pause(difficulty,.30)
			previous_attack=barrage._attack_index
	var expected: Array = []
	for attack: int in Rules.ATTACK_POOLS[difficulty]:
		expected.append(Barrage.BOSSES[boss].names[attack])
	names=names.filter(func(label: String) -> bool:return not label.begins_with("连携 · "))
	names.sort()
	expected.sort()
	_expect(names==expected,label+" uses every skill available at this difficulty")
	_expect(pauses,label+" inter-cast pauses match the current health stage")
	var recovery_steps := 0
	var quiet := true
	while barrage._recovery>0:
		var recovery := barrage.tick(Barrage.STEP,START,.30,form)
		quiet=quiet and recovery.heavy_attacks.is_empty() and recovery.hits.is_empty()
		recovery_steps+=1
	_expect(quiet and recovery_steps==int(Barrage.RECOVERY_STEPS[difficulty]),label+" complete short recovery without incoming attacks")

func _test_geometry() -> void:
	_expect(Barrage._swept_collision(Vector2(-80,0),Vector2(80,0),11.0),"a fast bullet cannot tunnel through the player")
	_expect(not Barrage._swept_collision(Vector2(-80,12),Vector2(80,12),11.0),"a parallel near miss stays clear")
	var barrage := Barrage.new()
	barrage.setup("satan",3,Vector2.ZERO,490.0)
	barrage._recovery=0
	barrage._elapsed_steps=1
	barrage._duration=120
	for x in [-1.0,0.0,1.0]:
		barrage._bullets.append({"position":Vector2(x,0),"velocity":Vector2.ZERO,"radius":4.5,"slow":0.0})
	var result: Dictionary = barrage.tick(1.0/30.0,START,0.20,1,Vector2.ZERO,2)
	_expect(result.decoy_hits==2 and barrage._bullets.size()==1,"decoy budget applies across fixed substeps")
	barrage._blast(2,Vector2.ZERO,37.0)
	barrage.clear_near(Vector2.ZERO,80.0)
	_expect(barrage._bullets.is_empty() and barrage._events.size()==1,"breaking the shield clears bullets and preserves telegraphed heavy attacks")
	barrage.tick(1.0/60.0,START,0.2,2)
	_expect(barrage._events.is_empty() and barrage._hazards.is_empty(),"a phase change clears the first form's scheduled and live attacks")

func _test_cover_impacts() -> void:
	var callback_hits := [0]
	for scenario in [[.10,Vector2(-25,0),0,0],[.40,Vector2(-25,0),1,0],[.80,Vector2.INF,0,1],[INF,Vector2.INF,0,1]]:
		var barrage := Barrage.new()
		barrage.setup("captain",1,Vector2.ZERO,490.0)
		barrage._recovery=0
		barrage._elapsed_steps=1
		barrage._duration=90
		barrage._bullets.append({"position":Vector2(-80,0),"velocity":Vector2(9600,0),"radius":4.5,"slow":0.0})
		var result := barrage.tick(Barrage.STEP,Vector2(25,0),.90,1,scenario[1],1,Vector2.ZERO,
			func(from: Vector2,to: Vector2,radius: float) -> float:
				if from.is_equal_approx(Vector2(-80,0)) and to.is_equal_approx(Vector2(80,0)) and is_equal_approx(radius,4.5):callback_hits[0]+=1
				return scenario[0])
		_expect(result.decoy_hits==scenario[2] and result.hits.size()==scenario[3] and barrage._bullets.is_empty(),"ordinary bullet resolves the first impact at %.2f"%[scenario[0]])
	_expect(callback_hits[0]==4,"cover receives the physical bullet radius and swept segment")

func _test_moving_emitter() -> void:
	var emitter := Vector2(100,-50)
	for difficulty in [0,1]:
		var barrage := Barrage.new()
		barrage.setup("breaker",difficulty,Vector2.ZERO,490.0)
		barrage._attack_order[0]=0
		barrage._recovery=0
		barrage.tick(Barrage.STEP,START,.90,1,Vector2.INF,0,emitter)
		var warning: Dictionary = barrage._events.front()
		var expected := Vector2.ZERO if difficulty==0 else emitter
		var center_nozzle: Vector2 = warning.positions[1]
		_expect(center_nozzle.is_equal_approx(expected+expected.direction_to(START)*32.0),
			"moving boss casts from their live position on normal difficulty and up")

func _test_tracking_beam() -> void:
	var barrage := Barrage.new()
	barrage.setup("michael",3,Vector2.ZERO,490.0)
	barrage.reset_form(2)
	barrage._recovery=0
	barrage._attack_order[0]=0
	var emitter := Vector2(62,-46)
	var age := 0
	var warnings := 0
	var hits := 0
	var angular_limit_ok := true
	var last_angle := 0.0
	var extent_ok := true
	var turn := 0.0
	var initial_player := emitter+Vector2.RIGHT*279.0
	barrage.tick(Barrage.STEP,initial_player,.27,2,Vector2.INF,0,emitter)
	var evade := -signf(float(barrage._events.front().angle))
	warnings=1
	for frame in range(1,250):
		var player := emitter+Vector2.from_angle(evade*float(frame)*Barrage.STEP*.48)*279.0
		var result := barrage.tick(Barrage.STEP,player,.27,2,Vector2.INF,0,emitter)
		if barrage._attack_index>0:break
		hits+=result.hits.size()
		if result.heavy_attacks.is_empty() and not barrage._events.is_empty():warnings+=1
		for ray in result.heavy_attacks:
			age+=1
			var angle := Vector2(ray.from).direction_to(ray.to).angle()
			if age>1:
				var step_turn := absf(angle_difference(last_angle,angle))
				angular_limit_ok=angular_limit_ok and step_turn<=.431*Barrage.STEP
				turn+=step_turn
			last_angle=angle
			extent_ok=extent_ok and ray.from==emitter and is_equal_approx(Vector2(ray.to).length(),480.0)
	_expect(warnings>=31 and age>=174,"tracking laser is visible before firing and holds almost three seconds")
	_expect(angular_limit_ok and turn>.3 and extent_ok,"active laser follows at a bounded speed and exposes matching terrain geometry")
	_expect(hits==0,"continuous walking can outpace the tracking laser")

func _test_signature_warnings() -> void:
	for boss: String in Barrage.BOSSES:
		for attack: int in Rules.ATTACK_POOLS[3]:
			var barrage := Barrage.new()
			barrage.setup(boss,3,Vector2.ZERO,490.0)
			barrage._recovery=0
			barrage._attack_order[0]=attack
			barrage.tick(Barrage.STEP,START,.35,1,Vector2.INF,0,Vector2(75,30))
			var announced := true
			for event: Dictionary in barrage._events:
				announced=announced and int(event.at)-int(event.get("show_at",0))>=roundi(float(Rules.WARNING[3])/Barrage.STEP)
			_expect(announced and barrage._events.size()>=1,"%s/%d all damage geometry has a full local preview"%[boss,attack])
			_expect(barrage._events.size()<=28,"%s/%d event count stays bounded"%[boss,attack])

func _test_catastrophe() -> void:
	for boss: String in Barrage.BOSSES:
		for difficulty in range(1,4):
			for heading in range(8):
				var start := Vector2.from_angle(TAU*heading/8.0)*443.0
				var barrage := Barrage.new()
				barrage.setup(boss,difficulty,Vector2.ZERO,490.0,heading+9)
				barrage._recovery=0
				barrage._attack_order[0]=7
				barrage.tick(Barrage.STEP,start,.9,1)
				var attack: Dictionary = barrage._events.front()
				var target: Vector2 = attack.position
				var safe := float(attack.width)-Barrage.HIT_RADIUS
				var area := pow(float(attack.width)/490.0,2)
				var walking := start
				var hits := 0
				for step in range(int(attack.at)+int(attack.steps)):
					if walking.distance_to(target)>safe-13.0:walking=walking.move_toward(target,140.0*Barrage.STEP)
					hits+=barrage.tick(Barrage.STEP,walking,.9,1).hits.size()
				var label := "%s/%d edge %d"%[boss,difficulty,heading]
				_expect(area<.20 and hits==0 and walking.distance_to(target)<safe,label+" reaches shelter on foot")
				_expect(barrage._static_collision(attack,start,start) and not barrage._static_collision(attack,target,target),label+" warning agrees with the live damage boundary")

func _test_cast_tempo() -> void:
	for difficulty in range(4):
		var pauses: Array[int] = []
		for fraction: float in [.9,.7,.4,.2]:pauses.append(Barrage.cast_pause(difficulty,fraction))
		var stage_order := pauses[0]>pauses[1] and pauses[1]>pauses[2] and pauses[2]>pauses[3]
		_expect(stage_order and pauses[0]<21 and int(Barrage.RECOVERY_STEPS[difficulty])<49,"difficulty %d has faster casts and keeps a health-based ramp"%difficulty)

func _test_random_order() -> void:
	for difficulty in range(4):
		var orders := {}
		for seed_value in [1,17,53,95,491,881]:
			var barrage := Barrage.new()
			barrage.setup("captain",difficulty,Vector2.ZERO,490.0,seed_value)
			var first := barrage._attack_order
			orders[str(first)] = true
			barrage._previous_attack=first[-1]
			barrage._shuffle_attacks()
			_expect(barrage._attack_order[0]!=first[-1],"new round avoids an immediate repeat")
		_expect(orders.size()>=3,"difficulty %d varies attack order by seed"%difficulty)

func _test_trials() -> void:
	for boss: String in Barrage.BOSSES:
		var trace := _trial_trace(boss,60)
		_expect(trace==_trial_trace(boss,30) and trace==_trial_trace(boss,120),boss+" trial timing and swept outcomes match at 30/60/120fps")
		var barrage := Barrage.new()
		barrage.setup(boss,3,Vector2.ZERO,490.0)
		barrage.start_trial()
		_expect(is_equal_approx(barrage.trial_remaining(),10.0),boss+" trial starts with ten seconds")
		var ordered := true
		var active_steps := 0
		var mobile_steps := 0
		var releases: Dictionary = {}
		for frame in range(Trials.STEPS):
			var result := barrage.tick(Barrage.STEP,START,.50,1)
			active_steps+=1
			if Vector2(result.boss_motion).is_finite():mobile_steps+=1
			var last := -1
			for event: Dictionary in barrage._events:
				if event.get("trial_wave",false):releases[int(event.at)]=true
				ordered=ordered and int(event.at)>barrage._elapsed_steps and int(event.at)>=last
				last=int(event.at)
		_expect(ordered,boss+" dynamically scheduled trial warnings retain chronological release order")
		var expected: Dictionary = {"breaker":18,"frost":12,"captain":9,"satan":9,"michael":9}
		_expect(releases.size()==int(expected[boss]),boss+" completes the intended attack count without a long mid-trial pause")
		var times := releases.keys()
		times.sort()
		var gap := 0
		for index in range(1,times.size()):
			gap=maxi(gap,int(times[index])-int(times[index-1]))
		_expect(gap<=92 and int(times.front())<=67 and int(times.back())>=500,boss+" applies pressure throughout the ten-second phase")
		_expect(active_steps==600 and not barrage._trial and barrage._recovery==Barrage.FURY_ENTRY_STEPS and barrage._events.is_empty() and barrage._hazards.is_empty(),boss+" trial finishes cleanly after exactly 600 fixed steps")
		if boss=="satan":_expect(mobile_steps>60,"Satan's trial moves his physical body through each marked aerial pass")
		for radius: float in [35.0,232.0,443.0]:
			for heading in range(4):
				var position := Vector2.from_angle(heading*PI*.5)*radius
				_expect(_trial_has_walking_route(boss,position),"%s trial allows walking at 140 from radius %.0f heading %d"%[boss,radius,heading])

func _test_varied_geometry_and_fury() -> void:
	for boss: String in Barrage.BOSSES:
		var first := _trial_opening(boss,91)
		_expect(first==_trial_opening(boss,91) and first!=_trial_opening(boss,3271),boss+" varies trial geometry by attempt while replaying a fixed seed")
		var encounter := Barrage.new()
		encounter.setup(boss,3,Vector2.ZERO,490.0,91)
		encounter.start_trial()
		for frame in range(Trials.STEPS+Barrage.FURY_ENTRY_STEPS+1):encounter.tick(Barrage.STEP,START,.48,1)
		_expect(encounter.enraged and encounter._combo_active and "＋" in encounter._attack_name,boss+" follows the trial immediately with its signature pair")
		var first_active := false
		var simultaneous := false
		var pair_length := encounter._duration
		for frame in range(pair_length-1):
			encounter.tick(Barrage.STEP,START,.48,1)
			if not encounter._events.is_empty() and (not encounter._hazards.is_empty() or not encounter._bullets.is_empty()):first_active=true
			if encounter._elapsed_steps>=96 and encounter._hazards.size()+encounter._bullets.size()>1:simultaneous=true
		_expect(first_active and simultaneous,boss+" combo layers real active attacks over later releases")
		if boss in ["satan","michael"]:
			encounter.reset_form(2)
			for frame in range(Barrage.FURY_ENTRY_STEPS+1):encounter.tick(Barrage.STEP,START,.40,2)
			_expect(encounter.enraged and encounter._combo_active,boss+" keeps fury after changing form")

func _trial_opening(boss: String,seed_value: int) -> Array[Dictionary]:
	var barrage := Barrage.new()
	barrage.setup(boss,3,Vector2.ZERO,490.0,seed_value)
	barrage.start_trial()
	barrage.tick(Barrage.STEP,START,.50,1)
	return barrage._events.duplicate(true)

func _trial_trace(boss: String,fps: int) -> Array:
	var barrage := Barrage.new()
	barrage.setup(boss,3,Vector2.ZERO,490.0)
	barrage.start_trial()
	var trace := []
	var dealt := 0.0
	var emitter := Vector2.ZERO
	for frame in range(12*fps):
		var result := barrage.tick(1.0/float(fps),START,.50,1,Vector2.INF,0,emitter)
		for hit: Dictionary in result.hits:dealt+=float(hit.damage)
		if Vector2(result.boss_motion).is_finite():emitter=result.boss_motion
		if frame%fps==fps-1:
			trace.append([result.action,result.trial_active,barrage._elapsed_steps,barrage._recovery,barrage._pause,barrage._events.size(),barrage._hazards.size(),snappedf(dealt,.001)])
	return trace

func _trial_has_walking_route(boss: String,start: Vector2) -> bool:
	# These paths use one ordinary walking input per fixed step, with the same
	# circular arena and physical boss collision used by the game.
	for strategy in range(35):
		var barrage := Barrage.new()
		barrage.setup(boss,3,Vector2.ZERO,490.0)
		barrage.start_trial()
		var position := start
		var emitter := Vector2.ZERO
		var clear := true
		for frame in range(Trials.STEPS):
			var direction := Vector2.ZERO
			if strategy>=1 and strategy<=16:
				direction=Vector2.from_angle(TAU*float(strategy-1)/16.0)
			elif strategy in [17,18]:
				direction=position.normalized().orthogonal()*(1.0 if strategy==17 else -1.0)
			elif strategy>=19:
				var turn := PI*.5*float(frame/115)
				direction=Vector2.from_angle(TAU*float(strategy-19)/16.0+turn)
			position=_walk_position(position,direction*140.0*Barrage.STEP,emitter)
			var result := barrage.tick(Barrage.STEP,position,.50,1,Vector2.INF,0,emitter)
			if Vector2(result.boss_motion).is_finite():emitter=result.boss_motion
			if not result.hits.is_empty():
				clear=false
				break
		if clear and not barrage._trial:return true
	return _adaptive_trial_route(boss,start)

func _adaptive_trial_route(boss: String,start: Vector2) -> bool:
	var barrage := Barrage.new()
	barrage.setup(boss,3,Vector2.ZERO,490.0)
	barrage.start_trial()
	var position := start
	var emitter := Vector2.ZERO
	var chosen := Vector2.ZERO
	for frame in range(Trials.STEPS):
		if frame%8==0:
			var best_score := INF
			for choice in range(17):
				var direction := Vector2.ZERO if choice==16 else Vector2.from_angle(TAU*float(choice)/16.0)
				var score := _trial_forecast(barrage,position,emitter,direction)
				if score<best_score:
					best_score=score
					chosen=direction
		position=_walk_position(position,chosen*140.0*Barrage.STEP,emitter)
		var result: Dictionary = barrage.tick(Barrage.STEP,position,.50,1,Vector2.INF,0,emitter)
		if Vector2(result.boss_motion).is_finite():emitter=result.boss_motion
		if not result.hits.is_empty():return false
	return not barrage._trial

func _trial_forecast(initial: RefCounted,start: Vector2,boss: Vector2,direction: Vector2,fraction: float=.50,preferred_radius: float=235.0) -> float:
	var barrage := _copy(initial)
	var position := start
	var emitter := boss
	for frame in range(72):
		position=_walk_position(position,direction*140.0*Barrage.STEP,emitter)
		var result: Dictionary = barrage.tick(Barrage.STEP,position,fraction,barrage._form,Vector2.INF,0,emitter)
		if Vector2(result.boss_motion).is_finite():emitter=result.boss_motion
		if not result.hits.is_empty():return 100000.0+float(72-frame)*1000.0
		if initial._trial and not barrage._trial:break
	# Prefer a still safe response and preserve room to dodge the next warning.
	return direction.length()*2.0+absf(position.length()-preferred_radius)*.015
