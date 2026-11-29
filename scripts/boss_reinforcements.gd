extends RefCounted
## The arena owns summoned enemies separately from raid AI, economy and saves.

const Art := preload("res://scripts/boss_attack_art.gd")
const Sprites := preload("res://assets/world_lighthouse/boss_reinforcements.webp")
const RADIUS := 12.0
const SPAWN_WARNING := .86
const RANGED_WARNING := .86
const MELEE_WARNING := .62
const MELEE_REACH := 34.0
const RANGED_SPEED := 248.0
const EXTREME_MOVE_SCALE := 1.30
const FIRST_EXTREME_WAVE := 5.0
const EXTREME_WAVE_INTERVAL := 11.6
const EXTREME_FURY_WAVE_INTERVAL := 9.6
const EXTREME_CAP := 4
const PROFILES := {
	"breaker": ["深潜拖卫", "泵压浮炮", "water", 71.0, Vector2(19, 126), Vector2(286, 473), Vector2(34, 51), Vector2(286, 436)],
	"frost": ["冰壳爬行体", "霜核投射体", "frost", 78.0, Vector2(5, 122), Vector2(303, 480), Vector2(11, 63), Vector2(289, 441)],
	"captain": ["缚潮水手", "航灯信号手", "naval", 86.0, Vector2(4, 142), Vector2(291, 481), Vector2(3, 54), Vector2(305, 446)],
	"satan": ["熔壳爪魔", "灼心引火者", "flame", 91.0, Vector2(1, 150), Vector2(293, 480), Vector2(4, 8), Vector2(300, 454)],
	"michael": ["白翼卫士", "日轮执灯者", "light", 85.0, Vector2(5, 85), Vector2(296, 478), Vector2(4, 43), Vector2(291, 440)],
}

var units: Array[Dictionary] = []
var arrivals: Array[Dictionary] = []
var remaining := 0.0
var sequence := 0

func setup(difficulty: int) -> void:
	units.clear()
	arrivals.clear()
	remaining = FIRST_EXTREME_WAVE if difficulty == 3 else 8.0
	sequence = 0

func clear(fight, delay: float) -> void:
	for unit in units:
		fight.game.zombies.erase(unit)
	units.clear()
	arrivals.clear()
	remaining = maxf(remaining, delay)

func tick(fight, delta: float, suppress_combat: bool=false) -> void:
	for index in range(units.size()-1, -1, -1):
		var unit := units[index]
		unit.lifetime -= delta
		if unit.health <= 0.0 or unit.lifetime <= 0.0:
			if unit.health > 0.0:
				fight.game._effect("winged_cast", unit.pos, tint(unit), .3)
			fight.game.zombies.erase(unit)
			units.remove_at(index)
			continue
		if not suppress_combat:
			_update_unit(fight, unit, delta)
		else:
			unit.moving = false
		if fight.in_trial or fight.pending_victory or fight.target.boss_rebirth>0.0:
			return
	for index in range(arrivals.size()-1, -1, -1):
		var arrival := arrivals[index]
		arrival.wait -= delta
		if arrival.wait > .00001:
			continue
		arrivals.remove_at(index)
		# A player can safely cross the summoning circle during its warning.
		var unit := _create(fight, arrival)
		units.append(unit)
		fight.game.zombies.append(unit)
		fight.game._effect("winged_cast", unit.pos, tint(unit), .38)
	remaining -= delta
	if remaining > 0.0:
		return
	var extreme: bool = fight.difficulty == 3
	var available := (EXTREME_CAP if extreme else 2)-units.size()-arrivals.size()
	if available <= 0:
		remaining = 2.7
		return
	remaining = EXTREME_FURY_WAVE_INTERVAL if extreme and fight.barrage.enraged else EXTREME_WAVE_INTERVAL if extreme else 18.0
	var has_shooter := units.any(func(unit): return unit.ranged) or arrivals.any(func(arrival): return arrival.ranged)
	var bearing: float = fight.center.direction_to(fight.game.player_pos).angle() + sequence*2.39996
	var names: Array = PROFILES[fight.boss_id]
	var summoned := PackedStringArray()
	var wave := [false,true,false] if extreme and not has_shooter else [false,false] if extreme else [false]
	for index in mini(available,wave.size()):
		var point := _spawn_point(fight,bearing+index*1.60)
		if not point.is_finite():
			continue
		var ranged: bool = wave[index]
		arrivals.append({"position":point,"wait":SPAWN_WARNING+index*.27,"ranged":ranged})
		if str(names[int(ranged)]) not in summoned:
			summoned.append(str(names[int(ranged)]))
	if not summoned.is_empty():
		fight.game.hud.notify("首领召唤 · "+ " / ".join(summoned))

