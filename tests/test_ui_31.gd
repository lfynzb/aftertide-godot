extends "res://tests/test_ui_30.gd"
const HeldWeaponArt=preload("res://scripts/held_weapon_art.gd")
var metrics:Dictionary={}
var screenshot_paths:Array=[]
var guns:Dictionary={}
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failed=true;push_error("UI31 FAIL: "+label)
func capture(label:String)->void:
	if not visual:return
	root.warp_mouse(Vector2(8,8));game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	await create_timer(.12).timeout;await RenderingServer.frame_post_draw
	var path:String="res://screenshots/31_"+label+"_%d.png"%root.size.x
	root.get_texture().get_image().save_png(path);screenshot_paths.append(path)
func fixture_entry(series_id:String,hidden:bool,modified:bool)->Dictionary:
	var definition:Dictionary=SkinCollection.series_defs()[series_id]
	var variant_id:String=str(definition.hidden_variant) if hidden else "cyan" if series_id!="akm_vulcan" else "orange"
	var entry:Dictionary={"id":definition.weapon_id,"rarity":0,"attachments":{},"weapon_skin":SkinCollection.preview_skin(series_id,variant_id,.001)}
	if modified:
		for id in GameCatalog.items():
			var data:Dictionary=GameCatalog.items()[id]
			if data.get("kind","")=="attachment" and GameCatalog.compatible_attachment(entry,id):
				var slot:String=str(data.slot)
				if not entry.attachments.has(slot) or GameCatalog.attachment_tier(id)>=GameCatalog.attachment_tier(entry.attachments[slot]):entry.attachments[slot]=id
	return entry
