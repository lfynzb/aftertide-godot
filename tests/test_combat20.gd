extends "res://tests/test_combat122.gd"
var loot_stats:Dictionary={}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat20")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat20";root.add_child(game);game.set_process(false)
	game.start_mode("extraction",false);game.hud.close_panels();game.raid_tier="black";game._switch_raid_world("harbor",true);game.in_raid=true
	center=find_clear();print("COMBAT20 arena: ",center)
	test_brute_jump20();test_specials20();test_biology20();test_loot20();test_rainbow20();test_restore20();test_spawns20()
	test_winged_mobs();test_satan();test_michael();test_new_smoke_and_rewards();test_energy_cycle20()
	test_guns();test_tactics();test_virtual_ammunition();test_smoke_perception();test_operator_kills();test_blink_wall()
	FileAccess.open("/tmp/homeward-combat20/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"loot":loot_stats},"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("COMBAT20_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func setup20(kind:String,distance:float=240)->Dictionary:
	reset_player(center+Vector2(distance,0));game.operators.reset_combat();game.state.stamina=100;game.raid_tier="black"
	var z:Dictionary=enemy(kind,center);game.zombies=[z];return z

func make_boss(variant:String,counter:int=0)->Dictionary:
	var z:Dictionary=super.make_boss(variant,counter)
	game._sync_enemy_defense(z);z.shield=0
	return z

func test_energy_cycle20():
	var z:Dictionary=make_boss("seraph",0);game.raid_tier="no_return"
	game._update_boss(z,0.01,game._combat_settings())
	check(z.boss_action=="dual_barrage" and z.phase>0.5,"innate dual-energy barrage retains its release warning")
	game._update_boss(z,2.0,game._combat_settings())
	check(z.burst_left==8 and game.projectiles.is_empty(),"warning starts an eight-pair innate burst without a physical gun")
	for i in range(8):game._update_boss(z,0.12,game._combat_settings())
	check(game.projectiles.size()==16 and z.burst_left==0 and z.cooldown==2.0,"complete dual-energy burst releases sixteen shots then a two-second recovery window")
	game._update_boss(z,0.2,game._combat_settings());check(game.projectiles.size()==16,"recovery window does not emit extra energy shots")

func test_brute_jump20():
	var z:Dictionary=setup20("brute");game._update_enemies(0.01)
	check(z.windup==1.05 and z.aim_point==game.player_pos,"brute locks its landing point with 1.05 seconds of warning")
	var locked:Vector2=z.aim_point;game.player_pos+=Vector2(0,180);game._update_enemies(0.6)
	check(z.aim_point==locked and z.pos==center and game.state.health==100,"jump warning neither tracks evasion nor damages early")
	game._update_enemies(0.5);check(z.leap_left==0.44,"brute starts a real timed jump after warning")
	game._update_enemies(0.2);check(z.pos.x>center.x+70 and z.pos.x<locked.x,"jump has intermediate physical positions")
	game._update_enemies(0.3);check(z.pos.distance_to(locked)<1 and game.state.health==100,"locked landing is avoidable by lateral movement")
	z=setup20("brute");game._update_enemies(0.01);game._update_enemies(1.1);game._update_enemies(0.45)
	check(game.state.health<100 and z.cooldown>3,"brute jump deals real landing damage and opens a recovery window")
	z=setup20("brute");game._update_enemies(0.01)
	game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}]
	game._update_enemies(1.1);game._update_enemies(0.5)
	check(z.pos.x<center.x+72 and game.world.is_walkable(z.pos,18),"a wall appearing after lock shortens the jump safely without phasing")
	check(game.state.health==100,"wall-shortened jump cannot damage a distant player through cover")
	game.world.structures.clear()
	z=setup20("brute");game._update_enemies(0.01);game.operators.select("medic");game.operators.activate();game._update_enemies(1.1)
	check(z.windup==0 and float(z.get("leap_left",0))==0,"concealment cancels an unreleased brute jump")
	game.operators.reset_combat();z=setup20("brute");game._update_enemies(0.01);game._update_enemies(1.1);game.operators.select("medic");game.operators.activate();game._update_enemies(0.5)
	check(game.state.health<100,"already airborne brute retains its locked landing danger inside smoke")
	game.operators.reset_combat()

