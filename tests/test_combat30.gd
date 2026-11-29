extends "res://tests/test_combat20.gd"
var details:Dictionary={}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat30")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat30";root.add_child(game);game.set_process(false)
	game.start_mode("extraction",false);game.hud.close_panels();game.raid_tier="black";game._switch_raid_world("harbor",true);game.in_raid=true;center=find_clear()
	test_stalker30();test_phases30();test_cosmetic_skin30();test_attachment_sources30();test_spawn30()
	test_brute_jump20();test_specials20();test_biology20();test_winged_mobs();test_satan();test_michael();test_new_smoke_and_rewards();test_energy_cycle20()
	test_virtual_ammunition();test_smoke_perception();test_operator_kills();test_blink_wall();test_guns();test_tactics()
	FileAccess.open("/tmp/homeward-combat30/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"details":details},"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("COMBAT30_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func test_stalker30():
	var z:Dictionary=setup20("stalker",400);game._update_enemies(0.1);var fast:float=z.pos.distance_to(center)
	z=setup20("runner",400);game._update_enemies(0.1);var normal:float=z.pos.distance_to(center)
	check(fast>normal*1.35,"stalker travels substantially faster than the original runner")
	z=setup20("stalker",170);game._update_enemies(0.01)
	check(z.windup==0.55 and z.pos==center,"fast hunter stops and telegraphs a0.55-second locked pounce")
	var locked:Vector2=z.shot_dir;game.player_pos+=Vector2(0,130);game._update_enemies(0.6);game._update_enemies(0.5)
	check(z.shot_dir==locked and game.state.health==100,"stalker cannot redirect its released rush to a sidestepping player")
	check(z.pos.distance_to(center)>170 and z.cooldown==1.7,"rush covers180units and opens1.7 seconds of recovery")
	z=setup20("stalker",170);game._update_enemies(0.01);game._update_enemies(0.6);game._update_enemies(0.5)
	check(game.state.health<100,"swept pounce collision damages a stationary player even with a large frame delta")
	details.stalker={"runner_speed_observed":normal/0.1,"stalker_speed_observed":fast/0.1,"stationary_damage":100-game.state.health}
	z=setup20("stalker",170);game._update_enemies(0.01);game.player_pos+=Vector2(0,130);game._update_enemies(0.6);game._update_enemies(1.0)
	check(z.pos.distance_to(center)<=180.01 and z.cooldown==1.7,"a stalled frame cannot extend a half-second rush beyond180units")
	z=setup20("stalker",170);game._update_enemies(0.01);game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}]
	game._update_enemies(0.6);game._update_enemies(0.5)
	check(z.pos.x<center.x+72 and game.world.is_walkable(z.pos,12) and game.state.health==100,"new wall intercepts a pounce without phasing or a through-wall hit")
	game.world.structures.clear()
	z=setup20("stalker",170);game._update_enemies(0.01);game.operators.select("medic");game.operators.activate();game._update_enemies(0.6)
	check(z.windup==0 and float(z.get("rush_left",0))==0,"smoke cancels the hunter's unreleased pounce")
	game.operators.reset_combat()

func phase_boss30(health:float)->Dictionary:
	var z:Dictionary=make_boss("captain",2);z.health=health;game._update_boss(z,0.01,game._combat_settings());return z

func test_phases30():
	var z:Dictionary=phase_boss30(250)
	check(z.boss_stage==2 and z.boss_action=="surge_ring" and z.phase==1.25,"half-health Boss enters a distinct telegraphed second phase")
	game._update_boss(z,0.6,game._combat_settings());check(game.projectiles.is_empty(),"phase warning never damages before release")
	game._update_boss(z,0.7,game._combat_settings());check(game.projectiles.size()==1 and game.projectiles[0].kind=="surge_wave","phase two emits an expanding ring rather than reusing a stationary blast")
	var wave:Array=game.projectiles.duplicate(true);advance_projectiles(1.1);check(game.state.health<100,"expanding wave deals real damage at its moving front")
	details.phase2_damage=100-game.state.health
	reset_player(center+Vector2(0,260));game.projectiles=wave.duplicate(true);advance_projectiles(2.1)
	check(game.state.health==100,"the visibly marked90-degree sector stays safe through the full wave")
	reset_player(center+Vector2(260,0));game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}];game.projectiles=wave.duplicate(true);advance_projectiles(2.1)
	check(game.state.health==100,"solid cover blocks phase wave damage")
	game.world.structures.clear()
	z=phase_boss30(100);check(z.boss_stage==3 and z.phase==1.5,"quarter-health Boss announces phase three with a longer1.5-second warning")
	game._update_boss(z,1.6,game._combat_settings());check(game.projectiles.size()==2 and game.projectiles[1].delay==0.75,"phase three emits two staggered waves with a shared safe sector")
	wave=game.projectiles.duplicate(true);reset_player(center+Vector2(0,260));game.projectiles=wave;advance_projectiles(2.8)
	check(game.state.health==100,"the shared green sector avoids both phase-three waves")
	z=phase_boss30(100);game._update_boss(z,1.6,game._combat_settings());z.pos+=Vector2(90,0);game.player_pos=center+Vector2(1200,0);game._update_boss(z,0.01,game._combat_settings())
	check(game.projectiles.is_empty() and z.health==100,"territory disengagement stops phase waves without healing on the road")
	z=phase_boss30(100);game.operators.select("medic");game.operators.activate();game._update_boss(z,0.1,game._combat_settings())
	check(z.phase==0 and game.projectiles.is_empty(),"doctor smoke cancels the unreleased new Boss phase")
	game.operators.reset_combat()

