extends "res://tests/test_ui_12.gd"

func capture(label:String)->void:
	if not visual:return
	for note in game.hud.notifications:
		if is_instance_valid(note.node):note.node.queue_free()
	game.hud.notifications.clear();game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	game.actors.queue_redraw();game.world.queue_redraw()
	await create_timer(0.13).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/121_"+label+"_%d.png"%root.size.x)

func run()->void:
	test_dir="/tmp/homeward-ui121-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame();check(texts(str(ProjectSettings.get_setting("application/config/version"))),"patch version current");await both_sizes("main_menu")
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	var ui=game.hud.base_ui
	var gun:Dictionary=game.state.get_equipped("weapon")
	ui.workshop_page="equipment";ui.workshop_uid=str(gun.uid);game.expedition.credits=0
	await page("workshop")
	check(not game.hud.modal.find_child("EnhanceMode1",true,false).disabled and not game.hud.modal.find_child("EnhanceMode10",true,false).disabled,"both mode controls enabled at zero balance")
	check(game.hud.modal.find_child("EnhanceSelected",true,false).disabled,"only execution is disabled without funds")
	var modal_id:int=game.hud.modal.get_instance_id()
	var scroll:ScrollContainer=ui.workshop_host.find_child("WorkshopDetailScroll",true,false);scroll.scroll_vertical=90;await frame();var position:int=scroll.scroll_vertical
	check(press_name("EnhanceMode10"),"switch to10 without money");await frame()
	check(int(ui.upgrade_attempts[gun.uid])==10 and game.hud.modal.find_child("EnhanceBatch",true,false).disabled,"batch selected while execution remains disabled")
	check(game.hud.modal.get_instance_id()==modal_id and abs(ui.workshop_host.find_child("WorkshopDetailScroll",true,false).scroll_vertical-position)<=2,"mode switch preserves modal and scroll")
	check(game.expedition.credits==0,"mode switch never spends money")
	check(press_name("EnhanceMode1"),"switch back to1 without money");await frame()
	check(press_name("EnhanceMode10"),"switch back to10 without money");await frame()
	await both_sizes("zero_balance_modes")
	# Only the first attempt must be affordable; batch stops after spending that exact amount.
	var quote:Dictionary=game.expedition.cost_preview(game.state,gun.uid)
	var level:int=int(gun.upgrade);game.expedition.credits=int(quote.credits);game.hud.rebuild_current_panel();await frame()
	check(not game.hud.modal.find_child("EnhanceBatch",true,false).disabled,"one-attempt funds enable batch, no tenfold prepayment")
	check(press_name("EnhanceBatch"),"batch action with only first-attempt balance");await frame()
	check(int(gun.upgrade)==level+1 and game.expedition.credits==0,"batch charges only executed attempt and stops")
	check(int(ui.upgrade_attempts[gun.uid])==10 and game.hud.modal.find_child("EnhanceBatch",true,false).disabled,"batch mode retained after funds run out")
	await both_sizes("batch_partial_funds")
	# Execute real high-level rolls until a failure and verify the refreshed lower-level quote.
	game.expedition.credits=2000000000;gun.upgrade=80;GameCatalog.normalize_enhancement(gun)
	ui.upgrade_attempts[gun.uid]=1;game.hud.rebuild_current_panel();await frame()
	var dropped:bool=false
	for attempt in range(20):
		if game.hud.modal.find_child("EnhanceSelected",true,false).disabled:break
		press_name("EnhanceSelected");await frame()
		if bool(game.expedition.last_upgrade_result.get("dropped",false)):dropped=true;break
	check(dropped,"actual unprotected failure loses a level")
	quote=game.expedition.cost_preview(game.state,gun.uid)
	check(texts("目标 +%d"%(int(gun.upgrade)+1)) and game.hud.modal.find_child("EnhanceSelected",true,false).text.contains(game.hud._money(int(quote.credits))),"post-failure quote uses current reduced level")
	var execution:Control=game.hud.modal.find_child("EnhanceSelected",true,false)
	check(execution.get_global_rect().end.y<=root.get_visible_rect().size.y,"execution remains visible below scrolling details")
	await both_sizes("upgrade_current_quote")
	# Life can pass five, cap at twenty, while other growth stops at five.
	game.state.skills.health=19;game.state.health=290;game.state.skills.stamina=5;game.state.skills.speed=5;game.state.skills.recovery=5;game.state.skill_points=3
	game.hud.toggle_panel("skills");await frame()
	check(texts("19 / 20") and not texts("每项最多 5"),"life displays configured twenty-level cap")
	check(not game.hud.modal.find_child("Growth_health",true,false).disabled,"life19 still upgradeable")
	check(press_name("Growth_health"),"upgrade life to20 through actual UI");await frame()
	check(game.state.max_health()==300 and game.state.skills.health==20 and game.hud.vitals.health.bar.max_value==300,"life20 has300 maximum and HUD matches")
	check(game.hud.modal.find_children("Growth_*","Button",true,false).all(func(button):return button.disabled),"all tracks disabled only at individual maxima")
	await both_sizes("health300")
	# Discovery and extracted quantity are separate records; old quantities do not invent discovery history.
	game.hud.close_panels()
	game.expedition.collection_log["stellar_heart"]={"count":7,"first_raid":1,"tier":"normal"}
	game.expedition.collection_discoveries.erase("stellar_heart")
	game.expedition.record_collection_discovery("hell_cinder_sun",3,2,"black")
	game.expedition.record_collection_discovery("heaven_zero_halo",1,2,"black")
	game.expedition.collection_log["heaven_zero_halo"]={"count":2,"first_raid":2,"tier":"black"}
	ui.collection_filter="global";ui.collection_view="cards";ui.collection_quality=5;await page("collection")
	check(texts("发现 0 次 · 累计带出 7 件"),"legacy quantity retained with no invented discoveries")
	check(game.hud.modal.find_children("Collection_*","PanelContainer",true,false).all(func(card):return int(card.get_meta("quality"))==5),"red filter shows only red cards")
	await both_sizes("collection_red")
	ui.collection_filter="all";check(press_name("CollectionQuality_6"),"rainbow filter action");await frame()
	var cards:Array=game.hud.modal.find_children("Collection_*","PanelContainer",true,false)
	check(cards.size()==4 and cards.all(func(card):return int(card.get_meta("quality"))==6),"rainbow filter shows exactly four new relics")
	var found:Control=game.hud.modal.find_child("Collection_hell_cinder_sun",true,false)
	check(not bool(found.get_meta("unlocked")) and texts("发现 3 次 · 累计带出 0 件"),"discovery without extraction never unlocks collection")
	var extracted:Control=game.hud.modal.find_child("Collection_heaven_zero_halo",true,false)
	check(bool(extracted.get_meta("unlocked")),"extracted rainbow relic is unlocked")
	var label:Label=game.hud.modal.find_child("CollectionName_heaven_zero_halo",true,false)
	var color:Color=label.get_theme_color("font_color");await create_timer(0.22).timeout;await frame()
	check(not label.get_theme_color("font_color").is_equal_approx(color),"rainbow collection name animates")
	await both_sizes("collection_rainbow")
	check(press_name("CollectionView_counts"),"count view switch");await frame()
	check(game.hud.modal.find_children("CollectionCount_*","HBoxContainer",true,false).size()==4 and texts("累计带出件数") and texts("发现次数"),"count view lists both honest units")
	check(texts("1.2.1") and texts("未知历史"),"new discovery recording period disclosed")
	await both_sizes("collection_records")
	ui.collection_filter="all";ui.collection_quality=-1;ui.collection_view="cards";await page("collection")
	check(game.hud.modal.find_children("Collection_*","PanelContainer",true,false).size()<=12,"collection cards remain paginated")
	# Existing free lock selection and whole reroll still charge only the actual wash.
	var chip:Dictionary=stored("plugin_damage",6);ui.chip_uid=chip.uid;ui.chip_filter="ranged";ui.workshop_page="chips";await page("workshop")
	var coins:int=game.expedition.credits;check(press_name("ChipLock_0"),"lock selection callback");await frame()
	check(game.expedition.credits==coins and 0 in chip.plugin_locks,"retained affix selection remains free")
	var kept:Dictionary=chip.plugin_affixes[0].duplicate(true);quote=game.expedition.chip_reroll_cost_preview(game.state,chip.uid,chip.plugin_locks)
	check(press_name("RerollChipAll"),"whole-chip reroll callback");await frame()
	check(chip.plugin_affixes[0]==kept and game.expedition.credits==coins-int(quote.credits),"whole wash charges quote and preserves selected affix")
	# Five-step flow and operator skill callback survive the patch.
	ui.navigate("deploy");await frame();check(press("选择此战场"),"flow selects map");await frame()
	check(ui.tab=="operator" and press_name("Operator_weichong"),"flow selects operator");await frame()
	check(press("确认角色 · 选择难度"),"flow confirms operator");await frame()
	check(press("确认难度 · 进入配装"),"flow confirms difficulty");await frame()
	check(press("整备完成"),"flow confirms loadout");await frame()
	check(press("确认出击 ·"),"flow deploys");await frame()
	check(game.in_raid and game.operators.selected_id=="weichong","selected operator enters raid")
	game.hud.operator_button.pressed.emit();await frame();check(game.operators.info().cooldown>0,"skill button still uses real cooldown")
	print("UI121_%s: %d checks"%["FAILED" if failed else "OK",checks])
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
