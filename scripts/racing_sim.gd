extends RefCounted

enum DriftLevel { NONE, GREEN, RED }

const Course := preload("res://scripts/racing_course.gd")
const TOTAL_LAPS := 3
const STEP := 1.0/120.0
const BODY_RADIUS := 8.0
const WALL_CLEARANCE := 4.0
const WALL_TANGENT_RETENTION := 0.30
const WALL_CONTACT_TIME := 0.24
const MAX_TRAVEL_STEP := 8.0
const DRIFT_ENGAGE_SPEED := 38.0
const DRIFT_FULL_LOCK_SPEED := 102.0
const RED_DRIFT_BUILD_TIME := .42
# Fastest clean three-lap benchmark across original and fully upgraded rainbow cars.
# The benchmark follows a smooth line inside the rails and brakes for bends.
const RAINBOW_REFERENCE_MS := 38567
const SSS_MARGIN_MS := 1000
const SSS_TARGET_MS := RAINBOW_REFERENCE_MS-SSS_MARGIN_MS
const RAINBOW_REFERENCE_BY_TRACK := {
	"fog_harbor": RAINBOW_REFERENCE_MS,
	"willow_park": 62108,
	"ridge_circuit": 40917,
	"tide_coast": 37800,
	"saltworks_ring": 32733,
	"ironworks_district": 57792,
	"cloudbank_pass": 75717,
	"dyke_beacon": 31225,
	"slate_quarry": 48458,
	"freight_night": 49608,
}
const SSS_POINTS := 11863
const MAX_BASE_SCORE := 20000
const SCORE_PERCENT_BY_TRACK := {
	"fog_harbor":104,
	"willow_park":115,
	"ridge_circuit":108,
	"tide_coast":100,
	"saltworks_ring":102,
	"ironworks_district":112,
	"cloudbank_pass":118,
	"dyke_beacon":105,
	"slate_quarry":109,
	"freight_night":116,
}
const GRADES := ["F", "E", "D", "C", "B", "A", "S", "SS", "SSS"]
const GRADE_POINTS := [0, 4600, 5600, 6600, 7600, 8800, 9900, 10900, SSS_POINTS]
const GRADE_TIME_FACTORS := [0.0, 2.17, 1.91, 1.67, 1.45, 1.24, 1.13, 1.06, 1.0]

var course: Course
var car: Dictionary
var position := Vector2.ZERO
var velocity := Vector2.ZERO
var heading := 0.0
var elapsed := 0.0
var countdown := 3.0
var next_gate := 1
var lap_started := 0.0
var laps: Array[float] = []
var completed := false
var drift := false
var drift_level := DriftLevel.NONE
var wall_hit := 0.0
var road_segment := 0
var _steering := 0.0
var _rear_slip := 0.0
var _yaw_rate := 0.0
var _red_drift_build := 0.0
var _wall_normal := Vector2.ZERO

func _init(track_id: String = "fog_harbor") -> void:
	course = Course.new(track_id)

func reset(model: Dictionary) -> void:
	car = model
	position = course.at(4.0)
	velocity = Vector2.ZERO
	heading = course.tangent_at(4.0).angle()
	elapsed = 0.0
	countdown = 3.0
	next_gate = 1
	lap_started = 0.0
	laps.clear()
	completed = false
	drift = false
	drift_level = DriftLevel.NONE
	wall_hit = 0.0
	road_segment = 0
	_steering = 0.0
	_rear_slip = 0.0
	_yaw_rate = 0.0
	_red_drift_build = 0.0
	_wall_normal = Vector2.ZERO

