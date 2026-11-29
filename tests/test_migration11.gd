extends SceneTree
const Catalog=preload("res://scripts/catalog.gd")
var game
var checks:int=0
var failures:int=0
var records:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("MIGRATION11 FAIL: "+label)
	records.append({"label":label,"ok":ok})
func packet(id:String,uid:String,qty:int=1,tier:int=-1)->Dictionary:
	return {"id":id,"uid":uid,"qty":qty,"rarity":(6 if id=="rainbow_packet_648" else 5) if tier<0 else tier,"grid_x":2,"grid_y":1,"rotated":false,"favorite":false,"raid_found":6}
func certificate(item:Dictionary,uid:String,qty:int,unit:int,label:String):
	check(item.id=="legacy_manifest" and str(item.get("uid",""))==uid and int(item.qty)==qty,label+" identity and quantity")
	check(Catalog.item_value(item)==unit*qty,label+" exact old value")
func has_retired(value)->bool:
	if value is Dictionary:
		if str(value.get("id","")) in Catalog.RETIRED_COLLECTIBLES:return true
		for child in value.values():
			if has_retired(child):return true
	elif value is Array:
		if value.size()>0 and value[0] is String and str(value[0]) in Catalog.RETIRED_COLLECTIBLES:return true
		for child in value:
			if has_retired(child):return true
	return false
