extends "res://tests/test_combat12.gd"
var rainbow_samples:Dictionary={}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat121")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat121"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="black"
	center=find_clear()
	test_virtual_ammunition();test_sustained_ai();test_virtual_boss();test_virtual_save();test_boss_health();test_rainbow_collectibles()
	test_smoke_perception();test_operator_kills();test_blink_wall()
	FileAccess.open("/tmp/homeward-combat121/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rainbow_samples":rainbow_samples},"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("COMBAT121_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
func test_virtual_ammunition():
	for id in ["glock17","m249","remington870","compound_bow","barrett_m82"]:
		reset_player(center+Vector2(180,0))
		var z:Dictionary=enemy("gunner",center);var gun:Dictionary=gun_entry(id);gun.ammo=0
		z.loadout=[gun,{"id":GameCatalog.items()[id].ammo_type,"qty":0,"rarity":0}];z.aim_point=game.player_pos
		var original:Array=z.loadout.duplicate(true);var capacity:int=int(game._enemy_weapon_stats(z).magazine)
		check(game._enemy_combat_ammo(z)==capacity,id+" old zero-ammo enemy starts with a valid virtual magazine")
		var total:int=0
		for cycle in range(4):
			for i in range(capacity):
				game.projectiles.clear();game._fire_enemy_weapon(z);total+=1
				check(game.projectiles.size()==int(game._enemy_weapon_stats(z).pellets),id+" actually fires each virtual cartridge")
			check(game._enemy_combat_ammo(z)==0,id+" magazine has a real firing limit")
			game.projectiles.clear();game._fire_enemy_weapon(z);check(game.projectiles.is_empty(),id+" cannot skip its reload by firing an empty virtual magazine")
			check(game._enemy_reload(z) and game._enemy_combat_ammo(z)==capacity,id+" reloads without physical reserve rounds")
		check(z.loadout==original and total==capacity*4,id+" repeated fire and reload preserve the entire physical loot loadout")
func test_sustained_ai():
	reset_player(center+Vector2(230,0));game.raid_tier="black"
	var z:Dictionary=enemy("elite",center);var gun:Dictionary=gun_entry("glock17");gun.ammo=0;z.loadout=[gun];game.zombies=[z]
	var shots:int=0;var reload_seen:bool=false;var last_shot_time:float=-1
	for frame in range(1200):
		z.pos=center;z.stun=0;game.projectiles.clear();game._update_enemies(0.05)
		if not game.projectiles.is_empty():shots+=1;last_shot_time=frame*0.05
		if game._enemy_combat_ammo(z)==int(game._enemy_weapon_stats(z).magazine) and z.cooldown>=1.0:reload_seen=true
	check(shots>int(game._enemy_weapon_stats(z).magazine)*3 and last_shot_time>55,"actual AI continues firing after many magazines across a full minute")
	check(reload_seen,"actual AI still pauses for a timed reload")
	check(gun.ammo==0 and z.loadout.size()==1,"unlimited AI fire does not create or consume physical loot ammunition")
func test_virtual_boss():
	reset_player(center+Vector2(250,0));game.raid_tier="no_return"
	var boss:Dictionary=enemy("boss",center);boss.boss_variant="seraph";boss.territory_radius=800
	var gun_a:Dictionary=gun_entry("mp5");var gun_b:Dictionary=gun_entry("vector");gun_a.ammo=1;gun_b.ammo=0
	boss.loadout=[gun_a,gun_b];boss.shot_dir=Vector2.RIGHT;boss.burst_total=8;boss.burst_left=8
	var original:Array=boss.loadout.duplicate(true);var reloads:int=0;var pairs:int=0
	for i in range(130):
		game.projectiles.clear()
		if game._fire_boss_pair(boss):pairs+=1;check(game.projectiles.size()==2,"Boss pair emits both independently supplied guns")
		else:reloads+=1;check(boss.cooldown>=2.0 and game.projectiles.is_empty(),"Boss empty magazines interrupt burst and expose reload window")
	check(pairs>100 and reloads>=3 and boss.loadout==original,"dual-gun Boss sustain preserves exact physical ammunition drops")
func test_virtual_save():
	reset_player(center+Vector2(180,0));game.raid_tier="black"
	var z:Dictionary=enemy("gunner",center);z.id="saved_virtual121";z.loadout=[gun_entry("m4a1")];z.loadout[0].ammo=0;z.aim_point=game.player_pos
	game._fire_enemy_weapon(z);game._fire_enemy_weapon(z);game.zombies=[z]
	var remaining:int=game._enemy_combat_ammo(z)
	var snapshot:Dictionary=game._snapshot_zone();game._restore_zone(snapshot)
	check(game._enemy_combat_ammo(game.zombies[0])==remaining and game.zombies[0].loadout[0].ammo==0,"save/restore preserves virtual magazine separately from empty physical gun")
	for record in snapshot.enemies:record.erase("combat_magazines")
	game._restore_zone(snapshot)
	check(game._enemy_combat_ammo(game.zombies[0])==int(game._enemy_weapon_stats(game.zombies[0]).magazine),"pre-virtual save with zero loot ammo recovers a usable combat magazine")
	game.projectiles.clear();game.zombies[0].aim_point=game.player_pos;game._fire_enemy_weapon(game.zombies[0]);check(game.projectiles.size()==1,"restored legacy empty gun actually fires")
