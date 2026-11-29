extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
const Skins=preload("res://scripts/skins.gd")
const OLD_SERIES:Array=["akm_vulcan","scar_prism"]
const COLORS:Array=["red","orange","yellow","green","cyan","blue","violet"]
var checks:int=0
var failures:int=0
var sampling:Dictionary={}
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("SYSTEM31: "+label)
func plain(value):return JSON.parse_string(JSON.stringify(value))
func empty()->SurvivalState:
	var state:SurvivalState=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func funded()->ExpeditionState:
	var bank:ExpeditionState=Economy.new();bank.credits=50000000
	return bank
func legacy30()->Dictionary:
	var old_codes:Dictionary={}
	for series in OLD_SERIES:
		var variants:Array=COLORS.duplicate();variants.append("halo" if series=="akm_vulcan" else "diamond")
		for variant in variants:
			var code:String=("AK30-" if series=="akm_vulcan" else "SC30-")+str(variant).to_upper()+("-VULCAN" if series=="akm_vulcan" else "-PRISM")
			old_codes[code]={"series":series,"variant":variant}
	return {"version":1,"account_seed":314159265,"next_serial":41,"instances":[
		{"id":"vulcan","uid":"skin_314159265_3","serial":3,"series":"akm_vulcan","variant":"red","wear":0.237,"hidden":false,"source":"redeem"},
		{"id":"prism","uid":"skin_314159265_40","serial":40,"series":"scar_prism","variant":"diamond","wear":0.891,"hidden":true,"source":"draw"}],
		"pools":{"akm_vulcan":{"since_skin":73,"total_pulls":1003,"skin_hits":19,"natural_hits":11,"pity_hits":8},"scar_prism":{"since_skin":79,"total_pulls":507,"skin_hits":10,"natural_hits":4,"pity_hits":6}},
		"selected":{"akm_vulcan":"skin_314159265_3","scar_prism":"skin_314159265_40"},"codes":old_codes,"used_codes":{"AK30-RED-VULCAN":true,"SC30-DIAMOND-PRISM":true}}
