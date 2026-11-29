extends SceneTree
var game: Node
var visual: bool=false
var checks: int=0
var failed: bool=false
var test_dir: String
func _initialize() -> void:
	visual="--visual" in OS.get_cmdline_user_args()
	call_deferred("run")
func check(value: bool,label: String) -> void:
	checks+=1
	if not value:failed=true;push_error("UI10 FAIL: "+label)
func frame() -> void:
	game.hud.refresh(0.3)
	await process_frame
	await process_frame
func texts(phrase: String) -> bool:
	for node in game.hud.modal.find_children("*","Control",true,false):
		if (node is Label or node is Button) and phrase in node.text:return true
	return false
func press(phrase: String) -> bool:
	for node in game.hud.modal.find_children("*","Button",true,false):
		if phrase in node.text and not node.disabled:node.pressed.emit();return true
	return false
func bounds(label: String) -> void:
	if not is_instance_valid(game.hud.modal):return
	var outer: Control=game.hud.modal.find_child("MainMenuSheet" if game.hud.panel_name=="intro" else "ModalSheet",true,false)
	var box: Rect2=outer.get_global_rect()
	var screen: Vector2=root.get_visible_rect().size
	check(box.position.x>=-1 and box.position.y>=-1 and box.end.x<=screen.x+1 and box.end.y<=screen.y+1,"window fit "+label+" "+str(box))
func capture(label: String) -> void:
	if not visual:return
	for notification in game.hud.notifications:
		if is_instance_valid(notification.node):notification.node.queue_free()
	game.hud.notifications.clear()
	game.actors.queue_redraw();game.world.queue_redraw()
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/10_"+label+"_%d.png"%root.size.x)
func page(tab: String) -> void:
	game.hud.base_ui.tab=tab
	if game.hud.panel_name!="base":game.open_base_panel(tab)
	else:game.hud.rebuild_current_panel()
	await frame()
	bounds(tab)
func uid(id: String,tier: int=-1) -> String:
	for item in game.state.inventory:
		if item.id==id and (tier<0 or int(item.rarity)==tier):return item.uid
	return ""
func add(id: String,tier: int=0,qty: int=1) -> String:
	check(game.state.add_item(id,qty,tier),"fixture item fits: "+id)
	return uid(id,tier)
func valuable(tier: int,cells: int=1) -> String:
	for id in RaidCatalog.collectibles():
		var item: Dictionary=RaidCatalog.collectibles()[id]
		if int(item.rarity)==tier and int(item.size[0])*int(item.size[1])==cells:return id
	return ""

var timings: Dictionary={}
func both_sizes(label: String) -> void:
	for dimensions in [Vector2i(1280,800),Vector2i(1440,900)]:
		if visual:root.size=dimensions
		await frame();bounds(label);await capture(label)

func stored(id: String,rarity: int=0,qty: int=1) -> Dictionary:
	var entry: Dictionary=game.state._entry(id,qty,rarity)
	game.expedition.warehouse.append(entry);game.expedition.revision+=1
	return entry

func click_external(grid: ExternalItemGrid,key: String,drag: bool=false) -> void:
	var record: Dictionary={}
	for candidate in grid.current_records():
		if str(candidate.key)==key:record=candidate;break
	check(not record.is_empty(),"external record visible for click "+key)
	if record.is_empty():return
	var start: Vector2=grid.record_rect(record).position+Vector2(12,12)
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=start
	grid._gui_input(event)
	if drag:
		var motion:=InputEventMouseMotion.new();motion.position=start+Vector2(15,0);grid._gui_input(motion)
	else:
		event.pressed=false;grid._gui_input(event)

func source_key(id: String) -> String:
	for record in game.external_items("loot"):
		if record.item.id==id:return str(record.key)
	return ""

