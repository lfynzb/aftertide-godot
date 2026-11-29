extends Node2D

const Rules=preload("res://scripts/boss_challenge_rules.gd")
const Loadout=preload("res://scripts/boss_challenge_loadout.gd")
const Barrage=preload("res://scripts/boss_barrage.gd")
const Arena=preload("res://scripts/boss_challenge_arena.gd")
const Reinforcements=preload("res://scripts/boss_reinforcements.gd")
const RADIUS := 490.0
const CENTER := Vector2(1200,1200)
const BOSS_BODY_RADIUS := 34.0
const CAMERA_FIELD := Vector2(760.0,540.0)
const BOSS_ARROW_FONT := preload("res://assets/NotoSansCJKsc-Regular.otf")
const RAID_CONTEXT := [
	"raid_tier","raid_depth","raid_elapsed","raid_five_minutes_warned",
	"raid_relay_active","raid_entry_value","raid_entry_value_known","raid_entry_fee","raid_insurance",
	"extraction_target_id","extraction_point","extraction_progress","extraction_points",
	"extracting","player_pos","player_facing","active_container","active_chest","paused","focus_paused",
	"zombies","projectiles","drops","corpses","effects","moving","sprinting","cooldown","reload_timer","reload_uid",
	"hurt_timer","attack_anim","hit_marker_timer","hit_marker_kill","damage_feedback_timer","interaction_hint",
	"last_hit_direction","shield_feedback","autosave_timer","focus_input_grace",
]
const LOADOUT_CONTEXT := [
	"inventory","equipped","active_weapon_slot","health","stamina","shield","shield_recharge_delay",
	"buffs","auto_organize","_next_uid",
]

var game: Node
var active := false
var center := Vector2(INF,INF)
var boss_id := ""
var difficulty := 0
var pending_victory := false
var in_trial := false
var completed_trials := 0
var entry: Dictionary = {}
var result: Dictionary = {}
var target_id := ""
var run_id := ""
var kit := ""
var target: Dictionary = {}
var arena: Node2D
var barrage = Barrage.new()
var reinforcements = Reinforcements.new()
var action := ""
var recovering := false
var repositioning := false
var hit_grace := 0.0
var slow_remaining := 0.0
var heal_available := true
var heal_remaining := 0.0
var blink_sequence := 0
var boss_orbit := 1.0

func _ready() -> void:
	z_index=9
	arena=Arena.new()
	arena.top_level=true
	arena.z_as_relative=false
	add_child(arena)
	arena.hide()

