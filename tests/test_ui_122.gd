extends "res://tests/test_ui_11.gd"

func capture(label:String)->void:
	if not visual:return
	for notification in game.hud.notifications:
		if is_instance_valid(notification.node):notification.node.queue_free()
	game.hud.notifications.clear();game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	game.actors.queue_redraw();game.world.queue_redraw()
	await create_timer(0.15).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/122_"+label+"_%d.png"%root.size.x)

func sizes(label:String,dungeon:bool=false)->void:
	for dimensions in [Vector2i(1024,720),Vector2i(1280,800),Vector2i(1440,900)]:
		if visual:root.size=dimensions
		await frame()
		if not dungeon:bounds(label)
		else:
			var box:Rect2=game.dungeon.ui.root.get_global_rect()
			check(box.end.x<=root.get_visible_rect().size.x+1 and box.end.y<=root.get_visible_rect().size.y+1,"dungeon shell fits "+label)
		await capture(label)

func open_panel(name:String)->void:
	game.hud.close_panels();game.hud.toggle_panel(name);await frame()

func press_name(name:String)->bool:
	var node=game.hud.modal.find_child(name,true,false)
	if not is_instance_valid(node) or node.disabled:return false
	node.pressed.emit();return true

func run()->void:
	test_dir="/tmp/homeward-ui122-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame()
	check(game.hud.panel_name=="intro" and not game.tutorial_active(),"clean start stays at real main menu")
	check(texts("1.2.2") and game.hud.modal.find_child("OpenTraining",true,false)!=null,"version and distinct training entry")
	check(game.hud.modal.find_children("*","TextureRect",true,false).size()>0,"actual menu key art visible")
	for mode in ["classic","extraction","dungeon"]:
		check(game.hud.modal.find_child("New_"+mode,true,false)!=null and game.hud.modal.find_child("Continue_"+mode,true,false)!=null,"mode actions "+mode)
	await sizes("menu")
	if game.has_method("open_training_menu"):
		check(press_name("OpenTraining"),"training hub opens from explicit entry");await frame()
	else:await open_panel("training_menu")
	check(game.hud.panel_name=="training_menu" and not game.tutorial_active(),"viewing training hub does not start or mark training")
	check(game.hud.modal.find_child("StartTraining",true,false)!=null,"single explicit complete-training action")
	await sizes("training")
	check(press_name("StartTraining"),"explicit start launches full training");await frame()
	check(game.tutorial_active(),"training is active only after start")
	game.hud.toggle_panel("inventory");await frame();await sizes("training_inventory")
	game.tutorial.step=6;game.hud.selected_uid=game.tutorial.gun_uid;game.hud.rebuild_current_panel();await frame();await sizes("training_mods")
	game.skip_tutorial();await frame();check(game.hud.panel_name=="training_menu" and not game.tutorial_active(),"skip returns to training center")
	game.close_training_menu();await frame();check(game.hud.panel_name=="intro","training center returns to original menu")
	game.start_mode("extraction",false);game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	for slot in game.state.equipped:
		var entry:Dictionary=game.state.get_equipped(slot)
		entry.upgrade=80 if slot=="backpack" else 20 if slot=="vest" else 10;GameCatalog.normalize_enhancement(entry)
	game.hud.selected_uid=str(game.state.equipped.weapon)
	await open_panel("inventory")
	check(game.hud.equipment_targets.size()==7,"seven functioning gear slots")
	for slot in game.hud.equipment_targets:
		check(game.hud.equipment_targets[slot].get_theme_stylebox("panel").border_color.is_equal_approx(GameCatalog.quality_color(game.state.get_equipped(slot))),"quality border "+slot)
	check(game.hud.inventory_grid.get_parent() is ScrollContainer,"bag remains scrollable")
	var gear_bounds:Rect2=game.hud.equipment_scroll.get_global_rect()
	for slot in game.hud.equipment_targets:
		check(game.hud.equipment_targets[slot].get_global_rect().end.y<=gear_bounds.end.y+1,"all equipment visible without scrolling "+slot)
	await sizes("inventory")
	# Dragging is preserved across the new visual layout, including rotation.
	var bag_item:String=""
	for entry in game.state.inventory:
		if int(entry.get("grid_x",-1))>=0:bag_item=str(entry.uid);break
	var grid:InventoryGrid=game.hud.inventory_grid
	grid.begin_external_drag(bag_item)
	check(grid.dragging and grid.pending_uid==bag_item,"bag drag can start")
	var rotation:InputEventKey=InputEventKey.new();rotation.keycode=KEY_R;rotation.pressed=true;grid._input(rotation)
	check(grid.drag_rotated!=bool(game.state.get_item(bag_item).get("rotated",false)),"R rotates drag preview")
	grid.cancel_drag();check(not grid.dragging,"cancel restores drag state")
	var loot_entries:Array=[game.state._entry("akm",1,4),game.state._entry("helmet",1,3),game.state._entry("medkit",2,2),game.state._entry("ammo_9mm",180,3),game.state._entry("heaven_zero_halo",1,6)]
	var box:Dictionary=game.world.add_loot_bag("ui122_loot",game.player_pos,loot_entries,"遗留的行动背包")
	game.active_container=box.id;game.hud.selected_external_key="";await open_panel("loot")
	check(game.hud.external_grid.current_records().size()==5 and game.hud.equipment_targets.size()==7,"loot shows external grid, own bag and all gear")
	var key:String=source_key("akm");game.hud._select_external_record("loot",key);await frame()
	check(texts("直接装备主手"),"direct external equip action visible")
	await sizes("loot")
	var record:Dictionary=game.hud.external_grid.record_for(key)
	var target:Vector2=game.hud.equipment_targets.weapon.get_global_rect().get_center()
	check(game.hud.external_drop_preview(record.item,target,false),"equipment target accepts compatible external gun")
	check(game.hud.try_external_source_drop("loot",key,target,false),"direct equipment drop through HUD actual transaction")
	await frame();check(game.state.get_equipped("weapon").id=="akm" and source_key("akm")=="","direct drop equips and removes source once")
	game.state.skill_points=5;await open_panel("skills");await sizes("growth")
	check(game.hud.modal.find_child("Growth_health",true,false)!=null,"growth buttons retained")
	game.deploy_raid("dam","normal");await frame()
	await open_panel("journal");await sizes("map")
	game.hud.journal_tab="story";game.hud._dirty=true;await frame();await sizes("journal")
	var saved_enemies:Array=game.zombies.duplicate(true)
	var boss:Dictionary={}
	for enemy in game.zombies:
		if enemy.kind=="boss":boss=enemy.duplicate(true);break
	check(not boss.is_empty(),"combat HUD boss fixture")
	if not boss.is_empty():
		boss.pos=game.player_pos+Vector2(210,50);boss.home=boss.pos;boss.boss_variant="michael";boss.alert=8.0;boss.phase=1.2;boss.windup=1.2;boss.boss_action="holy_cross";boss.shot_dir=Vector2.LEFT;boss.health=float(boss.max_health)*0.65;boss.shield_max=200;boss.shield=125;game.zombies=[boss]
		game.hud.close_panels();await frame()
		check(game.hud.boss_card.visible and game.hud.boss_name_label.text=="米迦勒·天穹裁决" and "蓄力" in game.hud.boss_state_label.text,"engaged boss name and windup actual profile")
		check(game.hud.boss_card.life==float(boss.health) and game.hud.boss_card.shield==125,"boss health and shield values exact")
		await sizes("boss_hud")
		boss.leashing=true;await frame();check("返回领地" in game.hud.boss_state_label.text,"returning boss state clear")
		boss.boss_variant="inferno";await frame();check(game.hud.boss_name_label.text=="焚炉暴君","old boss variant keeps actual old profile name")
		boss.pos=game.player_pos+Vector2(1200,0);await frame();check(not game.hud.boss_card.visible,"distant boss never displays")
		boss.pos=game.player_pos+Vector2(210,50);boss.leashing=false;boss.alert=0.0;boss.phase=0.0;await frame();check(not game.hud.boss_card.visible,"idle boss never displays")
		boss.alert=8.0;await open_panel("pause");check(not game.hud.boss_card.visible,"modal hides boss gauge")
	game.zombies=saved_enemies
	await open_panel("pause");await sizes("pause")
	await open_panel("difficulty");await sizes("rules")
	await open_panel("controls");await sizes("controls")
	await open_panel("coin_editor");await sizes("coin_editor")
	await open_panel("death");await sizes("death")
	game.start_mode("classic",false);await frame()
	await open_panel("difficulty");await sizes("settings")
	await open_panel("build");await sizes("building")
	await open_panel("journal");await sizes("story")
	game.dialogue_title="来自远方的回音";game.dialogue_text="小舟，沿着河岸往北。信号塔下还有人守着。\n\n我们会在临川等你。";await open_panel("dialogue");await sizes("dialogue")
	await open_panel("death");await sizes("classic_death")
	await open_panel("ending");await sizes("ending")
	game.start_dungeon(false);await frame();check(game.dungeon.ui_mode=="camp","dungeon opens camp")
	await sizes("dungeon_camp",true)
	game.dungeon.begin_run();await frame();check(game.dungeon.ui_mode=="draft","draft page")
	await sizes("dungeon_draft",true)
	check(game.dungeon.choose_kit(0),"draft commits actual kit");await frame()
	game.dungeon.open_status();await frame();await sizes("dungeon_status",true)
	game.dungeon.floor_index=18;game.dungeon.phase="reward";game.dungeon._generate_rewards();game.dungeon.open_page("reward");await frame()
	check(game.dungeon.ui.root.find_children("DungeonRewardSelect_*","Button",true,false).size()==3,"three actionable rewards")
	await sizes("dungeon_reward",true)
	game.hud.toggle_panel("inventory");await frame();check(not game.dungeon.ui.root.visible,"inventory temporarily hides reward overlay")
	game.hud.close_panels();await frame();check(game.dungeon.ui.root.visible,"closing inventory restores reward overlay")
	game.dungeon.open_page("over");await frame();await sizes("dungeon_over",true)
	game.dungeon.open_page("victory");await frame();await sizes("dungeon_victory",true)
	print("UI122_%s: %d checks"%["FAILED" if failed else "OK",checks])
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
