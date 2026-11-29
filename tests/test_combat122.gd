extends "res://tests/test_combat121.gd"
var region_report:Dictionary={}
var damage_report:Dictionary={}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat122")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat122"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="black";game.in_raid=true
	test_regions();test_saved_variants()
	game._switch_raid_world("harbor",true);game.in_raid=true;center=find_clear();game.world.zone_id="hell"
	print("COMBAT122 arena: ",center)
	test_winged_mobs();test_satan();test_michael();test_new_smoke_and_rewards()
	test_virtual_ammunition();test_virtual_boss();test_virtual_save();test_boss_health()
	test_smoke_perception();test_operator_kills();test_blink_wall();test_guns();test_tactics();test_boss()
	FileAccess.open("/tmp/homeward-combat122/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"regions":region_report,"damage":damage_report},"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("COMBAT122_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func test_regions():
	for zone in ["hell","heaven"]:
		game.world_seed=42;game._switch_raid_world(zone,true)
		var points:Array=game.world.get_spawn_points();var themed:int=0;var bosses:int=0;var first:Dictionary={}
		var kind:String="demon" if zone=="hell" else "angel"
		var variant:String="satan" if zone=="hell" else "michael"
		for point in points:
			if point.kind==kind:themed+=1
			check(point.kind!=("angel" if zone=="hell" else "demon"),zone+" has no opposite-region winged enemy")
			check(game.world.is_walkable(point.pos,12),zone+" spawn remains on walkable land")
			check(point.pos.distance_to(game.world.spawn_position)>=700,zone+" spawn safe radius is preserved")
			if point.kind=="boss":
				bosses+=1
				if point.boss_variant==variant:first=point
		check(themed>=15,zone+" has a meaningful themed mob population")
		check(bosses==(4 if zone=="hell" else 5),zone+" keeps its existing Boss count")
		check(not first.is_empty() and first.spawn_id=="boss_"+zone+"_0",zone+" thematic Boss occupies the stable original first slot")
		var actual:int=0
		for z in game.zombies:
			if z.kind==kind:actual+=1
		check(actual>=themed,zone+" actual main spawn conversion preserves winged mobs")
		var named:bool=false
		for poi in game.world.get_map_data().pois:
			if poi.get("variant","")==variant and poi.name==RaidCatalog.boss_profile(variant).name:named=true
		check(named,zone+" map Boss marker has its exact new identity")
		region_report[zone]={"raw_spawns":points.size(),"themed_raw":themed,"actual_spawns":game.zombies.size(),"themed_actual":actual,"bosses":bosses,"new_boss":variant,"boss_pos":[first.pos.x,first.pos.y]}
		game.world.generate_zone(zone,42)
		check(game.world.get_spawn_points()==points,zone+" same seed preserves every position, kind and stable id")
	for zone in ["island","city","hometown","dam","lab","harbor","base","training","dungeon"]:
		game.world.generate_zone(zone,42)
		var legal:bool=true
		for z in game.world.get_spawn_points():legal=legal and z.kind not in ["demon","angel"] and z.get("boss_variant","") not in ["satan","michael"]
		check(legal,zone+" keeps its original roster")

func test_saved_variants():
	for zone in ["hell","heaven"]:
		game.world_seed=42;game._switch_raid_world(zone,true);game.in_raid=true
		var snapshot:Dictionary=game._snapshot_zone();var original_count:int=snapshot.enemies.size();var custom:Array=[]
		for saved in snapshot.enemies:
			if saved.kind in ["demon","angel"]:saved.kind="zombie"
			if saved.id=="boss_"+zone+"_0":
				saved.boss_variant="inferno" if zone=="hell" else "sentinel"
				saved.loadout=[gun_entry("m4a1"),{"id":"protection_card","qty":3,"rarity":5,"uid":"legacy_special_keep"}]
				saved.loadout[0].ammo=7;saved.health=float(saved.max_health)*0.41;custom=saved.loadout.duplicate(true)
		game._restore_zone(snapshot)
		check(game.zombies.size()==original_count,zone+" old ongoing raid neither adds nor removes enemies")
		var found:Dictionary={};var replaced:bool=false
		for z in game.zombies:
			if z.id=="boss_"+zone+"_0":found=z
			if z.kind in ["demon","angel"] or z.get("boss_variant","") in ["satan","michael"]:replaced=true
		check(not replaced,zone+" old mobs and Boss variants are not replaced by new content")
		check(found.loadout==custom and is_equal_approx(found.health/found.max_health,0.41),zone+" old exact loot and health fraction survive")
		var names:Array=[]
		for poi in game.world.get_map_data().pois:
			if poi.get("label","")=="BOSS":names.append(poi.name)
		check(RaidCatalog.boss_profile("satan" if zone=="hell" else "michael").name not in names,zone+" restored map never mislabels a legacy Boss")
		var again:Dictionary=game._snapshot_zone();game._restore_zone(again)
		var same:bool=true
		for i in range(game.zombies.size()):same=same and game.zombies[i].loadout==again.enemies[i].loadout and game.zombies[i].kind==again.enemies[i].kind and game.zombies[i].get("boss_variant","")==again.enemies[i].boss_variant
		check(same,zone+" repeated load does not reroll any physical enemy loadout")

func make_boss(variant:String,counter:int=0)->Dictionary:
	reset_player(center+Vector2(260,0));game.operators.reset_combat();game.raid_tier="black"
	var z:Dictionary=enemy("boss",center);z.id="new_"+variant;z.boss_variant=variant;z.territory_radius=900;z.attack_counter=counter;game.zombies=[z]
	return z

func advance_projectiles(duration:float):
	for i in range(int(ceil(duration/0.02))):game._tick_projectiles(0.02)

func test_winged_mobs():
	for kind in ["demon","angel"]:
		reset_player(center+Vector2(240,0));game.operators.reset_combat();game.raid_tier="black"
		var z:Dictionary=enemy(kind,center);game.zombies=[z]
		game._update_enemies(0.01)
		check(z.windup>=0.9 and game.projectiles.is_empty(),kind+" visibly winds up before firing")
		game._update_enemies(0.4);check(game.projectiles.is_empty() and game.state.health==100,kind+" warning causes no immediate damage")
		game._update_enemies(0.7)
		check(game.projectiles.size()==3,kind+" emits exactly three real waves")
		check(game.projectiles[0].velocity.angle()<game.projectiles[1].velocity.angle() and game.projectiles[1].velocity.angle()<game.projectiles[2].velocity.angle(),kind+" fan has distinct dodgeable trajectories")
		var waves:Array=game.projectiles.duplicate(true)
		advance_projectiles(0.9)
		check(game.state.health<100,kind+" central wave damages a stationary player")
		damage_report[kind]={"stationary_damage":100-game.state.health,"windup":0.9 if kind=="demon" else 1.05,"speed":300 if kind=="demon" else 350,"cooldown":z.cooldown}
		reset_player(center+Vector2(240,155));game.projectiles=waves.duplicate(true);advance_projectiles(1.2)
		check(game.state.health==100,kind+" lateral escape avoids the emitted fan")
		reset_player(center+Vector2(240,0));game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}];game.projectiles=[waves[1].duplicate(true)];advance_projectiles(1.0)
		check(game.state.health==100 and game.projectiles.is_empty(),kind+" wave is intercepted by solid walls")
		game.world.structures.clear()

