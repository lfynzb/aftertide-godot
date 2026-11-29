extends "res://tests/test_combat08.gd"

const Growth := preload("res://scripts/operator_progression.gd")
const STONE := "awaken_stone"
var folder := "/tmp/homeward-awakening-%d"%OS.get_process_id()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"角色觉醒验收").is_empty(),"isolated profile created")
	game.skip_tutorial()
	game.audio.set_process(false)
	game.audio.sounds.clear()
	for voice in game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	test_awakening_cost()
	test_base_awakening()
	test_medic()
	test_blink()
	test_monkey()
	test_dualgun()
	test_xuanwu()
	finish_challenge()
	test_raid_awakening_constraints()
	game.queue_free()
	await process_frame
	print("OPERATOR_AWAKENING %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func give(id: String,count: int) -> void:
	game.expedition.warehouse.append(game.state._entry(id,count,int(game.state.catalog[id].rarity)))

func material(id: String) -> int:
	return game.expedition.material_count(game.state,id)

func test_awakening_cost() -> void:
	var account: int=game.expedition.credits
	var legacy: Dictionary=game.operators.serialize()
	legacy.erase("awakenings")
	game.operators.deserialize(legacy)
	for role: String in Growth.TREES:
		check(not game.operators.is_awakened(role),"old slot does not auto-awaken "+role)
		var skill: String=Growth.MATERIALS[role]
		var stat: String=Growth.STAT_MATERIALS[role]
		check(not game.unlock_operator_awakening(role),"missing stone blocks awakening "+role)
		check(game.state.add_item(STONE,1,6),"carried stone contributes to cost")
		give(skill,3)
		give(stat,2)
		var info: Dictionary=game.operators.awakening_preview(role)
		check(info.available and info.costs.size()==1 and info.costs[0].required==1,"one affordable stone requirement is visible")
		if role=="medic":
			var actual_save: String=game.save_path
			var blocked := folder.path_join("occupied-save")
			DirAccess.make_dir_recursive_absolute(blocked)
			game.save_path=blocked
			check(not game.unlock_operator_awakening(role) and not game.operators.is_awakened(role),"failed save rolls back the flag")
			check(material(STONE)==1 and material(skill)==3 and material(stat)==2,"failed save returns the stone and preserves other materials")
			game.save_path=actual_save
		check(game.unlock_operator_awakening(role) and game.operators.is_awakened(role),"pays once and unlocks "+role)
		check(material(STONE)==0 and material(skill)==3 and material(stat)==2 and game.expedition.credits==account,"only the stone is consumed")
		check(not game.unlock_operator_awakening(role),"repeated unlock cannot charge again")
	check(game.load_game(),"reload current character slot")
	for role: String in Growth.TREES:
		check(game.operators.is_awakened(role) and game.operators.talent_level(role)==0,"base-rank awakening survives a reload "+role)
	check(game.start_profile(2,false,"独立存档").is_empty(),"a second slot can start")
	check(not game.operators.is_awakened("medic"),"awakening is confined to the original slot")
	check(game.start_profile(1,true).is_empty() and game.operators.is_awakened("medic"),"original slot retains awakening")

func enter(role: String,rank: int=3) -> void:
	finish_challenge()
	game.operators.talents[role]={"skill":rank,"stats":[]}
	check(game.select_operator(role),"select awakened role "+role)
	check(game.start_boss_challenge("breaker",0,"standard"),"enter challenge as "+role)
	game.hud.close_panels()
	game.paused=false
	game.focus_paused=false
	center=game.boss_challenge_run.center

func finish_challenge() -> void:
	if game.is_boss_challenge():game.boss_challenge_run.stop("测试结束",false)

func test_base_awakening() -> void:
	enter("medic",0)
	game.state.health=20.0
	check(game.use_operator_skill(),"base awakened medic creates smoke")
	game.operators.tick(1.0)
	check(game.state.health==26.0 and game.use_operator_skill() and game.state.health==56.0,"base medic can heal and condense without skill ranks")
	enter("weichong",0)
	var origin: Vector2=game.player_pos
	check(game.operators.begin_blink_aim() and game.operators.release_blink_aim(Vector2.RIGHT),"base awakened blink arms a recall")
	check(game.operators.begin_blink_aim() and game.operators.release_blink_aim(Vector2.DOWN) and game.player_pos.is_equal_approx(origin),"base blink recall works with its only charge already spent")
	check(is_equal_approx(game.operators.blink_guard_remaining,.25),"base recall has its awakening protection")
	enter("monkey",0)
	game.player_pos=center+Vector2(0,164)
	game.use_operator_skill()
	game.player_pos+=Vector2(40,0)
	check(game.use_operator_skill() and game.operators.decoy_health==1.0,"base clone can swap while retaining its single challenge block")
	enter("dualgun",0)
	game.use_operator_skill()
	var target: Dictionary=game.boss_challenge_run.target
	check(game.operators.divine_echo_damage(target,20.0)==20.0 and game.operators.divine_echo_damage(target,20.0)==20.0 and game.operators.divine_echo_damage(target,20.0)==28.0,"base Divine can trigger its third-hit echo")
	enter("xuanwu",0)
	game.player_pos=center+Vector2(0,73)
	game.use_operator_skill();game.operators.tick(1.0)
	var health: float=game.boss_challenge_run.target.health
	check(game.use_operator_skill() and is_equal_approx(health-float(game.boss_challenge_run.target.health),30.0),"base guardian converts its sixty-point shield")

func test_medic() -> void:
	enter("medic")
	var operator=game.operators
	game.state.health=25.0
	game.boss_challenge_run.slow_remaining=2.0
	check(game.use_operator_skill(),"first cast deploys healing smoke")
	check(not game.use_operator_skill(),"cannot recast in the first second")
	operator.tick(1.1)
	var before: float=game.state.health
	check(game.use_operator_skill(),"second cast converts the remaining smoke")
	check(is_equal_approx(game.state.health,before+30.0) and operator.smoke_remaining==0.0,"heal is capped at 30 and smoke ends")
	check(game.boss_challenge_run.slow_remaining==0.0 and operator.challenge_skill_uses==2,"clears the slow without spending a second challenge use")

func test_blink() -> void:
	enter("weichong")
	var operator=game.operators
	var start: Vector2=game.player_pos
	check(operator.begin_blink_aim() and operator.release_blink_aim(Vector2.RIGHT),"first blink arms a return point")
	check(game.player_pos.distance_to(start)>20.0,"ordinary blink moved")
	var charges: int=operator.blink_charges
	operator.tick(.8)
	check(operator.begin_blink_aim() and operator.release_blink_aim(Vector2.UP),"second press and release returns to the anchor")
	check(game.player_pos.is_equal_approx(start) and operator.blink_charges==charges and operator.challenge_skill_uses==2,"return spends neither charge nor use")
	check(is_equal_approx(operator.blink_guard_remaining,.25),"challenge return grants brief protection")
	check(operator.begin_blink_aim() and operator.release_blink_aim(Vector2.RIGHT),"second blink creates a fresh anchor")
	var moved: Vector2=game.player_pos
	check(operator.begin_blink_aim(),"recall can be aimed after the final charge")
	operator.tick(18.1)
	charges=operator.blink_charges
	check(not operator.release_blink_aim(Vector2.UP) and game.player_pos==moved and operator.blink_charges==charges,"expired held recall never becomes a new blink")

func test_monkey() -> void:
	enter("monkey")
	var operator=game.operators
	game.player_pos=center+Vector2(0,164)
	check(game.use_operator_skill(),"first cast leaves the clone")
	var old_clone: Vector2=operator.decoy_pos
	var clone_hp: float=operator.decoy_health
	game.player_pos+=Vector2(81,0)
	var old_player: Vector2=game.player_pos
	operator.on_interaction()
	check(game.use_operator_skill(),"second cast swaps the two positions")
	check(game.player_pos==old_clone and operator.decoy_pos==old_player and operator.decoy_health==clone_hp,"swap preserves decoy HP and changes both positions")
	check(not game.player_is_concealed() and not game.use_operator_skill() and operator.challenge_skill_uses==2,"swap only once and never renews invisibility or charges")

func test_dualgun() -> void:
	enter("dualgun")
	check(game.use_operator_skill(),"start divine pistols")
	var target: Dictionary=game.boss_challenge_run.target
	var shot_damage: float=game.player_weapon_stats().damage
	game.player_pos=target.pos+Vector2(60,0)
	game.player_facing=Vector2.LEFT
	var health: float=target.health
	for index in range(3):
		game.cooldown=0.0
		game._attack()
	check(is_equal_approx(health-float(target.health),shot_damage*3.4),"third uninterrupted shot adds 40 percent exactly once")
	health=target.health
	for direction in [Vector2.LEFT,Vector2.LEFT,Vector2.RIGHT,Vector2.LEFT]:
		game.cooldown=0.0
		game.player_facing=direction
		game._attack()
	check(is_equal_approx(health-float(target.health),shot_damage*3.0),"miss breaks the echo streak")

func test_xuanwu() -> void:
	enter("xuanwu")
	var operator=game.operators
	game.player_pos=center+Vector2(0,73)
	check(game.use_operator_skill(),"first cast raises the shield")
	check(not game.use_operator_skill(),"shield needs one second before release")
	operator.tick(1.1)
	var barrage=game.boss_challenge_run.barrage
	for offset in [Vector2(20,0),Vector2(160,0)]:
		barrage._bullets.append({"position":game.player_pos+offset,"velocity":Vector2.ZERO,"radius":4.5,"slow":0.0})
	var target: Dictionary=game.boss_challenge_run.target
	var health: float=target.health
	check(game.use_operator_skill(),"second cast releases shield energy")
	check(is_equal_approx(health-float(target.health),40.0) and operator.guardian_shield==0.0,"shield energy deals one capped burst")
	check(barrage._bullets.size()==1 and operator.challenge_skill_uses==2,"nearby ordinary bullet cleared once, far bullet remains")
	check(not game.use_operator_skill(),"spent shield cannot release again")

func enter_raid_awakening(role: String) -> void:
	if game.in_raid:
		game.in_raid=false
		game._switch_raid_world("base",false)
	check(game.select_operator(role),"select awakened raid role "+role)
	game._switch_raid_world("harbor",true)
	game.world.structures.clear()
	game.in_raid=true
	game.raid_tier="normal"
	game.hud.close_panels()
	game.paused=false;game.focus_paused=false
	center=find_clear()
	game.player_pos=center
	game.player_facing=Vector2.RIGHT
	game.state.health=game.state.max_health()
	game.state.stamina=game.state.max_stamina()
	game.effects.clear();game.projectiles.clear();game.zombies.clear()

func test_raid_awakening_constraints() -> void:
	enter_raid_awakening("medic")
	game.state.skills.health=20
	game.state.health=30.0
	check(game.use_operator_skill(),"raid smoke deploys")
	game.operators.tick(1.05)
	game.state.health=30.0
	check(game.use_operator_skill() and game.state.health==75.0,"raid smoke condensation is capped at 45")
	game.operators.cooldown=0.0
	game.use_operator_skill();game.operators.tick(1.05)
	game.state.health=game.state.max_health()-2.0
	check(game.use_operator_skill() and game.state.health==game.state.max_health(),"condensation never overheals")
	check(game.operators.info().description.contains("45") and game.operators.info().awakened,"field skill tooltip includes contextual awakening")
	game.operators.talents.medic.skill=0
	game.operators.cooldown=0.0
	game.state.health=30.0
	game.use_operator_skill();game.operators.tick(1.0)
	check(game.state.health==36.0,"base awakened raid smoke restores six life per second")
	check(game.use_operator_skill() and game.state.health==72.0,"base awakened raid smoke has meaningful remaining healing to condense")
	enter_raid_awakening("weichong")
	var origin: Vector2=game.player_pos
	check(game.operators.begin_blink_aim() and game.operators.release_blink_aim(Vector2.RIGHT),"raid blink arms recall")
	var charges: int=game.operators.blink_charges
	game.operators.tick(2.0)
	check(game.operators.begin_blink_aim() and game.operators.release_blink_aim(Vector2.DOWN),"raid recall returns through release input")
	check(game.player_pos.is_equal_approx(origin) and game.operators.blink_charges==charges and is_equal_approx(game.operators.blink_guard_remaining,.60),"raid recall uses no extra charge and grants 0.6 seconds protection")
	game.operators.blink_anchor_pos=Vector2(INF,INF)
	game.operators.blink_anchor_remaining=2.0
	check(not game.use_operator_skill() and game.player_pos==origin and game.operators.blink_anchor_remaining==2.0,"blocked recall preserves its opportunity and player position")
	game.operators.tick(4.0)
	check(not game.operators.info().can_recast,"phase anchor expires")
	enter_raid_awakening("monkey")
	game.use_operator_skill()
	var hp: float=game.operators.decoy_health
	game.player_pos=center+Vector2(315,0)
	check(not game.use_operator_skill() and game.operators.decoy_swap_available,"clone beyond 300 cannot be swapped")
	game.player_pos=center+Vector2(45,0)
	var before: Vector2=game.player_pos
	check(game.use_operator_skill() and game.player_pos==center and game.operators.decoy_pos==before and game.operators.decoy_health==hp,"raid clone swap preserves HP")
	game.operators.decoy_swap_available=true
	var snapshot: Dictionary=game.operators.serialize()
	game.in_raid=false
	game.operators.deserialize(snapshot)
	check(game.operators.decoy_swap_available,"saved clone swap survives deserialize before raid context")
	game.in_raid=true
	enter_raid_awakening("dualgun")
	game.use_operator_skill()
	var target := enemy("zombie",center+Vector2(65,0))
	target.health=100000.0;target.max_health=100000.0;target.shield=0.0
	game.zombies=[target]
	var losses: Array[float]=[]
	for shot in range(3):
		var health: float=target.health
		game.cooldown=0.0
		game._attack()
		losses.append(health-float(target.health))
	check(losses[0]>0.0 and is_equal_approx(losses[1],losses[0]) and is_equal_approx(losses[2],losses[0]*1.40),"actual raid Divine damage includes one echo on the third hit")
	var other := {"id":"other_echo_target","pos":center}
	game.operators.divine_echo_damage(target,30.0)
	game.operators.divine_echo_damage(target,30.0)
	check(game.operators.divine_echo_damage(other,30.0)==30.0 and game.operators.divine_echo_streak==1,"new target resets Divine sequence")
	game.operators.tick(11.0)
	check(game.operators.divine_echo_streak==0,"expiry clears Divine sequence")
	enter_raid_awakening("xuanwu")
	target=enemy("zombie",center+Vector2(65,0))
	target.health=100000.0;target.max_health=100000.0;target.shield=0.0;target.innate_armor=0.0;target.biological_schema=2
	target.gear_pressure={"armor":1.0,"shield":1.0,"shield_regen":1.0}
	game.zombies=[target]
	game.use_operator_skill();game.operators.tick(1.05)
	var health: float=target.health
	check(game.use_operator_skill() and is_equal_approx(health-float(target.health),450.0),"raid Xuanwu converts remaining shield with a 450 cap")
	check(game.operators.guardian_pulse_radius==175.0 and game.operators.guardian_remaining==0.0 and not game.use_operator_skill(),"raid shock uses a 175 radius and resolves once")
