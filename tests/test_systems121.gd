extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0
var pricing_models:int=0
var pricing_paths:int=0
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("SYSTEM121 FAIL: "+message)
func empty()->SurvivalState:
	var state:SurvivalState=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func bank()->ExpeditionState:
	var result:ExpeditionState=Economy.new();result.credits=900000000000
	for key in Economy.station_defs():result.stations[key]=true
	return result
func equipped(state:SurvivalState,id:String,level:int)->Dictionary:
	var slot:String=str(Catalog.items()[id].slot)
	state.receive_and_equip({"id":id,"qty":1,"upgrade":level,"progression_version":1},slot)
	return state.get_equipped(slot)
func model_value(id:String,level:int,count:int,body_cap_nominal:int=-1)->int:
	var affixes:Array=[];affixes.resize(count)
	var entry:Dictionary={"id":id,"qty":1,"upgrade":level,"rarity":Catalog.quality_for_level(level),"affixes":affixes}
	if body_cap_nominal>=0:entry.workshop_body_cap_nominal=body_cap_nominal
	return Catalog.item_value(entry)
func model_nominal_value(id:String,level:int,count:int)->int:
	var affixes:Array=[];affixes.resize(count)
	return Catalog.nominal_item_value({"id":id,"qty":1,"upgrade":level,"rarity":Catalog.quality_for_level(level),"affixes":affixes})
func _initialize():
	pricing();actual_transactions();health_progression();discovery_and_extraction();locks_and_batch()
	print("SYSTEM121_CHECKS=%d FAILURES=%d PRICING_MODELS=%d PRICING_PATHS=%d"%[checks,failures,pricing_models,pricing_paths])
	quit(1 if failures else 0)
func pricing():
	for id in Catalog.items():
		if not Catalog.enhancement_eligible({"id":id}):continue
		pricing_models+=1
		var prefix:Array=[0];var values:Array=[]
		for count in range(6):
			var row:Array=[]
			for level in range(101):row.append(model_value(id,level,count))
			values.append(row)
		for level in range(100):prefix.append(int(prefix.back())+Economy.enhancement_cost_at_level(id,level))
		for current in range(48,99):
			check(Economy.enhancement_cost_at_level(id,current)<Economy.enhancement_cost_at_level(id,current+1),"risk-band quote strictly increases by level for "+id)
		for start in range(51):
			for count in range(mini(5,int(start/10)),6):
				var valid:bool=true
				for finish in range(start+1,101):
					var ending_count:int=maxi(count,mini(5,int(finish/10)))
					var paid:int=int(prefix[finish])-int(prefix[start])
					var start_value:int=int(values[count][start])
					if Economy.enhancement_weapon_multiplier(id)>1:
						# New workshop provenance caps only weapon-body appreciation; raw found
						# loot retains its uncapped tier model under the global sale ratio.
						if model_value(id,finish,ending_count,model_nominal_value(id,start,count)+paid*10)-start_value>paid:valid=false
					elif int(values[ending_count][finish])-start_value>=paid:valid=false
					pricing_paths+=1
				check(valid,"all-success path cannot create resale profit from obtainable start %s +%d / %d affixes"%[id,start,count])
		var state:SurvivalState=empty();var economy:ExpeditionState=bank();var item:Dictionary=equipped(state,id,49)
		var ordinary:int=int(economy.cost_preview(state,item.uid).credits)
		item.legacy_affix_slots=5;item.affixes=[{"id":"power","value":0.5},{"id":"guardian","value":0.5},{"id":"recovery","value":0.5},{"id":"hauler","value":5},{"id":"compression","value":0.5}]
		item.favorite=true;item.expanded=true;economy._roll_counter=99999999
		check(economy.cost_preview(state,item.uid).credits==ordinary,"same model/current-level quote ignores retained rows and attempt history "+id)
	check(Economy.enhancement_cost_at_level("m4a1",48)==169002 and Economy.enhancement_cost_at_level("m4a1",79)==866040 and Economy.enhancement_cost_at_level("m4a1",80)==887148,"4.0 M4 advanced quotes stay3x armor after workshop2x and post50additional2x")
	var m4_total:int=0
	for current in range(50,80):m4_total+=Economy.enhancement_cost_at_level("m4a1",current)
	print("M4_50_TO_80_TOTAL ",m4_total," RESALE_GAIN ",model_value("m4a1",80,5)-model_value("m4a1",50,5))
