extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("TUTORIAL33 FAIL: "+label)
	records.append({"label":label,"ok":ok})
func same(a,b)->bool:return JSON.stringify(a)==JSON.stringify(b)
func frames():
	for i in 5:
		game.hud.refresh(.25)
		await process_frame
func click_button(button:Control)->void:
	var point:=button.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=point;move.global_position=point
	root.push_input(move,true)
	for pressed in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=point;click.global_position=point;click.button_index=MOUSE_BUTTON_LEFT;click.pressed=pressed
		root.push_input(click,true)

func tick_tutorial():game.tutorial._process(0.6)
func item_id(id:String)->Dictionary:
	for item in game.state.inventory:
		if str(item.id)==id:return item
	return {}
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-tutorial33-%d"%OS.get_process_id()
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
	game.hud.base_ui.selected_tiers.dam="black"
	game.hud.base_ui.purchase_quantities["m4a1"]=8
	game.start_tutorial()
	check(game.tutorial_active() and game.world.zone_id=="training","tutorial enters a separate safe map")
	check(game.zombies.is_empty() and game.expedition.credits==1500000,"training has separate budget sufficient to try all presets and no hostile enemies")
	game.save_game(false)
	check(FileAccess.get_file_as_string(game.save_path)==initial_file,"manual save during tutorial cannot overwrite formal save")
	check(not game.load_game(),"formal reload blocked during training")
	check(game.world.objects.size()==3 and game.world.locations.size()==3,"training pier contains only two working loot containers and the extraction beacon")
	check(game.world.is_walkable(game.world.spawn_position) and not game.world.is_walkable(Vector2(32,50)),"concrete quay is walkable and surrounding water is blocked")
	check(game.hud.base_ui.tab=="shop","training starts inside the active task")
	game.hud.toggle_panel("journal");game.open_base_panel("racing")
	check(game.hud.panel_name=="base" and game.hud.base_ui.tab=="shop","unrelated menu and external page requests stay on the active task")
	game.buy_base_item("glock17");game.buy_base_item("m4a1",2)
	check(game.expedition.warehouse.is_empty() and game.expedition.credits==1500000,"wrong product and repeat-order quantities cannot spend training credit")
	var wrong: Button=game.hud.modal.find_child("ShopFilter_melee",true,false)
	check(wrong!=null and wrong.disabled,"other shop filters unavailable during the rifle lesson")
	await frames()
	if wrong!=null:click_button(wrong)
	check(game.hud.base_ui.shop_filter=="weapon","physical click on an unrelated category leaves training shelf intact")
	check(game.hud.modal.find_child("跳过本项",true,false)==null and not game.hud.base_ui.purchase_buttons.m4a1.disabled,"required action stays enabled")
	game.tutorial.request_exit()
	check(game.tutorial.exit_dialog.visible and game.tutorial_active(),"exiting requires confirmation")
	game.tutorial.exit_dialog.get_cancel_button().pressed.emit()
	await frames()
	check(not game.tutorial.exit_dialog.visible and game.tutorial_active(),"cancel exit keeps the current lesson")
	game.tutorial.action()
	check(game.hud.base_ui.tab=="shop" and game.hud.base_ui.active_offer=="m4a1","lesson points to required rifle on correct shelf")
	var purchase: Button=game.hud.base_ui.purchase_buttons.get("m4a1")
	check(is_instance_valid(purchase) and purchase.is_visible_in_tree(),"rifle purchase is available")
	await frames()
	if purchase!=null:click_button(purchase)
	check(game.expedition.warehouse.size()==1,"real pointer input reaches the active purchase button")
	game.buy_base_item("m4a1")
	check(game.expedition.warehouse.size()==1,"second quick click cannot buy another rifle before the next tick")
	tick_tutorial();check(game.tutorial.step==1,"actual purchase advances BUY")
	var gun_uid: String=game.tutorial.gun_uid
	game.tutorial.action()
	check(not game.receive_external_item("warehouse",gun_uid,Vector2i(-1,-1),false,"secondary"),"warehouse rejects the wrong equipment slot")
	check(not game.receive_external_item("warehouse",gun_uid),"cannot leave the training rifle loose in the bag by double clicking")
	check(game.receive_external_item("warehouse",gun_uid,Vector2i(-1,-1),false,"weapon"),"warehouse equips purchased rifle")
	tick_tutorial();check(game.tutorial.step==2,"EQUIP recognized same physical rifle")
	game._reload();check(game.reload_timer==0,"reload cannot complete the next lesson too early")
	check(not game.unequip_slot("weapon") and not game.open_nearby_loot(),"equipped rifle and nearby loot protected during movement lesson")
	game.player_pos+=Vector2(100,0);tick_tutorial();check(game.tutorial.step==3,"walking completes MOVE")
	game._reload()
	check(game.reload_timer>0,"real reload key action starts timer")
	game.state.reload_weapon(gun_uid);game.reload_timer=0
	tick_tutorial();check(game.tutorial.step==4,"RELOAD complete and target placed")
	if game.zombies.size()>0:game._hit_enemy(game.zombies[0],10,0)
	tick_tutorial();check(game.tutorial.step==5 and game.zombies.is_empty(),"TARGET complete")
	var bag_key:=InputEventKey.new()
	bag_key.keycode=KEY_TAB;bag_key.pressed=true
	root.push_input(bag_key,true)
	check(game.hud.panel_name=="loot" and game.nearby_loot_sources.size()>=2,"Tab opens two nearby bags")
	tick_tutorial()
	var first_rows:Array=game.external_items("loot")
	check(not first_rows.is_empty() and not game.receive_external_item("loot",str(first_rows[0].key)),"cannot loot before learning the bag switcher")
	game.page_nearby_loot(1);tick_tutorial()
	check(game.tutorial.step==6,"turning bag page completes NEARBY")
	var loot_index: int=game.nearby_loot_sources.find("training_supply")-game.nearby_loot_sources.find(game.active_container)
	game.page_nearby_loot(loot_index)
	var rows: Array=game.external_items("loot")
	check(rows.size()==1 and rows[0].item.id=="dam_tide_atlas","physical loot appears")
	if not rows.is_empty():game.receive_external_item("loot",str(rows[0].key))
	tick_tutorial();check(game.tutorial.step==7,"LOOT completes")
	game.tutorial.action()
	var moved:=false
	var loose: Dictionary=item_id("glock17")
	for y in game.state.backpack_grid_size().y:
		for x in game.state.backpack_grid_size().x:
			var cell:=Vector2i(x,y)
			if cell!=Vector2i(loose.grid_x,loose.grid_y) and game.state.can_place(loose.uid,cell,false):
				moved=game.move_inventory_item(loose.uid,cell,false)
				break
		if moved:break
	tick_tutorial();check(game.tutorial.step==8 and moved,"moving physical item completes ARRANGE")
	check(not game.install_chip(gun_uid,str(item_id("plugin_overclock").uid),0).ok,"cannot jump ahead to fitting the chip")
	check(not game.store_base_item(game.tutorial.sale_uid),"training trophy cannot be sent to the warehouse before settlement")
	game.install_mod(gun_uid,str(item_id("scope_4x").uid));tick_tutorial()
	check(game.tutorial.step==9,"compatible sight completes OPTIC")
	game.tutorial.action()
	check(game.hud.base_ui.tab=="workshop" and game.hud.base_ui.workshop_uid==gun_uid,"unified workshop opens requested rifle")
	for attempt in 10:
		if game.tutorial.step!=9:break
		game.enhance_item(gun_uid);tick_tutorial()
	check(game.tutorial.step==10,"stored upgrade reaches +5 and completes ENHANCE")
	game.tutorial.action()
	game.install_chip(gun_uid,str(item_id("plugin_overclock").uid),0)
	tick_tutorial();check(game.tutorial.step==11,"actual installed chip completes CHIP")
	game._quick_use("medical");game.medicine_action.tick(5);tick_tutorial()
	check(game.tutorial.step==12,"medicine action completes HEAL")
	game.hud.close_panels();game.player_pos=game.world._object_lookup["training_exit"].pos;game._interact()
	check(game.tutorial.extracting,"training exit starts extraction")
	game.tutorial._process(5.1);check(game.tutorial.step==13 and game.hud.panel_name=="settlement","EXIT opens settlement")
	game.sell_selected_items([gun_uid,game.tutorial.sale_uid])
	check(not game.state.get_item(game.tutorial.sale_uid).is_empty(),"settlement refuses sale of unrelated items")
	game.sell_selected_items([game.tutorial.sale_uid]);tick_tutorial();check(game.tutorial.step==14,"SELL detects actual item and money")
	game.tutorial.action()
	game.upgrade_skill("stamina");check(game.state.skill_points==1,"cannot consume the health lesson point on a different branch")
	game.upgrade_skill("health");tick_tutorial();check(game.tutorial.step==15,"shared health upgrade completes GROW")
	game.tutorial.action()
	await frames()
	var cards: Array=game.hud.modal.find_children("Collection_*","PanelContainer",true,false)
	check(not cards.is_empty(),"gallery contains clickable exhibits")
	if not cards.is_empty():
		var press:=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
		cards[0].gui_input.emit(press)
	tick_tutorial();check(game.tutorial.step==16,"physical exhibit opens and completes GALLERY")
	game.tutorial.action()
	await frames()
	check(game.hud.base_ui.tab=="loadout","PREPARE begins in new action loadout")
	for button_id in ["LoadoutContinue","ConfirmDestination","ConfirmOperator","ConfirmDeploymentTier","ConfirmRaidInsurance","ConfirmRaidDeployment"]:
		var button:=game.hud.modal.find_child(button_id,true,false) as Button
		check(is_instance_valid(button) and not button.disabled,"available training action "+button_id)
		if button!=null:button.pressed.emit()
		await frames()
	tick_tutorial();check(game.tutorial.step==17 and not game.in_raid,"deployment preview completes PREPARE and reaches FINISH")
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
	check(game.hud.base_ui.purchase_quantities["m4a1"]==8 and game.hud.base_ui.selected_tiers.dam=="black","formal shopping and map difficulty choices restored")
	game.start_tutorial()
	game.tutorial.request_exit()
	game.tutorial.exit_dialog.get_ok_button().pressed.emit()
	check(same(game.state.serialize(),initial_state) and same(game.expedition.serialize(),initial_exp),"skip all also restores formal state")
	pref=JSON.parse_string(FileAccess.get_file_as_string(game.tutorial.preference_path()))
	check(pref.status=="skipped","skip preference persists")
	var report={"checks":checks,"failures":failures,"records":records}
	var out=FileAccess.open("/tmp/tutorial33-results.json",FileAccess.WRITE);out.store_string(JSON.stringify(report));out.close()
	print("TUTORIAL33 ",checks," checks, ",failures," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if failures else 0)
