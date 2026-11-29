extends SceneTree

const Raids = preload("res://scripts/raid_catalog.gd")
const PlayerStatus = preload("res://scripts/raid_player_status.gd")
const Encounters = preload("res://scripts/depth_encounters.gd")

var game
var roster: Array
var failures: Array[String] = []
var measured: Dictionary = {}
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks+=1
	if not condition:
		failures.append(description)
		push_error(description)

func fighter(kind: String) -> Dictionary:
	game.player_pos=game.world.spawn_position
	game.state.health=50000.0
	game.state.shield=0.0
	game.hurt_timer=0.0
	game.raid_status=PlayerStatus.new()
	game.projectiles.clear()
	var found := roster.filter(func(enemy):return enemy.kind==kind)
	var enemy: Dictionary = (found.front() if not found.is_empty() else roster.front()).duplicate(true)
	enemy.kind=kind
	enemy.pos=game.player_pos-Vector2(45.0,0.0)
	enemy.spawn_anchor=enemy.pos
	enemy.home=enemy.pos
	enemy.alert=10.0
	enemy.windup=.01
	enemy.stun=0.0
	enemy.shot_dir=Vector2.RIGHT
	enemy.aim_point=game.player_pos
	game.zombies=[enemy]
	return enemy

func injury(kind: String, base_damage: float) -> void:
	var unarmored: float = 50000.0-game.state.health
	var expected := base_damage*float(Raids.combat_profile(kind,"no_return").damage_mult)
	expected*=Raids.enemy_depth_damage(kind,10)*Raids.raid_damage_scale("heaven","no_return")
	measured[kind]=unarmored
	check(absf(unarmored-expected)<.001,"%s raw damage %.5f, expected %.5f"%[kind,unarmored,expected])

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-026-hit-range-%s"%OS.get_process_id())
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.game_mode="extraction"
	game.in_raid=true
	game.raid_tier="no_return"
	game.raid_depth=10
	game.raid_night=true
	game.world_seed=139
	game.world.raid_depth=10
	game.world.generate_zone("heaven",139)
	game.player_pos=game.world.spawn_position
	game._spawn_enemies()
	roster=game.zombies.duplicate()
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""

	fighter("depth_bomber")
	game._step_enemies(.05)
	var middle: Array = game.projectiles.filter(func(shot):return shot.get("style","")=="depth_bomb" and shot.pos.is_equal_approx(game.player_pos))
	check(middle.size()==1,"Three-hit bomb pattern produces its center hit")
	if not middle.is_empty():
		middle.front().life=.01
		game._tick_projectiles(.03)
	injury("depth_bomber",25.0)

	fighter("depth_wolf")
	game._step_enemies(.05)
	game._step_enemies(.10)
	var wolf_damage := 50000.0-float(game.state.health)
	measured.depth_wolf=wolf_damage
	check(absf(wolf_damage-float(game.state.max_health()+game.state.max_shield())*.30)<.001,"Wolf scales with player capacity after the rank overcount regression")

	fighter("night_witch")
	game._step_enemies(.05)
	game._tick_projectiles(.8)
	injury("night_witch",15.0)

	var ghost := fighter("ghost")
	ghost.ghost_phase="solid"
	ghost.ghost_left=2.0
	ghost.ghost_swing=.01
	game._step_enemies(.05)
	injury("ghost",14.0)

	fighter(Encounters.BLINDER)
	game._step_enemies(.05)
	game._tick_projectiles(.14)
	injury(Encounters.BLINDER,6.0)

	fighter("screamer")
	game._step_enemies(.05)
	injury("screamer",6.0)

	var brute := fighter("brute")
	brute.leap_origin=brute.pos
	brute.leap_target=brute.pos
	brute.leap_duration=.44
	brute.leap_left=.01
	game._step_enemies(.05)
	injury("brute",28.0)

	var volatile := fighter("volatile")
	volatile.shield=0.0
	game._hit_enemy(volatile,10000000.0)
	check(game.projectiles.size()==1 and absf(game.projectiles.front().life-1.0)<.001,"Death explosion retains a full warning")
	check(is_equal_approx(game.state.health,50000.0),"Volatile warning does not damage player")
	game._tick_projectiles(1.1)
	injury("volatile",27.5)

	check(measured.brute>measured.volatile and measured.volatile>measured.depth_bomber,"Heavy hits keep distinct strengths")
	check(measured.brute/measured.screamer<5.0,"Highest and lowest infected hits stay inside a 5:1 range")
	print("ENEMYHIT026 ",JSON.stringify({"checks":checks,"errors":failures,"damage":measured}))
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
