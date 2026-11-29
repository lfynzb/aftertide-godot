extends SceneTree
const C=preload("res://scripts/catalog.gd")
const E=preload("res://scripts/expedition.gd")
const S=preload("res://scripts/survival.gd")
const Money=preload("res://scripts/economy.gd")
const Skins=preload("res://scripts/skins.gd")
const BASELINE="res://tests/fixtures/economy40_pre_sale_cut.json"
var checks:int=0
var failures:Array[String]=[]

func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("SALE_PRICES40: "+label)

func empty()->SurvivalState:
	var state=S.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state

func bank()->ExpeditionState:
	var base=E.new();base.credits=900000000000
	for id in E.station_defs():base.stations[id]=true
	return base

func snapshot()->Dictionary:
	var result:Dictionary={"shop":{},"stations":{},"recipes":{},"presets":{},"enhancement":{},"gear_rerolls":{},"chip_rerolls":{},"ammo_purchase":{},"values":{},"skin_draw":Skins.DRAW_PRICE,"initial_balance":E.new().credits}
	for id in E.shop_offers():
		var offer:Dictionary=E.shop_offers()[id]
		result.shop[id]={"price":offer.price,"qty":offer.qty,"rarity":offer.rarity,"nominal_price":offer.nominal_price}
	for id in E.station_defs():result.stations[id]=E.station_defs()[id].cost.credits
	for id in E.base_recipes():result.recipes[id]=E.base_recipes()[id].cost.credits
	var base=bank();var state=empty()
	for id in E.loadout_presets():result.presets[id]=base.loadout_quote(state,id).credits
	for id in C.items():
		result.values[id]=[]
		for tier in range(7):result.values[id].append(C.item_value({"id":id,"qty":1,"rarity":tier,"upgrade":0}))
		if C.enhancement_eligible({"id":id}):
			result.enhancement[id]=[]
			for level in range(100):result.enhancement[id].append(E.enhancement_cost_at_level(id,level))
		if C.items()[id].kind=="ammo":
			result.ammo_purchase[id]=[]
			for tier in range(6):result.ammo_purchase[id].append(base.ammo_purchase_quote(state,[{"item_id":id,"rarity":tier,"qty":67}]).credits)
	for id in ["glock17","akm","scar_h","vest","hiking_pack"]:
		result.gear_rerolls[id]={}
		for level in [0,10,19,49,50,51,82,99,100]:
			var item:Dictionary=state._entry(id,1,0);item.upgrade=level;C.normalize_enhancement(item);base.warehouse=[item]
			var quote:Dictionary=base.gear_reroll_cost_preview(state,item.uid,[0,1])
			result.gear_rerolls[id][str(level)]={"credits":quote.credits,"base_cost":quote.base_cost,"maintenance":quote.maintenance,"lock_fee":quote.lock_fee}
	for tier in range(7):
		var item:Dictionary=state._entry("plugin_damage",1,tier);base.warehouse=[item]
		var quote:Dictionary=base.chip_reroll_cost_preview(state,item.uid,[0,1])
		result.chip_rerolls[str(tier)]={"credits":quote.credits,"base_cost":quote.base_cost,"maintenance":quote.maintenance,"lock_fee":quote.lock_fee}
	return result

func _initialize():call_deferred("run")

