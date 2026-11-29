extends SceneTree

const SAVE_DIR = "/tmp/homeward_raid05_test"
var game
var checks = 0
var failures = 0
var finished = false
var originals:Dictionary={}

func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("RAID05 FAIL: "+label)

func run():
	var watchdog=Timer.new();watchdog.wait_time=120;watchdog.one_shot=true
	root.add_child(watchdog);watchdog.timeout.connect(func():check(false,"test completed before timeout");finish());watchdog.start()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	for mode in ["classic","extraction"]:
		for suffix in [".json",".json.tmp",".json.pre04.bak",".json.pre03.bak",".json.pre05.bak",".json.pre06.bak",".json.coin_settings.json"]:
			var path=SAVE_DIR+"/"+mode+suffix
			originals[path]={"exists":FileAccess.file_exists(path),"bytes":FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()}
	game=load("res://main.tscn").instantiate();game.save_directory_override=SAVE_DIR;game.save_path=SAVE_DIR+"/classic.json"
	root.add_child(game);game.set_process(false)
	_test_menu_editor()
	game.hud.close_panels()
	game.start_mode("extraction",false)
	game.expedition.credits=2000000
	_test_shopping()
	_test_nine_deployments()
	_test_physical_and_collection()
	_test_gunner_and_hazards()
	_test_enemy_bag_persistence()
	_test_hunger_and_armor()
	_test_failure_and_timeout()
	_test_migration()
	watchdog.stop();watchdog.queue_free()
	finish()

func _test_shopping():
	var offers:Dictionary=game.expedition.shop_offers()
	var offer_id=""
	for id in offers:
		if str(offers[id].item_id)=="ammo_9mm" and str(offers[id].get("station","")) in ["","stash","radio"]:offer_id=id;break
	check(offer_id!="","free base shop offers usable ammunition before facilities are built")
	if offer_id=="":return
	var before:int=game.expedition.credits
	game.buy_base_item(offer_id,2)
	check(game.expedition.credits==before-int(offers[offer_id].price)*2,"base shop charges its displayed total in gold")
	var saved=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	check(saved.expedition.credits==game.expedition.credits,"base purchase persists immediately")
	var ammo:Dictionary={}
	for item in game.expedition.warehouse:
		if item.id=="ammo_9mm":ammo=item;break
	check(not ammo.is_empty(),"purchased ammo is a usable warehouse item")
	if not ammo.is_empty():
		var uid:String=ammo.uid
		game.retrieve_base_item(uid)
		check(not game.state.get_item(uid).is_empty(),"purchased supplies can be equipped for deployment through warehouse retrieval")
	var overflow:Dictionary=game.state._entry("dam_badge",1,0)
	overflow.grid_x=-2;overflow.grid_y=-2;game.state.inventory.append(overflow)
	before=game.expedition.credits
	var number:int=game.raid_number
	game.deploy_raid("dam","black")
	check(not game.in_raid and game.raid_number==number and game.expedition.credits==before,"legacy recovery tray must be packed or stored before a new deployment")
	game.state.inventory.erase(overflow)

func _test_nine_deployments():
	game.expedition.credits=3000000
	for map_id in ["dam","lab","harbor"]:
		for tier in ["normal","confidential","black"]:
			var before:int=game.expedition.credits
			var fee:int=RaidCatalog.entry_fee(map_id,tier)
			game.deploy_raid(map_id,tier)
			check(game.in_raid and game.world.zone_id==map_id and game.raid_tier==tier,"deploy "+map_id+" / "+tier)
			check(game.expedition.credits==before-fee,"entry fee is paid exactly once for "+map_id+" / "+tier)
			check(game.world.is_walkable(game.player_pos,12) and game.world.is_walkable(game.extraction_point,12),"spawn and extraction traversable for "+map_id+" / "+tier)
			check(game.zombies.any(func(z):return z.kind in ["gunner","elite"]),"map includes armed enemies "+map_id+" / "+tier)
			var crates:Array=game.world.objects.filter(func(o):return o.type=="crate")
			check(crates.any(func(o):return o.loot_kind=="ammo") and crates.any(func(o):return o.loot_kind=="gear") and crates.any(func(o):return o.loot_kind=="medical"),"each map has correctly themed ammo, gear and medicine containers")
			var permitted:bool=true
			for crate in crates:
				for item in crate.items:
					if game.state.catalog[item[0]].kind in ["food","material","quest"]:permitted=false
			check(permitted,"no survival food or materials are rolled on extraction map "+map_id+" / "+tier)
			var profile:Dictionary=game._combat_settings().duplicate()
			game.set_difficulty({"health":0.5,"damage":0.5,"density":0.5})
			check(game._combat_settings()==profile,"raid tier cannot be weakened with classic sliders")
			if tier!="normal":
				game.player_pos=game.extraction_point;game._interact()
				check(not game.extracting,"high tier requires relay before extraction")
				var relay:Dictionary=game._object_by_type("raid_relay")
				game.player_pos=game._safe_point(relay.pos+Vector2(0,36));game._interact()
				check(game.raid_relay_active,"relay is actually activatable for "+map_id)
			game.player_pos=game.extraction_point;game._interact();game._tick_raid(5.1)
			check(game.world.zone_id=="base" and game.raid_report.success,"successful real extraction for "+map_id+" / "+tier)
			game.hud.close_panels()

