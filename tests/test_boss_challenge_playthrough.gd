extends SceneTree
## End-to-end timed fights with the real reload, damage and movement paths.

const Barrage = preload("res://scripts/boss_barrage.gd")
const Rules = preload("res://scripts/boss_challenge_rules.gd")
const Adds = preload("res://scripts/boss_reinforcements.gd")
const STEP := Barrage.STEP
const ENCOUNTER_SEED := 17
const PREDICTION := 1.36
const SAMPLE_INTERVAL := .08
const SCENARIOS := [
	{"role":"medic","boss":"frost","tier":1,"kit":"standard","slot":"weapon","distance":162.0},
	{"role":"weichong","boss":"satan","tier":0,"kit":"precision","slot":"weapon","distance":234.0},
	{"role":"monkey","boss":"breaker","tier":0,"kit":"close","slot":"secondary","distance":59.0},
	{"role":"dualgun","boss":"captain","tier":2,"kit":"standard","slot":"weapon","distance":235.0},
	{"role":"xuanwu","boss":"michael","tier":3,"kit":"standard","slot":"weapon","distance":182.0},
]

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks+=1
	if condition:return
	failures+=1
	push_error(description)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-challenge-playthrough-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"首领实战验收").is_empty(),"isolated test profile")
	game.state.skills={"health":15,"stamina":7,"speed":9,"recovery":9,"carry":7}
	for scenario: Dictionary in SCENARIOS:
		if "--all-bosses" in OS.get_cmdline_user_args():
			for tier in range(4):
				var full_scenario := scenario.duplicate()
				full_scenario.tier=tier
				await play(full_scenario)
		else:await play(scenario)
	if "--fresh-extreme" in OS.get_cmdline_user_args():
		game.state.skills={}
		for scenario: Dictionary in SCENARIOS:
			var fresh := scenario.duplicate()
			fresh.tier=3
			fresh.role="medic"
			fresh.kit="standard"
			fresh.slot="weapon"
			fresh.distance=232.0
			fresh.fresh=true
			await play(fresh)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("BOSS_CHALLENGE_PLAYTHROUGH %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func play(scenario: Dictionary) -> void:
	var role: String=scenario.role
	var fresh := bool(scenario.get("fresh",false))
	game.operators.talents[role]={"skill":0,"stats":[]} if fresh else {"skill":3,"stats":[0,1,2,3]}
	check(game.select_operator(role),"select "+role)
	var inventory_before: Dictionary=game.state.serialize()
	var coins_before: int=game.expedition.credits
	var material := Rules.reward_item(scenario.boss,scenario.tier)
	var rewards_before := count_material(material)
	var entered: bool=game.start_boss_challenge(scenario.boss,scenario.tier,scenario.kit)
	check(entered,"enter "+scenario.boss)
	if not entered:return
	game.hud.close_panels()
	game.paused=false
	game.focus_paused=false
	if scenario.slot!="weapon":game.select_weapon_slot(scenario.slot)
	var fight=game.boss_challenge_run
	fight.barrage.setup(scenario.boss,scenario.tier,fight.center,fight.RADIUS,ENCOUNTER_SEED)
	var boss: Dictionary=fight.target
	var center: Vector2=fight.center
	var walk_speed: float=140.0*game.state.move_speed()
	check(game.state.health==game.state.max_health() and game.state.stamina==game.state.max_stamina() and (is_equal_approx(walk_speed,140.0) if fresh else walk_speed>140.0),"field stats use the current profile growth")
	var motion := Vector2.ZERO
	var time := 0.0
	var health: float=game.state.health
	var injuries := 0
	var casts := 0
	var trial_segments := 0
	var trial_ticks := 0
	var was_in_trial := false
	var second_form := false
	var second_form_travel := 0.0
	var moves_seen := {}

	# Walk by default and spend stamina only on an urgent dodge. Ranged loadouts fire for six seconds
	# of each twelve-second interval to simulate time spent focusing on dodging.
	# The melee run uses every opportunity to attack at its weapon's real reach.
	for frame in range(ceili(fight.time_left()/STEP)+1):
		if not fight.active or fight.pending_victory:break
		if fight.action in Barrage.BOSSES[scenario.boss].names:moves_seen[fight.action]=true
		if fight.in_trial:
			trial_ticks+=1
			if not was_in_trial:trial_segments+=1
		was_in_trial=fight.in_trial
		if int(fight.target.boss_form)==2:second_form=true
		if frame%18==0 and time>2.0 and casts<3 and (int(game.operators.info().charges)>0):
			if cast_skill(role,center):casts+=1
		if game.state.health<=game.state.max_health()*.5 and fight.heal_available and fight.heal_remaining==0.0 and fight.recovering:
			game._quick_use("medical")
		if frame%8==0:motion=choose_motion(fight,game.player_pos,scenario.distance,walk_speed)
		var stamina_before: float=game.state.stamina
		var sprint := motion.length()>walk_speed+.1 and stamina_before>4.0
		if motion.length()>walk_speed+.1 and not sprint:motion=motion.limit_length(walk_speed)
		var next: Vector2=game._move(game.player_pos,motion*STEP*fight.movement_scale(),12)
		if second_form:second_form_travel+=next.distance_to(game.player_pos)
		game.player_pos=next
		game._tick_game(STEP)
		if not fight.active:break
		if sprint:
			game.state.stamina=stamina_before
			game.state.tick(STEP,true)
		if game.state.health<health:injuries+=1
		health=game.state.health
		if not fight.in_trial and (scenario.slot=="secondary" or fmod(time,12.0)<6.0):
			game.player_facing=game.player_pos.direction_to(attack_target(fight))
			game._attack()
		time+=STEP

	if fight.pending_victory:
		await process_frame
		await process_frame
	var result: Dictionary=fight.current_result()
	check(bool(result.get("success",false)),role+" defeats the live "+scenario.boss+" encounter")
	check(not moves_seen.is_empty(),role+" faces regular attacks before clearing the encounter")
	var expected_trials := Rules.trial_thresholds(scenario.tier).size()
	check(trial_segments==expected_trials and trial_ticks==expected_trials*600,"live fight clears every survival stage for its tier")
	if fresh:check(game.state.skills.is_empty(),"fresh profile uses no stat growth")
	var skill_cooldown: float=game.operators.info().cooldown_total
	var available_casts := mini(3,1+floori(maxf(0.0,time-2.4)/skill_cooldown))
	check(casts>=available_casts and casts<=3,role+" uses its skill whenever the cooldown allows")
	if scenario.boss=="michael" and scenario.tier==3:
		check(second_form and second_form_travel>50.0,"the player repositions during Michael's second form")
	# Warehouse rewards allocate item IDs. Compare all pre-existing state,
	# including the expedition wallet, independently of those allocations.
	inventory_before.next_uid+=2 if scenario.tier==3 else 1
	var inventory_after: Dictionary=game.state.serialize()
	var changed_fields: Array=[]
	for key: String in inventory_before:
		if inventory_before[key]!=inventory_after.get(key):changed_fields.append(key)
	check(changed_fields.is_empty() and game.expedition.credits==coins_before,role+" restores official state and wallet · "+str(changed_fields))
	check(count_material(material)==rewards_before+Rules.reward_count(scenario.tier),role+" receives exactly the proper reward")
	check(result.get("saved",false),role+" persists the encounter result")
	var history_count: int=game.expedition.history.size()
	var reward_count := count_material(material)
	fight.stop("重复结束验收",false)
	check(not fight.note_victory(boss) and game.state.serialize()==inventory_after and game.expedition.history.size()==history_count and count_material(material)==reward_count,"repeated challenge finish preserves restored state and single reward")
	print("CHALLENGE_LIVE %s / %s / %d | %d s | %d hits | %d casts | phase %s"%[
		role,scenario.boss,scenario.tier,roundi(time),injuries,casts,second_form,
	])
	if fight.active:fight.stop("结束实战验收")

func cast_skill(role: String,center: Vector2) -> bool:
	if role!="weichong":return game.use_operator_skill()
	var offset: Vector2=game.player_pos-center
	return game.operators.begin_blink_aim() and game.operators.release_blink_aim(offset.orthogonal())

func count_material(id: String) -> int:
	var count := 0
	for item: Dictionary in game.expedition.warehouse:
		if item.id==id:count+=int(item.qty)
	return count

func attack_target(fight) -> Vector2:
	var origin: Vector2 = game.player_pos
	var closest: Vector2 = fight.target.pos
	var reach := minf(270.0,float(game.player_weapon_stats().range)*.91)
	for unit: Dictionary in fight.reinforcements.units:
		if unit.health<=0.0:
			continue
		var distance := origin.distance_to(unit.pos)
		if distance<reach and not is_finite(fight.shot_obstruction(origin,unit.pos,2.0)):
			closest=unit.pos
			reach=distance
	return closest

func choose_motion(fight,origin: Vector2,distance: float,walk_speed: float) -> Vector2:
	var threats := visible_threats(fight.barrage)
	for unit: Dictionary in fight.reinforcements.units:
		var warned := float(unit.windup)
		if fight.barrage.catastrophe_active() or unit.health<=0 or warned<=0:continue
		if unit.ranged:
			append_bullet(threats,unit.pos,Vector2(unit.lock_dir)*Adds.RANGED_SPEED,4.0,warned)
		else:
			threats.append({"kind":"blast","start":maxf(0.0,warned-SAMPLE_INTERVAL*.5),"end":warned+SAMPLE_INTERVAL*.5,
				"position":unit.pos,"width":Adds.MELEE_REACH+9.0})
	var boss_position: Vector2=fight.target.pos
	var scale: float=fight.movement_scale()
	var options: Array[Vector2]=[Vector2.ZERO]
	for index in range(16):options.append(Vector2.from_angle(index*TAU/16.0)*walk_speed)
	var inward := origin.direction_to(boss_position)
	options.append(inward*walk_speed)
	options.append(-inward*walk_speed)
	if fight.barrage.catastrophe_active():
		var incoming: Dictionary = fight.barrage._events.front() if not fight.barrage._events.is_empty() else fight.barrage._hazards.front()
		options.append(origin.direction_to(incoming.position)*walk_speed)
	var best := Vector2.ZERO
	var best_score := INF
	for motion in options:
		var score := score_motion(fight,origin,boss_position,distance,motion*scale,threats,false)
		if score<best_score:
			best_score=score
			best=motion
	if best_score>90.0 and game.state.stamina>12.0:
		for motion in options:
			if motion.is_zero_approx():continue
			var score := score_motion(fight,origin,boss_position,distance,motion*scale,threats,true)
			if score<best_score:
				best_score=score
				best=motion*1.65
	return best

func score_motion(fight,origin: Vector2,boss_position: Vector2,distance: float,velocity: Vector2,threats: Array[Dictionary],sprint: bool) -> float:
	var score := 3.0 if sprint else -.10 if velocity.is_zero_approx() else 0.0
	var point := origin
	var stride := velocity*SAMPLE_INTERVAL
	for sample in range(1,1+roundi(PREDICTION/SAMPLE_INTERVAL)):
		var time := sample*SAMPLE_INTERVAL
		point=game._move(point,stride*(1.65 if sprint and time<=.32 else 1.0),12)
		score+=absf(point.distance_to(boss_position)-distance)*.002
		if is_finite(fight.shot_obstruction(point,boss_position)):score+=.65
		for threat: Dictionary in threats:
			if time<threat.start or time>threat.end:continue
			var margin := clearance(threat,point,time,fight.difficulty)
			if margin<0.0:score+=100.0-margin*2.0+(PREDICTION-time)*70.0
			elif margin<16.0:score+=(16.0-margin)*.22
	return score

func visible_threats(barrage) -> Array[Dictionary]:
	var threats: Array[Dictionary]=[]
	for bullet: Dictionary in barrage._bullets:
		append_bullet(threats,bullet.position,bullet.velocity,float(bullet.radius),0.0)
	for hazard: Dictionary in barrage._hazards:
		if not hazard.hit:append_hazard(threats,hazard,-float(hazard.age)*STEP)
	for event: Dictionary in barrage._events:
		var start := float(event.at-barrage._elapsed_steps)*STEP
		if start>PREDICTION or int(event.get("show_at",0))>barrage._elapsed_steps:continue
		if event.kind=="volley":
			for index in event.positions.size():
				var radius := (5.5 if event.slow>0 else 4.5)+float(event.get("bullet_bonus",0.0))
				append_bullet(threats,event.positions[index],event.velocities[index],radius,start)
		else:append_hazard(threats,event,start)
	return threats

func append_bullet(threats: Array[Dictionary],position: Vector2,velocity: Vector2,radius: float,start: float) -> void:
	threats.append({"kind":"bullet","start":start,"end":PREDICTION,"position":position,
		"velocity":velocity,"width":radius+Barrage.HIT_RADIUS})

func append_hazard(threats: Array[Dictionary],hazard: Dictionary,start: float) -> void:
	var threat := hazard.duplicate()
	threat.start=start
	threat.end=PREDICTION if hazard.kind=="ring" else start+float(hazard.steps)*STEP
	threat.width=float(hazard.width)+(-Barrage.HIT_RADIUS if hazard.kind=="catastrophe" else Barrage.HIT_RADIUS)
	threats.append(threat)

func clearance(threat: Dictionary,point: Vector2,time: float,difficulty: int) -> float:
	match threat.kind:
		"bullet":
			var position: Vector2=threat.position+threat.velocity*(time-threat.start)
			return point.distance_to(position)-threat.width
		"beam":
			var travel := time-maxf(0.0,float(threat.start))
			var shift: Vector2=threat.get("velocity",Vector2.ZERO)*travel
			var start: Vector2=threat.from+shift
			var end: Vector2=threat.to+shift
			if threat.has("spin"):
				var origin: Vector2=threat.position
				var angle := float(threat.spin)*(time-maxf(0.0,float(threat.get("preview_delay",0.0))))
				start=origin+(start-origin).rotated(angle)
				end=origin+(end-origin).rotated(angle)
			return point.distance_to(Geometry2D.get_closest_point_to_segment(point,start,end))-threat.width
		"blast":
			var distance := point.distance_to(threat.position)
			var clearance_to_inside := float(threat.get("inner_radius",0.0))-Barrage.HIT_RADIUS-distance
			return maxf(distance-float(threat.width),clearance_to_inside)
		"catastrophe":
			return float(threat.width)-point.distance_to(threat.position)
		"boss_move":
			var progress := (time-float(threat.start))/maxf(STEP,float(threat.end)-float(threat.start))
			return point.distance_to(Vector2(threat.from).lerp(threat.to,progress))-threat.width
		"seeker":
			return point.distance_to(Vector2(threat.position)+Vector2(threat.velocity)*(time-maxf(0.0,threat.start)))-threat.width
		"summon":
			var placed := Vector2(threat.position).move_toward(threat.target,float(threat.speed)*(time-maxf(0.0,threat.start)))
			return point.distance_to(placed)-threat.width
		"ring":
			var offset: Vector2=point-threat.position
			if absf(wrapf(offset.angle()-float(threat.gap),-PI,PI))<float(threat.half_gap):return INF
			var radius := 38.0+(time-float(threat.start))*float(Barrage.SPEED[difficulty])*1.38
			return absf(offset.length()-radius)-threat.width
	return INF
