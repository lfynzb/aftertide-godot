extends SceneTree
const Recovery=preload("res://scripts/enemy_recovery.gd")
var game
var checks:int=0
var failures:int=0
var errors:Array=[]
var directory:String=""
var curve:Array=[]

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;errors.append(label);push_error("RECOVERY33 "+label)
func plain(value):return JSON.parse_string(JSON.stringify(value))
func save_json(path:String,data)->void:
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(data));file.close()
func fixture(id:String,level:int,uid:String="")->Dictionary:
	var entry:Dictionary={"id":id,"qty":1,"uid":uid if uid!="" else "recovery33_"+id+"_"+str(level),"upgrade":level,"progression_version":1,"rarity":GameCatalog.quality_for_level(level),"affixes":[],"attachments":{},"plugins":[],"ammo":0,"ammo_rarity":4,"rotated":false}
	GameCatalog.normalize_enhancement(entry)
	return entry
func item_by_uid(items:Array,uid:String)->Dictionary:
	for item in items:
		if str(item.get("uid",""))==uid:return item
	return {}
func value_total(items:Array)->int:
	var value:int=0
	for item in items:value+=GameCatalog.item_value(item)
	return value
func entry_checks(id:String,level:int)->void:
	var original:Dictionary=fixture(id,level);var before:Dictionary=original.duplicate(true)
	var result:Dictionary=Recovery.recover_item(original);var item:Dictionary=result.item
	var expected:int=clampi(level-clampi(floori(level*.4),10,50),0,50)
	check(item.upgrade==expected and int(item.upgrade)<=50,"curve "+id+str(level))
	check(item.rarity==GameCatalog.quality_for_level(expected) and item.progression_version==1,"quality and progression "+id+str(level))
	check(item.uid==original.uid and item.qty==original.qty,"identity "+id+str(level))
	check(item.affixes.size()==mini(5,int(expected/10)) and item.legacy_affix_slots==0,"affix capacity "+id+str(level))
	check(original==before,"copy never changes combat item "+id+str(level))
	check(GameCatalog.item_value(item)+value_total(result.overflow)<=GameCatalog.item_value(original),"resale cannot increase "+id+str(level))
	check(Recovery.recover_item(item).item==item,"idempotent entry "+id+str(level))

