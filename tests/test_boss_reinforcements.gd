extends SceneTree

const Rules := preload("res://scripts/boss_challenge_rules.gd")
const Adds := preload("res://scripts/boss_reinforcements.gd")
const Step := 1.0/60.0
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(condition: bool, description: String) -> void:
	checks += 1
	if condition:return
	failures += 1
	push_error(description)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = "/tmp/homeward-reinforcement-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	verify(game.start_profile(1,false,"首领增援验收").is_empty(),"isolated profile")
	for boss: String in Rules.ROSTER:
		for difficulty in range(4):
			exercise(boss,difficulty)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	print("BOSS_REINFORCEMENTS ",checks," checks / ",failures," failures")
	quit(0 if failures == 0 else 1)

func exercise(boss: String,difficulty: int) -> void:
	verify(game.start_boss_challenge(boss,difficulty),"start "+boss)
	var fight = game.boss_challenge_run
	if not fight.active:return
	var adds = fight.reinforcements
	if difficulty < 2:
		for index in range(12*60):
			fight.tick(Step)
		verify(adds.units.is_empty() and adds.arrivals.is_empty(),"no summons on simple or normal")
		fight.stop("验收",false)
		return
	var expected := 3 if difficulty == 3 else 1
	verify(is_equal_approx(adds.remaining,Adds.FIRST_EXTREME_WAVE if difficulty==3 else 8.0),"first extreme summon appears sooner")
	var time := int(roundf(adds.remaining/Step))+1
	for index in range(time):
		fight.tick(Step)
	verify(adds.arrivals.size()==expected and game.zombies.size()==1,"summoning starts with a safe arrival warning")
	for arrival: Dictionary in adds.arrivals:
		verify(fight.is_open_at(arrival.position,Adds.RADIUS) and arrival.position.distance_to(game.player_pos)>=144.0,"telegraphed arrivals are walkable with a safe separation")
	for index in range(85):
		fight.tick(Step)
	verify(adds.units.size()==expected and game.zombies.size()==expected+1,"summoned units participate in the encounter")
	verify(adds.units.all(func(unit):return unit.summoned_by==boss),"all units match the active boss")
	if adds.units.is_empty():
		fight.stop("验收",false)
		return
	var melee: Dictionary=adds.units.filter(func(unit):return not unit.ranged)[0]
	var shooter: Array=adds.units.filter(func(unit):return unit.ranged)
	verify(shooter.size()==(1 if difficulty==3 else 0),"ranged reinforcements are extreme-only")
	adds.remaining=0.0
	adds.tick(fight,Step)
	verify(adds.units.size()+adds.arrivals.size()==expected+1 and not adds.arrivals.any(func(arrival):return arrival.ranged),"an overlapping wave respects the population cap and cannot add a second ranged unit")
	var full_count: int = adds.units.size()+adds.arrivals.size()
	adds.remaining=0.0
	adds.tick(fight,Step)
	verify(adds.units.size()+adds.arrivals.size()==full_count,"a full roster skips the next summon")
	var health: float=fight.remaining_health()
	game._hit_enemy(melee,3.0)
	verify(melee.health==melee.max_health-3.0 and fight.remaining_health()==health,"regular damage reduces only the summoned unit's HP")
	game._hit_enemy(melee,100.0)
	adds.tick(fight,Step)
	verify(not game.zombies.has(melee) and game.drops.is_empty() and game.corpses.is_empty(),"killed summon disappears without raid loot or a persistent corpse")
	if difficulty==3 and not shooter.is_empty():
		var unit: Dictionary=shooter[0]
		var center: Vector2=fight.center
		unit.pos=center+Vector2(168,0)
		unit.cooldown=0.0
		unit.windup=0.0
		game.player_pos=center+Vector2(130,164)
		adds.tick(fight,.01)
		verify(is_equal_approx(float(unit.windup),Adds.RANGED_WARNING),"ranged unit shows a complete aim warning")
		var aim: Vector2=unit.lock_dir
		game.player_pos+=Vector2(-44.0,0.0)
		var next_wave: float=adds.remaining
		adds.tick(fight,.20,true)
		verify(is_equal_approx(float(unit.windup),Adds.RANGED_WARNING) and unit.lock_dir==aim and is_equal_approx(float(adds.remaining),next_wave-.20),
			"arena-wide attacks pause the summoned unit's aimed shot while the arrival timer continues")
		adds.tick(fight,.20)
		verify(unit.lock_dir==aim and is_equal_approx(float(unit.windup),Adds.RANGED_WARNING-.20),"dodge may cross the locked aim before the attack launches")
		adds.tick(fight,1.0)
		verify(fight.barrage._bullets.any(func(bullet):return bullet.get("reinforcement",false) and Vector2(bullet.velocity).normalized().is_equal_approx(aim)),"actual bullet travels along the same warned vector")
		game._hit_enemy(fight.target,Rules.HEALTH[3]*.53)
		verify(fight.in_trial and fight.remaining_health()==Rules.HEALTH[3]*.75 and adds.units.is_empty() and adds.arrivals.is_empty() and not fight.barrage._bullets.any(func(bullet):return bullet.get("reinforcement",false)),"the first survival phase clears summoned units, warnings and shots")
	fight.stop("验收",false)
	verify(adds.units.is_empty() and adds.arrivals.is_empty(),"challenge exit leaves no summoned units or warnings")