func _test_physical_and_collection():
	game.deploy_raid("dam","confidential")
	var bank:int=game.expedition.credits
	var cid:String=RaidCatalog.maps().dam.red_ids[0]
	var result:Dictionary=game._collect_world_loot({"id":cid,"qty":1,"rarity":5})
	check(result.ok and not result.converted and game.expedition.pending_coins==0,"red valuable becomes a real physical item without creating raid coins")
	check(game.state.count_item(cid)==1 and game.expedition.credits==bank and not game.expedition.collection_log.has(cid),"taking loot spends cells without changing account or unlocking collection early")
	var collectible:Dictionary=_entry(cid)
	var loot_uid:String=collectible.uid
	check(GameCatalog.item_value(collectible)==200000,"one-cell red collectible resale is 200000")
	var count:int=game.state.inventory.size()
	game.sell_selected_items([loot_uid]);game.store_base_item(loot_uid)
	check(game.state.inventory.size()==count and game.expedition.credits==bank,"raid does not permit sale or remote storage")
	var dropped_id:String="dam_deep_compass"
	check(game._collect_world_loot({"id":dropped_id,"qty":1,"rarity":5}).ok,"second red fixture fits")
	game.drop_inventory_item(_entry(dropped_id).uid)
	check(game.state.count_item(dropped_id)==0,"player can discard lower-priority loot")
	var crate:Dictionary=game.world.objects.filter(func(o):return o.type=="crate" and o.loot_kind=="secure")[0]
	var rolled:Array=crate.items.duplicate(true)
	var crate_id:String=crate.id
	game.save_game(false)
	game.raid_tier="normal"
	game.load_game()
	check(game.raid_tier=="confidential" and game.expedition.credits==bank and game.state.count_item(cid)==1,"midraid reload restores physical loot and bank balance")
	check(_equal(game.world.get_object(crate_id).items,rolled),"unopened rare rolls do not change after loading")
	game.raid_relay_active=true
	game.player_pos=game.extraction_point;game._interact();game._tick_raid(5.1)
	check(game.expedition.credits==bank and game.expedition.pending_coins==0 and game.raid_report.carried_value>0,"extraction reports carried estimate without crediting or selling anything")
	check(game.expedition.collection_log.has(cid) and cid in game.raid_report.new_collections,"success unlocks only the collectible carried out")
	check(not game.expedition.collection_log.has(dropped_id),"discarded collectible does not unlock")
	check(not game.state.get_item(loot_uid).is_empty(),"extracted red collectible remains available to keep or sell")
	var collection_count:int=game.expedition.collection_log[cid].count
	game._finish_extraction()
	check(game.expedition.credits==bank and game.expedition.collection_log[cid].count==collection_count,"duplicate settlement gives neither money nor extra discoveries")
	game.sell_selected_items([loot_uid,loot_uid])
	check(game.expedition.credits==bank+200000 and game.state.get_item(loot_uid).is_empty(),"base explicit sale pays the exact price once")
	game.hud.close_panels()

func _equal(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))

func _entry(id:String)->Dictionary:
	for item in game.state.inventory:
		if item.id==id:return item
	return {}

func _open_point()->Vector2:
	for y in range(-200,250,24):
		for x in range(-200,250,24):
			var p:Vector2=game.world.spawn_position+Vector2(x,y)
			if game.world.is_walkable(p,16) and game.world.is_walkable(p+Vector2(160,0),16) and game._line_clear(p,p+Vector2(160,0)):return p
	return game.world.spawn_position