func step(delta: float, accelerate: bool, brake: bool, steer: float, handbrake: bool) -> void:
	if completed:return
	if countdown>0.0:
		countdown = maxf(0.0, countdown-delta)
		return
	elapsed += delta
	wall_hit = maxf(0.0, wall_hit-delta)
	var front := Vector2.from_angle(heading)
	var forward := velocity.dot(front)
	var speed := absf(forward)
	var speed_ratio := clampf(velocity.length()/float(car.top),0.0,1.0)
	var specialist: bool = car.specialist
	var drift_slip: float = car.slip
	var steering_input_response := 18.0 if is_zero_approx(steer) else lerpf(16.0,10.0,speed_ratio)
	if not is_zero_approx(steer):
		steering_input_response *= float(car.get("turn_in",1.0))
		if handbrake and _steering*steer>=0.0:
			steering_input_response *= .85
	_steering = lerpf(_steering,clampf(steer,-1.0,1.0),1.0-exp(-steering_input_response*delta))
	var steering_response := lerpf(1.03,.40,smoothstep(.09,.84,speed_ratio))
	steering_response += .17*smoothstep(.43,.81,speed_ratio)
	if specialist:
		steering_response *= lerpf(1.0,.78,smoothstep(.13,.68,speed_ratio))
	var grip := lerpf(18.0,14.0,smoothstep(.25,.87,speed_ratio))
	var correction := 0.0
	var tire_scrub := 0.0
	var green_efficiency := 0.0
	if handbrake or _rear_slip>0.0:
		var slip_angle := atan2(front.cross(velocity),maxf(absf(forward),25.0))
		var sideways := absf(slip_angle)
		var motion_direction := 1.0 if forward>=0.0 else -1.0
		var slip_steering := _steering*signf(slip_angle)*motion_direction
		correction = smoothstep(.06,.27,sideways)*maxf(0.0,slip_steering)
		if handbrake:
			var rear_lock := smoothstep(DRIFT_ENGAGE_SPEED,DRIFT_FULL_LOCK_SPEED,speed)
			var breakaway_response := lerpf(2.9,5.25,drift_slip)
			_rear_slip = move_toward(_rear_slip,rear_lock*(1.0-.18*correction),breakaway_response*delta)
			if _rear_slip>.4 and absf(_steering)>.18 and slip_steering<=0.0:
				_red_drift_build = minf(_red_drift_build+delta,RED_DRIFT_BUILD_TIME)
			else:
				_red_drift_build = move_toward(_red_drift_build,0.0,delta*.70)
		else:
			# The rear tires regain grip as the car lines up with its actual motion.
			var alignment := 1.0-smoothstep(.08,.48,sideways)
			var low_speed_recovery := 1.8*(1.0-smoothstep(40.0,108.0,speed))
			var settled_steering := 1.0-absf(_steering)
			var recovery := .33+.62*alignment+1.80*correction+low_speed_recovery
			recovery += .28*alignment*settled_steering*drift_slip
			_rear_slip = move_toward(_rear_slip,0.0,recovery*delta)
			_red_drift_build = 0.0
		var slow_turn := 1.0-smoothstep(.33,.70,speed_ratio)
		var drift_response := 2.06 if specialist else lerpf(.91,1.77,drift_slip)
		var fast_drift_response := lerpf(.58,.84,drift_slip)
		var engaged := smoothstep(lerpf(.20,.09,drift_slip),.98,_rear_slip)
		var drift_yaw := lerpf(1.05,.47,smoothstep(.12,.92,speed_ratio))*lerpf(fast_drift_response,drift_response,slow_turn)
		var early_rotation := smoothstep(.22,.58,_rear_slip)*(1.0-smoothstep(.58,.94,_rear_slip))
		drift_yaw *= 1.0+.20*early_rotation*slow_turn*smoothstep(.60,1.0,drift_slip)
		var high_speed_entry := smoothstep(.44,.69,speed_ratio)*(1.0-smoothstep(.72,.95,speed_ratio))
		var shallow_angle := 1.0-smoothstep(.33,.63,sideways)
		drift_yaw += .26*high_speed_entry*shallow_angle*smoothstep(.28,.90,drift_slip)
		# Cap rotation away from the direction of travel as the slide gets wider.
		if slip_steering<0.0:
			drift_yaw *= lerpf(1.0,.65,smoothstep(.65,.94,sideways))
		steering_response = lerpf(steering_response,drift_yaw,engaged)
		if handbrake and slip_steering<=0.0:
			var breaking_away := 1.0-smoothstep(.24,.89,_rear_slip)
			steering_response *= 1.0-.45*breaking_away*(1.0-smoothstep(.34,.89,drift_slip))
		var shallow_slide := smoothstep(.13,.24,sideways)*(1.0-smoothstep(.40,.56,sideways))
		green_efficiency = shallow_slide*slow_turn*drift_slip
		# Increasing lateral resistance near a spin keeps the slide recoverable.
		var slide_grip := lerpf(4.0,1.35,drift_slip)+4.2*smoothstep(.34,.89,sideways)+3.0*correction
		if specialist:
			slide_grip += .45*green_efficiency
		if accelerate and not handbrake:
			slide_grip *= lerpf(.55,1.0,correction)
		grip = lerpf(grip,slide_grip,_rear_slip)
		# A broad slide scrubs substantially more speed than a shallow drift.
		tire_scrub = _rear_slip*(16.0*smoothstep(.10,.27,sideways)+96.0*smoothstep(.38,.73,sideways))*lerpf(1.30,1.0,drift_slip)
	var driving_forward := forward>0.0 or (accelerate and not brake and (wall_hit>0.0 or forward>-32.0))
	var rolling_steering := smoothstep(1.0,104.0,speed)
	# A car pressed against a rail can turn out even if its forward velocity is clipped.
	var wall_escape := .22 if accelerate and not brake and _wall_normal!=Vector2.ZERO else 0.0
	var steer_strength := maxf(rolling_steering,wall_escape)*steering_response
	var steering_direction := 1.0 if driving_forward else -1.0
	var steering_rate := _steering*float(car.steer)*steer_strength*steering_direction
	var yaw_response := lerpf(32.0,9.0,_rear_slip)+13.0*correction
	_yaw_rate = lerpf(_yaw_rate,steering_rate,1.0-exp(-yaw_response*delta)) if _rear_slip>0.0 else steering_rate
	heading = wrapf(heading + lerpf(steering_rate,_yaw_rate,_rear_slip)*delta,-PI,PI)
	front = Vector2.from_angle(heading)
	var side := front.orthogonal()
	forward = velocity.dot(front)
	var lateral := velocity.dot(side)
	lateral *= exp(-grip*delta)
	if brake:
		forward = move_toward(forward,-float(car.top)*0.22,float(car.brake)*delta if forward>0.0 else float(car.accel)*.52*delta)
	elif accelerate:
		var torque := 1.0-clampf(forward/float(car.top),0.0,1.0)*.48
		if handbrake or _rear_slip>0.0:
			torque *= .28 if handbrake else lerpf(1.0,.80,_rear_slip)
		forward = move_toward(forward,float(car.top),float(car.accel)*torque*delta)
	else:
		forward = move_toward(forward,0.0,63.0*delta)
	if handbrake:
		var drift_speed_loss := 64.0 if specialist else lerpf(300.0,102.0,drift_slip)
		var green_relief := .66 if specialist else .25
		drift_speed_loss *= lerpf(.88,1.0,_rear_slip)*(1.0-green_relief*green_efficiency)
		tire_scrub += drift_speed_loss+75.0*smoothstep(.62,.94,speed_ratio)
	if tire_scrub>0.0:
		forward = move_toward(forward,0.0,tire_scrub*delta)
	velocity = front * forward + side * lateral
	_move_on_road(delta)
	_update_drift_level(front)

