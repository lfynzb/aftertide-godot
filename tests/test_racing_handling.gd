extends SceneTree

const Sim := preload("res://scripts/racing_sim.gd")
const RaceView := preload("res://scripts/racing_run.gd")
const Cars := preload("res://scripts/racing_car_specs.gd")

var failures := 0

func _initialize() -> void:
	var starter_time := acceleration_time("car_m4", 0.0, 200.0)
	var rainbow_time := acceleration_time("car_evija", 0.0, 200.0)
	print("0–200 km/h: M4 %.2f s, Evija %.2f s" % [starter_time, rainbow_time])
	check(starter_time > 6.0 and starter_time < 12.0, "Entry car takes several seconds to reach 200 km/h")
	check(rainbow_time > 3.0 and rainbow_time < starter_time * .65, "The strongest engine has a clear acceleration advantage")
	var starter_exit := acceleration_time("car_m4", 80.0, 180.0)
	var sports_exit := acceleration_time("car_f80", 80.0, 180.0)
	var rainbow_exit := acceleration_time("car_evija", 80.0, 180.0)
	print("80–180 km/h: M4 %.2f s, F80 %.2f s, Evija %.2f s" % [starter_exit, sports_exit, rainbow_exit])
	check(sports_exit < starter_exit * .70 and rainbow_exit < sports_exit * .95, "Engine ratings separate even the fastest cars during corner-exit acceleration")
	check(acceleration_time("car_m4", 80.0, 180.0, 2) < starter_exit, "An upgraded car recovers speed faster")

	var launch_turn := heading_change(0.0, 24)
	var crawl_turn := heading_change(10.0, 24)
	var road_speed_turn := heading_change(100.0, 24)
	var high_speed_turn := heading_change(200.0, 24)
	print("Full steering for 0.4 s: %.1f° from rest, %.1f° at 10 km/h, %.1f° at 100 km/h, %.1f° at 200 km/h" % [launch_turn, crawl_turn, road_speed_turn, high_speed_turn])
	check(launch_turn < road_speed_turn * .18 and crawl_turn < road_speed_turn * .48, "Steering builds as the car gets rolling")
	check(high_speed_turn >= road_speed_turn * .55 and high_speed_turn < road_speed_turn * .85, "High-speed steering stays usable without matching the best turning range")
	check(heading_change(100.0, 1) < road_speed_turn / 24.0, "A single tap has less effect than sustained steering")
	check(heading_change(90.0, 12, "car_emira") > heading_change(90.0, 12, "car_chiron") * 1.12, "The agile car points into the bend faster than the straight-line car")
	var stationary := open_road("car_m4", 0.0)
	var parked_heading := stationary.heading
	for tick in range(120):
		stationary.step(Sim.STEP, false, false, 1.0, false)
	check(is_equal_approx(stationary.heading, parked_heading), "A car without forward movement does not pivot in place")
	check_high_speed_drift()

	var straight := open_road("car_agera", 191.4)
	var short_pull := open_road("car_agera", 191.4)
	var long_pull := open_road("car_agera", 191.4)
	var corrected := open_road("car_agera", 191.4)
	var straight_drifted := false
	var short_red := false
	var drift_levels: Array[int] = []
	for frame in range(64):
		var steer := 1.0 if frame % 2 == 0 else 0.0
		drive(straight, 0.0, true)
		drive(short_pull, 1.0, frame < 12)
		drive(long_pull, steer, true)
		drive(corrected, steer, true)
		straight_drifted = straight_drifted or straight.drift
		short_red = short_red or short_pull.drift_level == Sim.DriftLevel.RED
		if drift_levels.is_empty() or drift_levels.back() != long_pull.drift_level:
			drift_levels.append(long_pull.drift_level)
	check(not straight_drifted, "Handbrake alone never registers a slide")
	check(not short_red, "A short pull with a long turn never registers a red drift")
	check(drift_levels == [Sim.DriftLevel.NONE, Sim.DriftLevel.GREEN, Sim.DriftLevel.RED], "A sustained turn and handbrake go from green into red drift")
	check(speed_after_handbrake(.30) < speed_after_handbrake(1.0) * .8, "A low drift rating scrubs substantially more speed under the same controls")
	var low_drift_turn := drift_turn_sample(.30)
	var high_drift_turn := drift_turn_sample(1.0)
	check(is_finite(low_drift_turn.time) and high_drift_turn.time < low_drift_turn.time and high_drift_turn.distance < low_drift_turn.distance, "A high drift rating turns sooner and in less distance")
	check(high_drift_turn.speed > low_drift_turn.speed * 1.25, "A high drift rating carries more speed through the same angle")

	var neutral_recovery := -1
	var corrected_recovery := -1
	for frame in range(180):
		drive(long_pull, 0.0, false)
		var slip := sideslip(corrected)
		drive(corrected, signf(slip) if absf(slip) > .11 else 0.0, false)
		if frame == 11:
			check(long_pull.drift and absf(sideslip(long_pull)) > .10, "Holding only W after releasing the handbrake still slides")
		if neutral_recovery < 0 and not long_pull.drift and absf(sideslip(long_pull)) < .08:
			neutral_recovery = frame + 1
		if corrected_recovery < 0 and not corrected.drift and absf(sideslip(corrected)) < .08:
			corrected_recovery = frame + 1
	print("Recovery: %.2f s with W only, %.2f s with countersteer" % [neutral_recovery / 60.0, corrected_recovery / 60.0])
	check(neutral_recovery > 12, "Throttle alone eventually aligns the car with its motion")
	check(corrected_recovery > 0 and corrected_recovery < neutral_recovery, "Countersteering recovers sooner than throttle alone")
	check_corner_drift()
	quit(int(failures != 0))

