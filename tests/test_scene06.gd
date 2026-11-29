extends SceneTree
var game
var test_dir:String
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("SCENE06 FAIL: "+label)
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func open_point()->Vector2:
	for y in range(-220,221,20):
		for x in range(-220,221,20):
			var pos:Vector2=game.world.spawn_position+Vector2(x,y)
			if game.world.is_walkable(pos,12) and game.world.is_walkable(pos+Vector2(180,0),12) and game._line_clear(pos,pos+Vector2(200,0)):return pos
	return game.world.spawn_position
func run():
	test_dir="/tmp/homeward-scene06-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.hud.close_panels()
	game.start_mode("extraction",false);game.expedition.credits=1000000000
	var offer_id:String=""
	for id in game.expedition.shop_offers():
		if game.expedition.shop_offers()[id].item_id=="akm":offer_id=id
	check(offer_id!="","all-model shop includes AKM before any workbench")
	game.buy_base_item(offer_id)
	var gun:Dictionary=game.expedition.warehouse.back()
	var uid:String=gun.uid
	check(gun.id=="akm" and gun.rarity==0 and gun.upgrade==0,"actual purchase creates white +0 equipment")
	game.retrieve_base_item(uid);game.equip_weapon_slot(uid,"weapon");game.build_base_station("weapon_bench")
	for level in range(1,51):
		game.enhance_item(uid)
		var current:Dictionary=game.state.get_item(uid)
		check(current.upgrade==level and current.rarity==mini(5,int(level/5)),"main-level upgrade persists quality +%d"%level)
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game._mode_path("extraction")))
	check(int(saved.version)==9,"new progression saves top-level v9")
	var final:Dictionary=game.state.get_item(uid).duplicate(true)
	game.load_game()
	check(same(game.state.get_item(uid),final),"+50 red weapon keeps exact five affixes and identity after save/load")
	var credits:int=game.expedition.credits
	game.state.get_item(uid).upgrade=100;GameCatalog.normalize_enhancement(game.state.get_item(uid))
	game.enhance_item(uid)
	check(game.state.get_item(uid).upgrade==100 and game.expedition.credits==credits,"upgrade at cap cannot charge or exceed +100")
	game.deploy_raid("harbor","black")
	var enemy:Dictionary=game.zombies.filter(func(z):return z.kind=="elite")[0]
	check(enemy.max_health>=800 and enemy.shield_max>0,"hardest elite has boosted health and its actual armor shield")
	check(enemy.loadout.all(func(item):return not GameCatalog.enhancement_eligible(item) or (item.upgrade<=25 and item.rarity==GameCatalog.quality_for_level(item.upgrade))),"harbor elite's independently rolled gun and armor follow the +25 field cap")
	var field:Dictionary={}
	for crate in game.world.objects:
		if crate.type!="crate":continue
		game._ensure_container_contents(crate)
		for item in crate.contents:
			if GameCatalog.enhancement_eligible(item):
				check(int(item.upgrade)<=25 and int(item.rarity)==mini(5,int(item.upgrade)/5),"container preserves explicit field upgrade and quality")
				if field.is_empty():field=item
	check(not field.is_empty(),"field containers expose upgrade metadata")
	game.player_pos=open_point();enemy.pos=game.player_pos+Vector2(180,0);enemy.home=enemy.pos
	enemy.alert=8;enemy.cooldown=0;enemy.stun=0;enemy.windup=0
	game.zombies=[enemy];game.projectiles.clear()
	var firearm:Dictionary=game._enemy_gun(enemy)
	# A fixed assault rifle tests the fast aimed projectile, independent of sniper/shotgun spawn selection.
	firearm.id="akm";firearm.ammo=30;firearm.ammo_rarity=5;firearm.attachments={};firearm.plugins=[]
	var ammo:int=firearm.ammo
	game._update_enemies(0.01)
	check(enemy.windup>0 and enemy.windup<=0.16,"hardest gunman acquires aim faster than old 0.6 seconds")
	game._update_enemies(0.17)
	check(game.projectiles.size()==1 and game.projectiles[0].velocity.length()>900 and firearm.ammo==ammo and game._enemy_combat_ammo(enemy)==int(game._enemy_weapon_stats(enemy).magazine)-1,"fast aimed shot consumes virtual magazine, preserves loot rounds and uses faster projectile")
	var before:float=game.state.health+game.state.shield
	game._tick_projectiles(0.3)
	check(game.projectiles.is_empty() and game.state.health+game.state.shield<before,"fast projectile sweeps into player rather than skipping collision")
	game.state.health=100;game.state.shield=0;game.hurt_timer=0
	game.zombies.clear();game.projectiles.clear()
	for i in range(10):game.projectiles.append({"pos":game.player_pos+Vector2(140,0),"velocity":Vector2(-1400,0),"life":2.0,"radius":4.0,"damage":1.0,"ammo_rarity":0,"kind":"bullet","hit_slot":"vest"})
	var expected:float=10.0*float(game._combat_settings().damage)*(1-game.state.armor_for_slot("vest",0))
	game._tick_projectiles(0.2)
	check(game.projectiles.is_empty() and is_equal_approx(game.state.health,100-expected),"ten real simultaneous projectiles all deal damage")
	# A shielded opponent's own equipment bonuses are active and persisted.
	enemy.health=enemy.max_health;enemy.pos=game.player_pos+Vector2(120,0);enemy.shield=30;enemy.stun=0;enemy.cooldown=10
	game.zombies=[enemy]
	var hp:float=enemy.health
	game._hit_enemy(enemy,10,5,"vest")
	check(enemy.health==hp and enemy.shield<30,"enemy's armor-generated shield absorbs actual incoming fire")
	var remaining:float=enemy.shield
	game._update_enemies(0.1)
	check(enemy.shield==remaining,"recently hit enemy cannot regenerate through the 2.2-second shield delay")
	game._update_enemies(2.3)
	check(enemy.shield>remaining,"enemy's defensive shield regeneration resumes after the damage delay")
	enemy.shield=17;game.state.health=100;game.save_game(false);game.load_game()
	check(is_equal_approx(game.zombies[0].shield,17),"enemy shield charge is saved without refilling on load")
	test_v5_migration(uid)
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	print("SCENE06_RESULT: %d checks, %d failures"%[checks,failures])
	await create_timer(0.15).timeout
	quit(1 if failures else 0)