func _update_drift_level(front: Vector2) -> void:
	if _rear_slip<=.12 or velocity.length_squared()<=45.0*45.0:
		drift_level = DriftLevel.NONE
	else:
		var sideways := atan2(absf(front.cross(velocity)),absf(front.dot(velocity)))
		if (sideways>=.56 and _red_drift_build>=RED_DRIFT_BUILD_TIME) or (drift_level==DriftLevel.RED and sideways>=.48):
			drift_level = DriftLevel.RED
		elif sideways>=.14 or (drift_level!=DriftLevel.NONE and sideways>=.10):
			drift_level = DriftLevel.GREEN
		else:
			drift_level = DriftLevel.NONE
	drift = drift_level!=DriftLevel.NONE

func _move_on_road(delta: float) -> void:
	var segments := maxi(1,ceili(velocity.length()*delta/MAX_TRAVEL_STEP))
	var travel_delta := delta/float(segments)
	for segment in range(segments):
		var previous := position
		position += velocity*travel_delta
		_keep_on_road()
		_check_gate(previous)
		if completed:
			break

func _keep_on_road() -> void:
	var road: Dictionary = course.nearest(position,road_segment)
	road_segment = road.segment
	var usable_width: float = course.half_width-BODY_RADIUS
	var distance_squared: float = road.distance_squared
	if distance_squared<=usable_width*usable_width:
		var release_distance := usable_width-WALL_CLEARANCE
		if distance_squared<release_distance*release_distance:
			_wall_normal = Vector2.ZERO
		return
	var road_center: Vector2 = road.point
	var outward := road_center.direction_to(position)
	position = road_center+outward*usable_width
	var into_rail := velocity.dot(outward)
	if into_rail<=0.0:return
	velocity -= outward*into_rail
	# A new impact loses speed once. Sliding along the same rail keeps its speed.
	if _wall_normal.dot(outward)<=.65:
		velocity *= WALL_TANGENT_RETENTION
		wall_hit = WALL_CONTACT_TIME
		_rear_slip *= .58
		_yaw_rate *= .30
		_red_drift_build = 0.0
	_wall_normal = outward

