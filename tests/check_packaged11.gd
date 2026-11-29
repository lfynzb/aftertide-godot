extends SceneTree
var game
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,message:String):
	checks+=1
	if not value:failures+=1;push_error("PACKAGED11 FAIL: "+message)
func run():
	check(str(ProjectSettings.get_setting("application/config/version",""))=="1.1.0","pack version")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward11-packaged-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	check(game.hud.panel_name=="intro","pack main menu")
	check(not GameCatalog.items().has("red_packet_88") and not GameCatalog.items().has("rainbow_packet_648"),"retired items removed from shipped catalogue")
	game.start_tutorial();check(game.tutorial_active() and game.world.zone_id=="training","pack training")
	game.skip_tutorial();check(not game.session_started and game.hud.panel_name=="intro","skip returns to main menu")
	game.start_mode("extraction",false);game.expedition.credits=100000000
	game.buy_loadout("gold_5");game.buy_slot_item("compound_bow","secondary")
	check(game.state.get_equipped("secondary").id=="compound_bow","bow transaction")
	for slot in game.state.equipped:
		var entry:Dictionary=game.state.get_equipped(slot);entry.upgrade=80;GameCatalog.normalize_enhancement(entry)
	check(game.state.get_equipped("weapon").rarity==6,"rainbow gear shipped")
	game.state.add_item("plugin_overclock",1,6);game.state.add_item("protection_card",5,5)
	game.open_base_panel("loadout")
	if DisplayServer.get_name()!="headless":
		game.hud.refresh(1);await create_timer(0.3).timeout;await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("/tmp/homeward11-packaged-loadout.png")
	var before:int=game.expedition.credits;game.deploy_raid("heaven","no_return")
	check(game.in_raid and game.world.world_size==Vector2(6400,5200),"pack heaven deploy")
	check(game.expedition.credits==before-1200000,"heaven fee")
	check(game.zombies.filter(func(z):return z.kind=="boss").size()==5,"heaven five bosses")
	check(game.save_game(false) and game.load_game(),"pack raid save/load")
	game.start_dungeon(false);game.dungeon.begin_run();check(game.dungeon.kit_choices.size()==3,"pack draft")
	if DisplayServer.get_name()!="headless":
		await create_timer(0.3).timeout;await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("/tmp/homeward11-packaged-draft.png")
	check(game.dungeon.choose_kit(0) and game.dungeon.phase=="combat","pack enter dungeon")
	for foe in game.zombies:foe.health=0
	game.dungeon.tick(0.01);check(game.dungeon.rewards.size()==3,"pack dungeon reward")
	check(game.dungeon.choose_reward(1) and game.dungeon.phase=="portal","pack reward claim")
	check(game.save_game(false) and game.load_game() and game.dungeon.phase=="portal","pack dungeon persistence")
	var outfile=FileAccess.open("/tmp/packaged11-results.json",FileAccess.WRITE);outfile.store_string(JSON.stringify({"checks":checks,"failures":failures,"renderer":DisplayServer.get_name()}));outfile.close()
	print("PACKAGED11 ",checks," checks, ",failures," failures");game.queue_free();await process_frame;quit(1 if failures else 0)