func run():
	if "--capture-baseline" in OS.get_cmdline_user_args():
		var file=FileAccess.open(BASELINE,FileAccess.WRITE);file.store_string(JSON.stringify(snapshot()));file.close()
		print("SALE40 pre-change purchase, workshop and valuation snapshot captured");quit(0);return
	var before:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	unchanged_costs(before);sale_matrix(before);purchases(before);sales();rounding();wallet_reset()
	var file=FileAccess.open("/tmp/sale-prices40-result.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"));file.close()
	print("SALE_PRICES40 ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

func unchanged_costs(before:Dictionary):
	var current:Dictionary=JSON.parse_string(JSON.stringify(snapshot()))
	for section in ["shop","stations","recipes","presets","enhancement","gear_rerolls","chip_rerolls","ammo_purchase","skin_draw","initial_balance"]:
		check(current[section]==before[section],"sale rebalance never changes captured purchase/workshop cost: "+section)
	for id in before.enhancement:
		for level in range(100):check(current.enhancement[id][level]==before.enhancement[id][level],"every final enhancement fee unchanged "+id+str(level))
	check(E.enhancement_cost_at_level("scar_h",19)==363336 and E.enhancement_cost_at_level("scar_h",82)==1240160,"final SCAR prices preserved")
	for id in before.shop:check(current.shop[id]==before.shop[id],"all shop offers unchanged "+id)

func sale_matrix(before:Dictionary):
	for id in before.values:
		for tier in range(7):
			var entry:Dictionary={"id":id,"qty":1,"rarity":tier,"upgrade":0}
			check(C.item_value(entry)==int(int(before.values[id][tier])/3),"every kind and rarity sale exactly one-third "+id+str(tier))
	for id in C.collectible_defs():
		var definition:Dictionary=C.collectible_defs()[id]
		check(int(definition.value)==C.item_value({"id":id,"qty":1,"rarity":definition.rarity}),"codex value matches exact sale including common loot "+id)
	var entry:Dictionary={"id":"scar_h","qty":1,"rarity":5,"upgrade":25}
	var no_skin:int=C.item_value(entry);entry.weapon_skin=Skins.preview_skin("scar_prism","diamond",.123)
	check(C.item_value(entry)==no_skin,"skin does not add a hidden sale premium")

func purchases(before:Dictionary):
	for id in E.shop_offers():
		var offer:Dictionary=E.shop_offers()[id]
		if not E._shop_allowed(str(offer.item_id)):continue
		var state=empty();var base=bank();var coins:int=base.credits
		check(base.buy_item(state,id).begins_with("购买完成") and coins-base.credits==int(before.shop[id].price),"actual warehouse purchase retains original fee "+id)
		var definition:Dictionary=C.items()[offer.item_id]
		if int(offer.qty)==1 and definition.get("slot","") in state.equipped:
			coins=base.credits;var result:Dictionary=base.buy_for_slot(state,id,str(definition.slot))
			check(result.ok and coins-base.credits==int(before.shop[id].price),"actual direct equip purchase retains original fee "+id)
	for id in before.recipes:
		var state=empty();var base=bank();var coins:int=base.credits
		check(base.craft_base(state,id).begins_with("制作完成") and coins-base.credits==int(before.recipes[id]),"legacy workbench purchase price unchanged "+id)
	for id in before.ammo_purchase:
		for tier in range(6):
			var state=empty();var base=bank();var coins:int=base.credits
			var result:Dictionary=base.buy_needed_ammo(state,[{"item_id":id,"rarity":tier,"qty":67}])
			check(result.ok and coins-base.credits==int(before.ammo_purchase[id][tier]),"custom ammo count purchase price unchanged "+id+str(tier))
	for id in before.presets:
		var state=empty();var base=bank();var coins:int=base.credits
		var quote:Dictionary=base.loadout_quote(state,id);var result:Dictionary=base.buy_loadout(state,id)
		check(result.ok and coins-base.credits==int(before.presets[id]),"preset purchase retains original fee "+id)
		check(result.resale_value==state.carried_value() and result.resale_value==quote.resale_value,"preset resale preview equals actual whole loadout valuation "+id)

func sales():
	var samples:Dictionary={}
	for id in C.items():
		var kind:String=C.items()[id].kind
		if not samples.has(kind):samples[kind]=id
	for kind in samples:
		for warehouse in [false,true]:
			var state=empty();var base=bank();var item:Dictionary=state._entry(str(samples[kind]),1,5)
			if warehouse:base.warehouse.append(item)
			else:check(state.insert_entry(item),"carry sale fixture inserts "+kind)
			var expected:int=int(Money.amount(C.nominal_item_value(item))/3)
			check(base.sale_value(item)==expected and base.loot_value(item)==expected,"sale and raid estimates agree "+kind)
			if not warehouse:check(state.carried_value()==expected,"carried valuation equals new sale "+kind)
			var coins:int=base.credits;var uid:String=item.uid
			check(base.sell_items(state,[uid,uid]).begins_with("已出售") and base.credits-coins==expected and base._find(state,uid).is_empty(),"real sale exactly once at one-third "+kind+str(warehouse))
	# Rounding to zero does not disable sale, in either storage location.
	for warehouse in [false,true]:
		var state=empty();var base=bank();var item:Dictionary=state._entry("ammo_9mm",1,0)
		if warehouse:base.warehouse.append(item)
		else:state.insert_entry(item)
		check(C.item_value(item)==0,"single white round now has zero sale value")
		var coins:int=base.credits
		check(base.sell_items(state,[item.uid]).contains("获得 0 金币") and base.credits==coins and base._find(state,item.uid).is_empty(),"zero price still sells "+str(warehouse))
	var state=empty();var base=bank();var gun:Dictionary=state._entry("scar_h",1,4)
	state.receive_and_equip(gun,"weapon");var favorite:Dictionary=state._entry("plugin_damage",1,5);favorite.favorite=true;base.warehouse.append(favorite)
	var coins:int=base.credits
	check(base.sell_items(state,[gun.uid,favorite.uid]).begins_with("没有可出售") and base.credits==coins and not state.get_item(gun.uid).is_empty() and not base._find(state,favorite.uid).is_empty(),"equipped and favorite restrictions unchanged")
	state.unequip("weapon");favorite.favorite=false
	var expected:int=C.item_value(state.get_item(gun.uid))+C.item_value(favorite)
	check(base.sell_items(state,[gun.uid,favorite.uid]).begins_with("已出售") and base.credits-coins==expected,"mixed carried and warehouse selection credits sum of shown prices")
	# Extraction keeps physical items and collection records; it does not pay early.
	state=empty();base=bank();var collectible:Dictionary=state._entry("stellar_heart",1,5);collectible.raid_found=17;state.insert_entry(collectible)
	coins=base.credits;var settlement:Dictionary=base.settle_raid(true,17,"normal",state.inventory)
	check(base.credits==coins and settlement.collections.has("stellar_heart"),"extraction still leaves item available for later sale")
	expected=C.item_value(state.get_item(collectible.uid));base.sell_items(state,[collectible.uid])
	check(base.credits-coins==expected and expected==666666,"extracted stellar heart sells for one-third")

func rounding():
	var state=empty();var base=bank();var item:Dictionary=state._entry("glock17",1,1)
	item.workshop_body_cap_nominal=10
	item.attachments={"optic":"red_dot"};item.attachment_rarities={"optic":0}
	var chip:Dictionary=state._entry("plugin_damage",1,0);item.plugins=[chip.id];item.plugin_instances=[chip]
	item.ammo=1;item.ammo_rarity=0
	var uncut:int=Money.amount(C.nominal_item_value(item));var expected:int=int(uncut/3)
	var separate:int=int(Money.amount(C.nominal_body_value(item))/3)+C.item_value({"id":"red_dot","qty":1,"rarity":0})+C.item_value(chip)+C.item_value({"id":"ammo_9mm","qty":1,"rarity":0})
	check(expected>separate and C.item_value(item)==expected,"round once after body attachment chip and ammo sum")
	base.warehouse.append(item);var coins:int=base.credits;base.sell_items(state,[item.uid])
	check(base.credits-coins==expected,"actual bundled sale uses single rounding")
	check(C.item_value({"id":"legacy_manifest","qty":1,"legacy_value":100})==33,"legacy material voucher obeys same sale ratio")

func wallet_reset():
	check(E.new().credits==30000 and E.new().serialize().wallet_reset_version==E.WALLET_RESET_VERSION,"new journeys retain starter funds and current marker")
	for slot in range(1,4):
		var state=empty();var old=bank();old.credits=987654321*slot
		old.warehouse=[state._entry("scar_h",1,5),state._entry("stellar_heart",1,5)]
		old.pending_coins=1234;old.history=[{"raid_id":"old"+str(slot),"carried_value":55555,"entry_value":33333,"net_value":22222}]
		old.redeem_skin_code(state,"AK30-BLUE-VULCAN")
		# Normalize ordinary historical fields once so this comparison isolates wallet
		# reset behavior from the loader's existing UID/history/warehouse repair rules.
		var normalized=E.new();normalized.deserialize(old.serialize())
		var legacy:Dictionary=normalized.serialize();legacy.erase("wallet_reset_version")
		var original:String=JSON.stringify(legacy);var restored=E.new();restored.deserialize(legacy)
		check(restored.credits==0 and JSON.stringify(legacy)==original,"legacy slot wallet resets in memory without mutating old source "+str(slot))
		var after:Dictionary=restored.serialize();var expected:Dictionary=legacy.duplicate(true);expected.credits=0;expected.wallet_reset_version=E.WALLET_RESET_VERSION
		check(after==expected,"only wallet and its one-time marker change in legacy slot "+str(slot))
		check(restored.skins.used_codes.has("AK30-BLUE-VULCAN") and not restored.redeem_skin_code(state,"AK30-BLUE-VULCAN").ok,"used skin code remains consumed across reset")
		var code:Dictionary=restored.redeem_skin_code(state,"COIN32-MILLION")
		check(code.ok and restored.credits==1000000,"unused currency code available after reset")
		var reloaded=E.new();reloaded.deserialize(JSON.parse_string(JSON.stringify(restored.serialize())))
		check(reloaded.credits==1000000 and not reloaded.redeem_skin_code(state,"COIN32-MILLION").ok,"post-update save preserves earned funds and code usage "+str(slot))
		var sale:int=reloaded.sale_value(reloaded.warehouse[1]);reloaded.sell_items(state,[reloaded.warehouse[1].uid])
		var final=E.new();final.deserialize(reloaded.serialize())
		check(final.credits==1000000+sale,"ordinary sale proceeds survive next save "+str(slot))
