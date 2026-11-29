extends "res://tests/test_ui_32.gd"
func run()->void:
	test_dir="/tmp/homeward-ui32-final-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame();game.start_profile(1,false,"最终界面验证");game.expedition.credits=10000000;game.buy_loadout("blue_3");await frame()
	var skins_only:bool=OS.get_cmdline_user_args().has("--skins-only")
	if not skins_only:
		game.raid_report={"success":true,"map":"dam","tier":"normal","kills":12,"duration":180,"entry_value_known":true,"entry_value":20000,"carried_value":45000,"entry_fee":1000,"net_value":24000}
		game.hud.close_panels();game.hud.toggle_panel("settlement");await frame();await sizes("settlement_success_final")
		for slot in game.hud.equipment_targets:check(game.hud.equipment_targets[slot].get_global_rect().end.y<=game.hud.equipment_scroll.get_global_rect().end.y+1,"all seven equipped cards first-screen "+slot)
		check(game.hud.inventory_grid.custom_minimum_size.y<=game.hud.inventory_grid.get_parent().size.y+1,"default backpack and rig fully visible")
		game.expedition.history=[{"success":true,"map_name":"旧局","net_value":99999999},{"success":true,"map_name":"新局","entry_value_known":true,"entry_value":20000,"carried_value":45000,"entry_fee":1000,"net_value":24000}]
		await nav("history");check(texts("旧局未记录") and texts("已记录净收益 · 1局") and texts("2.4万金币"),"history ignores unknown legacy net");await sizes("history_known_legacy")
	# The actual skin pages exercise the renderer's shared anchors at each desktop size.
	for series in SkinCollection.series_defs():
		var definition:Dictionary=SkinCollection.series_defs()[series];var gun:Dictionary=stored(str(definition.weapon_id),0);gun.attachments=fixture_entry(series,true,true).attachments
		var skin:Dictionary=game.expedition.skins._new_instance(series,str(definition.hidden_variant),.001,"fixture");game.apply_skin(str(gun.uid),str(skin.uid));await frame()
		game.hud.base_ui.skin_ui.series=series;game.hud.base_ui.skin_ui.variant=str(definition.hidden_variant);game.hud.base_ui.skin_ui.gun_uid=str(gun.uid);game.hud.base_ui.skin_ui.skin_uid=str(skin.uid)
		await nav("skins");await sizes("skin_"+series)
		game.hud.base_ui.gunsmith_ui.gun_uid=str(gun.uid);await nav("gunsmith");await sizes("gunsmith_"+series)
		var preview=game.hud.base_ui.gunsmith_ui.preview;var area:=Rect2(20,74,preview.size.x-40,preview.size.y-148)
		var anchors:Dictionary=SkinArt.attachment_anchors(area,preview.entry)
		for slot in anchors:check(area.grow(1).has_point(anchors[slot]),"all mounted preview anchors fit "+series+slot)
	if not skins_only:
		game.apply_user_settings({"ui_scale":1.1,"window_size":Vector2i(1440,900),"fullscreen":false});await frame();game.hud.close_panels();game.hud.toggle_panel("settlement");await frame();bounds("settlement110");await capture("settlement_scale110")
	print("UI32_FINAL_",("FAIL" if failed else "OK")," ",checks," ",JSON.stringify({"checks":checks,"failed":failed,"screenshots":screenshot_paths,"save_isolation":test_dir}))
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failed else 0)
