extends "res://tests/test_ui_32.gd"

func run()->void:
	test_dir="/tmp/homeward-ui32-container-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	game.start_profile(1,false,"双向容器验证");game.expedition.credits=10000000;game.buy_loadout("blue_3");await frame()
	if visual:root.size=Vector2i(1280,800)
	var gun:Dictionary=game.state.get_equipped("weapon").duplicate(true);var uid:String=str(gun.uid)
	game.world.objects.append({"id":"equipment_drop_box","type":"crate","name":"敌方装备箱","pos":game.player_pos,"contents":[],"looted":false})
	game.active_container="equipment_drop_box";game.hud.close_panels();game.hud.toggle_panel("loot");await frame()
	var card:Control=game.hud.equipment_targets.weapon
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
	if visual:root.warp_mouse(card.get_global_rect().get_center());await process_frame
	card.gui_input.emit(press)
	if visual:root.warp_mouse(card.get_global_rect().get_center()+Vector2(15,0));await process_frame
	else:card.set_meta("held_origin",root.get_mouse_position()-Vector2(15,0))
	card.gui_input.emit(InputEventMouseMotion.new())
	check(game.hud.inventory_grid.dragging,"equipped card starts real drag")
	check(game.hud.inventory_grid.pending_uid==uid,"equipped drag references exact instance")
	var external:ExternalItemGrid=game.hud.external_grid;var cell:=Vector2i(2,3)
	var target:Vector2=external.global_position+Vector2(cell)*external.cell_size+Vector2(6,InventoryGrid.HEADER_HEIGHT+6)
	if visual:
		root.warp_mouse(target);await process_frame
		var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;game.hud.inventory_grid._input(release)
	else:game.hud.try_external_item_drop(uid,target,false);game.hud.inventory_grid.cancel_drag()
	await frame();check(game.state.get_equipped("weapon").is_empty(),"successful container drag clears equipped slot")
	var records:Array=game.external_items("loot");check(records.size()==1 and str(records[0].item.uid)==uid,"container owns same equipped instance")
	if not records.is_empty():
		check(records[0].cell==cell and records[0].item.ammo==gun.ammo and records[0].item.upgrade==gun.upgrade,"equipped metadata and target cell persist")
		check(click("LocateBestValue"),"persistent container offers value locator");await frame()
		check(game.hud.selected_external_key==str(records[0].key) and game.external_items("loot")[0].cell==cell,"value locator selects without moving physical cell")
		await capture("equipped_to_container")
		await click_external(game.hud.external_grid,str(records[0].key),true)
		check(game.hud.external_grid.dragging,"container gun can immediately drag out")
		game.hud.external_grid._finish_external_drag(game.hud.equipment_targets.weapon.get_global_rect().get_center());await frame()
		check(str(game.state.get_equipped("weapon").get("uid",""))==uid,"external gun drops directly back into empty equipment slot")
		check(game.external_items("loot").is_empty(),"equipment roundtrip leaves container empty")
	var ammo:Dictionary={}
	for item in game.state.inventory:
		if game.state.catalog[item.id].kind=="ammo":ammo=item.duplicate(true);break
	check(not ammo.is_empty(),"original ammunition fixture exists")
	if not ammo.is_empty():
		game.hud._select_grid_item(str(ammo.uid));await frame();check(click("DepositContainer_"+str(ammo.uid)),"original ammo explicit deposit action");await frame()
		records=game.external_items("loot");check(records.size()==1 and records[0].item.uid==ammo.uid and records[0].item.qty==ammo.qty,"whole ammunition retains UID and quantity in box")
		if not records.is_empty():
			await click_external(game.hud.external_grid,str(records[0].key),true)
			var own:InventoryGrid=game.hud.inventory_grid
			game.hud.external_grid._finish_external_drag(own.global_position+own._cell_position(Vector2i(0,0))+Vector2(5,5));await frame()
			var returned:Dictionary=game.state.get_item(str(ammo.uid));check(not returned.is_empty() and returned.qty==ammo.qty,"whole ammunition returns without merging away UID")
	var ui=game.hud.base_ui
	for zone in RaidCatalog.maps():
		ui.deploy_zone=zone
		for tier in RaidCatalog.available_tiers(zone):
			ui.selected_tiers[zone]=tier;game.open_base_panel("deploy");await frame()
			var profile:Dictionary=RaidCatalog.map_loot_profile(zone,tier)
			check(node("MapLootOdds")!=null and ("%.2f%%"%(float(profile.red_chance)*100)) in node("MapLootOdds").text and ("%.5f%%"%(float(profile.secure_top)*100)) in node("MapLootOdds").text,"actual map probabilities "+zone+"/"+tier)
		if zone=="dam":await capture("map_actual_odds")
	print("UI32_CONTAINER_",("FAIL" if failed else "OK")," ",checks," ",JSON.stringify({"checks":checks,"failed":failed,"screenshots":screenshot_paths,"save_isolation":test_dir}))
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failed else 0)
