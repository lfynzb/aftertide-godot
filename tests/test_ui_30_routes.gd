extends "res://tests/test_ui_30.gd"
func run()->void:
	test_dir="/tmp/homeward-ui30-routes-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	click("ProfileNew_1");await frame();game.expedition.credits=1900000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame();var ui=game.hud.base_ui
	# Independent training remains a direct, explicit lobby route.
	await nav("training");check(game.hud.panel_name=="training_menu" and not game.tutorial_active(),"lobby opens independent training overview");await sizes("training")
	check(click("StartTraining"),"explicit training start");await frame();check(game.tutorial_active(),"training has started")
	await open_panel("inventory");await sizes("training_inventory");game.skip_tutorial();await frame();check(game.hud.panel_name=="training_menu","skipping returns to overview");game.close_training_menu();await frame()
	# Five maps remain separate from the operator, risk and equipment stages.
	await nav("deploy");var credits:int=game.expedition.credits
	for zone in RaidCatalog.maps():
		check(click("MapPreview_"+zone),"preview map "+zone);await frame();check(ui.deploy_zone=="" and game.expedition.credits==credits,"map preview never commits or charges "+zone);await sizes("map_"+zone)
	click("MapPreview_dam");await frame();check(press("选择此战场"),"explicit map confirmation");await frame();check(ui.tab=="operator","map advances to operator");await sizes("operator")
	check(click("Operator_weichong"),"actual operator choice");await frame();check(game.operators.selected_id=="weichong","operator choice persists")
	check(press("确认角色"),"operator advances to risk");await frame();await sizes("rules")
	check(press("确认难度"),"risk advances to loadout");await frame();await sizes("deployment_loadout")
	check(press("整备完成"),"loadout advances to final confirmation");await frame();await sizes("launch")
	check(not game.in_raid and game.expedition.credits==credits,"five planning stages leave funds untouched")
	check(press("确认出击 ·"),"actual final deployment");await frame();check(game.in_raid and game.world.zone_id=="dam" and game.hud.panel_name=="","deployment enters chosen map")
	# Real container selection and drag callbacks preserve external UID, rotation and metadata.
	var gun:Dictionary=game.state._entry("akm",1,4);gun.favorite=true
	var objects:Array=[gun,game.state._entry("helmet",1,3),game.state._entry("medkit",2,0),game.state._entry("ammo_9mm",180,2)]
	var crate:Dictionary=game.world.add_loot_bag("ui30_route_loot",game.player_pos,objects,"遗留的行动背包");game.active_container=crate.id
	await open_panel("loot");await sizes("loot")
	var key:String=source_key("akm");var grid:ExternalItemGrid=game.hud.external_grid;click_external(grid,key,true);await frame()
	check(grid.dragging,"external pointer press and motion starts dragging")
	var rotated:=InputEventKey.new();rotated.keycode=KEY_R;rotated.pressed=true;grid._input(rotated);check(grid.drag_rotated,"R rotates external dragged gun")
	var target:Vector2=game.hud.equipment_targets.weapon.get_global_rect().get_center();grid._finish_external_drag(target);await frame()
	check(game.state.get_equipped("weapon").uid==gun.uid and game.state.get_equipped("weapon").favorite and source_key("akm")=="","drag directly equips same locked gun once")
	var ammo_key:String=source_key("ammo_9mm");var ammo_entry:Dictionary=game.hud.external_grid.record_for(ammo_key).item
	var bag_grid:InventoryGrid=game.hud.inventory_grid;var cell:Vector2i=Vector2i(-1,-1)
	var candidate:Dictionary=ammo_entry.duplicate(true);candidate.qty=mini(int(candidate.qty),int(game.state.catalog.ammo_9mm.stack_max));candidate.erase("uid")
	for y in game.state.grid_size().y:
		for x in game.state.grid_size().x:
			if cell.x<0 and game.state.can_insert_entry_at(candidate,Vector2i(x,y),false):cell=Vector2i(x,y)
	check(cell.x>=0,"free exact target exists after swapped primary enters bag")
	var point:Vector2=bag_grid.global_position+bag_grid._cell_position(cell)+Vector2.ONE*8
	check(game.hud.external_drop_preview(ammo_entry,point,false),"180-round source previews one valid bounded stack")
	check(game.hud.try_external_source_drop("loot",ammo_key,point,false),"exact external ammo placement succeeds");await frame()
	var placed:Dictionary={}
	for entry in game.state.inventory:
		if entry.id=="ammo_9mm" and int(entry.grid_x)==cell.x and int(entry.grid_y)==cell.y:placed=entry;break
	check(not placed.is_empty() and int(placed.qty)<=int(game.state.catalog.ammo_9mm.stack_max),"exact placement receives one stack only")
	await open_panel("pause");await sizes("pause");check(press("游戏设置"),"pause opens settings");await frame();game.hud._close_settings();await frame();check(game.hud.panel_name=="pause","settings returns to pause")
	await open_panel("controls");await sizes("controls");await open_panel("death");await sizes("death")
	game.hud.close_panels();game._finish_extraction();await frame()
	# Free locks, true charge on execution and zero-balance mode switches still work.
	var chip:Dictionary=stored("plugin_damage",6);ui.chip_uid=str(chip.uid);ui.workshop_page="chips";await nav("workshop")
	credits=game.expedition.credits;check(click("ChipLock_0"),"chip lock choice");await frame();check(game.expedition.credits==credits and 0 in chip.plugin_locks,"lock choice is free")
	var quote:Dictionary=game.expedition.chip_reroll_cost_preview(game.state,str(chip.uid),chip.plugin_locks);var original:Dictionary=chip.plugin_affixes[0].duplicate(true)
	check(click("RerollChipAll"),"execute whole-chip wash");await frame();check(game.expedition.credits==credits-int(quote.credits) and chip.plugin_affixes[0]==original,"wash charges displayed total and preserves locked property")
	ui.workshop_page="equipment";ui.workshop_uid=str(game.state.equipped.secondary);game.hud.rebuild_current_panel();await frame();await sizes("enhancement")
	credits=game.expedition.credits;game.expedition.credits=0;game.hud.rebuild_current_panel();await frame();check(click("EnhanceMode10"),"zero-money ten mode remains selectable");await frame();check(node("EnhanceBatch").disabled,"only ten execution is disabled")
	check(click("EnhanceMode1"),"zero-money single mode remains selectable");await frame();check(node("EnhanceSelected").disabled,"only single execution is disabled");game.expedition.credits=credits
	await nav("collection");check(click("CollectionQuality_6"),"rainbow collection filter");await frame();check(ui._collection_matches().size()==8,"eight permanent rainbow collectibles")
	ui.collection_filter="global";game.hud.rebuild_current_panel();await frame();check(ui._collection_matches().size()==4,"four global rainbow collectibles");await sizes("collection_global")
	check(click("CollectionView_counts"),"real discovery/count table");await frame();await sizes("collection_counts")
	# Shop keeps purchases and zero-value explicit categories distinct from default valuable sales.
	await nav("shop");ui.shop_page="buy";game.hud.rebuild_current_panel();await frame();click("WeaponCategory_elite");await frame()
	var offer_id:String=str(ui._filtered_offer_ids()[0]);var offer:Dictionary=ui._offers()[offer_id];node("PurchaseCount_"+offer_id).value=2
	var modal:Control=game.hud.modal;credits=game.expedition.credits;ui.purchase_buttons[offer_id].pressed.emit();await frame()
	check(game.expedition.credits==credits-2*int(offer.price) and game.hud.modal==modal and node("PurchaseCount_"+offer_id).value==2,"shop purchase keeps correct total and in-place quantity controls")
	# Explicit replacement only resets the selected independent slot.
	game.show_mode_menu();await frame();click("ProfileNew_2");await frame();game.state.level=27;game.save_game();game.show_mode_menu();await frame()
	var first_bytes:String=FileAccess.get_file_as_string(game.profiles.path(1));check(click("ProfileNew_2"),"existing slot opens replacement guard");await frame();await sizes("profile_replace")
	check(texts("皮肤收藏") and texts("卡池保底"),"replacement explains skin and pity reset")
	check(click("ConfirmNewExtraction"),"explicit replacement confirmation");await frame();check(game.active_profile_slot==2 and game.state.level==1 and game.hud.panel_name=="base","confirmed target slot resets")
	check(FileAccess.get_file_as_string(game.profiles.path(1))==first_bytes,"replacement leaves other career bytes untouched")
	game.show_mode_menu();await frame();await sizes("menu_profiles_final")
	print("UI30_ROUTES_%s: %d checks; %d page variants"%["FAILED" if failed else "OK",checks,pages_seen.size()])
	var output=FileAccess.open(test_dir+"/ui30_routes_result.json",FileAccess.WRITE);output.store_string(JSON.stringify({"passed":not failed,"checks":checks,"pages":pages_seen,"visual":visual,"isolated_directory":test_dir},"  "));output.close()
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if failed else 0)
