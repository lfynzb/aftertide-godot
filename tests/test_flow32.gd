extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
var test_dir:String=""
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1;records.append({"ok":ok,"label":label})
	if not ok:failures+=1;push_error("FLOW32 "+label)
func plain(v):return JSON.parse_string(JSON.stringify(v))
func write_json(path:String,data):
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(data));f.close()
func capture(name:String):
	if DisplayServer.get_name()=="headless":return
	game.hud.refresh(.1);await create_timer(.2).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/homeward32-packaged-"+name+".png")
func run():
	test_dir="/tmp/homeward32-flow-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.tutorial.set_process(false);await process_frame
	check(str(ProjectSettings.get_setting("application/config/version"))=="3.2.0","version 3.2.0")
	check(game.profile_slots().size()==3 and game.profile_slots().all(func(r):return not r.exists),"three empty profile slots")
	await capture("menu")
	for slot in range(1,4):
		check(game.start_profile(slot,false,"旅程测试%d"%slot)=="","create slot %d"%slot)
		game.expedition.credits=100000000+slot;game.state.level=10+slot;game.save_game(false)
		check(game.save_path==test_dir+"/extraction"+("" if slot==1 else "_slot%d"%slot)+".json","independent save path %d"%slot)
	check(game.profile_slots().all(func(r):return r.exists and r.valid),"all slots filled and readable")
	for slot in range(1,4):
		check(game.start_profile(slot,true)=="" and game.expedition.credits==100000000+slot and game.state.level==10+slot,"load isolated career %d"%slot)
	game.rename_profile(2,"新命名\n二号")
	check(game.profile_slots()[1].name=="新命名 二号","rename inactive slot without switching")
	game.start_profile(1,true)
	var second_bytes:String=FileAccess.get_file_as_string(game.profiles.path(2));var third_bytes:String=FileAccess.get_file_as_string(game.profiles.path(3))
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));old.version=11;old.game_version="2.0.0";old.erase("profile");old.erase("currency_version");old.expedition.erase("currency_version");write_json(game.save_path,old)
	var old_bytes:String=FileAccess.get_file_as_string(game.save_path)
	check(game.load_game() and FileAccess.get_file_as_string(game.save_path+".pre30.bak")==old_bytes,"2.0 slot-one migration retains byte-identical backup")
	check(JSON.parse_string(FileAccess.get_file_as_string(game.save_path)).version==13 and game.state.level==11,"migration preserves level and upgrades format")
	check(FileAccess.get_file_as_string(game.profiles.path(2))==second_bytes and FileAccess.get_file_as_string(game.profiles.path(3))==third_bytes,"migration never edits other slots")
	game.start_profile(2,false,"替换二号")
	check(game.state.level==1 and game.expedition.credits==30000 and FileAccess.get_file_as_string(game.profiles.path(3))==third_bytes,"replacement resets only requested slot")
	var replacement_backups:Array=Array(DirAccess.get_files_at(test_dir)).filter(func(n):return n.begins_with("extraction_slot2.json.replaced_") and n.ends_with(".bak"))
	check(replacement_backups.size()==1 and FileAccess.get_file_as_string(test_dir+"/"+replacement_backups[0])==second_bytes,"replacement keeps exact previous career backup")
	var before:Dictionary=plain(game.state.serialize());var coins:int=game.expedition.credits
	DirAccess.make_dir_recursive_absolute(game.save_path+".tmp")
	check(game.start_profile(3,true)!="" and game.active_profile_slot==2 and game.expedition.credits==coins and plain(game.state.serialize())==before,"save failure blocks profile switch without mutation")
	DirAccess.remove_absolute(game.save_path+".tmp")
	check(game.start_profile(0,false)!="" and game.start_profile(4,false)!="","invalid profile indices rejected")
	var preserved:String=FileAccess.get_file_as_string(game.profiles.path(3));write_json(game.profiles.path(3),{"version":12,"mode":"extraction","state":{},"expedition":42})
	check(not game.profile_slots()[2].valid and game.start_profile(3,true)!="","malformed nested profile data is marked invalid without crashing")
	var restored_file=FileAccess.open(game.profiles.path(3),FileAccess.WRITE);restored_file.store_string(preserved);restored_file.close()
	game.start_profile(1,true);game.show_mode_menu();game.save_game(false)
	var original_slot1:String=FileAccess.get_file_as_string(game.profiles.path(1));var original_slot3:String=FileAccess.get_file_as_string(game.profiles.path(3))
	DirAccess.make_dir_recursive_absolute(game.profiles.path(3)+".tmp")
	check(game.start_profile(3,false,"失败替换")!="" and game.active_profile_slot==1 and game.hud.panel_name=="intro" and game.state.level==11 and FileAccess.get_file_as_string(game.profiles.path(3))==original_slot3,"failed target publication restores prior career and menu without replacing target")
	DirAccess.remove_absolute(game.profiles.path(3)+".tmp")
	game.start_profile(1,true);game.expedition.credits=2000000000
	check(game.skin_redemption_codes().is_empty(),"skin code list is password gated")
	game.authenticate_test_access("aftertide-dev");var codes:Array=game.skin_redemption_codes()
	check(codes.size()==24,"authenticated code list has three distinct sets of eight")
	var code:String="AK30-HALO-VULCAN"
	var reward:Dictionary=game.redeem_skin_code(code)
	check(reward.ok and reward.instance.hidden and reward.instance.wear>=.001 and reward.instance.wear<=.5,"formal redemption yields correct hidden finish and limited wear")
	check(not game.redeem_skin_code(code).ok and game.expedition.skin_inventory().size()==1,"code can only be used once per career")
	game.start_profile(2,true);check(game.redeem_skin_code(code).ok,"same code independently usable in second career")
	check(game.expedition.skin_inventory().size()==1,"skin collections do not combine across slots")
	game.start_profile(1,true);game.expedition.skins.pools.akm_vulcan.since_skin=79
	var bank:Dictionary=plain(game.expedition.serialize());before=plain(game.state.serialize())
	DirAccess.make_dir_recursive_absolute(game.save_path+".tmp")
	check(not game.draw_skins("akm_vulcan",1).ok and plain(game.expedition.serialize())==bank and plain(game.state.serialize())==before,"failed draw save rolls back money inventory pity and skin instance")
	DirAccess.remove_absolute(game.save_path+".tmp")
	var draw:Dictionary=game.draw_skins("akm_vulcan",1)
	check(draw.ok and draw.rewards[0].kind=="skin" and draw.rewards[0].instance.series=="akm_vulcan" and game.expedition.skins.pools.scar_prism.total_pulls==0,"80th AK draw guarantees AK finish without changing SCAR pool")
	check(game.expedition.credits==int(bank.credits)-100000,"single draw costs exact one hundred thousand")
	var value:int=game.expedition.credits;draw=game.draw_skins("scar_prism",10)
	check(draw.ok and draw.rewards.size()==10 and game.expedition.credits==value-1000000,"ten draw resolves exactly ten results and one million cost")
	check(game.expedition.warehouse.any(func(i):return i.id=="ammo_762n"),"ordinary draw rewards arrive in unlimited warehouse")
	game.save_game(false);bank=plain(game.expedition.serialize());game.load_game()
	check(plain(game.expedition.serialize())==bank,"skins wear code ledger and both pity counters survive reload")
	var awm:Dictionary=game.state._entry("awm",1,0);game.expedition.warehouse.append(awm)
	var dragon_reward:Dictionary=game.redeem_skin_code("AW31-DRAGON-DRAGON")
	check(dragon_reward.ok and dragon_reward.instance.hidden,"AWM hidden code redeems into third collection")
	check(game.apply_skin(str(awm.uid),str(dragon_reward.instance.uid)).ok,"AWM hidden applies directly to warehouse gun")
	game.save_game(false);game.load_game()
	check(GameCatalog.weapon_skin(game.expedition._find(game.state,str(awm.uid))).variant=="dragon","AWM physical gun skin survives full save reload")
	game.expedition.skins.pools.awm_dragon.since_skin=79
	var old_ak:Dictionary=game.expedition.skins.pools.akm_vulcan.duplicate(true);var old_scar:Dictionary=game.expedition.skins.pools.scar_prism.duplicate(true)
	var awm_draw:Dictionary=game.draw_skins("awm_dragon",10)
	check(awm_draw.ok and awm_draw.rewards.size()==10 and awm_draw.rewards[0].kind=="skin" and awm_draw.rewards[0].instance.series=="awm_dragon","AWM ten draw begins with independently guaranteed skin")
	check(game.expedition.skins.pools.akm_vulcan==old_ak and game.expedition.skins.pools.scar_prism==old_scar,"AWM never advances either previous pool")
	check(game.expedition.warehouse.any(func(i):return i.id=="ammo_338"),"AWM misses grant actual 338 caliber ammunition")
	check(FileAccess.file_exists("res://assets/weapons/attachments31.json"),"packaged skin attachment metadata is present")
	var current_awm:Dictionary=game.expedition._find(game.state,str(awm.uid));var compatible:Dictionary={}
	for item_id in game.state.catalog:
		var definition:Dictionary=game.state.catalog[item_id]
		if definition.get("kind","")=="attachment" and GameCatalog.compatible_attachment(current_awm,item_id):compatible[str(definition.slot)]=item_id
	for slot in compatible:
		var part:Dictionary=game.state._entry(str(compatible[slot]),1,3);game.expedition.warehouse.append(part)
		game.install_gunsmith_attachment(str(awm.uid),str(part.uid))
	current_awm=game.expedition._find(game.state,str(awm.uid))
	for view in ["side","top"]:
		var model:Dictionary=WeaponAssets.prepare(current_awm,view)
		check(model.get("texture")!=null and model.get("parts",[]).size()==9,"packaged AWM body and all nine themed parts resolve in "+view)
	game.hud.base_ui.skin_ui.series="awm_dragon";game.hud.base_ui.skin_ui.variant="dragon";game.hud.base_ui.skin_ui.gun_uid=str(awm.uid);game.hud.base_ui.skin_ui.skin_uid=str(dragon_reward.instance.uid)
	game.open_base_panel("skins");await capture("awm")
	for quality in range(6):
		var med:Dictionary=game.state._entry("medkit",2,quality);game.state.inventory.append(med);game.state.auto_sort();game.state.health=20;game.sprinting=false
		game.use_inventory_item(str(med.uid));var progress:Dictionary=game.medicine_progress()
		check(progress.active and is_equal_approx(progress.duration,[4.0,3.0,2.2,1.5,.9,.5][quality]),"medicine cast duration tier%d"%quality)
		game.medicine_action.tick(progress.duration-.01)
		check(game.state.health==20 and game.state.get_item(med.uid).qty==2,"no early healing or consumption tier%d"%quality)
		game.medicine_action.tick(.02)
		check(game.state.health>20 and game.state.get_item(med.uid).qty==1 and not game.medicine_progress().active,"exactly one medicine resolves on completion tier%d"%quality)
	var med:Dictionary=game.state._entry("bandage",4,0);game.state.inventory.append(med);game.state.auto_sort();game.state.health=20
	game.use_inventory_item(med.uid);game.cancel_medicine();check(game.state.get_item(med.uid).qty==4 and game.state.health==20,"manual cancellation never consumes")
	game.use_inventory_item(med.uid);game.sprinting=true;game.medicine_action.tick(.1);game.sprinting=false
	check(not game.medicine_progress().active and game.state.get_item(med.uid).qty==4,"sprinting interrupts without consumption")
	game.use_inventory_item(med.uid);game._reload();check(not game.medicine_progress().active and game.state.get_item(med.uid).qty==4,"reload interrupts without consumption")
	game.use_inventory_item(med.uid);game._attack();check(not game.medicine_progress().active and game.state.get_item(med.uid).qty==4,"fire input interrupts without consumption")
	game.use_inventory_item(med.uid);game.hud.toggle_panel("inventory");var left:float=game.medicine_progress().remaining;game._process(.2)
	check(game.medicine_progress().remaining==left,"paused inventory does not advance medicine timer")
	game.save_game(false);game.load_game();check(not game.medicine_progress().active and game.state.get_item(med.uid).qty==4,"reload during treatment cancels without loss or free heal")
	game.open_base_panel("home");await capture("lobby")
	var prefs:Dictionary=game.settings_snapshot();prefs.music_volume=.2;prefs.sfx_volume=.3;game.apply_user_settings(prefs)
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))),.2) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))),.3),"music and effects sliders drive independent audio buses")
	for zone in ["base","dam","lab","harbor","hell","heaven"]:
		game.audio.set_scene(zone,false);check(game.audio.music_target==zone and game.audio.music_players[game.audio.music_current].playing,"music track loads and plays "+zone)
	game.audio.set_scene("hell",true);check(game.audio.music_target=="boss","boss combat selects separate score")
	game.save_game(false);var formal_state=plain(game.state.serialize());bank=plain(game.expedition.serialize())
	game.show_mode_menu();game.authenticate_test_access("aftertide-dev");game.open_test_sandbox()
	var files:Dictionary={}
	for slot in range(1,4):files[slot]=FileAccess.get_file_as_string(game.profiles.path(slot))
	check(game.start_profile(3,true)!="" and game.test_sandbox_active(),"sandbox cannot switch formal profile")
	check(game.skin_redemption_codes().size()==SkinCollection.variant_count(),"sandbox shows same formal compatible code catalog")
	game.redeem_skin_code("SC30-DIAMOND-PRISM");game.draw_skins("akm_vulcan",10);game.save_game(false)
	game.medicine_action.uid=med.uid;game.medicine_action.duration=.5;game.medicine_action.remaining=.1
	game.exit_test_sandbox();game.medicine_action.tick(1.0)
	check(not game.medicine_progress().active,"unfinished test medicine cannot cross back into formal inventory")
	check(plain(game.state.serialize())==formal_state and plain(game.expedition.serialize())==bank,"sandbox discards skins pity ammo and money and restores career exactly")
	for slot in range(1,4):check(FileAccess.get_file_as_string(game.profiles.path(slot))==files[slot],"sandbox leaves formal file%d unchanged"%slot)
	await capture("profiles")
	var report={"version":"3.2.0","checks":checks,"failures":failures,"renderer":DisplayServer.get_name(),"test_directory":test_dir,"records":records};write_json("/tmp/flow32-results.json",report)
	print("FLOW32 ",checks," checks, ",failures," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if failures else 0)
