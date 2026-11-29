extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1;records.append({"label":label,"ok":ok})
	if not ok:failures+=1;push_error("DUNGEON11 FAIL: "+label)
func run():
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-dungeon11-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	game.start_mode("extraction",false);game.expedition.credits=8765432;game.save_game(false)
	var extraction_path:String=game.save_path;var extraction_bytes:String=FileAccess.get_file_as_string(extraction_path)
	game.start_dungeon(false);var dungeon=game.dungeon
	check(game.game_mode=="dungeon" and game.world.zone_id=="dungeon" and dungeon.phase=="camp","dungeon starts in isolated camp")
	check(game.save_path!=extraction_path and game.has_dungeon_save(),"distinct persistent save")
	check(FileAccess.get_file_as_string(extraction_path)==extraction_bytes,"mode transition preserves extraction money and inventory")
	check(not game.tutorial.should_offer(),"existing dungeon save suppresses forced training")
	check(game.expedition.credits==0 and game.expedition.warehouse.is_empty(),"no extraction wallet imported")
	dungeon.meta.echoes=1000
	check(dungeon.upgrade_growth("arsenal") and int(dungeon.meta.growth.arsenal)==1 and int(dungeon.meta.echoes)==960,"permanent growth deducts exact echoes")
	dungeon.begin_run();check(dungeon.phase=="draft" and dungeon.kit_choices.size()==3,"three kits offered")
	var unique:Dictionary={}
	for choice in dungeon.kit_choices:unique[choice]=true
	check(unique.size()==3,"draft choices distinct")
	var draft:Array=dungeon.kit_choices.duplicate();game.save_game(false);game.load_game()
	check(dungeon.phase=="draft" and dungeon.kit_choices.map(func(i):return int(i))==draft,"reload cannot reroll draft")
	# Exercise every authored kit, including bow, shotgun and optic.
	for index in range(dungeon.KITS.size()):
		dungeon.phase="draft";dungeon.kit_choices=[index];game.state.reset();game.state.inventory.clear()
		for slot in game.state.equipped:game.state.equipped[slot]=""
		check(dungeon.choose_kit(0),"equip kit "+str(dungeon.KITS[index].id))
		for slot in game.state.equipped:
			var entry:Dictionary=game.state.get_equipped(slot)
			check(not entry.is_empty() and GameCatalog.progression_level(entry)==12,"kit supplies +12 "+str(slot)+" "+str(index))
		check(game.state.overflow_items().is_empty(),"kit fits backpack "+str(index))
		check(game.state.get_equipped("weapon").ammo>0 and game.state.get_equipped("secondary").ammo>0,"both guns loaded "+str(index))
		check(game.state.count_item("medkit")>=2,"kit medicine "+str(index))
		check(not game.zombies.is_empty() and game.zombies.all(func(z):return game.world.is_walkable(z.pos,12)),"valid generated combat "+str(index))
		for _tick in range(10):game._tick_game(0.05)
		check(game.state.health>0,"first room survives half second of simulation "+str(index))
	check(not dungeon.upgrade_growth("power"),"growth cannot be purchased mid combat")
	var hunger:float=game.state.hunger;var thirst:float=game.state.thirst
	game._tick_game(1)
	check(game.state.hunger==hunger and game.state.thirst==thirst,"dungeon excludes hunger and thirst")
	var enemies_before:Array=game.zombies.duplicate(true)
	game.zombies[0].health=11;game.zombies[0].shield_delay=1.6;game.zombies[0].patrol_target+=Vector2(11,0);game.save_game(false);var uid:String=game.zombies[0].id;var saved_pos:Vector2=game.zombies[0].patrol_target
	game.load_game()
	var enemy:Dictionary=game.zombies.filter(func(z):return z.id==uid)[0]
	check(enemy.health==11 and enemy.patrol_target==saved_pos,"dungeon enemy health and patrol save")
	check(is_equal_approx(float(enemy.shield_delay),1.6),"enemy shield recharge delay persists")
	check(game.zombies.size()==enemies_before.size(),"reload preserves exact enemy roster")
	check(game.world.get_dungeon_data().spawn_points.size()>=20,"dungeon navigation has diverse room anchors")
	# Resolve a normal floor using the real damage/death dispatch.
	game.player_pos=game.world.spawn_position
	for foe in game.zombies:
		foe.dungeon_invulnerable=false;foe.shield=0;game._hit_enemy(foe,1000000,5)
	dungeon.tick(0.01)
	check(dungeon.phase=="reward" and dungeon.rewards.size()==3,"last kill opens exactly three rewards")
	check(game.world.objects.all(func(o):return not o.get("dynamic_loot",false)),"ordinary dungeon kills do not create chip bags")
	var echoes:int=int(dungeon.meta.echoes);var encoded_rewards:String=JSON.stringify(JSON.parse_string(JSON.stringify(dungeon.rewards)))
	dungeon.clear_floor();check(int(dungeon.meta.echoes)==echoes,"no repeat echo claim")
	game.save_game(false);game.load_game();check(JSON.stringify(dungeon.rewards)==encoded_rewards,"reward choices persist without reroll")
	game.hud.toggle_panel("inventory");check(not dungeon.is_modal_open() and game.hud.panel_name=="inventory","reward panel hands input to inventory")
	var close_key=InputEventKey.new();close_key.physical_keycode=KEY_TAB;close_key.pressed=true;game._unhandled_input(close_key)
	check(game.hud.panel_name=="" and dungeon.is_modal_open(),"Tab returns from inventory to pending reward")
	check(dungeon.choose_reward(0),"physical chip reward received")
	check(dungeon.phase=="portal" and not dungeon.choose_reward(0),"reward claimed only once")
	check(game.state.inventory.any(func(i):return game.state.catalog[i.id].get("kind","")=="plugin"),"chip remains physical inventory item")
	game.player_pos=dungeon.exit_point;check(dungeon.interact() and dungeon.floor_index==2 and dungeon.phase=="combat","portal advances next floor")
	for foe in game.zombies:foe.health=0
	dungeon.tick(0.01);var boon_id:String=dungeon.rewards[1].id
	check(dungeon.choose_reward(1) and int(dungeon.buffs[boon_id])==1,"boon choice applies once")
	game.player_pos=dungeon.exit_point;dungeon.interact()
	check(dungeon.floor_index==3 and dungeon.mechanic=="seals","third floor sealed boss")
	var boss:Dictionary=dungeon._living_bosses()[0];var health:float=boss.health;game.player_pos=boss.home
	game._hit_enemy(boss,100000,5);check(boss.health==health,"seals prevent damage")
	for node in dungeon.mechanism_nodes:
		game.player_pos=node.pos;game.hurt_timer=0;dungeon.interact();dungeon._update_mechanism(1.6)
	dungeon._update_mechanism(0)
	check(dungeon.mechanism_nodes.all(func(n):return n.cleared) and not boss.dungeon_invulnerable,"channel three seals removes immunity")
	game.save_game(false);game.load_game()
	check(dungeon.mechanism_nodes.all(func(n):return n.cleared) and not dungeon._living_bosses()[0].dungeon_invulnerable,"mechanism persists")
	# Additional bosses have different verifiable mechanics.
	dungeon.floor_index=6;dungeon.enter_floor();boss=dungeon._living_bosses()[0]
	check(dungeon.mechanic=="pulse" and boss.dungeon_invulnerable,"sixth floor protected ice ring")
	dungeon.floor_clock=5.2;dungeon._update_mechanism(0);check(not boss.dungeon_invulnerable,"ice ring opens three second damage window")
	dungeon.floor_index=9;dungeon.enter_floor();var bosses:Array=dungeon._living_bosses()
	check(dungeon.mechanic=="twins" and bosses.size()==2,"ninth floor two linked bosses")
	bosses[0].health=0;dungeon._update_mechanism(0);check(bosses[1].dungeon_haste==1.65,"last twin enrages")
	dungeon.floor_index=12;dungeon.enter_floor();boss=dungeon._living_bosses()[0]
	check(dungeon.mechanic=="judgement" and boss.boss_variant=="seraph","twelfth floor judgement mechanism")
	var first_safe:Vector2=dungeon._safe_judgement_point(boss.home);dungeon.floor_clock=7.1
	check(dungeon._safe_judgement_point(boss.home)!=first_safe,"judgement safe area rotates")
	for foe in game.zombies:foe.health=0
	dungeon.tick(0.01);dungeon.choose_reward(1);game.player_pos=dungeon.exit_point;dungeon.interact()
	check(dungeon.phase=="victory","twelfth exit offers victory or continue")
	dungeon.continue_depth();check(dungeon.phase=="combat" and dungeon.floor_index==13,"can continue endless depth")
	var persistent_echoes:int=int(dungeon.meta.echoes)
	game.state.health=0;dungeon.player_died()
	check(dungeon.phase=="over" and game.state.inventory.is_empty() and dungeon.buffs.is_empty(),"death ends run and clears temporary gear and buffs")
	check(int(dungeon.meta.echoes)==persistent_echoes,"death retains earned meta currency")
	game.load_game();check(dungeon.phase=="over" and int(dungeon.meta.echoes)==persistent_echoes,"death persists and cannot resurrect run")
	dungeon.return_to_camp();check(dungeon.phase=="camp" and game.state.health==100,"return to camp after defeat")
	game.start_mode("extraction",true);check(game.game_mode=="extraction" and game.expedition.credits==8765432,"extraction profile intact after dungeon")
	game.start_dungeon(true);check(dungeon.phase=="camp" and int(dungeon.meta.echoes)==persistent_echoes,"continue separate dungeon growth")
	check(dungeon.valid_save(dungeon.serialize()),"current dungeon save validates")
	var damaged:Dictionary=dungeon.serialize();damaged.meta.growth="broken";check(not dungeon.valid_save(damaged),"malformed meta rejected")
	check(not dungeon.valid_save({}),"missing run data rejected")
	var file=FileAccess.open("/tmp/dungeon11-results.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"records":records},"\t"));file.close()
	print("DUNGEON11 ",checks," checks, ",failures," failures");game.queue_free();await process_frame;quit(1 if failures else 0)
