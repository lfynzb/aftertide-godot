extends SceneTree
## Isolated UI-to-account sale audit. --record-baseline captures unrelated prices.
const BASELINE:String="res://tests/fixtures/sale40_unrelated_prices.json"
var game
var checks:int=0
var failures:Array=[]
var before_prices:Dictionary={}
var output_dir:String="/tmp/homeward-sale-ui40"
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("SALE_UI40 "+label)
func save_json(path:String,data:Dictionary):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(data,"  "));file.close()
func prices()->Dictionary:
	var state=SurvivalState.new();state.reset();state.set_progression_mode("extraction")
	var bank=ExpeditionState.new();bank.reset(state);bank.credits=900000000000
	var result:Dictionary={"offers":{},"loadouts":{},"ammo":{},"fees":{},"currency":{},"growth":state.skill_definitions(),"stations":bank.station_defs()}
	for key in bank.shop_offers():result.offers[key]=int(bank.shop_offers()[key].price)
	for key in bank.loadout_presets():result.loadouts[key]=int(bank.loadout_quote(state,key).credits)
	for tier in range(6):result.ammo[str(tier)]=int(bank.ammo_purchase_quote(state,[{"item_id":"ammo_9mm","rarity":tier,"qty":60}]).credits)
	for zone in RaidCatalog.maps():
		for tier in RaidCatalog.available_tiers(zone):result.fees[zone+"/"+tier]=RaidCatalog.entry_fee(zone,tier)
	for code in SkinCollection.currency_codes():result.currency[code]=int(SkinCollection.currency_codes()[code].credits)
	return result
func frame():
	game.hud.refresh(.25)
	for i in range(4):await process_frame
func node(name:String):return game.hud.modal.find_child(name,true,false)
func texts(part:String)->bool:
	return game.hud.modal.find_children("*","Label",true,false).any(func(label):return part in label.text)
func click(name:String)->bool:
	var control=node(name)
	if not control is BaseButton or control.disabled:return false
	control.pressed.emit();return true
func page(tab:String):game.open_base_panel(tab);await frame()
func item(id:String,qty:int=1,rarity:int=0)->Dictionary:return game.state._entry(id,qty,rarity)
func put_bag(entry:Dictionary):check(game.state.receive_entry(entry),"fixture fits bag "+str(entry.id))
func expected_sale(entry:Dictionary)->int:
	return int(preload("res://scripts/economy.gd").amount(GameCatalog.nominal_item_value(entry))/3)
