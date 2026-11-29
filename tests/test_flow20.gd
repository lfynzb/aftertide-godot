extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
var test_dir:String=""
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1;records.append({"label":label,"ok":ok})
	if not ok:failures+=1;push_error("FLOW20: "+label)
func plain(value):return JSON.parse_string(JSON.stringify(value))
func write_json(path:String,value):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(value));file.close()
func capture(name:String):
	if DisplayServer.get_name()=="headless":return
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.hide()
	game.hud.refresh(1);await create_timer(0.2).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/homeward20-packaged-"+name+".png")
func run():
	test_dir="/tmp/homeward20-flow-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()];DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir;root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	await process_frame
	check(str(ProjectSettings.get_setting("application/config/version"))=="2.0.0","version is 2.0.0")
	check(game.hud.panel_name=="intro" and not game.tutorial_active(),"new launch shows menu without forced training")
	await capture("main")
	write_json(test_dir+"/classic.json",{"version":10,"mode":"classic","state":{"health":91}});write_json(test_dir+"/dungeon.json",{"version":10,"mode":"dungeon","dungeon":{"marker":"retained"}})
	var classic_bytes:String=FileAccess.get_file_as_string(test_dir+"/classic.json");var dungeon_bytes:String=FileAccess.get_file_as_string(test_dir+"/dungeon.json")
	game.start_mode("classic",true);game.start_dungeon(true)
	check(not game.session_started and FileAccess.get_file_as_string(test_dir+"/classic.json")==classic_bytes and FileAccess.get_file_as_string(test_dir+"/dungeon.json")==dungeon_bytes,"locked modes reject entry without touching existing files")
	game.open_training_menu();game.start_tutorial();check(not game.tutorial_active() and game.hud.panel_name=="intro","training unavailable from main menu")
	write_json(game._coin_setting_path(),{"starting_coins":2000000000})
	game.start_mode("extraction",false)
	check(game.expedition.credits==300000,"old coin editor presets cannot fund new formal accounts")
	game.expedition.credits=1500000000
	for station in game.expedition.station_defs():game.expedition.stations[station]=true
	game.buy_loadout("blue_3");game.state.skills={"health":20,"stamina":5,"speed":4,"recovery":3};game.state.level=37;game.state.xp=81;game.state.skill_points=8;game.rest_at_base()
	game.expedition.collection_log.stellar_heart={"count":2,"first_raid":3,"tier":"black"};game.expedition.collection_discoveries.stellar_heart={"count":5,"first_raid":1,"tier":"black"}
	game.save_game(false)
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));old.version=10;old.game_version="1.2.2"
	write_json(game.save_path,old);var old_bytes:String=FileAccess.get_file_as_string(game.save_path)
	var original_inventory=plain(game.state.inventory);var original_warehouse=plain(game.expedition.warehouse);var coins:int=game.expedition.credits
	DirAccess.make_dir_recursive_absolute(game.save_path+".pre20.bak.tmp")
	check(not game.load_game() and FileAccess.get_file_as_string(game.save_path)==old_bytes and not FileAccess.file_exists(game.save_path+".pre20.bak"),"blocked backup prevents migration and preserves old bytes")
	DirAccess.remove_absolute(game.save_path+".pre20.bak.tmp")
	check(game.load_game(),"1.2.2 extraction save loads into 2.0")
	check(FileAccess.get_file_as_string(game.save_path+".pre20.bak")==old_bytes,"old save backup is byte-identical")
	check(int(JSON.parse_string(FileAccess.get_file_as_string(game.save_path)).version)==11,"migration publishes format eleven")
	check(plain(game.state.inventory)==original_inventory and plain(game.expedition.warehouse)==original_warehouse and game.expedition.credits==coins,"rebalance keeps exact old physical items warehouse and money")
	check(game.state.max_health()==300 and game.state.level==37 and game.state.skill_points==8 and game.expedition.collection_log.stellar_heart.count==2 and game.expedition.collection_discoveries.stellar_heart.count==5,"growth and both collection ledgers retained")
	game.open_base_panel("home");game.open_training_menu()
	check(game.hud.panel_name=="training_menu","training center accessible from extraction base")
	var training_state=plain(game.state.serialize());var training_economy=plain(game.expedition.serialize())
	game.start_tutorial();check(game.tutorial_active() and game.world.zone_id=="training","physical tutorial still starts in separate safe map")
	game.skip_tutorial();check(plain(game.state.serialize())==training_state and plain(game.expedition.serialize())==training_economy,"tutorial restores formal growth and all possessions")
	game.close_training_menu();game.open_base_panel("home");game.save_game(false)
	var saved_before_failure:String=FileAccess.get_file_as_string(game.save_path)
	game.expedition.credits+=123;DirAccess.make_dir_recursive_absolute(game.save_path+".tmp")
	game.show_mode_menu();check(game.hud.panel_name=="base","save failure prevents navigation away from unsaved formal session")
	game.authenticate_test_access("aftertide-dev");game.open_test_sandbox()
	check(not game.test_sandbox_active() and game.expedition.credits==coins+123 and FileAccess.get_file_as_string(game.save_path)==saved_before_failure,"save failure rejects test startup and preserves unsaved formal progress")
	DirAccess.remove_absolute(game.save_path+".tmp");game.expedition.credits=coins;game.test_lab.lock();game.save_game(false)
	var formal_bytes:String=FileAccess.get_file_as_string(game.save_path);var formal_state=plain(game.state.serialize());var formal_bank=plain(game.expedition.serialize());var formal_zone=plain(game._snapshot_zone());var rng_state:int=game.rng.state
	game.show_mode_menu();game.hud.toggle_panel("coin_editor")
	check(not game.test_access_granted() and not game.test_sandbox_active(),"test access starts locked")
	check(not game.authenticate_test_access("wrong") and not game.authenticate_test_access("08230"),"incorrect passwords rejected")
	game.apply_coin_edit(1);game.open_test_sandbox()
	check(game.expedition.credits==coins and not game.test_sandbox_active() and FileAccess.get_file_as_string(game.save_path)==formal_bytes,"unauthenticated edit cannot create sandbox or alter formal account")
	await capture("password")
	check(game.authenticate_test_access("aftertide-dev") and game.test_access_granted(),"exact password authorizes temporary test tools")
	game.apply_coin_edit(1);check(game.expedition.credits==coins and not game.test_sandbox_active(),"password alone cannot edit a formal account")
	game.open_test_sandbox();check(game.test_sandbox_active() and game.game_mode=="extraction" and game.world.zone_id=="base","authorized action starts isolated test base")
	check(game.state.get_equipped("weapon").id=="mosin" and game.state.get_equipped("secondary").id==GameCatalog.BEST_SNIPER_ID,"test set equips the Mosin and Barrett")
	check(game.state.max_health()==300 and game.state.health==300 and game.expedition.credits==2000000000,"test operator has capped growth and temporary funds")
	for slot in game.state.equipped:
		var item:Dictionary=game.state.get_equipped(slot)
		check(not item.is_empty() and int(item.upgrade)==100 and GameCatalog.quality_tier(item)==6,"level100 rainbow test gear "+slot)
		check(item.affixes.size()==5 and item.affixes.all(func(affix):return int(affix.rarity)==5 and is_equal_approx(float(affix.value),float(game.test_lab._best_affix(str(affix.id)).value))),"all five host affixes have maximum red values "+slot)
		var ids:Array=[]
		for chip in GameCatalog.installed_plugins(item):
			check(not str(chip.id) in ids and GameCatalog.plugin_group(chip)==GameCatalog.equipment_group(item),"unique compatible chip "+slot+"/"+str(chip.id));ids.append(str(chip.id))
			check(GameCatalog.quality_tier(chip)==6 and chip.plugin_affixes.size()==7 and chip.plugin_affixes.all(func(affix):return int(affix.rarity)==5 and is_equal_approx(float(affix.value),float(game.test_lab._best_affix(str(affix.id)).value))),"rainbow chip carries seven max red affixes "+str(chip.id))
		check(ids.size()<=5 and ids.size()>=3,"legal installed chip count "+slot)
		if slot in ["weapon","secondary"]:
			check(item.attachments.size()==5 and int(item.ammo)==int(GameCatalog.weapon_stats(item).magazine) and item.ammo_rarity==5,"full compatible attachments and loaded red ammunition "+slot)
	game.open_base_panel("loadout");await capture("test_loadout")
	check(game.apply_coin_edit(123456).contains("123456") and game.expedition.credits==123456,"coin editing affects temporary account only")
	game.apply_coin_edit(2000000000);game.save_game();check(FileAccess.get_file_as_string(game.save_path)==formal_bytes,"manual save never writes test loadout")
	check(not game.load_game(),"formal load blocked while testing")
	game.start_mode("extraction",false);check(game.test_sandbox_active(),"new formal game cannot leak test state")
	game.deploy_raid("hell","black");game.hud.close_panels();game.paused=false;game.focus_paused=false
	check(game.in_raid and game.world.zone_id=="hell","temporary full-power set can deploy to real battlefield")
	game.operators.activate();game.save_game(false);game.return_after_death("测试结束")
	check(FileAccess.get_file_as_string(game.save_path)==formal_bytes,"deployment skills death and battle history never reach formal save")
	game.open_training_menu();check(not game.tutorial_active(),"cannot nest training writes inside sandbox")
	check(game._prepare_exit() and FileAccess.get_file_as_string(game.save_path)==formal_bytes,"quitting test session requires no game save")
	game.exit_test_sandbox()
	check(not game.test_sandbox_active() and not game.test_access_granted(),"exit destroys test authentication and session")
	check(plain(game.state.serialize())==formal_state and plain(game.expedition.serialize())==formal_bank,"exit restores exact formal inventory progression economy and history")
	check(plain(game._snapshot_zone())==formal_zone and game.rng.state==rng_state,"exit restores world and random generator state")
	check(FileAccess.get_file_as_string(game.save_path)==formal_bytes and FileAccess.get_file_as_string(test_dir+"/classic.json")==classic_bytes and FileAccess.get_file_as_string(test_dir+"/dungeon.json")==dungeon_bytes,"all three formal mode files unchanged by testing")
	var prefs:Dictionary=game.settings_snapshot();var difficulty:Dictionary=game.difficulty.duplicate(true)
	var malformed:Dictionary=game.user_preferences.normalize({"window_size":[{},null],"brightness":"bad","ui_scale":INF,"fullscreen":"yes"})
	check(malformed.window_size==Vector2i(1280,800) and malformed.brightness==1.0 and malformed.ui_scale==1.0 and not malformed.fullscreen,"malformed display preferences fall back safely")
	var changed:Dictionary=prefs.duplicate(true);changed.brightness=0.75;changed.ui_scale=1.1;changed.master_volume=0.3;changed.window_size=Vector2i(1280,800);changed.vsync=false
	game.apply_user_settings(changed)
	check(game.settings_snapshot().brightness==0.75 and game.settings_snapshot().ui_scale==1.1 and game.settings_snapshot().master_volume==0.3,"display and audio settings apply real values")
	check(root.content_scale_size==Vector2i(1309,818) and is_instance_valid(game.user_preferences.overlay) and game.user_preferences.overlay.visible,"interface size and brightness affect actual viewport")
	check(game.difficulty==difficulty and FileAccess.get_file_as_string(game.save_path)==formal_bytes,"presentation settings do not change difficulty or progression")
	var persisted:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.user_preferences.settings_path()))
	check(int(persisted.window_size[0])==1280 and int(persisted.window_size[1])==800 and is_equal_approx(float(persisted.brightness),0.75),"presentation settings persist in a separate file")
	DirAccess.make_dir_recursive_absolute(game.user_preferences.settings_path()+".tmp")
	game.reset_user_settings();check(game.settings_snapshot().brightness==0.75,"failed settings write preserves current preferences")
	DirAccess.remove_absolute(game.user_preferences.settings_path()+".tmp")
	game.reset_user_settings();check(game.settings_snapshot().brightness==1.0 and game.settings_snapshot().ui_scale==1.0,"restore defaults works")
	var rainbow_count:int=0;var globals:Array=[]
	for id in GameCatalog.collectible_defs():
		var data:Dictionary=GameCatalog.collectible_defs()[id]
		if int(data.rarity)==6:
			rainbow_count+=1
			if data.zone=="all":globals.append(id)
	check(rainbow_count==8 and globals.size()==4,"codex contains eight rainbow items including four global memes")
	for id in ["meme_nailong","meme_dolphin_lulu","meme_kunkun","meme_blade_shield"]:check(id in globals,"global rainbow registry "+id)
	for id in globals:check(is_equal_approx(float(GameCatalog.item_value(game.state._entry(id,1,6))),float(GameCatalog.collectible_defs()[id].value)),"global collectible sale honors catalog price "+str(id))
	check(not GameCatalog.collectible_defs().has("red_packet_88") and not GameCatalog.collectible_defs().has("rainbow_packet_648"),"retired packets remain absent")
	game.open_base_panel("collection");game.hud.base_ui._set_collection_quality(6);await capture("rainbow_codex")
	var results:Dictionary={"version":"2.0.0","checks":checks,"failures":failures,"renderer":DisplayServer.get_name(),"test_directory":test_dir,"records":records}
	write_json("/tmp/flow20-results.json",results);print("FLOW20 ",checks," checks, ",failures," failures")
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(1 if failures else 0)
