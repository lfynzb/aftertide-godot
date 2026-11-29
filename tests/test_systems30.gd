extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
const Skins=preload("res://scripts/skins.gd")
var checks:int=0
var failures:int=0
var sampling:Dictionary={}
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("SYSTEM30: "+message)
func plain(value):return JSON.parse_string(JSON.stringify(value))
func empty()->SurvivalState:
	var state:SurvivalState=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func bank()->ExpeditionState:
	var economy:ExpeditionState=Economy.new();economy.credits=1000000000000
	for station in economy.station_defs():economy.stations[station]=true
	return economy
func _initialize():
	prices_and_sales();medicine();attachments();skin_transactions();skin_persistence();probabilities()
	var file=FileAccess.open("/tmp/system30-results.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"sampling":sampling},"\t"));file.close()
	print("SYSTEM30 ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func prices_and_sales():
	var expected:Dictionary={"glock17":9000,"akm":135000,"m4a1":180000,"scar_h":1350000,"barrett_m82":3600000}
	for id in expected:
		check(Economy.shop_offers()[id].price==expected[id] and Catalog.weapon_profile({"id":id}).price==expected[id],"white model price reduced 25% "+id)
		check(Catalog.item_value({"id":id,"qty":1,"rarity":0})<expected[id],"model resale below purchase "+id)
	var state:SurvivalState=empty();var economy:ExpeditionState=bank()
	for id in Catalog.items():
		var item:Dictionary=state._entry(id,1,0);economy.warehouse.append(item)
		var before:int=economy.credits;var value:int=economy.sale_value(item)
		var result:String=economy.sell_items(state,[item.uid,item.uid])
		check(result.begins_with("已出售") and economy._find(state,item.uid).is_empty() and economy.credits-before==value,"all item kinds including zero-value sell once "+id)
	state.add_item("crowbar");var bound:Dictionary=state.inventory[0];bound.bound=true
	var before:int=economy.credits;var uid:String=str(bound.uid)
	check(economy.sell_items(state,[uid]).begins_with("已出售") and economy.credits==before and state.get_item(uid).is_empty(),"bound rescue item sells for zero without money farming")
	state.add_item("boat_key");uid=state.inventory[0].uid
	check(economy.sell_items(state,[uid]).begins_with("已出售") and state.get_item(uid).is_empty(),"quest item explicitly selected may be removed at zero")
	state.add_item("glock17");uid=state.inventory[0].uid;state.use_item(uid)
	economy.sell_items(state,[uid]);check(not state.get_item(uid).is_empty(),"equipped item cannot be sold")
	state.unequip("weapon");state.get_item(uid).favorite=true;economy.sell_items(state,[uid])
	check(not state.get_item(uid).is_empty(),"favorite lock protects manual and bulk sale")
	state.get_item(uid).favorite=false;check(economy.sell_items(state,[uid]).begins_with("已出售"),"unlocking permits sale")

func medicine():
	var state:SurvivalState=empty()
	for tier in range(7):
		state.health=1;state.add_item("bandage",2,tier);var item:Dictionary=state.inventory.back();var uid:String=item.uid
		var before:Dictionary=state.serialize();var quote:Dictionary=state.can_use_medicine(uid)
		check(quote.ok and is_equal_approx(float(quote.duration),float([4,3,2.2,1.5,0.9,0.5,0.5][tier])),"quality changes exact medicine duration "+str(tier))
		check(before==state.serialize(),"begin medicine preview has no consumption or healing")
		check(state.finish_medicine_use(uid).begins_with("已使用") and state.health==23 and state.get_item(uid).qty==1,"medicine settlement consumes one and heals once")
		state.inventory.clear()
	state.health=state.max_health();state.add_item("medkit");var before:Dictionary=state.serialize()
	check(not state.can_use_medicine(state.inventory[0].uid).ok and before==state.serialize(),"full health normal medicine is refused")
	state.add_item("adrenaline");var uid:String=state.inventory.back().uid
	check(state.can_use_medicine(uid).ok and state.finish_medicine_use(uid).begins_with("已使用") and state.buff_remaining("adrenaline")==60,"buff medicine settles while health full")
	before=state.serialize();state.finish_medicine_use("missing");check(before==state.serialize(),"missing medicine at completion cannot grant an effect")
	state.health=0;state.add_item("regeneration");check(not state.can_use_medicine(state.inventory.back().uid).ok,"dead player cannot start medicine")

func attachments():
	var counts:Dictionary={};var elite:int=0
	for id in Catalog.items():
		var definition:Dictionary=Catalog.items()[id]
		if definition.kind!="attachment":continue
		counts[definition.slot]=int(counts.get(definition.slot,0))+1
		if Catalog.attachment_tier(id)==2:elite+=1
		check(not Economy.shop_offers().has(id),"no attachment can be directly bought "+id)
		check(Catalog.compatible_attachment({"id":"akm"},id),"AK family exposes compatible accessory "+id)
		var bare:Dictionary=Catalog.weapon_stats({"id":"akm","upgrade":0,"progression_version":1})
		var modified:Dictionary=Catalog.weapon_stats({"id":"akm","upgrade":0,"progression_version":1,"attachments":{definition.slot:id}})
		var changed:bool=false
		for key in ["damage","cooldown","range","reload","noise","view_range","accuracy","magazine","crit_chance","penetration_bonus"]:
			if not is_equal_approx(float(bare[key]),float(modified[key])):changed=true
		check(changed,"accessory changes at least one actual shared combat statistic "+id)
	check(counts.size()==9 and counts.light==3 and counts.laser==3 and counts.riser==3 and counts.barrel==3 and elite==11,"32 attachments across nine slots with eleven top-tier variants")
	check(not Catalog.compatible_attachment({"id":"glock17"},"adaptive_stock") and not Catalog.compatible_attachment({"id":"compound_bow"},"match_barrel"),"physical slot compatibility rejects pistol stocks and bow barrels")
	for carried_gun in [false,true]:
		for carried_mod in [false,true]:
			var state:SurvivalState=empty();state.auto_organize=false;var economy:ExpeditionState=bank()
			var gun:Dictionary=state._entry("akm",1,2);var uid:String=gun.uid;gun.attachments={"laser":"red_laser"};gun.attachment_rarities={"laser":4};gun.attachment_favorites={"laser":true};gun.ammo=9;gun.weapon_skin=Skins.preview_skin("akm_vulcan","blue")
			if carried_gun:state.insert_entry(gun);state.use_item(uid)
			else:economy.warehouse.append(gun)
			var mod:Dictionary=state._entry("green_laser",1,3);var mod_uid:String=mod.uid
			if carried_mod:state.insert_entry(mod)
			else:economy.warehouse.append(mod)
			var before:int=economy.credits
			check(economy.install_gunsmith_attachment(state,uid,mod_uid).begins_with("已安装"),"cross-storage gunsmith install "+str([carried_gun,carried_mod]))
			gun=economy._find(state,uid)
			check(gun.attachments.laser=="green_laser" and gun.attachment_rarities.laser==3 and gun.ammo==9 and gun.weapon_skin.variant=="blue" and economy._find(state,mod_uid).is_empty() and economy.credits==before,"cross-storage preserves gun UID/ammo/skin and consumes exact source")
			var returned:Array=state.inventory if carried_gun else economy.warehouse
			var valid:bool=false
			for item in returned:
				if item.id=="red_laser":valid=item.rarity==4 and item.favorite
			check(valid,"removed accessory retains original rarity and favorite in gun's region")
			check(economy.remove_gunsmith_attachment(state,uid,"laser").begins_with("已卸下") and not economy._find(state,uid).attachments.has("laser"),"cross-storage accessory detaches")
	var state:SurvivalState=empty();var economy:ExpeditionState=bank();state.auto_organize=false
	state.receive_and_equip({"id":"m4a1","qty":1},"weapon");var gun:Dictionary=state.get_equipped("weapon");var uid:String=gun.uid;gun.attachments={"magazine":"extended_mag"};gun.ammo=45;gun.ammo_rarity=5
	while state.add_item("plugin_damage"):pass
	var before:Dictionary=state.serialize();var old:Dictionary=economy.serialize()
	check(not economy.remove_gunsmith_attachment(state,uid,"magazine").begins_with("已卸下") and before==state.serialize() and old==economy.serialize(),"full bag detach atomically preserves gun ammunition source counters and coins")
	state=empty();economy=bank();gun=state._entry("m249",1,0);gun.uid="item_9000";gun.attachments={"magazine":"drum_mag"};gun.ammo=200;gun.ammo_rarity=5;economy.warehouse.append(gun)
	check(economy.remove_gunsmith_attachment(state,gun.uid,"magazine").begins_with("已卸下"),"warehouse can always store magazine and surplus rounds")
	var total:int=0;var uids:Dictionary={};var valid:bool=true
	for item in economy.warehouse:
		valid=valid and not uids.has(item.uid);uids[item.uid]=true
		if item.id=="ammo_556":total+=item.qty;valid=valid and item.rarity==5
		if item.id=="m249":total+=item.ammo
	check(total==200 and valid,"warehouse magazine change conserves exact-quality ammunition with unique reserved UIDs")

func skin_transactions():
	var state:SurvivalState=empty();var economy:ExpeditionState=bank();economy.skins.reset(303030)
	var before:Dictionary=economy.serialize();var state_before:Dictionary=state.serialize();var quote:Dictionary=economy.skin_draw_quote("akm_vulcan",10)
	check(quote.ok and quote.credits==10000000 and quote.guarantee_in==80 and before==economy.serialize() and state_before==state.serialize(),"skin ten-pull quote is pure and costs exactly ten million")
	economy.credits=999999;before=economy.serialize();state_before=state.serialize()
	check(not economy.draw_skins(state,"akm_vulcan",1).ok and before==economy.serialize() and state_before==state.serialize(),"insufficient skin funds leave all account and UID state unchanged")
	economy.credits=10000000;var result:Dictionary=economy.draw_skins(state,"akm_vulcan",10)
	check(result.ok and economy.credits==0 and result.rewards.size()==10 and economy.skins.pools.akm_vulcan.total_pulls==10 and economy.skins.pools.scar_prism.total_pulls==0,"paid ten-pull advances only selected pool")
	var expected_rounds:int=0
	for reward in result.rewards:
		if reward.kind=="ammo":expected_rounds+=30
	var actual_rounds:int=0
	for entry in economy.warehouse:
		check(entry.id=="ammo_762" and entry.qty==30 and entry.rarity in range(6),"miss is physical matching-caliber ammo, never empty")
		actual_rounds+=entry.qty
	check(actual_rounds==expected_rounds,"skin miss reward quantity exactly matches warehouse entries")
	economy.credits=100000000;economy.skins.pools.scar_prism.since_skin=79
	result=economy.draw_skins(state,"scar_prism",1)
	check(result.ok and result.rewards[0].kind=="skin" and economy.skins.pools.scar_prism.since_skin==0 and result.rewards[0].instance.series=="scar_prism","80th selected-pool pull guarantees matching-series skin")
	check(economy.skins.pools.akm_vulcan.total_pulls==10,"other pool retains independent progress")
	before=economy.serialize();state_before=state.serialize();check(not economy.draw_skins(state,"wrong",10).ok and not economy.draw_skins(state,"akm_vulcan",11).ok and before==economy.serialize() and state_before==state.serialize(),"invalid pool/count never charges or grants")
	check(Skins.codes_defs().size()==Skins.variant_count()+Skins.currency_codes().size() and economy.skin_redemption_codes().size()==Skins.variant_count()+Skins.currency_codes().size(),"each series exposes its variant codes plus current currency codes")
	var coins:int=economy.credits;var pools:Dictionary=economy.skins.pools.duplicate(true)
	for code in Skins.codes_defs():
		result=economy.redeem_skin_code(state,"  "+str(code).to_lower()+"  ")
		check(result.ok and float(result.instance.wear)>=0.001 and float(result.instance.wear)<=0.5,"redeem fixed code with improved wear "+code)
		before=economy.serialize();check(not economy.redeem_skin_code(state,code).ok and before==economy.serialize(),"same code is consumed once per save "+code)
	check(economy.credits==coins and economy.skins.pools==pools,"redemption never charges coins or alters draw pity")
	var independent:ExpeditionState=bank();check(independent.redeem_skin_code(state,"AK30-HALO-VULCAN").ok,"same public code redeemable once in a separate account")
	state.receive_and_equip({"id":"akm","qty":1},"weapon");var gun:Dictionary=state.get_equipped("weapon");var uid:String=gun.uid
	var instance:Dictionary=economy.skin_inventory("akm_vulcan")[0];var value:int=Catalog.item_value(gun)
	check(economy.apply_skin(state,uid,instance.uid).begins_with("已装配") and Catalog.weapon_skin(gun).id=="vulcan","owned skin physically equips to compatible gun")
	check(Catalog.item_value(gun)==value,"skin does not create weapon resale inflation")
	state.receive_and_equip({"id":"scar_h","qty":1},"secondary");var wrong:Dictionary=state.get_equipped("secondary");before=state.serialize()
	check(economy.apply_skin(state,wrong.uid,instance.uid).contains("不兼容") and before==state.serialize(),"cross-series application is rejected unchanged")
	check(economy.remove_skin(state,uid).begins_with("已恢复") and Catalog.weapon_skin(gun).is_empty() and not economy.skins.get_instance(instance.uid).is_empty(),"removing a finish preserves owned instance")
	var stored:Dictionary=state._entry("akm",1,0);economy.warehouse.append(stored)
	check(economy.apply_skin(state,stored.uid,instance.uid).begins_with("已装配") and economy.warehouse.back().weapon_skin.uid==instance.uid,"warehouse gun may be skinned directly")

func skin_persistence():
	var skin=Skins.new();skin.reset(12345);skin.roll("akm_vulcan",10);skin.redeem("SC30-DIAMOND-PRISM")
	var restored=Skins.new();restored.deserialize(plain(skin.serialize()))
	check(plain(restored.serialize())==plain(skin.serialize()),"JSON roundtrip preserves pools codes selected instances and wear")
	check(restored.roll("akm_vulcan",10)==skin.roll("akm_vulcan",10),"serialized counters prevent next-draw reroll")
	check(restored.roll("scar_prism",10)==skin.roll("scar_prism",10),"both independent pool random streams resume exactly")
	var state:SurvivalState=empty();var economy:ExpeditionState=bank();var before:Dictionary=economy.serialize()
	economy.draw_skins(state,"akm_vulcan",10);economy.redeem_skin_code(state,"AK30-RED-VULCAN");economy.deserialize(before)
	check(plain(economy.serialize())==plain(before),"whole expedition restore removes temporary skins coins pity and redemption flags")
	var legacy:Dictionary=before.duplicate(true);legacy.erase("skins");legacy.credits=1234567
	economy.deserialize(legacy);check(economy.credits==1234567 and economy.skin_inventory().is_empty() and economy.skin_redemption_codes().size()==Skins.variant_count()+Skins.currency_codes().size(),"legacy account gains empty skin collection and codes without coins or freebies")
	var malformed:Dictionary=skin.serialize();malformed.instances.append(malformed.instances[0].duplicate(true));malformed.instances.append({"uid":"bad","series":"missing","variant":"red"})
	restored.deserialize(malformed);var unique:Dictionary={};var valid:bool=true
	for instance in restored.instances:valid=valid and not unique.has(instance.uid);unique[instance.uid]=true
	check(valid and restored.instances.size()==skin.instances.size(),"duplicate/corrupt skin records do not duplicate ownership")

func probabilities():
	for series in ["akm_vulcan","scar_prism"]:
		var skin=Skins.new();skin.reset(730000+absi(str(series).hash())%100000)
		var natural:int=0;var skins_found:int=0;var hidden:int=0;var ammo_counts:Array=[0,0,0,0,0,0];var maximum_gap:int=0;var variants:Dictionary={};var valid:bool=true
		for iteration in range(100000):
			var old_natural:int=int(skin.pools[series].natural_hits)
			var reward:Dictionary=skin.roll(series,1)[0]
			natural+=int(skin.pools[series].natural_hits)-old_natural
			maximum_gap=maxi(maximum_gap,int(skin.pools[series].since_skin))
			if reward.kind=="skin":
				skins_found+=1;hidden+=1 if reward.instance.hidden else 0
				variants[reward.instance.variant]=int(variants.get(reward.instance.variant,0))+1
				valid=valid and reward.instance.series==series and float(reward.instance.wear)>=0.001 and float(reward.instance.wear)<=0.999
			else:ammo_counts[int(reward.item.rarity)]+=1;valid=valid and reward.item.qty==30 and reward.item.id==Skins.series_defs()[series].ammo_id
		check(natural>850 and natural<1150,"100000 draws retain one-percent natural hit rate "+series)
		check(maximum_gap<=79 and skins_found>natural,"pity prevents eighty misses and increases actual yield "+series)
		check(float(hidden)/skins_found>0.09 and float(hidden)/skins_found<0.16 and variants.size()==8,"hidden is one of eight equally possible variants "+series)
		check(valid,"all sampled rewards respect series caliber quantity and wear "+series)
		var misses:int=100000-skins_found
		for tier in range(6):
			var observed:float=float(ammo_counts[tier])/misses;var expected:float=float(Skins.AMMO_WEIGHTS[tier])/100
			check(absf(observed-expected)<maxf(0.001,expected*0.12),"six-color ammunition distribution "+series+" tier"+str(tier))
		sampling[series]={"pulls":100000,"natural_hits":natural,"pity_hits":int(skin.pools[series].pity_hits),"skins":skins_found,"hidden":hidden,"maximum_miss_streak":maximum_gap,"ammo_counts":ammo_counts,"variants":variants}
