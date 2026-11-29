extends SceneTree
const C=preload("res://scripts/catalog.gd")
const E=preload("res://scripts/expedition.gd")
const S=preload("res://scripts/survival.gd")
const Money=preload("res://scripts/economy.gd")
const Validation=preload("res://scripts/net/coop_validation.gd")
const Auto=preload("res://scripts/auto_enhancement.gd")
var checks:int=0
var failures:Array[String]=[]
var evidence:Dictionary={}

func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("ENHANCEMENT40: "+label)

func _initialize():call_deferred("run")

func empty()->SurvivalState:
	var state=S.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state

func bank()->ExpeditionState:
	var result=E.new();result.credits=900000000000
	for id in E.station_defs():result.stations[id]=true
	return result

func equip(state:SurvivalState,id:String,level:int=0)->Dictionary:
	var item:Dictionary=state._entry(id,1,0)
	item.upgrade=level;C.normalize_enhancement(item)
	var result:Dictionary=state.receive_and_equip(item,str(C.items()[id].slot))
	check(result.ok,"fixture equip "+id+str(level))
	return state.get_item(str(result.get("uid","")))

func run():
	price_matrix();transactions();level50_boundary();reroll_prices();resale_sequences();contents();persistence();invalid_attempts()
	var file=FileAccess.open("/tmp/enhancement-prices40-result.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"evidence":evidence},"\t"));file.close()
	print("ENHANCEMENT40 ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

func price_matrix():
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/economy31_prices.json"))
	var counts:Dictionary={"entry":0,"advanced":0,"elite":0,"armor":0}
	for id in old.upgrades:
		var data:Dictionary=C.items()[id]
		var weapon:bool=data.kind in ["gun","melee"]
		var category:String=str(data.get("weapon_category","entry"))
		var multiple:int=int({"entry":2,"advanced":3,"elite":4}[category]) if weapon else 1
		counts[category if weapon else "armor"]+=1
		for level in range(100):
			var expected:int=(Money.amount(int(old.upgrades.vest[level]))*multiple if weapon else Money.amount(int(old.upgrades[id][level])))*2*(2 if level>=50 else 1)
			if data.has("armor_rank"):expected=roundi(Money.amount(int(old.upgrades.vest[level]))*2*(2 if level>=50 else 1)*float(data.enhancement_cost_multiplier))
			check(E.enhancement_cost_at_level(id,level)==expected,"exact current-level fee "+id+" +"+str(level))
			if level>=49:check(E.enhancement_cost_at_level(id,level)>E.enhancement_cost_at_level(id,level-1),"dropping level decreases quote "+id+str(level))
		check(E.enhancement_cost_at_level(id,-1)==0 and E.enhancement_cost_at_level(id,100)==0,"outside upgrade bounds "+id)
	check(E.enhancement_cost_at_level("ammo_9mm",1)==0,"non equipment remains ineligible")
	check(E.enhancement_cost_at_level("scar_h",19)==363336,"reported SCAR19to20 final2x is363336")
	check(E.enhancement_cost_at_level("scar_h",82)==1240160,"SCAR82to83 has additional post50 fee1240160")
	evidence.model_counts=counts
	for level in [0,19,24,49,50,51,79,82,99]:
		evidence[str(level)+"→"+str(level+1)]={"armor":E.enhancement_cost_at_level("vest",level),"entry":E.enhancement_cost_at_level("glock17",level),"advanced":E.enhancement_cost_at_level("akm",level),"elite":E.enhancement_cost_at_level("scar_h",level)}

func transactions():
	for id in ["glock17","compound_bow","akm","scar_h","barrett_m82","spear","vest","hiking_pack"]:
		var state=empty();var base=bank();var item:Dictionary=equip(state,id,19);var uid:String=item.uid
		var before:int=base.credits;var quoted:int=int(base.cost_preview(state,uid).credits)
		var old_body:int=C.nominal_body_value(item)
		check(base.upgrade_item(state,uid).contains("强化成功") and before-base.credits==quoted and item.upgrade==20,"single exact quote and payment "+id)
		check(base.last_upgrade_result.paid==quoted and base.cost_preview(state,uid).credits==E.enhancement_cost_at_level(id,20),"next fee follows actual new level "+id)
		if C.items()[id].kind in ["gun","melee"]:
			check(item.workshop_body_cap_nominal==old_body+quoted*10 and C.nominal_body_value(item)<=int(item.workshop_body_cap_nominal),"committed fee limits body appreciation "+id)
		else:check(not item.has("workshop_body_cap_nominal"),"armor resale unchanged "+id)
		var state_copy=empty();state_copy.deserialize(state.serialize());var base_copy=bank();base_copy.deserialize(base.serialize())
		var start:int=base.credits;var result:Dictionary=base.upgrade_item_batch(state,uid,false,10)
		for index in range(10):base_copy.upgrade_item(state_copy,uid)
		check(result.attempts==10 and result.credits_spent==start-base.credits and state.serialize()==state_copy.serialize() and base.serialize()==base_copy.serialize(),"batch equals ten real single attempts "+id)

func level50_boundary():
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/economy31_prices.json"))
	for id in ["glock17","akm","scar_h","spear","vest","hiking_pack"]:
		var multiple:int=E.enhancement_weapon_multiplier(id)
		var reference:String="vest" if multiple>1 else id
		for level in [49,50,51,99]:
			var state=empty();var base=bank();var item:Dictionary=equip(state,id,level);var uid:String=item.uid
			var expected:int=Money.amount(int(old.upgrades[reference][level]))*2*multiple*(2 if level>=50 else 1)
			var before:int=base.credits;var quoted:int=int(base.cost_preview(state,uid).credits)
			check(quoted==expected,"post50 exact boundary preview "+id+str(level))
			base.upgrade_item(state,uid)
			check(before-base.credits==expected and base.last_upgrade_result.paid==expected,"post50 actual boundary payment "+id+str(level))
		var state=empty();var base=bank();var item:Dictionary=equip(state,id,50);var uid:String=item.uid
		var high:int=Money.amount(int(old.upgrades[reference][50]))*4*multiple
		var low:int=Money.amount(int(old.upgrades[reference][49]))*2*multiple
		force_failure(base,item,1)
		var auto=Auto.new()
		auto.configure(func()->Dictionary:
			return {"allowed":true,"reason":"","state":state,"economy":base,"profile_key":"pricing-boundary","selected_uid":uid},
			func(target_uid:String,protection:bool)->Dictionary:
				var counter:int=base._roll_counter;var message:String=base.upgrade_item(state,target_uid,protection)
				return {"attempted":counter!=base._roll_counter,"saved":true,"message":message})
		var balance:int=base.credits
		check(auto.start(uid).ok,"automatic boundary upgrade starts "+id)
		var step:Dictionary=auto.tick(.45)
		check(step.attempted and item.upgrade==49 and step.next_cost==low and balance-base.credits==high,"automatic50failure pays high fee then quotes low49 "+id)
		step=auto.tick(.45)
		check(step.attempted and item.upgrade==50 and step.next_cost==high and balance-base.credits==high+low,"automatic49success pays low fee then restores high50 "+id)
		auto.stop()
		check(not auto.active,"automatic boundary fixture stops cleanly "+id)

func reroll_prices():
	for id in ["glock17","akm","scar_h","vest","hiking_pack"]:
		for level in [10,20,50,82,100]:
			var state=empty();var base=bank();var item:Dictionary=equip(state,id,level);var uid:String=item.uid
			var locked:Array=[0] if item.affixes.size()>1 else []
			var coins:int=base.credits;base.set_gear_locks(state,uid,locked)
			check(base.credits==coins,"gear lock selection remains free "+id+str(level))
			var nominal:int=35000+level*2000
			var expected_base:int=Money.amount(nominal)*2
			var expected_maintenance:int=Money.amount(locked.size()*ceili(nominal*.35))*2
			var quote:Dictionary=base.gear_reroll_cost_preview(state,uid,locked)
			check(quote.base_cost==expected_base and quote.maintenance==expected_maintenance and quote.lock_fee==0 and quote.credits==expected_base+expected_maintenance,"gear wash and lock maintenance exactly2x "+id+str(level))
			var index:int=1 if not locked.is_empty() else 0
			check(base.reroll_cost_preview(state,uid,index).credits==quote.credits,"legacy reroll preview uses same new quote "+id+str(level))
			var kept:Dictionary=item.affixes[0].duplicate(true)
			check(base.reroll_item_all(state,uid,locked).contains("洗练完成") and coins-base.credits==quote.credits,"whole-group gear wash charges new total once "+id+str(level))
			if not locked.is_empty():check(item.affixes[0]==kept,"gear wash preserves selected locked value")
			coins=base.credits
			check(base.reroll_affix(state,uid,index).contains("洗练完成") and coins-base.credits==quote.credits,"legacy action charges same doubled full-group price "+id+str(level))
			if not locked.is_empty():check(item.affixes[0]==kept,"legacy gear wash preserves selected locked value")
			base.credits=int(quote.credits)-1;var original:Dictionary=state.serialize();var saved:Dictionary=base.serialize()
			check(base.reroll_item_all(state,uid,locked).contains("不足") and state.serialize()==original and base.serialize()==saved,"doubled gear fee affordability is atomic "+id+str(level))
	for tier in range(7):
		var state=empty();var base=bank();state.add_item("plugin_damage",1,tier)
		var chip:Dictionary=state.inventory.back();var uid:String=chip.uid
		var locked:Array=[0,1] if chip.plugin_affixes.size()>2 else []
		var coins:int=base.credits;base.set_chip_locks(state,uid,locked)
		check(base.credits==coins,"chip lock selection remains free tier"+str(tier))
		var nominal:int=int([1500,4000,10000,25000,70000,180000,600000][tier])
		var expected_base:int=Money.amount(nominal)*2
		var expected_maintenance:int=Money.amount(locked.size()*ceili(nominal*.35))*2
		var quote:Dictionary=base.chip_reroll_cost_preview(state,uid,locked)
		check(quote.base_cost==expected_base and quote.maintenance==expected_maintenance and quote.credits==expected_base+expected_maintenance and quote.lock_fee==0,"every chip quality wash and lock maintenance exactly2x "+str(tier))
		if quote.max:continue
		var kept:Array=chip.plugin_affixes.duplicate(true)
		check(base.reroll_chip(state,uid,locked).contains("洗练完成") and coins-base.credits==quote.credits,"chip actual wash charges doubled total once "+str(tier))
		for index in locked:check(chip.plugin_affixes[index]==kept[index],"chip lock remains unchanged tier"+str(tier))
		base.credits=int(quote.credits)-1;var original:Dictionary=state.serialize();var saved:Dictionary=base.serialize()
		check(base.reroll_chip(state,uid,locked).contains("不足") and state.serialize()==original and base.serialize()==saved,"doubled chip fee affordability is atomic "+str(tier))
	evidence.reroll={"gear82_base":39800,"gear82_one_lock_total":53730,"rainbow_chip_base":120000,"rainbow_chip_two_locks_total":204000}

func force_failure(base:ExpeditionState,item:Dictionary,drop:int):
	var rate:float=1.0 if int(item.upgrade)<50 else maxf(0.36,0.85-float(int(item.upgrade)-50)*0.01)
	for counter in range(10000):
		var random=RandomNumberGenerator.new();random.seed=absi(str(item.uid).hash())+(counter+1)*130363+1101
		if random.randf()>=rate and random.randi_range(1,2)==drop:
			base._roll_counter=counter;return
	check(false,"seeded failure fixture found")

func resale_sequences():
	for id in ["glock17","akm","scar_h","barrett_m82"]:
		var state=empty();var base=bank();var item:Dictionary=equip(state,id);var uid:String=item.uid
		var original:int=C.nominal_body_value(item);var paid:int=0;var start:int=base.credits
		for attempt in range(140):
			var previous_body:int=C.nominal_body_value(item);var cost:int=int(base.cost_preview(state,uid).credits)
			if C.progression_level(item)>=100:break
			base.upgrade_item(state,uid);paid+=cost
			check(C.nominal_body_value(item)<=previous_body+cost*10,"single attempt cannot create resale profit "+id+str(attempt))
			check(C.nominal_body_value(item)<=original+paid*10 and start-base.credits==paid,"whole run bounded by actual fees "+id+str(attempt))
		check(C.item_value(item)<=int(C.items()[id].base_shop_price)+paid,"buy upgrade sell never yields profit "+id)
		var sell:int=C.item_value(item);state.unequip("weapon");var balance:int=base.credits
		base.sell_items(state,[uid]);check(base.credits-balance==sell and state.get_item(uid).is_empty(),"actual sale honors cap "+id)
	# Old, naturally high-level guns retain all preexisting value until first new-price upgrade.
	var state=empty();var base=bank();var item:Dictionary=equip(state,"scar_h",82);var uid:String=item.uid
	var natural:Dictionary=item.duplicate(true);var previous:int=C.item_value(natural)
	check(not item.has("workshop_body_cap_nominal") and base.sale_value(item)==previous,"legacy loot no automatic resale markdown")
	for loss in [1,2]:
		item.upgrade=82;C.normalize_enhancement(item);force_failure(base,item,loss)
		var before:int=C.nominal_body_value(item);var quote:int=int(base.cost_preview(state,uid).credits)
		base.upgrade_item(state,uid)
		check(item.upgrade==82-loss and base.last_upgrade_result.paid==quote and base.cost_preview(state,uid).credits==E.enhancement_cost_at_level("scar_h",82-loss),"failure drops and immediately reprices "+str(loss))
		check(C.nominal_body_value(item)<=before+quote*10,"failure cap never creates profit "+str(loss))
	base.warehouse.append(state._entry("protection_card",100,5));item.upgrade=82;C.normalize_enhancement(item)
	force_failure(base,item,2);var cards:int=base.material_count(state,"protection_card");var cost:int=int(base.cost_preview(state,uid).credits)
	base.upgrade_item(state,uid,true)
	check(item.upgrade==82 and base.last_upgrade_result.protected and base.last_upgrade_result.paid==cost and cards-base.material_count(state,"protection_card")==33,"protection behavior and exact payment unchanged")

func contents():
	var state=empty();var base=bank();var item:Dictionary=equip(state,"scar_h",19);var uid:String=item.uid
	var attachment:String=""
	for id in C.items():
		if C.compatible_attachment(item,id):attachment=id;break
	check(attachment!="","compatible component fixture")
	state.add_item(attachment,1,5);var part:Dictionary=state.inventory.back()
	check(state.install_attachment(uid,part.uid).begins_with("已安装"),"real attachment installs")
	state.add_item("plugin_damage",1,5);var chip:Dictionary=state.inventory.back();var chip_price:int=C.nominal_item_value(chip)
	check(state.install_plugin(uid,chip.uid).begins_with("已安装"),"real chip installs")
	item.ammo=5;item.ammo_rarity=5
	var bare:int=C.nominal_body_value(item);var price:int=int(base.cost_preview(state,uid).credits)
	base.upgrade_item(state,uid)
	check(item.workshop_body_cap_nominal==bare+price*10,"cap does not absorb expensive attachments or ammunition")
	var attachment_price:int=C.nominal_item_value({"id":attachment,"qty":1,"rarity":5})
	var ammo_price:int=C.nominal_item_value({"id":C.items().scar_h.ammo_type,"qty":5,"rarity":5})
	check(C.nominal_item_value(item)==C.nominal_body_value(item)+attachment_price+chip_price+ammo_price,"installed components retain independent full values")
	var total:int=C.nominal_item_value(item);var cap:int=int(item.workshop_body_cap_nominal)
	check(state.remove_mod(uid,str(C.items()[attachment].slot)).begins_with("已卸下") and state.remove_mod(uid,"plugin_0").begins_with("已卸下"),"real attachment and chip removal")
	check(item.workshop_body_cap_nominal==cap and C.nominal_item_value(item)==total-attachment_price-chip_price,"removing components cannot launder cap")
	for entry in state.inventory.duplicate():
		if entry.id==attachment:state.install_attachment(uid,entry.uid)
		elif entry.id=="plugin_damage":state.install_plugin(uid,entry.uid)
	check(item.workshop_body_cap_nominal==cap and C.nominal_item_value(item)==total,"reinstall preserves cap and total price")

func persistence():
	var state=empty();var base=bank();var item:Dictionary=equip(state,"scar_h",19);var uid:String=item.uid
	base.upgrade_item(state,uid);var cap:int=int(item.workshop_body_cap_nominal);var value:int=C.item_value(item)
	var wire:Dictionary=bytes_to_var(var_to_bytes(state.serialize()))
	check(Validation.valid_loadout(wire),"enhanced loadout admitted by co-op validator")
	var peer=empty();peer.deserialize(wire,"extraction")
	check(peer.get_item(uid).workshop_body_cap_nominal==cap and C.item_value(peer.get_item(uid))==value,"co-op wire round trip preserves cap")
	var json:Dictionary=JSON.parse_string(JSON.stringify(peer.serialize()))
	check(Validation.valid_loadout(json),"JSON integer cap admitted by co-op validator")
	var restored=empty();restored.deserialize(json,"extraction")
	check(restored.get_item(uid).workshop_body_cap_nominal==cap and C.item_value(restored.get_item(uid))==value,"save JSON and normalization preserve cap")
	restored.unequip("weapon");base.store(restored,uid)
	var restored_base=bank();restored_base.deserialize(JSON.parse_string(JSON.stringify(base.serialize())))
	check(restored_base.warehouse[0].workshop_body_cap_nominal==cap,"warehouse save retains cap")
	restored_base.retrieve(restored,uid)
	var transferred:Dictionary=restored.extract_entry(uid);var receiver=empty()
	check(receiver.insert_entry(transferred) and receiver.get_item(uid).workshop_body_cap_nominal==cap and C.item_value(receiver.get_item(uid))==value,"stash and player transfer preserve cap")
	for bad in [-1,1.5,"123",C.WORKSHOP_BODY_CAP_MAX+1]:
		var altered:Dictionary=wire.duplicate(true);altered.inventory[0].workshop_body_cap_nominal=bad
		check(not Validation.valid_loadout(altered),"malformed network cap rejected "+str(bad))

func invalid_attempts():
	var state=empty();var base=bank();var item:Dictionary=equip(state,"scar_h",19);var uid:String=item.uid
	base.credits=0;var before:Dictionary=state.serialize()
	check(base.upgrade_item(state,uid).contains("不足") and state.serialize()==before and not item.has("workshop_body_cap_nominal"),"unpaid attempts never mark original loot")
	base.credits=900000000;base.stations.weapon_bench=false
	check(base.upgrade_item(state,uid).contains("请先建造") and state.serialize()==before,"missing workshop immutable")
	base.stations.weapon_bench=true;state.unequip("weapon");before=state.serialize()
	check(base.upgrade_item(state,uid).contains("先穿戴") and state.serialize()==before,"unequipped item immutable")
