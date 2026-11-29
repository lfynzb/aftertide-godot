extends SceneTree
var game
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(condition:bool,label:String):
	checks+=1
	if not condition:failures+=1;push_error("FLOW07 FAIL: "+label)
func clear_inventory():
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.shield=0;game.state.buffs.clear()
func count_effect(kind:String)->int:
	return game.effects.filter(func(e):return e.kind==kind).size()
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-flow07-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false)
	check(game._prepare_exit(),"main menu exits without a session save")
	check(not FileAccess.file_exists(game._mode_path("classic")),"main menu does not overwrite classic save")
	game.start_mode("extraction",false);game.hud.close_panels()
	clear_inventory()
	game.state.add_item("medkit",1);game.state.add_item("bandage",2);game.state.add_item("adrenaline",1)
	game.state.health=95
	game._quick_use("medical")
	check(game.state.health==100 and game.state.count_item("bandage")==1 and game.state.count_item("medkit")==1,"quick heal selects smaller sufficient healing item")
	game._quick_use("medical")
	check(game.state.count_item("bandage")==1,"full health consumes nothing")
	game.state.health=20;game._quick_use("medical")
	check(game.state.health==85 and game.state.count_item("medkit")==0,"severe injury chooses strongest useful heal")
	game.state.remove_item("bandage",1);game.state.health=50
	game._quick_use("medical")
	check(game.state.health==50 and game.state.count_item("adrenaline")==1 and game.state.buffs.is_empty(),"quick heal never consumes buff-only medication")
	var uid:String=game.state.inventory[0].uid
	game.toggle_item_favorite(uid)
	var drop_count:int=game.drops.size()
	game.drop_inventory_item(uid)
	check(not game.state.get_item(uid).is_empty() and game.drops.size()==drop_count,"locked drop cannot duplicate inventory into world")
	game.load_game()
	check(game.state.get_item(uid).get("favorite",false),"favorite survives main save/load")
	game.state.health=40;game.state.stamina=3
	game.rest_at_base()
	check(game.state.health==100 and game.state.stamina==100 and game.state.shield==game.state.max_shield(),"base rest fully recovers vitals")
	game.state.health=73
	check(game._prepare_exit(),"exit preparation saves living session")
	game.state.health=11;game.load_game()
	check(game.state.health==game.state.max_health(),"safe exit and reload at the shelter restores full health")
	var original_path:String=game.save_path
	game.save_path="/tmp/homeward-missing-directory07/session.json"
	check(not game._prepare_exit(),"failed save prevents quitting")
	game.save_path=original_path
	game.deploy_raid("dam","normal");game.hud.close_panels()
	game.state.health=52;game.state.stamina=41
	game.rest_at_base()
	check(game.state.health==52 and game.state.stamina==41,"field rest cannot bypass survival")
	var inventory_before:String=JSON.stringify(game.state.inventory)
	var warehouse_before:String=JSON.stringify(game.expedition.warehouse)
	game.restock_base_ammo()
	check(JSON.stringify(game.state.inventory)==inventory_before and JSON.stringify(game.expedition.warehouse)==warehouse_before,"warehouse restock is unavailable in raid")
	game._on_focus_exited()
	var remaining:float=game.raid_remaining()
	var hp:float=game.state.health
	var pos:Vector2=game.player_pos
	game._tick_game(10)
	check(game.focus_paused and game.raid_remaining()==remaining and game.player_pos==pos and game.state.health==hp,"focus pause freezes raid timer, movement, and damage")
	game._on_focus_entered()
	check(not game.focus_paused and game.focus_input_grace>0,"focus return resumes with click-through grace")
	clear_inventory()
	var object:Dictionary=game.world.add_loot_bag("flow07_partial",game.player_pos,[{"id":"ammo_9mm","qty":10000,"rarity":0}],"容量测试包")
	game.active_container=object.id
	var started:int=Time.get_ticks_usec()
	game.take_all_loot()
	var elapsed:float=(Time.get_ticks_usec()-started)/1000.0
	var carried:int=game.state.count_item("ammo_9mm")
	var left:int=int(object.contents[0].qty)
	check(carried>0 and carried+left==10000 and left>0,"partial take-all conserves oversized ammunition stack")
	check(elapsed<500,"large partial loot uses bounded capacity search")
	var snapshot:String=JSON.stringify(game.state.inventory)
	game.take_all_loot()
	check(JSON.stringify(game.state.inventory)==snapshot and int(object.contents[0].qty)==left,"taking again from full pack does not mutate either side")
	# Shield feedback must not change combat mathematics or create false blood hits.
	clear_inventory()
	game.state.add_item("vest",1,5)
	var armor:Dictionary=game.state.inventory.back();armor.upgrade=50;GameCatalog.normalize_enhancement(armor)
	game.state.use_item(armor.uid);game.state.shield=game.state.max_shield();game.state.health=100
	check(game.state.shield>0,"test armor has shield")
	game.effects.clear();game.hurt_timer=0
	game._hurt_player(1,0,"vest",0,game.player_pos+Vector2(60,0))
	check(game.shield_feedback and count_effect("shield_hit")==1 and count_effect("blood")==0,"shield-only hit produces shield cue without blood")
	check(game.last_hit_direction.is_equal_approx(Vector2.RIGHT),"damage direction points at attacker")
	game.state.shield=0.01;game._hurt_player(100,5,"vest")
	check(count_effect("shield_break")==1 and game.state.health<100,"shield break has distinct cue and damage spills into health")
	var enemy:Dictionary={"health":10.0,"max_health":10.0,"shield":0.0,"pos":game.player_pos+Vector2(100,0),"kind":"zombie","loadout":[],"id":"test07_enemy"}
	game._hit_enemy(enemy,100,5,"vest",0,true)
	check(game.hit_marker_timer>0 and game.hit_marker_critical and game.hit_marker_kill and count_effect("kill")==1,"critical kill exposes hit marker and kill effect")
	for i in range(300):game._effect("impact",game.player_pos,Color.WHITE,0.2)
	check(game.effects.size()<=150,"visual effects remain bounded under mass hits")
	game.state.health=0
	check(game._prepare_exit() and not game.in_raid and game.world.zone_id=="base","quitting after raid death persists failure settlement")
	game.load_game()
	check(not game.in_raid and not game.raid_report.success,"reload cannot undo exit-time raid failure")
	game.start_mode("classic",false);game.state.health=68;game.save_game(false)
	var living_save:String=FileAccess.get_file_as_string(game.save_path)
	game.state.health=0
	check(game._prepare_exit() and FileAccess.get_file_as_string(game.save_path)==living_save,"classic death does not overwrite last living save on exit")
	print("FLOW07_RESULT: %d checks, %d failures; partial 10000-round take %.3f ms"%[checks,failures,elapsed])
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	await create_timer(0.1).timeout
	quit(1 if failures else 0)