func _test_gunner_and_hazards():
	game.deploy_raid("lab","normal")
	game.player_pos=_open_point()
	var pos:Vector2=game.player_pos+Vector2(150,0)
	var enemy={"id":"fixture_gunner","pos":pos,"home":pos,"kind":"gunner","health":85.0,"max_health":85.0,"facing":Vector2.LEFT,"cooldown":0.0,"alert":8.0,"stun":0.0,"phase":0.0,"windup":0.0,"shot_dir":Vector2.ZERO,"path":[],"repath":0.0,"wander":0.0}
	enemy.loadout=RaidCatalog.enemy_loadout("gunner","lab","normal",RandomNumberGenerator.new())
	enemy.loot_dropped=false
	game.zombies=[enemy];game.projectiles.clear()
	game._update_enemies(0.05)
	check(enemy.windup>0 and game.projectiles.is_empty(),"gunner visibly aims before firing")
	game._update_enemies(0.86)
	check(game.projectiles.size()==1 and game.projectiles[0].kind=="bullet","gunner releases a real moving bullet")
	game.hurt_timer=0;game.state.health=100
	game._tick_projectiles(0.4)
	check(game.state.health<100 and game.projectiles.is_empty(),"unobstructed gunner bullet hits player once")
	game.world.structures=[{"pos":game.player_pos+Vector2(48,0),"type":"wall","health":100,"rotation":0}]
	game.projectiles=[{"pos":game.player_pos+Vector2(130,0),"velocity":Vector2(-480,0),"life":2.0,"radius":4.0,"damage":9.0,"kind":"bullet","color":Color.YELLOW}]
	game.hurt_timer=0;var health:float=game.state.health
	game._tick_projectiles(0.4)
	check(game.state.health==health and game.projectiles.is_empty(),"gunfire cannot pass through walls even on a long frame")
	game.world.structures.clear()
	check(not game.world.raid_hazards.is_empty(),"research map contains its distinct pollution mechanic")
	if not game.world.raid_hazards.is_empty():
		game.player_pos=game.world.raid_hazards[0].pos;game.hurt_timer=0;game.hazard_timer=0;health=game.state.health
		game._tick_raid(0.1)
		check(game.state.health<health,"standing in visible pollution causes damage")
	game.return_after_death();game.hud.close_panels()

func _test_failure_and_timeout():
	game.expedition.credits=1000000
	game.deploy_raid("harbor","black")
	var bank:int=game.expedition.credits
	var cid:String=RaidCatalog.maps().harbor.red_ids[0]
	game._collect_world_loot({"id":cid,"qty":1,"rarity":5})
	var risk:int=game.state.carried_value()
	var warehouse:Array=game.expedition.warehouse.duplicate(true)
	game.raid_elapsed=RaidCatalog.tiers().black.time_limit-0.1
	game._tick_raid(0.2)
	check(game.world.zone_id=="base" and not game.raid_report.success and game.raid_report.reason=="行动超时","time limit triggers a failed return to base")
	check(game.expedition.credits==bank and game.raid_report.lost==risk and game.expedition.pending_coins==0,"timeout loses carried value and refunds no entry fee")
	check(not game.expedition.collection_log.has(cid) and game.expedition.pending_collections.is_empty(),"failed raid cannot unlock a rare collection")
	check(game.expedition.warehouse==warehouse and game.state.inventory.size()==2,"timeout preserves warehouse but loses carried loadout and issues recovery kit")
	game.hud.close_panels()
	game.expedition.credits=0;var number:int=game.raid_number
	game.deploy_raid("dam","black")
	check(not game.in_raid and game.raid_number==number,"insufficient gold does not partially deploy or clear state")
	game.deploy_raid("dam","normal")
	check(game.in_raid,"free ordinary tier remains playable after bankruptcy")
	game._collect_world_loot({"id":"dam_badge","qty":1,"rarity":0})
	game.state.health=0
	game._tick_game(0.01)
	check(not game.in_raid and game.world.zone_id=="base" and game.raid_report.lost>0,"actual lethal gameplay frame settles losses immediately")
	var recovered:int=game.expedition.credits
	game.load_game()
	check(not game.in_raid and game.world.zone_id=="base" and game.expedition.credits==recovered,"F9 after death restores the settled loss rather than the old raid")
	game.hud.close_panels()