func _check_gate(previous: Vector2) -> void:
	if not course.crossed_gate(next_gate,previous,position):return
	if next_gate==0:
		laps.append(elapsed-lap_started)
		lap_started = elapsed
		completed = laps.size()>=TOTAL_LAPS
	next_gate = (next_gate+1)%course.gates.size()

func score() -> int:
	return weighted_score(_base_score(),course.id)

func _base_score() -> int:
	if not completed:return 0
	var finish_ms := maxi(1,roundi(elapsed*1000.0))
	var target_ms := sss_target_ms(course.id)
	if finish_ms<=target_ms:
		return clampi(roundi(SSS_POINTS*float(target_ms)/finish_ms),SSS_POINTS,MAX_BASE_SCORE)
	var faster_limit_ms := target_ms
	for index in range(GRADES.size()-2,0,-1):
		var limit_ms := roundi(target_ms*GRADE_TIME_FACTORS[index])
		if finish_ms<=limit_ms:
			var fraction := inverse_lerp(float(limit_ms),float(faster_limit_ms),float(finish_ms))
			return roundi(lerpf(GRADE_POINTS[index],GRADE_POINTS[index+1]-1,fraction))
		faster_limit_ms = limit_ms
	return clampi(roundi(GRADE_POINTS[1]*float(faster_limit_ms)/finish_ms),1,GRADE_POINTS[1]-1)

func grade() -> String:
	return grade_for_score(score(),course.id)

static func rainbow_reference_ms(track_id: String) -> int:
	return int(RAINBOW_REFERENCE_BY_TRACK.get(track_id,RAINBOW_REFERENCE_MS))

static func sss_target_ms(track_id: String) -> int:
	return rainbow_reference_ms(track_id)-SSS_MARGIN_MS

static func grade_time_ms(track_id: String, target_grade: String) -> int:
	var index := GRADES.find(target_grade)
	return roundi(sss_target_ms(track_id)*GRADE_TIME_FACTORS[index]) if index>0 else 0

static func weighted_score(base: int, track_id: String) -> int:
	var percent := int(SCORE_PERCENT_BY_TRACK.get(track_id,SCORE_PERCENT_BY_TRACK[Course.DEFAULT_ID]))
	return roundi(float(clampi(base,0,MAX_BASE_SCORE)*percent)/100.0)

static func maximum_score(track_id: String) -> int:
	return weighted_score(MAX_BASE_SCORE,track_id)

static func grade_for_score(points: int, track_id: String = Course.DEFAULT_ID) -> String:
	for index in range(GRADE_POINTS.size()-1,0,-1):
		if points>=weighted_score(GRADE_POINTS[index],track_id):return GRADES[index]
	return GRADES[0]

static func time_text(seconds: float) -> String:
	var milliseconds := maxi(0,roundi(seconds*1000.0))
	return "%02d:%02d.%03d"%[milliseconds/60000,(milliseconds/1000)%60,milliseconds%1000]
