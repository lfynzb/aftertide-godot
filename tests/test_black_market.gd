extends SceneTree

const Barter := preload("res://scripts/harbor_barter.gd")
const Chapters := preload("res://scripts/forge_chapters.gd")
const COMMON_REDS := ["stellar_heart", "stellar_tear"]
const DISTRICT_RED_ROUNDS := {"dam":120, "lab":300, "harbor":360, "hell":240, "heaven":72}
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(what)

func put(id: String, qty := 1, quality := -1) -> Dictionary:
	var tier: int = int(game.state.catalog[id].rarity) if quality < 0 else quality
	var item: Dictionary = game.state._entry(id,qty,tier)
	game.expedition.warehouse.append(item)
	return item

func stock(id: String) -> int:
	var result := 0
	for item: Dictionary in game.expedition.warehouse:
		if item.id == id and int(item.rarity)==6:
			result += int(item.qty)
	return result

func ui_ready() -> void:
	for i in range(3):
		game.hud.refresh(.1)
		await process_frame

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-barter-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	verify(game.start_profile(1,false,"码头黑市验收").is_empty(),"real profile")
	var bank=game.expedition
	var catalog: Dictionary=game.state.catalog
	for id: String in Barter.COMMON_TREASURES:
		var item:=put(id)
		verify(Barter.batches_for("ammo_556",item,catalog)==(3 if item.rarity==6 else 1),"accept common "+id)
	for ammo_id: String in Barter.CALIBERS:
		var red_offers: Array[String] = []
		for id: String in catalog:
			if Barter.batches_for(ammo_id,{"id":id,"rarity":5},catalog)>0:
				red_offers.append(id)
		red_offers.sort()
		verify(red_offers==COMMON_REDS,"only actual red heart and tear buy "+ammo_id)
	for id: String in ["red_salvage_quantum_computer","red_ruby_seal","rainbow_riemann"]:
		var rejected:=put(id,1,5)
		var previous_qty:=stock("ammo_556")
		verify(not game.exchange_black_market("ammo_556",rejected.uid).is_empty() and not bank._warehouse_entry(rejected.uid).is_empty() and stock("ammo_556")==previous_qty,"rejected red never debited: "+id)
	for ammo_id: String in Barter.CALIBERS:
		var price:=put("rainbow_riemann")
		var before:=stock(ammo_id)
		verify(game.exchange_black_market(ammo_id,price.uid).is_empty(),"exchange caliber "+ammo_id)
		verify(stock(ammo_id)-before==3*int(Barter.CALIBERS[ammo_id]),"delivered correct rainbow quantity "+ammo_id)
		verify(not game.exchange_black_market(ammo_id,price.uid).is_empty(),"cannot repeat spent UID")
	var unique: Dictionary={}
	for item: Dictionary in bank.warehouse:
		verify(not unique.has(item.uid),"unique output stack")
		unique[item.uid]=true
		if item.id in Barter.CALIBERS:
			verify(int(item.qty)<=int(catalog[item.id].stack_max),"physical stack limit")
	verify(Barter.batches_for("forge_dam_ammo",{"id":"dam_badge","rarity":6},catalog)==0,"ordinary district finds cannot replace listed collectibles")
	var seal:=put("dam_tidal_seal",1,5)
	var prism:=put("dam_tidal_prism")
	var heart:=put("stellar_heart")
	for id: String in ["forge_lab_ammo","ammo_9mm","unknown","forge_dam_gun"]:
		verify(not game.exchange_black_market(id,seal.uid).is_empty(),"district item rejects wrong product "+id)
	verify(not game.exchange_black_market("forge_dam_ammo",heart.uid).is_empty(),"common treasure cannot buy district ammunition")
	seal.favorite=true
	prism.bound=true
	verify(Barter.payments(bank,"forge_dam_ammo",catalog).is_empty(),"protected treasures excluded from selector")
	verify(not game.exchange_black_market("forge_dam_ammo",seal.uid).is_empty() and not game.exchange_black_market("forge_dam_ammo",prism.uid).is_empty(),"protected items survive stale selection")
	seal.favorite=false
	prism.bound=false
	var extra_seals:=put("dam_tidal_seal",2,5)
	var protected:=put("dam_tidal_seal",2,5)
	protected.favorite=true
	var radiant_seal:=put("dam_tidal_seal",1,6)
	game.open_base_panel("shop")
	await ui_ready()
	var market_entry: Button
	for button: Button in game.hud.modal.find_children("*","Button",true,false):
		if button.text=="黑市" and button.is_visible_in_tree():
			market_entry=button
			break
	verify(is_instance_valid(market_entry),"shop has a real black market button")
	if market_entry:market_entry.pressed.emit()
	await ui_ready()
	verify(game.hud.base_ui.tab=="black_market","shop button routes into black market")
	var select:OptionButton=game.hud.modal.find_child("MarketPayment",true,false)
	var exchange:Button=game.hud.modal.find_child("BlackMarketExchange",true,false)
	verify(select!=null and select.item_count==3 and exchange!=null and not exchange.disabled,"one option per material and actual quality")
	var labels: Array[Node] = game.hud.modal.find_children("*","Label",true,false)
	verify(labels.any(func(label):return label.text.contains("红藏 1 件换 120 发") and label.text.contains("彩藏 1 件换 720 发")),"district counter advertises the same amounts it delivers")
	verify(select.get_item_text(0).contains("可用 3 件") and select.get_item_text(0).contains("红藏") and select.get_item_text(0).contains("120 发"),"unlocked red offers show grouped stock and reduced price")
	verify(select.get_item_text(2).contains("彩藏") and select.get_item_text(2).contains("720 发"),"different actual rarity of the same material is identifiable")
	seal.favorite=true
	if exchange:exchange.pressed.emit()
	await ui_ready()
	verify(stock("forge_dam_ammo")==120,"red payment yields 120 dam rounds from chapter zero")
	verify(int(bank._warehouse_entry(extra_seals.uid).qty)==1 and int(bank._warehouse_entry(protected.uid).qty)==2 and bank._warehouse_entry(seal.uid).favorite,"one unlocked unit consumed even when representative became locked")
	select=game.hud.modal.find_child("MarketPayment",true,false)
	verify(select.get_item_metadata(select.selected)=="dam_tidal_seal:5" and select.get_item_text(select.selected).contains("可用 1 件"),"selected material survives refresh with remaining stock")
	extra_seals.bound=true
	game.hud.modal.find_child("BlackMarketExchange",true,false).pressed.emit()
	await ui_ready()
	select=game.hud.modal.find_child("MarketPayment",true,false)
	verify(select.selected==-1 and game.hud.modal.find_child("BlackMarketExchange",true,false).disabled and not bank._warehouse_entry(radiant_seal.uid).is_empty() and stock("forge_dam_ammo")==120,"stale selection cannot consume a protected unit or silently switch tier")
	verify(game.exchange_black_market("forge_dam_ammo",prism.uid).is_empty() and stock("forge_dam_ammo")==840,"rainbow district trade yields twelve batches")
	game.hud.base_ui.black_market.choose_family(game.hud.base_ui,true)
	await ui_ready()
	select=game.hud.modal.find_child("MarketPayment",true,false)
	var visible_reds: Array[String] = []
	for i in select.item_count:
		var key: String = select.get_item_metadata(i)
		if key.ends_with(":5"):
			visible_reds.append(key.get_slice(":",0))
	visible_reds.sort()
	verify(visible_reds==COMMON_REDS,"common dropdown displays exactly two eligible reds when formerly accepted items are in stock")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg(OS.get_temp_dir().path_join("aftertide-black-market.jpg"),.92)
	var market_quantity:=stock("ammo_556")
	var blocked_path: String = game.save_io._paths(game.save_path).next
	DirAccess.make_dir_recursive_absolute(blocked_path)
	verify(not game.exchange_black_market("ammo_556",heart.uid).is_empty(),"simulate save failure")
	verify(not bank._warehouse_entry(heart.uid).is_empty() and stock("ammo_556")==market_quantity,"rollback original payment and new stacks")
	DirAccess.remove_absolute(blocked_path)
	verify(game.exchange_black_market("ammo_556",heart.uid).is_empty(),"retry saved exchange")
	verify(game.load_game() and stock("ammo_556")==market_quantity+180 and bank._warehouse_entry(heart.uid).is_empty(),"exchange survives reopening profile exactly once")
	var legacy_blank:=put("forge_dam_blank",6,6)
	legacy_blank.favorite=true
	verify(game.save_game(false) and game.load_game() and stock("forge_dam_blank")==6,"old warehouse materials survive release migration")
	verify(not game.has_method("forge_workshop_view") and not game.has_method("rebuild_forge_item") and not game.has_method("craft_forge_rounds"),"retired manufacturing cannot spend credits or materials")
	var formal_before:=stock("forge_dam_legs")
	game.test_lab.authenticated=true
	game.test_lab.start()
	verify(game.test_sandbox_active(),"isolated test server")
	verify(bank.credits==200000000,"sandbox initial funds")
	var common_offers:=Barter.payments(bank,"ammo_556",catalog)
	verify(common_offers.size()==5,"two red and three rainbow material options in test inventory")
	for id:String in Barter.COMMON_TREASURES:
		var matching:=common_offers.filter(func(row):return row.id==id)
		verify(matching.size()==1 and matching[0].available==4,"four saleable copies in one option for "+id)
		var before:=stock("ammo_556")
		verify(game.exchange_black_market("ammo_556",matching[0].uid).is_empty() and stock("ammo_556")-before==int(matching[0].qty),"sandbox source buys correct caliber "+id)
	for zone:String in Chapters.ZONES:
		var product:=Chapters.item_id(zone,"ammo")
		var offers:=Barter.payments(bank,product,catalog)
		for number:int in [2,12]:
			var matching:=offers.filter(func(row):return row.batches==number)
			var before:=stock(product)
			var expected: int = DISTRICT_RED_ROUNDS[zone] if number==2 else 12*int(Chapters.REGIONS[zone].batch)
			verify(not matching.is_empty() and matching[0].available>=2 and matching[0].qty==expected and game.exchange_black_market(product,matching[0].uid).is_empty() and stock(product)-before==expected,"quoted and delivered "+str(expected)+" rounds in "+zone)
		verify(stock(Chapters.item_id(zone,"blank"))==0,"no retired blanks in fresh test inventory")
		verify(game.forge_map_view(zone).available==1,"test quests start at one "+zone)
	game.test_lab.finish()
	verify(stock("forge_dam_legs")==formal_before and bank.forge_completed("lab")==0,"sandbox inventory isolated")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--previous="):
			check_previous(arg.trim_prefix("--previous="))
	for node in game.audio.voices+game.audio.music_players:
		node.stop()
		node.stream=null
	print("Black market · %d checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)

func check_previous(source:String) -> void:
	var digest:=FileAccess.get_sha256(source)
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(source))
	var folder:=OS.get_temp_dir().path_join("aftertide-barter-previous-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game.save_directory_override=folder
	game.session_started=false
	var previous:=folder.path_join("previous")
	DirAccess.make_dir_recursive_absolute(previous)
	game.profiles.previous_directories_override=PackedStringArray([previous])
	var staged:String=game.profiles.previous_path(1,previous)
	var slot_path:String=game.profiles.path(1)
	verify(DirAccess.copy_absolute(source,staged)==OK,"stage a copy of actual "+str(old.game_version)+" source")
	verify(not FileAccess.file_exists(slot_path) and game.profiles.slots()[0].valid and FileAccess.get_sha256(slot_path)==digest,"empty slot imports the original bytes from the previous release directory")
	verify(game.start_profile(1,true).is_empty(),"open prior-version formal journey")
	verify(game.expedition.credits==int(old.expedition.credits) and game.expedition.warehouse.size()==old.expedition.warehouse.size(),"prior gear quantity and credits preserved")
	var formal:Dictionary=game.expedition.serialize()
	game.test_lab.authenticated=true
	game.test_lab.start()
	verify(game.test_sandbox_active() and Barter.payments(game.expedition,"ammo_556",game.state.catalog).size()==5,"existing journey opens with grouped temporary market materials")
	game.test_lab.finish()
	verify(game.expedition.credits==formal.credits and game.expedition.forge_progress==formal.forge.progress and game.expedition.warehouse==formal.warehouse,"original journey restored with its prior crafting progress")
	verify(game.save_game(false) and game.load_game(),"updated formal copy reopens")
	var updated:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(slot_path))
	verify(updated.game_version==ProjectSettings.get_setting("application/config/version") and not game.profiles.migrate_legacy(1).copied,"updated slot keeps the new release marker and cannot be overwritten by another import")
	verify(FileAccess.get_sha256(source)==digest and FileAccess.get_sha256(staged)==digest,"previous formal saves remain byte-identical")