func test_specials20():
	var binder:Dictionary=setup20("binder");game._update_enemies(0.01)
	check(binder.windup==1.0 and game.projectiles.is_empty(),"binder telegraphs its fixed projectile lane")
	game._update_enemies(1.05);check(game.projectiles.size()==1 and game.projectiles[0].kind=="tether","binder emits a physical tether projectile")
	var shots:Array=game.projectiles.duplicate(true);var before:Vector2=game.player_pos;advance_projectiles(0.8)
	check(game.state.health<100 and game.state.stamina==72 and game.player_pos.x<before.x,"tether hit damages, drains stamina and physically pulls")
	reset_player(center+Vector2(240,120));game.state.stamina=100;game.projectiles=shots.duplicate(true);advance_projectiles(0.8)
	check(game.state.health==100 and game.state.stamina==100,"tether can be sidestepped")
	reset_player(center+Vector2(240,0));game.world.structures=[{"type":"wall","pos":center+Vector2(96,0),"rotation":0}];game.projectiles=shots.duplicate(true);advance_projectiles(0.8)
	check(game.state.health==100 and game.player_pos.x==center.x+240,"walls intercept tether and prevent through-wall dragging")
	game.world.structures.clear()
	var bombardier:Dictionary=setup20("bombardier");game._update_enemies(0.01);var aim:Vector2=bombardier.aim_point
	game.player_pos+=Vector2(0,-160);game._update_enemies(1.3)
	check(game.projectiles.size()==3 and game.projectiles[0].pos==aim,"bombardier lays three locked delayed blast circles")
	shots=game.projectiles.duplicate(true);advance_projectiles(1.2);check(game.state.health==100,"moving out of blast circles is safe")
	reset_player(aim);game.projectiles=shots.duplicate(true);advance_projectiles(0.9);check(game.state.health==100,"corruption blasts have a second visible ground delay")
	advance_projectiles(0.3);check(game.state.health<100,"corruption blast has real area damage")
	var herald:Dictionary=setup20("herald");var ally:Dictionary=enemy("zombie",center+Vector2(70,50));var human:Dictionary=enemy("gunner",center+Vector2(80,-60));human.loadout=[gun_entry("glock17")];game.zombies=[herald,ally,human]
	var old_power:float=game._enemy_combat_profile(ally).damage_mult
	game._update_enemies(0.01);game._update_enemies(1.3)
	check(float(ally.get("fury",0))>3 and float(human.get("fury",0))==0,"herald rallies nearby biological allies but not human gunmen")
	check(is_equal_approx(float(game._enemy_combat_profile(ally).damage_mult),old_power*1.25),"fury actually increases biological damage")
	game.player_pos=center+Vector2(2000,0);game._update_enemies(6)
	check(float(ally.get("fury",0))==0 and game._enemy_combat_profile(ally).damage_mult==old_power,"rally buff expires even when the group is offscreen")
	for kind in ["binder","bombardier","herald"]:
		var z:Dictionary=setup20(kind);game.operators.select("medic");game.operators.activate();z.windup=0.1;game._update_enemies(0.2)
		check(game.projectiles.is_empty() and z.windup==0,kind+" respects doctor concealment before release")
	game.operators.reset_combat()

