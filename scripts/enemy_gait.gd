extends RefCounted
## A gait cycle covers two footsteps. Only actual travel advances its phase.

static func sample(enemy: Dictionary, clock: float) -> void:
	var position: Vector2 = enemy.pos
	var elapsed := clock - float(enemy.get("gait_time", clock))
	var travel := position - Vector2(enemy.get("gait_position", position))
	if enemy.has("gait_time") and elapsed == 0.0:
		return
	enemy.gait_time = clock
	enemy.gait_position = position
	if not enemy.has("gait_phase"):
		enemy.gait_phase = fposmod(hash(enemy.get("id", position)) * .013, TAU)
		enemy.gait_direction = Vector2.DOWN
	var distance := travel.length()
	if elapsed <= 0.0 or elapsed > .32 or distance > maxf(30.0, elapsed * 650.0) or float(enemy.get("stun", 0)) > 0.0 or float(enemy.get("leap_left", 0)) > 0.0:
		enemy.gait_weight = 0.0
		enemy.gait_last_step = clock
		enemy.gait_speed = 0.0
		enemy.gait_pending = 0.0
		return
	# Consume only observed displacement. A 15 Hz co-op snapshot can then animate
	# across several render frames, without predicting a step beyond its position.
	var since_step := clock - float(enemy.gait_last_step)
	if distance >= .001:
		var sample_span := since_step if since_step <= .15 else elapsed
		enemy.gait_speed = distance / maxf(elapsed, sample_span)
		enemy.gait_last_step = clock
		enemy.gait_pending += distance
		enemy.gait_direction = travel / distance
	var advance := minf(float(enemy.gait_pending), float(enemy.gait_speed) * elapsed)
	enemy.gait_pending = maxf(0.0, float(enemy.gait_pending) - advance)
	if distance < .001 and since_step > .085 and enemy.gait_pending <= .001:
		enemy.gait_speed = 0.0
	var target := clampf(float(enemy.gait_speed) / 58.0, 0.0, 1.0)
	enemy.gait_weight = move_toward(float(enemy.gait_weight), target, elapsed * 11.0)
	if advance <= 0.0:
		return
	var stride_length := 45.0
	match str(enemy.kind):
		"runner", "stalker", "night_stalker", "depth_wolf", "puppet_bear": stride_length = 57.0
		"brute", "depth_yeti", "depth_pumpkin", "rock_thrower": stride_length = 66.0
		"boss": stride_length = 79.0
	enemy.gait_phase = fposmod(float(enemy.gait_phase) + TAU * advance / stride_length, TAU)

## Opposing legs travel in the movement direction. Only the swinging foot lifts.
static func foot_offset(side: float, swing: float, lift: float, direction: Vector2, reach: float) -> Vector2:
	var horizontal := direction * Vector2(1.0, .52) * swing * side
	return reach * (horizontal - Vector2(0, maxf(0.0, lift * side) * .66))
