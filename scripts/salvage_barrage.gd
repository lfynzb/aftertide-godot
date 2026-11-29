extends RefCounted
## Secondary projectiles widen coverage as cards accumulate. A whole volley has a shared damage budget.

const FAN := 0
const WHEEL := 1
const RAIN := 2
const SPIRAL := 3
const SALVOS := {
	"corgi_bark": FAN, "corgi_dash": FAN, "corgi_biscuit": RAIN, "corgi_orbit": WHEEL, "corgi_bell": WHEEL,
	"wisp_ember": SPIRAL, "wisp_chain": FAN, "wisp_mist": SPIRAL, "wisp_echo": FAN, "wisp_lantern": WHEEL,
	"drake_meteor": RAIN, "drake_hearth": FAN, "drake_halo": WHEEL, "drake_scale": SPIRAL, "drake_comet": FAN,
	"octopus_net": SPIRAL, "octopus_buoys": WHEEL, "octopus_tentacle": FAN, "octopus_current": SPIRAL, "octopus_bubble": RAIN,
}
const BASIC := {"corgi":"corgi_dash", "wisp":"wisp_ember", "drake":"drake_comet", "octopus":"octopus_bubble"}

static func extra_count(rank: int) -> int:
	return [0, 0, 2, 2, 4, 4, 6, 6, 9][clampi(rank, 0, 8)]

static func skill_volley(run, family: String, rank: int, stats: Dictionary, targets: Array[Dictionary]) -> void:
	var count := extra_count(rank)
	if count == 0 or not SALVOS.has(family): return
	var aim: Vector2 = run.facing if targets.is_empty() else run._heading(run.player, targets[0].pos)
	var length := clampf(float(stats.get("reach", stats.get("radius", 200))) + 85.0, 190.0, 420.0)
	var power := maxf(8.0, float(stats.damage)) * float(run.skill_power) * (0.30 + rank * 0.055) / count
	var phase := fmod(float(run.elapsed) * 1.64, TAU)
	var pattern: int = SALVOS[family]
	for i in count:
		var u := (i + 0.5) / float(count)
		var dir := aim.rotated((u - 0.5) * 1.95)
		var origin: Vector2 = run.player + dir * 16.0
		var turn := 0.0
		if pattern == WHEEL or pattern == SPIRAL:
			dir = aim.rotated(phase + u * TAU)
			origin = run.player + dir * (24.0 if pattern == SPIRAL else 18.0)
			if pattern == SPIRAL: turn = 1.8 if family in ["wisp_ember", "octopus_current", "drake_scale"] else -1.8
		elif pattern == RAIN:
			var landing: Vector2 = run.player + aim * 110.0 if targets.is_empty() else targets[i % targets.size()].pos
			var side: float = (u - 0.5) * minf(length,160.0)
			origin = run._inside(landing + Vector2(side - 55.0, -112.0 - 26.0 * sin(u * PI)), 2.0)
			dir = run._heading(origin, landing + Vector2(side * .61, 19))
		var speed := 218.0 + 53.0 * sin(u * PI)
		var shot: Dictionary = run._add_bullet(origin, dir, speed, length, power, 6.8, "pet_salvo", false)
		shot.merge({"family":family, "color":stats.color, "turn":turn, "wait":0.085 * (i % 3), "pierces": int(rank >= 7)}, true)

		if family in ["octopus_net", "octopus_bubble", "octopus_current"]:
			shot.merge({"splash": 19.0, "slow": 0.23})

static func basic_volley(run) -> void:
	if run.level < 4 or not BASIC.has(run.role_id): return
	var pairs := mini(4, floori(float(run.level) / 4.0))
	var count := pairs * 2
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var lane := floori(i * 0.5) + 1
		var dir: Vector2 = run.facing.rotated(side * (0.12 + lane * 0.15))
		var origin: Vector2 = run.player + dir * 15.0
		var shot: Dictionary = run._add_bullet(origin, dir, 315.0, float(run.reach) + 45.0,
			float(run.damage) * (0.25 + pairs * 0.07) / count, 5.0, "pet_salvo", false)
		shot.merge({"family": BASIC[run.role_id], "color":run.ROLES[run.role_id].color, "wait":(lane - 1) * 0.05, "turn":side * 0.26})
		if run.role_id == "octopus":
			shot.merge({"splash": 17.0, "slow": 0.21})
