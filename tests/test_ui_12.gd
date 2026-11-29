extends "res://tests/test_ui_11.gd"

func capture(label:String) -> void:
	if not visual:return
	for notification in game.hud.notifications:
		if is_instance_valid(notification.node):notification.node.queue_free()
	game.hud.notifications.clear();game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	game.actors.queue_redraw();game.world.queue_redraw()
	await create_timer(0.13).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/12_"+label+"_%d.png"%root.size.x)

func press_name(name:String)->bool:
	var node=game.hud.modal.find_child(name,true,false)
	if not is_instance_valid(node) or node.disabled:return false
	node.pressed.emit();return true

func run()->void:
	test_dir="/tmp/homeward-ui12-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame();check(texts("1.2"),"current brand 1.2");await both_sizes("main_menu")
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	var ui=game.hud.base_ui
	await page("home");check(texts("行动战绩"),"history entry in lobby");await both_sizes("lobby")
	ui.navigate("deploy");await frame()
	check(press("选择此战场"),"map selection callback")
	await frame();check(ui.tab=="operator" and ui.deploy_step==1,"map leads to separate operator step")
	check(press_name("Operator_weichong"),"select Weichong actual action")
	await frame();check(game.operators.selected_id=="weichong" and texts("✓ 已选择"),"operator is selected persistently")
	await both_sizes("operator")
	check(press("确认角色 · 选择难度"),"operator confirmation opens difficulty")
	await frame();check(ui.tab=="deploy" and ui.deploy_step==2 and texts("第三步"),"third step is rules")
	await both_sizes("rules")
	check(press("确认难度 · 进入配装"),"rules advance to loadout")
	await frame();check(ui.tab=="loadout" and ui.deploy_step==3,"fourth step loadout")
	check(press("整备完成"),"loadout advance to launch")
	await frame();check(ui.tab=="launch" and ui.deploy_step==4 and texts("威虫"),"fifth confirmation includes operator")
	await both_sizes("launch")
	# Quantity targets are explicit save actions. Neither changing controls nor saving buys ammunition.
	ui.deployment_active=false;ui.quick_page="ammo";await page("loadout")
	var before:int=game.expedition.credits
	var target:SpinBox=game.hud.modal.find_child("AmmoTarget_weapon",true,false);target.value=177
	check(int(game.expedition.ammo_targets.weapon)!=177 and game.expedition.credits==before,"editing target has no economic side effect")
	check(press_name("SaveAmmoTarget_weapon"),"save custom ammo target")
	await frame();check(int(game.expedition.ammo_targets.weapon)==177 and game.expedition.credits==before,"target persisted without purchasing")
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	check(int(saved.get("expedition",{}).get("ammo_targets",{}).get("weapon",-1))==177,"target written in isolated save")
	await both_sizes("ammo_targets")
	# The seven worn slots are the only enhancement candidates.
	var spare:Dictionary=stored("glock17",4)
	var gun:Dictionary=game.state.get_equipped("weapon");gun.upgrade=51;GameCatalog.normalize_enhancement(gun)
	ui.workshop_page="equipment";ui.workshop_uid=str(gun.uid);await page("workshop")
	check(ui._all_equipment().size()==7 and not ui._all_equipment().any(func(item):return item.uid==spare.uid),"only seven worn slots are candidates")
	check(texts("降 1 级或 2 级") and game.hud.modal.find_child("EnhanceMode10",true,false)!=null,"batch and exact failure rules visible")
	var modal_id:int=game.hud.modal.get_instance_id()
	var scroll:ScrollContainer=ui.workshop_host.find_child("WorkshopDetailScroll",true,false);scroll.scroll_vertical=240;await frame()
	var offset:int=scroll.scroll_vertical
	check(press_name("EnhanceSelected"),"single upgrade actual callback")
	await frame();check(game.hud.modal.get_instance_id()==modal_id and ui.workshop_uid==gun.uid,"single upgrade retains modal and item")
	scroll=ui.workshop_host.find_child("WorkshopDetailScroll",true,false)
	check(abs(scroll.scroll_vertical-offset)<=2,"single upgrade retains detail scroll")
	var initial:int=int(gun.upgrade)
	check(press_name("EnhanceMode10"),"switch to batch mode");await frame()
	check(press_name("EnhanceBatch"),"ten-upgrade button actual callback")
	await frame();check(game.hud.modal.get_instance_id()==modal_id and ui.workshop_uid==gun.uid,"batch retains modal and item")
	scroll=ui.workshop_host.find_child("WorkshopDetailScroll",true,false)
	check(abs(scroll.scroll_vertical-offset)<=2,"batch retains detail scroll")
	check(int(gun.upgrade)!=initial or game.expedition.credits<before,"batch executes actual upgrades")
	scroll.scroll_vertical=0;await frame();await both_sizes("equipped_workshop")
	# Lock choices are free, whole rerolls charge exactly the displayed combined quote.
	var chip:Dictionary=stored("plugin_damage",6);GameCatalog.normalize_plugin(chip)
	for id in ["plugin_grid","plugin_armor","plugin_blade"]:
		if game.state.catalog.has(id):stored(id,3)
	ui.workshop_page="chips";ui.chip_uid=str(chip.uid);ui.chip_filter="ranged";await page("workshop")
	check(ui.chip_grid.records.all(func(record):return GameCatalog.plugin_group(record.item)=="ranged"),"ranged chip category filters grid")
	before=game.expedition.credits;modal_id=game.hud.modal.get_instance_id()
	var chip_scroll:ScrollContainer=ui.chip_details.get_parent();chip_scroll.scroll_vertical=100;await frame();offset=chip_scroll.scroll_vertical
	check(press_name("ChipLock_0"),"choose retained affix")
	await frame();check(game.expedition.credits==before and 0 in chip.plugin_locks,"selecting lock is free")
	check(game.hud.modal.get_instance_id()==modal_id and ui.chip_uid==chip.uid,"lock update retains modal and chip")
	check(abs(chip_scroll.scroll_vertical-offset)<=2,"chip lock keeps same scroll container and offset")
	var protected:Dictionary=chip.plugin_affixes[0].duplicate(true)
	var quote:Dictionary=game.expedition.chip_reroll_cost_preview(game.state,chip.uid,chip.plugin_locks)
	check(int(quote.lock_fee)==0,"no separate lock charge")
	for attempt in range(3):
		before=game.expedition.credits
		check(press_name("RerollChipAll"),"repeat whole-chip reroll %d"%attempt)
		await frame()
		check(chip.plugin_affixes[0]==protected and game.expedition.credits==before-int(quote.credits),"repeat reroll protects value and charges one total")
		check(game.hud.modal.get_instance_id()==modal_id and abs(chip_scroll.scroll_vertical-offset)<=2,"repeat reroll does not jump page")
	await both_sizes("chip_categories_locks")
	for group in ["armor","storage","melee"]:
		ui.chip_filter=group;await page("workshop")
		check(not ui.chip_grid.records.is_empty() and ui.chip_grid.records.all(func(record):return GameCatalog.plugin_group(record.item)==group),"exact chip filter "+group)
		ui.chip_uid=str(ui.chip_grid.records[0].key);ui._chip_detail();await frame()
		if group=="storage":
			check(texts("仓储词条池") and (texts("额外") or texts("扩展分舱")),"storage pool described independently")
			await both_sizes("storage_chip")
	# New capacities remain scrollable and keep the rig divider, including row-growth enhancements.
	for pair in [["cargo_pack","backpack"],["siege_rig","rig"]]:
		var entry:Dictionary=game.state._entry(pair[0],1,6);entry.upgrade=80;GameCatalog.normalize_enhancement(entry)
		check(bool(game.state.receive_and_equip(entry,pair[1]).ok),"large equipment fits atomically "+pair[0])
	for slot in game.state.equipped:
		var item:Dictionary=game.state.get_equipped(slot);item.upgrade=80;GameCatalog.normalize_enhancement(item)
	ui.quick_page="detail";game.hud.selected_uid=game.state.equipped.weapon;await page("loadout")
	check(game.hud.inventory_grid.custom_minimum_size.x<500 and game.hud.inventory_grid.get_parent() is ScrollContainer,"large grid bounded by scroll viewport")
	var label:Label=game.hud.inventory_detail.get_children()[0]
	var color:Color=label.get_theme_color("font_color")
	await create_timer(0.25).timeout;await frame()
	check(not label.get_theme_color("font_color").is_equal_approx(color),"rainbow selected name changes over time")
	check(game.hud.equipment_targets.backpack.find_children("*","Control",true,false).any(func(node):return node is GameHUD.RainbowFrame),"rainbow gear has animated gradient frame")
	await both_sizes("large_rainbow_loadout")
	# Four persistent growth tracks use actual increased maxima.
	game.state.skill_points=20
	game.hud.toggle_panel("skills");await frame()
	check(texts("生命") and texts("体力") and not texts("近战"),"extraction growth labels match four new tracks")
	check(press_name("Growth_health") and press_name("Growth_stamina"),"growth upgrade callbacks")
	await frame();check(game.hud.vitals.health.bar.max_value==game.state.max_health() and game.hud.vitals.stamina.bar.max_value==game.state.max_stamina(),"vital bars use dynamic maximums")
	await both_sizes("growth")
	game.state.skills.health=int(game.state.skill_definitions().health.max);game.state.skills.stamina=5;game.hud.rebuild_current_panel();await frame()
	check(game.state.max_health()==100+10*int(game.state.skill_definitions().health.max) and game.state.max_stamina()==175,"maximum growth capacities")
	check(game.hud.modal.find_child("Growth_health",true,false).disabled and game.hud.modal.find_child("Growth_stamina",true,false).disabled,"growth stops at each configured cap")
	game.hud.close_panels()
	# History pagination has bounded rows and clear estimated-value accounting.
	for index in range(17):game.expedition.history.append({"raid_id":"ui12_"+str(index),"map_name":"炼狱禁区","tier_name":"绝密","operator_name":"医生" if index%2==0 else "威虫","success":index%2==0,"duration":310+index,"kills":12+index,"loot_value":650000,"carried_value":2800000,"lost_value":0,"entry_fee":220000,"net_value":430000,"ended_at":"2026-11-15T21:32:10"})
	await page("history");check(texts("最近 17 次") and texts("估值"),"history communicates values and count")
	check(press("下一页"),"history pagination action");await frame();check(ui.history_page==1,"history second page selected")
	await both_sizes("history")
	# No direct shop offers for attachments or chips.
	for offer in game.expedition.shop_offers().values():check(game.state.catalog[offer.item_id].kind not in ["plugin","attachment"],"shop excludes mod "+offer.item_id)
	game.hud.close_panels();game.select_operator("weichong");game.deploy_raid("dam","normal");await frame()
	check(game.in_raid and game.extraction_points.size()==3,"normal deployment has three extraction markers")
	check(game.hud.operator_button.visible and "威虫" in game.hud.operator_button.text,"operator skill HUD visible")
	game.hud.operator_button.pressed.emit();await frame()
	check(game.operators.info().cooldown>0 and game.hud.operator_button.disabled,"skill button shows real cooldown")
	await both_sizes("operator_hud")
	game.hud.toggle_panel("skills");await frame()
	check(texts("回基地升级") and game.hud.modal.find_children("Growth_*","Button",true,false).all(func(button):return button.disabled),"all extraction growth controls disabled during raid")
	await both_sizes("growth_in_raid");game.hud.close_panels()
	game.hud.toggle_panel("journal");game.hud.journal_tab="map";game.hud.rebuild_current_panel();await frame();await both_sizes("extractions_map")
	print("UI12_%s: %d checks"%["FAILED" if failed else "OK",checks])
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
