extends "res://scripts/boss_barrage.gd"
## One challenge pattern at a time, clipped by ordinary raid terrain.

const ZONE_SIGNATURES := {
	"dam":"breaker", "lab":"frost", "harbor":"captain",
	"hell":"satan", "heaven":"michael",
}
const FIELD_PATTERNS := {
	"breaker":[4,3,0], "frost":[0,1,2], "captain":[0,3,6],
	"satan":[6,3,0], "michael":[0,6,8],
}
const MAX_CAST_STEPS := 315

var _walkable := Callable()
var _strike_point := Vector2.ZERO
var _steering_target := Vector2.INF

func begin(variant: String, zone: String, depth: int, sequence: int, origin: Vector2, aim: Vector2, form: int, seed_value: int, walkable: Callable) -> bool:
	var signature: String = variant if FIELD_PATTERNS.has(variant) else ZONE_SIGNATURES.get(zone,"")
	if signature.is_empty():return false
	_walkable=walkable
	var attacks: Array = FIELD_PATTERNS[signature]
	var attack: int = attacks[posmod(sequence,attacks.size())]
	setup(signature,2 if depth>=5 else 1,origin,(480.0 if depth>=5 else 425.0)*RaidCatalog.RAID_BOSS_REACH_SCALE,seed_value)
	_form=form
	_recovery=0
	_attack_name=str(BOSSES[signature].names[attack])
	_append_cast(attack,66,aim,_attack_rng.randi_range(0,47),0)
	for index in range(_events.size()-1,-1,-1):
		var event := _events[index]
		if event.kind not in ["volley","beam"] and not _walkable.call(event.position,3.0):
			_events.remove_at(index)
	_sort_events()
	return active()

func active() -> bool:
	return not (_events.is_empty() and _hazards.is_empty() and _bullets.is_empty())

func attack_name() -> String:
	return _attack_name

func cancel_warning() -> void:
	_events.clear()

func advance(delta: float, player: Vector2, aim: Vector2, decoy: Vector2) -> Dictionary:
	_steering_target=aim
	return tick(delta,player,1.0,_form,decoy,MAX_BULLETS,_center,_terrain_obstruction)

func _step(from: Vector2,to: Vector2,_fraction: float,decoy: Vector2,decoy_budget: int,cover: Callable,result: Dictionary) -> void:
	_strike_point=to
	_advance_cast(from,to,decoy,decoy_budget,cover,result)
	if _elapsed_steps>=MAX_CAST_STEPS:finish()

func _terrain_obstruction(start: Vector2, end: Vector2, clearance: float) -> float:
	var steps := maxi(1,ceili(start.distance_to(end)/8.0))
	for index in range(steps+1):
		var fraction := float(index)/float(steps)
		if not _walkable.call(start.lerp(end,fraction),clearance):return fraction
	return INF

func _clear_beam_end(event: Dictionary) -> Vector2:
	var start: Vector2 = event.from
	var end: Vector2 = event.to
	var fraction := _terrain_obstruction(start,end,3.0)
	return start.lerp(end,clampf(fraction-.015,0.0,1.0)) if is_finite(fraction) else end

func _paint_beam(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	var visible := event.duplicate()
	visible.to=_clear_beam_end(event)
	if Vector2(visible.from).distance_squared_to(visible.to)>1.0:super._paint_beam(canvas,visible,opacity,live)

func _track_beam(event: Dictionary, player: Vector2) -> void:
	super._track_beam(event,_steering_target if _steering_target.is_finite() else player)
	event.lock_point=Geometry2D.get_closest_point_to_segment(event.lock_point,event.from,_clear_beam_end(event))

func _step_mobile(hazard: Dictionary,from: Vector2,to: Vector2,result: Dictionary) -> void:
	var first: Vector2 = hazard.position
	super._step_mobile(hazard,from,to,result)
	if is_finite(_terrain_obstruction(first,hazard.position,3.0)):hazard.age=hazard.steps

func _add_hazard_hit(hazard: Dictionary,result: Dictionary) -> void:
	var origin: Vector2 = hazard.position
	if hazard.kind=="beam":
		var end := _clear_beam_end(hazard)
		if Vector2(hazard.from).is_equal_approx(end):return
		origin=Geometry2D.get_closest_point_to_segment(_strike_point,hazard.from,end)
		if origin.distance_to(_strike_point)>float(hazard.width)+HIT_RADIUS:return
	if not is_finite(_terrain_obstruction(origin,_strike_point,3.0)):
		super._add_hazard_hit(hazard,result)
