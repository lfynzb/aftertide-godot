extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("TUTORIAL30 FAIL: "+label)
	records.append({"label":label,"ok":ok})
func same(a,b)->bool:return JSON.stringify(a)==JSON.stringify(b)
func tick_tutorial():game.tutorial._process(0.6)
func item_id(id:String)->Dictionary:
	for item in game.state.inventory:
		if str(item.id)==id:return item
	return {}
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-tutorial30-%d"%OS.get_process_id()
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
	game.use_inventory_item(str(item_id("medkit").uid));game.medicine_action.tick(5.0);tick_tutorial();check(game.tutorial.step==11,"using medicine completes healing lesson")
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
	game.medicine_action.uid=str(initial_state.inventory[0].uid);game.medicine_action.remaining=.1;game.medicine_action.duration=.5
	game.tutorial.finish(true);game.medicine_action.tick(1.0)
	check(not game.medicine_progress().active,"unfinished training medicine cleared before formal restore")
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
	var report={"checks":checks,"failures":failures,"records":records}
	var out=FileAccess.open("/tmp/tutorial30-results.json",FileAccess.WRITE);out.store_string(JSON.stringify(report));out.close()
	print("TUTORIAL30 ",checks," checks, ",failures," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failures else 0)