func start(id: String,index: int,choice: String="") -> bool:
	if active or not Rules.accepts(id,index) or game.tutorial_active() or not game.session_started or not game._base_ready():return false
	if game.coop.active():return false
	if choice.is_empty():
		choice=Loadout.DEFAULT
	if not Loadout.PRESETS.has(choice):
		game.hud.notify("请选择有效的挑战配装。")
		return false
	if not game.save_game(false):
		game.hud.notify("无法保留当前旅程，挑战尚未开始。")
		return false
	# The challenge replaces these collections, leaving their original entries intact for restoration.
	entry={"state":{},"operators":game.operators.serialize(),"rng_state":game.rng.state,
		"camera_position":game.camera.position,"camera_zoom":game.camera.zoom}
	for key in LOADOUT_CONTEXT:entry.state[key]=game.state.get(key)
	for key in RAID_CONTEXT:
		entry[key]=game.get(key)
	active=true
	boss_id=id
	difficulty=index
	kit=choice
	pending_victory=false
	in_trial=false
	completed_trials=0
	result={}
	center=CENTER
	heal_available=true
	heal_remaining=0.0
	hit_grace=0.0
	slow_remaining=0.0
	action="准备"
	recovering=true
	repositioning=true
	boss_orbit=1.0
	run_id="challenge_%d_%d"%[int(Time.get_unix_time_from_system()*1000000.0),Time.get_ticks_usec()]
	game.raid_tier=Rules.RAIDS[index]
	game.raid_depth=0
	game.raid_elapsed=0.0
	game.raid_five_minutes_warned=false
	game.extraction_points=[]
	game.extraction_point=Vector2(INF,INF)
	game.extraction_target_id=""
	game.extracting=false
	game.raid_relay_active=false
	game.extraction_progress=0.0
	game.active_chest=-1
	game.active_container=""
	game.raid_entry_value=0
	game.raid_entry_value_known=false
	game.raid_entry_fee=0
	game.raid_insurance={}
	target_id=run_id+"_"+boss_id
	var boss_health := total_health()*.60 if Rules.two_forms(boss_id,difficulty) else total_health()
	target={"id":target_id,"kind":"boss","boss_variant":boss_id,"pos":center,"facing":Vector2.DOWN,
		"home":center,"alert":10.0,"health":boss_health,"max_health":boss_health,"phase":0.0,
		"boss_form":1,"boss_rebirth":0.0,"shield":0.0,"shield_max":0.0}
	game.zombies=[target]
	reinforcements.setup(difficulty)
	for field in ["projectiles","drops","corpses","effects"]:game.set(field,[])
	game.player_pos=center+Vector2(0,232)
	game.player_facing=game.player_pos.direction_to(center)
	arena.configure(zone(),center,RADIUS)
	barrage.setup(boss_id,difficulty,center,RADIUS,hash(run_id))
	game.world.hide()
	game.fire_light.hide()
	update_camera()
	game.in_raid=true
	Loadout.equip(game.state,kit)
	game.cooldown=0.0
	game.reload_timer=0.0
	game.reload_uid=""
	game.attack_anim=0.0
	game.hit_marker_timer=0.0
	game.moving=false
	game.sprinting=false
	game.hurt_timer=0.0
	game.damage_feedback_timer=0.0
	game.operators.reset_combat()
	blink_sequence=0
	game._update_interaction()
	game.paused=false
	game.focus_paused=false
	game.focus_input_grace=0.15
	game.hud.close_panels()
	queue_redraw()
	game.hud.notify("首领挑战 · "+str(RaidCatalog.boss_profile(id).name))
	return true

func move_player(origin: Vector2,delta: Vector2,body_radius: float) -> Vector2:
	var steps := maxi(1,ceili(delta.length()/8.0))
	var step := delta/float(steps)
	var result := origin
	for index in range(steps):
		var next := _clamp_player(result+step,body_radius)
		if not is_finite(arena.cover_hit_fraction(result,next,body_radius)):
			result=next
			continue
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			next=_clamp_player(result+step*axis,body_radius)
			if not is_finite(arena.cover_hit_fraction(result,next,body_radius)):result=next
	return result

func _clamp_player(destination: Vector2,body_radius: float) -> Vector2:
	if not intangible_boss():
		var emitter: Vector2 = target.pos
		var from_boss := destination-emitter
		if from_boss.length_squared()<BOSS_BODY_RADIUS*BOSS_BODY_RADIUS:
			destination=emitter+(Vector2.DOWN if from_boss.is_zero_approx() else from_boss.normalized())*BOSS_BODY_RADIUS
	return center+(destination-center).limit_length(RADIUS-body_radius)

func is_open_at(point: Vector2,clearance: float) -> bool:
	var limit := RADIUS-clearance
	return center.distance_squared_to(point)<=limit*limit and not is_finite(arena.cover_hit_fraction(point,point,clearance))

func shot_obstruction(start: Vector2,end: Vector2,clearance: float=0.0) -> float:
	var first: float = arena.cover_hit_fraction(start,end,clearance)
	var limit := RADIUS-clearance
	if center.distance_squared_to(end)<=limit*limit:return first
	var along := start.direction_to(end)
	var offset := start-center
	var projection := offset.dot(along)
	var reach := -projection+sqrt(maxf(0.0,projection*projection+limit*limit-offset.length_squared()))
	return minf(first,clampf(reach/maxf(.001,start.distance_to(end)),0.0,1.0))