func test_cosmetic_skin30():
	var health_after: Array[float]=[]
	for skinned in [false,true]:
		var z: Dictionary=setup20("brute",100)
		z.health=5000;z.max_health=5000
		var gun: Dictionary=gun_entry("akm")
		if skinned:
			gun.weapon_skin={"id":"vulcan","series":"akm_vulcan","variant":"red","uid":"test_skin30","wear":0.2}
		game.state.inventory=[gun];game.state.equipped.weapon=gun.uid
		game.player_facing=Vector2.LEFT;game.cooldown=0
		game.effects.clear();game.rng.seed=8237
		game._attack()
		health_after.append(float(z.health))
		check(gun.ammo==9,"shooting consumes one cartridge with or without a skin")
		check(game.effects.any(func(e):return e.kind=="tracer"),"both shots produce the standard tracer")
		check(not z.has("burn_left") and not game.effects.any(func(e):return e.kind=="ignition" or e.kind=="flame_tracer"),"skin applies no combat effect")
	check(health_after[0]<5000 and is_equal_approx(5000.0-health_after[1],(5000.0-health_after[0])*1.1),"the standard red AKM skin applies its 10% damage bonus on hit")

func test_attachment_sources30():
	var dice:=RandomNumberGenerator.new();dice.seed=30030
	var seen:Dictionary={};var top_seen:Dictionary={}
	for tier in ["normal","black","no_return"]:
		var count:int=0
		for i in range(3000):
			for item in RaidCatalog.roll_loot([],"weapons","heaven" if tier=="no_return" else "harbor",tier,dice):
				if GameCatalog.items()[item[0]].kind=="attachment":
					seen[item[0]]=true
					if GameCatalog.attachment_tier(item[0])==2:count+=1;top_seen[item[0]]=true
		check(count>20 and count<800,tier+" weapon crates have an uncommon but real top-attachment source")
		details["top_parts_"+tier]=count
	for id in GameCatalog.items():
		if GameCatalog.items()[id].kind=="attachment":check(seen.has(id),id+" obtainable from the actual new weapon-crate pool")
	for kind in ["gunner","elite","boss","stalker"]:
		var legal:bool=true
		for i in range(300):
			for item in RaidCatalog.enemy_loadout(kind,"heaven","no_return",dice):
				for slot in item.get("attachments",{}):
					var id:String=item.attachments[slot];legal=legal and GameCatalog.attachment_tier(id)<2 and GameCatalog.compatible_attachment(item,id)
		check(legal,kind+" new physical loadout cannot provide weapon-crate-exclusive top parts")
	for crate in ["medical","secure","chips","ammo","gear","tech"]:
		var legal:bool=true
		for i in range(100):
			for item in RaidCatalog.roll_loot([],crate,"heaven","no_return",dice):legal=legal and not (GameCatalog.items()[item[0]].kind=="attachment" and GameCatalog.attachment_tier(item[0])==2)
		check(legal,crate+" never becomes a second top-attachment source")

func test_spawn30():
	for zone in RaidCatalog.maps():
		game.raid_tier=RaidCatalog.available_tiers(zone).back();game._switch_raid_world(zone,true)
		var stalkers:int=0;var safe:bool=true
		for z in game.zombies:
			if z.kind=="stalker":stalkers+=1;safe=safe and game.world.is_walkable(z.pos,12)
		check(stalkers>0 and safe,zone+" genuinely spawns fast hunters at valid positions")
	game.raid_tier="black";game._switch_raid_world("harbor",true);center=find_clear();game.in_raid=true
