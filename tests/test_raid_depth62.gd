extends SceneTree
## Walk through the normal deployment and save paths for cumulative raid tiers.

const Raids := preload("res://scripts/raid_catalog.gd")
var game: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failures+=1
		push_error("RAID_DEPTH_62 "+label)

func run() -> void:
	for map_id in ["dam","lab","harbor"]:
		expect(Raids.available_tiers(map_id)==["normal","confidential","black","despair","no_return"],"%s offers the new tiers"%map_id)
		expect(Raids.entry_fee(map_id,"black")<Raids.entry_fee(map_id,"despair") and Raids.entry_fee(map_id,"despair")<Raids.entry_fee(map_id,"no_return"),"%s high-tier fees increase"%map_id)
		expect(Raids.armor_series_weights(map_id,"despair")[3]<Raids.armor_series_weights(map_id,"no_return")[3],"%s high tiers retain armor progression"%map_id)
	var damage_curve := [[1.0,1.5,1.5,3.0,3.0,6.0,6.0,8.0,10.0,11.0,12.0],[1.0,2.0,2.0,4.0,4.0,8.0,8.0,10.0,12.0,13.0,14.0],[1.0,1.5,1.5,3.0,3.0,6.0,6.0,8.0,8.0,9.0,10.0]]
	var health_curve := [[1.0,1.0,2.0,2.0,4.0,4.0,6.0,8.0,12.0,14.0,16.0],[1.0,2.0,4.0,4.0,8.0,8.0,10.0,12.0,14.0,16.0,18.0],[1.0,2.0,4.0,4.0,8.0,8.0,10.0,12.0,14.0,16.0,18.0]]
	for i in range(3):
		var kind: String = ["gunner","flamer","boss"][i]
		for depth in range(Raids.MAX_NO_RETURN_DEPTH+1):
			expect(Raids.enemy_depth_damage(kind,depth)==damage_curve[i][depth]+(0.5 if depth>0 else 0.0),"%s damage scale at %d"%[kind,depth])
			expect(Raids.enemy_depth_health(kind,depth)==health_curve[i][depth]+(1.0 if depth>0 else 0.0),"%s health scale at %d"%[kind,depth])
	for rank in range(Raids.MAX_NO_RETURN_DEPTH+1):
		expect(is_equal_approx(Raids.enemy_armor_penetration("no_return",rank),250.0 if rank==0 else rank*500.0),"enemy armor penetration increases at rank %d"%rank)
	expect(is_equal_approx(Raids.enemy_armor_penetration("no_return",100),5000.0) and Raids.enemy_armor_penetration("black",10)==0.0 and Raids.enemy_armor_penetration("despair",10)==0.0,"armor penetration caps at rank ten and only applies to No Return")
	var legacy := ExpeditionState.new()
	legacy.reset(SurvivalState.new())
	var old_run := {"raid_id":"old-clear","tier":"no_return","depth":8,"success":true,"all_bosses_defeated":true}
	legacy.deserialize({"no_return_unlocked":true,"no_return_unlocked_rank":9,"history":[old_run]})
	expect(legacy.no_return_unlocked_rank==0 and legacy.history.size()==1,"migration clears old unlocks while retaining action history")
	legacy.record_result({"raid_id":"skip-try","tier":"no_return","depth":4,"success":true,"all_bosses_defeated":true},true)
	expect(legacy.no_return_unlocked_rank==0,"a resumed pre-reset high rank cannot skip the new requirement")
	legacy.record_result({"raid_id":"no-boss","tier":"no_return","depth":0,"success":true},true)
	legacy.record_result({"raid_id":"missing-extraction","tier":"no_return","depth":0,"success":false,"all_bosses_defeated":true},true)
	legacy.record_result({"raid_id":"challenge_training","tier":"no_return","depth":0,"success":true,"all_bosses_defeated":true},true)
	expect(legacy.no_return_unlocked_rank==0,"an extraction without bosses, death, or a challenge cannot advance the ladder")
	legacy.record_result({"raid_id":"first-clear","tier":"no_return","depth":0,"success":true,"all_bosses_defeated":true},true)
	expect(legacy.no_return_unlocked_rank==1,"a verified standard full clear unlocks rank one")
	var saved := legacy.serialize()
	saved.history=[]
	legacy.deserialize(saved)
	expect(legacy.no_return_unlocked_rank==1,"progress under the new rule survives reload and history rollover")
	legacy.no_return_unlocked_rank=Raids.MAX_NO_RETURN_DEPTH
	legacy.record_result({"raid_id":"complete-max","tier":"no_return","depth":Raids.MAX_NO_RETURN_DEPTH,"success":true,"all_bosses_defeated":true},true)
	expect(legacy.no_return_unlocked_rank==Raids.MAX_NO_RETURN_DEPTH and not legacy.can_deploy_no_return_rank(Raids.MAX_NO_RETURN_DEPTH+1),"success at the cap does not create a new rank")

	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-raid-depth62-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	expect(game.start_profile(1,false,"深档验收").is_empty(),"create first isolated profile")
	game.expedition.credits=50000000
	game.state.health=game.state.max_health()
	var initial_balance: int=game.expedition.credits
	await show_depth_selector(0)
	game.deploy_raid("dam","no_return",1)
	expect(not game.in_raid and game.expedition.credits==initial_balance,"locked level cannot charge entry")
	game.deploy_raid("dam","black",3)
	expect(not game.in_raid and game.expedition.credits==initial_balance,"no-return depth is invalid for other modes")
	game.deploy_raid("dam","normal")
	var plain_zombie:Dictionary=game.zombies.filter(func(enemy):return enemy.kind=="zombie").front()
	expect(is_equal_approx(float(plain_zombie.max_health),262.5),"standard-difficulty infected have 30% less health")
	game.return_after_death("标准难度测试退场")
	game.deploy_raid("dam","no_return")
	expect(game.in_raid and game.active_raid_depth()==0,"base no-return is available on the first map")
	var baseline := {}
	for enemy in game.zombies:
		baseline[enemy.id]={"health":enemy.max_health,"radius":enemy.territory_radius}
	var base_cooldown: float=game._biological_tempo().cooldown
	var human: Dictionary={}
	var zombie: Dictionary={}
	for enemy in game.zombies:
		if Raids.is_human(enemy.kind):human=enemy
		elif enemy.kind!="boss":zombie=enemy
	expect(not human.is_empty() and not zombie.is_empty(),"sample human and biological enemies exist")
	var bullet: float=game._enemy_bullet_damage(human,.01)
	var innate: float=game._enemy_combat_profile(zombie).damage_mult
	game.raid_depth=5
	expect(is_equal_approx(game._enemy_bullet_damage(human,.01),bullet*6.5),"human shots scale after the existing 6.1 cap")
	expect(is_equal_approx(game._enemy_combat_profile(zombie).damage_mult,innate*8.5),"zombie skills and melee use the cumulative damage scale")
	expect(is_equal_approx(float(game._biological_tempo().cooldown),base_cooldown*1.25),"zombie interval lengthens in deeper tiers")
	game._spawn_enemies()
	var sampled := {}
	for enemy in game.zombies:
		var classification := "boss" if enemy.kind=="boss" else "human" if Raids.is_human(enemy.kind) else "zombie"
		if sampled.has(classification):continue
		sampled[classification]=true
		var old: Dictionary=baseline[enemy.id]
		expect(is_equal_approx(float(enemy.max_health),float(old.health)*Raids.enemy_depth_health(enemy.kind,5)),"spawned %s gets the intended HP"%classification)
		if classification=="boss":expect(is_equal_approx(float(enemy.territory_radius),float(old.radius)*1.3),"boss has larger territory at depth 5")
	expect(sampled.size()==3,"tested all three categories")
	game.raid_depth=0
	game.return_after_death("深档测试退场")
	expect(not game.expedition.no_return_unlocked,"failed baseline extraction keeps depth locked")
	for defeated_index in [0,1]:
		game.deploy_raid("lab","no_return")
		var field_bosses: Array = game.zombies.filter(func(enemy):return enemy.kind=="boss")
		field_bosses[defeated_index].health=0.0
		game.raid_relay_active=true
		game._finish_extraction()
		expect(game.expedition.no_return_unlocked_rank==0 and game.raid_report.bosses_defeated==1,"partial boss counts across separate raids do not combine")
	game.deploy_raid("dam","no_return")
	mark_bosses_defeated()
	game.raid_relay_active=true
	var valid_save_path: String = game.save_path
	game.save_path=game.save_directory_override
	game._finish_extraction()
	expect(game.in_raid and game.expedition.no_return_unlocked_rank==0,"failed extraction save rolls back the unlock and restores the raid")
	game.save_path=valid_save_path
	game._finish_extraction()
	expect(game.expedition.no_return_unlocked_rank==1 and not game.in_raid,"successful standard extraction unlocks only rank one")
	await show_depth_selector(1)
	var after_standard: int = game.expedition.credits
	game.deploy_raid("lab","no_return",2)
	expect(not game.in_raid and game.expedition.credits==after_standard,"skipping rank one is rejected before charging fees")
	game.deploy_raid("lab","no_return",1)
	expect(game.in_raid and game.active_raid_depth()==1,"rank one unlock applies on the next map")
	game.return_after_death("未撤离")
	expect(game.expedition.no_return_unlocked_rank==1,"failed rank one keeps rank two locked")
	for rank in range(1,Raids.MAX_NO_RETURN_DEPTH):
		var map: String = ["dam","lab","harbor","hell","heaven"][(rank-1)%5]
		if rank>=8:
			await show_depth_selector(rank)
			var balance: int=game.expedition.credits
			game.deploy_raid(map,"no_return",rank+1)
			expect(not game.in_raid and game.expedition.credits==balance,"locked rank %d cannot be entered or charged"%[rank+1])
		game.deploy_raid(map,"no_return",rank)
		expect(game.in_raid and game.active_raid_depth()==rank and game.world.raid_depth==rank,"entered unlocked rank %d on %s"%[rank,map])
		if rank==8:test_legacy_boss_health()
		if map in ["hell","heaven"]:
			for enemy: Dictionary in game.zombies:
				if enemy.kind=="boss":enemy.health=0.0
			var progress: Vector2i = game.raid_boss_progress()
			expect(progress.x==progress.y-1,"defeating only the first form does not count as clearing a two-phase boss")
		mark_bosses_defeated()
		game.raid_relay_active=true
		game._finish_extraction()
		expect(game.expedition.no_return_unlocked_rank==rank+1 and int(game.raid_report.no_return_unlocked_rank)==rank+1,"rank %d extraction only unlocks the next rank"%rank)
	game.deploy_raid("lab","no_return",Raids.MAX_NO_RETURN_DEPTH)
	expect(game.in_raid and game.active_raid_depth()==10 and game.world.raid_depth==10,"rank ten runs after sequential extractions")
	test_depth_armor()
	test_enemy_armor_bypass()
	var boss: Dictionary = game.zombies.filter(func(enemy):return enemy.kind=="boss").front()
	var hp := float(boss.max_health)
	var shot_damage: float = game._damage_after_enemy_armor(boss,100.0,4,"vest",0.05,0.0)
	expect(game.save_game(false) and game.load_game(),"active deep raid save round trip")
	boss=game.zombies.filter(func(enemy):return enemy.kind=="boss").front()
	expect(game.active_raid_depth()==10 and game.world.raid_depth==10 and is_equal_approx(float(boss.max_health),hp),"load preserves depth ten without scaling enemy HP again")
	expect(is_equal_approx(float(game._damage_after_enemy_armor(boss,100.0,4,"vest",0.05,0.0)),shot_damage),"loading a rank ten boss retains exactly one rank armor layer")
	game.return_after_death("深档测试退场")
	expect(int(game.raid_report.depth)==10 and game.raid_depth==0,"settlement records rank ten and clears active modifier")
	expect(game.start_boss_challenge("breaker",3),"launch separate challenge")
	expect(game.active_raid_depth()==0 and game.raid_depth==0,"challenge never inherits a deep raid multiplier")
	game.boss_challenge_run.stop("深档测试退场",false)
	expect(game.start_profile(2,false,"另一份旅程").is_empty(),"create second isolated profile")
	expect(not game.expedition.no_return_unlocked,"another save starts locked")
	game.test_lab.authenticated=true
	game.test_lab.start()
	expect(game.test_sandbox_active() and game.expedition.can_deploy_no_return_rank(10),"isolated test mode unlocks every rank")
	game.exit_test_sandbox()
	expect(game.expedition.no_return_unlocked_rank==0,"leaving test mode restores profile progression")
	expect(game.start_profile(1,true).is_empty() and game.expedition.no_return_unlocked_rank==10,"first save reload preserves its rank ten unlock")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.2).timeout
	game.queue_free()
	await process_frame
	print("RAID_DEPTH_62 %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func mark_bosses_defeated() -> void:
	for enemy: Dictionary in game.zombies:
		if enemy.kind!="boss":continue
		enemy.health=0.0
		if Raids.supports_boss_rebirth("boss",str(enemy.get("boss_variant","")),"no_return"):
			enemy.boss_form=2

func test_legacy_boss_health() -> void:
	var boss: Dictionary = game.zombies.filter(func(enemy):return enemy.kind=="boss").front()
	var hp := float(boss.max_health)
	var boss_id := str(boss.id)
	var legacy_zone: Dictionary = game._snapshot_zone()
	for enemy: Dictionary in legacy_zone.enemies:
		if str(enemy.id)!=boss_id:continue
		enemy.erase("spawn_health_scale")
		enemy.max_health=hp*Raids.legacy_enemy_spawn_health_scale("boss",8)/Raids.enemy_spawn_health_scale("boss","no_return",8)
		enemy.health=enemy.max_health*.40
	game._restore_zone(legacy_zone)
	boss=game.zombies.filter(func(enemy):return str(enemy.id)==boss_id).front()
	expect(is_equal_approx(float(boss.max_health),hp) and is_equal_approx(float(boss.health)/hp,.40),"older rank eight raid keeps the boss's wounds")
	# Rank eight used ×14 in 7.1 and ×14.5 immediately before this HP increase.
	for previous_multiplier: float in [14.0,14.5]:
		var earlier_patch: Dictionary = game._snapshot_zone()
		for enemy: Dictionary in earlier_patch.enemies:
			if str(enemy.id)!=boss_id:continue
			var old_scale := Raids.biological_health_multiplier("boss","no_return")*previous_multiplier
			enemy.max_health=hp*old_scale/float(enemy.spawn_health_scale)
			enemy.health=enemy.max_health*.40
			enemy.spawn_health_scale=old_scale
		game._restore_zone(earlier_patch)
		var earlier_boss: Dictionary = game.zombies.filter(func(enemy):return str(enemy.id)==boss_id).front()
		expect(is_equal_approx(float(earlier_boss.max_health),hp) and is_equal_approx(float(earlier_boss.health)/hp,.40),"boss saved at ×%.1f keeps the same wound fraction after rebalancing"%previous_multiplier)
	game._restore_zone(game._snapshot_zone())
	var reloaded: Dictionary = game.zombies.filter(func(enemy):return str(enemy.id)==boss_id).front()
	expect(is_equal_approx(float(reloaded.max_health),hp) and is_equal_approx(float(reloaded.health)/hp,.40),"saving again does not reapply the health increase")

func test_depth_armor() -> void:
	var samples: Dictionary = {}
	for enemy: Dictionary in game.zombies:
		var category := "human" if Raids.is_human(str(enemy.kind)) else "boss" if enemy.kind=="boss" else "infected"
		if not samples.has(category):samples[category]=enemy
	for category: String in samples:
		var target: Dictionary = samples[category]
		var body_slot := "uncovered" if category=="human" else "vest"
		game.raid_depth=0
		var plain: float = game._damage_after_enemy_armor(target,100.0,0,body_slot,0.0,0.0)
		var penetrating: float = game._damage_after_enemy_armor(target,100.0,6,body_slot,0.0,GameCatalog.SNIPER_ARMOR_BYPASS)
		for rank in range(1,Raids.MAX_NO_RETURN_DEPTH+1):
			game.raid_depth=rank
			var mitigation: float = rank*.03
			var actual: float = game._damage_after_enemy_armor(target,100.0,0,body_slot,0.0,0.0)
			expect(is_equal_approx(actual,plain*(1.0-mitigation)),"%s receives pierceable armor at rank %d"%[category,rank])
		var sniper: float = game._damage_after_enemy_armor(target,100.0,6,body_slot,0.0,GameCatalog.SNIPER_ARMOR_BYPASS)
		expect(is_equal_approx(sniper,penetrating*(1.0-0.30*0.20*0.25)),"%s rank armor respects ammo penetration and sniper bypass"%category)
	game.raid_tier="black"
	var infected: Dictionary = samples.infected.duplicate(true)
	var unranked_damage: float = game._damage_after_enemy_armor(infected,100.0,0,"vest",0.0,0.0)
	game.raid_depth=0
	expect(is_equal_approx(float(game._damage_after_enemy_armor(infected,100.0,0,"vest",0.0,0.0)),unranked_damage),"other difficulties never inherit rank armor")
	game.raid_tier="no_return"
	game.raid_depth=10
	infected.health=500.0
	infected.shield=80.0
	var innate_armor := clampf(float(infected.get("innate_armor",0)),0.0,.75)
	var pressure_factor := 0.50+0.50/maxf(1.0,float(game._enemy_pressure(infected).armor))
	var expected_damage := 100.0*(1.0-innate_armor*.50)*(1.0-.30*.50)*pressure_factor
	game._hit_enemy(infected,100.0,-1,"vest",0.0,false,true,GameCatalog.MELEE_ARMOR_BYPASS,true)
	expect(is_equal_approx(infected.health,500.0-expected_damage) and infected.shield==80.0,"melee bypasses half of rank, innate and pressure armor and keeps shields intact")

func test_enemy_armor_bypass() -> void:
	var chest: Dictionary=game.state._entry("plate_carrier",1,0)
	chest.upgrade=10
	GameCatalog.normalize_enhancement(chest)
	var equipped: bool=game.state.receive_and_equip(chest,"vest").get("ok",false)
	expect(equipped,"incoming-penetration fixture equips a chest plate")
	if not equipped:return
	game.state.buffs.painkiller={"item_id":"painkiller","remaining":15.0}
	var buff: float=game.state.buff_damage_reduction()
	var armor: float=game.state.armor()
	var health: float=game.state.max_health()
	var raw: float=10.0*float(game._combat_settings().damage)
	var ordinary: float=raw*(1.0-armor)*(1.0-buff)
	var ranked: float=raw*(1.0-game.state.armor(5000.0))*(1.0-buff)
	game.state.health=health
	game.state.shield=0.0
	game.hurt_timer=0.0
	game._hurt_player(10.0)
	expect(is_equal_approx(game.state.health,health-ordinary),"field terrain damage keeps its original armor reduction")
	game.state.health=health
	game.hurt_timer=0.0
	game._hurt_target(false,10.0,"vest",game.player_pos)
	expect(is_equal_approx(game.state.health,health-ranked),"ranked enemy melee bypasses armor and leaves medicine protection in place")
	var shield: float=game.state.max_shield()
	game.state.health=health
	game.state.shield=shield
	game.hurt_timer=0.0
	game.projectiles.append({"kind":"boss_pool","pos":game.player_pos,"velocity":Vector2.ZERO,"life":.20,"pulse":0.0,"radius":36.0,"damage":10.0})
	game._step_projectiles(.01)
	expect(shield>ranked and is_equal_approx(game.state.shield,shield-ranked) and game.state.health==health,"a boss hazard uses rank penetration and the shield still absorbs the hit")
	game.projectiles.clear()
	game.state.shield=0.0
	var ranked_shot: float=raw*(1.0-game.state.armor_for_slot("vest",1,.04,5000.0))
	game.projectiles.append({"kind":"bullet","pos":game.player_pos,"velocity":Vector2.ZERO,"life":.20,"radius":4.0,"damage":10.0,"ammo_rarity":1,"penetration":.04,"hit_slot":"vest"})
	game._step_projectiles(.01)
	expect(is_equal_approx(game.state.health,health-ranked_shot),"enemy bullets add ammunition and rank penetration points")
	game.state.health=health
	game.hurt_timer=0.0
	game.state.buffs.erase("painkiller")

func show_depth_selector(maximum_rank: int) -> void:
	game.hud.base_ui.deployment_active=true
	game.hud.base_ui.deploy_zone="dam"
	game.hud.base_ui.deploy_step=2
	game.hud.base_ui.selected_tiers.dam="no_return"
	game.open_base_panel("deploy")
	for frame in range(3):
		game.hud.refresh(.17)
		await process_frame
	for depth in range(Raids.MAX_NO_RETURN_DEPTH+1):
		var button: Button=game.hud.modal.find_child("NoReturnDepth_%d"%depth,true,false)
		expect(button!=null and button.disabled==(depth>maximum_rank),"deployment selector lock at tier %d (max %s, panel %s, map %s)"%[depth,maximum_rank,game.hud.panel_name,game.hud.base_ui.deploy_zone])