func run() -> void:
	test_dir="/tmp/homeward-ui10-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame()
	check(texts("1.2"),"main menu current brand")
	await capture("main_menu")
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=200000000
	await frame()
	check(game.hud.base_ui.tab=="home" and texts("行动配装") and texts("分类仓库") and texts("选择战场"),"new game opens five-entry lobby")
	await both_sizes("lobby")
	var ui=game.hud.base_ui
	# The training session must be visible, dismissible and preserve formal progress.
	var saved_inventory: Array=game.state.inventory.duplicate(true)
	var saved_balance: int=game.expedition.credits
	check(press("新手训练"),"lobby training entry works")
	await frame();check(game.hud.panel_name=="training_menu","lobby routes to dedicated training center")
	check(press("开始完整训练"),"start training from selected course")
	await frame();check(game.tutorial_active(),"training is independent active session")
	await both_sizes("tutorial_world")
	game.hud.toggle_panel("inventory");await frame()
	check(texts("跳过全部") and texts("训练 01/17"),"modal contains compact training task and skip")
	await both_sizes("tutorial_inventory")
	game.tutorial.step=6;game.tutorial._refresh();game.hud.selected_uid=game.tutorial.gun_uid;game.hud.rebuild_current_panel();await frame()
	await both_sizes("tutorial_mods")
	game.tutorial.step=15;game.tutorial._refresh();ui.deploy_zone="dam";ui._go_deploy_step(3);game.open_base_panel("loadout");await frame()
	await both_sizes("tutorial_deploy_loadout")
	check(press("跳过全部"),"modal skip exits all training")
	await frame()
	check(not game.tutorial_active() and game.expedition.credits==saved_balance and game.state.inventory==saved_inventory,"tutorial restores exact formal inventory and money")
	ui.deployment_active=false;ui.deploy_zone="";ui.quick_page="ammo"
	for pair in [["glock17",5,"weapon"],["mp5",2,"secondary"],["helmet",3,"helmet"],["vest",4,"vest"],["light_rig",1,"rig"],["padded_legs",2,"legs"]]:
		var entry: Dictionary=game.state._entry(pair[0],1,pair[1])
		check(bool(game.state.receive_and_equip(entry,pair[2]).ok),"equip quality fixture "+pair[0])
	await page("loadout")
	check(game.state.auto_organize,"auto organize enabled by default")
	var ammo_types: OptionButton=game.hud.modal.find_child("NeededAmmoType",true,false)
	var actual_ammo_types: int=0
	for data in game.state.catalog.values():
		if data.kind=="ammo":actual_ammo_types+=1
	check(ammo_types.item_count==actual_ammo_types,"direct ammo purchase exposes every catalogue caliber")
	check(game.hud.equipment_targets.size()==7,"all seven equipment slots available in loadout")
	for slot in game.hud.equipment_targets:
		var entry: Dictionary=game.state.get_equipped(slot)
		if entry.is_empty():continue
		var card: PanelContainer=game.hud.equipment_targets[slot]
		var style: StyleBoxFlat=card.get_theme_stylebox("panel")
		check(style.border_color.is_equal_approx(game.hud.RARITIES[int(entry.rarity)]),"equipped quality remains visible "+slot)
	check(texts("红色传说") and texts("金色史诗") and texts("紫色稀有"),"equipped quality labels visible")
	var quote: Dictionary=game.ammo_purchase_quote()
	var before: int=game.expedition.credits
	check(press("按缺口购买并补弹"),"one-click needs purchase is exposed")
	await frame()
	check(game.expedition.credits==before-int(quote.credits),"needs purchase charges exact preview")
	check(int(game.state.get_equipped("weapon").ammo)>0 and int(game.state.get_equipped("secondary").ammo)>0,"needs purchase loads both magazines")
	var count: SpinBox=game.hud.modal.find_child("NeededAmmoQuantity",true,false)
	count.value=45
	var count_id: int=count.get_instance_id()
	var modal_id: int=game.hud.modal.get_instance_id()
	game.hud._select_grid_item(str(game.state.get_equipped("weapon").uid));await frame()
	check(game.hud.modal.get_instance_id()==modal_id and int(ui.ammo_requests[0].qty)==45,"item selection preserves ammunition quantity without rebuilding modal")
	check(press("购买弹药"),"quick details return to ammunition tab")
	await frame()
	var requested_quote: Dictionary=game.ammo_purchase_quote(ui.ammo_requests)
	before=game.expedition.credits
	check(press("购买到随身并装填"),"explicit round quantity purchase button works")
	await frame();check(game.expedition.credits==before-int(requested_quote.credits),"explicit rounds charged only on purchase action")
	count=game.hud.modal.find_child("NeededAmmoQuantity",true,false)
	check(count.value==45,"custom purchase quantity survives actual inventory update")
	game.hud.notify("购买完成：这条状态消息应出现在标题下，不遮挡背包和装备。")
	check(not game.hud.toast_box.visible and game.hud.modal_status_label.visible,"modal feedback uses dedicated header status")
	await both_sizes("loadout_quality")
	# Explicit presets and per-slot purchases: selection and previews never charge.
	ui.quick_page="shop";await page("loadout")
	before=game.expedition.credits
	var old_primary: Dictionary=game.state.get_equipped("weapon").duplicate(true)
	for preset in ["blue_3","purple_4","gold_5"]:
		var preset_quote: Dictionary=game.loadout_quote(preset)
		var button: Button=game.hud.modal.find_child("Preset_"+preset,true,false)
		check(button!=null and not button.disabled,"preset purchase action available "+preset)
		before=game.expedition.credits;button.pressed.emit();await frame()
		check(game.expedition.credits==before-int(preset_quote.credits),"preset charged exact quote "+preset)
		var definition: Dictionary=game.expedition.loadout_presets()[preset]
		for slot in game.state.equipped:
			var equipped: Dictionary=game.state.get_equipped(slot)
			check(not equipped.is_empty() and int(equipped.upgrade)==int(definition.upgrade) and int(equipped.rarity)==int(definition.rarity),"preset applies exact equipped progression "+preset+slot)
		for slot in ["weapon","secondary"]:check(int(game.state.get_equipped(slot).ammo_rarity)==int(definition.rarity) and int(game.state.get_equipped(slot).ammo)>0,"preset loads selected tier "+slot)
	check(not game.expedition._find(game.state,old_primary.uid).is_empty(),"preset retains old carried item UID in warehouse")
	await both_sizes("preset_loadout")
	before=game.expedition.credits;game.expedition.credits=0;game.hud.rebuild_current_panel();await frame()
	for preset in ["blue_3","purple_4","gold_5"]:check(game.hud.modal.find_child("Preset_"+preset,true,false).disabled,"unaffordable preset disabled "+preset)
	check(texts("金币不足"),"unaffordable preset explains money requirement")
	game.expedition.credits=before;game.buy_loadout("blue_3");await frame()
	ui.select_loadout_slot("helmet");await frame()
	check(texts("头甲 · 快速购置"),"equipment slot selects matching quick store")
	var offers_for_slot: Array=game.hud.modal.find_children("BuySlot_*","Button",true,false)
	check(offers_for_slot.size()>0 and offers_for_slot.size()<=3,"slot store is paginated")
	for button in offers_for_slot:
		var offer_id: String=str(button.name).trim_prefix("BuySlot_")
		check(game.state.catalog[ui._offers()[offer_id].item_id].slot=="helmet","head slot store excludes unrelated gear")
	var buy_slot: Button=offers_for_slot[0]
	var slot_offer_id: String=str(buy_slot.name).trim_prefix("BuySlot_")
	var prior_head: Dictionary=game.state.get_equipped("helmet").duplicate(true)
	before=game.expedition.credits;buy_slot.pressed.emit();await frame()
	check(game.expedition.credits==before-int(ui._offers()[slot_offer_id].price),"quick slot purchase charges exact price")
	check(game.state.get_equipped("helmet").id==ui._offers()[slot_offer_id].item_id and int(game.state.get_equipped("helmet").upgrade)==0,"quick slot purchase equips white +0")
	check(not game.expedition._find(game.state,prior_head.uid).is_empty(),"quick slot purchase stores replaced gear")
	ui.select_loadout_slot("weapon");await frame()
	await both_sizes("slot_shop")
	# Large warehouse is data + a single drawn grid, never one node per entry.
	var ids: Array=["akm","vest","ammo_9mm","medkit","plugin_crit",valuable(5)]
	for i in range(1000):stored(ids[i%ids.size()],i%6)
	var sell_one: Dictionary=stored("glock17",3)
	var protected: Dictionary=stored("glock17",4);protected.favorite=true
	ui.warehouse_filter="weapon";ui.warehouse_query="";ui.warehouse_page=0
	var started: int=Time.get_ticks_usec()
	game.open_base_panel("warehouse");game.hud.refresh(0.3)
	timings.warehouse_1000_open_ms=(Time.get_ticks_usec()-started)/1000.0
	await frame()
	timings.warehouse_controls=game.hud.modal.find_children("*","Control",true,false).size()
	check(int(timings.warehouse_controls)<150,"warehouse node count bounded with 1000 entries")
	check(ui.warehouse_grid.pages.size()>1,"large warehouse expands into virtual pages")
	for category_name in ["weapon","equipment","ammo","supply","mod","collectible"]:
		ui._set_warehouse_filter(category_name)
		await frame()
		check(ui.warehouse_grid.records.size()>0,"category box populated "+category_name)
		for record in ui.warehouse_grid.records:
			check(ui._warehouse_box(game.state.catalog[record.item.id].kind)==category_name,"item routed to correct category box")
	ui._set_warehouse_filter("weapon")
	var search: LineEdit=game.hud.modal.find_child("WarehouseSearch",true,false)
	started=Time.get_ticks_usec();search.text="AKM";search.text_changed.emit("AKM")
	timings.search_1000_ms=(Time.get_ticks_usec()-started)/1000.0
	await frame();check(ui.warehouse_rows.size()>=167,"warehouse search covers all pages")
	search.text="";search.text_changed.emit("")
	await frame()
	game.hud._select_grid_item(sell_one.uid);await frame()
	var single: Button=game.hud.modal.find_child("SellSingle_"+str(sell_one.uid),true,false)
	check(single!=null and not single.disabled,"warehouse selected single-sale action is obvious")
	var price: int=GameCatalog.item_value(sell_one);before=game.expedition.credits
	single.pressed.emit();await frame()
	check(game.expedition._find(game.state,sell_one.uid).is_empty() and game.expedition.credits==before+price,"single sale removes warehouse entry and pays exact price")
	game.hud._select_grid_item(protected.uid);await frame()
	single=game.hud.modal.find_child("SellSingle_"+str(protected.uid),true,false)
	check(single!=null and single.disabled,"favorite warehouse single sale disabled")
	ui._toggle_warehouse_sale(protected.uid)
	check(not bool(ui.checked.get(protected.uid,false)),"favorite cannot enter sale selection")
	var first: Dictionary=ui.warehouse_grid.current_records()[0]
	ui.warehouse_multi=true;ui.warehouse_grid.multi_select=true
	before=game.expedition.credits
	click_external(ui.warehouse_grid,str(first.key));await frame()
	check(bool(ui.checked.get(str(first.key),false)),"multi-sale grid click visibly selects")
	check(game.expedition.credits==before,"selecting a grid item never sells automatically")
	price=GameCatalog.item_value(first.item)
	check(press("出售勾选"),"explicit multi-sale action reachable")
	await frame();check(game.expedition.credits==before+price,"multi-sale pays chosen entries only")
	ui.warehouse_multi=false;ui.warehouse_grid.multi_select=false
	press("多选出售")
	click_external(ui.warehouse_grid,str(ui.warehouse_grid.current_records()[0].key));await frame()
	check(texts("出售此物") and not ui.warehouse_sale_button.disabled,"warehouse shows both single and multi sale actions together")
	await both_sizes("warehouse_grid")
	ui.checked.clear();ui.warehouse_multi=false;ui.warehouse_grid.multi_select=false
	ui._set_warehouse_filter("mod");await frame()
	var chip: Dictionary=ui.warehouse_rows[0]
	game.expedition.stations.recycler=true
	ui.chip_uid=chip.uid;ui.workshop_page="chips"
	await page("workshop")
	check(texts("洗练芯片") and texts("词条"),"chip workshop shows actual effect and reroll action")
	before=game.expedition.credits
	check(press("整颗洗练芯片"),"chip reroll performed only on explicit action")
	await frame();check(game.expedition.credits<before and game.expedition._find(game.state,chip.uid).get("plugin_affixes",[]).size()==GameCatalog.plugin_slots(chip),"chip reroll writes instance affix and spends previewed money")
	await both_sizes("chip_workshop")
	# Existing shop still preserves quantity and renders a bounded offer page.
	ui.shop_page="buy";ui.shop_filter="all";ui.shop_page_index=0
	await page("shop")
	check(ui.purchase_buttons.size()<=8,"shop offers remain paginated")
	var offers: Array=ui._filtered_offer_ids();ui._set_shop_page(offers.find("glock17")/ui.SHOP_PAGE_SIZE)
	await frame()
	var quantity: SpinBox=game.hud.modal.find_child("PurchaseCount_glock17",true,false);quantity.value=2
	var purchase_id: int=quantity.get_instance_id()
	started=Time.get_ticks_usec();ui.purchase_buttons.glock17.pressed.emit();game.hud.refresh(0.3)
	timings.shop_purchase_1000_refresh_ms=(Time.get_ticks_usec()-started)/1000.0
	await frame();check(is_instance_valid(quantity) and quantity.get_instance_id()==purchase_id and quantity.value==2,"shop purchase preserves quantity controls")
	await page("deploy")
	check(texts("第一步") and ui.deploy_zone=="","map selection is separate from tier rules")
	before=game.expedition.credits
	await both_sizes("map_selection")
	check(press("选择此战场"),"map card opens separate rules page")
	await frame();check(ui.tab=="operator" and texts("第二步"),"map leads to character selection")
	check(press("确认角色 · 选择难度"),"operator confirms into separate rules")
	await frame();check(texts("第三步") and texts("进入配装"),"difficulty follows operator selection")
	check(press("绝密"),"tier preview selectable")
	await frame();check(game.expedition.credits==before and not game.in_raid,"map and difficulty selection never spend admission")
	await both_sizes("deploy_rules")
	check(press("确认难度 · 进入配装"),"difficulty confirmation moves to loadout")
	await frame();check(ui.tab=="loadout" and ui.deployment_active and not game.in_raid and game.expedition.credits==before,"step four prepares without deploying or charging")
	await both_sizes("deploy_loadout")
	check(press("整备完成"),"loadout moves to final confirmation")
	await frame();check(ui.tab=="launch" and texts("确认出击 ·"),"fifth step is explicit final confirmation")
	check(game.expedition.credits==before and not game.in_raid,"no admission fee charged before final action")
	await both_sizes("deploy_confirm")
	for zone in RaidCatalog.maps():
		for tier in RaidCatalog.available_tiers(zone):
			ui.deploy_zone=zone;ui.selected_tiers[zone]=tier;await page("launch")
			check(texts("确认出击 · "+game.hud._money(RaidCatalog.entry_fee(zone,tier))),"final confirmation shows map-specific admission "+zone+tier)
	ui.deploy_zone="dam";ui.selected_tiers.dam="normal";ui.deployment_active=false
	# Arrange a real crate, exercise drag threshold, R rotation and exact target cell.
	await page("launch")
	check(press("确认出击 ·"),"final deployment action button is connected")
	await frame();check(game.in_raid and game.world.zone_id=="dam" and game.hud.panel_name=="","final action enters selected battlefield and closes preparation")
	game.set_auto_organize(false)
	for item in game.state.inventory.duplicate():
		if item.uid not in game.state.equipped.values():game.state.extract_entry(item.uid)
	var old_helmet: String=str(game.state.get_equipped("helmet").uid)
	game.state.unequip("helmet");game.state.extract_entry(old_helmet)
	var crate: Dictionary={}
	for object in game.world.objects:
		if object.type=="crate":crate=object;break
	var external_gun: Dictionary=game.state._entry("akm",1,4)
	var external_helmet: Dictionary=game.state._entry("ballistic_helmet",1,5)
	var external_vest: Dictionary=game.state._entry("vest",1,3)
	crate.contents=[external_gun,external_helmet,external_vest,game.state._entry("medkit",1,2),game.state._entry("ammo_9mm",180,2)]
	crate.looted=false;game.player_pos=crate.pos+Vector2(0,16);game._loot(crate)
	await frame()
	check(is_instance_valid(game.hud.external_grid) and game.hud.equipment_targets.size()==7,"loot shows own bag, seven equipment slots, external item grid together")
	var grid: ExternalItemGrid=game.hud.external_grid
	var key: String=source_key("akm")
	click_external(grid,key,true)
	check(grid.dragging and is_instance_valid(grid.ghost),"external drag threshold creates floating preview")
	var rotate:=InputEventKey.new();rotate.pressed=true;rotate.keycode=KEY_R
	grid._input(rotate)
	check(grid.drag_rotated,"R rotates external item while carried")
	var cell:=Vector2i(6,0)
	var destination: Vector2=game.hud.inventory_grid.global_position+game.hud.inventory_grid._cell_position(cell)+Vector2(5,5)
	check(game.hud.external_drop_preview(external_gun,destination,true),"valid exact-cell preview")
	grid._finish_external_drag(destination);await frame()
	var received: Dictionary=game.state.get_item(external_gun.uid)
	check(not received.is_empty() and int(received.grid_x)==6 and int(received.grid_y)==0 and bool(received.rotated),"external rotated drag persists exact coordinates")
	check(source_key("akm")=="","successful drag removes only original source entry")
	key=source_key("medkit");grid=game.hud.external_grid
	click_external(grid,key,true)
	check(not game.hud.external_drop_preview(grid.record_for(key).item,destination,false),"occupied target preview rejects overlap")
	grid._finish_external_drag(destination);await frame()
	check(source_key("medkit")==key,"failed drag leaves stable-key source intact")
	key=source_key("ammo_9mm");grid=game.hud.external_grid
	click_external(grid,key,true)
	var ammo_cell: Vector2=game.hud.inventory_grid.global_position+game.hud.inventory_grid._cell_position(Vector2i(0,0))+Vector2(5,5)
	check(game.hud.external_drop_preview(grid.record_for(key).item,ammo_cell,false),"oversize stack preview matches one-stack precise take")
	grid._finish_external_drag(ammo_cell);await frame()
	check(int(game.external_items("loot").filter(func(record):return record.item.id=="ammo_9mm")[0].item.qty)==120,"precise stack drag leaves remaining rounds at source")
	# Fill the backpack: a new empty equipment slot remains a valid direct destination.
	for i in range(150):
		if not game.state.add_item(valuable(0),1,0):break
	game.hud.rebuild_current_panel();await frame()
	key=source_key("ballistic_helmet");grid=game.hud.external_grid
	click_external(grid,key,true)
	var target: Control=game.hud.equipment_targets.helmet
	grid._finish_external_drag(target.get_global_rect().get_center());await frame()
	check(game.state.get_equipped("helmet").get("uid","")==external_helmet.uid and source_key("ballistic_helmet")=="","full backpack can directly equip into empty slot")
	key=source_key("vest");grid=game.hud.external_grid
	click_external(grid,key,true)
	var before_vest: String=str(game.state.get_equipped("vest").uid)
	grid._finish_external_drag(game.hud.equipment_targets.vest.get_global_rect().get_center());await frame()
	check(game.state.get_equipped("vest").uid==before_vest and source_key("vest")==key,"full backpack swap failure preserves old equipment and external source")
	game.hud._select_external_record("loot",source_key("medkit"));await frame()
	await both_sizes("loot_equipment_grid")
	var gear_scroll: ScrollContainer=game.hud.equipment_scroll
	var old_scroll: int=gear_scroll.scroll_vertical
	game.hud.scroll_equipment_drag(gear_scroll.get_global_rect().end-Vector2(20,10),1.0)
	await frame();check(gear_scroll.scroll_vertical>old_scroll,"dragging at equipment edge scrolls toward backpack slot")
	await capture("loot_backpack_slot")
	game.hud.close_panels();game.hud.toggle_panel("inventory");await frame()
	check(texts("红色传说") and texts("蓝色精良"),"inventory preserves equipped rarity cues")
	await both_sizes("inventory_quality")
	# Successful extraction retains physical goods; settlement sells only explicit selections.
	game.in_raid=false;game._switch_raid_world("base",true)
	for entry in game.state.inventory.duplicate():
		if entry.uid not in game.state.equipped.values():game.state.extract_entry(entry.uid)
	game.set_auto_organize(true)
	var packet: String=add("stellar_heart",5)
	var red: String=add("hell_emberseal",5)
	var protected_uid: String=add("medkit",2);game.state.get_item(protected_uid).favorite=true
	var bound_uid: String=add("bandage",3);game.state.get_item(bound_uid).bound=true
	var other_uid: String=add("painkiller",0)
	game.raid_report={"success":true,"map":"dam","tier":"black","kills":32,"duration":612,"carried_value":game.state.carried_value()}
	game.hud.close_panels();game.hud.toggle_panel("settlement");await frame()
	check(is_instance_valid(game.hud.inventory_grid) and game.hud.equipment_targets.size()==7,"settlement has real bag grid and seven equipment slots")
	before=game.expedition.credits
	game.hud._select_grid_item(packet);await frame()
	check(texts("星海之心") and texts("红色传说"),"valuable item displays correct name and quality")
	check(game.expedition.credits==before,"settlement does not automatically sell extracted loot")
	await both_sizes("settlement_rainbow")
	var single_packet: Button=game.hud.modal.find_child("SellSingle_"+packet,true,false)
	price=GameCatalog.item_value(game.state.get_item(packet));single_packet.pressed.emit();await frame()
	check(game.state.get_item(packet).is_empty() and game.expedition.credits==before+price,"settlement single sale updates actual money and item")
	check(game.hud.base_ui.settlement_balance.text.contains(game.hud._money(game.expedition.credits)),"settlement balance refreshes after sale")
	for protected_id in [protected_uid,bound_uid,str(game.state.equipped.weapon)]:
		game.hud._select_grid_item(protected_id);await frame()
		check(game.hud.modal.find_child("SellSingle_"+protected_id,true,false).disabled,"settlement protects locked bound or equipped entry")
		ui._toggle_settlement_sale(protected_id);check(not bool(ui.settlement_checked.get(protected_id,false)),"protected item excluded from multiselect")
	check(press("多选出售"),"settlement multi-select mode accessible")
	var bag_grid: InventoryGrid=game.hud.inventory_grid
	var red_item: Dictionary=game.state.get_item(red)
	var pos: Vector2=bag_grid._cell_position(Vector2i(red_item.grid_x,red_item.grid_y))+Vector2(8,8)
	var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=pos
	bag_grid._gui_input(down);down.pressed=false;bag_grid._gui_input(down);await frame()
	check(bool(ui.settlement_checked.get(red,false)),"clicking real bag grid selects item for sale")
	before=game.expedition.credits;price=GameCatalog.item_value(game.state.get_item(red))
	check(press("出售勾选"),"settlement selected sale explicit button")
	await frame();check(game.state.get_item(red).is_empty() and game.expedition.credits==before+price and not game.state.get_item(other_uid).is_empty(),"multisale only sells checked actual entry")
	before=game.expedition.credits;price=GameCatalog.item_value(game.state.get_item(other_uid))
	check(press("全部可售"),"settlement all eligible sale accessible")
	await frame();check(game.state.get_item(other_uid).is_empty() and game.expedition.credits==before+price,"all eligible sale correct amount")
	check(not game.state.get_item(protected_uid).is_empty() and not game.state.get_item(bound_uid).is_empty() and not game.state.get_equipped("weapon").is_empty(),"all eligible sale preserves protected items")
	await both_sizes("settlement_after_sale")
	stored("stellar_heart",5);ui.warehouse_filter="collectible";ui.warehouse_query="";await page("warehouse")
	var rainbow_row: Dictionary={}
	for record in ui.warehouse_grid.records:
		if record.item.id=="stellar_heart":rainbow_row=record;break
	check(not rainbow_row.is_empty() and GameCatalog.quality_tier(rainbow_row.item)==5,"valuable item fits classified warehouse")
	ui.collection_filter="global";await page("collection")
	var heart_card=game.hud.modal.find_child("Collection_stellar_heart",true,false)
	check(texts("星海之心") and is_instance_valid(heart_card) and int(heart_card.get_meta("quality"))==5,"collection shows current high-value collectibles with actual red quality")
	await both_sizes("collection_rainbow")
	started=Time.get_ticks_usec()
	for i in range(100):game.hud._state_signature()
	timings.signature_1000_ms=(Time.get_ticks_usec()-started)/100000.0
	print("UI10_%s: %d checks; five-stage deployment, slot store and three presets, physical-grid settlement, protected sales, rainbow quality, training UI, classified warehouse, external drag and atomic purchases; timings=%s"%["FAILED" if failed else "OK",checks,str(timings)])
	var report=FileAccess.open("/tmp/homeward-ui10-performance.json",FileAccess.WRITE);report.store_string(JSON.stringify(timings,"\t"));report.close()
	# Let the synthetic loot cue finish before terminating the headless audio server.
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	await process_frame
	game.queue_free();await process_frame;await process_frame
	quit(1 if failed else 0)
