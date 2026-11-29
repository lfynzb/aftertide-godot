extends SceneTree

var game
var checks := 0
var failures := 0
var output := ""
var native := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(name)

func frames(count: int = 4) -> void:
	for index in count:
		game.hud.refresh(0.1)
		await process_frame

func control(id: String) -> Control:
	return game.hud.modal.find_child(id,true,false) as Control

func motion(point: Vector2) -> void:
	if native:
		root.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event,true)

func hover(node: Control) -> void:
	motion(node.get_global_rect().get_center())
	await create_timer(0.22).timeout

func capture(name: String) -> void:
	if not native or output.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"saved "+name)

func rounded(button: Button) -> bool:
	for role in ["normal","hover","pressed","focus"]:
		var style := button.get_theme_stylebox(role) as StyleBoxFlat
		if style == null or style.corner_radius_top_left < 3 or style.corner_radius_top_left > 8:
			return false
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		DirAccess.make_dir_recursive_absolute(output)
	var fixture := "/tmp/homeward-choice-feedback-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(fixture)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = fixture
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.audio.set_process(false)
	root.size = Vector2i(1440,900)
	check(game.start_profile(1,false,"交互测试").is_empty(),"isolated profile")
	await frames()
	var trigger := control("BaseNavGroup_development") as Button
	var menu := control("BaseNavMenu_development")
	check(is_instance_valid(menu) and not menu.visible and rounded(trigger),"navigation has subtle round button corners")
	var workshop := control("BaseNav_workshop") as Button
	var shop := control("BaseNav_shop") as Button
	check(workshop.text=="强化工坊" and shop.text=="补给/出售","navigation uses the new workshop and shop names")
	await hover(trigger)
	check(trigger.scale.x > 1.06 and menu.visible,"hover grows navigation and opens its menu")
	var growth := control("BaseNav_growth") as Button
	var awakening := control("BaseNav_awakening") as Button
	var original_height := growth.size.y
	var original_neighbor := awakening.position.y
	await hover(growth)
	check(menu.visible and growth.size.y > original_height + 5 and awakening.position.y > original_neighbor + 5,"dropdown hover grows its row, reflows siblings and stays open")
	await capture("navigation-hover")
	motion(Vector2(24,450))
	await create_timer(0.40).timeout
	check(not menu.visible and is_equal_approx(trigger.scale.x,1.0),"dropdown dismisses and hover restores")

	game.open_base_panel("shop")
	await frames()
	var filter := control("ShopFilter_weapon") as Button
	var tier := control("WeaponCategory_advanced") as Button
	check(rounded(filter) and rounded(tier),"shop filters share rounded styles")
	await hover(filter)
	check(filter.scale.x >= 1.09 and tier.scale.x == 1,"only the active shop filter grows")
	await hover(tier)
	check(tier.scale.x >= 1.09 and is_equal_approx(filter.scale.x,1),"hover switches to the precise tier")
	await capture("market-hover")
	for dimensions in [Vector2i(1440,900),Vector2i(1024,720)]:
		root.size = dimensions
		await frames()
		var gallery := control("ShopItemsScroll")
		var pagination := control("ShopPagination")
		var market_page := control("HarborPage_shop")
		check(pagination.get_global_rect().position.y >= gallery.get_global_rect().end.y,"market pagination sits below items at %s" % str(dimensions))
		check(market_page.get_global_rect().grow(1.0).encloses(pagination.get_global_rect()),"market pagination is visible at %s" % str(dimensions))
		var next := control("ShopNextPage") as Button
		var previous := control("ShopPreviousPage") as Button
		check(previous.disabled and not next.disabled,"only next is available on the first page")
		var card_id := (control("MarketShelves").get_child(0) as Button).name
		next.pressed.emit()
		await frames()
		check(not previous.disabled and (control("MarketShelves").get_child(0) as Button).name!=card_id,"next page switches displayed items")
		previous.pressed.emit()
		await frames()
		check(previous.disabled and (control("MarketShelves").get_child(0) as Button).name==card_id,"previous page restores the first items")
	root.size = Vector2i(1440,900)

	var comparison_items := {}
	for entry in [["heaven_zero_halo",6],["heaven_dawn_seed",6],["dam_deep_compass",3],["awaken_stone",6]]:
		var item: Dictionary = game.state._entry(entry[0],1,entry[1])
		item.favorite = entry[0] == "heaven_zero_halo"
		game.expedition.warehouse.append(item)
		comparison_items[item.uid] = entry[1]
	var rainbow_gun: Dictionary = game.state._entry("m4a1",1,6)
	check(game.state.receive_and_equip(rainbow_gun,"weapon").ok,"rainbow rifle ready for appearance check")
	game.expedition.revision += 1
	game.open_base_panel("warehouse")
	await frames()
	var base: BaseUI = game.hud.base_ui
	var all := control("WarehouseCategory_all") as BaseUI.WarehouseCategory
	check(all.button_pressed and all.group_count == game.expedition.warehouse.size() and all.group_count == base.warehouse_rows.size(), "all warehouse groups appear once, including locked stock")
	for spec in BaseUI.WAREHOUSE_CATEGORIES:
		var row: BaseUI.WarehouseCategory = base.warehouse_category_buttons[spec[0]]
		check(not row.title.is_empty() and not row.caption.is_empty(), "bilingual category " + str(spec[0]))
		if spec[0] not in ["all","favorite"]:
			check(base._warehouse_box(row.item_data.kind,row.specimen.id) == spec[0], "illustrated specimen belongs to " + str(spec[0]))
	base.warehouse_search.text = "HEAVEN_ZERO_HALO"
	base.warehouse_search.text_changed.emit(base.warehouse_search.text)
	check(all.group_count == 1 and base.warehouse_rows.size() == 1, "all count and grid follow the same search")
	base.warehouse_category_buttons.favorite.pressed.emit()
	check(base.warehouse_rows.size() == 1 and base.warehouse_rows[0].favorite, "lock filter includes matching locked stock")
	base.warehouse_search.clear()
	base.warehouse_search.text_changed.emit("")
	all.pressed.emit()
	var category := control("WarehouseCategory_collectible") as Button
	var neighbor := control("WarehouseCategory_favorite")
	var idle := category.size.y
	var idle_neighbor := neighbor.position.y
	await hover(category)
	check(category.size.y >= idle + 6 and neighbor.position.y >= idle_neighbor + 6,"warehouse category grows and makes room")
	category.pressed.emit()
	await frames()
	var grid: ExternalItemGrid = game.hud.base_ui.warehouse_grid
	for record: Dictionary in grid.current_records():
		if comparison_items.get(record.key,-1) == GameCatalog.quality_tier(record.item):
			comparison_items.erase(record.key)
	check(comparison_items.is_empty(),"warehouse grid shows all four comparison items in their assigned rarities")
	var regular := GameCatalog.quality_color({"id":"dam_deep_compass","rarity":3})
	var prism := GameCatalog.quality_color({"id":"heaven_zero_halo","rarity":6})
	check(prism.g > 0.95 and prism.g - regular.g > 0.30,"fallback rainbow and purple tones are clearly separated")
	await capture("warehouse-prism")

	game.open_base_panel("loadout")
	await frames()
	var gear := control("GearSlot_weapon")
	var frame := gear.get_node_or_null("PrismBorder")
	check(frame is Node2D and frame.frame_owner == gear,"worn rainbow frame follows the full card without affecting layout")
	await capture("gear-prism")

	check(game.start_boss_challenge("breaker",3,"standard"),"extreme challenge enters combat")
	await frames()
	var run_state = game.boss_challenge_run
	check(is_equal_approx(game.hud.boss_card._next_trial,0.75),"gauge marks first extreme threshold")
	game._hit_enemy(run_state.target,2000.0)
	await frames()
	check(game.hud.boss_state_label.text.contains("1/3") and is_equal_approx(game.hud.boss_card._next_trial,0.5),"gauge shows trial index and next threshold")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	await process_frame
	print("HARBOR_CHOICE_FEEDBACK %d checks / %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
