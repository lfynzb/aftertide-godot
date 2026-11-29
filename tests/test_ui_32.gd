extends "res://tests/test_ui_31.gd"
var evidence:Dictionary={}
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failed=true;push_error("UI32 FAIL: "+label)
func capture(label:String)->void:
	if not visual:return
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	root.warp_mouse(Vector2(5,5));await create_timer(.12).timeout;await RenderingServer.frame_post_draw
	var path:String="res://screenshots/32_"+label+"_%d.png"%root.size.x;root.get_texture().get_image().save_png(path);screenshot_paths.append(path)
func sizes(label:String)->void:
	for dim in [Vector2i(1024,720),Vector2i(1280,800),Vector2i(1440,900),Vector2i(2560,1440)]:
		if visual:root.size=dim
		await frame();bounds(label);await capture(label)
func menu_key(code:int)->void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true;game._unhandled_input(event);await frame()
func menu_profiles()->void:
	game.hud.reset_menu();await frame();check(click("StartGame"),"home start button");await frame();check(click("Mode_extraction"),"mode extraction button");await frame()
func run()->void:
	test_dir="/tmp/homeward-ui32-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	check(game.hud.panel_name=="intro" and game.hud.menu_page=="home","startup is simple home")
	check(node("StartGame")!=null and node("UserSettings")!=null and node("ExitGame")!=null,"three primary entry actions")
	check(node("ProfileNew_1")==null and node("Mode_extraction")==null,"home does not collapse profiles and modes into one page")
	check(root.gui_get_focus_owner()==node("StartGame"),"keyboard starts focused on Start")
	await sizes("home")
	if visual:
		await RenderingServer.frame_post_draw;var before:PackedByteArray=root.get_texture().get_image().get_data();await create_timer(.4).timeout;await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().get_data()!=before,"existing background visibly animates without user input")
	check(click("StartGame"),"start opens modes");await frame();check(game.hud.menu_page=="modes","mode step explicit")
	check(node("Mode_classic").disabled and node("Mode_dungeon").disabled,"locked modes visibly unavailable")
	check(root.gui_get_focus_owner()==node("Mode_extraction"),"available mode takes keyboard focus")
	await sizes("modes");await menu_key(KEY_ESCAPE);check(game.hud.menu_page=="home","Esc mode returns home")
	click("StartGame");await frame();click("Mode_extraction");await frame()
	check(game.hud.menu_page=="profiles" and node("ProfileNew_1")!=null,"mode leads to existing three slots")
	await sizes("profiles_empty");await menu_key(KEY_ESCAPE);check(game.hud.menu_page=="modes","Esc profiles returns modes")
	click("Mode_extraction");await frame();node("ProfileName_1").text="风灯小队";check(click("ProfileNew_1"),"create formal isolated profile through actual flow");await frame()
	check(game.session_started and game.profile_name=="风灯小队" and game.hud.panel_name=="base","created profile opens lobby")
	game.expedition.credits=1700000000;game.buy_loadout("blue_3");await frame();game.save_game()
	await menu_profiles();await sizes("profiles_saved");var raw:String=FileAccess.get_file_as_string(game.save_path);var state_before:Dictionary=game.state.serialize()
	check(click("ProfileNew_1"),"existing profile opens replacement guard");await frame();check(root.gui_get_focus_owner()==node("CancelNewExtraction"),"replace still defaults cancel")
	check(click("CancelNewExtraction"),"cancel replacement");await frame();check(game.state.serialize()==state_before and FileAccess.get_file_as_string(game.save_path)==raw,"cancel preserves all state and bytes")
	click("ProfileContinue_1");await frame();check(game.profile_name=="风灯小队","continue remains real profile")
	game.show_mode_menu();await frame();check(game.hud.menu_page=="home","return to menu resets home")
	check(click("UserSettings"),"main settings entry");await frame();var choices:OptionButton=node("Setting_resolution");check(choices.item_count==5 and choices.get_item_metadata(4)==Vector2i(2560,1440),"2K window preset exists")
	choices.select(4);choices.item_selected.emit(4);check(click("ApplyUserSettings"),"apply2K preference");await frame();check(game.settings_snapshot().window_size==Vector2i(2560,1440),"2K requested size persisted")
	await sizes("settings");game.hud._close_settings();await frame();check(game.hud.menu_page=="home","settings returns home")
	var shift:=InputEventKey.new();shift.physical_keycode=KEY_0;shift.keycode=KEY_0;shift.shift_pressed=true;shift.pressed=true;game._unhandled_input(shift);await frame()
	check(game.hud.panel_name=="coin_editor" and node("TestPassword").secret,"actual Shift0 protected entry")
	check(node("OpenRedemptionCodes")==null and node("CoinAmount")==null,"unauthenticated does not expose codes or balances")
	node("TestPassword").text="bad";click("AuthenticateTest");await frame();check(not game.test_access_granted(),"wrong password denied")
	node("TestPassword").text="aftertide-dev";click("AuthenticateTest");await frame();check(game.test_access_granted() and node("OpenTestSandbox")!=null,"password unlocks one-click test entry")
	check(game.hud.modal.find_children("RedemptionCode_*","LineEdit",true,false).is_empty(),"test entry no longer embeds code directory")
	await sizes("test_entry");check(click("OpenRedemptionCodes"),"separate code directory button");await frame();check(game.hud.panel_name=="redemption_codes","codes occupy independent page")
	check(game.hud.modal.find_children("RedemptionCode_*","LineEdit",true,false).size()==SkinCollection.currency_codes().size(),"all current coin code cards")
	await sizes("codes_coins");check(click("RedemptionFilter_skin"),"skin code category");await frame();check(game.hud.modal.find_children("RedemptionCode_*","LineEdit",true,false).size()==24,"twenty-four skin code cards");await sizes("codes_skins")
	await menu_key(KEY_ESCAPE);check(game.hud.panel_name=="coin_editor","Esc codes returns test entry")
	var formal:Dictionary=game.state.serialize();var money:int=game.expedition.credits;raw=FileAccess.get_file_as_string(game.save_path)
	check(click("OpenTestSandbox"),"one click starts temporary full loadout");await frame();check(game.test_sandbox_active() and game.expedition.skin_inventory().size()==24,"temporary test owns24 skins")
	var saved_before:Dictionary=JSON.parse_string(raw);var saved_after:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));saved_before.get("profile",{}).erase("saved_at");saved_after.get("profile",{}).erase("saved_at")
	check(saved_before==saved_after,"sandbox preserves formal save content apart from pre-entry autosave timestamp")
	game.exit_test_sandbox();await frame();check(game.state.serialize()==formal and game.expedition.credits==money,"sandbox exit restores formal state")
	await menu_profiles();click("ProfileContinue_1");await frame();var ui=game.hud.base_ui
	game.authenticate_test_access("aftertide-dev");var codes:Array=game.redemption_codes();var cash_code:String=""
	for record in codes:
		if record.get("kind","") in ["coins","currency"]:cash_code=str(record.code);break
	await nav("settings");check("皮肤或金币" in node("SkinRedeemCode").placeholder_text and texts("风灯小队"),"formal redemption clearly names account and both reward types")
	node("SkinRedeemCode").text=cash_code;money=game.expedition.credits;check(click("RedeemSkinCode"),"redeem actual coin code through settings");await frame();check(game.expedition.credits>money,"coin reward reaches only active formal account")
	money=game.expedition.credits;click("RedeemSkinCode");await frame();check(game.expedition.credits==money,"same code cannot double grant")
	game.hud._close_settings();await frame();await nav("skin_pool")
	for series in SkinCollection.series_defs():
		check(click("SkinSeries_"+series),"switch skin pool "+series);await frame()
		for count in [1,10]:check(game.hud._money(int(game.expedition.skin_draw_quote(series,count).credits)) in node("SkinDraw_%d"%count).text,"draw price from backend quote "+series+str(count))
	await sizes("pool_economy")
	var bag:Dictionary=game.state.get_equipped("backpack");var chip:=stored("plugin_grid_width",0)
	await nav("warehouse");game.hud.selected_uid=str(chip.uid);ui._refresh_warehouse_detail();await frame();check(texts("格子扩容") and texts("列") and texts("kg"),"storage chip differentiates cells from weight");await capture("storage_chip")
	# Debrief uses fixed entry/exit snapshots, not sales proceeds or fabricated legacy history.
	for success in [true,false]:
		game.raid_report={"success":success,"map":"dam","tier":"normal","kills":12,"duration":180,"entry_value_known":true,"entry_value":20000,"carried_value":45000 if success else 0,"entry_fee":1000,"net_value":24000 if success else -21000,"lost":20000}
		game.hud.close_panels();game.hud.toggle_panel("settlement");await frame();check(texts("净收益") and not texts("带入估值") and not texts("带出估值") and not texts("入场费"),"settlement shows only the net financial result")
		check(texts("2.4万金币") if success else texts("−2.1万金币"),"settlement signed net value correct");await sizes("settlement_success" if success else "settlement_failure")
	game.raid_report.entry_value_known=false;game.hud._rebuild_panel();await frame();check(texts("旧局未记录"),"legacy unknown entry does not fabricate zero gain");await capture("settlement_legacy")
	game.expedition.history=[{"success":true,"map_name":"旧局","net_value":99999999},{"success":true,"map_name":"新局","entry_value_known":true,"entry_value":20000,"carried_value":45000,"entry_fee":1000,"net_value":24000}]
	await nav("history");check(texts("旧局未记录") and texts("已记录净收益 · 1局") and texts("2.4万金币"),"history sums only new known entry snapshots");await sizes("history_known_legacy")
	await container_flow()
	evidence={"checks":checks,"failed":failed,"screenshots":screenshot_paths,"save_isolation":test_dir,"formal_saves_accessed":false}
	var file=FileAccess.open(test_dir+"/ui32.json",FileAccess.WRITE);file.store_string(JSON.stringify(evidence,"  "));file.close();print("UI32_",("FAIL" if failed else "OK")," ",checks," ",JSON.stringify(evidence))
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failed else 0)
func container_flow()->void:
	game.open_base_panel("home");await frame()
	game.state.set_auto_organize(false)
	for entry in game.state.inventory.duplicate():
		if str(entry.uid) not in game.state.equipped.values():game.expedition.store(game.state,str(entry.uid))
	var entry:Dictionary=game.state._entry("scar_h",1,0)
	entry.weapon_skin=SkinCollection.preview_skin("scar_prism","diamond",.321);entry.attachments={"optic":"scope_8x"};entry.ammo=7;entry.ammo_rarity=3
	check(game.state.receive_entry(entry),"fixture gun fits own bag");var uid:String=str(entry.uid)
	var original:Dictionary=game.state.get_item(uid).duplicate(true)
	var object:Dictionary={"id":"ui32_container","type":"crate","name":"敌人战利品背包","pos":game.player_pos,"contents":[],"looted":false}
	game.world.objects.append(object);game.active_container="ui32_container";game.hud.close_panels();game.hud.toggle_panel("loot");await frame()
	var grid:InventoryGrid=game.hud.inventory_grid;var item:Dictionary=game.state.get_item(uid);var start:Vector2=grid._item_rect(item).position+Vector2(7,7)
	var press_event:=InputEventMouseButton.new();press_event.button_index=MOUSE_BUTTON_LEFT;press_event.pressed=true;press_event.position=start;grid._gui_input(press_event)
	var motion:=InputEventMouseMotion.new();motion.position=start+Vector2(15,0);grid._gui_input(motion)
	var rotate:=InputEventKey.new();rotate.keycode=KEY_R;rotate.pressed=true;grid._input(rotate)
	check(grid.dragging and grid.drag_rotated,"real pickup plus R rotates carried gun")
	var destination:Vector2i=Vector2i(3,2);var target:Vector2=game.hud.external_grid.global_position+Vector2(destination)*game.hud.external_grid.cell_size+Vector2(8,InventoryGrid.HEADER_HEIGHT+8)
	check(game.can_store_container_item(uid,destination,true,0),"destination validates against actual container")
	if visual:
		root.warp_mouse(target);await process_frame
		var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;grid._input(release)
	else:game.hud.try_external_item_drop(uid,target,true);grid.cancel_drag()
	await frame();check(game.state.get_item(uid).is_empty(),"own drag removes exactly own gun")
	var records:Array=game.external_items("loot");check(records.size()==1 and records[0].item.uid==uid,"container receives same unique gun")
	if records.is_empty():return
	check(records[0].cell==destination and records[0].page==0 and records[0].item.rotated,"drop page cell rotation persisted")
	check(records[0].item.weapon_skin==original.weapon_skin and records[0].item.attachments==original.attachments and records[0].item.ammo==7,"skin attachments and magazine retained")
	check(game.hud.external_grid.current_records()[0].cell==destination,"visible external placement matches persisted target")
	await sizes("container_bidirectional")
	var key:String=str(records[0].key);var external:ExternalItemGrid=game.hud.external_grid;await click_external(external,key,true)
	check(external.dragging,"actual external pickup begins return drag")
	var bag_cell:Vector2i=Vector2i(0,0);target=game.hud.inventory_grid.global_position+game.hud.inventory_grid._cell_position(bag_cell)+Vector2(7,7)
	external._finish_external_drag(target);await frame();item=game.state.get_item(uid)
	check(not item.is_empty() and item.get("rotated",false),"rotated gun returns to own precise cell")
	check(item.get("weapon_skin",{})==original.weapon_skin and int(item.get("ammo",0))==7,"round trip preserves unique metadata")
	check(game.external_items("loot").is_empty(),"container consumed only transferred item")
	item.favorite=true;game.hud._select_grid_item(uid);await frame();check(node("DepositContainer_"+uid).disabled,"favorite item visible but deposit action disabled")
	var before:Dictionary=game.state.serialize();check(not game.store_container_item(uid),"favorite rejects store transaction");check(game.state.serialize()==before,"rejected transaction leaves layout unchanged")
	item.favorite=false;game.active_container=game.GROUND_LOOT;game.hud._rebuild_panel();await frame();check(not game.can_store_container_item(uid),"nearby ground cannot become a storage box")
	game.active_container="ui32_container";game.hud._rebuild_panel();await frame();game.hud._select_grid_item(uid);check(click("DepositContainer_"+uid),"explicit deposit action also works");await frame()
	check(game.state.get_item(uid).is_empty() and game.external_items("loot").size()==1,"deposit button commits correct item")

