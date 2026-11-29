extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1;records.append({"label":label,"ok":ok})
	if not ok:failures+=1;push_error("FLOW12 FAIL: "+label)
func write_json(path:String,value):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(value));file.close()
func unpause():game.hud.close_panels();game.paused=false;game.focus_paused=false
func run():
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-flow12-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	game.start_mode("extraction",false);game.expedition.credits=2000000000
	check(game.state.progression_mode=="extraction" and game.state.skills.keys()==["health","stamina","speed","recovery"],"fresh extraction has four new growths")
	game.state.skill_points=35
	for key in game.state.skills:
		var maximum:int=int(game.state.skill_definitions()[key].max)
		for _i in range(maximum):game.upgrade_skill(key)
		check(game.state.skills[key]==maximum,"growth reaches cap "+str(key))
		game.upgrade_skill(key);check(game.state.skills[key]==maximum,"growth cannot exceed cap "+str(key))
	check(game.state.max_health()==300 and game.state.max_stamina()==175,"maxima propagate from growth")
	game.state.health=105;game.state.stamina=25;game.rest_at_base()
	check(game.state.health==300 and game.state.stamina==175,"base rest fills upgraded maxima")
	game.state.health=260;game.state.add_item("medkit",1);game._quick_use("medical")
	check(game.state.health==300,"quick healing works above old 100 hp")
	game.set_ammo_target("weapon",123);game.set_ammo_target("secondary",77)
	game.select_operator("weichong");game.save_game(false);game.load_game()
	check(game.operators.selected_id=="weichong","chosen operator persists")
	check(int(game.expedition.ammo_targets.weapon)==123 and int(game.expedition.ammo_targets.secondary)==77,"custom reserve targets persist")
	check(game.state.health==300 and game.state.max_stamina()==175,"upgraded health survives reload")
	# Real tutorial temporarily replaces every mode-specific setting, then restores it.
	var state_before:Dictionary=JSON.parse_string(JSON.stringify(game.state.serialize()))
	var operator_before:Dictionary=JSON.parse_string(JSON.stringify(game.operators.serialize()))
	game.start_tutorial();game.skip_tutorial()
	check(JSON.parse_string(JSON.stringify(game.state.serialize()))==state_before,"tutorial preserves growth and health maxima")
	check(JSON.parse_string(JSON.stringify(game.operators.serialize()))==operator_before,"tutorial restores chosen operator")
	# Every available normal exit completes the real timer and records a separate action.
	for exit_index in range(3):
		game.select_operator("medic" if exit_index%2==0 else "weichong")
		var credits:int=game.expedition.credits
		game.deploy_raid("dam","normal");unpause();game.zombies.clear()
		check(game.extraction_points.size()==3,"normal provides three exits "+str(exit_index))
		check(game.expedition.credits==credits,"dam ordinary entry remains free")
		game.state.skills.health=19;game.state.skill_points=2;game.upgrade_skill("health")
		check(int(game.state.skills.health)==19 and game.state.skill_points==2,"field growth spending rejected even below maximum")
		game.state.skills.health=20
		check(not game.select_operator("weichong" if game.operators.selected_id=="medic" else "medic"),"cannot switch operator in raid")
		var loot:Dictionary=game.state._entry("dam_tide_atlas",1,3);loot.raid_found=game.raid_number
		check(game.state.receive_entry(loot),"physical new loot enters pack")
		if exit_index==0:
			check(game.use_operator_skill(),"doctor skill activates in raid")
			check(game.player_is_concealed(),"smoke hides stationary doctor")
			game.operators.reveal_by_shot();check(not game.player_is_concealed(),"shot reveals doctor")
			game.operators.tick(2.6);check(game.player_is_concealed(),"doctor returns to concealment after reveal period")
			var cool:float=game.operators.cooldown;var remaining:float=game.operators.smoke_remaining
			game.hud.toggle_panel("inventory");game._process(1)
			check(game.operators.cooldown==cool and game.operators.smoke_remaining==remaining,"inventory pause freezes skill timers")
			unpause();game.save_game(false);game.load_game();unpause()
			check(is_equal_approx(game.operators.cooldown,cool) and is_equal_approx(game.operators.smoke_remaining,remaining),"skill time and smoke center restored exactly")
			check(game.player_is_concealed(),"saved active smoke stays effective")
			game.zombies.clear()
		var target:Dictionary=game.extraction_points[exit_index]
		game.player_pos=target.pos;game._update_interaction();game._interact()
		check(game.extracting and game.extraction_target_id==str(target.id),"nearby chosen exit starts countdown "+str(exit_index))
		game.hazard_timer=100;game._tick_raid(5.1)
		check(not game.in_raid and game.world.zone_id=="base","exit completes return "+str(exit_index))
		check(game.expedition.history.size()==exit_index+1,"one history row per action "+str(exit_index))
		var record:Dictionary=game.expedition.history[0]
		check(record.success and int(record.loot_value)>0 and str(record.operator_name)!="","history includes success, loot estimate and character")
		check(record.carried_value>=record.loot_value and int(record.entry_fee)==0,"history separates total gear value from new loot")
		check(game.expedition.credits==credits,"extracting does not automatically sell loot")
		game._finish_extraction();check(game.expedition.history.size()==exit_index+1,"repeat finish cannot duplicate history")
	# Confidential exits require relay and don't transfer progress between distant points.
	game.deploy_raid("lab","confidential");unpause();game.zombies.clear();game.hazard_timer=100
	check(game.extraction_points.size()==2,"confidential has two exits")
	game.player_pos=game.extraction_points[1].pos;game._interact();check(not game.extracting,"relay blocks both exits")
	game.raid_relay_active=true;game._interact();game._tick_raid(2)
	game.player_pos=game.extraction_points[0].pos;game._tick_raid(0.1)
	check(not game.extracting and game.extraction_progress==0,"changing distant exit cancels progress")
	game._interact();game._tick_raid(5.1);check(not game.in_raid,"second confidential exit can complete")
	check(game.expedition.history[0].entry_fee==32000,"history records paid entry fee")
	# Death and timeout each preserve permanent growth and produce one loss record.
	game.deploy_raid("dam","normal");unpause();var history_count:int=game.expedition.history.size()
	game.state.health=0;game.return_after_death()
	check(game.expedition.history.size()==history_count+1 and not game.expedition.history[0].success,"death writes loss record")
	check(game.state.health==300 and game.state.stamina==175,"death recovery respects upgraded maxima")
	game.return_after_death();check(game.expedition.history.size()==history_count+1,"death record cannot duplicate")
	game.deploy_raid("dam","normal");unpause();game.raid_elapsed=1080;game._tick_raid(0.01)
	check(game.expedition.history[0].reason=="行动超时","timeout distinct in history")
	var history_json:String=JSON.stringify(JSON.parse_string(JSON.stringify(game.expedition.history)))
	game.save_game(false);game.load_game();check(JSON.stringify(game.expedition.history)==history_json,"history survives reload")
	# Version 1.1 extraction skills migrate by meaning, once, with original file backup.
	game.save_game(false);var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	old.version=7;old.game_version="1.1.0";old.state.erase("progression_mode");old.state.erase("skill_schema")
	old.state.skills={"carry":2,"speed":3,"recovery":4,"melee":5};old.state.skill_points=7;old.state.level=17;old.state.xp=42
	write_json(game.save_path,old);var original:String=FileAccess.get_file_as_string(game.save_path)
	check(game.load_game(),"v7 extraction migration loads")
	check(game.state.skills=={"health":2,"stamina":5,"speed":3,"recovery":4},"carry to health, melee to stamina, speed/recovery unchanged")
	check(game.state.level==17 and game.state.xp==42 and game.state.skill_points==7,"migration preserves level XP and spare points")
	check(FileAccess.get_file_as_string(game.save_path+".pre12.bak")==original,"pre12 backup byte identical")
	game.load_game();check(game.state.skills=={"health":2,"stamina":5,"speed":3,"recovery":4},"migration idempotent")
	check(int(JSON.parse_string(FileAccess.get_file_as_string(game.save_path)).version)==10,"migrated save version ten")
	# Old generated enemy bodies are limited; owned player equipment is unaffected.
	game.deploy_raid("dam","normal");unpause()
	var enemy:Dictionary=game.zombies.filter(func(z):return z.kind!="boss")[0]
	var red:Dictionary=game.state._entry("m4a1",1,5);red.upgrade=50;GameCatalog.normalize_enhancement(red)
	enemy.health=0;enemy.loot_dropped=true;enemy.loadout=[red.duplicate(true)]
	var bag_id:String="raid_bag_%d_%s"%[game.world_seed,str(enemy.id)]
	game.world.add_loot_bag(bag_id,enemy.pos,[red.duplicate(true)],"掠夺者装备包")
	game.save_game(false);game.load_game()
	check(GameCatalog.progression_level(game._find_object(bag_id).contents[0])<=19,"old ordinary body bag is restricted")
	game.return_after_death("测试结束")
	# Switching modes keeps extraction growth and leaves dungeon rules independent.
	game.start_mode("classic",false)
	check(game.state.progression_mode=="classic" and game.state.skills.has("carry") and game.state.max_health()==100,"classic retains original growth")
	game.start_mode("extraction",true);check(game.state.max_health()==120 and game.state.skills.stamina==5,"extraction growth restored after classic")
	game.start_dungeon(false);game.dungeon.begin_run();game.dungeon.choose_kit(0)
	check(game.state.progression_mode=="dungeon" and game.state.max_health()==100 and game.state.skill_definitions().is_empty(),"dungeon keeps independent permanent echoes")
	check(not game.operators.activate(Vector2.RIGHT),"raid operator skills unavailable in dungeon")
	write_json("/tmp/flow12-results.json",{"checks":checks,"failures":failures,"records":records})
	print("FLOW12 ",checks," checks, ",failures," failures");game.queue_free();await process_frame;quit(1 if failures else 0)
