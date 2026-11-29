extends SceneTree
var game
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,message:String):
	checks+=1
	if not value:failures+=1;push_error("PACKAGED10 FAIL: "+message)
func run():
	check(str(ProjectSettings.get_setting("application/config/version",""))=="1.0.0","pack contains version 1.0.0")
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward10-packaged-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	check(game.hud.panel_name=="intro","packaged main menu loads")
	game.start_tutorial()
	check(game.tutorial_active() and game.world.zone_id=="training","packaged tutorial and map load")
	check(game.expedition.credits==15000000,"packaged training uses final budget")
	game.skip_tutorial()
	check(not game.session_started and game.hud.panel_name=="intro","skip restores fresh start")
	game.start_mode("extraction",false);game.expedition.credits=15000000
	game.buy_loadout("gold_5")
	check(game.state.get_equipped("weapon").upgrade==20,"preset equips gold gear")
	game.buy_slot_item("barrett_m82","secondary")
	check(game.state.get_equipped("secondary").id=="barrett_m82","Barrett quick purchase loads from pack")
	game.open_base_panel("loadout")
	if DisplayServer.get_name()!="headless":
		game.hud.refresh(1);await create_timer(0.4).timeout;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/homeward10-packaged-loadout.png")
	var before:int=game.expedition.credits
	game.deploy_raid("harbor","black")
	check(game.in_raid and game.world.world_size==Vector2(5800,4600),"packaged expanded harbor deploys")
	check(game.expedition.credits==before-150000,"packaged gate charges exact fee")
	check(game.zombies.filter(func(z):return z.kind=="boss").size()==3,"packaged harbor contains three bosses")
	game.state.add_item("rainbow_packet_648",1,6)
	var rainbow:Dictionary={}
	for item in game.state.inventory:
		if item.id=="rainbow_packet_648":rainbow=item;item.raid_found=game.raid_number
	check(not rainbow.is_empty() and GameCatalog.quality_tier(rainbow)==6,"unique rainbow collectible is present in pack")
	game.raid_relay_active=true;game._finish_extraction()
	check(game.hud.panel_name=="settlement" and game.expedition.collection_log.has("rainbow_packet_648"),"packaged extraction opens grid settlement and codex")
	before=game.expedition.credits;game.sell_selected_items([rainbow.uid])
	check(game.expedition.credits==before+64800000,"packaged sale transfers exact currency")
	check(game.save_game(false) and game.load_game(),"packaged save and load succeed")
	check(game.expedition.credits==before+64800000,"packaged persistent balance correct")
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	await process_frame;await process_frame
	print("PACKAGED10_CHECKS=%d FAILURES=%d"%[checks,failures])
	quit(0 if failures==0 else 1)