func actual_transactions():
	var state:SurvivalState=empty();var economy:ExpeditionState=bank();var item:Dictionary=equipped(state,"m4a1",80)
	var before:int=economy.cost_preview(state,item.uid).credits
	for counter in range(1000):
		var rng:=RandomNumberGenerator.new();rng.seed=absi(str(item.uid).hash())+(counter+1)*130363+1101
		if rng.randf()>=0.55 and rng.randi_range(1,2)==1:economy._roll_counter=counter;break
	var coins:int=economy.credits
	check(economy.upgrade_item(state,item.uid).contains("强化失败") and item.upgrade==79,"real unprotected80 attempt fails to79")
	check(economy.cost_preview(state,item.uid).credits<before and coins-economy.credits==before,"post-downgrade quote drops immediately and previous attempt charges reviewed amount")
	var saved:Dictionary=economy.serialize();var copy:ExpeditionState=Economy.new();copy.deserialize(saved)
	var clone:SurvivalState=State.new();clone.deserialize(state.serialize())
	check(copy.cost_preview(clone,item.uid).credits==economy.cost_preview(state,item.uid).credits,"saved downgrade keeps same newly reduced quote")
	for iteration in range(150):
		var quoted:int=economy.cost_preview(state,item.uid).credits
		var current:int=item.upgrade;coins=economy.credits
		economy.upgrade_item(state,item.uid)
		check(coins-economy.credits==quoted,"every sequential attempt uses the current-level quote")
		if int(item.upgrade)<current:check(economy.cost_preview(state,item.uid).credits<quoted,"every actual downgrade immediately lowers next quote")
		if item.upgrade==100:break
func health_progression():
	var state:SurvivalState=empty();state.skills={"carry":3,"melee":4,"speed":2,"recovery":5};state.skill_points=50
	var old:Dictionary=state.serialize();old.erase("progression_mode");old.erase("skill_schema")
	state.deserialize(old,"extraction")
	check(state.skills=={"health":3,"stamina":4,"speed":2,"recovery":5} and state.skill_points==50,"pre1.2 growth mapping and unused points preserved")
	check(state.skill_definitions().health.max==20 and state.skill_definitions().stamina.max==5,"only health cap expands to20")
	state.skills.health=5;var prior:Dictionary=state.serialize();state.deserialize(prior,"extraction")
	check(state.skills.health==5 and state.max_health()==150,"existing1.2 health5 remains150 before further spending")
	for step in range(15):check(state.upgrade_skill("health").begins_with("技能提升") and state.skills.health==6+step,"health levels6through20 available")
	check(state.max_health()==300 and state.max_stamina()==160 and state.skills.stamina==4,"300health does not alter independent stamina level or limit")
	var before:Dictionary=state.serialize()
	check(state.upgrade_skill("health").contains("最高") and state.serialize()==before,"health21 cannot consume points")
	state.health=290;state.stamina=137;state.add_item("medkit");var medicine:Dictionary=state.inventory.back()
	check(state.use_item(medicine.uid).begins_with("已使用") and state.health==300 and state.stamina==137,"medicine genuinely heals to300 without changing stamina")
	state.health=299;state.buffs.regeneration={"name":"再生","remaining":10.0};state.tick(5,false,false)
	check(state.health==300 and state.stamina<=160,"regeneration respects raised HP cap and separate stamina cap")
	before=state.serialize();var restored:SurvivalState=State.new();restored.deserialize(JSON.parse_string(JSON.stringify(before)),"extraction")
	check(restored.skills.health==20 and restored.health==300 and restored.max_stamina()==160,"300HP and health20 survive JSON save")
	state.health=0;state.add_item("medkit");medicine=state.inventory.back();var quantity:int=state.count_item("medkit")
	check(not state.use_item(medicine.uid).begins_with("已使用") and state.health==0 and state.count_item("medkit")==quantity,"dead state cannot consume medicine to revive")
	state.skills.health=19;state.skill_points=1;state.upgrade_skill("health");state.add_xp(100000)
	check(state.health==0 and state.max_health()==300,"skill and XP level-up healing cannot revive a dead character")
	var classic:SurvivalState=State.new();classic.deserialize(old,"classic")
	check(classic.max_health()==100 and classic.skill_definitions().carry.max==5 and classic.skills.carry==3,"classic growth retains its old limits and stats")
	var dungeon:SurvivalState=State.new();dungeon.deserialize(before,"dungeon")
	check(dungeon.max_health()==100 and dungeon.max_stamina()==100 and dungeon.skill_definitions().is_empty(),"dungeon keeps independent growth rather than300HP extraction bonuses")