func test_biology20():
	for kind in ["zombie","brute","binder","bombardier","herald","boss"]:
		var z:Dictionary=setup20(kind);z.boss_variant="seraph";z.territory_radius=1000
		game._sync_enemy_defense(z);var original:Vector3=Vector3(z.shield_max,z.shield_regen,z.innate_armor);var damage:float=game._enemy_melee_damage(z)
		var gear:Dictionary=game.state._entry("plate_carrier",1,5);gear.upgrade=100;gear.progression_version=1;GameCatalog.normalize_enhancement(gear)
		z.loadout=[gun_entry("barrett_m82"),gear,game.state._entry("war_hammer",1,5)];game._sync_enemy_defense(z)
		check(Vector3(z.shield_max,z.shield_regen,z.innate_armor)==original and game._enemy_melee_damage(z)==damage,kind+" intrinsic defense and melee do not change with loot equipment")
		check(game._enemy_gun(z).is_empty(),kind+" cannot treat loot guns as combat weapons")
	var boss:Dictionary=setup20("boss");boss.boss_variant="seraph";boss.shot_dir=Vector2.RIGHT;boss.burst_total=8;boss.burst_left=8;boss.loadout=[]
	check(game._fire_boss_pair(boss) and game.projectiles.size()==2 and game.projectiles[0].kind=="boss_energy","Boss dual energy skill fires with no physical gun or ammo")
	var old:Array=game.projectiles.duplicate(true);boss.loadout=[gun_entry("barrett_m82")];game.projectiles.clear();game._fire_boss_pair(boss)
	check(game.projectiles[0].damage==old[0].damage,"legacy gun strength cannot inflate Boss energy damage")
	var human:Dictionary=setup20("elite");human.loadout=[gun_entry("glock17")];var weaker:float=game._enemy_bullet_damage(human,1.0)
	human.loadout=[gun_entry("barrett_m82")];check(game._enemy_bullet_damage(human,1.0)>weaker*2,"human combat still reflects its physical firearm model")

func test_loot20():
	var dice:=RandomNumberGenerator.new();dice.seed=202005
	for zone in RaidCatalog.maps():
		for tier in RaidCatalog.available_tiers(zone):
			for kind in ["zombie","runner","brute","binder","bombardier","herald","demon","angel","boss"]:
				var legal:bool=true;var has_chip:bool=false;var rare:int=0
				for i in range(40):
					var bag:Array=RaidCatalog.enemy_loadout(kind,zone,tier,dice)
					legal=legal and not bag.is_empty()
					for item in bag:
						legal=legal and RaidCatalog.biological_item_allowed(item) and GameCatalog.items().has(item.id)
						if GameCatalog.items()[item.id].kind=="plugin":has_chip=true
						if int(item.rarity)>=(3 if tier=="normal" else 4):rare+=1
				check(legal,zone+" "+tier+" "+kind+" biological bags contain no gun melee armor or ammunition")
				check(has_chip,zone+" "+tier+" "+kind+" can supply physical chips")
				if kind=="boss":check(rare>=80,zone+" "+tier+" Boss yields several valuable supplies each kill")
	var z:Dictionary=setup20("brute");z.loadout=[gun_entry("akm"),game.state._entry("plate_carrier",1,5),{"id":"hell_cinder_sun","qty":1,"rarity":6,"uid":"old_exact_rainbow"},{"id":"plugin_damage","qty":1,"rarity":4,"uid":"old_exact_chip"}]
	var original:Array=z.loadout.duplicate(true);game._raid_enemy_loot(z)
	var bag:Dictionary=game.world.objects.back();check(bag.contents.size()==2 and bag.contents[0].uid=="old_exact_rainbow" and bag.contents[1].uid=="old_exact_chip","legacy biological death filters gear but keeps the exact rare collectible and chip")
	check(z.loadout==original,"death filtering does not mutate or reroll saved biological loadout")
	var count:int=game.world.objects.size();game._raid_enemy_loot(z);check(game.world.objects.size()==count,"repeated biological death cannot create duplicate rewards")
	var human:Dictionary=setup20("gunner");human.id="human_full_bag20";human.loadout=[gun_entry("akm"),game.state._entry("plate_carrier",1,3)]
	game._raid_enemy_loot(human);check(game.world.objects.back().contents.size()==2,"human full gun-and-armor bag is retained")

