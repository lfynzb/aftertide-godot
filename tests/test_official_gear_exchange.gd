extends SceneTree

const Supplies = preload("res://scripts/deployment_supplies.gd")

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(passed: bool, detail: String) -> void:
	checks+=1
	if not passed:
		failures+=1
		push_error(detail)

func empty_inventory() -> void:
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.expedition.warehouse.clear()
	game.drops.clear()

func entry(id: String, qty: int=1, tier: int=0) -> Dictionary:
	return game.state._entry(id,qty,tier)

func wear(slot: String, item: Dictionary) -> void:
	item.grid_x=-1;item.grid_y=-1
	game.state.equipped[slot]=item.uid
	game.state.inventory.append(item)

func all_ids() -> Array:
	var result: Array=[]
	for item: Dictionary in game.state.inventory:result.append(item.uid)
	for item: Dictionary in game.expedition.warehouse:result.append(item.uid)
	for drop: Dictionary in game.drops:result.append(drop.saved_item.uid)
	result.sort()
	return result

func make_full_pack() -> Dictionary:
	empty_inventory()
	wear("backpack",entry("cargo_pack"))
	game.state.auto_organize=false
	var spare:=entry("light_pack")
	spare.grid_x=0;spare.grid_y=0
	game.state.inventory.append(spare)
	for i in 100:
		var item:=entry("bandage")
		item.grid_x=i%13+3;item.grid_y=i/13
		game.state.inventory.append(item)
	return spare

func run() -> void:
	var dir:="/tmp/formal-first-release-gear-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=dir
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false)
	game.start_profile(1,false,"整备测试")
	game.tutorial.set_process(false)
	game.hud.close_panels()
	for battlefield: bool in [false,true]:
		var bag:=make_full_pack()
		game.in_raid=battlefield
		var before:=all_ids()
		game.use_inventory_item(bag.uid)
		check(game.state.get_equipped("backpack").uid==bag.uid,"new pack equipped")
		check(all_ids()==before,"every physical UID remains in exactly one location")
		check(game.state.overflow_items().is_empty(),"no invisible carried overflow")
		check(not game.drops.is_empty() if battlefield else not game.expedition.warehouse.is_empty(),"overflow routed to ground or warehouse")
		check(game.expedition.warehouse.is_empty() if battlefield else game.drops.is_empty(),"overflow goes only to the correct destination")
	game.in_raid=false
	empty_inventory()
	var gun:=entry("glock17")
	wear("weapon",gun)
	var locked:=entry("ammo_9mm",12,6)
	locked.favorite=true
	game.expedition.warehouse=[entry("ammo_9mm",13,2),entry("ammo_9mm",5,6),locked]
	game.expedition.credits=100000
	var quote:=Supplies.quote(game.state,game.expedition,"weapon",gun.uid,25)
	check(quote.ok and quote.from_stock==18 and quote.purchase==7,"mixed stock and deficit")
	var result:=Supplies.supply(game.state,game.expedition,"weapon",gun.uid,25)
	check(result.ok and game.expedition.credits==100000-quote.credits,"only missing seven rounds charged")
	check(game.expedition.warehouse.size()==1 and game.expedition.warehouse[0].uid==locked.uid and locked.qty==12,"locked stock untouched")
	check(int(gun.ammo_rarity)==6 and int(gun.ammo)==5 and game.state.count_ammo("ammo_9mm",2)==20,"magazine uses rainbow first with lower-grade reserve")
	gun.ammo=0
	game.state.reload_weapon(gun.uid)
	check(int(gun.ammo_rarity)==2 and int(gun.ammo)>0,"next best available ammunition is selected")
	check(not Supplies.quote(game.state,game.expedition,"weapon","stale-id",12).ok,"stale slot rejected")
	check(game.expedition.loadout_presets().gold_5.armor.has("cargo_pack"),"heavy preset includes heavy pack")
	game.open_base_panel("deploy")
	await process_frame
	game.hud.base_ui._open_presets()
	await process_frame
	var choice:Button=game.hud.modal.find_child("Preset_gold_5",true,false)
	check(is_instance_valid(choice),"visual kit card exists")
	if is_instance_valid(choice):choice.pressed.emit()
	await process_frame
	check(game.hud.modal.find_child("ConfirmLoadoutPurchase",true,false)!=null,"kit purchase requires confirmation")
	check(game.expedition.credits==100000-quote.credits,"opening kit confirmation does not charge")
	print("OFFICIAL_GEAR_EXCHANGE ",checks," checks / ",failures," failures")
	game.queue_free()
	await process_frame
	quit(1 if failures>0 else 0)
