extends "res://tests/test_combat08.gd"
var rates_result:Dictionary={}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat10")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat10"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="normal"
	center=find_clear();print("COMBAT10 arena: ",center)
	test_guns();test_tactics();test_boss();test_loot()
	game.game_mode="extraction";game.in_raid=true;game.raid_tier="normal"
	test_accuracy_noise();test_new_bosses();test_rare_probabilities();test_map_fees()
	await test_save()
	var report={"checks":checks,"failures":failures,"probability_sample":rates_result,"seed":101010}
	FileAccess.open("/tmp/homeward-combat10/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	print("COMBAT10_RESULT: %d checks, %d failures"%[checks,failures])
	await create_timer(0.1).timeout
	quit(1 if failures else 0)
func test_accuracy_noise():
	var stats:Dictionary=GameCatalog.weapon_stats(gun_entry("awm"))
	var scope:Dictionary=gun_entry("awm");scope.attachments={"optic":"scope_8x"}
	var scoped:Dictionary=GameCatalog.weapon_stats(scope)
	check(game._shot_spread(scoped)<game._shot_spread(stats),"8x scope improves actual shot spread")
	check(game._shot_spread(scoped,true)<game._shot_spread(scoped,false),"aiming improves spread on top of accuracy")
	check(scoped.view_range>stats.view_range,"scope exposes greater actual camera view range")
	reset_player(center);game.player_facing=Vector2.RIGHT
	var bow:Dictionary=gun_entry("compound_bow");game.state.inventory=[bow];game.state.equipped.weapon=bow.uid
	var distant:Dictionary=enemy("gunner",center+Vector2(250,160));distant.alert=0;game.zombies=[distant]
	game._attack();check(distant.alert==0,"quiet bow does not alert distant enemies")
	var rifle:Dictionary=gun_entry("barrett_m82");game.state.inventory=[rifle];game.state.equipped.weapon=rifle.uid;game.cooldown=0
	game._attack();check(distant.alert>0,"large rifle noise alerts actual enemies")
	check(RaidCatalog.combat_profile("elite","black").aim_time<RaidCatalog.combat_profile("elite","confidential").aim_time,"black elite reaction is faster")
	check(RaidCatalog.combat_profile("elite","black").movement_mult>RaidCatalog.combat_profile("elite","confidential").movement_mult,"black elite movement tactics are faster")
func test_new_bosses():
	var actions:Dictionary={"breaker":"fan","toxic":"toxic_lob","frost":"frost_ring","artillery":"mortar","charger":"charge","captain":"captain_burst"}
	for variant in actions:
		reset_player(center+Vector2(250,0))
		var boss:Dictionary=enemy("boss",center);boss.boss_variant=variant;boss.territory_radius=650;game.zombies=[boss]
		game._update_enemies(0.01)
		check(boss.boss_action==actions[variant],variant+" uses its own readable special move")
		check(boss.phase>=0.8,variant+" special has a real windup")
		game._update_enemies(1.15)
		if variant in ["toxic","artillery"]:
			check(game.projectiles.size()==3 and game.projectiles[0].kind=="boss_blast",variant+" launches three delayed ground strikes")
			check(game.state.health==100,variant+" ground strikes do not hit instantly")
			game.player_pos=center+Vector2(10,-180);game._tick_projectiles(1.3)
			check(game.state.health==100,variant+" fixed ground targets can be dodged")
			if variant=="toxic":
				check(game.projectiles.size()==3 and game.projectiles[0].kind=="boss_pool","toxic lob leaves persistent pools distinct from artillery")
				game.player_pos=game.projectiles[0].pos;game.hurt_timer=0;game._tick_projectiles(0.9)
				check(game.state.health<100,"remaining toxic pools apply real periodic damage")
			else:check(game.projectiles.is_empty(),"artillery blast is a single impact without lingering poison")
		elif variant=="charger":check(boss.charge_time>0,variant+" enters actual charge movement")
		elif variant=="frost":check(game.projectiles.size()==8 and game.projectiles[0].kind=="ice_shard","frost uses an eight-way ice ring")
		elif variant=="captain":check(game.projectiles.size()==7 and game.projectiles[0].velocity.length()>400,"captain uses faster seven-shot barrage")
		else:check(game.projectiles.size()==5 and game.projectiles[0].kind=="water_shard","dam boss uses water fan")
		game.projectiles=[{"source_id":boss.id,"kind":"boss_blast","pos":center,"life":1.0}]
		boss.health=45;boss.shield=0;boss.pos=center+Vector2(50,0);boss.alert=8
		game.player_pos=center+Vector2(900,0);game._update_enemies(0.01)
		check(boss.leashing and boss.boss_action=="return" and boss.health==45,variant+" immediately stops chasing beyond territory without free healing")
		check(game.projectiles.is_empty(),variant+" disengagement cancels pending ground and ranged attacks")
	# A wall breaks combat immediately rather than tracking the player through it.
	reset_player(center+Vector2(250,0));var boss:Dictionary=enemy("boss",center);boss.boss_variant="artillery";boss.territory_radius=650;boss.pos=center+Vector2(-50,0);boss.health=37
	game.world.structures=[{"type":"wall","pos":center+Vector2(100,0),"rotation":0}];game.zombies=[boss]
	game._update_enemies(0.01);check(boss.leashing and boss.health==37,"lost line of sight immediately cancels combat and starts return")
	game.world.structures.clear()
	# Idle detection is deliberately unlikely, measured with a fixed seed and independent one-second exposures.
	game.rng.seed=101010;var provoked:int=0
	for i in range(200):
		reset_player(center+Vector2(230,0));boss=enemy("boss",center);boss.alert=0;boss.boss_variant="breaker";boss.territory_radius=650;game.zombies=[boss]
		game._update_enemies(1.0)
		if boss.alert>0:provoked+=1
	check(provoked>0 and provoked<20,"idle boss aggression stays below ten percent per one-second encounter")
	reset_player(center+Vector2(180,0));boss=enemy("boss",center);boss.alert=0;boss.boss_variant="breaker";boss.territory_radius=650;game.zombies=[boss]
	game._hit_enemy(boss,1);check(boss.alert>0,"direct hits always provoke the boss")
	game.projectiles=[{"kind":"boss_blast","pos":game.player_pos,"velocity":Vector2.ZERO,"radius":86.0,"damage":30.0,"life":0.1,"color":Color.ORANGE}]
	game.hurt_timer=0;game._tick_projectiles(0.2);check(game.state.health<100,"ignoring a telegraphed ground strike causes real damage")
	game.zombies.clear();game.projectiles.clear()
func test_map_fees():
	var expected:Dictionary={"dam":[0,20000,80000],"lab":[8000,32000,110000],"harbor":[18000,50000,150000]}
	for zone in expected:
		for i in range(3):check(RaidCatalog.entry_fee(zone,["normal","confidential","black"][i])==expected[zone][i],zone+" has a map-specific tier fee")
func test_rare_probabilities():
	var sample:=RandomNumberGenerator.new();sample.seed=101010
	for tier in ["normal","confidential","black"]:
		var count:int=0
		var valid:bool=true
		for i in range(300000):
			var bonus:Array=RaidCatalog.boss_bonus_loot(tier,sample)
			if not bonus.is_empty():
				count+=1
				valid=valid and bonus.size()==1 and bonus[0].id=="rainbow_packet_648" and bonus[0].rarity==6
		check(valid,"rainbow bonuses are single physical quality-six collectibles")
		var expected:float=300000*float(RaidCatalog.rare_drop_rates(tier).boss_rainbow)
		check(count>expected*0.2 and count<expected*2.5,tier+" rainbow probability matches the declared ultra-rare rate")
		rates_result[tier]={"boss_trials":300000,"rainbows":count,"configured_probability":RaidCatalog.rare_drop_rates(tier).boss_rainbow}
	var top:Dictionary={"stellar_heart":0,"stellar_tear":0,"red_packet_88":0}
	var safe_only:bool=true
	for i in range(10000):
		for entry in RaidCatalog.roll_loot([],"secure","dam","black",sample):
			if entry[0]=="rainbow_packet_648":safe_only=false
			if top.has(entry[0]):top[entry[0]]+=1
	check(safe_only,"rainbow packet never comes from ten thousand safes")
	for id in top:check(top[id]>5 and top[id]<65,id+" has the same top-tier safe probability")
	rates_result.secure_black={"trials":10000,"items":top,"configured_probability":0.0025}
	for kind in ["gunner","elite","zombie","spitter"]:
		var exclusive:bool=true
		for i in range(50):
			for entry in RaidCatalog.enemy_loadout(kind,"harbor","black",sample):
				if entry.id=="rainbow_packet_648":exclusive=false
		check(exclusive,kind+" cannot produce the boss-only rainbow reward")