func _test_menu_editor():
	# Exercise the exact shortcut before a session exists.
	game.hud.toggle_panel("intro") if game.hud.panel_name!="intro" else null
	var key=InputEventKey.new();key.physical_keycode=KEY_0;key.pressed=true;key.shift_pressed=true
	game._unhandled_input(key)
	check(game.hud.panel_name=="coin_editor" and not game.session_started,"Shift+0 opens the gold editor before choosing a mode")
	var before:Dictionary=game.state.serialize().duplicate(true)
	game.apply_coin_edit(765432)
	check(game._read_starting_coins()==765432 and game.state.serialize()==before,"pre-profile editor stores starting gold without recreating survivor")
	game.apply_coin_edit(-1)
	check(game._read_starting_coins()==765432,"negative coin input is rejected")
	game.start_mode("extraction",false)
	check(game.expedition.credits==765432,"new profile uses edited starting gold")
	game.state.level=8;game.save_game(false)
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game._mode_path("extraction")))
	game.start_mode("classic",false)
	game.show_mode_menu();game._unhandled_input(key)
	var classic:String=FileAccess.get_file_as_string(game._mode_path("classic"))
	check(game.hud.panel_name=="coin_editor","Shift+0 also works from a live classic mode's main menu")
	game.apply_coin_edit(1234567)
	var updated:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game._mode_path("extraction")))
	check(updated.expedition.credits==1234567 and updated.state==old.state and updated.zones==old.zones,"editing inactive extraction preserves its gear, level and world")
	check(FileAccess.get_file_as_string(game._mode_path("classic"))==classic and game.game_mode=="classic","editing extraction coins does not touch active classic save")
	game.start_mode("extraction",true)
	check(game.state.level==8 and game.expedition.credits==1234567,"edited inactive profile continues correctly")

func _test_enemy_bag_persistence():
	game.deploy_raid("dam","normal")
	var enemy:Dictionary=game.zombies.filter(func(z):return z.kind=="gunner")[0]
	var gun:Dictionary=game._enemy_gun(enemy)
	check(not gun.is_empty() and enemy.loadout.size()>=10,"armed enemy spawns with a full physical loadout")
	gun.upgrade=0;gun.progression_version=1;GameCatalog.normalize_enhancement(gun)
	var base_damage:float=game._enemy_weapon_stats(enemy).damage
	gun.upgrade=19;GameCatalog.normalize_enhancement(gun)
	check(float(game._enemy_weapon_stats(enemy).damage)>base_damage,"enemy gun enhancement affects the actual bullet damage")
	gun.ammo=0
	enemy.combat_magazines={"0":0}
	for item in enemy.loadout:
		if item.id==game.state.catalog[gun.id].ammo_type:item.qty=100
	var reserve:int=0
	for item in enemy.loadout:
		if item.id==game.state.catalog[gun.id].ammo_type:reserve+=int(item.qty)
	check(game._enemy_reload(enemy) and game._enemy_combat_ammo(enemy)==int(game._enemy_weapon_stats(enemy).magazine) and gun.ammo==0,"enemy reloads a full virtual magazine while its physical gun stays unchanged")
	var remaining:int=0
	for item in enemy.loadout:
		if item.id==game.state.catalog[gun.id].ammo_type:remaining+=int(item.qty)
	check(remaining==reserve,"unlimited enemy combat supply never changes physical reserve loot")
	gun.ammo=maxi(0,int(gun.ammo)-3)
	var expected:Array=enemy.loadout.filter(func(item):return int(item.qty)>0).duplicate(true)
	for item in expected:
		if item.has("plugins"):
			check(item.plugins.is_empty(),"ordinary enemy never carries installed chips")
			item.plugin_rarities={};item.plugin_instances=[]
	game._hit_enemy(enemy,99999,5,"vest")
	var bag_id:String="raid_bag_%d_%s"%[game.world_seed,enemy.id]
	var bag:Dictionary=game.world.get_object(bag_id)
	check(not bag.is_empty() and _equal(bag.contents,expected),"dead armed enemy drops the same gun, gear, remaining ammo, medicines and valuables")
	check(game.drops.is_empty(),"armed enemy creates a searchable bag rather than one loose generic drop")
	var kinds:Array=bag.contents.map(func(item):return game.state.catalog[item.id].kind)
	check("gun" in kinds and "equipment" in kinds and "ammo" in kinds and "medicine" in kinds,"one enemy bag contains all meaningful loot categories")
	var bags:int=game.world.objects.filter(func(o):return o.get("dynamic_loot",false)).size()
	game._hit_enemy(enemy,99999);game._raid_enemy_loot(enemy)
	check(game.world.objects.filter(func(o):return o.get("dynamic_loot",false)).size()==bags,"repeated damage and death callbacks cannot duplicate enemy bags")
	game.active_container=bag_id
	game.player_pos=bag.pos # Approach the corpse before using its loot interface.
	# Pick a one-cell item so this also validates partial bag searches.
	var index:int=0
	for i in range(bag.contents.size()):
		if game.state.catalog[bag.contents[i].id].kind=="medicine":index=i;break
	game.take_loot_item(index)
	check(bag.contents.size()<expected.size() and not bag.contents.is_empty(),"one item can be taken while the rest of an enemy bag remains")
	var remainder:Array=bag.contents.duplicate(true)
	var living:Dictionary=game.zombies.filter(func(z):return z.health>0 and z.kind in ["gunner","elite"])[0]
	game._enemy_gun(living).ammo=1
	var live_loadout:Array=living.loadout.duplicate(true)
	var living_id:String=living.id
	game.save_game(false);game.load_game()
	check(_equal(game.world.get_object(bag_id).contents,remainder),"partially searched corpse bag survives save and load without rerolling")
	var restored:Dictionary=game.zombies.filter(func(z):return z.id==living_id)[0]
	check(_equal(restored.loadout,live_loadout),"living enemy magazine and gear survive save and load")
	game.raid_relay_active=true;game._finish_extraction();game.hud.close_panels()