func test_v5_migration(uid:String):
	# Exact 0.5-style fixture: original red +20 with five old affixes.
	game.save_game(false)
	var path:String=game.save_path
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	data.version=5
	for item in data.state.inventory:
		if item.uid==uid:
			item.erase("progression_version");item.erase("legacy_affix_slots")
			item.upgrade=20;item.rarity=5;item.affixes=[]
			for id in ["power","tempo","reach","loader","silent"]:item.affixes.append({"id":id,"value":GameCatalog.affixes()[id].min})
	data.expedition.warehouse.append({"uid":"legacy_armor","id":"helmet","qty":1,"rarity":3,"upgrade":2,"affixes":[]})
	var bag={"id":"legacy_bag06","dynamic_loot":true,"name":"旧行动装备包","pos":[game.player_pos.x,game.player_pos.y],"contents":[{"uid":"legacy_box_gun","id":"m4a1","qty":1,"rarity":4,"upgrade":0,"affixes":[]}]}
	data.zones[game.world.zone_id].objects.append(bag)
	var raw:String=JSON.stringify(data)
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(raw);f.close()
	check(game.load_game(),"v5 save migrates into current world")
	var gun:Dictionary=game.state.get_item(uid)
	check(gun.upgrade==25 and gun.rarity==5 and gun.affixes.size()==5,"old red gun and all five old affixes survive upgrade-to-quality migration")
	check(game.expedition.warehouse.back().upgrade==15 and game.expedition.warehouse.back().rarity==3,"old warehouse purple armor becomes +15 without losing its quality")
	var migrated:Dictionary=game.world.get_object("legacy_bag06").contents[0]
	check(migrated.upgrade==20 and migrated.rarity==4,"uncollected old corpse-bag equipment migrates before it is looted")
	check(FileAccess.get_file_as_string(path+".pre06.bak")==raw,"pre06 backup preserves the exact old save bytes")
	var snapshot:Dictionary=game.state.serialize()
	game.load_game()
	check(same(game.state.serialize(),snapshot),"reloading migrated v6 cannot reroll old affixes or advance levels")
