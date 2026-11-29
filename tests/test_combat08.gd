extends SceneTree
var game
var center:=Vector2.ZERO
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("COMBAT08 FAIL: "+label)
func enemy(kind:String,pos:Vector2)->Dictionary:
	return {"id":"test_"+kind,"kind":kind,"pos":pos,"home":center,"health":500.0,"max_health":500.0,"shield":0.0,"shield_max":0.0,"shield_regen":0.0,"alert":8.0,"cooldown":0.0,"stun":0.0,"facing":Vector2.RIGHT,"path":[],"repath":0.0,"wander":0.0,"windup":0.0,"phase":0.0,"leashing":false,"territory_radius":260.0,"boss_action":"idle","phase_max":1.0,"attack_counter":0,"charge_time":0.0,"loadout":[],"loot_dropped":false,"last_seen_pos":game.player_pos,"strafe_sign":1.0,"tactic_timer":2.0,"search_time":3.0}
func gun_entry(id:String)->Dictionary:
	var entry:Dictionary=game.state._entry(id,1,0)
	entry.ammo=10;entry.ammo_rarity=0
	return entry
func find_clear()->Vector2:
	# Locate the whole firing lane on the actual chart, including its eastern half.
	var bounds := Rect2(Vector2(128,128),game.world.world_size-Vector2(256,256))
	for y in range(ceili(bounds.position.y+264),floori(bounds.end.y-264),60):
		for x in range(ceili(bounds.position.x+264),floori(bounds.end.x-384),60):
			var p:=Vector2(x,y)
			if not game.world.is_walkable(p,90):continue
			var clear:bool=true
			for dy in range(-240,241,60):
				for dx in range(-240,361,60):
					if not game.world.is_walkable(p+Vector2(dx,dy),24):clear=false;break
				if not clear:break
			if clear:return p
	check(false,"No 600 × 480 combat fixture on the current chart")
	return game.world.spawn_position
func reset_player(p:Vector2):
	game.player_pos=p;game.state.health=100;game.state.shield=0;game.state.buffs.clear();game.hurt_timer=0
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.cooldown=0;game.reload_timer=0;game.focus_paused=false
	game.effects.clear();game.projectiles.clear()
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-combat08")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-combat08"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="normal"
	center=find_clear();print("COMBAT08 arena: ",center)
	test_guns();test_tactics();test_boss();test_loot()
	await test_save()
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	print("COMBAT08_RESULT: %d checks, %d failures"%[checks,failures])
	await create_timer(0.1).timeout
	quit(1 if failures else 0)
func test_guns():
	var guns:Array=[]
	for id in GameCatalog.items():
		if GameCatalog.items()[id].kind=="gun":guns.append(id)
	check(guns.size()>=18,"eighteen actual models available")
	var enemy_models:Dictionary={}
	var loadout_rng:=RandomNumberGenerator.new();loadout_rng.seed=8808
	for zone in ["dam","lab","harbor"]:
		for i in range(160):
			for entry in RaidCatalog.enemy_loadout("gunner",zone,"normal",loadout_rng):
				if GameCatalog.items()[entry.id].kind=="gun":enemy_models[entry.id]=true
	for id in guns:check(enemy_models.has(id),id+" has a real themed enemy spawn source")
	for id in guns:
		reset_player(center)
		var item:Dictionary=gun_entry(id);item.grid_x=-1;item.grid_y=-1
		game.state.inventory=[item];game.state.equipped.weapon=item.uid;game.state.active_weapon_slot="weapon"
		game.player_facing=Vector2.RIGHT
		var target:Dictionary=enemy("zombie",center+Vector2(70,0));target.health=5000;target.max_health=5000
		game.zombies=[target];game.rng.seed=2301;game._attack()
		var stats:Dictionary=GameCatalog.weapon_stats(item)
		var tracers:int=0
		for effect in game.effects:
			if effect.kind=="tracer":tracers+=1
		check(item.ammo==9,id+" consumes exactly one cartridge")
		check(tracers==int(stats.pellets),id+" emits its real pellet count")
		check(target.health<5000,id+" can damage a real target")
		var shooter:Dictionary=enemy("elite",center);shooter.loadout=[gun_entry(id)];shooter.shot_dir=Vector2.RIGHT
		game.projectiles.clear();game.rng.seed=799
		var expected:float=game._enemy_bullet_damage(shooter)
		game.rng.seed=799;game._fire_enemy_weapon(shooter)
		var total:float=0
		for shot in game.projectiles:total+=float(shot.damage)
		check(game.projectiles.size()==int(stats.pellets),id+" enemy pellet count")
		check(is_equal_approx(total,expected),id+" pellet damage divides whole shot without multiplication")
		check(shooter.loadout[0].ammo==10 and game._enemy_combat_ammo(shooter)==int(game._enemy_weapon_stats(shooter).magazine)-1,id+" enemy consumes a virtual round and preserves loot ammunition")
	check(GameCatalog.weapon_stats(gun_entry("m24")).cooldown>GameCatalog.weapon_stats(gun_entry("m249")).cooldown*5,"sniper and machinegun cadence differ")
	reset_player(center);game.player_facing=Vector2.RIGHT
	var shot:Dictionary=gun_entry("remington870");shot.grid_x=-1;shot.grid_y=-1
	game.state.inventory=[shot];game.state.equipped.weapon=shot.uid
	var left:Dictionary=enemy("zombie",center+Vector2(110,-15));left.id="left"
	var right:Dictionary=enemy("zombie",center+Vector2(110,15));right.id="right"
	game.zombies=[left,right];game._attack()
	check(left.health<500 and right.health<500,"shotgun fan can hit two adjacent targets")
	check(left.pos.distance_to(center+Vector2(110,-15))<=18,"multiple pellets cause one grouped knockback")
