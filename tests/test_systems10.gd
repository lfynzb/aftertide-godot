extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func empty()->SurvivalState:
	var state=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func equip(state:SurvivalState,id:String,slot:String,tier:int=0)->Dictionary:
	var result:Dictionary=state.receive_and_equip({"id":id,"qty":1,"rarity":tier},slot)
	check(result.ok,"fixture equip "+id)
	return state.get_equipped(slot)
func unique(state:SurvivalState,economy:ExpeditionState)->bool:
	var seen:Dictionary={}
	for item in state.inventory+economy.warehouse:
		if seen.has(str(item.uid)):return false
		seen[str(item.uid)]=true
	return true
func valid(state:SurvivalState)->bool:
	for item in state.inventory:
		if item.uid in state.equipped.values():
			if item.grid_x!=-1 or item.grid_y!=-1:return false
		elif not state.can_place(str(item.uid),Vector2i(item.grid_x,item.grid_y),bool(item.rotated)):return false
	return true
func _initialize():
	weapons();rainbow();presets();slot_purchases();packing_performance()
	print("%s: %d systems 1.0 checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(0 if failures==0 else 1)
func weapons():
	var items:Dictionary=Catalog.items();var count:int=0
	for id in items:
		if items[id].kind!="gun":continue
		count+=1
		var plain:Dictionary={"id":id,"rarity":0,"upgrade":0,"progression_version":1}
		var stats:Dictionary=Catalog.weapon_stats(plain)
		check(items.has(str(stats.ammo_type)) and items[stats.ammo_type].kind=="ammo","valid caliber "+id)
		check(stats.view_range>=1.0 and stats.accuracy>0 and stats.noise>0,"every ranged model has real sight accuracy and noise stats "+id)
		check(Economy.shop_offers().has(id) and Economy.shop_offers()[id].rarity==0,"new model shop white +0 "+id)
	check(count>=25,"at least twenty-five firearm and bow models")
	check(items.awm.ammo_type=="ammo_338" and items.barrett_m82.ammo_type=="ammo_50bmg" and items.compound_bow.ammo_type=="ammo_arrow","special weapons have independent calibers")
	check(items.compound_bow.noise<100 and items.barrett_m82.noise>items.m4a1.noise,"bow is quiet and heavy sniper has wider sound propagation")
	check(items.saiga12.gun_class=="shotgun" and items.ksg.magazine==14,"additional shotguns are genuinely distinct")
	var gun:Dictionary={"id":"awm","rarity":0,"upgrade":0,"progression_version":1}
	var bare:Dictionary=Catalog.weapon_stats(gun)
	gun.attachments={"optic":"scope_8x"}
	var scoped:Dictionary=Catalog.weapon_stats(gun)
	check(is_equal_approx(float(scoped.view_range),float(bare.view_range)*1.42) and scoped.accuracy>bare.accuracy and scoped.range>bare.range,"8x scope expands actual visible extent and precision")
	gun.attachments={};gun.affixes=[{"id":"vision","value":0.2},{"id":"precision","value":0.3},{"id":"suppression","value":0.35}]
	var rolled:Dictionary=Catalog.weapon_stats(gun)
	check(is_equal_approx(float(rolled.view_range),float(bare.view_range)*1.2) and is_equal_approx(float(rolled.accuracy),float(bare.accuracy)*1.3),"sight and accuracy affixes modify shared actual weapon stats")
	check(is_equal_approx(float(rolled.noise),float(bare.noise)*0.65),"sound affix directly reduces audible radius")
	var state:SurvivalState=empty();var bow:Dictionary=equip(state,"compound_bow","weapon",2)
	state.add_item("ammo_arrow",3,2);state.reload_weapon(str(bow.uid))
	check(bow.ammo==1 and bow.ammo_rarity==2 and state.count_ammo("ammo_arrow",2)==2,"bow uses the same transactional selected-grade reload")
	var old:Dictionary=state.serialize();var restored:SurvivalState=State.new();restored.deserialize(old)
	check(restored.get_active_weapon().id=="compound_bow" and restored.weapon_stats().noise<100,"new weapon and ammunition survive save")
	check(not Catalog.plugin_compatible({"id":"knife"},"plugin_damage",{"plugin_affixes":[{"id":"precision","value":0.2}]}),"melee rejects ranged-only precision chip instead of silently ignoring it")
func rainbow():
	var state:SurvivalState=empty();var economy:ExpeditionState=Economy.new()
	check(Catalog.RARITY_NAMES.size()==7 and Catalog.RARITY_COLORS.size()==7,"gear and chips now share seven qualities")
	for id in ["stellar_heart","stellar_tear"]:
		check(Catalog.collectible_defs().has(id) and state.add_item(id),"special collectible remains physical "+id)
	check(not Catalog.items().has("red_packet_88") and not Catalog.items().has("rainbow_packet_648"),"retired packets no longer spawn")
	check(Catalog.quality_tier({"id":"glock17","rarity":6})==6 and Catalog.quality_tier({"id":"ammo_9mm","rarity":6})==5,"gear now supports rainbow while ammo remains six tiers")
	var legacy:Dictionary={"id":"rainbow_packet_648","uid":"legacy_rainbow","rarity":6,"qty":1}
	check(Catalog.migrate_retired_entry(legacy) and Catalog.item_value(legacy)==64800000,"old rainbow migrates to exact-value physical certificate")
	check(state.insert_entry(legacy),"migrated rainbow certificate fits backpack")
	var uid:String=str(legacy.uid)
	check(Catalog.item_value({"id":"stellar_tear","rarity":5})==Catalog.item_value({"id":"stellar_heart","rarity":5}),"heart and tear keep equal top-red values")
	var saved:Dictionary=state.serialize();var restored:SurvivalState=State.new();restored.deserialize(saved)
	check(restored.get_item(uid).rarity==6 and restored.get_item(uid).uid==uid,"retired rainbow certificate preserves saved color and UID")
	check(economy.store(state,uid).begins_with("已入库"),"certificate may move to warehouse")
	var saved_economy:Dictionary=economy.serialize();var copied:ExpeditionState=Economy.new();copied.deserialize(saved_economy)
	check(copied.warehouse[0].rarity==6 and copied.warehouse[0].uid==uid,"warehouse preserves retired certificate")
	check(copied.retrieve(state,uid).begins_with("已取回") and state.get_item(uid).rarity==6,"warehouse return preserves certificate value data")
	var coins:int=copied.credits
	check(copied.sell_items(state,[uid]).begins_with("已出售") and copied.credits-coins==64800000,"certificate sale credits exactly original price")
	check(not Economy.shop_offers().has("rainbow_packet_648") and not Economy.shop_offers().has("red_packet_88"),"retired packets cannot be purchased")
func presets():
	for id in Economy.loadout_presets():
		var state:SurvivalState=empty();var economy:ExpeditionState=Economy.new();economy.credits=2000000000
		state.auto_organize=false
		var old:Dictionary=equip(state,"glock17","weapon",5);old.ammo=9;old.ammo_rarity=5;old.favorite=true
		old.plugins=["plugin_damage"];old.plugin_instances=[{"id":"plugin_damage","qty":1,"uid":"old_chip_"+id,"rarity":4,"favorite":true,"plugin_affixes":[{"id":"damage","value":0.22}]}]
		state.add_item("boat_key");state.add_item("bandage",3)
		var marker_uid:String=str(state.inventory.back().uid)
		var existing:Dictionary=state._entry("helmet",1,0);economy.warehouse.append(existing)
		var before:Dictionary=state.serialize();var bank:Dictionary=economy.serialize()
		var quote:Dictionary=economy.loadout_quote(state,id)
		check(quote.ok and quote.items.size()>=9 and quote.credits>quote.resale_value,"complete preset quote includes gear ammo medicine and positive margin "+id)
		check(before==state.serialize() and bank==economy.serialize(),"loadout quote is fully readonly "+id)
		var result:Dictionary=economy.buy_loadout(state,id)
		check(result.ok and result.credits==quote.credits and int(bank.credits)-economy.credits==int(quote.credits),"preset payment matches reviewed exact price "+id)
		var definition:Dictionary=Economy.loadout_presets()[id]
		for slot in ["weapon","helmet","vest","legs","rig","backpack"]:
			var worn:Dictionary=state.get_equipped(slot)
			check(not worn.is_empty() and worn.upgrade==definition.upgrade and worn.rarity==definition.rarity,"preset equips exact level and quality "+id+" "+slot)
		check(state.get_equipped("secondary").is_empty(),"kit adds one gun to an empty secondary "+id)
		var worn:Dictionary=state.get_equipped("weapon")
		var stats:Dictionary=Catalog.weapon_stats(worn)
		check(worn.ammo==stats.magazine and worn.ammo_rarity==definition.rarity and state.count_ammo(str(stats.ammo_type),int(definition.rarity))>=int(stats.magazine)*2,"preset weapon is loaded with two magazines carried "+id)
		var stored:Dictionary=economy._find(state,str(old.uid))
		check(stored.favorite and stored.ammo==9 and stored.plugin_instances[0].plugin_affixes[0].value==0.22,"old equipped modified favorite gun transfers intact to warehouse "+id)
		check(state.get_item(str(old.uid)).is_empty() and not economy._find(state,marker_uid).is_empty() and state.count_item("boat_key")==1,"ordinary belongings enter stash while quest remains carried "+id)
		check(unique(state,economy) and valid(state) and not state.auto_organize,"preset respects unique IDs layout and saved manual setting "+id)
		check(state.carried_value()-Catalog.item_value({"id":"boat_key"})<result.credits,"preset cannot be liquidated for profit "+id)
		before=state.serialize();bank=economy.serialize();economy.credits=0;bank=economy.serialize()
		check(not economy.buy_loadout(state,id).ok and state.serialize()==before and economy.serialize()==bank,"unaffordable preset is atomic "+id)
	var state:SurvivalState=empty();var economy:ExpeditionState=Economy.new();economy.credits=2000000000
	state.inventory=[]
	for index in range(200):state.inventory.append({"id":"boat_key","qty":1,"uid":"quest_%d"%index,"grid_x":-2,"grid_y":-2,"rotated":false})
	var before:Dictionary=state.serialize();var bank:Dictionary=economy.serialize()
	check(not economy.buy_loadout(state,"blue_3").ok and before==state.serialize() and bank==economy.serialize(),"preset capacity failure cannot discard overflow quest entries or charge coins")
func slot_purchases():
	var state:SurvivalState=empty();var economy:ExpeditionState=Economy.new();economy.credits=10000000
	var old:Dictionary=equip(state,"glock17","weapon",4);old.favorite=true;old.ammo=12
	state.add_item("tech_core",30)
	var before_money:int=economy.credits
	var purchased:Dictionary=economy.buy_for_slot(state,"awm","weapon")
	check(purchased.ok and state.get_active_weapon().uid==purchased.uid and state.get_active_weapon().upgrade==0,"full inventory slot purchase directly equips white +0 gun")
	check(state.count_item("tech_core")==30 and economy.warehouse[0].uid==old.uid and economy.warehouse[0].ammo==12 and economy.warehouse[0].favorite,"slot purchase protects old gun and all carried cells")
	check(before_money-economy.credits==Economy.shop_offers().awm.price and unique(state,economy),"slot purchase charges one catalogue price and preserves global identity")
	var before:Dictionary=state.serialize();var bank:Dictionary=economy.serialize()
	check(not economy.buy_for_slot(state,"ammo_338","helmet").ok and state.serialize()==before and economy.serialize()==bank,"incompatible slot purchase is atomic")
	var big:SurvivalState=empty();equip(big,"military_pack","backpack");big.add_item("tech_core",80)
	before=big.serialize();bank=economy.serialize()
	check(not economy.buy_for_slot(big,"light_pack","backpack").ok and big.serialize()==before and economy.serialize()==bank,"smaller purchased bag cannot lose carried contents or warehouse old bag prematurely")
	economy.credits=0;before=state.serialize();bank=economy.serialize()
	check(not economy.buy_for_slot(state,"barrett_m82","secondary").ok and state.serialize()==before and economy.serialize()==bank,"slot purchase insufficient funds has no side effects")
func packing_performance():
	var state:SurvivalState=empty();equip(state,"military_pack","backpack")
	var start:int=Time.get_ticks_msec()
	for index in range(120):
		if not state.add_item("plugin_damage"):check(false,"120 cell filler insertion");break
	var filled_ms:int=Time.get_ticks_msec()-start
	var before:Dictionary=state.serialize();start=Time.get_ticks_msec()
	check(not state.add_item("plugin_damage") and state.serialize()==before,"area bound instantly rejects 121st one-cell item without mutations")
	check(valid(state) and state.occupied_cells()==120,"occupancy-table pack keeps all 120 items valid")
	print("PACK10_120_INSERTS_MS %d; FULL_REJECTION_MS %d"%[filled_ms,Time.get_ticks_msec()-start])
