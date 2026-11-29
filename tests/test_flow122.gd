extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1;records.append({"label":label,"ok":ok})
	if not ok:failures+=1;push_error("FLOW122 FAIL: "+label)
func plain(value):return JSON.parse_string(JSON.stringify(value))
func write_json(path:String,value):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(value));file.close()
func capture(label:String):
	if DisplayServer.get_name()=="headless":return
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	game.hud.refresh(1);await create_timer(0.25).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/homeward122-packaged-"+label+".png")
func unpause():game.hud.close_panels();game.paused=false;game.focus_paused=false
func discover_count(id:String)->int:return int(game.expedition.collection_discoveries.get(id,{}).get("count",0))
func carried_count(id:String)->int:return int(game.expedition.collection_log.get(id,{}).get("count",0))
func find_foe(id:String)->Dictionary:
	for enemy in game.zombies:
		if enemy.id==id:return enemy
	return {}
func run():
	await verify_update122()
	check(str(ProjectSettings.get_setting("application/config/version",""))=="1.2.2","runtime contains the current patch version")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-flow122-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	game.start_mode("extraction",false);game.expedition.credits=1800000000
	for station in game.expedition.station_defs():game.expedition.stations[station]=true
	game.buy_loadout("gold_5");game.buy_slot_item("cargo_pack","backpack");game.buy_slot_item("siege_rig","rig")
	game.state.skills={"health":5,"stamina":5,"speed":4,"recovery":3};game.state.skill_points=19;game.state.level=31;game.state.xp=73;game.rest_at_base()
	game.state.add_item("plugin_damage",1,6)
	var chip_uid:String=game.state.inventory.filter(func(item):return item.id=="plugin_damage")[0].uid
	game.set_chip_locks(chip_uid,[0,2]);game.expedition.reroll_chip(game.state,chip_uid,[0,2])
	game.expedition.collection_log.stellar_heart={"count":3,"first_raid":1,"tier":"black"}
	game.select_operator("weichong");game.save_game(false)
	var old:Dictionary=plain(JSON.parse_string(FileAccess.get_file_as_string(game.save_path)))
	old.version=8;old.game_version="1.2.0";old.expedition.erase("collection_discoveries")
	write_json(game.save_path,old);var original:String=FileAccess.get_file_as_string(game.save_path)
	var inventory_before=plain(game.state.inventory);var storage_before=plain(game.expedition.warehouse)
	check(game.load_game(),"1.2 version-eight save loads")
	check(FileAccess.get_file_as_string(game.save_path+".pre121.bak")==original,"1.2 save backed up byte for byte")
	check(plain(game.state.inventory)==inventory_before and plain(game.expedition.warehouse)==storage_before,"UIDs attachments chips locks quantity and warehouse preserved")
	check(game.state.skills=={"health":5,"stamina":5,"speed":4,"recovery":3} and game.state.level==31 and game.state.xp==73 and game.state.skill_points==19,"old growth levels XP points retained without granting free levels")
	check(carried_count("stellar_heart")==3 and discover_count("stellar_heart")==0,"old brought-out totals retained; unknown discoveries not invented")
	check(game.operators.selected_id=="weichong" and game.state.health==150,"old operator and current health retained")
	for _i in range(15):game.upgrade_skill("health")
	check(game.state.skills.health==20 and game.state.max_health()==300 and game.state.health==300 and game.state.skill_points==4,"health advances from five to twenty with one point per level")
	game.upgrade_skill("health");check(game.state.skills.health==20 and game.state.skill_points==4,"level twenty cannot overspend")
	game.upgrade_skill("stamina");check(game.state.skills.stamina==5 and game.state.skill_points==4,"stamina remains capped at five")
	game.state.health=260;game.state.add_item("medkit");game._quick_use("medical");check(game.state.health==300,"healing can reach 300")
	game.save_game(false);game.load_game();check(game.state.max_health()==300 and game.state.skills.health==20,"new health above old cap survives reload")
	game.hud.toggle_panel("skills");await capture("growth");game.hud.close_panels()
	var tutorial_state=plain(game.state.serialize());var tutorial_bank=plain(game.expedition.serialize())
	game.start_tutorial();game.skip_tutorial()
	check(plain(game.state.serialize())==tutorial_state and plain(game.expedition.serialize())==tutorial_bank,"tutorial restores extended growth and discovery counters")
	# Independent locks, transactions and ten real sequential attempts survive a reload.
	var chip:Dictionary=game.state.get_item(chip_uid);var credits:int=game.expedition.credits
	game.set_chip_locks(chip_uid,[0,1,2]);check(game.expedition.credits==credits,"changing chip locks remains free")
	var retained:Array=chip.plugin_affixes.slice(0,3).duplicate(true)
	var quote:Dictionary=game.expedition.chip_reroll_cost_preview(game.state,chip_uid,[0,1,2])
	game.reroll_chip(chip_uid,[0,1,2])
	check(game.expedition.credits==credits-int(quote.credits) and game.state.get_item(chip_uid).plugin_affixes.slice(0,3)==retained,"reroll charges one complete quote and keeps locked values")
	game.save_game(false);game.load_game()
	check(game.state.get_item(chip_uid).plugin_locks==[0,1,2] and game.state.get_item(chip_uid).plugin_affixes.slice(0,3)==retained,"washed chip and locks persist")
	var weapon:Dictionary=game.state.get_equipped("weapon");var uid:String=weapon.uid
	weapon.upgrade=80;GameCatalog.normalize_enhancement(weapon)
	game.expedition.credits=1800000000;game.save_game(false);game.load_game()
	var shadow_state=State.new();shadow_state.deserialize(game.state.serialize(),"extraction")
	var shadow_bank=Economy.new();shadow_bank.deserialize(game.expedition.serialize())
	for _i in range(10):shadow_bank.upgrade_item(shadow_state,uid,false)
	var result:Dictionary=game.enhance_item_batch(uid,false)
	check(result.attempts==10 and plain(game.state.serialize())==plain(shadow_state.serialize()),"ten attempt action exactly equals ten individual current-level upgrades")
	check(game.expedition.credits==shadow_bank.credits and game.expedition._roll_counter==shadow_bank._roll_counter,"ten attempts charge current quotes and consume same RNG sequence")
	check(result.credits_spent==1800000000-game.expedition.credits,"batch summary reports exact total charge")
	game.expedition.credits=0;var no_money_state=plain(game.state.serialize());var no_money_bank=plain(game.expedition.serialize())
	result=game.enhance_item_batch(uid,false)
	check(result.attempts==0 and plain(game.state.serialize())==no_money_state and plain(game.expedition.serialize())==no_money_bank,"zero balance ten attempt action changes no items or counters")
	game.hud.base_ui.workshop_uid=uid;game.hud.base_ui.workshop_page="equipment";game.open_base_panel("workshop");game.hud.refresh(1)
	var ten:Button=game.hud.modal.find_child("EnhanceMode10",true,false)
	check(is_instance_valid(ten) and not ten.disabled,"zero balance allows choosing ten attempts")
	if is_instance_valid(ten):ten.pressed.emit();game.hud.refresh(1)
	var batch_button:Button=game.hud.modal.find_child("EnhanceBatch",true,false)
	check(is_instance_valid(batch_button) and batch_button.disabled,"execution alone disabled when funds are insufficient")
	var single:Button=game.hud.modal.find_child("EnhanceMode1",true,false)
	check(is_instance_valid(single) and not single.disabled,"zero balance allows switching back to single")
	if is_instance_valid(single):single.pressed.emit();game.hud.refresh(1)
	check(is_instance_valid(game.hud.modal.find_child("EnhanceSelected",true,false)),"single execution control returns without needing coins")
	await capture("zero_balance_modes");game.hud.close_panels()
	game.expedition.credits=1800000000
	# Existing wounded/dead bosses migrate once. Physical and virtual ammunition remain separate.
	game.select_operator("medic");game.deploy_raid("dam","normal");unpause()
	var boss:Dictionary=game.zombies.filter(func(enemy):return enemy.kind=="boss")[0]
	var boss_id:String=boss.id;var expected_max:float=boss.max_health
	boss.health=boss.max_health*0.4
	var gunner:Dictionary=game.zombies.filter(func(enemy):return not game._enemy_gun(enemy).is_empty() and enemy.kind!="boss")[0]
	var gunner_id:String=gunner.id;game._enemy_gun(gunner).ammo=0;gunner.combat_magazines={"0":2}
	game.save_game(false);old=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));old.version=8;old.game_version="1.2.0"
	for enemy in old.zones.dam.enemies:
		if enemy.kind=="boss":enemy.erase("boss_health_schema");enemy.health=float(enemy.health)/1.25;enemy.max_health=float(enemy.max_health)/1.25
	write_json(game.save_path,old);check(game.load_game(),"ongoing old raid inherits enemies")
	boss=find_foe(boss_id)
	check(is_equal_approx(boss.max_health,expected_max) and is_equal_approx(boss.health/float(boss.max_health),0.4),"boss gets 25 percent maximum increase without healing its damage fraction")
	check(game._enemy_combat_ammo(find_foe(gunner_id))==2 and game._enemy_gun(find_foe(gunner_id)).ammo==0,"virtual magazine reload persists independently of physical zero-ammo loot")
	game.load_game();boss=find_foe(boss_id)
	check(is_equal_approx(boss.max_health,expected_max) and is_equal_approx(boss.health/float(boss.max_health),0.4),"reloading cannot compound boss health migration")
	boss.health=0;boss.loot_dropped=true;game.save_game(false);game.load_game()
	check(find_foe(boss_id).health==0 and find_foe(boss_id).loot_dropped,"dead boss stays dead with original drop marker")
	game.zombies.clear();unpause();check(game.use_operator_skill() and game.player_is_concealed(),"doctor smoke still works after old raid migration")
	game.operators.reveal_by_shot();check(not game.player_is_concealed(),"doctor shooting reveals")
	game.operators.tick(2.6);check(game.player_is_concealed(),"doctor can conceal again during active smoke")
	var saved_skill=plain(game.operators.serialize());game.save_game(false);game.load_game();unpause()
	check(plain(game.operators.serialize())==saved_skill and game.player_is_concealed(),"smoke and cooldown persist exactly")
	game.zombies.clear()
	# Discover only visible red/rainbow items, once; lost discoveries do not unlock trophies.
	var near:Vector2=game.player_pos
	var contents:Array=[{"id":"stellar_heart","qty":1,"rarity":5},{"id":"hell_cinder_sun","qty":1,"rarity":6}]
	var bag:Dictionary=game.world.add_loot_bag("flow122_treasure",near,contents,"测试收藏箱")
	check(discover_count("stellar_heart")==0 and discover_count("hell_cinder_sun")==0,"generating unseen rare loot does not count")
	game._loot(bag)
	check(discover_count("stellar_heart")==1 and discover_count("hell_cinder_sun")==1,"opening actual red and rainbow loot records discovery")
	check(carried_count("hell_cinder_sun")==0 and carried_count("stellar_heart")==3,"discovery alone does not unlock collection or add carry totals")
	game.external_items("loot");game.nearby_items();game._loot(bag)
	check(discover_count("stellar_heart")==1 and discover_count("hell_cinder_sun")==1,"repeated lists and reopened box do not duplicate discoveries")
	game.save_game(false);game.load_game();game.zombies.clear();unpause();game._loot(game._find_object("flow122_treasure"))
	check(discover_count("stellar_heart")==1 and discover_count("hell_cinder_sun")==1,"discovery source markers survive reload")
	game.take_all_loot();check(game.state.count_item("hell_cinder_sun")==1,"rainbow collectible is physical bag loot")
	var relic:Dictionary=game.state.inventory.filter(func(item):return item.id=="hell_cinder_sun")[0]
	game.drop_inventory_item(relic.uid);game.nearby_items();game.take_nearby_drop(game.drops.size()-1)
	check(discover_count("hell_cinder_sun")==1 and game.state.count_item("hell_cinder_sun")==1,"drop and pickup cannot farm discovery counts")
	unpause();game.hazard_timer=100;game.player_pos=game.extraction_points[0].pos;game._update_interaction();game._interact();game._tick_raid(5.1)
	check(not game.in_raid and carried_count("hell_cinder_sun")==1 and carried_count("stellar_heart")==4,"successful extraction increments old and new collection totals")
	game._finish_extraction();check(carried_count("hell_cinder_sun")==1,"repeated settlement does not duplicate collection")
	game.deploy_raid("dam","normal");unpause();game.zombies.clear();game.nearby_items()
	var fresh:Dictionary=game.world.add_loot_bag("flow122_lost",game.player_pos,[{"id":"hell_last_ember","qty":1,"rarity":6}],"未带出藏品")
	game._loot(fresh);game.take_all_loot();game.return_after_death("发现后阵亡")
	check(discover_count("hell_last_ember")==1 and carried_count("hell_last_ember")==0,"death retains discovery but does not unlock lost collectible")
	check(carried_count("hell_cinder_sun")==1 and discover_count("hell_cinder_sun")==1,"taking an old collection to another raid never increments it")
	check(game.state.health==300 and game.state.max_health()==300,"death recovery reaches new maximum")
	game.save_game(false);game.load_game();check(discover_count("hell_last_ember")==1 and carried_count("hell_cinder_sun")==1,"discovery and collected ledgers persist separately")
	game.open_base_panel("collection");game.hud.base_ui._set_collection_quality(6);await capture("rainbow_collection")
	write_json("/tmp/flow122-results.json",{"version":"1.2.2","checks":checks,"failures":failures,"renderer":DisplayServer.get_name(),"records":records})
	print("FLOW122 ",checks," checks, ",failures," failures");await dispose_game();quit(1 if failures else 0)

