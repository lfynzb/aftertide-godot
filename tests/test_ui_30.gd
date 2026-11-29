extends "res://tests/test_ui_20.gd"

func check(value:bool,label:String)->void:
	checks+=1
	if not value:failed=true;push_error("UI30 FAIL: "+label)

func capture(label:String)->void:
	if not visual:return
	root.warp_mouse(Vector2(8,8))
	for notice in game.hud.notifications:
		if is_instance_valid(notice.node):notice.node.queue_free()
	game.hud.notifications.clear();game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	game.actors.queue_redraw();game.world.queue_redraw()
	await create_timer(0.14).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/30_"+label+"_%d.png"%root.size.x)

func nav(destination:String)->void:
	if game.hud.panel_name!="base":game.open_base_panel("home");await frame()
	check(click("BaseNav_"+destination),"persistent navigation "+destination);await frame();bounds(destination)
	if game.hud.panel_name=="base":check(game.hud.base_ui.navigation_buttons.size()==14,"all fourteen routes remain visible")

func press_key(code:int)->void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true;root.push_input(event);await frame();event.pressed=false;root.push_input(event);await frame()

func run()->void:
	test_dir="/tmp/homeward-ui30-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	check(game.hud.panel_name=="intro" and game.profile_slots().size()==3,"real menu shows three separate profile slots")
	for index in [1,2,3]:check(node("ProfileNew_%d"%index)!=null,"new profile action %d"%index)
	await sizes("menu_empty")
	node("ProfileName_1").text="灯塔小队";check(click("ProfileNew_1"),"create first profile through menu");await frame()
	check(game.active_profile_slot==1 and game.profile_name=="灯塔小队" and game.hud.panel_name=="base","slot one starts named journey")
	game.expedition.credits=1900000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	var ak:Dictionary=stored("akm",0);var scar:Dictionary=stored("scar_h",0)
	var parts:Dictionary={}
	for id in state_catalog_keys():
		var data:Dictionary=game.state.catalog[id]
		if data.get("kind","")=="attachment" and GameCatalog.compatible_attachment(ak,id):
			var slot:String=str(data.slot)
			if not parts.has(slot) or GameCatalog.attachment_tier(id)>GameCatalog.attachment_tier(str(parts[slot].id)):
				parts[slot]={"id":id}
	for slot in parts:parts[slot]=stored(str(parts[slot].id),3)
	game.state.level=12;game.save_game();game.show_mode_menu();await frame()
	var first_file:String=FileAccess.get_file_as_string(game.profiles.path(1))
	for index in [2,3]:
		node("ProfileName_%d"%index).text="独立旅程%d"%index;check(click("ProfileNew_%d"%index),"create separate profile %d"%index);await frame();game.state.level=index+1;game.expedition.credits=345000+index;game.save_game();game.show_mode_menu();await frame()
	var first_saved:Dictionary=JSON.parse_string(first_file);var first_after:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.profiles.path(1)))
	# Leaving an active career saves its final timestamp; the actual career data must stay intact.
	first_saved.profile.erase("saved_at");first_after.profile.erase("saved_at")
	check(first_after==first_saved,"new slots preserve first profile data, apart from its automatic save timestamp")
	await sizes("menu_three_profiles")
	var old_three:String=FileAccess.get_file_as_string(game.profiles.path(3));var before_state:Dictionary=game.state.serialize()
	check(click("ProfileNew_3"),"existing profile requires replace confirmation");await frame()
	check(root.gui_get_focus_owner()==node("CancelNewExtraction") and texts("第 3 份"),"replacement clearly names target and defaults cancel")
	await sizes("profile_replace")
	await press_key(KEY_ENTER);check(game.hud.panel_name=="intro" and game.state.serialize()==before_state and FileAccess.get_file_as_string(game.profiles.path(3))==old_three,"default Enter cancels without state/save mutation")
	check(click("ProfileContinue_1"),"continue first profile");await frame()
	check(game.active_profile_slot==1 and game.state.level==12 and game.expedition.credits>1000000000,"first profile money and growth restored")
	var ui=game.hud.base_ui
	await nav("home");await sizes("lobby")
	for id in ui.navigation_buttons:
		var button:Control=ui.navigation_buttons[id];check(button.get_global_rect().end.y<=root.get_visible_rect().size.y+1,"navigation first-screen visible "+str(id))
	await nav("loadout");await sizes("loadout")
	check(game.hud.equipment_targets.size()==7,"seven gear slots survive fixed navigation")
	var gear_bounds:Rect2=game.hud.equipment_scroll.get_global_rect()
	for slot in game.hud.equipment_targets:check(game.hud.equipment_targets[slot].get_global_rect().end.y<=gear_bounds.end.y+1,"gear visible "+slot)
	# Formal redemption exists in settings, code listing remains password-gated.
	await nav("settings");check(node("SkinRedeemCode")!=null and node("RedeemSkinCode")!=null,"formal code redemption in settings")
	for volume in ["master_volume","music_volume","sfx_volume"]:check(node("Setting_"+volume)!=null,"independent audio slider "+volume)
	check(node("RedemptionCode_akm_vulcan_red")==null,"ordinary settings never reveal codes")
	await sizes("settings")
	game.hud._close_settings();await frame();game.show_mode_menu();await frame()
	var admin:=InputEventKey.new();admin.physical_keycode=KEY_0;admin.shift_pressed=true;admin.pressed=true;game._unhandled_input(admin);await frame()
	check(node("TestPassword")!=null and node("TestPassword").secret,"admin password is masked")
	node("TestPassword").text="wrong";click("AuthenticateTest");await frame();check(node("RedemptionCode_akm_vulcan_red")==null,"wrong password never reveals redemption codes")
	node("TestPassword").text="aftertide-dev";click("AuthenticateTest");await frame()
	check(game.hud.modal.find_children("RedemptionCode_*","LineEdit",true,false).size()==SkinCollection.series_defs().size()*8,"authenticated admin shows every corresponding code")
	await sizes("admin_codes")
	var codes:Array=game.skin_redemption_codes();var code_ak:String="";var code_scar:String=""
	for record in codes:
		if record.series=="akm_vulcan" and record.variant=="halo":code_ak=str(record.code)
		if record.series=="scar_prism" and record.variant=="diamond":code_scar=str(record.code)
	game.hud.toggle_panel("intro");await frame();click("ProfileContinue_1");await frame();await nav("settings")
	node("SkinRedeemCode").text=code_ak;check(click("RedeemSkinCode"),"redeem AK through actual settings button");await frame()
	check(game.expedition.skin_inventory("akm_vulcan").size()==1,"AK hidden skin joins permanent collection")
	node("SkinRedeemCode").text=code_scar;click("RedeemSkinCode");await frame()
	check(game.expedition.skin_inventory("scar_prism").size()==1,"SCAR diamond joins collection")
	var credits:int=game.expedition.credits;node("SkinRedeemCode").text=code_scar;click("RedeemSkinCode");await frame()
	check(game.expedition.skin_inventory("scar_prism").size()==1 and game.expedition.credits==credits,"redeeming twice grants nothing and never charges")
	game.hud._close_settings();await frame()
	# Two instances of the same appearance expose distinct serials and wear.
	var another:Dictionary=game.expedition.skins._new_instance("scar_prism","diamond",0.923,"fixture");game.save_game()
	ui.skin_ui.series="scar_prism";ui.skin_ui.variant="diamond";ui.skin_ui.gun_uid=str(scar.uid);ui.skin_ui.skin_uid=str(another.uid)
	await nav("skins")
	check(node("SkinInstanceSelector").item_count==2 and texts("0.923"),"same appearance supports independent worn instance selector")
	check(ui.skin_ui.selected_variant_buttons.size()==8,"seven ordinary variants plus hidden browser")
	await sizes("skin_scar_diamond")
	check(click("ApplySelectedSkin"),"actual skin apply to warehouse gun");await frame()
	check(str(GameCatalog.weapon_skin(game.expedition._find(game.state,str(scar.uid))).get("uid",""))==str(another.uid),"chosen serial and wear snapshot applied")
	check(node("ApplySelectedSkin").disabled and texts("已装配"),"applied instance is explicitly marked")
	check(click("RemoveSelectedSkin"),"actual remove appearance");await frame()
	check(GameCatalog.weapon_skin(game.expedition._find(game.state,str(scar.uid))).is_empty() and game.expedition.skin_inventory("scar_prism").size()==2,"remove keeps permanent collection")
	click("SkinVariant_cyan");await frame();check(node("ApplySelectedSkin").disabled,"unowned appearance can preview but cannot apply")
	await sizes("skin_scar_ordinary")
	click("SkinSeries_akm_vulcan");await frame();click("SkinVariant_halo");await frame();ui.skin_ui.gun_uid=str(ak.uid);game.hud.rebuild_current_panel();await frame();click("ApplySelectedSkin");await frame()
	check(GameCatalog.weapon_skin(game.expedition._find(game.state,str(ak.uid))).get("variant","")=="halo","AK hidden applies independently")
	await sizes("skin_ak_halo")
	# Independent pool pity, explicit exact-cost draws and persistent real rewards.
	await nav("skin_pool");game.expedition.skins.pools.akm_vulcan.since_skin=79;game.expedition.skins.pools.scar_prism.since_skin=17;game.hud.rebuild_current_panel();await frame()
	check(texts("1 抽必得") and texts("1%") and texts("12.5%") and texts("60%"),"rates and near-pity are visible")
	credits=game.expedition.credits;var skins_before:int=game.expedition.skin_inventory().size();click("SkinDraw_1");await frame()
	check(game.expedition.credits==credits-1000000 and game.expedition.skin_inventory().size()==skins_before+1,"one click commits one guaranteed skin and exact one-million cost")
	check(game.expedition.skins.pools.akm_vulcan.since_skin==0 and game.expedition.skins.pools.scar_prism.since_skin==17,"pity counters are independent")
	click("SkinSeries_scar_prism");await frame();credits=game.expedition.credits;click("SkinDraw_10");await frame()
	check(game.expedition.credits==credits-10000000 and ui.skin_ui.last_rewards.size()==10,"ten draw charges ten million and shows ten real outcomes")
	await sizes("skin_pool_results")
	var saved_pools:Dictionary=game.expedition.skins.serialize();credits=game.expedition.credits;game.expedition.credits=0;game.hud.rebuild_current_panel();await frame()
	check(node("SkinDraw_1").disabled and node("SkinDraw_10").disabled,"insufficient funds disables draw actions")
	check(game.expedition.skins.serialize()==saved_pools,"opening insufficient-funds page never advances draws")
	game.expedition.credits=credits
	# Nine physical connection cards preview changes without consuming the selected part.
	ui.gunsmith_ui.gun_uid=str(ak.uid);await nav("gunsmith")
	check(ui.gunsmith_ui.preview.slot_buttons.size()==9,"all nine physical attachment cards")
	await sizes("gunsmith")
	for slot in parts:
		check(click("GunsmithSlot_"+slot),"click gun connection slot "+slot);await frame()
		var part_uid:String=str(parts[slot].uid);check(node("GunsmithPart_"+part_uid)!=null,"compatible warehouse part listed "+slot)
		var before:Dictionary=game.expedition._find(game.state,str(ak.uid)).duplicate(true)
		click("GunsmithPart_"+part_uid);await frame()
		check(game.expedition._find(game.state,str(ak.uid))==before and not game.expedition._find(game.state,part_uid).is_empty(),"selection is non-mutating preview "+slot)
		check(ui.gunsmith_ui.preview.entry.attachments.get(slot,"")==parts[slot].id,"model preview includes selected physical part "+slot)
		check(click("GunsmithInstall"),"actual attachment install "+slot);await frame()
		check(game.expedition._find(game.state,str(ak.uid)).attachments.get(slot,"")==parts[slot].id and game.expedition._find(game.state,part_uid).is_empty(),"atomic cross-warehouse installation "+slot)
	await sizes("gunsmith_all_parts")
	check(texts("当前实装属性"),"installed comparison returns to actual stats")
	check(click("GunsmithRemove"),"actual current attachment removal");await frame()
	check(not game.expedition._find(game.state,str(ak.uid)).attachments.has(ui.gunsmith_ui.slot),"removed attachment no longer on model")
	# All fixed-nav pages, including 0-coin trade, remain usable with a narrower content area.
	for destination in ["warehouse","shop","collection","workshop","growth","history","deploy"]:
		await nav(destination);await sizes(destination)
	await nav("shop");ui.shop_page="buy";game.hud.rebuild_current_panel();await frame()
	for tier in ["entry","advanced","elite"]:click("WeaponCategory_"+tier);await frame();bounds("shop "+tier)
	await sizes("shop_elite")
	ui.workshop_page="chips";ui.chip_uid=stored("plugin_damage",6).uid;await nav("workshop");await sizes("chip_workshop")
	ui.workshop_page="facilities";game.hud.rebuild_current_panel();await frame();await sizes("facilities")
	# Binding and quest flags no longer block deliberate zero-value sales. Only worn/favorite protects.
	var zero:Dictionary=stored("glock17",0);zero.bound=true
	await nav("warehouse");game.hud.selected_uid=str(zero.uid);ui._refresh_warehouse_detail();await frame()
	credits=game.expedition.credits;check(node("SellSingle_"+str(zero.uid))!=null and not node("SellSingle_"+str(zero.uid)).disabled,"zero-value bound single-sale button enabled")
	click("SellSingle_"+str(zero.uid));await frame();check(game.expedition._find(game.state,str(zero.uid)).is_empty() and game.expedition.credits==credits,"zero-value warehouse sale removes item without coins")
	var quest_id:String=""
	for id in state_catalog_keys():
		if game.state.catalog[id].get("kind","")=="quest":quest_id=id;break
	check(quest_id!="","quest sale fixture exists")
	var quest:Dictionary=game.state._entry(quest_id,1,0);check(game.state.insert_entry(quest),"quest fixture inserted")
	ui.shop_page="sell";await nav("shop");var check_box:CheckBox=node("Sale_"+str(quest.uid));check(check_box!=null and not check_box.disabled,"quest trade checkbox selectable")
	check_box.button_pressed=true;await frame();check(not ui.sale_button.disabled,"zero-total selection still enables execution")
	credits=game.expedition.credits;ui.sale_button.pressed.emit();await frame();check(game.state.get_item(str(quest.uid)).is_empty() and game.expedition.credits==credits,"zero-value quest actual trade removes only selected item")
	var bound_bag:Dictionary=game.state._entry("bandage",1,0);bound_bag.bound=true;check(game.state.insert_entry(bound_bag),"bound settlement fixture inserted")
	game.raid_report={"success":true,"map":"dam","tier":"normal","kills":5,"duration":240,"carried_value":game.state.carried_value()};await open_panel("settlement")
	ui._toggle_settlement_sale(str(bound_bag.uid));await frame();check(not ui.settlement_sale_button.disabled,"zero-value settlement selection enabled")
	credits=game.expedition.credits;ui.settlement_sale_button.pressed.emit();await frame();check(game.state.get_item(str(bound_bag.uid)).is_empty() and game.expedition.credits==credits,"zero-value settlement executes correctly")
	await sizes("settlement")
	# Drug use starts outside the modal, has visible progress, consumes only after completion.
	game.deploy_raid("dam","normal");await frame();game.state.health=35
	var medicine_uid:String=add("medkit",0,1);var qty_before:int=game.state.count_item("medkit")
	await open_panel("inventory");game.use_inventory_item(medicine_uid);await frame()
	check(game.hud.panel_name=="" and game.medicine_progress().active and game.hud.medicine_card.visible,"medicine closes inventory and shows actual timer")
	game.medicine_action.tick(1.2);await frame();check(game.hud.medicine_bar.value>0 and game.state.count_item("medkit")==qty_before,"progress advances without early consumption")
	await sizes("medicine_progress")
	game.hud.canvas.find_child("CancelMedicine",true,false).pressed.emit();await frame();check(not game.medicine_progress().active and game.state.count_item("medkit")==qty_before,"medicine cancel button preserves item")
	game.use_inventory_item(medicine_uid);game.medicine_action.tick(10);await frame();check(game.state.count_item("medkit")==qty_before-1 and game.state.health>35,"medicine completion heals and consumes one")
	await open_panel("inventory");await sizes("inventory")
	await open_panel("journal");await sizes("action_map")
	game.hud.close_panels();game._finish_extraction();await frame();await nav("history");await sizes("history_populated")
	# Large packs retain legible cells; clipped cells cannot accept an invisible drop.
	var cargo:Dictionary=stored("cargo_pack",0);game.receive_external_item("warehouse",str(cargo.uid),Vector2i(-1,-1),false,"backpack");await frame();await nav("loadout")
	check(game.hud.inventory_grid.cell_size>=24 and game.hud.inventory_grid.get_parent().horizontal_scroll_mode==ScrollContainer.SCROLL_MODE_AUTO,"large pack uses readable scrollable viewport")
	await sizes("large_pack")
	var original:Dictionary=game.settings_snapshot()
	for scale in [0.85,1.1]:
		var settings:Dictionary=original.duplicate(true);settings.ui_scale=scale;game.apply_user_settings(settings);await frame()
		for destination in ["loadout","warehouse","gunsmith","skins","skin_pool","collection","workshop"]:
			await nav(destination);bounds("scale %s %s"%[scale,destination]);await capture("scale_%d_%s"%[roundi(scale*100),destination])
		await open_panel("settings");bounds("scale settings "+str(scale));await capture("scale_%d_settings"%roundi(scale*100))
	game.apply_user_settings(original);await frame()
	# Independent save-slot reopening keeps skins and attached gun appearance, not temporary UI selections.
	game.save_game();var owned_count:int=game.expedition.skin_inventory().size();game.show_mode_menu();await frame();click("ProfileContinue_2");await frame()
	check(game.expedition.skin_inventory().is_empty() and ui.skin_ui.last_rewards.is_empty(),"second profile has independent collection and no first-profile results")
	game.show_mode_menu();await frame();click("ProfileContinue_1");await frame();check(game.expedition.skin_inventory().size()==owned_count,"first-profile collection persists across slot switches")
	print("UI30_%s: %d checks; %d page variants"%["FAILED" if failed else "OK",checks,pages_seen.size()])
	var report={"checks":checks,"passed":not failed,"visual":visual,"pages":pages_seen,"isolated_directory":test_dir}
	var output=FileAccess.open(test_dir+"/ui30_result.json",FileAccess.WRITE);output.store_string(JSON.stringify(report,"  "));output.close()
	await create_timer(0.5).timeout
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(0.2).timeout;quit(1 if failed else 0)

func state_catalog_keys()->Array:return game.state.catalog.keys()