func test_satan():
	var z:Dictionary=make_boss("satan");game._update_boss(z,0.01,game._combat_settings())
	check(z.boss_action=="hell_fan" and z.phase==1.2,"Satan first attack is a 1.2-second telegraphed molten fan")
	game._update_boss(z,0.6,game._combat_settings());check(game.projectiles.is_empty(),"Satan does not emit waves halfway through warning")
	game._update_boss(z,0.61,game._combat_settings());check(game.projectiles.size()==7 and z.cooldown==2.8,"Satan casts seven waves then exposes a cooldown")
	var waves:Array=game.projectiles.duplicate(true);advance_projectiles(1.0)
	check(game.state.health<100,"Satan fan has actual damage")
	damage_report.satan_fan=100-game.state.health
	reset_player(center+Vector2.from_angle(0.14)*260);game.projectiles=waves.duplicate(true);advance_projectiles(1.0)
	check(game.state.health==100,"a player fits through the visible gap between Satan fan lanes")
	z=make_boss("satan",1);game._update_boss(z,0.01,game._combat_settings())
	check(z.boss_action=="hell_pillars" and z.phase==1.5,"Satan second attack starts a distinct tracking pillar warning")
	game.player_pos=center+Vector2(240,65);game._update_boss(z,0.4,game._combat_settings())
	check(z.aim_point==game.player_pos,"pillar tracks during its early warning")
	game._update_boss(z,0.4,game._combat_settings());var lock:Vector2=z.aim_point
	game.player_pos=center+Vector2(260,-110);game._update_boss(z,0.3,game._combat_settings())
	check(z.aim_point==lock,"pillar locks its target for the last 0.75 seconds instead of homing forever")
	game._update_boss(z,0.5,game._combat_settings())
	check(game.projectiles.size()==3 and game.projectiles[1].pos==lock,"three delayed pillars appear at the locked location")
	var pillars:Array=game.projectiles.duplicate(true);advance_projectiles(1.2)
	check(game.state.health==100,"moving away from locked pillars avoids their real damage")
	reset_player(lock);game.projectiles=pillars.duplicate(true);advance_projectiles(0.7)
	check(game.state.health==100,"pillars retain their second-stage ground warning")
	advance_projectiles(0.5);check(game.state.health<100,"standing in a pillar circle is punished after the delay")
	damage_report.satan_pillar=100-game.state.health
	z=make_boss("satan",2);game.raid_tier="no_return";game._update_boss(z,0.01,game._combat_settings())
	check(z.boss_action=="hell_fan","highest-tier Satan retains its unique mechanic on the third attack")