func test_rainbow20():
	var global_ids:Array=["meme_nailong","meme_dolphin_lulu","meme_kunkun","meme_blade_shield"];var seen:Dictionary={};var dice:=RandomNumberGenerator.new();dice.seed=202020
	for tier in ["normal","confidential","black","despair","no_return"]:
		check(RaidCatalog.rainbow_collection_rates(tier).secure>0 and RaidCatalog.rainbow_collection_rates(tier).boss>0,tier+" declares a nonzero but ultra-rare total rainbow chance")
	for zone in RaidCatalog.maps():
		var legal:bool=true;var count:int=0
		var actual_tier:String=RaidCatalog.available_tiers(zone).back()
		for i in range(250000):
			for item in RaidCatalog.rainbow_collection_loot(zone,actual_tier,"boss",dice):
				count+=1;seen[item.id]=true
				legal=legal and item.rarity==6 and GameCatalog.items().has(item.id) and (item.id in global_ids or GameCatalog.items()[item.id].zone==zone)
		var expected:float=250000*RaidCatalog.rainbow_collection_rates(actual_tier).boss
		check(legal,zone+" shared-pool roll respects exclusive rainbow regions")
		check(absf(count-expected)<5*sqrt(expected),zone+" total rainbow probability did not multiply with the four added collectibles")
		loot_stats[zone]={"tier":actual_tier,"trials":250000,"observed":count,"expected":expected}
	for id in global_ids+["hell_cinder_sun","hell_last_ember","heaven_zero_halo","heaven_dawn_seed"]:check(seen.has(id),id+" is reachable through the actual combined source pool")
	check(RaidCatalog.rainbow_collection_loot("dam","black","zombie",dice).is_empty(),"ordinary zombie deaths do not become a rainbow farming source")

func test_restore20():
	game.world_seed=42;game._switch_raid_world("hell",true);game.in_raid=true
	var snapshot:Dictionary=game._snapshot_zone();var saved:Dictionary=snapshot.enemies[0]
	saved.kind="brute";saved.loadout=[gun_entry("m4a1"),{"id":"hell_last_ember","qty":1,"rarity":6,"uid":"saved_rare20"}];saved.fury=3.1
	var exact:Array=saved.loadout.duplicate(true);var id:String=saved.id
	game._restore_zone(snapshot);var found:Dictionary={}
	for z in game.zombies:
		if z.id==id:found=z
	check(found.loadout==exact and found.kind=="brute","new facilities and biological rules never reroll a saved rare loadout")
	check(found.get("fury",0)==3.1,"temporary biological rally duration survives save restoration")
	game._raid_enemy_loot(found);check(game.world.objects.back().contents.size()==1 and game.world.objects.back().contents[0].uid=="saved_rare20","restored biological death keeps rare item and filters old firearm")
	game._switch_raid_world("harbor",true);center=find_clear();game.in_raid=true

func test_spawns20():
	for zone in RaidCatalog.maps():
		game.raid_tier=RaidCatalog.available_tiers(zone).front();game._switch_raid_world(zone,true)
		var lower:int=game.zombies.size()
		game.raid_tier=RaidCatalog.available_tiers(zone).back();game._spawn_enemies()
		var kinds:Dictionary={};var safe:bool=true;var biological:bool=true
		for z in game.zombies:
			kinds[z.kind]=true
			safe=safe and game.world.is_walkable(z.pos,20 if z.kind=="boss" else 18 if z.kind=="brute" else 12)
			if not RaidCatalog.is_human(str(z.kind)):
				for item in z.get("loadout",[]):biological=biological and RaidCatalog.biological_item_allowed(item)
		check(game.zombies.size()>lower,zone+" highest tier increases actual enemy density")
		check(safe,zone+" actual spawns fit their individual body radii")
		check(biological,zone+" actual biological spawns receive loot-only supplies")
		for kind in ["brute","binder","bombardier","herald"]:check(kinds.has(kind),zone+" highest tier really spawns "+kind)
	game.raid_tier="black";game._switch_raid_world("harbor",true);center=find_clear();game.in_raid=true