func run()->void:
	test_dir="/tmp/homeward-ui31-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await frame()
	check(game.hud.panel_name=="intro","profile menu retained");check(click("ProfileNew_1"),"actual new isolated profile");await frame();game.expedition.credits=1900000000
	var ui=game.hud.base_ui
	check(SkinCollection.series_defs().size()==3,"three independent series")
	game.authenticate_test_access("aftertide-dev");var codes:Array=game.skin_redemption_codes();check(codes.size()==24,"twenty-four authenticated codes")
	for series_id in SkinCollection.series_defs():
		var definition:Dictionary=SkinCollection.series_defs()[series_id];var gun:Dictionary=stored(str(definition.weapon_id),0);guns[series_id]=str(gun.uid)
		check(SkinCollection.series_for_weapon(str(gun.id))==series_id,"gun-to-series metadata "+series_id)
		for code in codes:
			if code.series==series_id and code.variant==definition.hidden_variant:
				var result:Dictionary=game.redeem_skin_code(str(code.code));check(result.ok,"redeem hidden "+series_id)
		var hidden:Dictionary=game.expedition.skin_inventory(series_id)[0];game.apply_skin(str(gun.uid),str(hidden.uid))
		ui.skin_ui.series=series_id;ui.skin_ui.variant=str(definition.hidden_variant);ui.skin_ui.gun_uid=str(gun.uid);ui.skin_ui.skin_uid=str(hidden.uid)
		await nav("skins");check(ui.skin_ui.selected_variant_buttons.size()==8,"eight variants "+series_id);check(ui.skin_ui.preview.animated,"large preview animated")
		for preview in game.hud.modal.find_children("*","Control",true,false):
			if preview is WeaponPreview and preview!=ui.skin_ui.preview:check(not preview.animated and preview.entry.get("attachments",{}).is_empty(),"static bare thumbnails "+series_id)
		await sizes("collection_"+series_id)
		check(click("RemoveSelectedSkin"),"remove appearance button "+series_id);await frame();check(GameCatalog.weapon_skin(game.expedition._find(game.state,str(gun.uid))).is_empty(),"removed actual snapshot")
		check(click("ApplySelectedSkin"),"apply appearance button "+series_id);await frame();check(GameCatalog.weapon_skin(game.expedition._find(game.state,str(gun.uid))).variant==definition.hidden_variant,"applied correct hidden")
		ui.gunsmith_ui.gun_uid=str(gun.uid);await nav("gunsmith");check(ui.gunsmith_ui.preview.slot_buttons.size()==9,"nine mount cards "+series_id)
		var full:Dictionary=fixture_entry(series_id,true,true)
		for slot in full.attachments:
			var attachment:Dictionary=stored(str(full.attachments[slot]),3)
			check(click("GunsmithSlot_"+slot),"actual slot selection "+series_id+slot);await frame()
			ui.gunsmith_ui.candidate_uid=str(attachment.uid);game.hud.rebuild_current_panel();await frame()
			check(click("GunsmithInstall"),"actual fit button "+series_id+slot);await frame()
			check(game.expedition._find(game.state,str(gun.uid)).attachments.get(slot,"")==full.attachments[slot],"attachment persisted "+series_id+slot)
		await sizes("gunsmith_"+series_id)
		check(press("皮肤外观"),"gunsmith routes correct series "+series_id);await frame();check(ui.skin_ui.series==series_id,"no hardcoded two-series routing")
		for is_hidden in [false,true]:
			for modified in [false,true]:
				var entry:Dictionary=fixture_entry(series_id,is_hidden,modified)
				SkinArt.prepare(entry);HeldWeaponArt.prepare(entry)
				for view in ["side","top"]:
					var model:Dictionary=WeaponAssets.model(entry,view);check(model.get("texture")!=null,"independent "+view+series_id)
					check(model.parts.size()==(9 if modified else 0),"theme component count "+view+series_id)
				check(WeaponAssets.model(entry).texture!=WeaponAssets.model(entry,"top").texture,"held is independent overhead asset")
				if modified:
					for view in ["side","top"]:check(WeaponTemplates.rect(entry,"muzzle",view).end.x>=WeaponTemplates.rect(entry,"barrel",view).position.x,"muzzle overlaps barrel "+view)
				var count:int=WeaponAssets.preparation_count
				for n in range(100):WeaponAssets.prepare(entry);WeaponAssets.prepare(entry,"top")
				check(count==WeaponAssets.preparation_count,"warm repeated model lookup does not prepare")
	# Forced pity remains an actual button draw, with independent old pools untouched.
	ui.skin_ui.series="awm_dragon";await nav("skin_pool");game.expedition.skins.pools.awm_dragon.since_skin=79;game.expedition.skins.pools.akm_vulcan.since_skin=17;game.expedition.skins.pools.scar_prism.since_skin=23;game.hud.rebuild_current_panel();await frame()
	var credits:int=game.expedition.credits;check(click("SkinDraw_10"),"actual AWM ten draw");await frame()
	check(game.expedition.credits==credits-10000000 and ui.skin_ui.last_rewards.size()==10,"ten actual rewards and exact cost")
	check(game.expedition.skins.pools.akm_vulcan.since_skin==17 and game.expedition.skins.pools.scar_prism.since_skin==23,"AWM pity leaves both old pools intact")
	check(texts("三个系列") and texts("1%") and texts("0.125%"),"three-pool probabilities displayed")
	for card in game.hud.modal.find_children("*","Control",true,false):
		if card is WeaponPreview and not card.animated:check(card.entry.get("attachments",{}).is_empty(),"draw reward thumbnails never inherit mounted parts")
	await sizes("awm_pool_results")
	game.expedition.credits=0;game.hud.rebuild_current_panel();await frame();check(node("SkinDraw_1").disabled and node("SkinDraw_10").disabled,"zero coins disables execution only");check(click("SkinSeries_akm_vulcan"),"series switch stays available at zero balance");await frame();game.expedition.credits=credits
	# Cold opening a full nine-part collection only prepares parts for the main view.
	ui.skin_ui.series="awm_dragon";ui.skin_ui.variant="dragon";ui.skin_ui.gun_uid=guns.awm_dragon;game.open_base_panel("home");await frame();WeaponAssets.reset_cache()
	var started:int=Time.get_ticks_usec();check(click("BaseNav_skins"),"cold full-nine collection click");await frame();metrics.cold_collection_to_ready_ms=(Time.get_ticks_usec()-started)/1000.0
	metrics.cold_collection_cache=WeaponAssets.stats();check(WeaponAssets.stats().parts==9,"eight thumbnails do not multiply attachment preparation")
	started=Time.get_ticks_usec();game.hud._rebuild_panel();metrics.warm_collection_sync_ms=(Time.get_ticks_usec()-started)/1000.0;await frame()
	if visual:
		game.apply_user_settings({"ui_scale":1.1,"window_size":Vector2i(1440,900),"fullscreen":false});await frame();bounds("collection scale110");await capture("collection_scale110")
		await nav("skin_pool");game.hud.notify("十连实际结果已入仓，三个系列独立累计。");await frame();bounds("pool scale110 with status");await capture("pool_scale110")
		game.apply_user_settings({"ui_scale":1.0,"window_size":Vector2i(1440,900),"fullscreen":false});await frame()
	game.save_game();var saved:Dictionary=game.expedition.skins.serialize();game.load_game();await frame();check(game.expedition.skins.serialize()==saved,"all three collections and pity persist")
	metrics.checks=checks;metrics.failed=failed;metrics.screenshots=screenshot_paths
	var report=FileAccess.open(test_dir+"/ui31.json",FileAccess.WRITE);report.store_string(JSON.stringify(metrics,"  "));report.close()
	print("UI31_",("FAIL" if failed else "OK")," ",checks," checks ",JSON.stringify(metrics))
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failed else 0)
