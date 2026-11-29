extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func empty()->SurvivalState:
	var state:SurvivalState=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func bank()->ExpeditionState:
	var economy:ExpeditionState=Economy.new();economy.credits=900000000000
	for key in Economy.station_defs():economy.stations[key]=true
	return economy
func gear(id:String,level:int,uid:String="test_gear")->Dictionary:
	var item:Dictionary={"id":id,"uid":uid,"qty":1,"upgrade":level,"progression_version":1,"rarity":0}
	Catalog.normalize_enhancement(item)
	return item
func valid(state:SurvivalState)->bool:
	for item in state.inventory:
		if item.uid in state.equipped.values():continue
		if not state.can_place(str(item.uid),Vector2i(item.grid_x,item.grid_y),bool(item.rotated)):return false
	return true
func counter_for(uid:String,success:bool,drop:bool,rate:float)->int:
	for counter in range(10000):
		var rng:=RandomNumberGenerator.new();rng.seed=absi(uid.hash())+(counter+1)*130363+1101
		var succeeds:bool=rng.randf()<rate
		var drops:bool=not succeeds and rng.randi_range(1,2)==2
		if succeeds==success and (success or drops==drop):return counter
	return -1
func _initialize():
	progression();attempts();plugins();washing();migration();effects();sources()
	print("%s: %d systems 1.1 checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(0 if failures==0 else 1)
func progression():
	check(Catalog.RARITY_NAMES.size()==7 and Catalog.RARITY_COLORS.size()==7,"seven equipment and affix qualities")
	check(is_equal_approx(Catalog.LATE_ARMOR_DAMAGE_FACTOR,0.8909),"legacy <=50 defense constant unchanged")
	for id in ["glock17","crowbar","helmet","vest","armored_legs","military_pack","tactical_rig"]:
		for level in range(101):
			var item:Dictionary=gear(id,level)
			var quality:int=6 if level>=80 else mini(5,int(level/5))
			check(item.upgrade==level and item.rarity==quality,"level and quality %s +%d"%[id,level])
			check(item.affixes.size()==mini(5,int(level/10)),"gear affix milestones stay capped at five")
			for affix in item.affixes:check(affix.rarity==0,"new gear affixes always start white")
			var saved:Dictionary=item.duplicate(true);Catalog.normalize_enhancement(item)
			check(item==saved,"normalization idempotent %s +%d"%[id,level])
	check(gear("glock17",999).upgrade==100 and gear("glock17",-3).upgrade==0,"100 upper bound and zero floor")
	check(Catalog.quality_tier({"id":"ammo_9mm","rarity":6})==5,"ammo retains six grades")
	var legacy:Dictionary={"id":"vest","rarity":5,"upgrade":20,"affixes":[{"id":"guardian","value":0.47},{"id":"recovery","value":0.031}]}
	Catalog.normalize_enhancement(legacy)
	check(legacy.upgrade==25 and legacy.affixes.size()==2 and legacy.affixes[0].value==0.47 and legacy.affixes[1].value==0.031,"legacy gear exact unusual values survive")
	check(legacy.affixes[0].rarity==6 and legacy.affixes[1].rarity==0,"legacy closest color inferred without lowering value")
func attempts():
	var state:SurvivalState=empty();var economy:ExpeditionState=bank()
	var item:Dictionary=gear("m4a1",0);state.receive_and_equip(item,"weapon");item=state.get_active_weapon()
	for level in range(1,51):
		var quote:Dictionary=economy.cost_preview(state,str(item.uid));var money:int=economy.credits;var counter:int=economy._roll_counter
		check(quote.success_rate==1.0 and quote.protection_cards==0,"guaranteed first fifty quote")
		check(economy.upgrade_item(state,str(item.uid)).begins_with("强化成功") and item.upgrade==level,"first fifty succeed")
		check(money-economy.credits==quote.credits and economy._roll_counter==counter+1,"success pays and persists roll sequence")
	var previous:float=1
	for target in range(51,101):
		item.upgrade=target-1;Catalog.normalize_enhancement(item)
		var quote:Dictionary=economy.cost_preview(state,str(item.uid))
		check(quote.success_rate<previous and is_equal_approx(float(quote.drop_rate),1.0) and quote.protection_cards==target-50,"risky quotes decline monotonically and count exact cards")
		previous=quote.success_rate
	check(is_equal_approx(previous,0.36),"level100 chance reaches36percent")
	item.upgrade=79;Catalog.normalize_enhancement(item)
	var quote:Dictionary=economy.cost_preview(state,str(item.uid));var original:Dictionary=economy.serialize()
	for index in range(10):economy.cost_preview(state,str(item.uid))
	check(economy.serialize()==original,"quote never advances RNG or mutates item")
	economy._roll_counter=counter_for(str(item.uid),false,true,float(quote.success_rate))
	var money:int=economy.credits
	economy.upgrade_item(state,str(item.uid))
	check(item.upgrade==77 and money-economy.credits==quote.credits and economy.last_upgrade_result.dropped,"unprotected failed attempt charges coins and drops exactly2")
	item.upgrade=50;Catalog.normalize_enhancement(item);quote=economy.cost_preview(state,str(item.uid))
	economy._roll_counter=counter_for(str(item.uid),false,true,float(quote.success_rate));economy.upgrade_item(state,str(item.uid))
	check(item.upgrade==48 and economy.last_upgrade_result.dropped,"current50 unprotected failure drops two levels without old floor")
	item.upgrade=79;Catalog.normalize_enhancement(item);quote=economy.cost_preview(state,str(item.uid))
	var before:Dictionary=economy.serialize();var carry:Dictionary=state.serialize()
	check(economy.upgrade_item(state,str(item.uid),true).contains("保护卡不足") and economy.serialize()==before and state.serialize()==carry,"insufficient optional cards reject without charges or roll")
	economy.warehouse.append(state._entry("protection_card",45,5));state.add_item("protection_card",15,5)
	check(economy.cost_preview(state,str(item.uid)).protection_available==60,"protection counts warehouse plus carried cards")
	economy._roll_counter=counter_for(str(item.uid),true,false,float(quote.success_rate));economy.upgrade_item(state,str(item.uid),true)
	check(item.upgrade==80 and item.rarity==6 and economy.material_count(state,"protection_card")==60 and economy.last_upgrade_result.cards_consumed==0,"protected success reaches rainbow and consumes no cards")
	item.upgrade=79;Catalog.normalize_enhancement(item);quote=economy.cost_preview(state,str(item.uid))
	economy._roll_counter=counter_for(str(item.uid),false,true,float(quote.success_rate));economy.upgrade_item(state,str(item.uid),true)
	check(item.upgrade==79 and economy.material_count(state,"protection_card")==30 and economy.last_upgrade_result.cards_consumed==30,"protected failed downgrade consumes30 and preserves level")
	economy._roll_counter=counter_for(str(item.uid),false,false,float(quote.success_rate));economy.upgrade_item(state,str(item.uid),true)
	check(item.upgrade==79 and economy.material_count(state,"protection_card")==0,"every protected failure consumes cards even ordinary no-drop outcome")
	var loaded:ExpeditionState=Economy.new();loaded.deserialize(economy.serialize())
	check(loaded._roll_counter==economy._roll_counter and loaded.last_upgrade_result==economy.last_upgrade_result,"attempt counter and outcome survive reload")
	var replay:ExpeditionState=Economy.new();replay.deserialize(economy.serialize())
	var replay_state:SurvivalState=State.new();replay_state.deserialize(state.serialize())
	economy.upgrade_item(state,str(item.uid));replay.upgrade_item(replay_state,str(item.uid))
	check(economy.last_upgrade_result==replay.last_upgrade_result,"same saved next attempt cannot reroll its outcome")
	item.upgrade=100;Catalog.normalize_enhancement(item);before=economy.serialize()
	check(economy.cost_preview(state,str(item.uid)).max and economy.upgrade_item(state,str(item.uid)).contains("+100") and economy.serialize()==before,"max-level upgrade is immutable")
	item.upgrade=60;Catalog.normalize_enhancement(item);economy.credits=0;before=economy.serialize()
	check(economy.upgrade_item(state,str(item.uid)).contains("金币不足") and economy.serialize()==before,"insufficient money does not roll")
func plugins():
	for id in Catalog.items():
		if Catalog.items()[id].kind!="plugin":continue
		for tier in range(7):
			var chip:Dictionary={"id":id,"uid":"chip_%s_%d"%[id,tier],"qty":1,"rarity":tier}
			Catalog.normalize_plugin(chip)
			check(chip.plugin_affixes.size()==tier+1 and Catalog.plugin_slots(chip)==tier+1,"body quality controls1..7 random affixes")
			for affix in chip.plugin_affixes:
				check(affix.rarity==0 and str(affix.id) in Catalog.plugin_affix_pool(chip),"new chip starts white appropriate-type affix")
			var before:Dictionary=chip.duplicate(true);Catalog.normalize_plugin(chip)
			check(chip==before,"chip normalization stable")
	var legacy:Dictionary={"id":"plugin_damage","uid":"legacy_chip","rarity":0,"plugin_affixes":[{"id":"power","value":0.47}]}
	Catalog.normalize_plugin(legacy)
	check(legacy.plugin_affixes[0].value==0.47 and legacy.plugin_affixes[0].rarity==6,"legacy chip affix keeps exact high value")
	check(is_equal_approx(float(Catalog.plugin_stats(legacy).damage),1.16*1.47),"legacy alias remains active alongside original core")
	var gun:Dictionary=gear("m4a1",25);gun.plugins=["plugin_damage"];gun.plugin_instances=[legacy]
	Catalog.normalize_enhancement(gun)
	var before:Dictionary=gun.duplicate(true)
	for index in range(10):Catalog.weapon_stats(gun);Catalog.installed_plugins(gun);Catalog.normalize_enhancement(gun)
	check(gun==before,"installed chips are deterministic and persist normalized metadata")
func washing():
	var state:SurvivalState=empty();var economy:ExpeditionState=bank()
	check(state.add_item("plugin_damage",1,6),"rainbow chip insert")
	var chip:Dictionary=state.inventory.back();var uid:String=str(chip.uid)
	var quote:Dictionary=economy.chip_reroll_cost_preview(state,uid,[0,2]);var money:int=economy.credits
	check(quote.lock_fee==0 and quote.maintenance==420000 and quote.credits==1020000,"quote includes only base and current lock maintenance")
	var original:Array=chip.plugin_affixes.duplicate(true)
	check(economy.set_chip_locks(state,uid,[0,2]).contains("免费") and money-economy.credits==0,"lock action is free")
	quote=economy.chip_reroll_cost_preview(state,uid,[0,2]);money=economy.credits
	check(quote.lock_fee==0 and quote.credits==1020000,"already-paid locks only cost upkeep next wash")
	check(economy.reroll_chip(state,uid,[0,2]).contains("洗练完成"),"chip wash succeeds")
	check(chip.plugin_affixes[0]==original[0] and chip.plugin_affixes[2]==original[2] and chip.plugin_locks==[0,2],"locked rows retain exact values and qualities")
	check(chip.plugin_affixes!=original and money-economy.credits==quote.credits and valid(state),"unlocked rows change with exact charge and valid bag")
	var seen:Dictionary={}
	for index in range(200):
		economy.reroll_chip(state,uid,[0,2])
		for row in chip.plugin_affixes:seen[int(row.rarity)]=true
	check(seen.size()==7,"wash distribution reaches all seven affix qualities")
	money=economy.credits;economy.set_chip_locks(state,uid,[])
	check(chip.plugin_locks.is_empty() and economy.credits==money,"unlocking is free")
	economy.credits=0;var before:Dictionary=economy.serialize();var carry:Dictionary=state.serialize()
	check(economy.set_chip_locks(state,uid,[1]).contains("免费") and economy.credits==0 and chip.plugin_locks==[1],"lock selection remains free at zero balance")
	before=economy.serialize();carry=state.serialize()
	check(economy.reroll_chip(state,uid,[1]).contains("不足") and economy.serialize()==before and state.serialize()==carry,"failed wash atomic")
	economy.credits=900000000000;economy.set_chip_locks(state,uid,[0,1,2,3,4,5,6]);before=economy.serialize();carry=state.serialize()
	check(economy.chip_reroll_cost_preview(state,uid,[0,1,2,3,4,5,6]).max and economy.reroll_chip(state,uid,[0,1,2,3,4,5,6]).contains("没有可洗练") and economy.serialize()==before and state.serialize()==carry,"all-locked wash rejects without charge")
	var item:Dictionary=gear("vest",80,"stored_vest");economy.warehouse.append(item);original=item.affixes.duplicate(true)
	quote=economy.gear_reroll_cost_preview(state,str(item.uid),[0,3]);money=economy.credits
	check(economy.reroll_item_all(state,str(item.uid),[0,3]).contains("洗练完成") and item.affixes[0]==original[0] and item.affixes[3]==original[3] and item.affixes!=original,"gear whole group wash preserves selected rows")
	check(money-economy.credits==quote.credits and item.affix_locks==[0,3],"gear newly locked quote exactly paid")
	var saved:Dictionary=economy.serialize();var restored:ExpeditionState=Economy.new();restored.deserialize(saved)
	check(restored.warehouse.back().affixes==item.affixes and restored.warehouse.back().affix_locks==[0,3],"gear wash and locks round-trip")
	# Payment organizes inventory; changing an item must not resurrect old pre-sort positions.
	state.auto_organize=false;state.move_item(uid,Vector2i(4,3),false);state.auto_organize=true
	economy.set_chip_locks(state,uid,[]);economy.reroll_chip(state,uid,[])
	check(valid(state),"wash on manually placed bag item preserves valid post-payment layout")
func migration():
	check(not Catalog.items().has("red_packet_88") and not Catalog.items().has("rainbow_packet_648"),"retired packets removed from item and collection catalogs")
	for id in ["red_packet_88","rainbow_packet_648"]:
		var item:Dictionary={"id":id,"uid":"old_"+id,"qty":3,"rarity":5 if id=="red_packet_88" else 6,"grid_x":2,"grid_y":1,"rotated":true,"favorite":true}
		var price:int=8800000 if id=="red_packet_88" else 64800000
		check(Catalog.migrate_retired_entry(item) and item.id=="legacy_manifest" and Catalog.item_value(item)==price*3,"retirement exact total value")
		check(item.uid=="old_"+id and item.grid_x==2 and item.grid_y==1 and item.rotated and item.favorite and item.qty==3,"retirement retains identity quantity position and favorite")
		var before:Dictionary=item.duplicate(true)
		check(not Catalog.migrate_retired_entry(item) and item==before,"retirement migration idempotent")
		var state:SurvivalState=empty();state.auto_organize=false
		var data:Dictionary=state.serialize();data.inventory=[before];state.deserialize(data)
		var total:int=0;var ids:Dictionary={}
		for part in state.inventory:total+=Catalog.item_value(part);ids[part.uid]=true
		check(total==price*3 and ids.size()==1 and state.inventory[0].qty==3 and state.inventory[0].uid==item.uid,"legacy quantity preserves exact total and original UID")
		var original:Dictionary={"id":id,"uid":"stored_old","qty":2,"rarity":5 if id=="red_packet_88" else 6}
		var economy:ExpeditionState=Economy.new();economy.deserialize({"credits":123,"warehouse":[original],"collection_log":{id:{"count":2,"first_raid":1,"tier":"black"}}})
		check(economy.credits==123 and economy.warehouse[0].id=="legacy_manifest" and economy.warehouse[0].qty==2 and Catalog.item_value(economy.warehouse[0])==price*2,"warehouse legacy migration preserves real object without crediting coins")
		check(not economy.collection_log.has(id),"retired codex record removed")
		check(original.id==id,"migration does not mutate source save dictionary")
		var coins:int=economy.credits;economy.sell_items(state,["stored_old","stored_old"])
		check(economy.credits-coins==price*2,"certificate sells once with exact quantity value")
	var state:SurvivalState=empty();var economy:ExpeditionState=bank();economy.credits=2000000000
	var legacy:Dictionary={"id":"legacy_manifest","uid":"huge","qty":40,"legacy_value":64800000,"rarity":6};economy.warehouse=[legacy]
	economy.sell_items(state,["huge"])
	check(economy.credits==4592000000,"large old collection proceeds remain int64 beyond32bit")
	var reloaded:ExpeditionState=Economy.new();reloaded.deserialize(JSON.parse_string(JSON.stringify(economy.serialize())))
	check(reloaded.credits==4592000000,"large wallet JSON round-trip")
func effects():
	var gun:Dictionary=gear("m4a1",80);gun.affixes=[]
	var bare:Dictionary=Catalog.weapon_stats(gun)
	gun.plugins=["plugin_damage"];gun.plugin_instances=[{"id":"plugin_damage","rarity":6,"plugin_affixes":[{"id":"damage","value":0.5,"rarity":6},{"id":"fire_rate","value":0.2,"rarity":6},{"id":"range","value":0.3,"rarity":6},{"id":"precision","value":0.2,"rarity":6},{"id":"vision","value":0.2,"rarity":6},{"id":"crit_chance","value":0.1,"rarity":6},{"id":"suppression","value":0.2,"rarity":6}]}]
	var boosted:Dictionary=Catalog.weapon_stats(gun)
	check(boosted.damage>bare.damage and boosted.cooldown<bare.cooldown and boosted.range>bare.range,"chip offense changes actual damage attackrate range")
	check(boosted.accuracy>bare.accuracy and boosted.view_range>bare.view_range and boosted.noise<bare.noise and boosted.crit_chance>bare.crit_chance,"chip precision view sound critical effects real")
	var state:SurvivalState=empty();var armor:Dictionary=gear("vest",80);armor.affixes=[]
	check(state.receive_and_equip(armor,"vest").ok,"equip high-level defense fixture")
	armor=state.get_equipped("vest");armor.affixes=[]
	var baseline:float=state.armor_for_slot("vest",5);var shield:float=state.max_shield();var regen:float=state.shield_regen()
	armor.plugins=["plugin_shield"];armor.plugin_instances=[{"id":"plugin_shield","rarity":6,"plugin_affixes":[{"id":"damage_reduction","value":0.1,"rarity":6},{"id":"shield","value":100.0,"rarity":6},{"id":"shield_regen","value":8.0,"rarity":6},{"id":"hauler","value":4.0,"rarity":6},{"id":"recovery","value":0.2,"rarity":6},{"id":"mobility","value":0.1,"rarity":6},{"id":"armor","value":0.05,"rarity":6}]}]
	check(state.buff_damage_reduction()>=0.09999 and state.armor_for_slot("vest",5)>baseline,"defense immunity affix reduces actual incoming slot damage")
	check(state.max_shield()>shield and state.shield_regen()>regen and state.equipped_bonus("capacity_add")>=4 and state.equipped_bonus("speed_add")>=0.1,"defense shield regen carrying mobility effects real")
	check(not Catalog.plugin_compatible(gun,"plugin_shield") and not Catalog.plugin_compatible(armor,"plugin_damage"),"cross-class chip installation rejected")
func sources():
	for id in Economy.shop_offers():
		var offer:Dictionary=Economy.shop_offers()[id]
		check(Catalog.items()[offer.item_id].kind not in ["plugin","protection"],"normal shop cannot provide chip or protection card")
	for zone in ["hell","heaven"]:
		var count:int=0
		for item in Catalog.collectible_defs().values():
			if item.zone==zone:count+=1
		check(count==9,"nine themed collectibles including two rainbow relics for "+zone)