func test_tactics():
	reset_player(center+Vector2(80,0))
	var z:Dictionary=enemy("gunner",center);z.loadout=[gun_entry("m4a1")];z.cooldown=3
	game.zombies=[z];game._update_enemies(0.2)
	check(z.pos.distance_to(game.player_pos)>80,"close gunner creates distance")
	check(absf(z.pos.y-center.y)>1,"close gunner also sidesteps")
	reset_player(center+Vector2(300,0));z=enemy("elite",center);z.loadout=[gun_entry("m4a1")];z.cooldown=3
	game.zombies=[z];game._update_enemies(0.2)
	check(absf(z.pos.y-center.y)>4,"midrange elite strafes instead of idle standing")
	z.pos=center;z.cooldown=0;z.windup=0;game._update_enemies(0.01)
	check(z.windup>0 and z.windup<=0.30,"elite reacts with visible short aim")
	var initial:float=z.windup
	game._update_enemies(initial+0.01)
	check(not game.projectiles.is_empty(),"reaction finishes with real projectile")
	z.windup=0;z.search_time=0.1;z.last_seen_pos=center+Vector2(90,0);z.cooldown=1
	game.player_pos=center+Vector2(800,0);game._update_enemies(0.2)
	check(z.search_time==0 and z.last_seen_pos==center+Vector2(90,0),"pursuit expires without tracking unseen distant player")
	reset_player(center);z=enemy("elite",center+Vector2(180,0));z.loadout=[gun_entry("akm")];z.last_seen_pos=center+Vector2(-900,600)
	game.raid_tier="black";game.zombies=[z];game._update_enemies(0.01);game._update_enemies(0.17)
	check(game.projectiles.size()==1,"newly spotted stationary player produces one aimed shot")
	game._tick_projectiles(0.3)
	check(game.state.health<100,"first sight ignores stale spawn velocity and compensates shooter sidestep")
	game.raid_tier="normal"
func test_boss():
	reset_player(center+Vector2(300,0))
	var boss:Dictionary=enemy("boss",center+Vector2(120,0));boss.health=51;boss.shield=17;boss.shield_max=50;boss.shield_regen=12
	game.zombies=[boss];game.projectiles=[{"source_id":boss.id,"pos":center,"life":1}]
	game._update_enemies(0.1)
	check(boss.leashing and boss.boss_action=="return","leaving territory triggers return")
	check(boss.health==51 and boss.shield==17,"returning boss does not heal or regenerate shields")
	check(game.projectiles.is_empty(),"return cancels its outstanding projectile attacks")
	var kills:int=game.kills;game._hit_enemy(boss,100000)
	check(boss.health==51 and game.kills==kills and not boss.loot_dropped,"returning boss cannot be killed for rewards")
	game.player_pos=center+Vector2(1400,0)
	for step in range(50):game._update_enemies(0.1)
	check(not boss.leashing and boss.pos.distance_to(center)<1,"boss returns even outside active player radius")
	check(boss.health==boss.max_health and boss.shield==boss.shield_max and boss.alert==0,"only arrival restores full health and shield and clears aggro")
	reset_player(center+Vector2(100,0));boss=enemy("boss",center);game.zombies=[boss]
	game._update_enemies(0.01)
	check(boss.boss_action=="slam" and boss.phase>=0.8,"larger slam starts with visible windup")
	game._update_enemies(0.2);check(game.state.health==100,"slam does not hurt before windup ends")
	game.player_pos=center+Vector2(190,0);game._update_enemies(1)
	check(game.state.health==100,"leaving 158-radius slam avoids damage")
	reset_player(center+Vector2(130,0));boss=enemy("boss",center);game.zombies=[boss]
	game._update_enemies(0.01);game._update_enemies(1)
	check(game.state.health<100,"expanded slam reaches former 108-radius safe edge")
	reset_player(center+Vector2(250,0));boss=enemy("boss",center);game.zombies=[boss]
	game._update_enemies(0.01);check(boss.boss_action=="fan","midrange boss prepares ranged fan")
	game._update_enemies(1.1)
	check(game.projectiles.size()==5,"raid boss launches five dodgeable shards")
	check(game.projectiles[0].velocity.angle()<game.projectiles[-1].velocity.angle(),"fan uses distinct trajectories")
	game.player_pos=center+Vector2(240,150)
	for step in range(20):game.hurt_timer=0;game._tick_projectiles(0.05)
	check(game.state.health==100,"side movement can avoid aimed fan")
	reset_player(center+Vector2(220,0));boss=enemy("boss",center);boss.attack_counter=1;game.zombies=[boss]
	game._update_enemies(0.01);check(boss.boss_action=="charge" and boss.phase>=1,"charge telegraphs a locked lane")
	game._update_enemies(1.2);game.player_pos=center+Vector2(220,100)
	game._update_enemies(0.3)
	check(boss.pos.distance_to(center)>90 and game.state.health==100,"charge moves physically and can be sidestepped")
