extends SceneTree
## Exercise migration against an isolated on-disk formal profile and reload the result.
const Retired = preload("res://scripts/retired_night_chips.gd")
const Codes = preload("res://scripts/formal_item_codes.gd")
const Insurance = preload("res://scripts/raid_insurance.gd")
const Gear = {
	"plugin_night_ranged":["glock17","weapon","damage"],
	"plugin_night_melee":["crowbar","secondary","melee_impact"],
	"plugin_night_armor":["vest","vest","armor"],
	"plugin_night_storage":["cargo_pack","backpack","hauler"]
}
var checks:=0
var errors: Array[String]=[]

func _initialize() -> void:run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:errors.append(label)

func old_chip(id:String,uid:String,affix:String) -> Dictionary:
	return {"id":id,"uid":uid,"qty":1,"rarity":5,"favorite":true,"plugin_locks":[0],
		"plugin_affixes":[{"id":affix,"rarity":5,"value":0.13}],"dark_chip":true}

func host(id:String,stored:bool) -> Dictionary:
	var spec: Array=Gear[id]
	var suffix := ("-bank" if stored else "-equipped")+id
	var old:=old_chip(id,"converted"+suffix,spec[2])
	var standard := {"id":Retired.REPLACEMENTS[id],"uid":"original"+suffix,"qty":1,"rarity":2,"favorite":false}
	var chips := [old,standard] if stored else [standard,old]
	return {"id":spec[0],"uid":"host"+suffix,"qty":1,"upgrade":50,"rarity":5,
		"plugins":[chips[0].id,chips[1].id],"plugin_instances":chips,"element":"dark" if id=="plugin_night_ranged" else ""}

func verify_host(item:Dictionary,id:String,stored:bool) -> void:
	var suffix := ("-bank" if stored else "-equipped")+id
	check(item.get("uid","")=="host"+suffix,suffix+" host preserved in original location")
	var chips:=GameCatalog.installed_plugins(item)
	check(chips.size()==2,suffix+" both mounted models kept")
	if chips.size()!=2:return
	var converted: Dictionary=chips[0 if stored else 1]
	var original: Dictionary=chips[1 if stored else 0]
	check(converted.id==Retired.REPLACEMENTS[id] and converted.rarity==5 and converted.uid=="converted"+suffix,suffix+" red successor identity")
	check(converted.favorite and converted.plugin_locks==[0] and converted.get("legacy_chip_id","")==id,suffix+" retained lock and migration marker")
	check(original.id==converted.id and original.rarity==2 and original.uid=="original"+suffix,suffix+" original chip quality/identity preserved")
	if id=="plugin_night_ranged":check(item.get("element","")=="dark",suffix+" dark elemental enchantment survives")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var dir:String=args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-022-retired-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(dir)
	var game=load("res://main.tscn").instantiate()
	game.save_directory_override=dir
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"迁移验收").is_empty(),"create isolated formal profile")
	var path:String=game.save_path
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	for id:String in Retired.REPLACEMENTS:
		var carrying:=host(id,false)
		saved.state.inventory.append(carrying)
		saved.state.equipped[Gear[id][1]]=carrying.uid
		saved.expedition.warehouse.append(host(id,true))
		var loose:=old_chip(id,"loose"+id,Gear[id][2])
		saved.expedition.warehouse.append(loose)
		check(not Codes.index().has(id) and not GameCatalog.items().has(id),id+" no public registration")
		var replacement:=Codes._reward_for_serial(id)
		check(replacement.get("id","")==Retired.REPLACEMENTS[id] and replacement.get("quality",-1)==5,id+" historical signed serial resolves to red replacement")
	saved.state.inventory.append(old_chip("plugin_night_ranged","pocket-legacy","damage"))
	saved.expedition.warehouse.append({"id":"core_dark","uid":"keep-core","qty":3,"rarity":5})
	check(game.save_io.write_json(path,saved),"install isolated 0.2.1 fixture")
	for iteration in 2:
		check(game.load_game(),"load profile %d"%iteration)
		var parsed:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(game.state.flags.get("night_chips_converted_022",false) and parsed.state.flags.get("night_chips_converted_022",false),"conversion committed atomically")
		for id:String in Retired.REPLACEMENTS:
			verify_host(game.state.get_equipped(Gear[id][1]),id,false)
			verify_host(game.state._item_in(game.expedition.warehouse,"host-bank"+id),id,true)
			var loose: Dictionary=game.state._item_in(game.expedition.warehouse,"loose"+id)
			check(loose.get("id","")==Retired.REPLACEMENTS[id] and loose.rarity==5 and loose.favorite and loose.plugin_locks==[0],id+" loose bank chip "+str(iteration))
		var pocket: Dictionary=game.state.get_item("pocket-legacy")
		check(pocket.get("id","")=="plugin_damage" and pocket.rarity==5 and pocket.favorite,"carried loose chip")
		check(game.state._item_in(game.expedition.warehouse,"keep-core").get("qty",0)==3,"dark core stack preserved")
		var notes:Dictionary={}
		game._migrate_retired_items(parsed,notes)
		check(notes.is_empty(),"second pass idle")
		check(game.save_game(false),"normal save")
	var extra: Dictionary={"raid":{"insurance":{"kind":"weapons","covered":[host("plugin_night_ranged",false)]}},
		"zones":{"dam":{"bag":[["plugin_night_armor",2,5,0,{"uid":"corpse-1","favorite":true}]]}}}
	var events: Dictionary={}
	game._migrate_retired_items(extra,events)
	var policy:=Insurance.restored(extra.raid.insurance)
	verify_host(policy.covered.front(),"plugin_night_ranged",false)
	var bag: Array=extra.zones.dam.bag.front()
	check(events.has("retired_night_chips") and bag[0]=="plugin_armor" and bag[1]==2 and bag[4].uid=="corpse-1" and bag[4].favorite,"corpse/container tuple keeps qty and metadata")
	print("RETIRED_CHIPS_022 "+JSON.stringify({"checks":checks,"errors":errors}))
	game.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
