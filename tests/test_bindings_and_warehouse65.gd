extends SceneTree

const Bindings := preload("res://scripts/key_bindings.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func key(code: int, echo: bool = false) -> InputEventKey:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.pressed = true
	press.echo = echo
	return press

func run() -> void:
	var directory := "/tmp/homeward-bindings-and-warehouse-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(directory)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.audio.set_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"按键与仓库验收").is_empty(),"fresh isolated profile")
	test_keys()
	test_warehouse()
	await test_pickup()
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	print("BINDINGS_WAREHOUSE_65 %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)

func test_keys() -> void:
	var original: Dictionary = game.settings_snapshot()
	check(original.bindings.pickup==[KEY_F] and original.bindings.inventory==[KEY_TAB,KEY_I],"original defaults and input aliases")
	check(Bindings.normalize({})==original.bindings and Bindings.normalize({"pickup":[KEY_E]})==original.bindings,"legacy defaults and conflicting settings recover")
	game.hud.toggle_panel("settings")
	var tab: Button = game.hud.modal.find_child("SettingsTab_bindings",true,false)
	tab.pressed.emit()
	check(game.hud.modal.find_child("Bind_pickup",true,false)!=null,"settings has a key mapping page")
	game.hud._begin_binding_capture("pickup")
	game.hud._input(key(KEY_E))
	check(game.hud.settings_draft.bindings.pickup==[KEY_F],"binding conflict preserves pickup")
	game.hud._input(key(KEY_G,true))
	check(game.hud.settings_draft.bindings.pickup==[KEY_F],"repeat ignored")
	game.hud._input(key(KEY_G))
	check(game.hud.settings_draft.bindings.pickup==[KEY_G],"binding capture accepted")
	game.hud._begin_binding_capture("rotate_item")
	game.hud._input(key(KEY_ESCAPE))
	check(game.hud.panel_name=="settings" and game.hud.settings_draft.bindings.rotate_item==[KEY_R],"Esc cancels capture while staying in settings")
	game.hud._apply_settings_draft()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.user_preferences.settings_path()))
	check(raw.version==2 and game.user_preferences.normalize(raw).bindings.pickup==[KEY_G],"binding persisted and reloads")
	check(game.key_matches(key(KEY_G),"pickup") and not game.key_matches(key(KEY_F),"pickup"),"new pickup key is active")
	game.hud._close_settings()

func test_warehouse() -> void:
	var state: SurvivalState = game.state
	var store: ExpeditionState = game.expedition
	state.inventory.clear()
	for slot: String in state.equipped:
		state.equipped[slot]=""
	var short := state._entry("ammo_9mm",12,2)
	var second := state._entry("ammo_9mm",50,2)
	var locked := state._entry("ammo_9mm",40,2)
	locked.favorite=true
	var higher := state._entry("ammo_9mm",17,4)
	var medicine := state._entry("bandage",2,1)
	store.warehouse=[second,locked,short,higher,medicine]
	var quote := store.warehouse_quantity_quote(short.uid)
	check(quote.default_quantity==12 and quote.available==62 and quote.sellable==62 and quote.stack_limit==60,"default is the clicked stack and same-grade unlocked stock is counted")
	check(game.withdraw_warehouse_quantity(short.uid).ok and state.count_ammo("ammo_9mm",2)==12 and store._warehouse_entry(short.uid).is_empty(),"default takes exact only one chosen group")
	check(game.withdraw_warehouse_quantity(second.uid,20).ok and state.count_ammo("ammo_9mm",2)==32 and store._warehouse_entry(second.uid).qty==30,"partial take updates original stock")
	var before := store.credits
	var sale: Dictionary = game.sell_warehouse_quantity(second.uid,25)
	check(sale.ok and sale.qty==25 and store.credits==before+sale.credits and store._warehouse_entry(second.uid).qty==5,"partial bulk sale pays genuine value")
	check(store._warehouse_entry(locked.uid).qty==40 and store._warehouse_entry(higher.uid).qty==17,"sale preserves different grades and locked stock")
	check(game.sort_base_warehouse().ok and store.warehouse[0].uid==higher.uid,"warehouse sorts by descending quality")
	var legacy := store.serialize()
	for entry in legacy.warehouse:
		if entry.uid==higher.uid:entry.qty=122
	store.deserialize(legacy)
	var high_stacks := store.warehouse.filter(func(entry):return entry.id=="ammo_9mm" and int(entry.rarity)==4)
	check(high_stacks.size()==3 and high_stacks.all(func(entry):return entry.qty<=60),"oversized old stacks split without losing the cap")
	check(high_stacks.reduce(func(sum,entry):return sum+int(entry.qty),0)==122,"old stack count is conserved")

func test_pickup() -> void:
	game.focus_paused=false
	game.deploy_raid("dam","normal")
	check(game.in_raid,"entered ordinary raid")
	game.active_container=game.GROUND_LOOT
	game.drops=[{"id":"bandage","qty":2,"pos":game.player_pos}]
	game.hud.toggle_panel("loot")
	await process_frame
	await process_frame
	var grid: ExternalItemGrid = game.hud.external_grid
	var record: Dictionary = grid.current_records()[0]
	var amount: int = game.state.count_item("bandage")
	var move := InputEventMouseMotion.new()
	move.position = grid.get_global_transform() * grid.record_rect(record).get_center()
	root.push_input(move,true)
	await process_frame
	check(root.gui_get_hovered_control()==grid,"viewport mouse hover resolves the loot grid")
	root.push_input(key(KEY_F),true)
	check(game.state.count_item("bandage")==amount,"obsolete default key does not take loot")
	root.push_input(key(KEY_G),true)
	check(game.state.count_item("bandage")==amount+2 and game.drops.is_empty(),"bound pickup key uses normal loot transfer exactly once")
