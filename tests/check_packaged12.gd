extends SceneTree
var game
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,message:String):
	checks+=1
	if not value:failures+=1;push_error("PACKAGED12 FAIL: "+message)
func capture(label:String):
	if DisplayServer.get_name()=="headless":return
	game.hud.refresh(1);await create_timer(0.3).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/homeward12-packaged-"+label+".png")
func unpause():game.hud.close_panels();game.paused=false;game.focus_paused=false
func run():
	check(str(ProjectSettings.get_setting("application/config/version",""))=="1.2.0","pack version")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward12-packaged-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	check(game.hud.panel_name=="intro","pack main menu")
	game.start_tutorial();check(game.tutorial_active() and game.world.zone_id=="training","training resources shipped")
	game.skip_tutorial();check(not game.session_started and game.hud.panel_name=="intro","skip returns to menu")
	game.start_mode("extraction",false);game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.state.skill_points=20
	for key in ["health","stamina","speed","recovery"]:
		for _i in range(5):game.upgrade_skill(key)
		check(game.state.skills[key]==5,"growth five "+key)
	game.rest_at_base();check(game.state.health==150 and game.state.stamina==175,"grown maxima used by rest")
	game.hud.refresh(1);check("125%" in game.hud.weight_label.text,"HUD includes five levels of movement growth")
	game.hud.toggle_panel("skills");await capture("growth");game.hud.close_panels()
	game.buy_loadout("gold_5");game.buy_slot_item("compound_bow","secondary")
	check(game.state.get_equipped("secondary").id=="compound_bow","bow purchase")
	game.buy_slot_item("cargo_pack","backpack");game.buy_slot_item("siege_rig","rig")
	check(game.state.get_equipped("backpack").id=="cargo_pack" and game.state.rig_grid_size()==Vector2i(14,5),"large equipment shipped")
	var weapon:Dictionary=game.state.get_equipped("weapon")
	var batch:Dictionary=game.enhance_item_batch(weapon.uid)
	check(batch.attempts==10 and batch.successes==10 and int(game.state.get_equipped("weapon").upgrade)==30,"equipped ten attempt action")
	for slot in game.state.equipped:
		var item:Dictionary=game.state.get_equipped(slot);item.upgrade=80;GameCatalog.normalize_enhancement(item)
	check(game.state.get_equipped("weapon").rarity==6,"rainbow gear")
	game.state.add_item("plugin_damage",1,6)
	var chip:Dictionary=game.state.inventory.filter(func(item):return item.id=="plugin_damage")[0]
	var coins:int=game.expedition.credits;game.set_chip_locks(chip.uid,[0])
	check(game.expedition.credits==coins and chip.plugin_locks==[0],"lock selection free in shipped code")
	var retained:Dictionary=chip.plugin_affixes[0].duplicate(true)
	var quote:Dictionary=game.expedition.chip_reroll_cost_preview(game.state,chip.uid,[0])
	check(game.expedition.reroll_chip(game.state,chip.uid,[0]).contains("洗练完成"),"chip reroll")
	check(game.expedition.credits==coins-int(quote.credits) and chip.plugin_affixes[0]==retained,"total wash charge and preserved lock")
	check(game.expedition.shop_offers().values().all(func(offer):return game.state.catalog[offer.item_id].kind not in ["plugin","attachment"] and offer.item_id!="tech_core"),"shop has no mods or tech core")
	game.set_ammo_target("weapon",137);game.select_operator("medic");game.open_base_panel("loadout");await capture("loadout")
	game.deploy_raid("dam","normal");unpause()
	check(game.in_raid and game.extraction_points.size()==3,"normal three exits")
	check(game.zombies.filter(func(enemy):return enemy.kind!="boss").all(func(enemy):return enemy.loadout.all(func(item):return not GameCatalog.enhancement_eligible(item) or GameCatalog.progression_level(item)<=19)),"normal enemy gear below gold")
	game.zombies.clear();check(game.use_operator_skill() and game.player_is_concealed(),"doctor smoke in released runtime")
	await capture("smoke")
	check(game.save_game(false) and game.load_game(),"raid save/load")
	check(game.player_is_concealed() and game.state.max_health()==150 and game.expedition.ammo_targets.weapon==137,"growth skill and reserve persistence")
	unpause();game.zombies.clear();game.player_pos=game.extraction_points[2].pos;game._update_interaction();game._interact();game.hazard_timer=100;game._tick_raid(5.1)
	check(not game.in_raid and game.expedition.history.size()==1 and game.expedition.history[0].success,"third exit and successful history")
	game.select_operator("weichong");game.deploy_raid("lab","confidential");unpause();game.zombies.clear()
	check(game.extraction_points.size()==2 and game.operators.selected_id=="weichong","confidential two exits and operator")
	game.operators.activate(Vector2.RIGHT)
	check(game.operators.cooldown>0,"blink sets cooldown")
	game.operators.on_kill();check(game.operators.cooldown==0,"kill refreshes cooldown")
	game.return_after_death("发行验证")
	check(game.expedition.history.size()==2 and not game.expedition.history[0].success,"failed action history")
	coins=game.expedition.credits;game.deploy_raid("heaven","no_return")
	check(game.in_raid and game.extraction_points.size()==1 and game.world.world_size==Vector2(6400,5200),"hard map retained")
	check(game.expedition.credits==coins-1200000 and game.zombies.filter(func(enemy):return enemy.kind=="boss").size()==5,"hard map fee and bosses")
	game.start_dungeon(false);game.dungeon.begin_run();check(game.dungeon.kit_choices.size()==3,"dungeon draft")
	check(game.dungeon.choose_kit(0) and game.dungeon.phase=="combat","dungeon enter")
	check(game.state.max_health()==100 and game.state.progression_mode=="dungeon","dungeon progression isolated")
	for enemy in game.zombies:enemy.health=0
	game.dungeon.tick(0.01);check(game.dungeon.rewards.size()==3 and game.dungeon.choose_reward(1),"dungeon reward")
	check(game.save_game(false) and game.load_game() and game.dungeon.phase=="portal","dungeon persistence")
	var report=FileAccess.open("/tmp/packaged12-results.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures,"renderer":DisplayServer.get_name()}));report.close()
	print("PACKAGED12 ",checks," checks, ",failures," failures");game.queue_free();await process_frame;quit(1 if failures else 0)