func test_rainbow_collectibles():
	var ids:Array=["hell_cinder_sun","hell_last_ember","heaven_zero_halo","heaven_dawn_seed"]
	for id in ids:
		var data:Dictionary=GameCatalog.items()[id];var entry:Dictionary=game.state._entry(id,1,6)
		check(data.kind=="collectible" and data.rarity==6 and GameCatalog.quality_tier(entry)==6,id+" remains a physical rainbow collectible")
		check(not ExpeditionState.shop_offers().has(id),id+" cannot be bought from the base shop")
		check(GameCatalog.item_value(entry)==int(data.value) and data.size[0]*data.size[1]>=4,id+" declared value agrees with actual sale valuation and footprint")
	var dice:=RandomNumberGenerator.new();dice.seed=1210001
	var obtained:Dictionary={}
	for tier in ["black","despair","no_return"]:
		for source in ["secure","boss"]:
			var count:int=0;var legal:bool=true
			for trial in range(400000):
				var zone:String="hell" if trial%2==0 else "heaven"
				for entry in RaidCatalog.rainbow_collection_loot(zone,tier,source,dice):
					count+=1;obtained[entry.id]=true
					legal=legal and entry.id in ids and GameCatalog.items()[entry.id].zone==zone and entry.rarity==6 and entry.qty==1
			var probability:float=float(RaidCatalog.rainbow_collection_rates(tier)[source]);var expected:float=400000*probability
			check(legal,tier+" "+source+" only drops its own region's rainbow collection")
			check(absf(count-expected)<=5.0*sqrt(expected),tier+" "+source+" observed frequency is consistent with the declared ultra-rare chance")
			rainbow_samples[tier+"_"+source]={"trials":400000,"observed":count,"probability":probability,"expected":expected}
	for id in ids:check(obtained.has(id),id+" is reachable through actual source rolls")
	for zone in ["dam","lab","harbor"]:
		for source in ["secure","boss"]:check(RaidCatalog.rainbow_collection_loot(zone,"no_return",source,dice).is_empty(),zone+" has no new rainbow collection source")
	for source in ["medical","tech","chips","gunner","elite"]:check(RaidCatalog.rainbow_collection_loot("hell","no_return",source,dice).is_empty(),source+" cannot produce a rainbow collectible")
	for tier in ["normal","confidential"]:check(RaidCatalog.rainbow_collection_loot("heaven",tier,"secure",dice).is_empty(),tier+" has no rainbow collectible rate")
func test_boss_health():
	game.raid_tier="black";game._spawn_enemies()
	var selected:Dictionary={}
	for z in game.zombies:
		if z.kind!="boss":continue
		var former:float=210.0*float(game._combat_settings().health)*float(RaidCatalog.boss_profile(z.boss_variant).health)*float(RaidCatalog.combat_profile("boss","black").health_mult)
		check(is_equal_approx(z.max_health,former*1.25),z.boss_variant+" new Boss receives exactly 25 percent more health")
		selected=z
	game.zombies=[selected]
	var snapshot:Dictionary=game._snapshot_zone();var old:Dictionary=snapshot.enemies[0]
	old.erase("boss_health_schema");old.max_health=float(old.max_health)/1.25;old.health=float(old.max_health)*0.4
	var expected:float=float(old.max_health)*1.25;game._restore_zone(snapshot)
	check(is_equal_approx(game.zombies[0].max_health,expected) and is_equal_approx(game.zombies[0].health,expected*0.4),"old Boss migration gains 25 percent health while preserving its damage fraction")
	var upgraded:Dictionary=game._snapshot_zone();game._restore_zone(upgraded)
	check(upgraded.enemies[0].boss_health_schema==2 and is_equal_approx(game.zombies[0].max_health,expected),"repeated load does not compound the Boss health bonus")
func test_blink_wall():
	reset_player(center);game.game_mode="extraction";game.in_raid=true;game.operators.select("weichong");game.hud.close_panels();game.paused=false
	game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}]
	check(game.operators.activate(Vector2.RIGHT),"weichong can blink up to the near side of a wall")
	check(game.player_pos.x<center.x+72 and game.world.is_walkable(game.player_pos,12),"blink never crosses a solid wall")
	game.world.structures.clear();game.operators.reset_combat();game.projectiles.clear()
