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
func _initialize():
	test_open_shop()
	test_upgrade_prices()
	test_field_equipment()
	print("ECONOMY06_RESULT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
func test_open_shop():
	var state=empty_state();var economy=Expedition.new()
	economy.credits=2000000000000
	var offers:Dictionary=Expedition.shop_offers()
	check(is_same(offers,Expedition.shop_offers()),"shop definitions are cached instead of rebuilt on every refresh")
	for id in state.catalog:
		var kind:String=state.catalog[id].kind
		if kind in ["gun","melee","equipment","upgrade","ammo","medicine"] and id!="tech_core":
			check(offers.has(id),"every supply model has a shop offer: "+id)
			var offer:Dictionary=offers[id]
			check(offer.station=="" and offer.rarity==0 and offer.upgrade==0,"all base models are unlocked white +0: "+id)
			var before:int=economy.credits
			check(economy.buy_item(state,id).begins_with("购买完成") and economy.credits==before-int(offer.price),"unbuilt workshops cannot hide or block purchase: "+id)
			var bought:Dictionary=economy.warehouse.back()
			check(bought.rarity==0 and bought.upgrade==0 and economy.sale_value(bought)<int(offer.price),"purchased base item stays white +0 and cannot flip for profit: "+id)
		elif kind in ["collectible","valuable","food","material","quest","plugin","protection","attachment","upgrade"]:
			check(not offers.has(id),"shop excludes collectibles and retired resources: "+id)
	for offer in offers.values():
		if state.catalog[offer.item_id].kind!="ammo":continue
		var before:int=economy.credits
		check(economy.buy_item(state,offer.id).begins_with("购买完成") and economy.credits==before-int(offer.price),"all six ammo qualities have no workshop gate")
		check(economy.warehouse.back().rarity==offer.rarity and economy.warehouse.back().upgrade==0,"ammunition quality is independent of enhancement")
		check(economy.cost_preview(state,economy.warehouse.back().uid).max,"ammunition cannot be enhanced")
func test_upgrade_prices():
	var state=empty_state();var economy=Expedition.new()
	economy.stations={"weapon_bench":true,"armor_bench":true,"recycler":true}
	var eligible:int=0
	for id in state.catalog:
		if not Catalog.enhancement_eligible({"id":id}):continue
		eligible+=1
		var item:Dictionary=state._entry(id,1,0)
		economy.warehouse=[];state.inventory=[item]
		for slot in state.equipped:state.equipped[slot]=""
		state.equipped[str(state.catalog[item.id].slot)]=item.uid
		economy.credits=2000000000000
		var original_value:int=Catalog.item_value(item)
		var cumulative:int=0
		for level in range(1,51):
			var old:Dictionary=item.duplicate(true)
			var counter:int=economy._roll_counter
			var quote:Dictionary=economy.cost_preview(state,item.uid)
			check(item==old and economy._roll_counter==counter and quote==economy.cost_preview(state,item.uid),"enhancement quote is stable and side-effect free")
			var before:int=economy.credits
			var result:String=economy.upgrade_item(state,item.uid)
			cumulative+=int(quote.credits)
			check(result.begins_with("强化成功") and item.upgrade==level and item.rarity==mini(5,int(level/5)) and economy.credits==before-int(quote.credits),"level and quality advance together at advertised price: %s +%d"%[id,level])
			check(item.affixes.size()==int(level/10),"new affixes unlock only at +10 +20 +30 +40 +50")
			check(Catalog.item_value(item)-Catalog.item_value(old)<=int(quote.credits) and Catalog.item_value(item)-original_value<=cumulative,"single-step and cumulative enhancement cannot create resale profit")
			for affix in item.affixes:check(affix.id in Catalog.affix_pool(item),"new affix belongs to its equipment group")
		var bank:int=economy.credits
		var maxed:Dictionary=item.duplicate(true)
		check(not economy.cost_preview(state,item.uid).max and economy.cost_preview(state,item.uid).next_level==51 and economy.credits==bank and item==maxed,"+51 risky quote neither charges nor changes item")
		var others:Array=item.affixes.slice(1).duplicate(true)
		var selected:Dictionary=item.affixes[0].duplicate(true)
		check(economy.reroll_affix(state,item.uid,0).contains("洗练完成") and item.affixes[0]!=selected and item.affixes.size()==others.size()+1,"group wash changes unlocked rows and preserves progression")
		check(item.affixes[0].id in Catalog.affix_pool(item),"reroll never crosses offensive and defensive pools")
	check(eligible>=20,"pricing regression covers all weapon and armor models")
	# A found item keeps its prior value; the new workshop cap limits rarity-step appreciation.
	for level in [4,9,14,19,24,29,39,49]:
		var item:Dictionary={"id":"m4a1","uid":"found_%d"%level,"qty":1,"upgrade":level,"rarity":Catalog.quality_for_level(level),"progression_version":1}
		Catalog.normalize_enhancement(item)
		economy.warehouse=[];state.inventory=[item]
		for slot in state.equipped:state.equipped[slot]=""
		state.equipped[str(state.catalog[item.id].slot)]=item.uid
		economy.credits=2000000000000
		var before:int=Catalog.item_value(item)
		var price:int=economy.cost_preview(state,item.uid).credits
		economy.upgrade_item(state,item.uid)
		check(Catalog.item_value(item)-before<=price,"found pre-threshold gear cannot exploit a cheap quality jump")
func test_field_equipment():
	var catalogue:Dictionary=Catalog.items()
	var rng=RandomNumberGenerator.new();rng.seed=601337
	for zone in Raids.maps():
		for tier in Raids.available_tiers(zone):
			var highest:int=0
			for kind in ["weapons","gear","ammo","medical","secure"]:
				var valid:bool=true
				for i in range(180):
					for tuple in Raids.roll_loot([],kind,zone,tier,rng):
						if Catalog.enhancement_eligible({"id":tuple[0]}):
							if tuple.size()!=4:valid=false;continue
							var level:int=int(tuple[3]);highest=maxi(highest,level)
							if level<0 or level>Raids.field_level_cap(zone) or int(tuple[2])!=Catalog.quality_for_level(level):valid=false
							var entry:Dictionary={"id":tuple[0],"qty":tuple[1],"rarity":tuple[2],"upgrade":level,"progression_version":1}
							Catalog.normalize_enhancement(entry)
							if entry.upgrade!=level or entry.affixes.size()!=int(level/10):valid=false
						elif tuple.size()>3 and int(tuple[3])!=0:valid=false
				check(valid,"field tuple levels remain explicit coherent and capped by map: %s/%s/%s"%[zone,tier,kind])
			for kind in ["gunner","elite","boss","spitter","zombie"]:
				var valid:bool=true;var levels:Dictionary={};var ammo_ok:bool=true
				for i in range(80):
					var loadout:Array=Raids.enemy_loadout(kind,zone,tier,rng)
					for item in loadout:
						if Catalog.enhancement_eligible(item):
							if item.upgrade>Raids.field_level_cap(zone) or item.upgrade<0 or item.rarity!=Catalog.quality_for_level(item.upgrade) or item.get("progression_version",0)!=1 or item.affixes.size()!=int(item.upgrade/10):valid=false
							levels[int(item.upgrade)]=true
						if catalogue[item.id].kind=="ammo" and (item.qty<180 or item.qty>240):ammo_ok=false
				check(valid and (levels.size()>1 if kind=="elite" else true) and ammo_ok,"enemy equipment is real capped progression; independently rolled elite grades and sustained ammunition: %s/%s/%s"%[zone,tier,kind])
			var profile:Dictionary=Raids.combat_profile("elite",tier)
			check(profile.has_all(["health_mult","damage_mult","aim_time","shot_cooldown","projectile_speed","accuracy_spread","reload_time"]),"combat profile supplies every shared AI parameter")
	var black:Dictionary=Raids.combat_profile("elite","black")
	check(black.aim_time>=0.12 and black.aim_time<=0.2 and black.health_mult>Raids.combat_profile("elite","normal").health_mult,"black elite has faster aim and substantially increased health")
