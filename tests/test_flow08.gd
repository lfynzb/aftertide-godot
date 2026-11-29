extends SceneTree
var game
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("FLOW08 FAIL: "+label)
func same(a,b)->bool:return JSON.stringify(a)==JSON.stringify(b)
func clear_inventory():
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.shield=0;game.state.buffs.clear()
func equip(id:String,slot:String,tier:int=0)->Dictionary:
	var result:Dictionary=game.state.receive_and_equip({"id":id,"qty":1,"rarity":tier},slot)
	check(result.ok,"fixture equip "+id)
	return game.state.get_equipped(slot)
func make_box(id:String,entries:Array)->Dictionary:
	var box:Dictionary=game.world.add_loot_bag(id,game.player_pos,entries,"测试装备包")
	game.active_container=box.id
	return box
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-flow08-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false)
	game.start_mode("extraction",false);game.hud.close_panels()
	check(game.state.auto_organize,"default auto organize is enabled")
	game.set_auto_organize(false);game.load_game()
	check(not game.state.auto_organize,"manual layout preference survives main save/load")
	game.set_auto_organize(true)
	clear_inventory()
	var gun:Dictionary=equip("glock17","weapon")
	game.expedition.credits=1000000
	var money:int=game.expedition.credits
	var quote:Dictionary=game.ammo_purchase_quote()
	check(quote.ok and quote.rounds==51 and quote.credits>0,"main quote computes empty G17 magazine plus two reserves")
	game.buy_needed_ammo()
	check(gun.ammo==17 and game.state.count_item("ammo_9mm")==34,"direct purchase fills magazine and stores correct reserve")
	check(game.expedition.credits==money-int(quote.credits),"purchase charges shown quote exactly")
	game.load_game();gun=game.state.get_equipped("weapon")
	check(gun.ammo==17 and game.state.count_item("ammo_9mm")==34,"direct purchase immediately persists")
	var warehouse_item:Dictionary=game.state._entry("helmet",1,2)
	game.expedition.warehouse.append(warehouse_item);game.expedition.revision+=1
	var warehouse_uid:String=warehouse_item.uid
	check(game.receive_external_item("warehouse",warehouse_uid,Vector2i(-1,-1),false,"helmet"),"warehouse gear equips directly")
	check(game.state.get_equipped("helmet").uid==warehouse_uid and not game.expedition.warehouse.any(func(e):return e.uid==warehouse_uid),"direct warehouse equip conserves identity and removes source once")
	money=game.expedition.credits
	game.sell_selected_items([warehouse_uid])
	check(game.expedition.credits==money and not game.state.get_item(warehouse_uid).is_empty(),"equipped item cannot be sold from lobby")
	var sale:Dictionary=game.state._entry("medkit",1,4)
	game.expedition.warehouse.append(sale);game.expedition.revision+=1
	var sale_price:int=GameCatalog.item_value(sale)
	game.sell_selected_items([sale.uid])
	check(game.expedition.credits==money+sale_price and not game.expedition.warehouse.any(func(e):return e.uid==sale.uid),"lobby sale of selected warehouse item credits full advertised price")
	# A legacy warehouse may contain item_N IDs beyond the saved next_uid counter.
	var legacy_ammo:Dictionary=game.state._entry("ammo_9mm",30,2);legacy_ammo.uid="item_900"
	var legacy_armor:Dictionary=game.state._entry("helmet",1,3);legacy_armor.uid="item_901"
	game.expedition.warehouse.append(legacy_ammo);game.expedition.warehouse.append(legacy_armor)
	game.state._next_uid=1;game.save_game(false);game.load_game()
	check(game.state._next_uid>901,"legacy load reserves every warehouse UID before any new pickup")
	check(game.receive_external_item("warehouse","item_900"),"legacy warehouse ammunition can be taken through new grid path")
	var all_ids:Dictionary={};var unique:bool=true
	for item in game.state.inventory+game.expedition.warehouse:
		if all_ids.has(item.uid):unique=false
		all_ids[item.uid]=true
	check(unique and not game.expedition._find(game.state,"item_901").is_empty() and game.expedition._find(game.state,"item_901").id=="helmet","new stack IDs cannot collide with another warehouse item")
	game.deploy_raid("dam","normal");game.hud.close_panels()
	money=game.expedition.credits
	game.buy_needed_ammo([{"item_id":"ammo_9mm","rarity":5,"qty":10}])
	check(game.expedition.credits==money,"field UI cannot purchase ammo")
	clear_inventory();game.drops.clear();game.zombies.clear()
	var loot:Dictionary={"id":"plugin_damage","qty":1,"rarity":4,"uid":"ground08_chip","plugin_affixes":[{"id":"power","value":0.2}],"favorite":false}
	if not game.state.catalog.has(loot.id):loot.id="plugin_overclock"
	game._add_entry_drop(game.player_pos+Vector2(20,0),loot)
	var count:int=game.state.inventory.size()
	game._interact()
	check(game.hud.panel_name=="loot" and game.state.inventory.size()==count and game.drops.size()==1,"E previews ground loot without accidentally picking up")
	var rows:Array=game.external_items("loot")
	check(rows.size()==1 and rows[0].item.plugin_affixes[0].value==0.2,"ground grid exposes complete chip metadata")
	check(game.receive_external_item("loot",rows[0].key),"explicit ground pickup succeeds")
	check(game.drops.is_empty() and game.state.get_item("ground08_chip").plugin_affixes[0].value==0.2,"ground pickup preserves chip identity and affix")
	check(not game.receive_external_item("loot",rows[0].key),"stale ground drag cannot duplicate an item")
	clear_inventory()
	equip("light_pack","backpack")
	var incoming:Dictionary={"uid":"box08_rifle","id":"m4a1","qty":1,"rarity":4,"upgrade":20,"progression_version":1,"ammo":11,"ammo_rarity":3,"attachments":{"optic":"red_dot"},"plugins":[]}
	var box:Dictionary=make_box("box08",[incoming,{"uid":"box08_cap","id":"cap","qty":1,"rarity":1},{"id":"ammo_9mm","qty":180,"rarity":2}])
	rows=game.external_items("loot")
	var rifle_key:String=rows[0].key
	var cap_key:String=rows[1].key
	check(game.receive_external_item("loot",rifle_key,Vector2i(-1,-1),false,"secondary"),"field rifle drags directly to secondary slot")
	var received:Dictionary=game.state.get_equipped("secondary")
	check(received.uid=="box08_rifle" and received.ammo==11 and received.attachments.optic=="red_dot" and received.upgrade==20,"direct field equip preserves magazine, mods, level and identity")
	check(received.raid_found==game.raid_number,"direct field equip records current raid origin")
	check(game.receive_external_item("loot",cap_key,Vector2i(-1,-1),false,"helmet"),"stable key still selects correct item after earlier source removal")
	check(game.state.get_equipped("helmet").id=="cap","stable key did not take next ammunition stack")
	rows=game.external_items("loot")
	check(game.receive_external_item("loot",rows[0].key,Vector2i(3,2),false),"external ammo stack can be placed at explicit cell")
	var ammo:Dictionary=game.state.inventory.filter(func(e):return e.id=="ammo_9mm")[0]
	check(ammo.grid_x==3 and ammo.grid_y==2 and ammo.qty==60 and int(box.contents[0].qty)==120,"explicit drag respects position with auto on and leaves excess in container")
	check(not ammo.has("_loot_key") and not ammo.has("pos"),"source UI metadata does not contaminate physical inventory")
	var before_state:Dictionary=game.state.serialize()
	var before_source:Array=box.contents.duplicate(true)
	check(not game.receive_external_item("loot",rows[0].key,Vector2i(3,2),false),"overlapping external drag is rejected")
	check(same(game.state.serialize(),before_state) and same(box.contents,before_source),"failed drag leaves inventory, UIDs and source unchanged")
	game.take_all_loot()
	check(game.state.count_item("ammo_9mm")==180 and box.contents.is_empty(),"take-all after partial drag preserves total rounds")
	clear_inventory();equip("light_pack","backpack")
	for i in range(48):game.state.add_item("ammo_9mm",60,i%6)
	check(game.state.occupied_cells()==48,"fixture fills small bag")
	box=make_box("box08_bag",[{"uid":"large08","id":"military_pack","qty":1,"rarity":3}])
	rows=game.external_items("loot")
	check(game.receive_external_item("loot",rows[0].key,Vector2i(-1,-1),false,"backpack"),"full bag can directly equip larger external backpack")
	check(game.state.get_equipped("backpack").uid=="large08" and game.state.count_item("ammo_9mm")==48*60 and game.state.count_item("light_pack")==1,"backpack replacement preserves all contents and folded old bag")
	# The smaller replacement cannot swallow a full larger bag.
	game.state.add_item("ammo_9mm",60*60,0)
	box=make_box("box08_small",[{"uid":"small08","id":"light_pack","qty":1,"rarity":0}]);rows=game.external_items("loot")
	before_state=game.state.serialize();before_source=box.contents.duplicate(true)
	check(not game.receive_external_item("loot",rows[0].key,Vector2i(-1,-1),false,"backpack"),"too-small direct replacement is refused")
	check(same(game.state.serialize(),before_state) and same(box.contents,before_source),"failed backpack replacement rolls back both sides")
	# Boss leash state round-trip never heals or teleports a boss on loading.
	game.save_game(false);game.load_game()
	var bosses:Array=game.zombies.filter(func(z):return z.kind=="boss")
	if not bosses.is_empty():
		var boss:Dictionary=bosses[0]
		boss.health=37;boss.shield=0;boss.leashing=true;boss.boss_action="return"
		var home:Vector2=boss.home;boss.pos=home+Vector2(50,0)
		game.save_game(false);game.load_game()
		boss=game.zombies.filter(func(z):return z.kind=="boss")[0]
		check(boss.leashing and boss.boss_action=="return" and boss.health==37 and boss.shield==0 and boss.home==home,"saved retreat preserves home, wounds and return state")
	else:check(false,"dam boss exists for persistence test")
	print("FLOW08_RESULT: %d checks, %d failures"%[checks,failures])
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	await create_timer(0.1).timeout
	quit(1 if failures else 0)
