extends SceneTree
## Run with --headless --log-file /tmp/benchmark-stats40.log --script
## tests/benchmark_stats40.gd. Append -- --uncached for the reference calculation.
## All career files are isolated before Main enters the scene tree.
const Catalog=preload("res://scripts/catalog.gd")
var game
var report:Dictionary={}
var directory:String="/tmp/homeward-stats40-"+str(OS.get_process_id())

func _initialize():call_deferred("run")

func record(label:String,fn:Callable,iterations:int=100)->void:
	var times:Array=[]
	for _i in iterations:
		var started:int=Time.get_ticks_usec();fn.call()
		times.append(float(Time.get_ticks_usec()-started)/1000.0)
	times.sort()
	report[label]={"median":times[times.size()/2],"p95":times[int(times.size()*.95)],"max":times.back(),"iterations":iterations}
	print(label," ",JSON.stringify(report[label]))

func loadout(level:int,with_chips:bool)->void:
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for row in [["weapon","scar_h"],["secondary","awm"],["helmet","military_helmet"],["vest","plate_carrier"],["legs","leg_armor"],["backpack","cargo_pack"],["rig","siege_rig"]]:
		var id:String=row[1]
		if not Catalog.items().has(id):
			for candidate in Catalog.items():
				if Catalog.items()[candidate].get("slot","")==row[0]:id=candidate;break
		var entry:Dictionary=game.state._entry(id,1,0)
		entry.upgrade=level;Catalog.normalize_enhancement(entry)
		if with_chips:
			for candidate in Catalog.items():
				if Catalog.items()[candidate].kind=="plugin" and Catalog.plugin_compatible(entry,candidate) and entry.plugins.size()<5:
					var instance:Dictionary=game.state._entry(candidate,1,6)
					entry.plugins.append(candidate);entry.plugin_instances.append(instance)
		entry.grid_x=-1;entry.grid_y=-1
		game.state.inventory.append(entry);game.state.equipped[row[0]]=entry.uid
	game.state.set_progression_mode("extraction")
	game.state.skills={"health":20,"stamina":5,"speed":5,"recovery":5};game.state.health=300

func hot()->void:
	game.state.tick(.016,false,false);game.state.move_speed()
	game.player_weapon_stats();game.effective_camera_zoom()

func run()->void:
	Catalog.derived_cache_enabled=not "--uncached" in OS.get_cmdline_user_args()
	Catalog.clear_derived_stats_cache()
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate();game.save_directory_override=directory
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false)
	await process_frame
	game.start_profile(1,false,"属性性能验证");game.hud.close_panels();game.focus_paused=false
	for row in [[0,false],[50,false],[100,false],[50,true],[100,true]]:
		loadout(row[0],row[1])
		var key:String="level%d_chips%s"%[row[0],row[1]]
		record(key+"_hot",hot)
		record(key+"_stats",func():game.state.max_shield();game.state.shield_regen();game.state.move_speed())
		record(key+"_hud",func():game.hud.refresh(.16),20)
		record(key+"_save",func():game.save_game(false),5)
		var chip_count:int=0
		for entry in game.state.inventory:chip_count+=entry.get("plugins",[]).size()
		report[key+"_gear"]={"items":game.state.inventory.size(),"plugins":chip_count,"grid":str(game.state.grid_size())}
		await process_frame
	loadout(80,true)
	game.save_game(false)
	var state=SurvivalState.new()
	var payload:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	state.deserialize(payload.state,"extraction")
	record("reloaded_80_stats",func():state.max_shield();state.shield_regen();state.move_speed())
	var ids:Array=[]
	for id in Catalog.items():
		if Catalog.items()[id].kind=="collectible" and Catalog.items()[id].size==[1,1]:ids.append(id)
	for index in 50:
		var entry:Dictionary=game.state._entry(str(ids[index%ids.size()]),1,0)
		entry.grid_x=-2;entry.grid_y=-2;game.state.inventory.append(entry)
	record("80chip_fullbag_organize",func():game.state.auto_sort(),3)
	for station in game.expedition.station_defs():game.expedition.stations[station]=true
	game.expedition.credits=100000000000
	var gun:Dictionary=game.state.get_equipped("weapon")
	record("80chip_fullbag_upgrade",func():game._enhancement_transaction(gun.uid,false),5)
	report.metadata={"cache_enabled":Catalog.derived_cache_enabled,"cache":Catalog.derived_stats_cache_info(),"formal_saves_touched":false,"unit":"milliseconds","note":"CPU headless subsystem benchmark, not rendered FPS. Actual compatible chip count recorded per fixture."}
	var file=FileAccess.open(directory+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "));file.close();print("REPORT ",directory)
	game.queue_free();await process_frame;quit()