func open_road(id: String, speed_kmh: float, upgrade_stages: int = 0) -> Sim:
	var sim := Sim.new()
	sim.reset(Cars.profile(id, upgrade_stages))
	sim.countdown = 0.0
	# Prevent rail contact from influencing straight-line and steering measurements.
	sim.course.half_width = 10000.0
	sim.velocity = Vector2.from_angle(sim.heading) * speed_kmh / RaceView.SPEED_CONVERSION
	return sim

func acceleration_time(id: String, start_kmh: float, target_kmh: float, upgrade_stages: int = 0) -> float:
	var sim := open_road(id, start_kmh, upgrade_stages)
	while sim.elapsed < 15.0 and sim.velocity.length() * RaceView.SPEED_CONVERSION < target_kmh:
		sim.step(Sim.STEP, true, false, 0.0, false)
	return INF if sim.elapsed >= 15.0 else sim.elapsed

func heading_change(speed_kmh: float, frames: int, model: String = "car_m4") -> float:
	var sim := open_road(model, speed_kmh)
	var start := sim.heading
	for frame in range(frames):
		drive(sim, 1.0, false)
	return rad_to_deg(absf(angle_difference(start, sim.heading)))

func check_high_speed_drift() -> void:
	var sim := open_road("car_agera", 240.0)
	for frame in range(21):
		drive(sim, 1.0, true)
	check(sim.drift_level == Sim.DriftLevel.GREEN and sim.velocity.length() * RaceView.SPEED_CONVERSION > 185.0, "A short high-speed handbrake pull can reach a controllable green drift")

func speed_after_handbrake(drift_rating: float) -> float:
	var sim := open_road("car_m4", 185.6)
	sim.car.slip = drift_rating
	for frame in range(45):
		drive(sim, 0.0, true)
	return sim.velocity.length() * RaceView.SPEED_CONVERSION

func drift_turn_sample(drift_rating: float) -> Dictionary:
	var sim := open_road("car_m4", 90.0)
	sim.car.slip = drift_rating
	var entry := sim.heading
	var distance := 0.0
	for frame in range(60):
		var previous := sim.position
		drive(sim, 1.0, true)
		distance += sim.position.distance_to(previous)
		if sim.drift and absf(angle_difference(entry, sim.heading)) >= deg_to_rad(32.0):
			return {"time":sim.elapsed, "distance":distance, "speed":sim.velocity.length() * RaceView.SPEED_CONVERSION}
	return {"time":INF, "distance":INF, "speed":0.0}

func check_corner_drift() -> void:
	var sim := Sim.new("willow_park")
	sim.reset(Cars.profile("car_agera"))
	sim.countdown = 0.0
	var bend_entry := 984.0
	var tangent := sim.course.tangent_at(bend_entry)
	sim.position = sim.course.at(bend_entry)
	sim.road_segment = sim.course.nearest(sim.position).segment
	sim.velocity = tangent * 285.0
	sim.heading = tangent.angle()
	var hit_wall := false
	var red_frames := 0
	for frame in range(59):
		drive(sim, -1.0 if frame % 2 == 1 else 0.0, true)
		hit_wall = hit_wall or sim.wall_hit > 0.0
		red_frames += int(sim.drift_level == Sim.DriftLevel.RED)
	check(not hit_wall and red_frames >= 12, "Pulsed steering sustains a red drift through the park bend without hitting a rail")

func sideslip(sim: Sim) -> float:
	return angle_difference(sim.heading, sim.velocity.angle())

func drive(sim: Sim, steer: float, handbrake: bool) -> void:
	# Two physics ticks share each sample from the 60 Hz keyboard input.
	for tick in range(2):
		sim.step(Sim.STEP, true, false, steer, handbrake)

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