func discovery_and_extraction():
	var economy:ExpeditionState=bank()
	var red:String="stellar_heart"
	check(not economy.record_collection_discovery("water",1,1,"black") and not economy.record_collection_discovery("dam_badge",1,1,"black") and not economy.record_collection_discovery(red,0,1,"black") and not economy.record_collection_discovery(red,1,0,"black"),"discovery accepts only positive red/rainbow collectible observations in a real raid")
	check(economy.record_collection_discovery(red,2,3,"black") and economy.collection_discoveries[red].count==2 and not economy.collection_log.has(red),"finding red items counts observations without successful-collection unlock")
	economy.settle_raid(false,3,"black",[])
	check(economy.collection_discoveries[red].count==2 and not economy.collection_log.has(red),"death preserves discoveries without granting extraction credit")
	var carried:Array=[{"id":red,"uid":"same_red","qty":2,"raid_found":4},{"id":red,"uid":"same_red","qty":2,"raid_found":4},{"id":red,"uid":"already","qty":1,"raid_found":2,"raid_extracted":2}]
	economy.record_collection_discovery(red,2,4,"black")
	var result:Dictionary=economy.settle_raid(true,4,"black",carried)
	check(result.collections[red]==2 and economy.collection_log[red].count==2 and economy.collection_discoveries[red].count==4,"successful quantities dedupe physical UID and remain independent of discovery count")
	var before:Dictionary=economy.serialize();economy.settle_raid(true,4,"black",carried)
	check(economy.serialize()==before,"repeated extraction settlement cannot duplicate collected quantities")
	var restored:ExpeditionState=Economy.new();restored.deserialize(JSON.parse_string(JSON.stringify(before)))
	check(restored.collection_log[red].count==2 and restored.collection_discoveries[red].count==4 and restored.collection_discoveries[red].first_raid==3,"both ledgers and first discovery raid survive save")
	var legacy:Dictionary=before.duplicate(true);legacy.erase("collection_discoveries");legacy.collection_log[red].count=77
	restored.deserialize(legacy)
	check(restored.collection_log[red].count==77 and restored.collection_discoveries.is_empty(),"old successful quantity77 remains while unknown past discovery counts are not fabricated")
	var rainbow_count:int=0
	for id in Catalog.collectible_defs():
		if int(Catalog.collectible_defs()[id].rarity)!=6:continue
		rainbow_count+=1
		check(restored.record_collection_discovery(id,1,10,"no_return") and not restored.collection_log.has(id),"new rainbow collectible discovery does not unlock "+id)
		var item:Dictionary={"id":id,"qty":1,"uid":"rainbow_"+id,"raid_found":10}
		# Separate economy per new object avoids intentionally settled-raid duplicate guard.
		var rainbow:ExpeditionState=bank();rainbow.record_collection_discovery(id,1,10,"no_return")
		rainbow.settle_raid(true,10,"no_return",[item])
		check(rainbow.collection_log[id].count==1 and rainbow.collection_discoveries[id].count==1,"new rainbow collectible only counts successful physical extraction "+id)
	check(rainbow_count>=4,"four new rainbow collectibles flow through the generic ledgers")
func locks_and_batch():
	var state:SurvivalState=empty();var economy:ExpeditionState=bank()
	state.add_item("plugin_damage",1,6);var chip:Dictionary=state.inventory.back()
	var coins:int=economy.credits
	economy.set_chip_locks(state,chip.uid,[0,2])
	check(economy.credits==coins,"chip selections remain free in1.2.1")
	var kept:Array=[chip.plugin_affixes[0].duplicate(true),chip.plugin_affixes[2].duplicate(true)]
	for index in range(20):
		var quote:Dictionary=economy.chip_reroll_cost_preview(state,chip.uid,[0,2]);coins=economy.credits
		economy.reroll_chip(state,chip.uid,[0,2])
		check(quote.lock_fee==0 and coins-economy.credits==quote.base_cost+quote.maintenance and chip.plugin_affixes[0]==kept[0] and chip.plugin_affixes[2]==kept[1],"consecutive washes charge only current total and preserve locks")
	var item:Dictionary=equipped(state,"glock17",48)
	economy.credits=Economy.enhancement_cost_at_level("glock17",48)+Economy.enhancement_cost_at_level("glock17",49)
	coins=economy.credits
	var result:Dictionary=economy.upgrade_item_batch(state,item.uid,false,10)
	check(result.attempts==2 and result.successes==2 and result.failures==0 and item.upgrade==50 and result.credits_spent==coins and economy.credits==0,"batch refreshes price each level and stops atomically before unaffordable third attempt")
	var original:Dictionary=state.serialize();var saved:Dictionary=economy.serialize()
	check(economy.upgrade_item_batch(state,item.uid,false,10).attempts==0 and state.serialize()==original and economy.serialize()==saved,"empty-funds repeated batch cannot mutate state or random counter")