func test_michael():
	var z:Dictionary=make_boss("michael");game._update_boss(z,0.01,game._combat_settings())
	check(z.boss_action=="holy_cross" and z.phase==1.2,"Michael begins a distinct cross-wave warning")
	game._update_boss(z,1.21,game._combat_settings())
	check(game.projectiles.size()==4 and game.projectiles[0].length==610,"Michael releases four 610-range beams with a second warning")
	var beams:Array=game.projectiles.duplicate(true);advance_projectiles(0.6)
	check(game.state.health==100,"cross beams do not hurt before their own 0.8-second warning expires")
	advance_projectiles(0.3);check(game.state.health<100,"standing on a cross-wave lane causes actual damage")
	damage_report.michael_cross=100-game.state.health
	reset_player(center+Vector2(170,170));game.projectiles=beams.duplicate(true);advance_projectiles(0.9)
	check(game.state.health==100,"cross-wave diagonal quadrants are safe")
	z=make_boss("michael",1);game._update_boss(z,0.01,game._combat_settings())
	check(z.boss_action=="judgment_ring" and z.phase==1.2,"Michael alternates to a visibly different judgment ring")
	game._update_boss(z,1.21,game._combat_settings())
	check(game.projectiles.size()==1 and game.projectiles[0].inner_radius==145 and game.projectiles[0].radius==320,"ring damage annulus matches declared 145–320 geometry")
	var ring:Array=game.projectiles.duplicate(true)
	for distance in [100,132,160,220,332,345]:
		reset_player(center+Vector2(distance,0));game.projectiles=ring.duplicate(true);advance_projectiles(1.0)
		check(game.state.health==100,"ring has no early damage at distance %d"%distance)
		advance_projectiles(0.3)
		check((game.state.health<100)==(distance>=133 and distance<=332),"ring exact collision including player radius at distance %d"%distance)
		if distance==220:damage_report.michael_ring=100-game.state.health
	reset_player(center+Vector2(220,0));game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}];game.projectiles=ring.duplicate(true);advance_projectiles(1.3)
	check(game.state.health==100,"solid cover blocks judgment ring line of sight")
	game.world.structures.clear()

func test_new_smoke_and_rewards():
	for kind in ["demon","angel"]:
		smoke_setup();var z:Dictionary=enemy(kind,center);z.windup=0.1;z.shot_dir=Vector2.RIGHT;game.zombies=[z]
		game._update_enemies(0.2);check(z.windup==0 and game.projectiles.is_empty(),kind+" cannot finish an unreleased cast at a concealed medic")
		game._cast_winged_wave(z,1,0,350,20,Color.ORANGE,"hell_wave");advance_projectiles(0.7)
		check(game.state.health<100,kind+" already released wave remains dangerous inside smoke")
		game.operators.reset_combat()
	for variant in ["satan","michael"]:
		var z:Dictionary=make_boss(variant,1);game._update_boss(z,0.01,game._combat_settings());game._update_boss(z,1.6,game._combat_settings())
		var count:int=game.projectiles.size();game.operators.select("medic");game.paused=false;game.hud.close_panels();game.operators.activate()
		game._update_boss(z,0.1,game._combat_settings())
		check(z.phase==0 and z.alert==0 and game.projectiles.size()==count,variant+" smoke ends perception but preserves launched area hazards")
		advance_projectiles(1.3);check(game.state.health<100,variant+" existing area hazard still damages a concealed medic")
		game.operators.reset_combat()
		z=make_boss(variant);z.pos=center+Vector2(90,0);z.health=123;z.shield=17;z.shield_max=50;z.shield_regen=100
		game.player_pos=center+Vector2(1100,0);game._update_boss(z,0.1,game._combat_settings())
		check(z.leashing and z.health==123 and z.shield==17,variant+" disengages and returns without healing while travelling")
		var kills:int=game.kills;game._hit_enemy(z,999999)
		check(z.health==123 and game.kills==kills,variant+" cannot be farmed while returning")
		for i in range(20):game._update_boss(z,0.1,game._combat_settings())
		check(z.health==z.max_health and z.shield==50 and not z.leashing,variant+" recovers only when back at its original home")
		z=make_boss(variant);z.health=1;z.loadout=[{"id":"protection_card","qty":3,"rarity":5,"uid":"once_"+variant}]
		var bags:int=game.world.objects.size();kills=game.kills
		game._hit_enemy(z,999999);var contents:Array=game.world.objects.back().contents.duplicate(true)
		game._hit_enemy(z,999999)
		check(game.world.objects.size()==bags+1 and game.kills==kills+1 and contents[0].uid=="once_"+variant,variant+" dies once and creates only its already-rolled physical loot bag")
