extends SceneTree
const C=preload("res://scripts/catalog.gd")
const E=preload("res://scripts/expedition.gd")
const S=preload("res://scripts/survival.gd")
const R=preload("res://scripts/raid_catalog.gd")
const Money=preload("res://scripts/economy.gd")
var checks:int=0
var failures:Array[String]=[]
var report:Dictionary={"version":"4.2","models":[],"protection_matrix":[],"map_model_weights":{},"presets":[]}
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("ARMOR42 "+label)
func entry(id:String,level:int,affix_count:int=0,quality:int=3)->Dictionary:
	var result:Dictionary={"id":id,"qty":1,"upgrade":level,"rarity":C.quality_for_level(level),"progression_version":1,"affixes":[]}
	C.normalize_enhancement(result);result.affixes=[]
	for type in ["armor","shield","shield_regen","damage_reduction","resistance"].slice(0,affix_count):
		var definition:Dictionary=C.affixes()[type]
		result.affixes.append({"id":type,"value":(float(definition.min)+float(definition.max))*.5*float(C.AFFIX_QUALITY_SCALES[quality]),"rarity":quality})
	return result
func run():
	model_and_prices();storage_prices();upgrade_prices();protection();loadouts_and_loot();old_storage_affixes()
	report.checks=checks;report.failures=failures
	report.formulas={"currency_unit":"表中所有价格均为玩家实际看到的金币，不需再除10。代码nominal仅为历史内部单位。","armor_storage_sale":"裸件：floor(round(购买价 × 10 × 品质价值倍率 × 数量 × (1+0.08×强化级) × (1+0.04×词条数)) / 10 / 3)。已安装芯片与配件等先并入完整物品名义价值再统一取整回收；绑定/任务品仍可0元出售。","quality_value_multipliers":C.ARMOR_VALUE_QUALITY_MULTIPLIERS,"protection":"clamp(1 - (1-clamp(基础甲+词条/芯片甲+0.016×min(L,25)-穿甲×max(0.25,1-0.01L),0,0.90)) × 0.8909^max(0,L-25),0,型号上限)","model_caps":C.ARMOR_PROTECTION_CAPS,"enhancement":"防弹系列以4.1标准甲费用为锚；四档×0.65/0.85/1/1.3。武器入门/进阶/高阶×2/3/4标准甲；背包弹挂保留4.1费用。所有既有全局×2及当前等级≥50再×2仍保留。","limits":"保护矩阵为单件部位防护，不是全身最终减伤；独立免伤另外相乘；非枪伤沿用全身防护80%上限（含buff最多85%），高强化存在同质化，留待受击部位/抗性版本重新设计。","enemy_armor":"NPC保留0.973后期曲线，50级之后仅12%防御等级斜率，型号上限与玩家相同；不会改玩家保存的等级或属性。"}
	var file=FileAccess.open("/tmp/armor42-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print("ARMOR42 ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
func model_and_prices():
	var offers:Dictionary=E.shop_offers();var counts:Dictionary={}
	check(C.armor_models().size()==12,"four complete three-slot armor series")
	for id in C.armor_models():
		var data:Dictionary=C.items()[id];var rank:int=data.armor_rank
		var key:String=str(rank)+str(data.slot);counts[key]=int(counts.get(key,0))+1
		check(data.armor_series==C.ARMOR_SERIES[rank-1],"series data "+id)
		check(offers.has(id) and int(offers[id].price)==int(data.base_shop_price),"white shop uses model quote "+id)
		check(C.item_value(entry(id,0))==int(int(data.base_shop_price)/3),"white armor recycles at one-third purchase "+id)
		check(C.item_value(entry(id,0))<int(offers[id].price),"no shop/resale arbitrage "+id)
		var model:Dictionary={"id":id,"name":data.name,"series":data.armor_series,"series_name":data.armor_series_name,"rank":rank,"slot":data.slot,"base_armor":data.armor,"weight":data.weight,"buy_price":data.base_shop_price,"sell_white":C.item_value(entry(id,0)),"cap":data.protection_cap,"enhancement_multiplier":data.enhancement_cost_multiplier,"levels":[]}
		for level in [0,25,50,80,100]:
			var item:Dictionary=entry(id,level);var rolled:Dictionary=entry(id,level,mini(5,int(level/10)))
			model.levels.append({"level":level,"quality":C.quality_for_level(level),"sale_plain":C.item_value(item),"sale_affixed":C.item_value(rolled),"enhance_next":E.enhancement_cost_at_level(id,level),"shield_base":C.enhancement_stats(item).shield_add})
		report.models.append(model)
		for level in range(100):
			for count in range(6):
				var current:Dictionary=entry(id,level,count);var next:Dictionary=entry(id,level+1,maxi(count,mini(5,int((level+1)/10))))
				check(C.item_value(next)-C.item_value(current)<=E.enhancement_cost_at_level(id,level),"upgrade cannot create positive resale margin "+id+str(level)+"/"+str(count))
	for count in counts.values():check(count==1,"one model per series and body slot")
	# All existing IDs retain their slot, level, unique rolls and installed chips.
	for id in ["cap","jacket","padded_legs","helmet","tactical_legs","ballistic_helmet","vest","armored_legs","plate_carrier"]:
		var state=S.new();state.reset();var old:Dictionary=state._entry(id,1,5);old.upgrade=83;C.normalize_enhancement(old);old.plugins=["plugin_armor"]
		old.plugin_rarities={"plugin_armor":5};old.uid="legacy_"+id;state.inventory=[old]
		for slot in state.equipped:state.equipped[slot]=""
		state.equipped[C.items()[id].slot]=old.uid
		var saved:Dictionary=state.serialize();var restored=S.new();restored.deserialize(saved,"extraction")
		var kept:Dictionary=restored.get_item(old.uid)
		check(kept.id==id and kept.upgrade==83 and kept.affixes==old.affixes and kept.plugins==old.plugins,"legacy armor identity/level/rolls/chips survive "+id)
func storage_prices():
	report.storage_models=[]
	var previous:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/economy31_prices.json"))
	for id in C.storage_model_prices():
		var data:Dictionary=C.items()[id]
		check(E.shop_offers()[id].price==data.base_shop_price,"storage purchase follows capacity model "+id)
		check(C.item_value(entry(id,0))==int(int(data.base_shop_price)/3),"storage white recovery one-third "+id)
		var model:Dictionary={"id":id,"name":data.name,"slot":data.slot,"grid":data.grid,"capacity":data.get("capacity",0),"weight_reduction":data.get("weight_reduction",0),"buy_price":data.base_shop_price,"sell_white":C.item_value(entry(id,0)),"levels":[]}
		for level in [0,25,50,80,100]:model.levels.append({"level":level,"sale_plain":C.item_value(entry(id,level)),"sale_affixed":C.item_value(entry(id,level,mini(5,int(level/10)))),"enhance_next":E.enhancement_cost_at_level(id,level)})
		report.storage_models.append(model)
		for level in range(100):
			check(E.enhancement_cost_at_level(id,level)==Money.amount(int(previous.upgrades[id][level]))*2*(2 if level>=50 else 1),"storage workshop unchanged "+id+str(level))
			for count in range(6):
				check(C.item_value(entry(id,level+1,maxi(count,mini(5,int((level+1)/10)))))-C.item_value(entry(id,level,count))<=E.enhancement_cost_at_level(id,level),"storage upgrade no resale arbitrage "+id+str(level)+"/"+str(count))
func upgrade_prices():
	var previous:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/economy31_prices.json"))
	for id in C.items():
		var data:Dictionary=C.items()[id]
		if data.kind not in ["gun","melee"]:continue
		for level in range(100):
			var reference:int=Money.amount(int(previous.upgrades.vest[level]))*2*(2 if level>=50 else 1)
			check(E.enhancement_cost_at_level(id,level)==reference*E.enhancement_weapon_multiplier(id),"all weapon prices retain old 2/3/4x reference "+id+str(level))
	for id in C.armor_models():
		for level in range(100):
			var reference:int=Money.amount(int(previous.upgrades.vest[level]))*2*(2 if level>=50 else 1)
			check(E.enhancement_cost_at_level(id,level)==roundi(reference*float(C.items()[id].enhancement_cost_multiplier)),"armor price series multiplier "+id+str(level))
			if level>=49:check(E.enhancement_cost_at_level(id,level)>E.enhancement_cost_at_level(id,level-1),"failure discount follows lower actual level "+id+str(level))
	check(E.enhancement_cost_at_level("scar_h",19)==363336,"SCAR19→20 unchanged363336")
	check(E.enhancement_cost_at_level("scar_h",82)==1240160,"SCAR82→83 unchanged1240160")
func protection():
	for slot in ["helmet","vest","legs"]:
		var ids:Array=[]
		for id in C.armor_models():
			if C.items()[id].slot==slot:ids.append(id)
		for level in [0,25,50,80,100]:
			for quality in [-1,3,5]:
				for ammo in range(6):
					var last:float=-1
					for id in ids:
						var item:Dictionary=entry(id,level,0 if quality<0 else mini(5,int(level/10)),maxi(0,quality))
						var value:float=C.armor_protection(item,ammo)
						check(value>=last,"higher armor series never weaker "+id+str(level)+str(ammo));last=value
						check(value<=C.armor_protection_cap(item),"model-specific cap "+id+str(level))
						if ammo>0:check(value<=C.armor_protection(item,ammo-1),"penetration never improves armor "+id)
						report.protection_matrix.append({"id":id,"level":level,"affix_quality":quality,"affix_count":item.affixes.size(),"ammo_quality":ammo,"protection":value,"damage_taken_fraction":1.0-value})
		for quality in [3,5]:
			for level in [80,100]:
				var last:float=-1
				for id in ids:
					var value:float=C.armor_protection(entry(id,level,5,quality),5)
					check(value>last,"endgame series remain distinct "+id+str(level));last=value
func loadouts_and_loot():
	var state=S.new();state.reset();var bank=E.new();bank.credits=900000000
	for id in E.station_defs():bank.stations[id]=true
	for preset in E.loadout_presets():
		var quote:Dictionary=bank.loadout_quote(state,preset)
		check(quote.ok and quote.credits>quote.resale_value,"preset buy/resale safety "+preset)
		var ranks:Array=[]
		for row in quote.items:
			var data:Dictionary=C.items()[row.item_id]
			if data.has("armor_rank"):ranks.append(data.armor_rank)
		check(ranks.size()==3 and ranks[0]==ranks[1] and ranks[1]==ranks[2],"preset armor matches named model series "+preset)
		report.presets.append({"id":preset,"name":quote.name,"price":quote.credits,"resale_value":quote.resale_value,"armor_rank":ranks[0]})
	var rng=RandomNumberGenerator.new();rng.seed=420042
	for map in R.maps():
		report.map_model_weights[map]={}
		for tier in R.available_tiers(map):
			report.map_model_weights[map][tier]=R.armor_series_weights(map,tier)
			var seen:Dictionary={}
			for n in range(80):
				var loot:Array=R.enemy_loadout("gunner",map,tier,rng);var actual:int=0
				for item in loot:
					var data:Dictionary=C.items()[item.id]
					if data.has("armor_rank"):
						actual+=1;seen[data.armor_rank]=true
						if tier=="normal":check(data.armor_rank<4 and C.quality_tier(item)<4,"normal NPC no heavy model/gold quality")
				check(actual==3,"human guard has three valid independent armor slots")
			check(seen.size()>=2,"mixed armor models remain randomized "+map+tier)
func old_storage_affixes():
	var state=S.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	var backpack:Dictionary=entry("expedition_pack",100);backpack.uid="legacy_pack";backpack.affixes=[{"id":"guardian","value":.75,"rarity":5}]
	state.inventory.append(backpack);state.equipped.backpack=backpack.uid
	for id in ["cap","helmet","ballistic_helmet","heavy_helmet"]:
		var armor:Dictionary=entry(id,100,5);armor.uid=id;state.inventory.append(armor);state.equipped.helmet=id
		var armor_only:float=1.0-(1.0-state.armor_for_slot("helmet",5))/(1.0-state.buff_damage_reduction())
		check(armor_only<=C.armor_protection_cap(armor)+.000001,"legacy storage defense cannot erase model cap "+id)