func _test_hunger_and_armor():
	game.state.hunger=0;game.state.thirst=0;game.state.health=100
	game.state.tick(0,false,false)
	var speed:float=game.state.move_speed()
	game.state.hunger=100;game.state.thirst=100
	check(is_equal_approx(speed,game.state.move_speed()),"extraction speed does not depend on old hunger or thirst values")
	game.state.hunger=0;game.state.thirst=0
	game.save_game(false);game.load_game()
	check(is_equal_approx(speed,game.state.move_speed()),"resuming extraction immediately disables hunger penalties even in base")
	game.state.tick(30,false,false)
	check(game.state.health==100 and game.state.hunger==0 and game.state.thirst==0,"extraction has no hunger/thirst damage or consumption")
	for item in game.state.inventory.duplicate():
		if item.uid not in game.state.equipped.values():game.state.drop_item(item.uid)
	check(game.state.add_item("helmet",1,5),"red helmet fixture fits")
	game.state.use_item(_entry("helmet").uid)
	game.hurt_timer=0;game.state.health=100;game._hurt_player(20,0,"helmet")
	var low_damage:float=100-game.state.health
	game.hurt_timer=0;game.state.health=100;game._hurt_player(20,5,"helmet")
	check(100-game.state.health>low_damage,"high-tier ammunition penetrates the actually worn red helmet")
	game.hurt_timer=0;game.state.health=100;game._hurt_player(20,0,"legs")
	check(100-game.state.health>low_damage,"helmet does not protect an uncovered leg hit")

func _test_migration():
	game.deploy_raid("dam","normal")
	game.state.add_item("glock17",1,2)
	var gun_uid:String=_entry("glock17").uid
	game.expedition.warehouse.append(game.state._entry("helmet",1,3))
	game.expedition.pending_coins=123456
	game.save_game(false)
	var path:String=game.save_path
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	data.version=4;data.expedition.economy_version=2
	for entry in data.state.inventory+data.expedition.warehouse:
		entry.erase("progression_version")
	var gold_before:int=game.expedition.credits
	var raw:String=JSON.stringify(data)
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(raw);file.close()
	if FileAccess.file_exists(path+".pre05.bak"):DirAccess.remove_absolute(path+".pre05.bak")
	game.load_game()
	check(game.expedition.credits==gold_before and game.expedition.pending_coins==0,"migration never turns old pending raid earnings into banked gold")
	check(game.state.get_item(gun_uid).rarity==3,"old purple gun preserves purple quality after green insertion")
	check(game.expedition.warehouse.back().rarity==4,"old gold warehouse gear preserves gold quality")
	var voucher:Dictionary=_entry("legacy_manifest")
	check(not voucher.is_empty() and GameCatalog.item_value(voucher)==123456,"old unbanked earnings become a physical voucher of identical value")
	check(FileAccess.get_file_as_string(path+".pre05.bak")==raw,"migration keeps an exact original backup")
	var inventory:Array=game.state.inventory.duplicate(true)
	game.load_game()
	check(_equal(game.state.inventory,inventory) and game.expedition.credits==gold_before,"loading migrated v6 again cannot convert twice or advance rarity")
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(int(saved.version)==9 and int(saved.expedition.economy_version)==4,"migration writes the current versions atomically")

func finish():
	if finished:return
	finished=true
	for path in originals:
		if originals[path].exists:
			var f=FileAccess.open(path,FileAccess.WRITE)
			if f:f.store_buffer(originals[path].bytes);f.close()
		elif FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	if is_instance_valid(game):
		for voice in game.audio.voices:voice.stop();voice.stream=null
		game.audio.sounds.clear();game.queue_free()
	print("RAID05_RESULT: %d checks, %d failures"%[checks,failures])
	await create_timer(0.25).timeout
	quit(0 if failures==0 else 1)
