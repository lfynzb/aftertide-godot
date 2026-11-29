extends SceneTree
const C=preload("res://scripts/catalog.gd")
const E=preload("res://scripts/expedition.gd")
const R=preload("res://scripts/raid_catalog.gd")
const S=preload("res://scripts/survival.gd")
const SkinsData=preload("res://scripts/skins.gd")
const Recovery=preload("res://scripts/enemy_recovery.gd")

func _initialize():call_deferred("run")

func item(id:String,level:int=0)->Dictionary:
	return {"id":id,"qty":1,"upgrade":level,"rarity":C.quality_for_level(level),"progression_version":1,"affixes":[],"plugins":[],"attachments":{},"ammo":0,"ammo_rarity":0}

func run():
	var out:Dictionary={"version":"4.2","date":"2026-11-16","money_unit":"当前游戏显示的金币；下方数字已完成旧货币÷10，不应再次除10。","weapons":[],"ammo":[],"maps":[],"upgrade_samples":[],"reroll":{},"storage":[],"medicines":[],"stations":E.station_defs(),"tiers":[],"growth":{},"collectibles":[],"salvage":[]}
	var offers:Dictionary=E.shop_offers()
	for id in C.weapon_models():
		var entry:Dictionary=item(id);var profile:Dictionary=C.weapon_profile(entry)
		profile.id=id;profile.name=C.items()[id].name;profile.sale_coins=C.item_value(entry)
		profile.magazine=int(C.weapon_stats(entry).magazine);profile.interval=float(C.weapon_stats(entry).cooldown)
		profile.purchase_coins=int(offers[id].price);profile.ammo_type=C.items()[id].ammo_type;profile.rpm=60.0/profile.interval;out.weapons.append(profile)
	for q in range(6):
		var entry:Dictionary={"id":"ammo_9mm","qty":30,"rarity":q}
		var stats:Dictionary=C.ammo_stats(q);stats.rarity=q;stats.name=C.RARITY_NAMES[q]
		stats.purchase_30=int(offers["ammo_9mm" if q==0 else "ammo_9mm_r%d"%q].price)
		stats.sale_30=C.item_value(entry);stats.medicine_seconds=C.medicine_use_seconds({"id":"medkit","rarity":q})
		out.ammo.append(stats)
	for id in R.maps():
		var m:Dictionary=R.maps()[id];var row:Dictionary={"id":id,"name":m.name,"pressure":m.pressure,"size":[m.size.x,m.size.y],"boss_count":m.boss_count,"loot_retention":R.loot_retention(id),"tiers":[],"human_weapon_pool":R.human_weapon_pool(id)}
		for tier in R.available_tiers(id):
			var t:Dictionary=R.tier_profile(tier)
			var pressure:Dictionary=R.pressure_profile(id,tier)
			var c:Dictionary=R.combat_profile("boss",tier)
			var health:float=262.5*float(pressure.health)*float(c.health_mult)*10.0
			row.tiers.append({"id":tier,"name":t.name,"entry_fee":R.entry_fee(id,tier),"time_limit_seconds":t.time_limit,"density":t.density,"pressure":pressure,"loot":R.map_loot_profile(id,tier),"common_zombie_hp":75.0*float(pressure.health)*float(R.combat_profile("zombie",tier).health_mult)*5.0,"boss_generic_hp":health,"satan_hp":health*1.2 if id=="hell" else 0,"michael_hp":health*1.15 if id=="heaven" else 0,"boss_ability_damage_factor":float(pressure.damage)*float(c.damage_mult),"boss_tempo":R.boss_pressure_adjustment(tier)})
		out.maps.append(row)
	for tier in ["normal","confidential","black","despair","no_return"]:
		out.tiers.append({"id":tier,"name":R.tier_profile(tier).name,"quality_weights":R.quality_weights(tier),"biological_tempo":R.biological_tempo(tier),"boss_combat_profile":R.combat_profile("boss",tier),"human_combat_profile":R.combat_profile("gunner",tier),"boss_pressure_adjustment":R.boss_pressure_adjustment(tier)})
	for level in [0,4,9,14,19,20,24,25,49,50,59,79,80,82,99]:
		out.upgrade_samples.append({"from":level,"to":level+1,"rate":1.0 if level<50 else maxf(.36,.85-(level-50)*.01),"cards_on_failure":maxi(0,level-49),"reference_armor":E.enhancement_cost_at_level("vest",level),"entry":E.enhancement_cost_at_level("glock17",level),"advanced":E.enhancement_cost_at_level("akm",level),"elite":E.enhancement_cost_at_level("scar_h",level)})
	out.upgrade_curve=[]
	for level in range(100):
		out.upgrade_curve.append({"from":level,"to":level+1,"success_rate":1.0 if level<50 else maxf(.36,.85-(level-50)*.01),"cards_on_failure":maxi(0,level-49),"armor":E.enhancement_cost_at_level("vest",level),"entry":E.enhancement_cost_at_level("glock17",level),"advanced":E.enhancement_cost_at_level("akm",level),"elite":E.enhancement_cost_at_level("scar_h",level)})
	var state:S=S.new();state.reset();state.inventory.clear();state.set_progression_mode("extraction")
	for slot in state.equipped:state.equipped[slot]=""
	out.growth=state.skill_definitions()
	var economy:E=E.new()
	var gear_quotes:Array=[];var chip_quotes:Array=[]
	for level in [10,25,50,80,100]:
		var entry:Dictionary=state._entry("scar_h",1,C.quality_for_level(level));entry.upgrade=level;C.normalize_enhancement(entry)
		state.inventory.append(entry);state.equipped.weapon=entry.uid
		var q:Dictionary=economy.gear_reroll_cost_preview(state,entry.uid,[])
		var locked:Dictionary=economy.gear_reroll_cost_preview(state,entry.uid,[0])
		gear_quotes.append({"level":level,"slots":entry.affixes.size(),"no_locks":q.credits,"one_lock":locked.credits})
	for rarity in range(7):
		var entry:Dictionary=state._entry("plugin_damage",1,rarity)
		state.inventory.append(entry)
		var q:Dictionary=economy.chip_reroll_cost_preview(state,entry.uid,[])
		chip_quotes.append({"rarity":rarity,"name":C.RARITY_NAMES[rarity],"slots":entry.get("plugin_affixes",[]).size(),"no_locks":q.credits})
	out.reroll={"gear":gear_quotes,"chips":chip_quotes,"quality_weights":[48,24,13,7,4.5,2.5,1],"quality_scales":C.AFFIX_QUALITY_SCALES,"affixes":C.affixes()}
	for id in C.items():
		var data:Dictionary=C.items()[id]
		if data.get("slot","") in ["backpack","rig"]:
			var entry:Dictionary=item(id);var grid:Vector2i=C.storage_grid(entry)
			out.storage.append({"id":id,"name":data.name,"slot":data.slot,"grid":[grid.x,grid.y],"weight":data.weight,"capacity":data.get("capacity",0),"weight_reduction":data.get("weight_reduction",0),"purchase_coins":int(offers.get(id,{}).get("price",0)),"sale_coins":C.item_value(entry)})
		if data.get("kind","")=="medicine":out.medicines.append({"id":id,"name":data.name,"health":data.get("health",0),"buff":data.get("buff",""),"duration":data.get("duration",0),"purchase_coins":int(offers.get(id,{}).get("price",0)),"qty_in_offer":int(offers.get(id,{}).get("qty",1))})
		if data.get("kind","")=="collectible":out.collectibles.append({"id":id,"name":data.name,"rarity":data.rarity,"size":data.size,"sale_coins":C.item_value({"id":id,"qty":1,"rarity":data.rarity}),"zone":data.get("zone","")})
	for level in [0,10,19,25,50,80,100]:out.salvage.append({"enemy_level":level,"drop_level":Recovery.recovered_level(level)})
	out.skins={"price_single":SkinsData.DRAW_PRICE,"price_ten":SkinsData.DRAW_PRICE*10,"skin_chance":SkinsData.DROP_CHANCE,"pity_limit":SkinsData.PITY_LIMIT,"hidden_given_skin":.125,"ammo_weights":SkinsData.AMMO_WEIGHTS}
	var path:String="res://docs/4.2数值导出原始.json"
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(out,"\t"));file.close()
	print("NUMERICS42 exported ",out.weapons.size()," guns, ",out.maps.size()," maps, ",out.collectibles.size()," collectibles -> ",path)
	quit()
