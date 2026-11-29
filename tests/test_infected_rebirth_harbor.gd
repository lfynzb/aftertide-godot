extends "res://tests/test_combat08.gd"

const Infected = preload("res://scripts/infected_art.gd")
var folder := "/tmp/homeward-infected-rebirth-%d" % OS.get_process_id()

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"首领二阶段验证").is_empty(),"new isolated profile")
	check(ResourceLoader.load(Infected.ATLAS_PATH).get_size()==Vector2(2048,1024),"full infected atlas is loaded")
	test_population()
	for map in [["hell","satan"],["heaven","michael"]]:
		for tier in ["black","despair","no_return"]:
			test_rebirth(str(map[0]),str(map[1]),tier)
	test_rebirth_from_decoy()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.audio.set_process(false)
	await create_timer(.2).timeout
	game.queue_free()
	await process_frame
	print("INFECTED_REBIRTH %d checks / %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func test_population() -> void:
	var tier_order := ["normal","confidential","black"]
	for map_id: String in ["dam","lab","harbor"]:
		var ratios: Array[float] = []
		for tier: String in tier_order:
			var count := 0
			var total := 0
			for seed in [414,677,839]:
				game.world_seed=seed
				game.raid_tier=tier
				game._switch_raid_world(map_id,true)
				var expected := ["zombie","runner","crawler","boss","gunner","elite","brute","spitter"]
				check(tier!="normal" or game.zombies.all(func(z):return z.kind in expected),"normal excludes heavy specialist types")
				check(game.zombies.filter(func(z):return z.kind=="boss").size()==["dam","lab","harbor"].find(map_id)+1,"named guardians retained")
				for z: Dictionary in game.zombies:
					if z.kind=="boss" or RaidCatalog.is_human(z.kind):continue
					total+=1
					if z.kind not in ["zombie","runner","crawler"]:count+=1
			ratios.append(float(count)/maxi(1,total))
		check(ratios[0]<ratios[1] and ratios[1]<ratios[2],"%s early special spawn share drops by tier %s" % [map_id,ratios])
		print("INFECTED SHARE ",map_id," ",ratios)

func test_rebirth(map_id:String,variant:String,tier:String) -> void:
	game.in_raid=true
	game.raid_tier=tier
	game.world_seed=17521
	game._switch_raid_world(map_id,true)
	game.hud.close_panels()
	var before: int = game.kills
	var boss: Dictionary = find_boss(variant)
	var id: String = boss.id
	var bag_id := "raid_bag_%d_%s" % [game.world_seed,id]
	game.player_pos=boss.pos
	var first_hp:float=boss.max_health
	var first_shield:float=boss.shield
	var first_damage:float=game._enemy_combat_profile(boss).damage_mult
	var first_armor:float=boss.innate_armor
	game.projectiles=[{"source_id":id},{"source_id":"unrelated"}]
	game._hit_enemy(boss,1.0e9)
	if tier!="no_return":
		check(boss.health<=0 and game.kills==before+1 and boss.get("boss_form",1)==1,"%s / %s has a single legal form" % [variant,tier])
		return
	check(boss.health==first_hp*2 and boss.max_health==first_hp*2,"first lethal hit starts second form with double health")
	check(boss.shield==first_shield*2 and boss.innate_armor==first_armor*2,"second form shield and armor double")
	check(is_equal_approx(float(game._enemy_combat_profile(boss).damage_mult),first_damage*1.4),"extraction second form increases damage by 40 percent")
	check(game.kills==before and not game.hit_marker_kill and game._find_object(bag_id).is_empty(),"no premature kill, XP or bag")
	check(game.projectiles==[{"source_id":"unrelated"}],"existing attack cleared only for the reviving boss")
	game._hit_enemy(boss,1.0e9)
	check(boss.health==first_hp*2 and game.kills==before,"rebirth blocks extra immediate hits")
	boss.health*=0.8
	boss.shield*=0.3
	var saved_health: float = boss.health
	var saved_shield: float = boss.shield
	check(game.save_game(false) and game.load_game(),"mid-transition action saved and loaded")
	boss=find_boss(variant)
	check(boss.get("boss_form",1)==2 and is_equal_approx(float(boss.max_health),first_hp*2),"form survives reload without multiplying twice")
	check(is_equal_approx(boss.health,saved_health) and is_equal_approx(boss.shield,saved_shield),"second form damage persists")
	check(is_equal_approx(float(boss.get("boss_rebirth",0)),0.9),"remaining rebirth protection is restored")
	game.player_pos=boss.pos
	var combat: Dictionary = game._combat_settings()
	game._update_boss(boss,1.0,combat)
	check(float(boss.boss_rebirth)==0.0,"brief transformation completes")
	game.zombies=[boss]
	var consumed := []
	for form in [1,2]:
		boss.boss_form=form
		boss.cooldown=10.0
		game._update_enemies(0.1)
		consumed.append(10.0-float(boss.cooldown))
	check(is_equal_approx(float(consumed[1]),2.0*float(consumed[0])),"double cooldown recovery")
	game.player_pos=boss.pos
	game._hit_enemy(boss,1.0e9)
	check(boss.health<=0 and game.kills==before+1 and boss.loot_dropped,"second lethal hit settles once")
	var bag: Dictionary = game._find_object(bag_id)
	var reds:=0
	for entry: Dictionary in bag.get("contents",[]):
		var definition: Dictionary = GameCatalog.items().get(str(entry.id),{})
		if definition.get("kind","")=="collectible" and int(entry.rarity)==5:
			check(str(entry.id) in RaidCatalog.limited_red_collectible_pool(map_id) or GameCatalog.COMMON_RED_COLLECTIBLES.has(str(entry.id)),"guaranteed red belongs to the eligible pools")
			reds+=int(entry.qty)
	check(reds==1,"one guaranteed red collectible in the final drop")
	var snapshot: Dictionary = game._snapshot_zone()
	game._restore_zone(snapshot)
	boss=find_boss(variant)
	check(boss.health<=0 and boss.loot_dropped,"final death survives reload")
	game._hit_enemy(boss,1.0e9)
	check(game.kills==before+1 and game.world.objects.filter(func(obj):return obj.id==bag_id).size()==1,"KO and bag cannot duplicate")

func find_boss(variant: String) -> Dictionary:
	for z: Dictionary in game.zombies:
		if z.get("boss_variant","")==variant:return z
	return {}

func test_rebirth_from_decoy() -> void:
	game.in_raid=true
	game.raid_tier="no_return"
	game._switch_raid_world("hell",true)
	game.hud.close_panels()
	game.focus_paused=false
	game.paused=false
	var boss := find_boss("satan")
	game.player_pos=boss.pos
	game.operators.talents={"monkey":{"skill":2,"stats":[]}}
	game.operators.select("monkey")
	check(game.operators.activate(),"decoy planted as boss projectile target")
	game.operators.decoy_health=1
	var clone_pos: Vector2 = game.operators.decoy_pos
	boss.health=1
	boss.shield=0
	# A zero life remaining will detonate on the clone first. Cancelling two
	# source projectiles during that nested hit must preserve the other indices.
	var clone_pulse := {"kind":"boss_blast","source_id":boss.id,"pos":clone_pos,"radius":24.0,"damage":4.0,"life":0.01}
	var repeat_pulse := clone_pulse.duplicate()
	var unrelated := {"kind":"boss_pool","source_id":"unrelated","pos":clone_pos,"radius":32.0,"damage":1.0,"life":1.0,"pulse":1.0}
	game.projectiles=[repeat_pulse,unrelated,clone_pulse]
	var before: int = game.kills
	game._tick_projectiles(0.02)
	check(boss.get("boss_form",1)==2 and boss.health==boss.max_health and game.kills==before,"clone detonation triggers phase inside projectile tick")
	check(not game.operators.decoy_active() and game.projectiles==[unrelated],"queued cancellation preserves other source")