func test_loot():
	for tier in ["normal","confidential","black"]:
		var rng:=RandomNumberGenerator.new();rng.seed=8
		var items:Array=RaidCatalog.enemy_loadout("boss","dam",tier,rng)
		var found:bool=false
		for entry in items:
			if GameCatalog.items()[entry.id].kind=="plugin" and entry.rarity=={"normal":3,"confidential":4,"black":5}[tier]:
				found=true
				check(entry.get("plugin_affixes",[]).size()==1 and entry.get("chip_roll_version",0)==1,tier+" boss chip has one usable bonus")
				var affix:Dictionary=entry.plugin_affixes[0]
				var definition:Dictionary=GameCatalog.affixes()[affix.id]
				var scale:float=0.45+entry.rarity*0.15
				check(affix.id in GameCatalog.plugin_affix_pool(entry) and affix.value>=float(definition.min)*scale-0.001 and affix.value<=float(definition.max)*scale+0.001,tier+" chip bonus uses matching pool and quality-scaled limits")
				check(GameCatalog.plugin_stats(entry)!=GameCatalog.items()[entry.id].mods,tier+" boss chip directly improves actual stats")
		check(found,tier+" boss contains appropriate high quality chip")
	reset_player(center+Vector2(80,0));game.in_raid=true;game.game_mode="extraction";game.raid_tier="normal"
	var boss:Dictionary=enemy("boss",center);boss.health=1;boss.loadout=[];game.zombies=[boss]
	var count:int=game.world.objects.size();game._hit_enemy(boss,10000)
	check(game.world.objects.size()==count+1,"old boss lacking loadout still creates one chip reward bag")
	var bag:Dictionary=game.world.objects.back()
	check(bag.contents.size()==1 and bag.contents[0].rarity==3 and bag.contents[0].get("plugin_affixes",[]).size()==1,"legacy boss receives exactly one purple chip with functional bonus")
	game._raid_enemy_loot(boss);game._hit_enemy(boss,10000)
	check(game.world.objects.size()==count+1,"death settlement cannot duplicate boss bag")
	game.game_mode="classic";game.in_raid=false;game.drops.clear()
	boss=enemy("boss",center);boss.health=1;game._hit_enemy(boss,10000)
	var chips:int=0
	for drop in game.drops:
		if GameCatalog.items()[drop.id].kind=="plugin":
			chips+=1;check(drop.rarity==4,"island boss chip is gold")
			check(drop.get("saved_item",{}).get("plugin_affixes",[]).size()==1,"classic physical drop preserves gold chip bonus")
	check(chips==1,"island boss adds one chip alongside unchanged story rewards")
func test_save():
	game.game_mode="extraction";game.in_raid=true;game.raid_tier="normal"
	game._switch_raid_world("dam",true)
	var target:Dictionary={}
	for z in game.zombies:
		if z.kind=="boss":target=z;break
	check(not target.is_empty(),"actual dam boss exists")
	target.health=37;target.shield=5;target.leashing=true;target.boss_action="return";target.pos+=Vector2(30,0)
	var home:Vector2=target.home
	game.save_game(false);game.load_game();game.set_process(false);game.hud.close_panels()
	for z in game.zombies:
		if z.kind=="boss":target=z;break
	check(target.home==home and target.leashing and target.boss_action=="return","boss home and returning state survive actual save load")
	check(target.health==37 and target.shield==5,"loading mid-return does not refill health or shield")
	await process_frame