func _spawn_point(fight, bearing: float) -> Vector2:
	var player: Vector2 = fight.game.player_pos
	var boss: Vector2 = fight.target.pos
	var center: Vector2 = fight.center
	for index in range(12):
		var angle := bearing+index*TAU/12.0
		var point := center+(player+Vector2.from_angle(angle)*214.0-center).limit_length(fight.RADIUS-35.0)
		if point.distance_squared_to(player)<144.0*144.0 or point.distance_squared_to(boss)<72.0*72.0:
			continue
		if not fight.is_open_at(point, RADIUS+3.0):
			continue
		if units.any(func(unit): return point.distance_squared_to(unit.pos) < 58.0*58.0):
			continue
		if arrivals.any(func(arrival): return point.distance_squared_to(arrival.position) < 120.0*120.0):
			continue
		return point
	return Vector2.INF

func _create(fight, arrival: Dictionary) -> Dictionary:
	sequence += 1
	var ranged := bool(arrival.ranged)
	var health := 34.0 if ranged else 44.0 if fight.difficulty == 3 else 36.0
	var point: Vector2 = arrival.position
	return {
		"id":"%s_add_%d" % [fight.run_id, sequence], "kind":"challenge_add",
		"summoned_by":fight.boss_id, "ranged":ranged, "pos":point, "facing":point.direction_to(fight.game.player_pos),
		"health":health, "max_health":health, "lifetime":26.5, "cooldown":.85 if ranged else .33,
		"windup":0.0, "lock_dir":Vector2.DOWN, "lock_end":point, "follow_sign":1.0 if sequence%2 == 0 else -1.0,
		"moving":false, "stride":float(sequence), "hurt":0.0,
	}

func _update_unit(fight, unit: Dictionary, delta: float) -> void:
	unit.moving = false
	unit.hurt = maxf(0.0, float(unit.hurt)-delta)
	var player: Vector2 = fight.game.player_pos
	var decoy: bool = fight.game.operators.challenge_decoy_blocks() > 0 and unit.pos.distance_squared_to(fight.game.operators.decoy_pos)<unit.pos.distance_squared_to(player)+80.0*80.0
	var target: Vector2 = fight.game.operators.decoy_pos if decoy else player
	var point: Vector2 = unit.pos
	if unit.windup > 0.0:
		unit.windup -= delta
		if unit.windup <= .00001:
			unit.windup = 0.0
			if unit.ranged:
				fight.barrage.emit_reinforcement_shot(point, unit.lock_dir, profile(unit)[2], RANGED_SPEED)
				unit.cooldown = 3.35
			else:
				var reach := MELEE_REACH+9.0
				if decoy and point.distance_squared_to(target)<=reach*reach and not is_finite(fight.shot_obstruction(point,target)):
					fight.game.operators.absorb_challenge_decoy_hit()
				elif point.distance_squared_to(player)<=reach*reach and not is_finite(fight.shot_obstruction(point,player)):
					fight.receive_hit(16.0 if fight.difficulty == 3 else 13.0, point)
				fight.game._effect("winged_cast", point, tint(unit), .24)
				unit.cooldown = 1.62 if fight.difficulty == 3 else 1.85
		return
	unit.cooldown = maxf(0.0, float(unit.cooldown)-delta)
	var distance := point.distance_to(target)
	var direction := point.direction_to(target)
	if direction.is_zero_approx():
		direction = unit.facing
	unit.facing = direction
	var open: bool = not is_finite(fight.shot_obstruction(point, target, 4.0 if unit.ranged else 0.0))
	if unit.ranged and distance < 330.0 and distance > 56.0 and open:
		if unit.cooldown == 0.0:
			unit.windup = RANGED_WARNING
			unit.lock_dir = direction
			unit.lock_end = point+direction*fight.barrage._rim_distance(point,direction)
			var obstruction: float = fight.shot_obstruction(point, unit.lock_end, 4.0)
			if is_finite(obstruction):
				unit.lock_end = point.lerp(unit.lock_end, obstruction)
		return
	if not unit.ranged and distance <= MELEE_REACH and open:
		if unit.cooldown == 0.0:
			unit.windup = MELEE_WARNING
		return
	var seek := -direction if unit.ranged and distance <= 56.0 else direction
	var speed := 67.0 if unit.ranged else float(profile(unit)[3])
	if fight.difficulty == 3:
		speed *= EXTREME_MOVE_SCALE
	_step_toward(fight, unit, seek, speed*delta)

func _step_toward(fight, unit: Dictionary, aim: Vector2, distance: float) -> void:
	var origin: Vector2 = unit.pos
	for angle in [0.0, .62, 1.14, 1.70, -.62, -1.14, -1.70]:
		var destination := origin+aim.rotated(angle*float(unit.follow_sign))*distance
		if not fight.is_open_at(destination, RADIUS):
			continue
		if destination.distance_squared_to(fight.target.pos)<47.0*47.0 or units.any(func(other): return not is_same(other,unit) and destination.distance_squared_to(other.pos)<20.0*20.0 and destination.distance_squared_to(other.pos)<origin.distance_squared_to(other.pos)):
			continue
		unit.pos = destination
		unit.moving = true
		unit.stride += distance*.10
		return