func _initialize():
	catalogue();migration();independent_transactions();redemption();physical_application();persistence();probabilities()
	FileAccess.open("/tmp/system31-result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"sampling":sampling},"\t"))
	print("SYSTEM31 ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
func catalogue():
	var definitions:Dictionary=Skins.series_defs()
	check(definitions.keys()==["akm_vulcan","scar_prism","awm_dragon"] and definitions.is_read_only(),"three stable ordered read-only pools")
	for series in definitions:
		var row:Dictionary=definitions[series];var hidden:int=0
		check(row.variants.size()==8 and row.variants.is_read_only(),"eight immutable variants "+series)
		for variant in row.variants:
			if row.variants[variant].hidden:hidden+=1
			else:check(variant in COLORS,"ordinary color identity "+series+":"+variant)
		check(hidden==1 and row.variants[row.hidden_variant].hidden,"one declared hidden variant "+series)
		check(row.price==100000 and row.chance==0.01 and row.pity==80 and row.hidden_chance==0.125,"original odds and scaled denomination price "+series)
		check(Skins.series_for_weapon(str(row.weapon_id))==series and Catalog.items()[row.weapon_id].ammo_type==row.ammo_id,"model routing and real caliber "+series)
	check(Skins.series_for_weapon("m4a1")=="" and Skins.series_for_weapon("")=="","unskinned models never route to another pool")
	check(definitions.awm_dragon.name=="AWM 星渊" and definitions.awm_dragon.hidden_variant=="dragon" and definitions.awm_dragon.variants.dragon.name=="御龙天穹","new AWM names and hidden ID")
	check(definitions.awm_dragon.ammo_id=="ammo_338" and definitions.awm_dragon.skin_id=="dragon","AWM has .338 rewards and dragon appearance")
	var codes:Dictionary=Skins.codes_defs();var prior:Dictionary=legacy30().codes;var new_count:int=0
	check(codes.size()==24+SkinCollection.currency_codes().size(),"twenty-four unchanged skin codes plus current money codes")
	for code in prior:check(codes.has(code) and codes[code]==prior[code],"existing fixed code unchanged "+code)
	for code in codes:
		if code.begins_with("AW31-"):
			new_count+=1;check(codes[code].series=="awm_dragon" and code.ends_with("-DRAGON"),"AW31 code targets new series "+code)
	check(new_count==8 and codes["AW31-DRAGON-DRAGON"].variant=="dragon","eight new codes include exactly the dragon hidden")
func migration():
	var legacy:Dictionary=legacy30();FileAccess.open("/tmp/system31-fixture30.json",FileAccess.WRITE).store_string(JSON.stringify(legacy,"\t"))
	var skin=Skins.new();skin.deserialize(plain(legacy));var after:Dictionary=skin.serialize()
	for field in ["account_seed","next_serial","instances","selected","used_codes"]:check(plain(after[field])==plain(legacy[field]),"3.0 migration preserves exact "+field)
	for series in OLD_SERIES:check(after.pools[series]==legacy.pools[series],"3.0 migration preserves every old counter "+series)
	for code in legacy.codes:check(after.codes[code]==legacy.codes[code],"3.0 migration retains code definition "+code)
	check(after.pools.awm_dragon=={"since_skin":0,"total_pulls":0,"skin_hits":0,"natural_hits":0,"pity_hits":0} and skin.inventory("awm_dragon").is_empty(),"old account gains zeroed AWM pool without freebies")
	check(skin.quote("akm_vulcan").guarantee_in==7 and skin.quote("scar_prism").guarantee_in==1 and skin.quote("awm_dragon").guarantee_in==80,"each migrated pity countdown exact")
	var snapshot:Dictionary=skin.serialize();skin.deserialize(plain(snapshot))
	check(plain(snapshot)==plain(skin.serialize()),"repeated migration is idempotent")
	for code in legacy.used_codes:
		check(not skin.redeem(code).ok and plain(skin.serialize())==plain(snapshot),"old used code remains consumed "+code)
	var state:SurvivalState=empty();var bank:ExpeditionState=funded();var old_bank:Dictionary=bank.serialize();old_bank.skins=legacy;old_bank.credits=7654321
	bank.deserialize(plain(old_bank));check(bank.credits==7654321 and bank.skin_inventory().size()==2,"account migration does not mint coins or replace existing finishes")
	state.receive_and_equip({"id":"akm","uid":"item_330","qty":1,"upgrade":80,"progression_version":1,"ammo":13,"ammo_rarity":4,"preferred_ammo_rarity":4,"favorite":true,"attachments":{"optic":"scope_4x","laser":"green_laser"},"weapon_skin":legacy.instances[0].duplicate(true)},"weapon")
	var old_gun:Dictionary=state.get_equipped("weapon").duplicate(true)
	var stored:Dictionary=state._entry("scar_h",1,5);stored.uid="item_440";stored.weapon_skin=legacy.instances[1].duplicate(true);stored.ammo=11;stored.ammo_rarity=5;stored.preferred_ammo_rarity=5;stored.attachments={"muzzle":"hybrid_suppressor","stock":"adaptive_stock"};stored.favorite=true
	old_bank.warehouse=[stored.duplicate(true)]
	var loaded:SurvivalState=State.new();loaded.deserialize(plain(state.serialize()));bank.deserialize(plain(old_bank))
	for field in ["uid","upgrade","rarity","affixes","ammo","ammo_rarity","preferred_ammo_rarity","favorite","attachments","weapon_skin","grid_x","grid_y","rotated"]:
		check(plain(loaded.get_equipped("weapon")[field])==plain(old_gun[field]),"old carried AK retains "+field)
		check(plain(bank.warehouse[0][field])==plain(stored[field]),"old warehouse SCAR retains "+field)
	check(bank.credits==7654321 and plain(bank.skin_inventory())==plain(legacy.instances),"full physical-account migration still preserves coins and both old finishes")
	# Freeze the 3.0 stream formula as a compatibility oracle, independently of new series definitions.
	for series in OLD_SERIES:
		var expected:Array=legacy_next_ten(legacy,series)
		var restored=Skins.new();restored.deserialize(plain(legacy))
		check(restored.roll(series,10)==expected,"3.0 next ten rewards including UID and wear unchanged "+series)
	var fresh:Dictionary=old_bank.duplicate(true);fresh.erase("skins");bank.deserialize(fresh)
	check(bank.credits==7654321 and bank.skin_inventory().is_empty() and bank.skins.pools.size()==3 and bank.skin_redemption_codes().size()==24+SkinCollection.currency_codes().size(),"pre-skin account receives empty three-pool setup only")
func legacy_next_ten(raw:Dictionary,series:String)->Array:
	var snapshot:Dictionary=raw.duplicate(true);var result:Array=[];var pool:Dictionary=snapshot.pools[series]
	var variants:Array=COLORS.duplicate();variants.append("halo" if series=="akm_vulcan" else "diamond")
	for index in range(10):
		var rng:=RandomNumberGenerator.new();rng.seed=int(snapshot.account_seed)+absi(series.hash())+(int(pool.total_pulls)+1)*104729
		var natural:bool=rng.randf()<0.01;var guarantee:bool=int(pool.since_skin)>=79;pool.total_pulls+=1
		if natural or guarantee:
			var variant:String=str(variants[rng.randi_range(0,7)]);var serial:int=int(snapshot.next_serial)
			var instance:Dictionary={"id":"vulcan" if series=="akm_vulcan" else "prism","series":series,"variant":variant,"wear":snappedf(rng.randf_range(0.001,0.999),0.001),"hidden":variant in ["halo","diamond"],"uid":"skin_%d_%d"%[int(snapshot.account_seed),serial],"serial":serial,"source":"draw"}
			snapshot.next_serial+=1;pool.since_skin=0;result.append({"kind":"skin","instance":instance,"pity":guarantee and not natural})
		else:
			pool.since_skin+=1;var roll_value:float=rng.randf()*100.0;var quality:int=5
			for tier in range(6):
				roll_value-=float([60,23,10,5,1.8,0.2][tier])
				if roll_value<0:quality=tier;break
			result.append({"kind":"ammo","item":{"id":"ammo_762" if series=="akm_vulcan" else "ammo_762n","qty":30,"rarity":quality}})
	return result
func independent_transactions():
	var state:SurvivalState=empty();var bank:ExpeditionState=funded();bank.skins.deserialize(legacy30())
	var old:Dictionary=bank.serialize();var carried:Dictionary=state.serialize();var quote:Dictionary=bank.skin_draw_quote("awm_dragon",10)
	check(quote.ok and quote.credits==1000000 and quote.guarantee_in==80 and old==bank.serialize() and carried==state.serialize(),"AWM quote is readonly at scaled ten-pull price")
	var before:int=bank.credits;var result:Dictionary=bank.draw_skins(state,"awm_dragon",10);var rounds:int=0
	check(result.ok and result.rewards.size()==10 and before-bank.credits==1000000 and bank.skins.pools.awm_dragon.total_pulls==10,"AWM ten-pull charges once and advances only ten attempts")
	for reward in result.rewards:
		if reward.kind=="ammo":check(reward.item.id=="ammo_338" and reward.item.qty==30,"AWM miss gives thirty actual .338 rounds");rounds+=30
		else:check(reward.instance.series=="awm_dragon","AWM draw cannot grant another series")
	check(state.count_item("ammo_338")==0 and bank.material_count(state,"ammo_338")==rounds,"AWM miss supply enters warehouse exactly once")
	for series in OLD_SERIES:check(bank.skins.pools[series]==old.skins.pools[series] and bank.skin_inventory(series)==old.skins.instances.filter(func(item):return item.series==series),"new pool does not change old pool or instances "+series)
	for series in Skins.series_defs():
		bank.skins.pools[series].since_skin=79;var pools:Dictionary=bank.skins.pools.duplicate(true);before=bank.credits
		result=bank.draw_skins(state,series,1)
		check(result.ok and result.rewards[0].kind=="skin" and result.rewards[0].instance.series==series and bank.skins.pools[series].since_skin==0 and before-bank.credits==100000,"80th guarantee works independently "+series)
		for other in Skins.series_defs():
			if other!=series:check(bank.skins.pools[other]==pools[other],"guarantee does not advance neighboring pool "+other)
	bank.credits=99999;old=bank.serialize();carried=state.serialize()
	check(not bank.draw_skins(state,"awm_dragon",1).ok and old==bank.serialize() and carried==state.serialize(),"AWM insufficient funds atomically preserves source counters codes and warehouse")
	check(not bank.draw_skins(state,"awm_dragon",0).ok and not bank.draw_skins(state,"awm_dragon",11).ok and not bank.draw_skins(state,"dragon",1).ok and old==bank.serialize(),"invalid pool or count cannot charge")
func redemption():
	var state:SurvivalState=empty();var bank:ExpeditionState=funded();bank.skins.deserialize(legacy30())
	var old:Dictionary=bank.serialize();var found:Dictionary={}
	for code in Skins.codes_defs():
		if not code.begins_with("AW31-"):continue
		var result:Dictionary=bank.redeem_skin_code(state," "+code.to_lower()+" ")
		check(result.ok and result.instance.series=="awm_dragon" and result.instance.wear>=0.001 and result.instance.wear<=0.5,"new code redeems correct skin with improved wear "+code)
		check(not found.has(result.instance.uid) and result.instance.serial>=41,"new redemption uses fresh globally unique serial "+code);found[result.instance.uid]=true
		var snapshot:Dictionary=bank.serialize();check(not bank.redeem_skin_code(state,code).ok and snapshot==bank.serialize(),"AW31 code once per save "+code)
	check(bank.skin_inventory("awm_dragon").size()==8 and bank.credits==old.credits and bank.skins.pools==old.skins.pools,"all eight AW31 redeems neither charge coins nor affect any pool")
	for code in old.skins.used_codes:check(bank.skins.used_codes[code],"new codes retain old redemption status "+code)
	var separate:ExpeditionState=funded();check(separate.redeem_skin_code(state,"AW31-DRAGON-DRAGON").ok,"same fixed dragon code works once in another save")
func physical_application():
	var state:SurvivalState=empty();var bank:ExpeditionState=funded();var reward:Dictionary=bank.redeem_skin_code(state,"AW31-DRAGON-DRAGON");var finish:Dictionary=reward.instance
	state.receive_and_equip({"id":"awm","uid":"item_900","qty":1,"upgrade":80,"progression_version":1,"ammo":5,"ammo_rarity":5,"favorite":true,"attachments":{"optic":"scope_8x","barrel":"match_barrel"}},"weapon")
	var gun:Dictionary=state.get_equipped("weapon");var before:Dictionary=gun.duplicate(true);var value:int=Catalog.item_value(gun)
	check(bank.apply_skin(state,gun.uid,finish.uid).begins_with("已装配") and Catalog.weapon_skin(gun).id=="dragon","AWM accepts owned dragon finish")
	var restored:Dictionary=gun.duplicate(true);restored.erase("weapon_skin")
	check(restored==before and Catalog.item_value(gun)==value and gun.weapon_skin.uid==finish.uid,"appearance changes no gun UID upgrades mods ammunition favorite or value")
	var copy:Dictionary=Catalog.weapon_skin(gun);copy.wear=0.5
	check(gun.weapon_skin.wear==finish.wear,"catalogue returns copied skin metadata")
	state.receive_and_equip({"id":"akm","uid":"item_901","qty":1},"secondary");var snapshot:Dictionary=state.serialize();var old:Dictionary=bank.serialize()
	check(bank.apply_skin(state,"item_901",finish.uid).contains("不兼容") and state.serialize()==snapshot and bank.serialize()==old,"dragon cannot apply to AK or change account state")
	check(Catalog.weapon_skin({"id":"akm","weapon_skin":finish}).is_empty() and Catalog.weapon_skin({"id":"awm","weapon_skin":{"id":"prism"}}).is_empty(),"model whitelist rejects cross-series forged snapshots")
	check(Catalog.weapon_skin({"id":"akm","weapon_skin":{"id":"vulcan"}}).id=="vulcan" and Catalog.weapon_skin({"id":"scar_h","weapon_skin":{"id":"prism"}}).id=="prism","old model/appearance whitelist remains valid")
	var stored:Dictionary=state._entry("awm",1,3);stored.ammo=3;stored.ammo_rarity=2;bank.warehouse.append(stored)
	check(bank.apply_skin(state,stored.uid,finish.uid).begins_with("已装配") and stored.weapon_skin==finish and stored.ammo==3,"warehouse AWM supports direct finish application without withdrawal")
	var encoded:Dictionary={"state":plain(state.serialize()),"economy":plain(bank.serialize())}
	var state_copy:SurvivalState=State.new();state_copy.deserialize(encoded.state);var bank_copy:ExpeditionState=Economy.new();bank_copy.deserialize(encoded.economy)
	check(plain(state_copy.get_equipped("weapon").weapon_skin)==plain(finish) and plain(bank_copy._find(state_copy,stored.uid).weapon_skin)==plain(finish),"carried and warehouse dragon snapshots survive JSON")
	check(bank.remove_skin(state,gun.uid).begins_with("已恢复") and not gun.has("weapon_skin") and bank.skin_inventory("awm_dragon").size()==1,"removing appearance preserves permanent skin instance")
func persistence():
	var state:SurvivalState=empty();var bank:ExpeditionState=funded();bank.skins.reset(98765)
	bank.draw_skins(state,"awm_dragon",10);bank.redeem_skin_code(state,"AW31-CYAN-DRAGON")
	var saved:Dictionary=bank.serialize();var carried:Dictionary=state.serialize();var copy:ExpeditionState=Economy.new();copy.deserialize(plain(saved))
	check(plain(copy.serialize())==plain(saved),"three-pool account JSON roundtrip is exact")
	for series in Skins.series_defs():check(copy.skins.roll(series,10)==bank.skins.roll(series,10),"all three streams resume with exact future UID variant wear "+series)
	bank.deserialize(saved);bank.draw_skins(state,"awm_dragon",10);bank.redeem_skin_code(state,"AW31-DRAGON-DRAGON")
	state.deserialize(carried);bank.deserialize(saved)
	check(plain(bank.serialize())==plain(saved) and plain(state.serialize())==plain(carried),"whole-state sandbox restore also undoes new-pool coins ammo pity codes and serials")
	var malformed:Dictionary=saved.duplicate(true);malformed.skins.instances.append(malformed.skins.instances[0].duplicate(true));malformed.skins.instances.append({"uid":"invalid","series":"awm_dragon","variant":"diamond"})
	copy.deserialize(malformed);check(copy.skin_inventory().size()==saved.skins.instances.size(),"new-series malformed variants and duplicate UIDs cannot duplicate inventory")
func probabilities():
	var skin=Skins.new();skin.reset(826531);var ammo:Array=[0,0,0,0,0,0];var variants:Dictionary={};var valid:bool=true;var max_gap:int=0;var hidden:int=0;var hits:int=0
	for index in range(100000):
		var reward:Dictionary=skin.roll("awm_dragon",1)[0];max_gap=maxi(max_gap,int(skin.pools.awm_dragon.since_skin))
		if reward.kind=="skin":
			hits+=1;hidden+=1 if reward.instance.hidden else 0;variants[reward.instance.variant]=int(variants.get(reward.instance.variant,0))+1
			valid=valid and reward.instance.id=="dragon" and reward.instance.series=="awm_dragon" and reward.instance.wear>=0.001 and reward.instance.wear<=0.999
		else:
			ammo[int(reward.item.rarity)]+=1;valid=valid and reward.item.id=="ammo_338" and reward.item.qty==30
	var natural:int=int(skin.pools.awm_dragon.natural_hits)
	check(natural>850 and natural<1150,"100000 AWM draws retain one-percent natural probability")
	check(max_gap==79 and int(skin.pools.awm_dragon.pity_hits)>0,"100000 AWM draws never exceed 79 misses")
	check(variants.size()==8 and absf(float(hidden)/hits-0.125)<0.035,"hidden dragon is one of eight equal conditional variants")
	check(valid,"sampled wear caliber quantity and series all valid")
	for tier in range(6):
		var expected:float=float(Skins.AMMO_WEIGHTS[tier])/100.0;var observed:float=float(ammo[tier])/(100000-hits)
		check(absf(expected-observed)<maxf(0.001,expected*0.12),"AWM six-color ammunition weight "+str(tier))
	check(skin.pools.akm_vulcan.total_pulls==0 and skin.pools.scar_prism.total_pulls==0,"large AWM sample leaves both old pools untouched")
	sampling={"pulls":100000,"natural_hits":natural,"pity_hits":int(skin.pools.awm_dragon.pity_hits),"skins":hits,"hidden":hidden,"maximum_miss_streak":max_gap,"ammo_counts":ammo,"variants":variants}
