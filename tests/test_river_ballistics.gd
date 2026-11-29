extends SceneTree

const Laser := preload("res://scripts/weapon_laser.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.save_directory_override = OS.get_temp_dir().path_join("aftertide-river-" + str(OS.get_process_id()))
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.session_started = true
	game.game_mode = "extraction"
	game.raid_tier = "normal"
	game.in_raid = true
	game._switch_raid_world("dam",true)
	game.hud.close_panels()
	game.focus_paused = false
	var west := Vector2(1184,1300)
	var east := Vector2(1544,1300)
	verify(game.world.is_walkable(west) and game.world.is_walkable(east),"dam river test begins with two accessible banks")
	var middle := west.lerp(east,.5)
	verify(not game.world.is_walkable(middle) and game.world.is_projectile_clear(middle),"water blocks movement but not projectiles")
	verify(not game.raid_footpaths.corridor(game.world,west,east,13.0),"direct enemy route still requires dry ground")
	verify(game._move(west,east-west,12.0).x<middle.x,"player cannot run across the river")
	game._sight_query_cache_enabled = true
	verify(not game._line_clear(west,east) and game._shot_line_clear(west,east),"ground and ballistic sight cache the same segment separately")
	game._sight_query_cache_enabled = false
	game._sight_query_cache.clear()
	game.player_pos = west
	game.player_facing = Vector2.RIGHT
	var width := west.distance_to(east)
	var foe: Dictionary = game.zombies[0]
	foe.pos = east
	foe.health = 500.0
	foe.max_health = 500.0
	foe.shield = 0.0
	game.zombies = []
	verify(Laser.clear_distance(game,west,Vector2.RIGHT,width)==width,"laser reaches the far bank")
	game.zombies = [foe]
	verify(is_same(game._trace_player_pellet(Vector2.RIGHT,width+20.0).enemy,foe),"player bullet hits an enemy across water")
	verify(Laser.clear_distance(game,west,Vector2.RIGHT,width)<width,"laser still stops at an actor across the river")
	var firearm: Dictionary = game.state._entry("m4a1",1,0)
	firearm.ammo = 6
	game.state.inventory.append(firearm)
	game.state.equipped.weapon = firearm.uid
	game.state.active_weapon_slot = "weapon"
	game.state.health = 100.0
	game.rng.seed = 139
	game._attack()
	verify(foe.health<500.0 and firearm.ammo==5,"firing a loaded weapon damages the enemy across water")
	var boss: Dictionary=foe.duplicate(true)
	boss.merge({"kind":"boss","boss_variant":"breaker","pos":east-Vector2(34,-28),"facing":Vector2.RIGHT},true)
	game.zombies=[boss]
	game.raid_forge=game.ForgeTasks.begin("dam",2,game.world_seed)
	game._forge_shoot_fixture(west,east,"remington870")
	verify(float(boss.get("forge_shield_open",0.0))>game.raid_elapsed,"a shot across water opens the far-bank mission fixture")
	game.raid_forge.clear()
	game.zombies=[foe]
	foe.merge({"kind":"gunner","home":east,"spawn_anchor":east,"health":500.0,"windup":0.0,
		"stun":0.0,"cooldown":0.0,"alert":0.0,"normal_loadout_checked":true,"loadout":[firearm.duplicate(true)]},true)
	game._update_enemies(.02)
	verify(float(foe.windup)>0.0 and foe.seen_tracking,"armed enemy can aim at a target across the river")
	foe.pos = east
	game.state.health = 100.0
	game.state.shield = 0.0
	game.hurt_timer = 0.0
	game.projectiles = [enemy_bullet(east)]
	game._tick_projectiles(.8)
	verify(game.state.health<100.0,"enemy bullet crosses the river and hits the player")
	game.world.structures.append({"type":"wall","pos":east-Vector2(18,0),"rotation":1})
	game.zombies = [foe]
	verify(not game._shot_line_clear(west,east),"standing wall protects the far bank")
	verify(game._trace_player_pellet(Vector2.RIGHT,width+20.0).enemy==null,"player bullet stops at the wall beyond the water")
	game.zombies.clear()
	verify(Laser.clear_distance(game,west,Vector2.RIGHT,width)<width-10.0,"laser stops at the same wall")
	game.state.health = 100.0
	game.state.shield = 0.0
	game.hurt_timer = 0.0
	game.projectiles = [enemy_bullet(east)]
	game._tick_projectiles(.8)
	verify(game.projectiles.is_empty() and game.state.health==100.0,"a wall still stops an enemy bullet")
	verify(not game.world.is_projectile_clear(Vector2.ZERO),"world boundary still stops projectiles")
	game.world.structures.clear()
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.queue_free()
	await process_frame
	print("RIVER BALLISTICS %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func enemy_bullet(origin: Vector2) -> Dictionary:
	return {"pos":origin,"velocity":Vector2.LEFT*500.0,"life":1.7,"kind":"bullet","radius":4.0,"damage":20.0}