func _initialize():call_deferred("run")
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/private/tmp/homeward-migration11-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false)
	game.start_mode("extraction",false);game.hud.close_panels()
	game.expedition.credits=100000000;game.deploy_raid("dam","normal");game.hud.close_panels()
	check(game.in_raid and game.save_path.begins_with("/private/tmp/"),"test uses isolated temporary campaign")
	pure_migration()
	load_paths()
	var report:Dictionary={"checks":checks,"failures":failures,"cases":records,"isolated_save_directory":game.save_directory_override}
	var file=FileAccess.open("/private/tmp/systems11-migration-report.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"  "));file.close()
	print("MIGRATION11_CHECKS=%d FAILURES=%d"%[checks,failures])
	quit(1 if failures else 0)
func pure_migration():
	var tuple:Array=["red_packet_88",3,3,0,{"uid":"tuple_custom","favorite":true,"grid_x":4,"grid_y":2,"rotated":true,"raid_found":99}]
	var tree:Dictionary={"inventory":[packet("red_packet_88","carry",2)],"warehouse":[packet("rainbow_packet_648","stash",4)],"drop":{"id":"rainbow_packet_648","qty":1,"saved_item":packet("rainbow_packet_648","saved_drop")},"enemies":[{"loadout":[packet("red_packet_88","enemy",2)]}],"containers":[{"contents":[packet("red_packet_88","contents")],"items":[tuple]}]}
	game._migrate_retired_items(tree)
	check(not has_retired(tree),"recursive migration covers dictionaries and raw tuples")
	certificate(tree.inventory[0],"carry",2,8800000,"recursive carry")
	certificate(tree.warehouse[0],"stash",4,64800000,"recursive warehouse")
	certificate(tree.drop.saved_item,"saved_drop",1,64800000,"recursive saved-item ground drop")
	certificate(tree.enemies[0].loadout[0],"enemy",2,8800000,"recursive enemy loadout")
	certificate(tree.containers[0].contents[0],"contents",1,8800000,"recursive physical container")
	certificate(tuple[4],"tuple_custom",3,660000,"tuple metadata")
	check(tuple[0]=="legacy_manifest" and tuple[2]==3 and tuple[4].grid_x==4 and tuple[4].grid_y==2 and tuple[4].rotated and tuple[4].favorite and tuple[4].raid_found==99,"tuple migration retains grade position favorite and origin")
	var before:Dictionary=tree.duplicate(true);game._migrate_retired_items(tree)
	check(tree==before,"entire recursive migration idempotent")
	var object:Dictionary={"items":[tuple]};game._ensure_container_contents(object)
	certificate(object.contents[0],"tuple_custom",3,660000,"converted tuple creates exact physical object")
func load_paths():
	game.save_game(false)
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	data.version=6;data.game_version="1.0.0"
	data.expedition.credits=123456789
	data.expedition.warehouse=[packet("rainbow_packet_648","warehouse_old",2)]
	data.expedition.collection_log={"red_packet_88":{"count":2,"first_raid":3,"tier":"black"},"rainbow_packet_648":{"count":1,"first_raid":4,"tier":"black"},"stellar_heart":{"count":1,"first_raid":2,"tier":"black"}}
	var bag:Dictionary=game.state._entry("military_pack",1,0);bag.grid_x=-1;bag.grid_y=-1
	var carried:Dictionary=packet("red_packet_88","carry_old",2);carried.grid_x=3;carried.grid_y=2;carried.favorite=true
	var rainbow:Dictionary=packet("rainbow_packet_648","carry_rainbow");rainbow.grid_x=7;rainbow.grid_y=4;rainbow.rotated=true
	data.state.inventory=[bag,carried,rainbow];data.state.auto_organize=false
	for slot in data.state.equipped:data.state.equipped[slot]=""
	data.state.equipped.backpack=bag.uid;data.state.next_uid=1
	var zone:Dictionary=data.zones.dam
	var origin:Array=zone.player
	zone.structures=[{"type":"chest","pos":origin.duplicate(),"hp":100,"storage":[packet("rainbow_packet_648","chest_old",2)]}]
	zone.drops=[{"id":"rainbow_packet_648","qty":1,"pos":origin.duplicate(),"saved_item":packet("rainbow_packet_648","drop_saved")},{"id":"red_packet_88","qty":2,"uid":"drop_plain","rarity":5,"pos":origin.duplicate(),"grid_x":-2,"grid_y":-2}]
	zone.objects.append({"id":"migration_dynamic","dynamic_loot":true,"name":"旧遗物背包","pos":origin.duplicate(),"contents":[packet("red_packet_88","contents_old",2)],"searched":false})
	var crate:Dictionary=game.world.objects.filter(func(o):return o.type=="crate")[0]
	var crate_saved:Dictionary=zone.objects.filter(func(o):return o.id==crate.id)[0]
	crate_saved.erase("contents");crate_saved.raid_items=[["red_packet_88",2,5],["rainbow_packet_648",1,6,0,{"uid":"tuple_saved","grid_x":4,"grid_y":4,"favorite":true}]]
	var enemy:Dictionary=zone.enemies[0];var enemy_id:String=str(enemy.id)
	enemy.loadout.append(packet("rainbow_packet_648","enemy_old"));enemy.health=37
	data.zones.city={"player":[1000,1000],"structures":[{"storage":[packet("red_packet_88","inactive_chest",3)]}],"objects":[{"contents":[packet("rainbow_packet_648","inactive_contents")]}],"enemies":[{"loadout":[packet("red_packet_88","inactive_enemy")]}],"drops":[{"saved_item":packet("rainbow_packet_648","inactive_drop")}]}
	var raw:String=JSON.stringify(data)
	var file=FileAccess.open(game.save_path,FileAccess.WRITE);file.store_string(raw);file.close()
	check(game.load_game(),"version6 full save migrates and loads")
	check(FileAccess.get_file_as_string(game.save_path+".pre11.bak")==raw,"pre11 backup is byte-for-byte original")
	check(game.expedition.credits==123456789,"migration never pays out retired value automatically")
	certificate(game.state.get_item("carry_old"),"carry_old",2,8800000,"loaded carried red")
	certificate(game.state.get_item("carry_rainbow"),"carry_rainbow",1,64800000,"loaded carried rainbow")
	var actual:Dictionary=game.state.get_item("carry_old")
	check(actual.grid_x==3 and actual.grid_y==2 and actual.favorite,"loaded carried red keeps manual layout and favorite")
	actual=game.state.get_item("carry_rainbow")
	check(actual.grid_x==7 and actual.grid_y==4 and actual.rotated and game.state.item_size(actual)==Vector2i(3,2),"loaded rainbow keeps rotated original footprint")
	certificate(game.expedition.warehouse[0],"warehouse_old",2,64800000,"loaded warehouse")
	certificate(game.world.structures[0].storage[0],"chest_old",2,64800000,"loaded constructed chest")
	certificate(game.drops[0].saved_item,"drop_saved",1,64800000,"loaded dropped saved item")
	certificate(game.drops[1],"drop_plain",2,8800000,"loaded ordinary ground drop")
	var migrated_enemy:Dictionary=game.zombies.filter(func(z):return z.id==enemy_id)[0]
	certificate(migrated_enemy.loadout.filter(func(i):return i.get("uid","")=="enemy_old")[0],"enemy_old",1,64800000,"loaded enemy pack")
	check(migrated_enemy.health==37 and game.zombies.size()==zone.enemies.size(),"existing enemy count and health not rerolled during migration")
	var dynamic:Dictionary=game._find_object("migration_dynamic")
	certificate(dynamic.contents[0],"contents_old",2,8800000,"loaded dynamic container contents")
	var restored_crate:Dictionary=game._find_object(str(crate.id));game._ensure_container_contents(restored_crate)
	check(restored_crate.contents.size()==2 and Catalog.item_value(restored_crate.contents[0])==17600000,"loaded unopened old tuple crate keeps quantity and value")
	certificate(restored_crate.contents[1],"tuple_saved",1,64800000,"loaded tuple metadata")
	check(restored_crate.contents[1].favorite,"loaded tuple retains favorite lock")
	check(not game.expedition.collection_log.has("red_packet_88") and not game.expedition.collection_log.has("rainbow_packet_648") and game.expedition.collection_log.has("stellar_heart"),"only retired codex records removed")
	check(not has_retired(game.zone_states.city),"inactive region migrates every nested item too")
	check(Catalog.item_value(game.zone_states.city.structures[0].storage[0])==26400000,"inactive chest value remains exact")
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	check(int(saved.version)==7 and not has_retired(saved),"successful migration rewrites current save without retired IDs")
	var before_wallet:int=game.expedition.credits;var before_carry:Dictionary=game.state.serialize()
	var loaded_again:bool=game.load_game()
	check(loaded_again and game.state.serialize()==before_carry and game.expedition.credits==before_wallet,"repeated version7 load is idempotent")
	check(FileAccess.get_file_as_string(game.save_path+".pre11.bak")==raw,"repeat load never overwrites original backup")
	# Classic remains independent and cross-mode payloads are refused before state changes.
	var wrong:Dictionary=saved.duplicate(true);wrong.mode="classic";wrong.active_zone="dam"
	file=FileAccess.open(game.save_path,FileAccess.WRITE);file.store_string(JSON.stringify(wrong));file.close()
	before_carry=game.state.serialize()
	check(not game.load_game() and game.state.serialize()==before_carry and game.game_mode=="extraction","classic/raid mismatched save rejected without changing current session")
	file=FileAccess.open(game.save_path,FileAccess.WRITE);file.store_string(JSON.stringify(saved));file.close()