func verify_update122():
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-new122-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	await process_frame;await process_frame
	check(game.hud.panel_name=="intro" and not game.tutorial_active() and not game.session_started,"fresh launch stays on the main menu without automatic tutorial")
	check(game.hud.modal.find_children("*","TextureRect",true,false).any(func(node):return node.texture!=null and "menu_keyart_122" in node.texture.resource_path),"game main menu uses the illustrated harbor backdrop")
	await capture("main_menu")
	var initial_state=plain(game.state.serialize());var initial_bank=plain(game.expedition.serialize())
	game.open_training_menu();check(game.hud.panel_name=="training_menu" and not game.tutorial_active(),"training is a separate destination before beginning the course")
	await capture("training_center")
	var start:Button=game.hud.modal.find_child("StartTraining",true,false)
	check(is_instance_valid(start),"training overview exposes a real start action")
	if is_instance_valid(start):start.pressed.emit()
	check(game.tutorial_active() and game.world.zone_id=="training","training start opens disposable physical training island")
	await capture("training_field")
	game.skip_tutorial()
	check(game.hud.panel_name=="training_menu" and not game.tutorial_active() and not game.session_started,"skip all returns to training center without starting a real session")
	check(plain(game.state.serialize())==initial_state and plain(game.expedition.serialize())==initial_bank,"main-menu training restores all inventory and progression exactly")
	game.close_training_menu();check(game.hud.panel_name=="intro","training back button returns to its main-menu origin")
	game.open_training_menu();game.focus_paused=false
	var escape=InputEventKey.new();escape.physical_keycode=KEY_ESCAPE;escape.pressed=true;game._unhandled_input(escape)
	check(game.hud.panel_name=="intro","Escape leaves training overview even before a game has started")
	game.start_mode("extraction",false);game.expedition.credits=1234567
	game.open_base_panel("warehouse");game.open_training_menu();game.start_tutorial();game.tutorial.finish(true)
	check(game.hud.panel_name=="training_menu" and game.expedition.credits==1234567,"completing a course restores existing account and returns to center")
	game.close_training_menu();check(game.hud.panel_name=="base" and game.hud.base_ui.tab=="warehouse","training remembers the base page it was entered from")
	check(str(JSON.parse_string(FileAccess.get_file_as_string(game.tutorial.preference_path())).status)=="completed","completed tutorial preference persists separately")
	game.save_game(false)
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));old.version=9;old.game_version="1.2.1"
	old.expedition.collection_log={"red_packet_88":{"count":7},"rainbow_packet_648":{"count":2},"hell_cinder_sun":{"count":3,"first_raid":4,"tier":"black"}}
	old.expedition.collection_discoveries={"red_packet_88":{"count":9},"rainbow_packet_648":{"count":5},"hell_cinder_sun":{"count":6,"first_raid":3,"tier":"no_return"}}
	old.expedition.warehouse.append({"id":"red_packet_88","uid":"retired88","qty":2,"rarity":5,"favorite":true})
	old.expedition.warehouse.append({"id":"rainbow_packet_648","uid":"retired648","qty":1,"rarity":6})
	write_json(game.save_path,old);var original:String=FileAccess.get_file_as_string(game.save_path)
	DirAccess.make_dir_recursive_absolute(game.save_path+".pre122.bak.tmp")
	check(not game.load_game() and FileAccess.get_file_as_string(game.save_path)==original and not FileAccess.file_exists(game.save_path+".pre122.bak"),"failed backup cannot publish a partial bak or overwrite the old save")
	DirAccess.remove_absolute(game.save_path+".pre122.bak.tmp")
	check(game.load_game(),"1.2.1 version-nine save migrates to current UI release")
	check(FileAccess.get_file_as_string(game.save_path+".pre122.bak")==original,"1.2.1 original bytes are backed up before mutation")
	check(int(JSON.parse_string(FileAccess.get_file_as_string(game.save_path)).version)==10,"migrated save writes version ten")
	check(game.expedition.credits==1234567,"retired packet migration never automatically sells or changes account balance")
	check(game.expedition.collection_log.size()==1 and game.expedition.collection_discoveries.size()==1 and carried_count("hell_cinder_sun")==3 and discover_count("hell_cinder_sun")==6,"obsolete packet statistics removed while legitimate rainbow counts survive")
	var vouchers:Array=game.expedition.warehouse.filter(func(item):return str(item.id)=="legacy_manifest")
	check(vouchers.size()==2 and vouchers[0].uid=="retired88" and vouchers[0].qty==2 and vouchers[0].favorite and int(vouchers[0].legacy_value)==8800000 and int(vouchers[1].legacy_value)==64800000,"legacy inventory remains sellable value vouchers preserving UID quantity and favorite")
	check(not GameCatalog.collectible_defs().has("red_packet_88") and not GameCatalog.collectible_defs().has("rainbow_packet_648") and not GameCatalog.collectible_defs().has("legacy_manifest"),"catalog cannot contain either retired packet or migration voucher")
	var ui=game.hud.base_ui;ui.collection_filter="dam";ui.collection_quality=0;ui.collection_page=999;ui.navigate("collection")
	check(ui.collection_filter=="all" and ui.collection_quality==-2 and ui.collection_page==0,"re-entering collection clears stale map quality and page filters")
	var ids:Array=ui._collection_matches();var rainbow_ids:Array=[]
	for id in GameCatalog.collectible_defs():
		var data:Dictionary=GameCatalog.collectible_defs()[id]
		if int(data.rarity)==6:rainbow_ids.append(id);check(str(data.zone) in ["hell","heaven"],"rainbow collectible has exclusive hell/heaven origin: "+id)
	check(rainbow_ids.size()==4 and ids.slice(0,4).all(func(id):return id in rainbow_ids),"all four rainbow collectibles feature on the default first page")
	await capture("collection_first_page")
	var roll=RandomNumberGenerator.new();roll.seed=122
	var impossible:bool=true
	for map_id in ["dam","lab","harbor","island","city","hometown","training","dungeon"]:
		for tier in ["normal","confidential","black","despair","no_return"]:
			for source in ["secure","boss","house","enemy"]:
				for _index in range(40):
					if not game.RaidData.rainbow_collection_loot(map_id,tier,source,roll).is_empty():impossible=false
	check(impossible,"rainbow drop API rejects every other map at every difficulty and source")
	game.save_game(false);check(game.load_game() and carried_count("hell_cinder_sun")==3 and discover_count("hell_cinder_sun")==6,"second reload keeps rainbow ledger and migration stable")
	await dispose_game()

func dispose_game():
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame
