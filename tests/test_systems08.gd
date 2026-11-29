extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func empty(auto:bool=true)->SurvivalState:
	var state=State.new();state.reset();state.inventory.clear();state.auto_organize=auto
	for slot in state.equipped:state.equipped[slot]=""
	return state
func add(state:SurvivalState,id:String,qty:int=1,tier:int=0)->Dictionary:
	check(state.add_item(id,qty,tier),"fixture insertion "+id)
	return state.inventory.back()
func equip(state:SurvivalState,id:String,slot:String="weapon",tier:int=0)->Dictionary:
	var item:Dictionary=add(state,id,1,tier)
	if slot in ["weapon","secondary"]:state.equip_weapon(item.uid,slot)
	else:state.use_item(item.uid)
	return item
func valid(state:SurvivalState)->bool:
	var seen:Dictionary={}
	for item in state.inventory:
		if seen.has(item.uid):return false
		seen[item.uid]=true
		if item.uid in state.equipped.values():
			if item.grid_x!=-1 or item.grid_y!=-1:return false
		elif not state.can_place(item.uid,Vector2i(item.grid_x,item.grid_y),item.rotated):return false
	return true
func rounds(state:SurvivalState)->int:
	var total:int=0
	for item in state.inventory:
		if state.catalog[item.id].kind=="ammo":total+=int(item.qty)
		elif state.catalog[item.id].kind=="gun":total+=int(item.ammo)
	return total
func _initialize():
	organizing();external_equipment();chip_transactions();ammo_transactions();weapon_catalogue()
	print("%s: %d systems 0.8 checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(0 if failures==0 else 1)
func organizing():
	var state:SurvivalState=empty()
	check(state.auto_organize,"new state automatically organizes")
	var legacy:Dictionary=state.serialize();legacy.erase("auto_organize")
	state.deserialize(legacy);check(state.auto_organize,"legacy save defaults to automatic organization")
	equip(state,"light_rig","rig")
	add(state,"ammo_9mm",60*13,2)
	var rig_count:int=0;var bag_count:int=0
	for item in state.inventory:
		if state.catalog[item.id].kind=="ammo":
			if item.grid_y>=state.backpack_grid_size().y:rig_count+=1
			else:bag_count+=1
	check(rig_count==12 and bag_count==1 and valid(state),"ammunition fills independent rig before spilling into bag")
	var marker:Dictionary=add(state,"knife")
	check(state.move_item(marker.uid,Vector2i(5,2),false),"manual placement remains possible with automatic organization enabled")
	check(state.set_auto_organize(false),"automatic sorting can be disabled")
	add(state,"bandage",5)
	check(marker.grid_x==5 and marker.grid_y==2,"disabled mode preserves unrelated manually placed items")
	var loaded:SurvivalState=State.new();loaded.deserialize(state.serialize())
	check(not loaded.auto_organize and loaded.serialize().inventory==state.serialize().inventory,"manual setting and layout persist")
	check(state.set_auto_organize(true) and valid(state),"enabling organization immediately packs valid regions")
	var snapshot:Dictionary=state.serialize()
	check(not state.add_item("tech_core",500) and state.serialize()==snapshot,"oversized automatic insertion rolls back every item and UID")
	var exact:SurvivalState=empty()
	check(exact.can_insert_entry_at({"id":"knife","qty":1},Vector2i(4,3),false),"external placement has readonly legal preview")
	check(exact.receive_entry_at({"id":"knife","qty":1},Vector2i(4,3),false),"external drag accepts exact target")
	check(exact.inventory[0].grid_x==4 and exact.inventory[0].grid_y==3,"explicit external drop is not immediately auto-sorted")
	snapshot=exact.serialize()
	check(not exact.receive_entry_at({"id":"knife","qty":1},Vector2i(4,3),false) and exact.serialize()==snapshot,"overlap rejection is atomic")
	check(not exact.can_insert_entry_at({"id":"ammo_9mm","qty":61},Vector2i.ZERO,false),"precise drag refuses multi-cell split stack without swallowing remainder")
	var economy:ExpeditionState=Economy.new()
	economy.store(exact,str(exact.inventory[0].uid));check(exact.inventory.is_empty(),"store removes one complete instance")
	economy.retrieve(exact,str(economy.warehouse[0].uid));check(valid(exact),"retrieve honors automatic layout")
func external_equipment():
	var state:SurvivalState=empty()
	equip(state,"light_pack","backpack");add(state,"tech_core",48)
	check(state.occupied_cells()==48,"small bag starts completely full")
	var result:Dictionary=state.receive_and_equip({"id":"hiking_pack","qty":1,"uid":"external_bag","rarity":2,"favorite":true},"backpack")
	check(result.ok and result.uid=="external_bag" and state.equipped.backpack=="external_bag","larger external bag equips without temporary insertion space")
	check(state.count_item("light_pack")==1 and state.count_item("tech_core")==48 and valid(state),"old bag folds into new grid without losing contents")
	check(state.get_item("external_bag").favorite and state.capacity()>26,"external metadata and actual capacity are retained")
	var snapshot:Dictionary=state.serialize()
	result=state.receive_and_equip({"id":"light_pack","qty":1,"uid":"too_small"},"backpack")
	check(not result.ok and state.serialize()==snapshot,"smaller replacement that cannot contain all gear rolls back")
	check(not state.receive_and_equip({"id":"knife","qty":1},"helmet").ok and state.serialize()==snapshot,"wrong equipment slot consumes nothing")
	var full:SurvivalState=empty();add(full,"tech_core",30)
	var source:Dictionary={"id":"glock17","qty":1,"uid":"enemy_sidearm","rarity":3,"ammo":12,"ammo_rarity":4,"attachments":{"optic":"red_dot"},"plugins":["plugin_damage"],"plugin_rarities":{"plugin_damage":2},"raid_found":123}
	result=full.receive_and_equip(source,"weapon")
	check(result.ok and full.get_active_weapon().uid==source.uid,"empty equipment slot accepts full-bag gun directly")
	check(full.get_active_weapon().ammo==12 and full.get_active_weapon().attachments==source.attachments and full.get_active_weapon().raid_found==123,"direct equip preserves ammunition attachments and provenance")
	check(source.get("upgrade",-1)==-1,"external source dictionary stays untouched until caller removes it")
	snapshot=full.serialize()
	check(not full.receive_and_equip({"id":"p226","qty":1,"uid":"replacement"},"weapon").ok and full.serialize()==snapshot,"full-bag weapon replacement fails if old gun cannot fit")
	var duplicate:Dictionary=source.duplicate(true)
	check(not full.receive_and_equip(duplicate,"secondary").ok and full.serialize()==snapshot,"external duplicate UID cannot duplicate an owned gun")
	var empty_uid:SurvivalState=empty();result=empty_uid.receive_and_equip({"id":"glock17","qty":1,"uid":""},"weapon")
	check(result.ok and result.uid!="" and valid(empty_uid),"empty external UID is allocated safely")
	var legacy_external:SurvivalState=empty()
	result=legacy_external.receive_and_equip({"id":"glock17","qty":1,"rarity":4,"upgrade":3,"affixes":[{"id":"damage","value":0.2},{"id":"crit_chance","value":0.1},{"id":"crit_damage","value":0.5},{"id":"fire_rate","value":0.1},{"id":"range","value":0.2}]},"weapon")
	check(result.ok and legacy_external.get_active_weapon().upgrade==20 and legacy_external.get_active_weapon().affixes.size()==5,"direct legacy equipment receive keeps quality-derived level and five historic affixes")
func chip_transactions():
	var state:SurvivalState=empty();var economy:ExpeditionState=Economy.new();economy.credits=10000000
	var gun:Dictionary=equip(state,"m4a1","weapon",5)
	var chip:Dictionary=add(state,"plugin_damage",1,3);chip.favorite=true;chip.raid_found=88
	var uid:String=str(chip.uid);var base_stats:Dictionary=Catalog.plugin_stats(chip)
	check(float(base_stats.damage)>=1.16,"new chip keeps original core damage plus initial white affixes")
	var before:Dictionary=state.serialize();var coins:int=economy.credits
	check(economy.reroll_chip(state,uid).contains("建造") and state.serialize()==before and economy.credits==coins,"missing facility does not alter chip or currency")
	economy.stations.recycler=true
	var cost:Dictionary=economy.chip_reroll_cost_preview(state,uid)
	check(economy.reroll_chip(state,uid).contains("洗练完成") and coins-economy.credits==int(cost.credits),"chip wash charges exactly quoted coins")
	check(chip.plugin_affixes.size()==Catalog.plugin_slots(chip) and str(chip.plugin_affixes[0].id) in Catalog.plugin_affix_pool(chip),"chip random property belongs to correct attack pool")
	check(Catalog.plugin_stats(chip).damage>=1.16 and Catalog.plugin_description(chip).contains("洗练"),"base ability remains and actual random property is described")
	var rolled:Dictionary=chip.duplicate(true)
	check(state.install_plugin(gun.uid,uid).begins_with("已安装"),"rolled chip installs")
	check(gun.plugin_instances[0].uid==uid and gun.plugin_instances[0].plugin_affixes==rolled.plugin_affixes,"installation keeps complete actual instance")
	check(economy.reroll_chip(state,uid).contains("先拆卸"),"installed chip has a clear disassembly path")
	var restored:SurvivalState=State.new();restored.deserialize(state.serialize())
	check(restored.get_item(gun.uid).plugin_instances[0].plugin_affixes==rolled.plugin_affixes,"installed random properties persist through save")
	check(restored.remove_mod(gun.uid,"plugin_0").begins_with("已卸下"),"rolled chip detaches")
	var detached:Dictionary=restored.get_item(uid)
	check(not detached.is_empty() and detached.plugin_affixes==rolled.plugin_affixes and detached.favorite and detached.raid_found==88,"detachment returns original UID rolls favorite and provenance")
	economy.store(restored,uid);coins=economy.credits
	check(economy.reroll_chip(restored,uid).contains("洗练完成") and economy.credits<coins,"warehouse chips can be washed without withdrawal")
	var vest:Dictionary=equip(state,"vest","vest",5);var defense:Dictionary=add(state,"plugin_shield",1,5)
	for index in range(25):
		economy.reroll_chip(state,defense.uid)
		var affix:Dictionary=defense.plugin_affixes[0]
		check(str(affix.id) in Catalog.plugin_affix_pool(defense) and float(affix.value)>0,"defense wash never creates attack-only property")
	var virtual:Dictionary={"id":"glock17","upgrade":0,"progression_version":1,"plugins":["plugin_damage"],"plugin_instances":[{"id":"plugin_damage","qty":1,"plugin_affixes":[{"id":"crit_chance","value":0.1}]}]}
	var virtual_stats:Dictionary=Catalog.weapon_stats(virtual)
	check(is_equal_approx(float(virtual_stats.crit_chance),0.15) and is_equal_approx(float(virtual_stats.damage),29.0),"shared combat uses both rolled attack property and original chip multiplier")
	var virtual_defense:Dictionary={"id":"vest","upgrade":0,"progression_version":1,"plugins":["plugin_shield"],"plugin_instances":[{"id":"plugin_shield","qty":1,"plugin_affixes":[{"id":"shield_regen","value":3.5}]}]}
	var virtual_bonus:Dictionary=Catalog.enhancement_stats(virtual_defense)
	check(is_equal_approx(float(virtual_bonus.shield_add),75.0) and is_equal_approx(float(virtual_bonus.shield_regen_add),3.5),"shared armor uses both base chip shield and rolled regeneration")
	var old_shield:float=state.max_shield()
	check(state.install_plugin(vest.uid,defense.uid).begins_with("已安装") and state.max_shield()>=old_shield+75,"defense instance contributes real shield capacity")
	check(state.install_plugin(gun.uid,uid).contains("请选择"),"chip located elsewhere cannot be installed by forged carried UID")
func ammo_transactions():
	var state:SurvivalState=empty();var economy:ExpeditionState=Economy.new();economy.credits=10000000
	var gun:Dictionary=equip(state,"glock17");var other:Dictionary=equip(state,"mp5","secondary")
	gun.preferred_ammo_rarity=2;other.preferred_ammo_rarity=2
	var before:Dictionary=state.serialize();var saved:Dictionary=economy.serialize()
	var quote:Dictionary=economy.ammo_purchase_quote(state)
	check(quote.ok and quote.rows.size()==1 and quote.rounds==141,"two same-caliber same-grade guns aggregate full magazines plus two reserves each")
	check(state.serialize()==before and economy.serialize()==saved,"quote has no state RNG currency or UID side effects")
	var bought:Dictionary=economy.buy_needed_ammo(state)
	check(bought.ok and bought.rounds==141 and bought.loaded_rounds==47 and bought.credits==quote.credits,"purchase matches reviewed exact quotation")
	check(gun.ammo==17 and other.ammo==30 and state.count_ammo("ammo_9mm",2)==94 and rounds(state)==141,"purchased rounds split exactly into both magazines and reserve")
	check(int(saved.credits)-economy.credits==int(quote.credits) and valid(state),"coin deduction and layout are correct")
	quote=economy.ammo_purchase_quote(state);check(quote.ok and quote.rounds==0 and quote.credits==0,"prepared loadout has zero purchase need")
	before=state.serialize();saved=economy.serialize();bought=economy.buy_needed_ammo(state)
	check(bought.ok and state.serialize()==before and economy.serialize()==saved,"repeat fully prepared purchase is idempotent")
	var mixed:SurvivalState=empty();var sidearm:Dictionary=equip(mixed,"glock17");var secondary:Dictionary=equip(mixed,"m1911","secondary")
	sidearm.preferred_ammo_rarity=1;secondary.preferred_ammo_rarity=3
	quote=economy.ammo_purchase_quote(mixed);check(quote.rows.size()==2 and quote.rounds==72,"different calibers and grades remain separate quote rows")
	var poor:ExpeditionState=Economy.new();poor.credits=1;before=mixed.serialize();saved=poor.serialize()
	check(not poor.buy_needed_ammo(mixed).ok and mixed.serialize()==before and poor.serialize()==saved,"insufficient coins reject full transaction")
	var packed:SurvivalState=empty();var empty_gun:Dictionary=equip(packed,"glock17");add(packed,"tech_core",30)
	before=packed.serialize();saved=economy.serialize()
	check(not economy.buy_needed_ammo(packed,[{"item_id":"ammo_9mm","rarity":0,"qty":18}]).ok and packed.serialize()==before and economy.serialize()==saved,"one excess purchased reserve round in full grid rolls back magazine and fee")
	bought=economy.buy_needed_ammo(packed,[{"item_id":"ammo_9mm","rarity":0,"qty":17}])
	check(bought.ok and empty_gun.ammo==17 and packed.count_ammo("ammo_9mm",0)==0,"exact magazine purchase works without any temporary free grid cell")
	before=packed.serialize();saved=economy.serialize();empty_gun.preferred_ammo_rarity=4;before=packed.serialize()
	check(not economy.buy_needed_ammo(packed,[{"item_id":"ammo_9mm","rarity":4,"qty":17}]).ok and packed.serialize()==before and economy.serialize()==saved,"grade switch cannot lose old magazine if full grid cannot accept returned rounds")
	var custom:SurvivalState=empty();var custom_gun:Dictionary=equip(custom,"glock17");custom_gun.preferred_ammo_rarity=1
	bought=economy.buy_needed_ammo(custom,[{"item_id":"ammo_9mm","rarity":1,"qty":9},{"item_id":"ammo_9mm","rarity":1,"qty":8}])
	check(bought.ok and bought.rows.size()==1 and custom_gun.ammo==17,"manual quantity cart merges equal caliber and quality before exact loading")
	var automatic:SurvivalState=empty();var automatic_gun:Dictionary=equip(automatic,"glock17");automatic_gun.ammo_rarity=5
	bought=economy.buy_needed_ammo(automatic,[{"item_id":"ammo_9mm","rarity":3,"qty":11}])
	check(bought.ok and automatic_gun.ammo==11 and automatic_gun.ammo_rarity==3 and automatic_gun.preferred_ammo_rarity==-1,"empty auto weapon immediately loads manually purchased higher-grade rounds")
	for tier in range(6):
		quote=economy.ammo_purchase_quote(custom,[{"item_id":"ammo_556","rarity":tier,"qty":7}])
		check(quote.ok and quote.credits>Catalog.item_value({"id":"ammo_556","qty":7,"rarity":tier}),"per-round purchase cannot be sold for a profit")
	before=custom.serialize();saved=economy.serialize()
	check(not economy.buy_needed_ammo(custom,[{"item_id":"knife","rarity":0,"qty":2}]).ok and custom.serialize()==before and economy.serialize()==saved,"invalid cart is harmless")
func weapon_catalogue():
	var count:int=0;var classes:Dictionary={};var state:SurvivalState=empty()
	for id in Catalog.items():
		var data:Dictionary=Catalog.items()[id]
		if data.kind!="gun":continue
		count+=1;classes[data.gun_class]=true
		check(Catalog.items()[data.ammo_type].kind=="ammo","gun ammo metadata is valid: "+id)
		var item:Dictionary=state._entry(str(id),1,0);var stats:Dictionary=Catalog.weapon_stats(item)
		check(stats.magazine>0 and stats.reload>0 and stats.gun_class==data.gun_class and stats.pellets==data.pellets,"shared combat stats include complete archetype metadata: "+id)
		var offer:Dictionary=Economy.shop_offers()[id]
		check(offer.rarity==0 and offer.upgrade==0 and offer.station=="","every firearm model is sold white +0: "+id)
	check(count>=16 and classes.size()>=7,"expanded catalog has at least sixteen guns across seven distinct classes")
	check(Catalog.items().m249.magazine==100 and Catalog.items().m24.cooldown>1 and Catalog.items().benelli_m4.pellets==8,"machinegun sniper and shotgun have distinct firing roles")