func unit_cases()->void:
	for level in range(101):
		curve.append({"original":level,"recovered":Recovery.recovered_level(level)})
		for id in ["scar_h","glock17","crowbar","helmet","vest","tactical_legs","hiking_pack","tactical_rig"]:entry_checks(id,level)
	for id in GameCatalog.items():
		if GameCatalog.enhancement_eligible({"id":id}):
			for level in [0,10,25,50,80,100]:entry_checks(id,level)
	check(Recovery.recovered_level(25)==15 and Recovery.recovered_level(50)==30 and Recovery.recovered_level(100)==50,"user examples exact")
	check(Recovery.recovered_level(-5)==0 and Recovery.recovered_level(200)==50,"curve safe extremes")
	var legacy:Dictionary={"id":"scar_h","uid":"old_red","qty":1,"rarity":5,"affixes":[],"legacy_affix_slots":5}
	var migrated:Dictionary=Recovery.recover_item(legacy).item
	check(migrated.enemy_original_level==25 and migrated.upgrade==15 and migrated.rarity==3 and migrated.affixes.size()==1,"legacy quality resolves original level and drops stale slots")
	for marker in ["_container_player_item","raid_found","raid_extracted"]:
		var owned:Dictionary=fixture("scar_h",100);owned[marker]=true if marker=="_container_player_item" else 1
		check(Recovery.recover_item(owned).item==owned,"protected player source "+marker)
	var saved:Dictionary={"id":"scar_h","saved_item":fixture("scar_h",100)}
	check(Recovery.recover_item(saved).item==saved,"saved player drop untouched")
	for id in ["plugin_damage","ammo_9mm","medkit","protection_card","stellar_heart"]:
		var other:Dictionary={"id":id,"qty":2,"rarity":5,"uid":"other_"+id}
		check(Recovery.recover_item(other).item==other,"non equipment unchanged "+id)
	# Preserve allowed attachments, skin, chip instances and the actual ammunition total.
	var gun:Dictionary=fixture("scar_h",50,"capacity_gun")
	gun.affixes=[{"id":"damage","value":.2,"rarity":2},{"id":"range","value":.2,"rarity":2},{"id":"precision","value":.2,"rarity":2},{"id":"reload","value":.1,"rarity":2},{"id":"magazine","value":.6,"rarity":5}]
	gun.affix_locks=[0,3,4];gun.legacy_affix_slots=5
	gun.attachments={"optic":"scope_8x","magazine":"drum_mag","muzzle":"suppressor"};gun.attachment_rarities={"optic":3,"magazine":5,"muzzle":3}
	gun.weapon_skin=SkinCollection.preview_skin("scar_prism","diamond",.123)
	var chip:Dictionary={"id":"plugin_capacity","uid":"chip_kept","rarity":2,"qty":1};GameCatalog.normalize_plugin(chip)
	gun.plugins=[chip.id];gun.plugin_instances=[chip];GameCatalog.normalize_enhancement(gun)
	gun.ammo=int(GameCatalog.weapon_stats(gun).magazine)
	var result:Dictionary=Recovery.recover_item(gun);var salvage:Dictionary=result.item
	check(salvage.attachments==gun.attachments and salvage.attachment_rarities==gun.attachment_rarities and salvage.weapon_skin==gun.weapon_skin,"attachments grades and skin survive")
	check(salvage.plugin_instances==gun.plugin_instances and salvage.plugins==gun.plugins,"module does not erase permitted installed chips")
	check(salvage.affix_locks==[0] and salvage.affixes.size()==3,"removed affix locks cannot reference absent slots")
	check(salvage.ammo==GameCatalog.weapon_stats(salvage).magazine and not result.overflow.is_empty(),"reduced magazine clamps and makes loose overflow")
	var rounds:int=int(salvage.ammo)
	for ammo in result.overflow:rounds+=int(ammo.qty);check(ammo.id==GameCatalog.items()[gun.id].ammo_type and ammo.rarity==gun.ammo_rarity,"overflow retains caliber and grade")
	check(rounds==gun.ammo and value_total([salvage]+result.overflow)<=GameCatalog.item_value(gun),"magazine recovery preserves rounds without money gain")
	var contents:Array=Recovery.recover_contents([gun]);check(Recovery.recover_contents(contents)==contents,"overflow cannot duplicate on repeat recovery")
	var upgrade_state:=SurvivalState.new();upgrade_state.inventory=[salvage.duplicate(true)];upgrade_state.equipped.weapon=salvage.uid
	var upgrade_economy:=ExpeditionState.new();upgrade_economy.credits=100000000;upgrade_economy.stations.weapon_bench=true
	var quote:Dictionary=upgrade_economy.cost_preview(upgrade_state,salvage.uid);var old_value:int=GameCatalog.item_value(upgrade_state.get_item(salvage.uid));var old_coins:int=upgrade_economy.credits
	check(quote.current_level==30 and quote.next_level==31 and quote.credits==upgrade_economy.enhancement_cost_at_level(salvage.id,30),"future enhancement quotes recovered level rather than original level")
	upgrade_economy.upgrade_item(upgrade_state,salvage.uid)
	check(upgrade_economy.last_upgrade_result.before==30 and upgrade_economy.last_upgrade_result.after==GameCatalog.progression_level(upgrade_state.get_item(salvage.uid)) and upgrade_economy.last_upgrade_result.paid==quote.credits,"enhancement payment history starts from actual recovered level")
	check(old_coins-upgrade_economy.credits==quote.credits and GameCatalog.item_value(upgrade_state.get_item(salvage.uid))-old_value<=int(quote.credits),"recovered upgrade and resale has no positive coin loop")
	check(Recovery.recover_item(upgrade_state.get_item(salvage.uid)).item==upgrade_state.get_item(salvage.uid),"player-improved salvaged gear keeps its once-only marker")
	var pack:Dictionary=fixture("hiking_pack",50,"old_pack")
	pack.affixes=[{"id":"hauler","value":2.0,"rarity":0},{"id":"compression","value":.03,"rarity":0},{"id":"shield","value":30.0,"rarity":0},{"id":"storage_rows","value":2.0,"rarity":0},{"id":"storage_columns","value":1.0,"rarity":0}]
	GameCatalog.normalize_enhancement(pack);var smaller:Dictionary=Recovery.recover_item(pack).item;smaller.uid="salvaged_pack"
	check(GameCatalog.storage_grid(smaller).x<GameCatalog.storage_grid(pack).x and GameCatalog.storage_grid(smaller).y<GameCatalog.storage_grid(pack).y,"storage cells follow reduced affix count")
	var state:=SurvivalState.new();state.auto_organize=false;pack.grid_x=-1;pack.grid_y=-1;state.inventory=[pack];state.equipped.backpack=pack.uid
	var width:int=state.backpack_grid_size().x
	for index in range(84):state.inventory.append({"id":"ammo_9mm","qty":1,"rarity":0,"uid":"fill_%d"%index,"grid_x":index%width,"grid_y":int(index/width),"rotated":false})
	var before:Dictionary=state.serialize();var equip:Dictionary=state.receive_and_equip(smaller,"backpack")
	check(not equip.ok and state.serialize()==before,"smaller recovered backpack cannot drop existing carried items")
	var bag:Dictionary={"id":"raid_bag_1_legacy","dynamic_loot":true,"contents":[fixture("awm",100,"old_npc"),fixture("scar_h",100,"player_owned")]}
	bag.contents[1]._container_player_item=true;var protected:Dictionary=bag.contents[1].duplicate(true)
	check(Recovery.migrate_bag(bag,"dam"),"legacy corpse migrated")
	check(bag.contents[0].upgrade==50 and GameCatalog.items()[bag.contents[0].id].weapon_category!="elite","legacy map model restriction retains original level for salvage")
	check(bag.contents[1]==protected,"legacy migration preserves player-stored top gear")
	var once:Dictionary=bag.duplicate(true);check(not Recovery.migrate_bag(bag,"dam") and bag==once,"bag marker prevents all repeat migration")
	var old_heavy:Dictionary=fixture("m249",100,"legacy_heavy33");old_heavy.attachments={"magazine":"drum_mag","optic":"scope_8x"};old_heavy.attachment_rarities={"magazine":4,"optic":4};old_heavy.ammo=int(GameCatalog.weapon_stats(old_heavy).magazine)
	var heavy_bag:Dictionary={"id":"raid_bag_1_heavy","dynamic_loot":true,"contents":[old_heavy]};Recovery.migrate_bag(heavy_bag,"dam")
	var repaired:Dictionary=item_by_uid(heavy_bag.contents,old_heavy.uid);var recovered_rounds:int=int(repaired.ammo)
	for entry in heavy_bag.contents:
		if GameCatalog.items()[entry.id].kind=="ammo":recovered_rounds+=int(entry.qty)
	check(recovered_rounds==old_heavy.ammo and repaired.ammo<=GameCatalog.weapon_stats(repaired).magazine,"old map model repair preserves loaded ammunition as overflow")
	for slot in old_heavy.attachments:
		check(repaired.attachments.has(slot) or heavy_bag.contents.any(func(item):return item.id==old_heavy.attachments[slot] and item.rarity==4),"old incompatible attachment becomes loose physical part "+slot)
	check(value_total(heavy_bag.contents)<=GameCatalog.item_value(old_heavy),"legacy model repair cannot raise total sale value")
	for ordinary in [{"id":"normal_box","dynamic_loot":false},{"id":"custom_player_storage","dynamic_loot":true}]:
		ordinary.contents=[fixture("scar_h",100)];var before_bag:Dictionary=ordinary.duplicate(true)
		check(not Recovery.migrate_bag(ordinary,"dam") and ordinary==before_bag,"non NPC containers never migrate")

