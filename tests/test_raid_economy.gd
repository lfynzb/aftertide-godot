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
func _initialize():
	test_purchases()
	test_probabilities()
	print("%s: %d economy / pricing / loot probability checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(1 if failures else 0)
func test_purchases():
	var state=State.new();state.reset()
	var economy=Expedition.new();economy.reset(state)
	check(economy.credits==300000 and economy.economy_version==4,"new expedition has 300000 budget and physical economy")
	check(economy.material_count(state,"ammo_9mm")==60,"starter reserve includes physical ammunition")
	var clean_start:bool=true
	for item in state.inventory+economy.warehouse:
		if state.catalog[item.id].kind in ["food","material"]:clean_start=false
	check(clean_start,"new extraction starter kit contains no food water or construction materials")
	var offers:Dictionary=economy.shop_offers()
	check(offers.ammo_9mm.station=="" and offers.bandage.station=="" and offers.glock17.station=="","basic supplies need no facility")
	check(not offers.has("stellar_heart") and not offers.has("legacy_manifest"),"collectibles and migration vouchers are not sold by shop")
	for offer in offers.values():
		var item:Dictionary=state._entry(offer.item_id,offer.qty,offer.rarity)
		check(economy.sale_value(item)<int(offer.price),"every offer costs more than resale value: "+offer.id)
		check(state.catalog[offer.item_id].kind not in ["food","material","quest"],"shop never introduces food water or construction resources: "+offer.id)
	for id in ["ammo_9mm","ammo_45","ammo_556","ammo_762","ammo_12g"]:
		for rarity in range(1,6):check(offers[id+"_r%d"%rarity].rarity==rarity,"six quality ammunition can be purchased")
	var bank:int=economy.credits
	var inventory:Dictionary=state.serialize()
	check(economy.buy_item(state,"ammo_9mm",2).begins_with("购买完成") and economy.credits==bank-2*int(offers.ammo_9mm.price),"purchase charges advertised price")
	check(economy.material_count(state,"ammo_9mm")==120 and state.inventory==inventory.inventory,"purchases enter warehouse without moving carried items")
	var unchanged:Dictionary=economy.serialize()
	check(economy.buy_item(state,"ammo_9mm",100).contains("1–99") and economy.serialize()==unchanged,"invalid purchase amount cannot change state")
	bank=economy.credits
	check(economy.buy_item(state,"m4a1").begins_with("购买完成") and economy.credits==bank-int(offers.m4a1.price) and economy.warehouse.back().rarity==0 and economy.warehouse.back().upgrade==0,"all weapon models are directly available as white +0 without facilities")
	economy.credits=0;economy.pending_coins=1000000
	check(economy.buy_item(state,"bandage").begins_with("金币不足"),"legacy pending income cannot fund purchases")
	economy.credits=5000000
	for id in economy.station_defs():
		var definition:Dictionary=economy.station_defs()[id]
		check(definition.cost.materials.is_empty(),"facility costs only account coins: "+id)
		if id not in ["stash","radio"]:
			bank=economy.credits
			check(economy.build_station(state,id).begins_with("已建成") and economy.credits==bank-int(definition.cost.credits),"facility deducts exact displayed cost: "+id)
	var weapon:String=state.get_equipped("weapon").uid
	for i in range(10):check(economy.upgrade_item(state,weapon).begins_with("强化成功"),"equipment enhancement works at new price scale")
	bank=economy.credits
	var wash_quote:Dictionary=economy.gear_reroll_cost_preview(state,weapon)
	check(economy.reroll_affix(state,weapon,0).contains("洗练完成") and bank-economy.credits==int(wash_quote.credits),"coin paid whole-group affix reroll charges reviewed price")
	for id in economy.base_recipes():
		var recipe:Dictionary=economy.base_recipes()[id]
		check(economy.sale_value(state._entry(recipe.result,recipe.qty,0))<recipe.cost.credits,"legacy recipe cannot bypass no-arbitrage prices: "+id)
	var bound:Dictionary=state._entry("crowbar",1,5);bound.bound=true
	check(economy.sale_value(bound)==0 and economy.sale_value({"id":"boat_key","qty":1})==0,"bound and quest items retain zero sale value")
	for rarity in range(6):
		var item:Dictionary={"id":"glock17","qty":1,"rarity":rarity}
		check(economy.sale_value(item)==Catalog.item_value(item),"sale and catalogue valuation are identical")
	check(Raids.tiers().normal.entry_fee==0 and Raids.tiers().confidential.entry_fee==20000 and Raids.tiers().black.entry_fee==80000,"entry prices use new economy scale")
func test_probabilities():
	var maps:Dictionary=Raids.maps();var tiers:Dictionary=Raids.tiers();var collections:Dictionary=Raids.collectibles()
	check(maps.keys()==["dam","lab","harbor","hell","heaven"] and tiers.size()==5,"five maps expose five difficulty definitions")
	check(collections.size()>=70,"catalogue includes varied-area physical valuables")
	for zone in maps:
		check(maps[zone].red_ids.size()>=2 and Raids.available_tiers(zone).size()==3,"every map keeps exclusive red pool and three supported tiers")
		for id in maps[zone].red_ids:check(collections[id].zone==zone and int(collections[id].rarity)==5,"red pool follows six-tier map exclusivity")
	var original:Array=[["wood",20],["water",2],["stellar_heart",1,5]]
	var source:Array=original.duplicate(true)
	var rng=RandomNumberGenerator.new();var duplicate=RandomNumberGenerator.new()
	rng.seed=77;duplicate.seed=77
	check(Raids.roll_loot(source,"secure","dam","black",rng)==Raids.roll_loot(source,"secure","dam","black",duplicate) and source==original,"loot is deterministic and never modifies source")
	var means:Array=[];var counts:Array=[]
	var ordered:Array=["normal","confidential","black","despair","no_return"]
	for tier in ordered:
		check(tiers[tier].loot_multiplier==1.0,"difficulty has no hidden resale multiplier")
		rng.seed=202604+ordered.find(tier)*97
		var zone:String="hell" if tier in ["despair","no_return"] else "dam"
		var reds:int=0;var hearts:int=0;var bad_map:bool=false
		for i in range(20000):
			for item in Raids.roll_loot([],"secure",zone,tier,rng):
				var id:String=str(item.id) if item is Dictionary else str(item[0])
				var quality:int=int(item.rarity) if item is Dictionary else int(item[2])
				if id=="stellar_heart":hearts+=1
				elif id=="stellar_tear":continue
				elif quality==5:
					reds+=1
					if collections[id].zone!=zone:bad_map=true
		check(not bad_map and absf(float(reds)/20000-float(tiers[tier].red_chance))<0.012,"secure red probability and map restriction: "+tier)
		check(absf(float(hearts)/20000-float(tiers[tier].heart_chance))<0.0015,"stellar heart retains advertised rare roll: "+tier)
		counts.append([reds,hearts])
		var total:int=0;var seen:Dictionary={}
		for i in range(6000):
			var rolled:Array=Raids.roll_loot([],"weapons",zone,tier,rng)
			total+=int(rolled[0][2]);seen[int(rolled[0][2])]=true
		means.append(float(total)/6000)
		var weights:Array=Raids.quality_weights(tier);var total_weight:float=0
		for weight in weights:total_weight+=float(weight)
		var valid:bool=true
		for quality in range(6):
			if float(weights[quality])==0 and seen.has(quality):valid=false
			if float(weights[quality])/total_weight*6000>25 and not seen.has(quality):valid=false
		check(valid,"quality sample follows supported weighted tiers without requiring statistically rare outcomes: "+tier)
		print("LOOT05_STATS %s: %d reds / %d hearts in 20000 secure rolls; mean gun tier %.3f"%[tier,reds,hearts,float(total)/6000])
	for index in range(1,ordered.size()):
		check(means[index-1]<means[index],"higher difficulty raises mean physical equipment quality: "+ordered[index])
		check(counts[index-1][0]<counts[index][0],"higher difficulty raises map-red frequency: "+ordered[index])
