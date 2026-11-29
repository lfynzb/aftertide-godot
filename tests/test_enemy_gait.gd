extends SceneTree
const Gait := preload("res://scripts/enemy_gait.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		failures += 1

func travel(fps: int, speed: float) -> Dictionary:
	var enemy := {"id":"test", "kind":"runner", "pos":Vector2.ZERO, "alert":0}
	for i in range(fps + 1):
		var time := i / float(fps)
		enemy.pos = Vector2(time*speed,0)
		Gait.sample(enemy,time)
	return enemy

func _initialize() -> void:
	var walker := travel(30,72)
	check(is_equal_approx(walker.gait_weight,1.0), "Patrol moves while unalerted")
	check(walker.gait_direction == Vector2.RIGHT,"Walk direction follows displacement")
	for fps in [60,144]:
		check(absf(angle_difference(travel(fps,72).gait_phase,walker.gait_phase)) < .0001,"Frame-independent gait")
	var client := {"id":"test","kind":"runner","pos":Vector2.ZERO}
	Gait.sample(client,0)
	for i in range(1,12):
		if i%4 == 0: client.pos += Vector2(4.8,0)
		var previous := float(client.gait_phase)
		Gait.sample(client,i/60.0)
		if i>=4:
			check(is_equal_approx(angle_difference(previous,client.gait_phase), TAU*1.2/57), "Packet stride advances smoothly between snapshots")
	var accounted := float(client.gait_phase)
	Gait.sample(client,12/60.0)
	check(client.gait_phase == accounted, "A lost packet adds no unobserved foot travel")
	var phase := float(walker.gait_phase)
	walker.alert = 5
	for i in range(1,15):
		Gait.sample(walker,1.0 + i / 60.0)
	check(walker.gait_phase == phase and is_zero_approx(walker.gait_weight),"Armed and stationary has planted feet")
	walker.pos += Vector2(-400,36)
	Gait.sample(walker,1.25)
	check(walker.gait_phase == phase and is_zero_approx(walker.gait_weight),"Teleport does not play a stride")
	walker.pos += Vector2.LEFT
	Gait.sample(walker,1.27)
	check(walker.gait_direction == Vector2.LEFT,"Backpedal follows motion")
	walker.elemental_freeze = 2.0
	phase = walker.gait_phase
	walker.pos += Vector2.LEFT*.6
	Gait.sample(walker,1.28)
	check(walker.gait_phase != phase,"Frost-slowed enemies still take smaller steps")
	walker.stun = 2.0
	phase = walker.gait_phase
	walker.pos += Vector2.LEFT
	Gait.sample(walker,1.29)
	check(walker.gait_phase == phase and is_zero_approx(walker.gait_weight),"Stunned and knocked back has no walk cycle")
	check(Gait.foot_offset(-1,1,0,Vector2.RIGHT,4)==Vector2(-4,0),"Planted foot and opposite stride")
	check(Gait.foot_offset(1,0,1,Vector2.RIGHT,4).y < 0 and Gait.foot_offset(-1,0,1,Vector2.RIGHT,4).y == 0,"Only the swinging foot lifts")
	print("ENEMY GAIT / %d failures" % failures)
	quit(1 if failures else 0)