func _reposition_boss(delta: float) -> void:
	if difficulty==0 or not repositioning or in_trial:return
	var origin: Vector2 = target.pos
	var radial := center.direction_to(game.player_pos)
	if radial.is_zero_approx():radial=Vector2.DOWN
	var destination := center+radial.rotated(boss_orbit*.62)*126.0
	var next := origin.move_toward(destination,(42.0+difficulty*12.0)*delta)
	if next.distance_squared_to(game.player_pos)>pow(BOSS_BODY_RADIUS+4.0,2):target.pos=next

func camera_zoom(view: Vector2) -> float:
	return maxf(view.x/CAMERA_FIELD.x,view.y/CAMERA_FIELD.y)*game.field_zoom_scale()

func camera_bounds(view: Vector2) -> Rect2:
	var half_view := view/(camera_zoom(view)*2.0)
	var travel := (Vector2.ONE*RADIUS-half_view).max(Vector2.ZERO)
	return Rect2(center-travel,travel*2.0)

func camera_position(view: Vector2,focus: Vector2) -> Vector2:
	var limits := camera_bounds(view)
	return focus.clamp(limits.position,limits.end)

func update_camera(delta: float=0.0) -> void:
	var view: Vector2 = game.get_viewport_rect().size
	var zoom := camera_zoom(view)
	var focus: Vector2 = game.player_pos+game.scope_camera_offset(zoom)
	var position := camera_position(view,focus)
	if delta>0.0:
		position=camera_position(view,game.camera.position.lerp(position,1.0-exp(-delta*11.0)))
	var scale := Vector2.ONE*zoom
	if game.camera.position==position and game.camera.zoom==scale:return
	game.camera.position=position
	game.camera.zoom=scale
	game.camera.force_update_scroll()

func is_target(enemy: Dictionary) -> bool:
	return active and not target_id.is_empty() and enemy.get("id","")==target_id

func label() -> String:
	return "挑战 · "+Rules.DIFFICULTIES[difficulty]

func zone() -> String:
	return Rules.ROSTER[boss_id]

func time_left() -> float:
	return maxf(0.0,Rules.DURATION[difficulty]-game.raid_elapsed)

func total_health() -> float:
	return Rules.HEALTH[difficulty]

func remaining_health() -> float:
	var health := maxf(0.0,float(target.get("health",0)))
	if Rules.two_forms(boss_id,difficulty) and int(target.get("boss_form",1))==1:
		health+=total_health()*.40
	return health

func next_trial_threshold() -> float:
	var thresholds := Rules.trial_thresholds(difficulty)
	return float(thresholds[completed_trials]) if completed_trials<thresholds.size() else 0.0

func damage_target(enemy: Dictionary,amount: float) -> bool:
	if not is_target(enemy) or pending_victory or in_trial or enemy.health<=0 or enemy.boss_rebirth>0 or amount<=0:return false
	var threshold := next_trial_threshold()
	if threshold>0.0:
		var to_trial := maxf(0.0,remaining_health()-total_health()*threshold)
		# A threshold in a later form has to wait for that form's rebirth.
		if amount>=to_trial and to_trial<float(enemy.health):
			enemy.health = maxf(0.0,float(enemy.health)-to_trial)
			_start_trial(threshold)
			return true
	enemy.health=maxf(0.0,float(enemy.health)-amount)
	if enemy.health>0:return true
	if Rules.two_forms(boss_id,difficulty) and int(enemy.boss_form)==1:
		enemy.boss_form=2
		enemy.max_health=total_health()*.40
		enemy.health=enemy.max_health
		enemy.boss_rebirth=Rules.FORM_CHANGE
		action="第二阶段觉醒"
		recovering=true
		reinforcements.clear(self,4.0)
		barrage.reset_form(2)
		queue_redraw()
	else:note_victory(enemy)
	return true

func _start_trial(threshold: float) -> void:
	completed_trials += 1
	in_trial=true
	recovering=false
	repositioning=false
	reinforcements.clear(self,5.2)
	barrage.start_trial()
	action=barrage._attack_name
	game._effect("boss_phase",target.pos,Color(RaidCatalog.boss_profile(boss_id).color),.85)
	game.hud.notify("生命 %d%% · 特殊机制，留意地面预警。"%roundi(threshold*100.0))
	queue_redraw()

