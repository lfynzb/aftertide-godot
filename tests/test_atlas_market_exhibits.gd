extends SceneTree
## Check the visible order slip, independent quantities and the collection exhibit via the lobby.

var game
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for tick in range(4):
		game.hud.refresh(.06)
		await process_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = "/tmp/homeward-atlas-order-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.start_profile(1, false, "图册校样")
	game.expedition.credits = 1000000
	game.open_base_panel("shop")
	await settle()
	var ui: BaseUI = game.hud.base_ui
	var ids: Array = ui.shelf_buttons.keys()
	check(ids.size() > 1, "multiple real products on shelf")
	var first: String = ids[0]
	var second: String = ids[1]
	var quantity: SpinBox = game.hud.modal.find_child("PurchaseCount_"+first, true, false)
	quantity.value = 3
	ui.shelf_buttons[second].pressed.emit()
	check(ui.active_offer == second and ui.order_preview.entry.id == ui._offers()[second].item_id, "selected product fills the order slip")
	check(not quantity.is_visible_in_tree() and ui.purchase_buttons[second].is_visible_in_tree(), "one checkout is visible")
	ui.shelf_buttons[first].pressed.emit()
	check(quantity.value == 3 and quantity.is_visible_in_tree(), "switching shelves preserves product quantity")
	var offer: Dictionary = ui._offers()[first]
	var before_balance: int = game.expedition.credits
	var before_stock: int = warehouse_quantity(offer.item_id)
	ui.purchase_buttons[first].pressed.emit()
	await settle()
	check(before_balance-game.expedition.credits == int(offer.price)*3, "purchase uses selected article and quantity")
	check(warehouse_quantity(offer.item_id)-before_stock == int(offer.qty)*3, "warehouse receives exactly the purchased amount")
	ui._set_shop_filter("supply")
	check(not ui.shelf_buttons.is_empty() and ui.shelf_buttons.has(ui.active_offer), "filter refresh selects a visible supply")
	check(not ui.order_description.text.is_empty(), "paper order includes current effect or description")
	game.open_base_panel("collection")
	ui.collection_filter="global"
	ui.collection_quality=5
	game.hud.rebuild_current_panel()
	await settle()
	ui._show_exhibit("stellar_tear")
	check(ui.exhibit_id=="stellar_tear" and ui.exhibit_body.is_visible_in_tree(), "collection opens selected vault specimen")
	var art: Array = ui.exhibit_body.find_child("ArchiveGlassCase",true,false).get_children().filter(func(child): return child is GameHUD.ItemIcon)
	check(art.size()==1 and art[0].entry.id=="stellar_tear","exhibit shows the right item")
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.queue_free()
	await process_frame
	print("ATLAS_MARKET_EXHIBITS %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)

func warehouse_quantity(id: String) -> int:
	var quantity := 0
	for item in game.expedition.warehouse:
		if item.id==id:
			quantity+=int(item.qty)
	return quantity