func damage(fight, enemy: Dictionary, amount: float, periodic: bool) -> bool:
	if amount<=0.0 or enemy.health<=0.0 or not units.has(enemy):
		return false
	var applied := minf(float(enemy.health), amount)
	enemy.health -= applied
	enemy.hurt = .14
	if not periodic:
		fight.game._effect("text",enemy.pos+Vector2(0,-42),Color("ead7b5"),.50,fight.game._damage_label(applied))
	if enemy.health <= 0.0:
		enemy.windup = 0.0
		fight.game._effect("kill",enemy.pos,tint(enemy),.32)
	return true

static func profile(unit: Dictionary) -> Array:
	return PROFILES[unit.summoned_by]

static func tint(unit: Dictionary) -> Color:
	return Art.INKS[profile(unit)[2]]

func paint_warnings(canvas: CanvasItem, boss_id: String, clock: float) -> void:
	var ink: Color = Art.INKS[PROFILES[boss_id][2]]
	for arrival in arrivals:
		var point: Vector2 = arrival.position
		var progress := clampf(1.0-float(arrival.wait)/SPAWN_WARNING,0.0,1.0)
		canvas.draw_circle(point,25.0,Color(ink,.10+.10*progress))
		canvas.draw_arc(point,25.0,0.0,TAU,32,Color(ink,.72),1.4,true)
		canvas.draw_arc(point,25.0,-PI*.5,-PI*.5+maxf(.02,TAU*progress),32,Color(ink,.92),2.6,true)
		Art.impact(canvas,{"position":point,"width":23.0,"age":int(progress*60.0),"steps":60},PROFILES[boss_id][2],.62)
	for unit in units:
		if unit.windup <= .0 or unit.health <= .0:
			continue
		var point: Vector2 = unit.pos
		if unit.ranged:
			var charge := 1.0-float(unit.windup)/RANGED_WARNING
			canvas.draw_line(point,unit.lock_end,Color(ink,.18+.20*charge),8.0,true)
			canvas.draw_dashed_line(point,unit.lock_end,Color(ink,.80),1.5,9.0,true)
			canvas.draw_circle(unit.lock_end,8.0,Color(ink,.45),false,1.5,true)
			Art.bolt(canvas,PROFILES[boss_id][2],point,unit.lock_dir,3.4+charge*2.0)
		else:
			var charge := 1.0-float(unit.windup)/MELEE_WARNING
			canvas.draw_circle(point,MELEE_REACH+9.0,Color(ink,.09+.11*charge))
			canvas.draw_arc(point,MELEE_REACH+9.0,clock*3.0,clock*3.0+TAU*maxf(.05,charge),28,Color(ink,.62),1.8,true)

static func paint_unit(canvas: CanvasItem, unit: Dictionary, clock: float) -> void:
	var data := profile(unit)
	var is_ranged := bool(unit.ranged)
	var cell := Vector2(Sprites.get_size())/Vector2(5,2)
	var column := PROFILES.keys().find(unit.summoned_by)
	var origin := Vector2(column,int(is_ranged))*cell
	var start: Vector2 = data[6] if is_ranged else data[4]
	var end: Vector2 = data[7] if is_ranged else data[5]
	var region := Rect2(origin+start,end-start)
	var point: Vector2 = unit.pos
	var direction: Vector2 = unit.facing
	var stride := absf(sin(float(unit.stride)))*2.6 if unit.moving else 0.0
	var bob := 3.0+sin(clock*5.1+float(unit.stride))*2.6 if is_ranged else stride
	var size := region.size*(46.0/region.size.y if is_ranged else 47.0/region.size.y)
	var mirrored := direction.x > .10
	var tone := Color.WHITE.lerp(tint(unit).lightened(.32), .64*float(unit.hurt)/.14)
	var mark := Color(tint(unit),.82)
	canvas.draw_set_transform(point,0.0,Vector2(1,.44))
	canvas.draw_circle(Vector2.ZERO,14.0,Color("060d11",.62))
	canvas.draw_arc(Vector2.ZERO,15.0,0.0,TAU,20,Color(mark,.52 if is_ranged else .25),1.5,true)
	canvas.draw_set_transform(point-Vector2(0,bob),.045*sin(float(unit.stride)) if unit.moving else 0.0,Vector2(-1,1) if mirrored else Vector2.ONE)
	var destination:=Rect2(Vector2(-size.x*.5,-size.y+3),size)
	if not is_ranged and float(unit.get("gait_weight",0.0))>.001:
		preload("res://scripts/field_infected_figure.gd").pose_region(canvas,Sprites,region,destination,unit,clock,mirrored,tone)
	else:
		canvas.draw_texture_rect_region(Sprites,destination,region,tone)
	canvas.draw_set_transform(Vector2.ZERO)
	if is_ranged:
		var indicator := point-Vector2(0,51+bob)
		canvas.draw_arc(indicator,4.5,0.0,TAU,12,mark,1.5,true)
	if unit.health < unit.max_health:
		var rail := Rect2(point+Vector2(-12,-52.0-bob),Vector2(24,2.4))
		canvas.draw_rect(rail,Color("20262c",.92))
		rail.size.x *= float(unit.health)/float(unit.max_health)
		canvas.draw_rect(rail,mark)
