extends "res://tests/test_ui_11.gd"
var results:Dictionary={}
func measure(name:String,action:Callable)->void:
	var start:int=Time.get_ticks_usec();action.call();game.hud.refresh(0.3)
	await process_frame;await process_frame;await process_frame;await RenderingServer.frame_post_draw
	results[name]={"three_frame_ms":(Time.get_ticks_usec()-start)/1000.0,"cached_textures":SkinArt._textures.size()}
	await process_frame
func run()->void:
	test_dir="/tmp/homeward-skin-ui-perf-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	var started:String=game.start_profile(1,false,"性能样本");print("STARTED=",started," PANEL=",game.hud.panel_name);game.expedition.credits=900000000;stored("akm");stored("scar_h");await frame()
	var ui=game.hud.base_ui
	SkinArt._textures.clear();SkinArt._wear_keys.clear();SkinArt._atlas=null
	await measure("ak_collection_cold",func():ui.skin_ui.series="akm_vulcan";ui.skin_ui.variant="red";ui.navigate("skins"))
	await measure("ak_collection_warm",func():game.hud.rebuild_current_panel())
	await measure("scar_collection_cold",func():ui.skin_ui.series="scar_prism";ui.skin_ui.variant="red";game.hud.rebuild_current_panel())
	await measure("scar_collection_warm",func():game.hud.rebuild_current_panel())
	for variant in ["red","orange","yellow","green","cyan","blue","violet","diamond"]:
		await measure("switch_"+variant,func():ui.skin_ui.variant=variant;game.hud.rebuild_current_panel())
	ui.navigate("skin_pool");await frame();game.expedition.skins.pools.scar_prism.since_skin=79
	await measure("ten_draw_first",func():ui.skin_ui._draw(10))
	await measure("ten_results_warm",func():game.hud.rebuild_current_panel())
	root.get_texture().get_image().save_png("res://screenshots/30_perf_preview.png")
	print("SKIN_UI_PERFORMANCE "+JSON.stringify(results))
	var output=FileAccess.open("/tmp/skin-ui30-performance.json",FileAccess.WRITE);output.store_string(JSON.stringify(results,"  "));output.close()
	await create_timer(0.1).timeout;game.queue_free();await process_frame;await process_frame;quit()
