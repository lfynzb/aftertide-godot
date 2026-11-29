extends "res://tests/test_ui_12.gd"
var screenshots:Array=[]
func capture(label:String)->void:
	if not visual:return
	for note in game.hud.notifications:
		if is_instance_valid(note.node):note.node.queue_free()
	game.hud.notifications.clear();game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	await create_timer(0.08).timeout;await RenderingServer.frame_post_draw
	var path:String="res://screenshots/122_base_"+label+"_%d.png"%root.size.x
	root.get_texture().get_image().save_png(path);screenshots.append(path)
func audit(label:String)->void:
	for dimensions in [Vector2i(1280,800),Vector2i(1440,900),Vector2i(1024,720)]:
		root.size=dimensions;await frame();bounds(label);await capture(label)
func run()->void:
	test_dir="/private/tmp/homeward-base122-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	var ui=game.hud.base_ui
	await page("home");check(texts("下一次，带着答案回来") and texts("行动战绩"),"redesigned command lobby has real action routes");await audit("lobby")
	ui.navigate("deploy");await frame();check(texts("潮汐水坝") and texts("灰塔研究所") and texts("赤港货运区"),"three standard battlefield cards");await audit("maps_standard")
	check(press("异境远征"),"beyond maps tab");await frame();check(texts("撒旦") and texts("米迦勒"),"distinct inferno/heaven boss intel");await audit("maps_beyond")
	check(press("选择此战场"),"choose map actual callback");await frame();check(ui.tab=="operator","map advances to operator");await audit("operator")
	check(press_name("Operator_weichong"),"operator selection callback");await frame();check(game.operators.selected_id=="weichong","operator is really selected")
	check(press("确认角色 · 选择难度"),"advance to difficulty");await frame();await audit("difficulty")
	check(press("确认难度 · 进入配装"),"advance to loadout");await frame();check(game.hud.equipment_targets.size()==7,"all seven slots remain drop targets");check(game.hud.modal.find_children("Preset_*","Button",true,false).size()==3,"three real preset purchase controls")
	for slot in game.hud.equipment_targets:
		check(game.hud.equipment_targets[slot].get_global_rect().end.y<=game.hud.equipment_scroll.get_global_rect().end.y+1,"loadout default first screen shows entire "+slot)
	check(game.hud.inventory_grid.get_global_rect().end.y<=game.hud.inventory_grid.get_parent().get_global_rect().end.y+1,"standard preset backpack and rig both fully visible")
	await audit("loadout")
	check(press("整备完成"),"advance to launch");await frame();check(texts("威虫") and press("返回配装"),"launch keeps selected operator and return route");await frame();ui._go_deploy_step(4);await frame();await audit("launch")
	ui.deployment_active=false;ui.quick_page="ammo";await page("loadout");check(game.hud.modal.find_child("AmmoTarget_weapon",true,false)!=null,"ammo targets remain editable");await audit("ammo")
	for id in ["stellar_heart","hell_cinder_sun","hell_last_ember","heaven_zero_halo","heaven_dawn_seed"]:stored(id)
	await page("warehouse");check(ui.warehouse_grid!=null,"warehouse real grid retained");await audit("warehouse")
	await page("shop");check(ui.shop_list.get_child_count()<=8,"shop pagination remains bounded");await audit("shop")
	ui.workshop_page="equipment";await page("workshop");check(game.hud.modal.find_child("EnhanceMode10",true,false)!=null,"upgrade ten-attempt mode retained");await audit("upgrade")
	var chip:Dictionary=stored("plugin_damage",6);ui.chip_uid=chip.uid;ui.workshop_page="chips";await page("workshop")
	var coins:int=game.expedition.credits;var modal_id:int=game.hud.modal.get_instance_id();check(press_name("ChipLock_0"),"chip lock callback");await frame();check(game.expedition.credits==coins and game.hud.modal.get_instance_id()==modal_id,"free lock stays in same modal");await audit("chips")
	ui.workshop_page="facilities";await page("workshop");await audit("facilities")
	await page("history");await audit("history")
	ui.collection_filter="retired_map";ui.collection_quality=0;ui.collection_page=8;ui.navigate("collection");await frame()
	check(ui.collection_filter=="all" and ui.collection_quality==-2 and ui.collection_page==0,"codex entry resets stale filters")
	var cards:Array=game.hud.modal.find_children("Collection_*","PanelContainer",true,false)
	check(cards.size()<=12 and cards.slice(0,4).all(func(card):return int(card.get_meta("quality"))==6),"all four rainbow relics occupy first row")
	check(not texts("红包") and not texts("648"),"retired packets absent from codex")
	await audit("collection_default")
	ui.collection_filter="dam";check(press_name("CollectionQuality_6"),"rainbow filter callback");await frame();check(ui.collection_filter=="all" and ui._collection_matches().size()==4,"rainbow quality clears incompatible map filter");await audit("collection_rainbow")
	check(press_name("CollectionView_counts"),"collection count view");await frame();await audit("collection_counts")
	game.raid_report={"success":true,"map":"hell","tier":"black","kills":12,"duration":450,"carried_value":game.state.carried_value()};game.hud.toggle_panel("settlement");await frame();await audit("settlement")
	game.raid_report.success=false;game.raid_report.reason="行动超时";game.hud.rebuild_current_panel();await frame();await audit("defeat")
	ui.shop_page="sell";await page("shop");check(ui.trade_checks.size()==game.state.inventory.size(),"sale list retains every carried entry");await audit("sell")
	game.hud.close_panels();game.game_mode="classic";game.hud.toggle_panel("difficulty");await frame();check(ui.difficulty_sliders.size()==5,"five classic difficulty settings preserved");await audit("classic_difficulty")
	print("BASE122_%s: %d checks; %d captures"%["FAILED" if failed else "OK",checks,screenshots.size()])
	var report=FileAccess.open("/private/tmp/base122-result.json",FileAccess.WRITE);report.store_string(JSON.stringify({"checks":checks,"failed":failed,"screenshots":screenshots},"\t"));report.close()
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
