extends RefCounted

signal staggered

const STUN_DURATION := 0.98
const BIND_DURATION := 1.35
const ICE_DURATION := 1.25
const SNOW_FREEZE_DURATION := 1.75
const MAX_STUN_DURATION := SNOW_FREEZE_DURATION
const CORROSION_DURATION := 9.0
const MAX_CORROSION_STACKS := 3
const CORROSION_ARMOR_RETENTION := 0.90
const BLIND_DURATION := 3.0
const DART_DURATION := 4.0
const DART_SPEED := 0.50

var blind_remaining := 0.0
var stun_remaining := 0.0
var corrosion_remaining := 0.0
var corrosion_stacks := 0
var dart_remaining := 0.0

static func reduced_duration(duration:float,resist_seconds:float,floor_time:float,isolation:float=0.0) -> float:
	return maxf(0.0,clampf(duration-maxf(0,resist_seconds),minf(maxf(duration,0),floor_time),maxf(0,duration))-isolation)

func apply_blind(resist_seconds:float=0.0,isolation:float=0.0) -> void:
	blind_remaining=maxf(blind_remaining,reduced_duration(BLIND_DURATION,resist_seconds,.30,isolation))

func apply_stun(resist_seconds: float = 0.0, duration: float = STUN_DURATION,isolation: float=0.0) -> void:
	var span:=reduced_duration(duration,resist_seconds,.15,isolation)
	if span<=0.0:return
	stun_remaining = maxf(stun_remaining,span)
	staggered.emit()

func apply_corrosion(resist_seconds: float = 0.0,isolation: float=0.0) -> void:
	corrosion_stacks = mini(MAX_CORROSION_STACKS, corrosion_stacks + 1)
	corrosion_remaining = reduced_duration(CORROSION_DURATION,resist_seconds,1.0,isolation)

func apply_dart_slow(resist_seconds: float = 0.0,isolation: float=0.0) -> void:
	dart_remaining = reduced_duration(DART_DURATION,resist_seconds,.45,isolation)

func is_stunned() -> bool:
	return stun_remaining > 0.0

func movement_multiplier() -> float:
	return DART_SPEED if dart_remaining > 0.0 else 1.0

func armor_multiplier() -> float:
	return pow(CORROSION_ARMOR_RETENTION, corrosion_stacks)

func tick(delta: float) -> void:
	blind_remaining=_time_after(blind_remaining,delta)
	stun_remaining = _time_after(stun_remaining, delta)
	dart_remaining = _time_after(dart_remaining, delta)
	corrosion_remaining = _time_after(corrosion_remaining, delta)
	if corrosion_remaining == 0.0:
		corrosion_stacks = 0

static func _time_after(remaining: float, delta: float) -> float:
	return 0.0 if remaining <= delta or is_equal_approx(remaining, delta) else remaining - delta

func serialize() -> Dictionary:
	if blind_remaining <= 0.0 and stun_remaining <= 0.0 and dart_remaining <= 0.0 and corrosion_remaining <= 0.0:
		return {}
	return {"blind":blind_remaining,"stun":stun_remaining, "dart":dart_remaining,
		"corrosion":corrosion_remaining, "corrosion_stacks":corrosion_stacks}

func restore(data: Variant) -> void:
	if not data is Dictionary:
		data = {}
	blind_remaining=clampf(float(data.get("blind",0)),0,BLIND_DURATION)
	stun_remaining = clampf(float(data.get("stun", 0.0)), 0.0, MAX_STUN_DURATION)
	dart_remaining = clampf(float(data.get("dart", 0.0)), 0.0, DART_DURATION)
	corrosion_stacks = clampi(int(data.get("corrosion_stacks", 0)), 0, MAX_CORROSION_STACKS)
	corrosion_remaining = clampf(float(data.get("corrosion", 0.0)), 0.0, CORROSION_DURATION) if corrosion_stacks > 0 else 0.0
	if corrosion_remaining == 0.0:
		corrosion_stacks = 0
