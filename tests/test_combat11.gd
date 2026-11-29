extends "res://tests/test_combat08.gd"
var probability_counts:Dictionary={}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat11")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat11"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="normal"
	center=find_clear();print("COMBAT11 arena: ",center)
	test_guns();test_tactics();test_boss()
	test_progression_loot();test_pressure();test_new_attacks();test_creature_mechanics();test_legacy_chip_filter()
	await test_save()
	var report:Dictionary={"checks":checks,"failures":failures,"probability_counts":probability_counts}
	FileAccess.open("/tmp/homeward-combat11/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("COMBAT11_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
func test_progression_loot():
	var sample:=RandomNumberGenerator.new();sample.seed=111111
	for zone in RaidCatalog.maps():
		var choices:Array=RaidCatalog.available_tiers(zone)
		check(choices==(["black","despair","no_return"] if zone in ["hell","heaven"] else ["normal","confidential","black"]),zone+" offers the correct three tiers")
		check(RaidCatalog.entry_fee(zone,"normal")<0 if zone in ["hell","heaven"] else RaidCatalog.entry_fee(zone,"despair")<0,zone+" rejects unavailable tier fees")
		for tier in choices:
			var mixed:bool=false;var cap_ok:bool=true;var no_plugins:bool=true;var saw_above25:bool=false;var valid:bool=true
			for i in range(40):
				var levels:Array=[]
				for entry in RaidCatalog.enemy_loadout("elite" if i%2 else "gunner",zone,tier,sample):
					valid=valid and GameCatalog.items().has(entry.id)
					if GameCatalog.enhancement_eligible(entry):
						levels.append(int(entry.upgrade));cap_ok=cap_ok and int(entry.upgrade)<=RaidCatalog.field_level_cap(zone)
						if int(entry.upgrade)>25:saw_above25=true
					if GameCatalog.items()[entry.id].kind=="plugin" or not entry.get("plugins",[]).is_empty() or not entry.get("plugin_instances",[]).is_empty():no_plugins=false
				if levels.size()>1:
					for level in levels:
						if level!=levels[0]:mixed=true
			check(mixed,zone+" "+tier+" weapon and armor levels are independent")
			check(cap_ok and valid,zone+" "+tier+" equipment stays inside map cap and catalogue")
			check(no_plugins,zone+" "+tier+" ordinary and elite enemies never have chips")
			check(saw_above25 if zone in ["hell","heaven"] else not saw_above25,zone+" field level limit distinguishes old and new regions")
			var boss:Array=RaidCatalog.enemy_loadout("boss",zone,tier,sample);var cards:int=0;var guns:int=0
			for entry in boss:
				if entry.id=="protection_card":cards+=int(entry.qty)
				if GameCatalog.items()[entry.id].kind=="gun":guns+=1
			if zone in ["hell","heaven"]:
				var limits:Array={"black":[2,4],"despair":[4,7],"no_return":[7,10]}[tier]
				check(cards>=limits[0] and cards<=limits[1] and guns==2,zone+" special Boss has two real guns and a useful protection-card supply")
			else:check(cards==0,zone+" earlier Boss does not bypass the special-map card source")
	for tier in ["normal","confidential","black","despair","no_return"]:
		var count:int=0;var valid:bool=true
		for i in range(200000):
			for entry in RaidCatalog.boss_bonus_loot(tier,sample):
				count+=1;valid=valid and GameCatalog.items()[entry.id].kind=="plugin" and entry.rarity==6 and entry.plugin_affixes.size()==7
				for affix in entry.plugin_affixes:valid=valid and GameCatalog.affix_quality(affix)==0
		check(valid,tier+" rare chips have seven real white affixes and quality six bodies")
		var expected:float=200000*float(RaidCatalog.rare_drop_rates(tier).boss_rainbow)
		check(count==0 if expected==0 else (count>expected*0.15 and count<expected*3),tier+" follows the declared extremely rare chip rate")
		probability_counts[tier]={"rolls":200000,"chips":count,"probability":RaidCatalog.rare_drop_rates(tier).boss_rainbow}
	var clean:bool=true
	for i in range(200):
		for entry in RaidCatalog.roll_loot([],"secure","hell","no_return",sample):
			if entry[0] in ["red_packet_88","rainbow_packet_648"]:clean=false
	check(clean and not GameCatalog.items().has("red_packet_88") and not GameCatalog.items().has("rainbow_packet_648"),"retired packets have no current loot or catalogue source")
	check(RaidCatalog.tiers().normal.red_chance<0.01,"normal-map exclusive red probability is reduced")
func test_pressure():
	reset_player(center);game.raid_tier="normal";game.world.zone_id="dam"
	var loadout:Array=[]
	for id in ["plate_carrier","ballistic_helmet","armored_legs"]:
		var entry:Dictionary=game.state._entry(id,1,4);entry.affixes=[];loadout.append(entry)
	var easy:Dictionary=enemy("elite",center+Vector2(80,0));easy.loadout=loadout.duplicate(true);easy.health=10000;easy.max_health=10000
	game._sync_enemy_defense(easy);var easy_shield:float=easy.shield_max;easy.shield=0;game._hit_enemy(easy,100,5)
	var easy_loss:float=10000-easy.health
	game.world.zone_id="heaven";game.raid_tier="no_return"
	var hard:Dictionary=enemy("elite",center+Vector2(80,0));hard.loadout=loadout.duplicate(true);hard.health=10000;hard.max_health=10000
	game._sync_enemy_defense(hard);hard.shield=0;game._hit_enemy(hard,100,5)
	check(hard.shield_max>easy_shield*3,"same armor gains actual higher-pressure shields")
	check(10000-hard.health<easy_loss*0.6 and 10000-hard.health>0,"map and tier pressure increases actual armor without total immunity")
	check(RaidCatalog.pressure_profile("heaven","no_return").damage>RaidCatalog.pressure_profile("dam","normal").damage*3,"same weapon receives stronger map and tier damage multipliers")
	hard.gear_pressure={"armor":2.0,"shield":3.0,"shield_regen":2.0};game.game_mode="dungeon";game._sync_enemy_defense(hard)
	check(is_equal_approx(hard.shield_max,easy_shield*3),"dungeon explicit pressure is applied once after equipment stats")
	game.game_mode="extraction";game.world.zone_id="harbor";game.raid_tier="normal"
func test_new_attacks():
	game.world.zone_id="heaven";game.raid_tier="black"
	for variant in ["inferno","sentinel","storm","seraph"]:
		reset_player(center+Vector2(230,0));var boss:Dictionary=enemy("boss",center);boss.boss_variant=variant;boss.territory_radius=800
		boss.loadout=[gun_entry("mp5"),gun_entry("vector")];game.zombies=[boss]
		game._update_boss(boss,0.01,game._combat_settings())
		check(boss.phase>=0.8 and boss.boss_action=={"inferno":"flame_cross","sentinel":"prism_lance","storm":"storm_marks","seraph":"dual_barrage"}[variant],variant+" has a distinct telegraphed action")
		game._update_boss(boss,1.1,game._combat_settings())
		if variant in ["inferno","sentinel"]:
			check(game.projectiles.size()==(4 if variant=="inferno" else 3) and game.projectiles[0].kind=="boss_beam",variant+" produces actual beam geometry")
			game.player_pos=center+Vector2(160,160) if variant=="inferno" else center+Vector2(0,200)
			game._tick_projectiles(1.0);check(game.state.health==100,variant+" beam gaps provide a real dodge")
		elif variant=="storm":
			check(game.projectiles.size()==4 and game.projectiles[0].life<game.projectiles[-1].life,"storm strikes are staggered rather than one simultaneous blast")
		else:check(int(boss.burst_left)>0,"seraph enters a sustained two-gun attack state")
	reset_player(center+Vector2(250,0));var boss:Dictionary=enemy("boss",center);boss.boss_variant="seraph";boss.territory_radius=800;boss.loadout=[gun_entry("mp5"),gun_entry("vector")];game.zombies=[boss];game.raid_tier="no_return"
	game._update_boss(boss,0.01,game._combat_settings());game._update_boss(boss,1.1,game._combat_settings())
	for i in range(8):game._update_boss(boss,0.12,game._combat_settings())
	check(game.projectiles.size()==16 and boss.loadout[0].ammo==10 and boss.loadout[1].ammo==10 and int(boss.combat_magazines["0"])==int(GameCatalog.weapon_stats(boss.loadout[0]).magazine)-8 and int(boss.combat_magazines["1"])==int(GameCatalog.weapon_stats(boss.loadout[1]).magazine)-8,"no-return Boss fires sixteen actual shots from two virtual magazines and preserves loot rounds")
	check(game.projectiles[0].velocity.angle()!=game.projectiles[1].velocity.angle(),"dual-gun fire sweeps across lanes instead of perfect homing")
	var hp:float=boss.health;boss.dungeon_invulnerable=true;game._hit_enemy(boss,10000,5);check(boss.health==hp,"dungeon mechanism invulnerability blocks real damage")
	boss.dungeon_invulnerable=false;boss.phase=0.8;boss.phase_max=1;boss.burst_left=0;boss.boss_action="fan";boss.dungeon_haste=2.0;boss.dungeon_boss=true;boss.alert=8
	game._update_boss(boss,0.1,game._combat_settings());check(is_equal_approx(boss.phase,0.6),"dungeon haste accelerates the windup exactly once")
	game.world.structures=[{"type":"wall","pos":center+Vector2(100,0),"rotation":0}]
	game._update_boss(boss,0.01,game._combat_settings());check(not boss.leashing,"dungeon Boss keeps its encounter when the player uses cover")
	game.world.structures.clear();game.world.zone_id="harbor";game.raid_tier="normal";game.projectiles.clear()
func test_creature_mechanics():
	reset_player(center+Vector2(70,0));var brute:Dictionary=enemy("brute",center);brute.loadout=[game.state._entry("axe",1,2)];game.zombies=[brute]
	game._update_enemies(0.01);check(brute.windup>0.7,"brute announces its heavy melee swing")
	game.player_pos=center+Vector2(145,0);game._update_enemies(0.8);check(game.state.health==100,"brute swing can be dodged")
	reset_player(center+Vector2(150,0));var crawler:Dictionary=enemy("crawler",center);game.zombies=[crawler]
	game._update_enemies(0.01);game._update_enemies(0.36);game._update_enemies(0.2)
	check(crawler.pos.x>center.x+40,"crawler executes a short fast lunge")
	reset_player(center+Vector2(210,0));var scream:Dictionary=enemy("screamer",center);var ally:Dictionary=enemy("zombie",center-Vector2(200,0));ally.alert=0;ally.search_time=0;game.zombies=[scream,ally]
	game._update_enemies(0.01);check(ally.alert==0,"remote zombie is not initially alerted")
	game._update_enemies(0.81);check(ally.alert>0,"screamer wakes nearby allies after its warning")
	reset_player(center+Vector2(60,0));var volatile:Dictionary=enemy("volatile",center);volatile.health=1;game.zombies=[volatile];game._hit_enemy(volatile,10000)
	check(game.state.health==100 and game.projectiles.size()==1 and game.projectiles[0].life==1.0,"volatile death gives a full warning before exploding")
	game._tick_projectiles(1.1);check(game.state.health<100,"volatile explosion causes real local damage")
func test_legacy_chip_filter():
	game.game_mode="extraction";game.in_raid=true;game.raid_tier="black";game.world.zone_id="harbor"
	var gun:Dictionary=gun_entry("m4a1");gun.plugins=["plugin_damage"];gun.plugin_instances=[{"id":"plugin_damage","rarity":5,"qty":1}]
	var guard:Dictionary=enemy("gunner",center);guard.id="old_chip_guard";guard.loadout=[gun,{"id":"plugin_shield","qty":1,"rarity":6}]
	game._raid_enemy_loot(guard);var bag:Dictionary=game.world.objects.back()
	check(bag.contents.size()==1 and bag.contents[0].plugins.is_empty() and bag.contents[0].plugin_instances.is_empty(),"old saved ordinary enemies cannot drop standalone or installed chips")
	var count:int=game.world.objects.size();game._raid_enemy_loot(guard);check(game.world.objects.size()==count,"ordinary loot still settles exactly once")
