extends "res://tests/test_ui_31.gd"
func run()->void:
	test_dir="/tmp/homeward-ui31-perf-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame();game.start_profile(1,false,"冷开性能");game.expedition.credits=1900000000;await frame()
	var gun:Dictionary=stored("awm",0);gun.attachments=fixture_entry("awm_dragon",true,true).attachments.duplicate(true)
	var ui=game.hud.base_ui;var results:Dictionary={}
	for wear in [.001,.7]:
		var instance:Dictionary=game.expedition.skins._new_instance("awm_dragon","dragon",wear,"fixture");game.apply_skin(str(gun.uid),str(instance.uid));await frame();ui.skin_ui.series="awm_dragon";ui.skin_ui.variant="dragon";ui.skin_ui.gun_uid=str(gun.uid);ui.skin_ui.skin_uid=str(instance.uid);ui.tab="home";game.hud._rebuild_panel();await frame();WeaponAssets.reset_cache()
		var started:int=Time.get_ticks_usec();ui.tab="skins";game.hud._rebuild_panel();var ms:float=(Time.get_ticks_usec()-started)/1000.0
		results[str(wear)]={"cold_synchronous_build_ms":ms,"cache":WeaponAssets.stats()};check(WeaponAssets.stats().parts==9,"nine parts only despite eight thumbnails");await frame();bounds("cold collection")
		started=Time.get_ticks_usec();game.hud._rebuild_panel();results[str(wear)].warm_synchronous_build_ms=(Time.get_ticks_usec()-started)/1000.0;await frame()
		var timings:Array=[]
		for variant_id in ["red","orange","yellow","green","cyan","blue","violet"]:
			started=Time.get_ticks_usec();ui.skin_ui.variant=variant_id;game.hud._rebuild_panel();timings.append((Time.get_ticks_usec()-started)/1000.0);await frame()
		results[str(wear)].seven_colors_first_switch_ms=timings
	# Prove the RGB fast path is identical to the prior no-tint loop, including alpha threshold.
	var entry:Dictionary=fixture_entry("scar_prism",true,false)
	var source:Image=WeaponAssets._normalize_body(WeaponAssets._body_source(entry.weapon_skin,"side"),720)
	var original:PackedByteArray=source.get_data();var expected:PackedByteArray=original.duplicate()
	for i in range(3,expected.size(),4):
		if expected[i]<20:expected[i]=0
	check(WeaponAssets._finish(source,entry,0,false).get_data()==expected,"hidden unmodified fast path preserves exact RGB and cleaned alpha")
	var warm:Dictionary=fixture_entry("awm_dragon",true,true);WeaponAssets.prepare(warm)
	var prepared:int=WeaponAssets.preparation_count;var then:int=Time.get_ticks_usec()
	for n in range(1000):WeaponAssets.prepare(warm)
	results.warm_1000_prepare_calls_ms=(Time.get_ticks_usec()-then)/1000.0
	check(WeaponAssets.preparation_count==prepared,"1000 warm prepares do not rebuild")
	print("UI31_PERF_OK ",checks," ",JSON.stringify(results))
	var file=FileAccess.open(test_dir+"/performance.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failed else 0)
