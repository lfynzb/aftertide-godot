extends "res://tests/test_ui_11.gd"

var pages_seen:Array=[]
var measurements:Dictionary={}

func check(value:bool,label:String)->void:
	checks+=1
	if not value:failed=true;push_error("UI20 FAIL: "+label)

func capture(label:String)->void:
	if not visual:return
	for notice in game.hud.notifications:
		if is_instance_valid(notice.node):notice.node.queue_free()
	game.hud.notifications.clear();game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	game.actors.queue_redraw();game.world.queue_redraw()
	await create_timer(0.12).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/20_"+label+"_%d.png"%root.size.x)

func sizes(label:String)->void:
	pages_seen.append(label)
	for dimensions in [Vector2i(1024,720),Vector2i(1280,800),Vector2i(1440,900)]:
		if visual:root.size=dimensions
		await frame();bounds(label);await capture(label)

func open_panel(name:String)->void:
	game.hud.close_panels();game.hud.toggle_panel(name);await frame()

func node(name:String)->Node:return game.hud.modal.find_child(name,true,false)
func click(name:String)->bool:
	var button=node(name)
	if not is_instance_valid(button) or button.disabled:return false
	button.pressed.emit();return true

func set_category(key:String,value:bool)->void:
	var checkbox:CheckBox=node("SaleCategory_"+key)
	check(checkbox!=null,"sale category control exists "+key)
	if checkbox!=null:checkbox.button_pressed=value
	await frame()

func guarded_same_items(before:Dictionary)->bool:
	for uid in before:
		if game.expedition._find(game.state,uid)!=before[uid]:return false
	return true

