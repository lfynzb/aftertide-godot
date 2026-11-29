extends "res://tests/test_migration_display41.gd"
const FIXTURES42="res://tests/fixtures/migration42/"
func run():
	directory="/tmp/homeward-migration42-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(directory)
	for slot in [1,2,3]:
		var raw:String=FileAccess.get_file_as_string(FIXTURES42+filename(slot))
		originals[slot]=raw;save_file(directory+"/"+filename(slot),raw)
		check(int(JSON.parse_string(raw).content_version)==41,"real released 4.1 fixture %d"%slot)
	await boot(directory)
	for slot in [1,2,3]:
		var expected:Dictionary=JSON.parse_string(originals[slot])
		check(game.start_profile(slot,true)=="","continue 4.1 slot%d"%slot)
		preserved(expected,"slot%d"%slot)
		check(game.operators.selected_id=="monkey","monkey selection retained%d"%slot)
		for entry in expected.expedition.warehouse:
			check(GameCatalog.items().has(entry.id),"legacy armor/relic model still available "+entry.id)
		check(FileAccess.get_file_as_string(game.save_path+".pre42.bak")==originals[slot],"byte-exact 4.1 backup%d"%slot)
		check(game.save_game(false),"save new format%d"%slot)
		var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
		check(saved.content_version==42 and saved.game_version==str(ProjectSettings.get_setting("application/config/version")),"4.2 content marker%d"%slot)
	await boot(directory)
	for slot in [1,2,3]:
		check(game.start_profile(slot,true)=="","reload migrated slot%d"%slot)
		preserved(JSON.parse_string(originals[slot]),"restart%d"%slot)
		check(FileAccess.get_file_as_string(game.save_path+".pre42.bak")==originals[slot],"first migration backup never overwritten%d"%slot)
	# A prior action's entry value cannot be reconstructed after model repricing.
	game.in_raid=true;game.world.zone_id="dam";game.raid_entry_value=12345;game.raid_entry_value_known=true
	check(game.save_game(false),"create current action fixture")
	check(game.load_game() and game.raid_entry_value_known and game.raid_entry_value==12345,"new action baseline survives reload")
	var action:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	action.content_version=41;action.game_version="4.1.0";save_file(game.save_path,JSON.stringify(action))
	check(game.load_game() and not game.raid_entry_value_known,"old action baseline marked unknown without fake net profit")
	check(game.save_game(false) and game.load_game() and not game.raid_entry_value_known,"old action marker remains stable")
	game.in_raid=false
	# A failed mandatory backup stops migration before loading different progress.
	var failed:String=directory+"/failed_backup";DirAccess.make_dir_recursive_absolute(failed)
	save_file(failed+"/"+filename(1),originals[1])
	DirAccess.make_dir_recursive_absolute(failed+"/"+filename(1)+".pre42.bak")
	await boot(failed)
	check(game.start_profile(1,true)!="","backup failure refuses migration")
	check(FileAccess.get_file_as_string(failed+"/"+filename(1))==originals[1],"backup failure leaves old file untouched")
	var result:Dictionary={"checks":checks,"failures":failures,"directory":directory,"fixture_source":"4.1 official release runner / synthetic profiles","formal_saves_touched":false,"multiplayer_tested":false}
	FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("MIGRATION42 ",checks," checks / ",failures.size()," failures | ",directory)
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.audio.music_cache.clear();await create_timer(.25).timeout
	game.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