func actual_cases()->void:
	game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);await process_frame
	check(game.start_profile(1,false,"敌人回收专项")=="","create isolated career")
	game.expedition.credits=100000000;game.deploy_raid("hell","black");game.hud.close_panels()
	check(game.in_raid and game.world.zone_id=="hell","real raid starts")
	var enemy:Dictionary=game.zombies[0];enemy.kind="elite";enemy.health=500.0;enemy.max_health=500.0;enemy.shield=0.0;enemy.loot_dropped=false;enemy.leashing=false;enemy.home=game.player_pos;enemy.pos=game.player_pos+Vector2(30,0)
	var entries:Array=[]
	for pair in [["scar_h",100],["helmet",50],["vest",25],["tactical_legs",15],["hiking_pack",50],["tactical_rig",25],["katana",10]]:entries.append(fixture(pair[0],pair[1],"npc_actual_"+pair[0]))
	entries[0].attachments={"optic":"scope_8x","magazine":"drum_mag"};entries[0].ammo=30;entries[0].plugins=["plugin_damage"];entries[0].plugin_instances=[{"id":"plugin_damage","uid":"npc_human_chip","rarity":4,"qty":1}]
	entries[1].erase("plugins");entries[1].plugin_instances=[{"id":"plugin_armor","uid":"legacy_human_chip","rarity":4,"qty":1}]
	entries.append({"id":"plugin_damage","qty":1,"rarity":5,"uid":"npc_standalone_chip"});entries.append({"id":"ammo_762n","qty":17,"rarity":4})
	entries.append({"id":"ammo_762n","qty":220,"rarity":3})
	enemy.loadout=entries
	var original:Array=enemy.loadout.duplicate(true);var damage:float=float(game._enemy_weapon_stats(enemy).damage);var account:Dictionary=game.expedition.serialize()
	game._hit_enemy(enemy,1000000000.0,5)
	var bag_id:String="raid_bag_%d_%s"%[game.world_seed,str(enemy.id)];var bag:Dictionary=game._find_object(bag_id)
	check(enemy.health<=0 and enemy.loot_dropped and not bag.is_empty(),"actual lethal hit creates corpse bag")
	check(enemy.loadout==original and game._enemy_weapon_stats(enemy).damage==damage,"battle loadout and original damage never downgraded")
	check(game.expedition.serialize()==account,"death never changes account money or enhancement payment ledger")
	check(bag.enemy_recovery_version==33,"new corpse marked at creation")
	for item in bag.contents:
		if GameCatalog.enhancement_eligible(item):check(item.upgrade==Recovery.recovered_level(item.enemy_original_level) and item.upgrade<=50,"actual recovered equipment "+item.id)
	check(not bag.contents.any(func(item):return GameCatalog.items()[item.id].kind=="plugin"),"human standalone chips do not drop")
	var gun:Dictionary=item_by_uid(bag.contents,"npc_actual_scar_h")
	check(gun.upgrade==50 and gun.rarity==5 and gun.plugins.is_empty() and gun.plugin_instances.is_empty(),"human installed chips do not drop while level recovers")
	check(item_by_uid(bag.contents,"npc_actual_helmet").plugin_instances.is_empty(),"human legacy instance-only chip cannot bypass no-chip drops")
	check(gun.attachments==original[0].attachments and gun.ammo==4,"human attachments survive while loaded ammunition follows the salvage cap")
	var recovered_ammo:int=0
	for item in bag.contents:
		if GameCatalog.items()[item.id].kind=="ammo":recovered_ammo+=int(item.qty)
	check(recovered_ammo==18,"all loose stacks share the elite salvage cap")
	var first:Array=bag.contents.duplicate(true);game._raid_enemy_loot(enemy)
	check(bag.contents==first,"second death dispatch cannot duplicate loot")
	game.player_pos=bag.pos;game.active_container=bag_id
	game.external_items("loot");first=bag.contents.duplicate(true)
	for iteration in range(3):
		game.hud.close_panels();game._loot(bag);check(bag.contents==first,"reopen never degrades "+str(iteration))
	game.hud.close_panels();check(game.save_game(false) and game.load_game(),"save and restore actual corpse")
	bag=game._find_object(bag_id);check(plain(bag.contents)==plain(first) and bag.enemy_recovery_version==33,"restored corpse keeps exact grade and marker")
	game.player_pos=bag.pos;game.active_container=bag_id
	var key:String=""
	for row in game.external_items("loot"):
		if row.item.get("uid","")=="npc_actual_scar_h":key=row.key;break
	check(game.receive_external_item("loot",key),"take recovered gun through real transaction")
	gun=game.state.get_item("npc_actual_scar_h");check(gun.upgrade==50 and gun.enemy_recovery_version==33,"recovery marker follows unique item into inventory")
	var recovered:Dictionary=gun.duplicate(true)
	check(game.store_container_item(gun.uid),"put recovered gun back into enemy container")
	check(game.save_game(false) and game.load_game(),"restore after returning recovered gun")
	bag=game._find_object(bag_id);gun=item_by_uid(bag.contents,"npc_actual_scar_h")
	check(gun.upgrade==50 and gun.enemy_original_level==100 and gun._container_player_item,"returned player-owned recovered item never degrades twice")
	game.player_pos=bag.pos;game.active_container=bag_id
	for row in game.external_items("loot"):
		if row.item.get("uid","")=="npc_actual_scar_h":key=row.key;break
	check(game.receive_external_item("loot",key),"retake same UID")
	var before_coins:int=game.expedition.credits;var sale:int=game.expedition.sale_value(game.state.get_item("npc_actual_scar_h"))
	game.expedition.sell_items(game.state,["npc_actual_scar_h","npc_actual_scar_h"])
	check(game.state.get_item("npc_actual_scar_h").is_empty() and game.expedition.credits==before_coins+sale,"recovered resale credits exact and duplicate UID sells once")
	game.expedition.sell_items(game.state,["npc_actual_scar_h"]);check(game.expedition.credits==before_coins+sale,"missing sold item cannot mint coins")
	# Actual 3.2 corpse migration: preserve a deposited player +100 and account warehouse.
	var old_id:String="raid_bag_%d_old33"%game.world_seed
	var npc:Dictionary=fixture("awm",100,"legacy_npc33");var own:Dictionary=fixture("scar_h",100,"legacy_player33");own._container_player_item=true;own.weapon_skin=SkinCollection.preview_skin("scar_prism","diamond",.2)
	game.world.add_loot_bag(old_id,game.player_pos,[npc,own],"旧版混合尸袋")
	var persisted_bag:Dictionary=game.world.add_loot_bag("raid_bag_1_before_ammo_change",game.player_pos,[{"id":"ammo_762n","qty":200,"rarity":4}],"已生成的旧战利品")
	persisted_bag.enemy_recovery_version=Recovery.VERSION
	var warehouse:Dictionary=fixture("scar_h",100,"warehouse_preserved33");game.expedition.warehouse.append(warehouse);game.save_game(false)
	check(game.load_game(),"unmarked old corpse loads through migration")
	var old:Dictionary=game._find_object(old_id)
	check(game._find_object(persisted_bag.id).contents[0].qty==200,"existing recovered bags retain the already-generated ammo")
	check(item_by_uid(old.contents,npc.uid).upgrade==50 and item_by_uid(old.contents,own.uid).upgrade==100,"old NPC recovers once but stored player top gear stays100")
	check(game.expedition._find(game.state,warehouse.uid).upgrade==100,"formal-style warehouse is never migrated")
	var old_once:Array=old.contents.duplicate(true);game.save_game(false);game.load_game();old=game._find_object(old_id)
	check(plain(old.contents)==plain(old_once),"old corpse migration persists exactly once")
	# Boss chips retain the existing source rules; the recovery curve only touches gear.
	var boss:Dictionary=game.zombies[0].duplicate(true);boss.id="recovery_boss33";boss.kind="boss";boss.loot_dropped=false;boss.loadout=[RaidCatalog.boss_chip_entry(5,RandomNumberGenerator.new())];boss.pos=game.player_pos
	game._raid_enemy_loot(boss);var boss_bag:Dictionary=game._find_object("raid_bag_%d_%s"%[game.world_seed,boss.id])
	check(boss_bag.contents.any(func(item):return GameCatalog.items()[item.id].kind=="plugin" and item.rarity>=5 and not item.has("enemy_original_level")),"boss chip grade and affixes unaffected by equipment recovery")
	check(game.save_game(false),"final isolated save succeeds")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame

func run()->void:
	directory="/tmp/homeward-recovery33-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(directory)
	unit_cases()
	if not OS.get_cmdline_user_args().has("--unit-only"):await actual_cases()
	var report:Dictionary={"version":"3.3","checks":checks,"failures":failures,"errors":errors,"directory":directory,"formal_saves_touched":false,"curve":curve}
	save_json("/tmp/recovery33-results.json",report);print("RECOVERY33 ",checks," checks, ",failures," failures ",JSON.stringify({"directory":directory}))
	await create_timer(.2).timeout;quit(1 if failures else 0)