func run()->void:
	test_dir="/tmp/homeward-ui20-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame()
	check(game.hud.panel_name=="intro" and not game.tutorial_active(),"startup is menu without automatic training")
	check(texts("2.0") and node("OpenTraining")==null,"new version and no menu training entry")
	check(node("New_extraction")!=null and not node("New_extraction").disabled,"extraction available")
	for mode in ["classic","dungeon"]:
		check(node("New_"+mode).disabled and node("Continue_"+mode).disabled,"locked mode cannot launch "+mode)
	await sizes("menu")
	check(click("UserSettings"),"general settings actual menu button");await frame()
	check(game.hud.panel_name=="settings" and game.hud.settings_return_panel=="intro","settings remembers entry")
	check(not texts("自定义难度") and node("Setting_brightness") and node("Setting_fullscreen"),"settings has display controls, no combat difficulty")
	var original_settings:Dictionary=game.settings_snapshot()
	node("Setting_brightness").value=0.9;node("Setting_master_volume").value=0.55
	check(game.settings_snapshot()==original_settings,"settings edits are drafts until apply")
	check(click("ApplyUserSettings"),"apply settings button");await frame()
	check(is_equal_approx(game.settings_snapshot().brightness,0.9) and is_equal_approx(game.settings_snapshot().master_volume,0.55),"display and volume applied")
	check(FileAccess.file_exists(test_dir+"/user_settings.json"),"preferences saved under isolated test directory")
	await sizes("settings")
	var resolutions:OptionButton=node("Setting_resolution");resolutions.select(2);resolutions.item_selected.emit(2)
	node("Setting_fullscreen").button_pressed=true;check(click("ApplyUserSettings"),"fullscreen and resolution apply through controls");await frame()
	check(game.settings_snapshot().fullscreen and game.settings_snapshot().window_size==Vector2i(1440,900),"fullscreen and chosen resolution persisted")
	if visual:check(root.mode==Window.MODE_FULLSCREEN,"native window enters fullscreen")
	node("Setting_fullscreen").button_pressed=false;check(click("ApplyUserSettings"),"window mode restored through control");await frame()
	if visual:check(root.mode==Window.MODE_WINDOWED,"native window returns to windowed mode")
	game.hud._close_settings();await frame();check(game.hud.panel_name=="intro","settings returns to original menu")
	game.apply_user_settings(original_settings)
	# The real Shift+0 input opens a secret-password form, never the formal money control.
	var key:=InputEventKey.new();key.physical_keycode=KEY_0;key.shift_pressed=true;key.pressed=true;game._unhandled_input(key);await frame()
	check(game.hud.panel_name=="coin_editor" and node("TestPassword").secret,"Shift+0 password gate")
	check(node("CoinAmount")==null and not game.test_access_granted(),"unauthenticated screen cannot read money")
	node("TestPassword").text="wrong";check(click("AuthenticateTest"),"wrong password submitted");await frame()
	check(not game.test_access_granted() and node("CoinAmount")==null,"wrong password cannot unlock")
	await sizes("test_auth")
	game.hud.toggle_panel("intro");await frame()
	check(click("New_extraction"),"new extraction started by actual button");await frame()
	check(game.game_mode=="extraction" and game.hud.base_ui.tab=="home","new extraction opens lobby")
	game.expedition.credits=1800000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	game.save_game()
	await page("home");check(node("LobbyTraining")!=null,"training is available only in lobby");await sizes("lobby")
	check(click("LobbyTraining"),"actual lobby training button");await frame()
	check(game.hud.panel_name=="training_menu" and not game.tutorial_active(),"training overview independent and not automatically started")
	await sizes("training")
	check(click("StartTraining"),"explicit training start");await frame();check(game.tutorial_active(),"training started")
	game.hud.toggle_panel("inventory");await frame();bounds("training inventory");await capture("training_inventory")
	game.skip_tutorial();await frame();check(game.hud.panel_name=="training_menu","training skip returns to overview")
	game.close_training_menu();await frame();check(game.hud.panel_name=="base","training returns to lobby")
	# Sandbox must restore exact formal inventory, money and save bytes.
	var formal_state:Dictionary=game.state.serialize();var formal_exp:Dictionary=game.expedition.serialize();game.save_game()
	var save_path:String=game.save_path;var save_before:String=FileAccess.get_file_as_string(save_path)
	game.show_mode_menu();await frame();game._unhandled_input(key);await frame()
	node("TestPassword").text="aftertide-dev";check(click("AuthenticateTest"),"correct password submitted");await frame()
	check(game.test_access_granted() and not game.test_sandbox_active() and node("CoinAmount")==null,"authentication alone never starts or edits character")
	await sizes("test_verified")
	check(click("OpenTestSandbox"),"explicit temporary sandbox start");await frame()
	check(game.test_sandbox_active() and game.state.get_equipped("weapon").upgrade==100,"sandbox has independent max-level loadout")
	check(texts("临时测试 · 不保存"),"sandbox warning on modal")
	await sizes("test_lobby")
	game.hud.toggle_panel("coin_editor");await frame();check(node("CoinAmount")!=null,"money control exists only inside sandbox")
	node("CoinAmount").value=1234567;check(press("更新测试金币"),"explicit sandbox money update");await frame()
	check(game.expedition.credits==1234567,"sandbox money changes")
	game.save_game();check(FileAccess.get_file_as_string(save_path)==save_before,"sandbox save cannot alter formal file")
	await sizes("test_coins")
	check(press("退出测试并恢复"),"actual sandbox exit action");await frame()
	check(not game.test_sandbox_active() and not game.test_access_granted(),"sandbox exits and locks access")
	check(game.state.serialize()==formal_state and game.expedition.serialize()==formal_exp,"sandbox restores formal state and economy exactly")
	check(FileAccess.get_file_as_string(save_path)==save_before,"formal file unchanged after sandbox exit")
	check(click("Continue_extraction"),"continue formal extraction after sandbox");await frame()
	var ui=game.hud.base_ui
	await page("loadout");await sizes("loadout")
	check(game.hud.equipment_targets.size()==7,"all seven equipment slots retained")
	var gear_rect:Rect2=game.hud.equipment_scroll.get_global_rect()
	for slot in game.hud.equipment_targets:check(game.hud.equipment_targets[slot].get_global_rect().end.y<=gear_rect.end.y+1,"gear slot visible "+slot)
	# Bulk default is valuables only across warehouse, shop and debrief.
	game.expedition.warehouse.clear();game.expedition.revision+=1
	var valuable_id:String=valuable(4,1)
	check(not valuable_id.is_empty(),"valuable fixture")
	var v:Dictionary=stored(valuable_id,4);var gun:Dictionary=stored("glock17",0);var armor:Dictionary=stored("helmet",0);var ammo:Dictionary=stored("ammo_9mm",2,30);var medicine:Dictionary=stored("medkit",0);var chip:Dictionary=stored("plugin_damage",2)
	var favorite:Dictionary=stored(valuable_id,4);favorite.favorite=true
	var bound:Dictionary=stored(valuable_id,4);bound.bound=true
	var protected:Dictionary={favorite.uid:favorite.duplicate(true),bound.uid:bound.duplicate(true)}
	await page("warehouse")
	check(ui._warehouse_bulk_uids()==[str(v.uid)],"warehouse bulk selects only unprotected valuable by default")
	check(node("SaleCategory_valuable").button_pressed and not node("SaleCategory_weapon").button_pressed and not node("SaleCategory_mod").button_pressed,"default category controls clear")
	await sizes("warehouse")
	var before:int=game.expedition.credits;var price:int=GameCatalog.item_value(v)
	check(press("出售启用类别"),"warehouse actual default bulk sale");await frame()
	check(game.expedition._find(game.state,v.uid).is_empty() and game.expedition.credits==before+price,"warehouse bulk sale precise item and price")
	check(not game.expedition._find(game.state,gun.uid).is_empty() and not game.expedition._find(game.state,chip.uid).is_empty() and guarded_same_items(protected),"default sale preserves guns chips locked and bound items")
	await set_category("mod",true)
	check(ui._warehouse_bulk_uids()==[str(chip.uid)],"explicit chip category enables only chip")
	check(press("出售启用类别"),"explicit extra category sale");await frame()
	check(game.expedition._find(game.state,chip.uid).is_empty() and guarded_same_items(protected),"explicit sale still respects protection")
	await set_category("mod",false)
	game.hud.selected_uid=str(gun.uid);ui._refresh_warehouse_detail();await frame()
	check(click("SellSingle_"+str(gun.uid)),"single weapon sale remains explicitly available");await frame()
	check(game.expedition._find(game.state,gun.uid).is_empty(),"explicit single weapon sale removes one selected weapon")
	# Merchant model-category filter is separate from rarity and actual purchase retains controls.
	await page("shop");ui.shop_page="buy";game.hud.rebuild_current_panel();await frame()
	var model_count:int=0
	for tier in ["entry","advanced","elite"]:
		check(click("WeaponCategory_"+tier),"weapon category button "+tier);await frame()
		var ids:Array=ui._filtered_offer_ids();check(not ids.is_empty(),"category populated "+tier);model_count+=ids.size()
		for offer_id in ids:check(GameCatalog.weapon_profile({"id":ui._offers()[offer_id].item_id}).category==tier,"filter model tier correct")
		check(texts("DPS") and texts("品质 / 强化等级独立"),"DPS and independent quality explained")
		await sizes("shop_"+tier)
	check(model_count==25,"all twenty-five gun models remain purchasable")
	var offer_id:String=str(ui._filtered_offer_ids()[0]);var offer:Dictionary=ui._offers()[offer_id]
	var count:SpinBox=node("PurchaseCount_"+offer_id);count.value=2
	var modal_before:Control=game.hud.modal;before=game.expedition.credits
	ui.purchase_buttons[offer_id].pressed.emit();await frame()
	check(game.expedition.credits==before-2*int(offer.price),"actual shop quantity and price transaction")
	check(game.hud.modal==modal_before and node("PurchaseCount_"+offer_id).value==2,"purchase preserves modal and quantity")
	var profile:Dictionary=GameCatalog.weapon_profile(game.state.get_equipped("weapon"))
	game.hud.selected_uid=str(game.state.equipped.weapon);await open_panel("inventory")
	check(texts("DPS") and texts(str(profile.category_name)+"型号"),"inventory details show actual weapon model DPS")
	await sizes("inventory")
	# Bag/storage exact placement, external equipment and rotation still use transactional callbacks.
	var entries:Array=[game.state._entry("akm",1,4),game.state._entry("helmet",1,3),game.state._entry("medkit",2,2),game.state._entry("ammo_9mm",180,3)]
	var crate:Dictionary=game.world.add_loot_bag("ui20_loot",game.player_pos,entries,"遗留的行动背包");game.active_container=crate.id
	await open_panel("loot");await sizes("loot")
	var external_key:String=source_key("akm");var record:Dictionary=game.hud.external_grid.record_for(external_key)
	var target:Vector2=game.hud.equipment_targets.weapon.get_global_rect().get_center()
	check(game.hud.external_drop_preview(record.item,target,false),"external gun equipment preview")
	check(game.hud.try_external_source_drop("loot",external_key,target,false),"external drag equips through actual root wrapper")
	await frame();check(game.state.get_equipped("weapon").id=="akm" and source_key("akm")=="","external equipment transfer occurs once")
	var bag_item:String=""
	for entry in game.state.inventory:
		if int(entry.get("grid_x",-1))>=0:bag_item=str(entry.uid);break
	game.hud.inventory_grid.begin_external_drag(bag_item)
	var rotated:=InputEventKey.new();rotated.keycode=KEY_R;rotated.pressed=true;game.hud.inventory_grid._input(rotated)
	check(game.hud.inventory_grid.drag_rotated!=bool(game.state.get_item(bag_item).get("rotated",false)),"R still rotates carried drag")
	game.hud.inventory_grid.cancel_drag()
	# Real shop sale selection and settlement use the same default range.
	game.store_all_base();await frame();var carried_valuable:String=add(valuable_id,4);var carried_ammo:String=add("ammo_9mm",0,30)
	ui.shop_page="sell";await page("shop")
	check(press("按启用类别勾选"),"trade bulk selection action");await frame()
	check(bool(ui.checked.get(carried_valuable,false)) and not bool(ui.checked.get(carried_ammo,false)),"trade bulk defaults to valuables")
	await sizes("shop_sell")
	before=game.expedition.credits;price=GameCatalog.item_value(game.state.get_item(carried_valuable));ui.sale_button.pressed.emit();await frame()
	check(game.state.get_item(carried_valuable).is_empty() and not game.state.get_item(carried_ammo).is_empty() and game.expedition.credits==before+price,"trade sells selected valuable only")
	carried_valuable=add(valuable_id,4);game.raid_report={"success":true,"map":"dam","tier":"normal","kills":12,"duration":321,"carried_value":game.state.carried_value()}
	await open_panel("settlement");check(ui._settlement_uids(true)==[carried_valuable],"settlement bulk defaults to valuables")
	await sizes("settlement")
	ui.settlement_all_button.pressed.emit();await frame();check(game.state.get_item(carried_valuable).is_empty() and not game.state.get_item(carried_ammo).is_empty(),"settlement sale preserves supplies")
	# Distinct map-preview stage -> operator -> rules -> loadout -> final confirmation.
	await page("deploy");ui._go_deploy_step(0);await frame();before=game.expedition.credits
	for zone in RaidCatalog.maps():
		check(click("MapPreview_"+zone),"map preview selectable "+zone);await frame()
		check(ui.deploy_zone=="" and game.expedition.credits==before,"preview does not commit or charge "+zone)
		await sizes("map_"+zone)
	check(click("MapPreview_dam"),"select launch map");await frame()
	check(press("选择此战场"),"explicit map confirmation");await frame();check(ui.tab=="operator","map advances to operator")
	await sizes("operator")
	check(click("Operator_weichong"),"operator actual selection");await frame()
	check(game.operators.selected_id=="weichong","operator selection committed")
	check(press("确认角色"),"operator advances to rules");await frame();await sizes("rules")
	check(press("确认难度"),"rules advance to equipment");await frame();check(ui.tab=="loadout","step four loadout")
	check(press("整备完成"),"equipment advances to launch");await frame();await sizes("launch")
	check(game.expedition.credits==before and not game.in_raid,"all planning steps remain free")
	# Existing risk and lock controls retain selection/scroll and allow zero-money mode switching.
	var chip_fixture:Dictionary=stored("plugin_damage",6);ui.chip_uid=chip_fixture.uid;ui.workshop_page="chips";await page("workshop")
	await sizes("chip_workshop")
	before=game.expedition.credits;check(click("ChipLock_0"),"free chip lock control");await frame()
	check(game.expedition.credits==before and 0 in chip_fixture.plugin_locks,"lock choice stays free")
	var quote:Dictionary=game.expedition.chip_reroll_cost_preview(game.state,chip_fixture.uid,chip_fixture.plugin_locks);var preserved:Dictionary=chip_fixture.plugin_affixes[0].duplicate(true)
	check(click("RerollChipAll"),"reroll explicit execution");await frame()
	check(game.expedition.credits==before-int(quote.credits) and chip_fixture.plugin_affixes[0]==preserved,"reroll charges displayed total and preserves lock")
	ui.workshop_page="equipment";ui.workshop_uid=str(game.state.equipped.weapon);await page("workshop");await sizes("enhancement")
	before=game.expedition.credits;game.expedition.credits=0;game.hud.rebuild_current_panel();await frame()
	check(click("EnhanceMode10"),"ten-attempt mode switches at zero balance");await frame();check(int(ui.upgrade_attempts.get(ui.workshop_uid,1))==10,"ten mode selected without execution")
	check(click("EnhanceMode1"),"single-attempt mode switches at zero balance");await frame();game.expedition.credits=before
	ui.workshop_page="facilities";await page("workshop");await sizes("facilities")
	await page("collection");await sizes("collection")
	check(click("CollectionQuality_6"),"rainbow archive filter");await frame()
	check(ui._collection_matches().size()==8,"all eight rainbow collectibles visible")
	ui.collection_filter="global";game.hud.rebuild_current_panel();await frame()
	check(ui._collection_matches().size()==4,"four new global rainbow collectibles in independent filter")
	await sizes("collection_global")
	check(click("CollectionView_counts"),"collection discovery/extraction counts view");await frame();await sizes("collection_counts")
	await page("history");await sizes("history")
	game.state.skill_points=5;await open_panel("skills");await sizes("growth")
	await open_panel("pause");await sizes("pause")
	check(press("游戏设置"),"pause settings action");await frame();game.hud._close_settings();await frame();check(game.hud.panel_name=="pause","settings returns to pause")
	await open_panel("controls");await sizes("controls")
	await open_panel("death");await sizes("death")
	ui.deploy_zone="dam";ui.selected_tiers.dam="normal";await page("launch")
	check(press("确认出击 ·"),"final launch executes actual deployment");await frame()
	check(game.in_raid and game.world.zone_id=="dam" and game.hud.panel_name=="","launch reaches combat without another menu")
	await sizes("raid_hud")
	await open_panel("journal");await sizes("action_map")
	game.hud.journal_tab="story";game.hud.rebuild_current_panel();await frame();await sizes("journal")
	await open_panel("difficulty");await sizes("raid_rules")
	game.hud.close_panels();game._finish_extraction();await frame()
	check(not game.in_raid and game.hud.panel_name=="settlement","actual successful settlement returns to base")
	# Real UI scale applies to logical viewport, not just the physical window dimensions.
	for scale in [0.85,1.1]:
		await open_panel("settings");node("Setting_ui_scale").value=scale;check(click("ApplyUserSettings"),"scale applied through actual slider and button");await frame()
		check(root.content_scale_size==Vector2i(roundi(1440/scale),roundi(900/scale)),"actual logical scale "+str(scale))
		await open_panel("settings");bounds("scaled settings "+str(scale));await capture("scale_%d_settings"%roundi(scale*100))
		await page("loadout");bounds("scaled loadout "+str(scale));await capture("scale_%d_loadout"%roundi(scale*100))
		await page("warehouse");bounds("scaled warehouse "+str(scale));await capture("scale_%d_warehouse"%roundi(scale*100))
	game.apply_user_settings(original_settings);await frame()
	# Performance remains bounded with a thousand warehouse items.
	for index in range(1000):stored("ammo_9mm",index%6,30)
	var started:int=Time.get_ticks_usec();await page("warehouse");measurements.warehouse_1000_ms=(Time.get_ticks_usec()-started)/1000.0
	check(ui.warehouse_grid.get_child_count()<8,"warehouse grid does not create a thousand item nodes")
	started=Time.get_ticks_usec();ui._set_warehouse_query("9mm");measurements.warehouse_search_ms=(Time.get_ticks_usec()-started)/1000.0
	ui.shop_page="buy";started=Time.get_ticks_usec();await page("shop");measurements.shop_open_ms=(Time.get_ticks_usec()-started)/1000.0
	check(ui.shop_list.get_child_count()<=ui.SHOP_PAGE_SIZE,"shop keeps bounded page nodes")
	print("UI20_METRICS "+JSON.stringify(measurements))
	print("UI20_%s: %d checks; %d page variants"%["FAILED" if failed else "OK",checks,pages_seen.size()])
	var report={"checks":checks,"passed":not failed,"visual":visual,"pages":pages_seen,"metrics":measurements,"isolated_directory":test_dir}
	var output=FileAccess.open(test_dir+"/ui20_result.json",FileAccess.WRITE);output.store_string(JSON.stringify(report,"  "));output.close()
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
