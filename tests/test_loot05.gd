extends SceneTree
const State=preload("res://scripts/survival.gd")
const Expedition=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
const Raids=preload("res://scripts/raid_catalog.gd")
var checks:int=0
var failures:int=0
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("FAIL: "+label)
func empty_state():
	var state=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func pack_state():
	var state=empty_state()
	state.add_item("military_pack");state.use_item(state.inventory.back().uid)
	return state
func find(state,id:String)->Dictionary:
	for entry in state.inventory:
		if entry.id==id:return entry
	return {}
func full_state():
	var state=empty_state()
	while state.add_item("tech_core"):pass
	return state
func _initialize():
	test_physical_pickup_and_settlement()
	test_migration()
	test_typed_loot_and_loadouts()
	print("%s: %d physical loot / migration / enemy equipment checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(1 if failures else 0)
func test_physical_pickup_and_settlement():
	var state=pack_state();var economy=Expedition.new();economy.begin_raid(7)
	var bank:int=economy.credits
	for source in [{"id":"ammo_9mm","qty":25,"rarity":4},{"id":"medkit","qty":1,"rarity":2},{"id":"adrenaline","qty":1,"rarity":3},{"id":"suppressor","qty":1,"rarity":3},{"id":"dam_badge","qty":1,"rarity":0}]:
		var original:Dictionary=source.duplicate(true)
		var result:Dictionary=economy.collect_loot(state,source,"black")
		check(result.ok and not result.converted and result.coins==0 and state.count_item(source.id)==int(source.qty),"every loot kind enters physical inventory: "+source.id)
		check(source==original and find(state,source.id).rarity==source.rarity and find(state,source.id).raid_found==7,"pickup preserves quality and records origin without mutating container")
	check(economy.credits==bank and economy.pending_coins==0 and economy.collection_log.is_empty(),"pickup neither awards money nor unlocks codex")
	var fragments=pack_state()
	var stack:Dictionary={"id":"ammo_556","uid":"enemy_ammo_stack","qty":17,"rarity":5,"raid_found":7,"custom_marker":"retained"}
	check(economy.collect_loot(fragments,stack,"black").ok and economy.collect_loot(fragments,stack,"black").ok,"successive partial pickups from one corpse stack remain possible")
	var fragment_ids:Dictionary={};var fragments_valid:bool=true
	for item in fragments.inventory:
		if item.id!="ammo_556":continue
		fragment_ids[item.uid]=true
		if item.uid==stack.uid or item.rarity!=5 or item.raid_found!=7 or item.custom_marker!="retained":fragments_valid=false
	check(fragments.count_item("ammo_556")==34 and fragment_ids.size()==2 and fragments_valid and stack.qty==17,"split stacks get independent identity without losing quality/provenance metadata")
	var full=full_state();var snapshot:Dictionary=full.serialize()
	for id in ["ammo_9mm","medkit","dam_badge","glock17"]:
		var source:Dictionary={"id":id,"qty":1,"rarity":2}
		check(not economy.collect_loot(full,source,"normal").ok and full.serialize()==snapshot,"full bag rejects all physical loot atomically: "+id)
	var found:Dictionary=find(state,"dam_badge")
	var drop:Dictionary=state.extract_entry(found.uid)
	check(state.insert_entry(drop) and find(state,"dam_badge").raid_found==7,"drop and recover retain raid provenance")
	economy.collect_loot(state,{"id":"lab_glass_slide","qty":1,"rarity":0},"black")
	var left_behind:Dictionary=state.extract_entry(find(state,"lab_glass_slide").uid)
	var old:Dictionary=state._entry("harbor_token",1,0);old.raid_found=6;old.raid_extracted=6;state.insert_entry(old)
	var bought:Dictionary=state._entry("dam_silver_coin",1,2);state.insert_entry(bought)
	var loaded=Expedition.new();loaded.deserialize(economy.serialize())
	check(loaded.current_raid_id==7 and loaded.pending_coins==0,"midraid save preserves physical provenance context")
	var quantity:int=state.inventory.size()
	var settlement:Dictionary=loaded.settle_raid(true,7,"black",state.inventory)
	check(settlement.banked==0 and loaded.credits==bank and state.inventory.size()==quantity,"successful extraction keeps real items and grants no automatic currency")
	check(settlement.new_collections==["dam_badge"] and loaded.collection_log.dam_badge.count==1,"codex records only this raid's still-carried collectibles")
	check(not loaded.collection_log.has("lab_glass_slide") and not loaded.collection_log.has("harbor_token") and not loaded.collection_log.has("dam_silver_coin"),"discarded purchased and old collectibles cannot unlock")
	var reloaded=Expedition.new();reloaded.deserialize(loaded.serialize())
	check(reloaded.settle_raid(true,7,"black",state.inventory).new_collections.is_empty() and reloaded.collection_log.dam_badge.count==1,"settlement cannot duplicate discovery after reload")
	reloaded.begin_raid(8)
	check(reloaded.collect_loot(state,{"id":"stellar_heart","qty":1,"rarity":5},"black").ok,"red heart takes real grid space")
	reloaded.settle_raid(false,8,"black",state.inventory)
	check(not reloaded.collection_log.has("stellar_heart") and reloaded.credits==bank,"death never credits found collectible or account")
	reloaded.begin_raid(9)
	reloaded.settle_raid(true,9,"normal",state.inventory)
	check(reloaded.collection_log.dam_badge.count==1 and not reloaded.collection_log.has("stellar_heart"),"reentering with earlier items cannot farm discovery counts")
	found=find(state,"dam_badge")
	var price:int=Catalog.item_value(found)
	reloaded.store(state,found.uid)
	check(reloaded.sell_items(state,[found.uid,found.uid]).begins_with("已出售") and reloaded.credits==bank+price,"explicit selected sale adds fixed value exactly once")
	check(left_behind.id=="lab_glass_slide","uncollected source item remains recoverable")
func test_migration():
	for in_raid in [false,true]:
		var state=full_state() if in_raid else pack_state()
		var economy=Expedition.new();economy.economy_version=2;economy.credits=1234;economy.pending_coins=87654;economy.pending_collections={"stellar_heart":1};economy.current_raid_id=12
		var supplies:Dictionary=state._entry("water",2,0)
		economy.warehouse.append(supplies)
		var original:Array=state.inventory.duplicate(true)
		var message:String=economy.migrate_physical_loot(state,in_raid)
		check(message.contains("87654") and economy.credits==1234 and economy.pending_coins==0 and economy.pending_collections.is_empty() and economy.economy_version==4,"migration retains value without minting account coins")
		var manifests:Array=[]
		for item in (state.inventory if in_raid else economy.warehouse):
			if item.id=="legacy_manifest":manifests.append(item)
		check(manifests.size()==1 and Catalog.item_value(manifests[0])==87654,"legacy automatic income becomes one exactly valued physical voucher")
		check(economy.warehouse.has(supplies) and state.inventory.slice(0,original.size())==original,"migration never sells or rearranges old supplies")
		if in_raid:check(state.overflow_items().has(manifests[0]) and manifests[0].raid_found==12,"full inventory migration keeps voucher in visible recovery tray")
		var snapshot:Dictionary=economy.serialize();var carry:Dictionary=state.serialize()
		check(economy.migrate_physical_loot(state,in_raid).contains("无需重复") and economy.serialize()==snapshot and state.serialize()==carry,"physical migration is idempotent")
	var old=Expedition.new();old.economy_version=1
	var state=pack_state();state.add_item("scrap",5)
	old.warehouse.append(state._entry("wood",12,0))
	old.migrate_legacy_materials(state)
	check(old.material_count(state,"scrap")==5 and old.material_count(state,"wood")==12,"old compatibility migration never liquidates physical materials")
func test_typed_loot_and_loadouts():
	var catalogue:Dictionary=Catalog.items()
	var rng=RandomNumberGenerator.new();rng.seed=5921
	for zone in Raids.maps():
		for tier in Raids.tiers():
			for kind in ["weapons","medical","ammo","tech","office","secure","food","tools","fuel","house","gear"]:
				var kinds_ok:bool=true;var forbidden:bool=false;var bad_red:bool=false
				for i in range(40):
					for item in Raids.roll_loot([["wood",30],["water",5],["boat_key",1]],kind,zone,tier,rng):
						var data:Dictionary=catalogue[item[0]]
						if data.kind in ["food","material","quest"]:forbidden=true
						if not int(item[2]) in range(6):kinds_ok=false
						if data.kind=="collectible" and int(item[2])==5 and kind!="secure":bad_red=true
						if kind=="weapons" and data.kind not in ["gun","attachment","plugin"]:kinds_ok=false
						if kind=="medical" and data.kind!="medicine":kinds_ok=false
						if kind=="ammo" and data.kind!="ammo":kinds_ok=false
						if kind in ["tech","office","secure"] and data.kind!="collectible":kinds_ok=false
				check(kinds_ok and not forbidden and not bad_red,"typed physical loot restricts contents correctly: %s/%s/%s"%[zone,tier,kind])
			for kind in ["gunner","elite"]:
				for i in range(12):
					var loadout:Array=Raids.enemy_loadout(kind,zone,tier,rng)
					var slots:Dictionary={};var collectibles:int=0;var medicines:int=0;var ammo:Dictionary={};var quality_ok:bool=true
					for item in loadout:
						var data:Dictionary=catalogue[item.id]
						if data.kind=="equipment":slots[data.slot]=true
						if data.kind=="collectible":collectibles+=int(item.qty)
						if data.kind=="medicine":medicines+=1
						if data.kind=="ammo":ammo=item
						if int(item.rarity)<0 or int(item.rarity)>5:quality_ok=false
					var gun:Dictionary=loadout[0]
					check(catalogue[gun.id].kind=="gun" and ammo.id==catalogue[gun.id].ammo_type and ammo.rarity==gun.ammo_rarity and int(gun.ammo)>0,"enemy held gun and real ammunition loadout match")
					check(slots.has_all(["helmet","vest","legs","rig","backpack"]) and collectibles>=1 and collectibles<=3 and medicines>0 and quality_ok,"armed enemy carries complete lootable kit and 1-3 valuables")
	var same=RandomNumberGenerator.new();rng.seed=17;same.seed=17
	check(Raids.enemy_loadout("elite","harbor","black",rng)==Raids.enemy_loadout("elite","harbor","black",same),"enemy loadout is generated deterministically once")