func run():
	if "--record-baseline" in OS.get_cmdline_user_args():save_json("/tmp/homeward-sale-ui40-before.json",prices());print("SALE_UI40_PRICE_BASELINE /tmp/homeward-sale-ui40-before.json");quit();return
	DirAccess.make_dir_recursive_absolute(output_dir)
	if FileAccess.file_exists(BASELINE):
		before_prices=JSON.parse_string(FileAccess.get_file_as_string(BASELINE));var after_prices:Dictionary=prices();save_json(output_dir+"/current-prices.json",after_prices);check(JSON.parse_string(JSON.stringify(after_prices))==before_prices,"all purchase/loadout/ammo/entry/coin/growth/station prices unchanged")
	else:check(false,"pre-change price baseline exists")
	game=load("res://main.tscn").instantiate();game.save_directory_override=output_dir+"/isolated_"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(game.save_directory_override);root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"出售报价验收")=="","isolated actual career")
	var ui=game.hud.base_ui
	var collectibles:Array=GameCatalog.collectible_defs().keys();var collectible:String=str(collectibles[0])
	for id in GameCatalog.items():
		var data:Dictionary=GameCatalog.items()[id]
		for tier in range(6 if data.kind=="ammo" else 7):
			var probe:Dictionary={"id":id,"qty":7 if data.kind=="ammo" else 1,"rarity":tier}
			check(GameCatalog.item_value(probe)==expected_sale(probe) and game.expedition.sale_value(probe)==GameCatalog.item_value(probe),"shared value is previous sale /3 "+str(id)+"/"+str(tier))
	var gun:Dictionary=item("m4a1",1,2);gun.attachments={"optic":"red_dot","muzzle":"suppressor"};gun.ammo=17;gun.ammo_rarity=3
	game.expedition.warehouse.append(gun);game.expedition.revision+=1;await page("warehouse")
	game.hud.selected_uid=gun.uid;ui._refresh_warehouse_detail();await frame()
	var value:int=GameCatalog.item_value(gun);var balance:int=game.expedition.credits
	check(value==expected_sale(gun) and game.hud._money(value) in node("SellSingle_"+gun.uid).text,"modified loaded gun single-sale button matches backend")
	check(click("SellSingle_"+gun.uid),"warehouse actual single sale click");await frame();check(game.expedition.credits==balance+value and ui.warehouse_item(gun.uid).is_empty(),"warehouse single sale exact account delta")
	var a:Dictionary=item("ammo_9mm",7,0);var b:Dictionary=item("medkit",2,0)
	game.expedition.warehouse.append_array([a,b]);game.expedition.revision+=1;await page("warehouse")
	ui.checked={a.uid:true,b.uid:true};ui._update_warehouse_sale();value=GameCatalog.item_value(a)+GameCatalog.item_value(b);balance=game.expedition.credits
	check(game.hud._money(value) in ui.warehouse_sale_label.text,"warehouse multiselect quote sums per-stack values")
	ui.warehouse_sale_button.pressed.emit();await frame();check(game.expedition.credits==balance+value,"warehouse multiselect exact income")
	a=item("medkit",2,0);b=item(collectible,1,int(GameCatalog.collectible_defs()[collectible].rarity));put_bag(a);put_bag(b)
	ui.shop_page="sell";await page("shop");ui.checked={a.uid:true,b.uid:true};ui._update_trade_summary();value=GameCatalog.item_value(a)+GameCatalog.item_value(b);balance=game.expedition.credits
	check(game.hud._money(value) in ui.sale_summary.text,"shop sell quote uses reduced price")
	ui.sale_button.pressed.emit();await frame();check(game.expedition.credits==balance+value and game.state.get_item(a.uid).is_empty() and game.state.get_item(b.uid).is_empty(),"shop sale exact income and removal")
	a=item("ammo_9mm",7,1);put_bag(a);var protected:Dictionary=item(collectible,1,0);protected.favorite=true;put_bag(protected)
	game.raid_report={"success":true,"map":"dam","tier":"normal","entry_value_known":true,"entry_value":100,"carried_value":200,"entry_fee":25,"net_value":75}
	game.hud.close_panels();game.hud.toggle_panel("settlement");await frame()
	check(click("SettlementShowDetails"),"cargo receipt opens settlement inventory")
	await frame();game.hud.selected_uid=a.uid;game.hud._populate_inventory_detail();await frame()
	value=GameCatalog.item_value(a);balance=game.expedition.credits
	check(game.hud._money(value) in node("SellSingle_"+a.uid).text,"settlement single quote uses reduced price")
	check(click("SellSingle_"+a.uid),"settlement actual single sale");await frame();check(game.expedition.credits==balance+value,"settlement single income exact")
	a=item("medkit",2,0);put_bag(a);game.hud.rebuild_current_panel();await frame();ui.settlement_checked={a.uid:true,protected.uid:true};ui._update_settlement_sale();value=GameCatalog.item_value(a);balance=game.expedition.credits
	check(game.hud._money(value) in ui.settlement_sale_label.text,"settlement multi protects favourite in quote")
	ui.settlement_sale_button.pressed.emit();await frame();check(game.expedition.credits==balance+value and not game.state.get_item(protected.uid).is_empty(),"settlement multi exact income and favorite retained")
	check(node("SettlementNetProfit").text=="+"+game.hud._money(75) and not is_instance_valid(node("SettlementEntryFee")),"settlement retains recorded net profit after selling, with no separate entry fee")
	a=item("medkit",1,0);put_bag(a);game.hud.close_panels();game.hud.toggle_panel("inventory");await frame();game.hud.selected_uid=a.uid;game.hud._populate_inventory_detail();await frame()
	check(texts("售价 "+game.hud._money(GameCatalog.item_value(a))),"inventory detail reduced sale price")
	game.hud.inventory_grid.hovered_uid=a.uid;game.hud.inventory_grid._update_tooltip();check("售价 %d 金币"%GameCatalog.item_value(a) in game.hud.inventory_grid.tooltip_text,"grid tooltip reduced sale price")
	var total:int=0;var bag:int=0
	for entry in game.state.inventory:
		total+=GameCatalog.item_value(entry)
		if entry.uid not in game.state.equipped.values():bag+=GameCatalog.item_value(entry)
	check(game.state.carried_value()==total and game.hud._bag_value()==bag,"carried and unequipped-bag values share new sale basis")
	check(is_equal_approx(game.hud._value_per_cell(a),float(GameCatalog.item_value(a))/maxi(1,game.state.item_size(a).x*game.state.item_size(a).y)),"per-cell sorting basis reduced")
	game.hud.close_panels();await page("collection");ui.collection_filter="all";ui.collection_quality=-1;ui.collection_page=0;game.hud.rebuild_current_panel();await frame()
	var card=node("Collection_"+collectible)
	if is_instance_valid(card):check(card.find_children("*","Label",true,false).any(func(label):return label.text==game.hud._money(GameCatalog.item_value({"id":collectible,"rarity":int(GameCatalog.collectible_defs()[collectible].rarity),"qty":1}))),"collection card shows current sale value")
	else:
		var fixture=VBoxContainer.new();game.hud.modal_body.add_child(fixture);ui._collection_card(fixture,collectible)
		check(fixture.find_children("*","Label",true,false).any(func(label):return label.text==game.hud._money(GameCatalog.item_value({"id":collectible,"rarity":int(GameCatalog.collectible_defs()[collectible].rarity),"qty":1}))),"collection card directly uses current sale value")
	check(game.save_game(false),"save after real UI sales");balance=game.expedition.credits;check(game.load_game() and game.expedition.credits==balance,"sale income persists without extra denomination conversion")
	var report={"checks":checks,"failures":failures,"formal_saves_touched":false,"price_baseline":BASELINE,"save_directory":game.save_directory_override,"scope":"real main UI sale callbacks and balances; no production UI edits"};save_json(output_dir+"/sale-ui40-results.json",report)
	print("SALE_UI40 ",checks," checks / ",failures.size()," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures.size()>0 else 0)
