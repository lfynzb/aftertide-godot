extends "res://tests/test_ui_30.gd"
func run()->void:
	test_dir="/tmp/homeward-ui30-final-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	game.start_profile(1,false,"灯塔小队");game.expedition.credits=1800000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame();var ui=game.hud.base_ui
	var ak:Dictionary=stored("akm");var scar:Dictionary=stored("scar_h")
	var halo:Dictionary=game.expedition.skins._new_instance("akm_vulcan","halo",.001,"fixture");var diamond:Dictionary=game.expedition.skins._new_instance("scar_prism","diamond",.001,"fixture");var worn:Dictionary=game.expedition.skins._new_instance("scar_prism","diamond",.923,"fixture")
	game.apply_skin(str(ak.uid),str(halo.uid));game.apply_skin(str(scar.uid),str(diamond.uid))
	var parts:Dictionary={}
	for id in state_catalog_keys():
		var data:Dictionary=game.state.catalog[id]
		if data.get("kind","")=="attachment" and GameCatalog.compatible_attachment(ak,id):
			var slot:String=str(data.slot)
			if not parts.has(slot) or GameCatalog.attachment_tier(id)>GameCatalog.attachment_tier(str(parts[slot])):parts[slot]=id
	for slot in parts:
		var part:Dictionary=stored(str(parts[slot]),3);game.install_gunsmith_attachment(str(ak.uid),str(part.uid))
	ui.gunsmith_ui.gun_uid=str(ak.uid);await nav("gunsmith");check(ui.gunsmith_ui.preview.slot_buttons.size()==9,"final drawing keeps all nine mounted slot cards")
	for dims in [Vector2i(1280,800),Vector2i(1440,900)]:
		root.size=dims;await frame();bounds("final gunsmith");await capture("gunsmith_final")
	ui.skin_ui.series="scar_prism";ui.skin_ui.variant="diamond";ui.skin_ui.skin_uid=str(diamond.uid);ui.skin_ui.gun_uid=str(scar.uid);await nav("skins")
	for dims in [Vector2i(1280,800),Vector2i(1440,900)]:
		root.size=dims;await frame();bounds("new diamond");await capture("skin_diamond_new")
	ui.skin_ui.skin_uid=str(worn.uid);game.hud.rebuild_current_panel();await frame();check(texts("0.923"),"final preview displays actual worn serial");await capture("skin_diamond_worn")
	await nav("skin_pool");game.expedition.skins.pools.scar_prism.since_skin=79;ui.skin_ui._draw(10);await frame();check(ui.skin_ui.last_rewards.size()==10 and texts("最近一次结果 / SCAR"),"draw results name their actual series")
	var settings:Dictionary=game.settings_snapshot();settings.ui_scale=1.1;game.apply_user_settings(settings);await frame();bounds("pool at maximum scale");await capture("pool_final_110")
	await nav("settings");check(texts("皮肤兑换 / 存档 1 · 灯塔小队"),"redemption clearly identifies target profile");bounds("settings at maximum scale");await capture("settings_final_110")
	print("UI30_FINAL_%s: %d checks"%["FAILED" if failed else "OK",checks])
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if failed else 0)
