extends SceneTree

const Sim := preload("res://scripts/salvage_survival_sim.gd")
const Cards := preload("res://scripts/salvage_survival_cards.gd")
const Barrage := preload("res://scripts/salvage_barrage.gd")

var failures: Array[String] = []
var checks := 0

func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for role: String in Barrage.BASIC:
		for family: String in Cards.families(role):
			for rank in range(1, 9):
				check_skill(role, family, rank)
		check_basic(role)
	print("TIDEWATCH BARRAGE %d checks / %d failures" % [checks, failures.size()])
	for issue in failures:
		push_error(issue)
	quit(1 if not failures.is_empty() else 0)

func prepare(role: String) -> Sim:
	var sim := Sim.new()
	sim.start(role, 0, 531)
	sim.select_card(sim.offers[0].id)
	sim.spawn_in = 15
	sim.spawn("brute", sim.player + Vector2.RIGHT * 65)
	sim.enemies[0].health = 9999
	return sim

func check_skill(role: String, family: String, rank: int) -> void:
	var sim := prepare(role)
	sim.skills = {family: rank}
	sim.fire_cooldown = 15
	sim.tick(1.0 / 60.0, Vector2.ZERO)
	var volley := sim.bullets.filter(func(b): return b.kind == "pet_salvo")
	var count := Barrage.extra_count(rank)
	var desc := "%s rank %d" % [family, rank]
	verify(volley.size() == count, desc + " projectile count")
	if volley.is_empty():
		return
	var stats := Cards.skill_at(role, family, rank)
	var budget := 0.0
	var paths := {}
	for shot in volley:
		budget += float(shot.damage)
		paths[Vector2(shot.pos) + Vector2(shot.dir) * 23.0] = true
	verify(budget > 0.0 and budget <= maxf(8.0, stats.damage) * .75, desc + " shared damage budget")
	verify(count == paths.size(), desc + " distinct paths")
	var target := sim.enemies[0]
	var shot: Dictionary = volley[0]
	var hp: float = target.health
	var spent := sim._check_friendly_hit(shot, target.pos - Vector2.RIGHT * 24, target.pos + Vector2.RIGHT * 10)
	verify(float(target.health) < hp, desc + " damages target")
	verify(spent == (rank < 7), desc + " first contact consumes expected pierce")
	verify(sim.visuals.any(func(fx): return fx.kind == "pet_impact" and fx.flavor == family), desc + " paint on impact")
	if family in ["octopus_net", "octopus_bubble", "octopus_current"]:
		verify(float(target.slow_left) > 0.0 and float(target.slow) >= 0.23, desc + " ink splashes slow enemies")

func check_basic(role: String) -> void:
	var sim := prepare(role)
	for level in [1, 4, 8, 12, 16, 20]:
		sim.level = level
		sim.bullets.clear()
		sim.enemies[0].pos = sim.player + Vector2.RIGHT * 75
		sim.fire_cooldown = 0.0
		sim._attack(.02)
		var volley := sim.bullets.filter(func(b): return b.kind == "pet_salvo")
		var count := mini(4, floori(level / 4.0)) * 2
		verify(volley.size() == count, "%s level %d ordinary fan" % [role, level])
