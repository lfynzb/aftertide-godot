extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("FLOW10 FAIL: "+label)
	records.append({"label":label,"ok":ok})
func same(a,b)->bool:return JSON.stringify(a)==JSON.stringify(b)
func tick_tutorial():game.tutorial._process(0.6)
func item_id(id:String)->Dictionary:
	for item in game.state.inventory:
		if str(item.id)==id:return item
	return {}
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-flow10-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	check(game.tutorial.should_offer(),"fresh profile offers tutorial")
	game.start_mode("extraction",false);game.hud.close_panels()
	game.expedition.credits=100000000
	game.save_game(false)
	check(not game.tutorial.should_offer(),"existing save uses optional tutorial entry")
	# Preserve deliberately moved layout even when auto organize is enabled.
	var carried:Dictionary=game.state.inventory.filter(func(i):return i.uid not in game.state.equipped.values())[0]
	game.state.move_item(carried.uid,Vector2i(6,4),false)
	var initial_state:Dictionary=game.state.serialize()
	var initial_exp:Dictionary=game.expedition.serialize()
	var initial_file:String=FileAccess.get_file_as_string(game.save_path)
	var initial_position:Vector2=game.player_pos
	var initial_difficulty:Dictionary=game.difficulty.duplicate(true)
	game.start_tutorial()
	check(game.tutorial_active() and game.world.zone_id=="training","tutorial enters a separate safe map")
	check(game.zombies.is_empty() and game.expedition.credits==15000000,"training has separate budget sufficient to try all presets and no hostile enemies")
	game.save_game(false)
	check(FileAccess.get_file_as_string(game.save_path)==initial_file,"manual save during tutorial cannot overwrite formal save")
	check(not game.load_game(),"formal reload blocked during training")
	game.player_pos+=Vector2(100,0);tick_tutorial();check(game.tutorial.step==1,"walking completes movement task")
	game.hud.toggle_panel("inventory");tick_tutorial();check(game.tutorial.step==2,"opening bag completes inventory task")
	game.equip_weapon_slot(game.tutorial.gun_uid,"weapon");tick_tutorial();check(game.tutorial.step==3,"actual equip completes weapon task")
	game.hud.close_panels();game.state.reload_weapon(game.tutorial.gun_uid);tick_tutorial();check(game.tutorial.step==4,"actual reload unlocks target practice")
	check(game.zombies.size()==1 and game.zombies[0].id==game.tutorial.target_uid,"target is spawned only for shooting lesson")
	game._hit_enemy(game.zombies[0],10,0);tick_tutorial();check(game.tutorial.step==5 and game.zombies.is_empty(),"target hit completes lesson and removes dummy")
	var spare:Dictionary=item_id("glock17")
	check(game.rotate_inventory_item(str(spare.uid)),"training item can be manually rotated")
	tick_tutorial();check(game.tutorial.step==6,"rotation advances sorting lesson")
	var before_zoom:float=game.effective_camera_zoom()
	game.install_mod(game.tutorial.gun_uid,str(item_id("scope_4x").uid));tick_tutorial()
	check(game.tutorial.step==7,"real optic installation advances lesson")
	check(game.effective_camera_zoom()<before_zoom,"scope really expands visible camera area")
	game.tutorial.action();check(game.hud.base_ui.workshop_page=="facilities","facility task opens correct workshop subpage")
	game.build_base_station("weapon_bench");tick_tutorial();check(game.tutorial.step==8,"building workbench completes facility lesson")
	game.enhance_item(game.tutorial.gun_uid);tick_tutorial();check(game.tutorial.step==9,"paid +4 to +5 upgrade completes progression lesson")
	game.install_mod(game.tutorial.gun_uid,str(item_id("plugin_overclock").uid));tick_tutorial();check(game.tutorial.step==10,"real chip installation completes chip lesson")
	game.use_inventory_item(str(item_id("medkit").uid));tick_tutorial();check(game.tutorial.step==11,"using medicine completes healing lesson")
	game.tutorial.action();game._interact()
	var rows:Array=game.external_items("loot")
	check(rows.size()==1 and rows[0].item.id=="dam_tide_atlas","training supply holds a valid collectible")
	if not rows.is_empty():game.receive_external_item("loot",str(rows[0].key))
	tick_tutorial();check(game.tutorial.step==12,"physical pickup completes loot lesson")
	game.hud.close_panels();game.player_pos=Vector2(1350,890);game._interact()
	check(game.tutorial.extracting,"training exit starts a real extraction countdown")
	game.tutorial._process(5.1);check(game.tutorial.step==13 and game.hud.panel_name=="settlement","five seconds in zone opens grid settlement")
	game.sell_selected_items([game.tutorial.sale_uid]);tick_tutorial();check(game.tutorial.step==14,"selling the actual collectible completes sale lesson")
	game.open_base_panel("warehouse");tick_tutorial();check(game.tutorial.step==15,"warehouse task recognizes category warehouse")
	var preview_money:int=game.expedition.credits
	game.deploy_raid("harbor","black");tick_tutorial();check(game.tutorial.step==16 and not game.in_raid and game.expedition.credits==preview_money,"training deploy previews without charge or formal raid")
	game.difficulty.health=2.5
	game.tutorial.finish(true)
	check(not game.tutorial_active() and game.world.zone_id=="base","completion returns to original base")
	check(same(game.state.serialize(),initial_state),"full training restores exact equipment, manual grid, ammo, skills and UID counter")
	check(same(game.expedition.serialize(),initial_exp),"training purchases, upgrades and sale money never leak into formal economy")
	check(game.player_pos==initial_position and same(game.difficulty,initial_difficulty),"training restores position and difficulty")
	check(FileAccess.get_file_as_string(game.save_path)==initial_file,"full tutorial leaves formal save bytes unchanged")
	var pref=JSON.parse_string(FileAccess.get_file_as_string(game.tutorial.preference_path()))
	check(pref.status=="completed","completion persists tutorial preference")
	game.start_tutorial();game.skip_tutorial()
	check(same(game.state.serialize(),initial_state) and same(game.expedition.serialize(),initial_exp),"skip all also restores formal state")
	pref=JSON.parse_string(FileAccess.get_file_as_string(game.tutorial.preference_path()))
	check(pref.status=="skipped","skip preference persists")
	# Purchase wrappers and all nine gate fees use one model.
	var quote:Dictionary=game.loadout_quote("blue_3")
	var credits:int=game.expedition.credits
	game.buy_loadout("blue_3")
	check(game.expedition.credits==credits-int(quote.credits),"preset wrapper charges quoted price exactly")
	for slot in game.state.equipped:
		check(not game.state.get_equipped(slot).is_empty() and int(game.state.get_equipped(slot).upgrade)==10,"third-tier preset equips +10 "+slot)
	game.load_game();check(game.state.get_equipped("weapon").upgrade==10,"preset transaction saved immediately")
	var prior_uid:String=str(game.state.equipped.secondary)
	game.buy_slot_item("awm","secondary")
	check(game.state.get_equipped("secondary").id=="awm" and game.state.get_equipped("secondary").upgrade==0,"quick slot shop equips white AWM")
	check(game.expedition.warehouse.any(func(i):return i.uid==prior_uid),"quick slot purchase safely warehouses old gun")
	for zone in ["dam","lab","harbor"]:
		for tier in ["normal","confidential","black"]:
			game.in_raid=false;game._switch_raid_world("base",false)
			credits=game.expedition.credits
			game.deploy_raid(zone,tier)
			check(game.in_raid and game.world.zone_id==zone,"deploy "+zone+"/"+tier)
			check(game.expedition.credits==credits-RaidCatalog.entry_fee(zone,tier),"correct single map-tier fee "+zone+"/"+tier)
			var after_fee:int=game.expedition.credits
			game.deploy_raid(zone,tier);check(game.expedition.credits==after_fee,"cannot double-charge from field "+zone+"/"+tier)
			check(game.zombies.filter(func(z):return z.kind=="boss").size()==["dam","lab","harbor"].find(zone)+1,"boss count "+zone+"/"+tier)
	# Saved loot and boss identity survive reload; no second rainbow roll.
	var boss:Dictionary=game.zombies.filter(func(z):return z.kind=="boss")[0]
	boss.health=73;boss.loadout.append({"id":"rainbow_packet_648","qty":1,"rarity":6,"uid":"forced_boss_rainbow10"})
	var boss_id:String=boss.id;var variant:String=boss.boss_variant
	game.save_game(false);game.load_game()
	boss=game.zombies.filter(func(z):return z.id==boss_id)[0]
	check(boss.health==73 and boss.boss_variant==variant,"boss health and identity persist")
	check(boss.loadout.filter(func(i):return i.id=="legacy_manifest").size()==1,"saved retired boss loot migrates without reroll")
	var old_zone:Dictionary=game._snapshot_zone()
	old_zone.enemies=[old_zone.enemies.filter(func(z):return z.id==boss_id)[0]]
	old_zone.enemies[0].id="enemy_40";old_zone.enemies[0].erase("boss_variant")
	game._restore_zone(old_zone)
	check(game.zombies.size()==1 and game.zombies[0].kind=="boss" and game.zombies[0].health==73,"legacy ongoing raid is not overwritten by expanded spawn indices")
	check(game.zombies[0].loadout.filter(func(i):return i.id=="legacy_manifest").size()==1,"legacy restore preserves rare contents exactly")
	game.player_pos=game.zombies[0].home;game.zombies[0].health=0;game._raid_enemy_loot(game.zombies[0])
	var bag:Dictionary=game.world.objects.filter(func(o):return o.get("dynamic_loot",false))[0]
	game.active_container=str(bag.id);game.player_pos=bag.pos
	rows=game.external_items("loot")
	var rainbow:Dictionary=rows.filter(func(row):return row.item.id=="legacy_manifest")[0]
	check(game.receive_external_item("loot",rainbow.key),"rainbow physical pickup succeeds")
	var found:Dictionary=item_id("legacy_manifest")
	check(GameCatalog.quality_tier(found)==6 and GameCatalog.item_value(found)==64800000,"retired certificate retains exact color and value after pickup")
	check(not game.expedition.collection_log.has("legacy_manifest"),"rainbow pickup alone does not unlock codex")
	game.raid_relay_active=true;game.player_pos=game.extraction_point;game.extracting=true;game._tick_raid(5.1)
	check(not game.expedition.collection_log.has("legacy_manifest") and not game.expedition.collection_log.has("rainbow_packet_648"),"retired certificate never unlocks removed codex after extraction")
	credits=game.expedition.credits
	game.sell_selected_items([found.uid])
	check(game.expedition.credits==credits+64800000 and item_id("legacy_manifest").is_empty(),"grid sale credits exact rainbow value once")
	game.sell_selected_items([found.uid]);check(game.expedition.credits==credits+64800000,"stale sale cannot duplicate money")
	var report:Dictionary={"checks":checks,"failures":failures,"cases":records,"isolated_save_directory":game.save_directory_override}
	var file=FileAccess.open("/private/tmp/systems11-flow10-report.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"  "));file.close()
	print("FLOW10_CHECKS=%d FAILURES=%d"%[checks,failures])
	quit(1 if failures else 0)