func start_heal() -> void:
	if heal_remaining>0.0:
		cancel_heal(true)
		return
	if not heal_available:
		game.hud.notify("本场急救已用完。")
		return
	if game.state.health>=game.state.max_health():
		game.hud.notify("生命已满。")
		return
	heal_remaining=Rules.HEAL_TIME

func cancel_heal(notify: bool=false) -> void:
	if heal_remaining<=0.0:return
	heal_remaining=0.0
	if notify:game.hud.notify("已中断急救。")

func medicine_progress() -> Dictionary:
	if heal_remaining<=0.0:return {"active":false}
	return {"active":true,"name":"挑战急救","id":"medkit","rarity":0,"remaining":heal_remaining,"ratio":1.0-heal_remaining/Rules.HEAL_TIME}

func movement_scale() -> float:
	return (.72 if slow_remaining>0.0 else 1.0)*(.55 if heal_remaining>0.0 else 1.0)

func receive_hit(damage: float,origin: Vector2,slow: float=0.0) -> void:
	if not active or pending_victory or hit_grace>0.0 or damage<=0.0 or game.state.health<=0:return
	if game.operators.absorb_blink_hit():return
	hit_grace=Rules.HIT_GRACE
	cancel_heal(true)
	var absorbed: float = game.operators.absorb_guardian_damage(damage)
	var loss := maxf(0.0,damage-absorbed)
	game.state.health=maxf(0.0,game.state.health-loss)
	game.damage_feedback_timer=Rules.HIT_GRACE
	game.last_hit_direction=(origin-game.player_pos).normalized() if origin.is_finite() else Vector2.ZERO
	game.shield_feedback=absorbed>0.0 and loss<=0.0
	if absorbed>0.0:
		game._effect("shield_hit",game.player_pos,Color("97dfc4"),.25)
		game._effect("text",game.player_pos+Vector2(0,-55),Color("a6e5c0"),.8,"玄甲 −"+game._damage_label(absorbed))
	if loss>0.0:
		slow_remaining=maxf(slow_remaining,game.raid_status.reduced_duration(slow,game.state.control_resistance(),.15))
		game.audio.play_sfx("hurt",-16)
		game._effect("text",game.player_pos+Vector2(0,-35),Color("ee816e"),.8,"−"+game._damage_label(loss))

func clear_near(origin: Vector2,radius: float) -> void:
	barrage.clear_near(origin,radius)

func tick(delta: float) -> void:
	if not active or pending_victory or target.is_empty():return
	var emitter: Vector2 = target.pos
	target.facing=emitter.direction_to(game.player_pos)
	hit_grace=0.0 if hit_grace<=delta+0.000001 else hit_grace-delta
	slow_remaining=maxf(0.0,slow_remaining-delta)
	if blink_sequence!=game.operators.blink_sequence:
		blink_sequence=game.operators.blink_sequence
		barrage.sync_player(game.operators.blink_to)
	if target.boss_rebirth>0.0:
		target.boss_rebirth=maxf(0.0,float(target.boss_rebirth)-delta)
	else:
		_reposition_boss(delta)
		target.facing=Vector2(target.pos).direction_to(game.player_pos)
		if difficulty>=2 and not in_trial:
			reinforcements.tick(self,clampf(delta,0.0,0.25),barrage.catastrophe_active())
			if pending_victory or target.boss_rebirth>0.0:return
		var blocks: int = game.operators.challenge_decoy_blocks()
		var decoy: Vector2 = game.operators.decoy_pos if blocks>0 else Vector2.INF
		var frame: Dictionary = barrage.tick(delta,game.player_pos,remaining_health()/total_health(),int(target.boss_form),decoy,blocks,target.pos,arena.cover_hit_fraction)
		action=frame.action
		var trial_ended := in_trial and not bool(frame.trial_active)
		in_trial=bool(frame.trial_active)
		target.visual_cast=float(frame.cast_pose)
		target.visual_stride=bool(frame.repositioning) and difficulty>0
		target.visual_fury=barrage.enraged or in_trial
		if trial_ended:
			game._effect("boss_phase",target.pos,Color(RaidCatalog.boss_profile(boss_id).color),.65)
			game.hud.notify("首领进入狂暴，留意连携预警。" if difficulty==3 else "首领进入狂暴，出招间隔缩短。")
		if Vector2(frame.boss_motion).is_finite():
			target.pos=frame.boss_motion
		if not repositioning and frame.repositioning:boss_orbit=-boss_orbit
		repositioning=frame.repositioning
		recovering=frame.recovering
		if difficulty>=2:
			for at: Vector2 in arena.break_struck_cover(frame.heavy_attacks):
				game._effect("shield_break",at,Color("c1ae89"),.4)
		for index in range(int(frame.decoy_hits)):
			game.operators.absorb_challenge_decoy_hit()
		if not pending_victory and target.boss_rebirth<=0.0:
			for impact: Dictionary in frame.hits:
				receive_hit(float(impact.damage),impact.origin,float(impact.get("slow",0)))
	if heal_remaining>0.0 and game.state.health>0.0:
		heal_remaining=0.0 if heal_remaining<=delta+0.000001 else heal_remaining-delta
		if heal_remaining<=0.0:
			heal_available=false
			game.state.health=minf(game.state.max_health(),game.state.health+Rules.HEAL_AMOUNT)
			game.hud.notify("急救完成。")
	queue_redraw()

func note_victory(enemy: Dictionary) -> bool:
	if not is_target(enemy):return false
	enemy.loot_dropped=true
	if not pending_victory:
		pending_victory=true
		_finish_win.call_deferred()
	return true

func _finish_win() -> void:
	if active and pending_victory:_finish(true,"首领已击败")

func stop(reason: String,show_result: bool=true) -> void:
	if not active:return
	_finish(pending_victory,"首领已击败" if pending_victory else reason,show_result)

func restart() -> bool:
	if not active or pending_victory:return false
	# The existing finish path restores the formal loadout and clears all arena state.
	var previous_boss := boss_id
	var previous_difficulty := difficulty
	var previous_kit := kit
	_finish(false,"重新挑战",false)
	if bool(result.get("saved",false)) and start(previous_boss,previous_difficulty,previous_kit):
		return true
	game.open_base_panel("boss_challenge_result")
	return false

func _finish(success: bool,reason: String,show_result: bool=true) -> void:
	if not active:return
	var boss: Dictionary = RaidCatalog.boss_profile(boss_id)
	var elapsed: float = game.raid_elapsed
	var reward_id := Rules.reward_item(boss_id,difficulty)
	var amount := Rules.reward_count(difficulty) if success and not game.expedition.has_boss_reward(boss_id,difficulty) else 0
	var weapon_id := Rules.weapon_reward_item(boss_id,difficulty)
	var boss_max := total_health()
	var boss_left := clampf(remaining_health(),0.0,boss_max)
	var record := {
		"raid_id":run_id,"kind":"boss_challenge","boss_id":boss_id,"map_id":Rules.ROSTER[boss_id],
		"map_name":boss.name,"tier_name":Rules.DIFFICULTIES[difficulty],"operator_id":game.operators.selected_id,
		"operator_name":game.operators.info().name,"success":success,"reason":reason,
		"duration":elapsed,"kills":int(success),"entry_value_known":false,"reward_id":reward_id,"reward_count":amount,
		"kit":kit,"difficulty":difficulty,"boss_hp":boss_left,"boss_max_hp":boss_max,
		"ended_at":Time.get_datetime_string_from_system(false,true),
	}
	active=false
	reinforcements.clear(self,0.0)
	center=Vector2(INF,INF)
	pending_victory=false
	in_trial=false
	heal_remaining=0.0
	target={}
	target_id=""
	arena.hide()
	barrage.finish()
	game.in_raid=false
	game.operators.deserialize(entry.operators)
	game.operators.apply_talent_stats()
	for key in LOADOUT_CONTEXT:game.state.set(key,entry.state[key])
	game.state.challenge_kit=false
	for key in RAID_CONTEXT:game.set(key,entry[key])
	game.hud.close_panels()
	game._update_zone_lighting()
	game.camera.zoom=entry.camera_zoom
	game._snap_field_camera(entry.camera_position)
	game.rng.state=int(entry.rng_state)
	entry.clear()
	queue_redraw()

	if amount>0:
		var reward: Dictionary = game.state._entry(reward_id,amount,int(game.state.catalog[reward_id].rarity))
		reward.favorite=true
		game.expedition.warehouse.append(reward)
		game.expedition.mark_boss_reward(boss_id,difficulty)
		game.expedition.revision+=1
	if success and not weapon_id.is_empty() and not game.expedition.has_boss_weapon_reward(boss_id):
		var level := Rules.WEAPON_REWARD_LEVEL
		var weapon: Dictionary = game.state._entry(weapon_id,1,GameCatalog.quality_for_level(level))
		weapon.upgrade=level
		weapon.favorite=true
		GameCatalog.normalize_enhancement(weapon)
		game.expedition.warehouse.append(weapon)
		game.expedition.mark_boss_weapon_reward(boss_id)
		game.expedition.revision+=1
		record.weapon_reward=weapon.duplicate(true)
	result=record.duplicate(true)
	result.account_seed=game.expedition.skins.account_seed
	save_result()
	if show_result:
		if result.saved:game.hud.status_time=0.0
		game.open_base_panel("boss_challenge_result")

func save_result() -> void:
	if current_result().is_empty():return
	result.saved=game.save_game(false)
	if not result.saved:game.hud.notify("挑战结算暂未写入。请在结算页重试保存。")

func current_result() -> Dictionary:
	return result if int(result.get("account_seed",0))==game.expedition.skins.account_seed else {}

func _draw() -> void:
	if not active or not center.is_finite():return
	reinforcements.paint_warnings(self,boss_id,game.clock)
	barrage.paint(self)
	if in_trial and boss_id!="breaker":
		var origin: Vector2 = target.pos
		var color := Color(RaidCatalog.boss_profile(boss_id).color)
		var phase := barrage.trial_remaining()*2.8
		draw_circle(origin,43.0,Color(color,.16))
		draw_arc(origin,42.0,0,TAU,44,Color(color,.48),1.8,true)
		for index in range(3):
			var start := phase+index*TAU/3.0
			draw_arc(origin,46.0,start,start+1.28,14,Color(color,.86),2.4,true)
	_draw_boss_direction()

func intangible_boss() -> bool:
	return in_trial and boss_id=="breaker"

func _draw_boss_direction() -> void:
	if intangible_boss():return
	if target.is_empty() or float(target.health)<=0.0:return
	var view: Vector2 = game.get_viewport_rect().size
	var half_view: Vector2 = view/(game.camera.zoom*2.0)
	var camera_center: Vector2 = game.camera.position
	var safe: Vector2 = half_view-Vector2(45,105)/game.camera.zoom
	var offset: Vector2 = target.pos-camera_center
	if absf(offset.x)<=safe.x and absf(offset.y)<=safe.y:return
	var direction := offset.normalized()
	var reach := minf(safe.x/maxf(.001,absf(direction.x)),safe.y/maxf(.001,absf(direction.y)))
	var at := camera_center+direction*reach
	var side := direction.orthogonal()
	var size: float = 9.0/game.camera.zoom.x
	var color := Color(RaidCatalog.boss_profile(boss_id).color)
	draw_colored_polygon(PackedVector2Array([at+direction*size,at-direction*size*.65+side*size*.65,at-direction*size*.65-side*size*.65]),color)
	draw_string(BOSS_ARROW_FONT,at-direction*(size*3.0)+Vector2(-13,4)/game.camera.zoom,"首领",HORIZONTAL_ALIGNMENT_CENTER,-1,roundi(12.0/game.camera.zoom.x),color)
