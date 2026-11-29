extends SceneTree

const Supply=preload("res://scripts/deployment_supplies.gd")
var game
var checks:=0
var failures:Array[String]=[]

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures.append(label)
		push_error(label)

func frames()->void:
	for i in 5:
		game.hud.refresh(.2)
		await process_frame

func select_grade(picker:OptionButton,grade:int)->void:
	for index in picker.item_count:
		if int(picker.get_item_metadata(index))==grade:
			picker.select(index)
			picker.item_selected.emit(index)
			return
	check(false,"missing picker grade %d"%grade)

func verify_prices()->void:
	var offers:=ExpeditionState.shop_offers()
	for grade in range(6):
		var last_price:int=0
		for caliber:String in ["ammo_9mm","ammo_762","ammo_762n","ammo_338","ammo_50bmg"]:
			var id:=ExpeditionState.ammo_offer_id(caliber,grade)
			var offer:Dictionary=offers[id]
			check(int(offer.price)>last_price,caliber+" caliber premium q"+str(grade))
			last_price=offer.price
			check(offer.item_id==caliber and int(offer.rarity)==grade,id+" delivers exact SKU")
			check(ExpeditionState.ammo_supply_price(offer,30)==int(offer.price),id+" full pack parity")
			check(ExpeditionState.ammo_supply_price(offer,10)==ceili(float(offer.price)/3.0),id+" partial pack parity")
		check(not offers.has(ExpeditionState.ammo_offer_id("ammo_50bmg",6)),"rainbow unavailable in shop")

func run()->void:
	verify_prices()
	var directory:=OS.get_temp_dir().path_join("aftertide-ammo023-"+str(OS.get_process_id()))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):directory=arg.trim_prefix("--profile=")
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	await frames()
	check(game.start_profile(1,false,"补给品质验收").is_empty(),"isolated profile")
	game.hud.close_panels()
	var state:SurvivalState=game.state
	var bank:ExpeditionState=game.expedition
	bank.credits=10000000
	bank.warehouse.clear()
	state.receive_and_equip({"id":"barrett_m82","qty":1,"rarity":0},"weapon")
	state.receive_and_equip({"id":"cargo_pack","qty":1,"rarity":0},"backpack")
	var gun:=state.get_equipped("weapon")
	game.open_base_panel("shop")
	await frames()
	var ui=game.hud.base_ui
	ui._set_shop_filter("ammo")
	var ids:Array=ui._filtered_offer_ids()
	var calibers:Array=[]
	for id:String in state.catalog:
		if state.catalog[id].kind=="ammo":calibers.append(id)
	check(ids.size()==calibers.size() and ids.all(func(id):return id in calibers),"one card per caliber")
	ui._set_shop_page(floori(float(ids.find("ammo_50bmg"))/ui.SHOP_PAGE_SIZE))
	ui.shelf_buttons.ammo_50bmg.pressed.emit()
	var market:OptionButton=game.hud.modal.find_child("ShopAmmoQuality",true,false)
	check(market.is_visible_in_tree() and market.item_count==6,"shop shows six buyable grades")
	select_grade(market,5)
	check(ui.order_preview.entry.rarity==5 and ui.shelf_buttons.ammo_50bmg.entry.rarity==5,"selection updates shelf and preview")
	var price:int=ExpeditionState.shop_offers().ammo_50bmg_r5.price
	var credits:=bank.credits
	ui.purchase_buttons.ammo_50bmg.pressed.emit()
	await frames()
	check(bank.credits==credits-price and bank.warehouse.size()==1 and bank.warehouse[0].id=="ammo_50bmg" and bank.warehouse[0].rarity==5 and bank.warehouse[0].qty==30,"real red shop checkout")
	var white:=state._entry("ammo_50bmg",10,0)
	var favorite:=state._entry("ammo_50bmg",20,0)
	favorite.favorite=true
	bank.warehouse.append_array([white,favorite])
	bank.warehouse.append(state._entry("ammo_50bmg",6,6))
	gun.ammo=0
	gun.ammo_rarity=0
	check(state.add_item("ammo_50bmg",5,6),"prepare carried prismatic rounds")
	var quote:=Supply.quote(state,bank,"weapon",gun.uid,40,0)
	check(quote.ok and quote.from_stock==10 and quote.purchase==30 and quote.grade==0 and quote.credits==ExpeditionState.shop_offers().ammo_50bmg.price,"only matching stock and full pack parity")
	game.open_base_panel("deploy")
	await frames()
	ui.show_ammo_for("weapon")
	await frames()
	var field:OptionButton=game.hud.modal.find_child("SupplyAmmoQuality_weapon",true,false)
	check(field.is_visible_in_tree() and field.item_count==8,"preparation has automatic and all seven grades")
	select_grade(field,0)
	var quantity:SpinBox=game.hud.modal.find_child("BuyAmmoQuantity_weapon",true,false)
	quantity.value=40
	game.hud.modal.find_child("BuyAmmo_weapon",true,false).pressed.emit()
	await frames()
	check(bank.credits==credits-price-int(quote.credits),"real preparation checkout matches quote")
	check(state.count_ammo("ammo_50bmg",0)==40 and gun.ammo==5 and gun.ammo_rarity==6 and int(gun.preferred_ammo_rarity)==-1,"requested white while auto-loading carried highest")
	check(bank.warehouse.size()==3 and int(favorite.qty)==20,"does not consume other grades or locked stock")
	field=game.hud.modal.find_child("SupplyAmmoQuality_weapon",true,false)
	check(field.get_item_metadata(field.selected)==0,"choice survives refresh")
	select_grade(field,6)
	quantity=game.hud.modal.find_child("BuyAmmoQuantity_weapon",true,false)
	quantity.value=7
	var confirm:Button=game.hud.modal.find_child("BuyAmmo_weapon",true,false)
	check(confirm.disabled,"prismatic shortage disables confirmation")
	var before:Dictionary=bank.serialize().duplicate(true)
	check(not Supply.supply(state,bank,"weapon",gun.uid,7,6).ok and bank.serialize()==before,"prismatic shortage is atomic")
	quantity.value=6
	check(not confirm.disabled,"exact rainbow stock can be taken")
	var wallet_before:=bank.credits
	confirm.pressed.emit()
	await frames()
	check(bank.credits==wallet_before and int(gun.ammo)+state.count_ammo("ammo_50bmg",6)==11,"prismatic stock is free and conserved")
	gun.ammo=0
	state.reload_weapon(gun.uid)
	check(int(gun.ammo_rarity)==6,"combat reload takes highest grade after a lower purchase")
	var auto:=Supply.quote(state,bank,"weapon",gun.uid,30)
	check(auto.ok and auto.grade==5 and auto.from_stock==30 and auto.credits==0,"automatic mode takes best remaining warehouse grade")
	check(not Supply.quote(state,bank,"weapon",gun.uid,1,7).ok,"invalid grade rejected")
	print("AMMO_MARKET_023 "+JSON.stringify({"checks":checks,"errors":failures}))
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
