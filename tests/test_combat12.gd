extends "res://tests/test_combat11.gd"
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat12")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat12"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="normal"
	center=find_clear();print("COMBAT12 arena: ",center)
	test_guns();test_tactics();test_boss();test_creature_mechanics();test_legacy_chip_filter()
	test_normal_limits();test_smoke_perception();test_operator_kills()
	FileAccess.open("/tmp/homeward-combat12/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("COMBAT12_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
func test_normal_limits():
	var dice:=RandomNumberGenerator.new();dice.seed=121212
	for zone in ["dam","lab","harbor"]:
		for kind in ["gunner","elite","brute","zombie"]:
			var legal:bool=true;var mixed:bool=false
			for i in range(160):
				var levels:Array=[]
				for item in RaidCatalog.enemy_loadout(kind,zone,"normal",dice):
					if GameCatalog.enhancement_eligible(item):
						legal=legal and int(item.upgrade)<=19 and int(item.rarity)<=3 and int(item.rarity)==GameCatalog.quality_for_level(item.upgrade)
						levels.append(item.upgrade)
				for level in levels:
					if level!=levels[0]:mixed=true
			check(legal,zone+" "+kind+" normal gear is at most purple19")
			if kind!="zombie":check(mixed,zone+" "+kind+" rolls armor and weapon independently")
	var loadout:Array=[]
	for id in ["m4a1","plate_carrier","military_pack"]:
		var item:Dictionary=game.state._entry(id,1,5);item.upgrade=100;item.progression_version=1;GameCatalog.normalize_enhancement(item);item.ammo=19
		loadout.append(item)
	var boss:Dictionary={"kind":"boss","loadout":loadout.duplicate(true)}
	check(not RaidCatalog.enforce_enemy_loadout_limits(boss,"normal") and boss.loadout[0].upgrade==100,"Boss remains an explicit normal-tier exception")
	var guard:Dictionary=enemy("elite",center);guard.loadout=loadout.duplicate(true)
	check(not RaidCatalog.enforce_enemy_loadout_limits(guard,"black"),"non-normal tiers do not downgrade existing equipment")
	game.game_mode="extraction";game.in_raid=true;game.raid_tier="normal"
	game._sync_enemy_defense(guard);guard.shield=guard.shield_max
	var old_shield:float=guard.shield_max;game.zombies=[guard];game.player_pos=center+Vector2(300,0)
	game._update_enemies(0.01)
	check(guard.loadout[0].upgrade==19 and guard.loadout[1].rarity==3,"old NPC loadouts are capped before actual AI combat")
	check(guard.shield_max<old_shield and guard.shield<=guard.shield_max,"legacy high shields are reduced to the capped armor capacity")
	check(guard.loadout[0].ammo==19,"legacy correction preserves actual magazine ammunition count")
	check(not RaidCatalog.enforce_enemy_loadout_limits(guard,"normal"),"correction is stable and does not reroll on each frame")
	var legacy:Dictionary=enemy("gunner",center);legacy.id="legacy_normal12";legacy.loadout=loadout.duplicate(true)
	game._raid_enemy_loot(legacy)
	var legal:bool=true
	for item in game.world.objects.back().contents:
		if GameCatalog.enhancement_eligible(item):legal=legal and item.upgrade<=19 and item.rarity<=3
	check(legal,"old saved normal NPC full loot bag cannot contain gold, red or rainbow gear")
	var old_bag_id:String=str(game.world.objects.back().id)
	game.world.objects.back().contents=loadout.duplicate(true)
	game.world.add_loot_bag("player_stash12",center+Vector2(0,50),loadout.duplicate(true),"玩家自存物品")
	legacy.loadout=loadout.duplicate(true);legacy.health=0;game.zombies=[legacy]
	var old_snapshot:Dictionary=game._snapshot_zone();game._restore_zone(old_snapshot)
	check(game._find_object(old_bag_id).contents[0].upgrade==19,"loading a previously killed normal enemy also caps its existing corpse bag")
	check(game._find_object("player_stash12").contents[0].upgrade==100,"NPC legacy correction never downgrades player-owned ground inventory")
	var found:Dictionary={};var cores:int=0
	for i in range(1000):
		for item in RaidCatalog.enemy_loadout("brute","dam","normal",dice):found[item.id]=true
		for item in RaidCatalog.roll_loot([],"tech","dam","normal",dice):
			if item[0]=="tech_core":cores+=1
	for id in ["machete","fire_axe","katana","war_hammer","halberd"]:check(found.has(id),id+" is naturally carried by melee enemies")
	check(cores>20 and cores<90,"tech containers supply cores near the declared five percent chance")
	var boss_cores:int=0
	for item in RaidCatalog.enemy_loadout("boss","dam","normal",dice):
		if item.id=="tech_core":boss_cores+=item.qty
	check(boss_cores==1,"Boss has exactly one physical expansion core")
func smoke_setup():
	reset_player(center+Vector2(210,0));game.raid_tier="black";game.game_mode="extraction";game.in_raid=true
	game.operators.select("medic");game.hud.close_panels();game.paused=false;game.focus_paused=false
	check(game.operators.activate(),"medic activates smoke in a real raid")
func test_smoke_perception():
	smoke_setup()
	var guard:Dictionary=enemy("gunner",center);guard.loadout=[gun_entry("m4a1")];guard.windup=0.05;guard.aim_point=game.player_pos
	var seen:Vector2=guard.last_seen_pos
	game.zombies=[guard];game.player_pos+=Vector2(0,95);game._update_enemies(0.1)
	check(game.player_is_concealed() and game.smoke_blocks_sight(center,game.player_pos),"smoke helpers hide the medic from enemy sight")
	check(guard.last_seen_pos==seen and not guard.seen_tracking,"concealed movement does not leak current position into enemy tracking")
	check(game.projectiles.is_empty() and guard.windup==0,"smoke cancels an unreleased gun aim without a new shot")
	var hp:float=game.state.health
	for kind in ["zombie","runner","brute","spitter","screamer"]:
		var z:Dictionary=enemy(kind,game.player_pos-Vector2(20,0));z.windup=0.04
		game.zombies=[z];game._update_enemies(0.1)
		check(game.state.health==hp and game.projectiles.is_empty(),kind+" cannot acquire or strike a concealed player")
	var boss:Dictionary=enemy("boss",center);boss.boss_variant="seraph";boss.home=center-Vector2(80,0);boss.territory_radius=1000;boss.phase=0.2;boss.burst_left=4
	game.zombies=[boss]
	game.projectiles=[{"kind":"bullet","pos":game.player_pos-Vector2(25,0),"velocity":Vector2(600,0),"life":1.0,"radius":4.0,"color":Color.WHITE,"damage":20.0,"source_id":boss.id},{"kind":"boss_blast","pos":game.player_pos,"velocity":Vector2.ZERO,"life":0.2,"max":0.2,"radius":60.0,"damage":10.0,"color":Color.RED,"source_id":boss.id}]
	game._update_enemies(0.1)
	check(boss.leashing and boss.phase==0 and boss.burst_left==0,"Boss stops tracking and unreleased attacks when medic disappears")
	check(game.projectiles.size()==2,"smoke disengagement retains already fired bullets and ground hazards")
	game._tick_projectiles(0.1);check(game.state.health<hp,"already fired projectiles still injure a concealed medic")
	var after_bullet:float=game.state.health
	# Advance beyond the existing non-bullet hurt grace, independent of smoke.
	game.hurt_timer=maxf(0,game.hurt_timer-1.0);game._tick_projectiles(1.0)
	check(game.state.health<after_bullet,"existing area danger also remains active inside smoke")
	game.projectiles.clear();game.zombies=[]
	var gun:Dictionary=gun_entry("m4a1");gun.ammo=0;game.state.inventory=[gun];game.state.equipped.weapon=gun.uid;game.state.active_weapon_slot="weapon"
	game.cooldown=0;game.reload_timer=0;game._attack()
	check(game.operators.revealed_remaining==0,"empty-magazine trigger does not reveal the medic")
	gun.ammo=3;game.cooldown=0;game.reload_timer=0;game._attack()
	check(gun.ammo==2 and game.operators.revealed_remaining>2.4,"an actual firearm shot invokes the 2.5-second reveal")
	check(not game.player_is_concealed() and not game.smoke_blocks_sight(center,game.player_pos),"firing temporarily disables both concealment helpers")
	guard=enemy("gunner",center);guard.loadout=[gun_entry("m4a1")];game.zombies=[guard];game._update_enemies(0.01)
	check(guard.windup>0 and guard.seen_tracking,"enemies reacquire the firing player through smoke")
	game.operators.tick(2.6);check(game.player_is_concealed(),"smoke conceals again after reveal expires while smoke remains")
	game.game_mode="dungeon";check(not game.player_is_concealed(),"operator smoke cannot conceal a dungeon player")
	game.game_mode="extraction";game.operators.reset_combat();game.projectiles.clear()
func test_operator_kills():
	game.game_mode="extraction";game.in_raid=true;game.raid_tier="black";game.operators.select("weichong")
	for firearm in [false,true]:
		reset_player(center);game.operators.cooldown=18
		var weapon:Dictionary=gun_entry("m4a1") if firearm else game.state._entry("axe",1,0)
		game.state.inventory=[weapon];game.state.equipped.weapon=weapon.uid;game.state.active_weapon_slot="weapon";game.player_facing=Vector2.RIGHT
		var z:Dictionary=enemy("zombie",center+Vector2(50,0));z.health=1;game.zombies=[z]
		game._attack();check(z.health<=0 and game.operators.cooldown==0,("gun" if firearm else "melee")+" kill refreshes weichong ability")
		game.operators.cooldown=18;game._hit_enemy(z,1000);check(game.operators.cooldown==18,"dead target cannot trigger a second kill refresh")
	game.operators.reset_combat()
