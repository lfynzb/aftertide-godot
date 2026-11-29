extends "res://tests/test_combat08.gd"

var folder := "/tmp/homeward-challenge-operators-%d" % OS.get_process_id()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"首领挑战技能验收").is_empty(),"isolated career opens")
	test_challenge_medic()
	test_challenge_blink()
	test_role_damage_growth()
	test_challenge_decoy()
	test_challenge_divine()
	test_challenge_guardian()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("CHALLENGE_OPERATORS %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func enter(role: String,rank: int) -> void:
	if game.is_boss_challenge():game.boss_challenge_run.stop("验收结束")
	game.operators.talents[role]={"skill":rank,"stats":[0,1,2,3]}
	check(game.select_operator(role),"select "+role)
	check(game.start_boss_challenge("breaker",0,"standard"),"enter free challenge "+role)
	game.hud.close_panels()
	game.paused=false
	game.focus_paused=false
	check(game.operators.challenge_skill_uses==3,"fresh encounter starts with three casts")

func test_challenge_medic() -> void:
	for rank in [0,2]:
		enter("medic",rank)
		game.state.health=120
		check(game.use_operator_skill(),"medic creates a healing cloud")
		game.operators.tick(.5)
		check(game.state.health==(123.0 if rank==0 else 124.5),"challenge cloud heals at six or nine per second")
		check(not game.player_is_concealed(),"challenge healing has no concealment against the boss")
		check(not game.use_operator_skill() and game.operators.challenge_skill_uses==2,"failed rapid recast spends nothing")
		for index in range(2):
			game.operators.tick(22.0)
			check(game.use_operator_skill(),"cast after the original cooldown")
		game.operators.tick(22.0)
		check(not game.use_operator_skill() and game.operators.info().challenge_uses==0 and game.operators.info().charges==0,"fourth cast remains blocked after cooldown")

func test_challenge_blink() -> void:
	for rank in [0,1,3]:
		enter("weichong",rank)
		check(game.operators.begin_blink_aim() and game.operators.challenge_skill_uses==3,"aiming does not spend a cast")
		var direction: Vector2=game.player_pos.direction_to(game.boss_challenge_run.center)
		check(game.operators.release_blink_aim(direction),"blink moves at a legal aim point")
		check(game.operators.blink_guard_remaining==[0.0,.45,.45,.65][rank],"challenge guard uses capped duration")
		check(game.operators.blink_sequence==1 and game.operators.challenge_skill_uses==2,"one successful cast marks teleport and spends one use")

func test_role_damage_growth() -> void:
	enter("weichong",0)
	var boss: Dictionary=game.boss_challenge_run.target
	game.player_pos=boss.pos+Vector2(65,0)
	game.player_facing=game.player_pos.direction_to(boss.pos)
	var stats: Dictionary=game.player_weapon_stats()
	var original_health: float=boss.health
	game._attack()
	check(is_equal_approx(game.state.operator_bonus("damage"),.20),"learned damage nodes are available in challenges")
	check(is_equal_approx(original_health-float(boss.health),float(stats.damage)*1.20),"role damage adds to the normalized weapon hit without changing its model stats")

func test_challenge_decoy() -> void:
	for rank in [0,2,3]:
		enter("monkey",rank)
		var boss: Dictionary=game.zombies[0]
		game.player_pos=boss.pos+Vector2(65,0)
		var original_health: float=boss.health
		check(game.use_operator_skill(),"monkey leaves a decoy")
		var limit := 2 if rank>=3 else 1
		check(game.operators.challenge_decoy_blocks()==limit,"decoy budget equals planned bullet capacity")
		for index in range(limit):
			check(game.operators.absorb_challenge_decoy_hit(),"normal bullet is consumed by decoy")
		check(not game.operators.absorb_challenge_decoy_hit(),"spent decoy cannot consume more bullets")
		check(is_equal_approx(boss.health,original_health-(160.0 if rank>=2 else 0.0)),"decoy blast does exactly the planned challenge damage")

func test_challenge_divine() -> void:
	for rank in range(4):
		enter("dualgun",rank)
		var boss: Dictionary=game.boss_challenge_run.target
		game.player_pos=boss.pos+Vector2(65,0)
		game.player_facing=Vector2.LEFT
		var standard_weapon: Dictionary=game.state.get_active_weapon()
		var original_ammo: int=standard_weapon.ammo
		var health_before: float=boss.health
		game._attack()
		check(standard_weapon.ammo==original_ammo-1 and boss.health<health_before,"normal loadout attack can hit in the standalone arena")
		var original: Dictionary=game.state.serialize()
		check(game.use_operator_skill(),"dual pistols activate")
		var stats: Dictionary=game.player_weapon_stats()
		check(is_equal_approx(stats.damage/stats.cooldown,[115.0,123.0,123.0,135.0][rank]),"divine stats use attack duration to hit the correct DPS")
		check(game.operators.divine_remaining==(5.0 if rank<2 else 10.0),"divine duration preserved")
		health_before=boss.health
		game._attack()
		game._reload()
		check(is_equal_approx(boss.health,health_before-float(stats.damage)),"one divine shot deals its normalized damage against the live boss")
		check(game.state.serialize()==original and game.reload_timer==0.0,"temporary weapon still avoids touching loadout or reloading")

func test_challenge_guardian() -> void:
	for rank in range(4):
		enter("xuanwu",rank)
		var capacity: float=[60.0,60.0,75.0,90.0][rank]
		check(game.use_operator_skill() and game.operators.guardian_shield==capacity,"guardian turns on with prescribed capacity")
		var hp: float=game.state.health
		game.boss_challenge_run.receive_hit(50,game.boss_challenge_run.center)
		check(game.state.health==hp and game.operators.guardian_shield==capacity-50.0,"challenge hit uses the flat guardian shield")
		game.boss_challenge_run.tick(.55)
		game.boss_challenge_run.receive_hit(capacity,game.boss_challenge_run.center)
		check(game.operators.guardian_shield==0.0 and game.state.health==hp-50.0,"only shield overflow removes life")
		check((game.operators.guardian_pulse_remaining>0)==(rank>=1),"only upgraded guardian has the break pulse")
	game.boss_challenge_run.stop("验收结束")
