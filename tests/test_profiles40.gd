extends SceneTree
## Profile lifecycle and previous-release imports. All fixtures are disposable.
var game
var checks:int=0
var failures:Array=[]
var folder:String
var previous_folder:String
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("PROFILE40 "+label)
func raw(path:String,data):
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(data if data is String else JSON.stringify(data));f.close()
func read(path:String)->Dictionary:return JSON.parse_string(FileAccess.get_file_as_string(path))
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func signature(items:Array)->Array:
	var result:Array=[]
	for item in items:result.append("%s:%s:%s:%s"%[item.id,item.get("qty",1),item.get("rarity",0),item.get("upgrade",0)])
	result.sort();return result
func frame():
	game.hud.refresh(.25)
	for i in range(3):await process_frame
func spawn():
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game)
	game.profiles.previous_directories_override=PackedStringArray([previous_folder])
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
func release():
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.1).timeout
func run():
	folder=OS.get_temp_dir().path_join("aftertide-profile03-"+str(OS.get_process_id()))
	previous_folder=folder.path_join("previous")
	DirAccess.make_dir_recursive_absolute(previous_folder)
	var starter=SurvivalState.new();starter.reset();starter.set_progression_mode("extraction")
	var bank=ExpeditionState.new();bank.reset(starter)
	var old_state:Dictionary=starter.serialize();old_state.level=99;old_state.xp=123456;old_state.skill_points=50;old_state.skills={"health":20,"stamina":5,"speed":5,"recovery":5}
	check(bank.redeem_skin_code(starter,"AK30-BLUE-VULCAN").ok and bank.redeem_skin_code(starter,"COIN40-200M").ok,"seed old progress fixture")
	var old_bank:Dictionary=bank.serialize();old_bank.credits=900000000
	old_bank.erase("racing_chip_gift_claimed")
	old_bank.warehouse.append({"id":"awm","uid":"old-only-max-weapon","qty":1,"rarity":6,"upgrade":100})
	bank=ExpeditionState.new();starter=SurvivalState.new();starter.reset();starter.set_progression_mode("extraction");bank.reset(starter)
	bank.grant_starter_car(starter)
	var originals:Dictionary={}
	for slot in [1,2,3]:
		var suffix:String="" if slot==1 else "_slot%d"%slot
		var old:Dictionary={"version":13,"game_version":"0.2.%d"%(slot+5),"content_version":42,"currency_version":32,"sale_value_version":1,"mode":"extraction","profile":{"slot":slot,"name":"旧进度%d"%slot},"state":old_state,"expedition":old_bank,"raid":{"active":false,"number":88,"kills":1234},"active_zone":"base"}
		var source := previous_folder.path_join("homebound_extraction_v40_r2"+suffix+".json")
		raw(source,old);originals[source]=FileAccess.get_sha256(source)
	await spawn()
	var slots:Array=game.profile_slots();check(slots.size()==3,"three current-generation slots")
	for slot in [1,2,3]:
		var suffix:String="" if slot==1 else "_slot%d"%slot
		check(game.profiles.path(slot)==folder+"/extraction_v40_r2"+suffix+".json","fresh namespace slot "+str(slot))
		check(slots[slot-1].exists and slots[slot-1].valid and int(slots[slot-1].coins)==900000000,"0.2.%d populates current slot %d"%[slot+5,slot])
		var copied := read(game.profiles.path(slot))
		check(FileAccess.get_sha256(game.profiles.path(slot))==originals[game.profiles.previous_path(slot)],"version import is byte-exact "+str(slot))
		check(not copied.expedition.has("racing_chip_gift_claimed"),"slot preview copies the save without claiming a gift "+str(slot))
		check(not game.profiles.migrate_legacy(slot).get("copied",false),"existing migrated slot is never copied again "+str(slot))
	check(game.start_profile(1,true)=="" and game.session_started,"continue a copied 0.2.6 slot")
	var current_gift: Dictionary = read(game.profiles.path(1)).expedition
	check(current_gift.racing_chip_gift_claimed and game.expedition.material_count(game.state,"car_upgrade_gold")==3 and game.expedition.material_count(game.state,"car_upgrade_red")==2,"continuing an older slot persists exactly one gift")
	var expected:Dictionary={}
	for slot in [1,2,3]:
		check(game.start_profile(slot,false,"新旅程%d"%slot)=="","actual main creates fresh slot "+str(slot));await frame()
		check(game.active_profile_slot==slot and game.profile_name=="新旅程%d"%slot and game.save_path==game.profiles.path(slot),"correct selected name and path slot "+str(slot))
		check(game.state.level==1 and game.state.xp==0 and game.state.skill_points==0 and game.state.skills.values().all(func(v):return int(v)==0),"all growth reset slot "+str(slot))
		check(game.expedition.credits==bank.credits,"normal starter wallet only slot "+str(slot))
		var starter_stock: Array = game.expedition.warehouse.filter(func(item):return item.id not in ["car_upgrade_gold","car_upgrade_red"])
		check(signature(game.state.inventory)==signature(starter.inventory) and signature(starter_stock)==signature(bank.warehouse),"normal starter carry and warehouse slot "+str(slot))
		check(game.expedition.material_count(game.state,"car_upgrade_gold")==3 and game.expedition.material_count(game.state,"car_upgrade_red")==2,"racing gift deposited once in slot "+str(slot))
		check(game.expedition.skin_inventory().is_empty() and game.expedition.skins.used_codes.is_empty() and game.expedition.history.is_empty() and game.expedition.collection_log.keys()==["car_m4"],"fresh slot keeps only the starter car collection "+str(slot))
		check(game.raid_number==0 and game.kills==0 and not game.in_raid and game.world.zone_id=="base","fresh base and raid state slot "+str(slot))
		check(game.redeem_code("COIN40-200M").ok and game.expedition.credits==bank.credits+200000000,"old used coin code is available once in fresh slot "+str(slot))
		check(game.redeem_code("AK30-BLUE-VULCAN").ok,"old used skin code available in fresh slot "+str(slot))
		game.state.skill_points=slot;game.upgrade_skill("health");game.state.level=slot+2;game.expedition.credits+=slot
		check(game.save_game(false),"save new progress slot "+str(slot))
		expected[slot]={"coins":game.expedition.credits,"level":game.state.level,"skills":game.state.skills.duplicate(),"inventory":signature(game.state.inventory),"warehouse":signature(game.expedition.warehouse),"skins":game.expedition.skin_inventory().duplicate(true),"codes":game.expedition.skins.used_codes.duplicate(true)}
		check(game.load_game() and game.expedition.credits==expected[slot].coins and game.state.level==expected[slot].level,"reload does not clear new progress slot "+str(slot))
	for path in originals:check(FileAccess.get_sha256(path)==originals[path],"old save untouched "+path.get_file())
	await release();await spawn()
	for repeat in range(3):
		slots=game.profile_slots();check(slots.size()==3 and slots.all(func(row):return row.exists and row.valid),"repeated new launch preview keeps three saves "+str(repeat))
	for slot in [3,1,2,1]:
		check(game.start_profile(slot,true)=="","continue new-generation slot "+str(slot));await frame()
		check(game.expedition.credits==expected[slot].coins and game.state.level==expected[slot].level and same(game.state.skills,expected[slot].skills),"independent money and growth survive switch slot "+str(slot))
		check(signature(game.state.inventory)==expected[slot].inventory and signature(game.expedition.warehouse)==expected[slot].warehouse,"gear remains isolated slot "+str(slot))
		check(same(game.expedition.skin_inventory(),expected[slot].skins) and same(game.expedition.skins.used_codes,expected[slot].codes),"skin and redemption state persists slot "+str(slot))
		check(not game.redeem_code("COIN40-200M").ok and game.expedition.credits==expected[slot].coins,"new code duplicate rejected after relaunch slot "+str(slot))
	game.coop.phase="lobby"
	check(game.start_profile(2,true)!="" and game.start_profile(2,false)!="" and game.active_profile_slot==1,"cooperation blocks switch and replacement")
	check("不能" in game.rename_profile(2,"不可改名"),"cooperation blocks rename")
	game.coop.phase="offline"
	check("已命名" in game.rename_profile(2,"新槽独立名称") and read(game.profiles.path(2)).profile.name=="新槽独立名称","rename affects only current-generation slot")
	var current_path: String = game.profiles.path(1)
	var previous_season := read(current_path)
	previous_season.expedition.erase("racing_record_season")
	previous_season.expedition.racing_records={"car_m4":{"points":12500,"best_times":{"fog_harbor":37000},"best_scores":{"fog_harbor":12500}}}
	previous_season.expedition.racing_upgrades={"car_m4":1}
	previous_season.expedition.collection_log={"car_m4":{"count":1,"first_raid":5,"tier":"normal"}}
	raw(current_path,previous_season)
	var reset_save := previous_season.duplicate(true)
	reset_save.expedition.racing_record_season=ExpeditionState.RACING_RECORD_SEASON
	reset_save.expedition.racing_records={}
	check(game.load_game() and game.expedition.racing_total_power()==0,"current profile drops the previous season times, scores and power")
	check(same(read(current_path),reset_save),"season rollover writes only the new marker and empty race records")
	check(game.expedition.has_collected_car("car_m4") and game.expedition.racing_upgrades.get("car_m4")==1,"collected cars and paid upgrades survive rollover")
	game.expedition.racing_records={"car_m4":{"best_times":{"fog_harbor":36000},"best_scores":{"fog_harbor":9100}}}
	check(game.save_game(false) and game.load_game() and game.expedition.racing_car_power("car_m4")==9100,"a new race record survives the next load")
	for path in originals:check(FileAccess.get_sha256(path)==originals[path],"all old file hashes remain identical "+path.get_file())
	raw(game.profiles.path(3),"invalid-new-generation-kept");slots=game.profile_slots()
	check(slots[2].exists and not slots[2].valid and FileAccess.get_file_as_string(game.profiles.path(3))=="invalid-new-generation-kept","invalid current save never replaced by old save")
	check(not game.profiles.migrate_legacy(0).ok and not game.profiles.migrate_legacy(4).ok,"invalid slot indices rejected")
	var report={"checks":checks,"failures":failures,"directory":folder,"generation":"v40_r2","formal_saves_touched":false,"old_files_preserved":3,"scope":"actual main new slots, separate 0.2.6–0.2.8 imports, racing gift and record rollover, code/growth/gear persistence and relaunch/switch isolation"}
	raw(folder.path_join("profile-results.json"),report);print("PROFILE40 ",checks," checks / ",failures.size()," failures")
	await release();quit(1 if not failures.is_empty() else 0)
