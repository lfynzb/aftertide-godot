extends "res://tests/test_inventory_alignment42.gd"
var layout_cases:Array=[]
var med_uid:String=""
var baseline:Dictionary={}

func fixture():
	game.state.inventory.clear();game.expedition.warehouse.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.set_auto_organize(false)
	for pair in [["weapon","scar_h"],["secondary","barrett_m82"],["helmet","heavy_helmet"],["vest","plate_carrier"],["legs","heavy_legs"],["backpack","cargo_pack"],["rig","assault_rig"]]:wear(pair[0],pair[1],100)
	var pack:Dictionary=game.state.get_equipped("backpack")
	pack.bag_expansions=1;pack.affixes=[{"id":"storage_rows","value":4.7,"rarity":6}]
	var rig:Dictionary=game.state.get_equipped("rig")
	rig.affixes=[{"id":"storage_rows","value":7.0,"rarity":6},{"id":"storage_columns","value":5.0,"rarity":6}]
	for slot in ["weapon","secondary"]:
		var gun:Dictionary=game.state.get_equipped(slot);gun.plugins=[];gun.plugin_instances=[];gun.plugin_rarities={}
		for id in ["plugin_overclock","plugin_damage","plugin_crit","plugin_crit_damage","plugin_reload"]:
			var chip:Dictionary=make(id,0,6);gun.plugins.append(id);gun.plugin_instances.append(chip);gun.plugin_rarities[id]=6
		gun.ammo=int(C.weapon_stats(gun).magazine)
	check(game.state.backpack_grid_size()==Vector2i(16,20) and game.state.rig_grid_size()==Vector2i(15,10),"upgraded heavy rig reproduces the 470-cell layout")
	var med:Dictionary=make("medkit",0,4);med.qty=5
	check(game.state.receive_entry_at(med,Vector2i(0,20),false),"gold medicine occupies rig")
	med_uid=med.uid
	for id in ["ammo_762n","ammo_50bmg","bandage","protection_card","stellar_heart","meme_nailong"]:
		var e:Dictionary=make(id,0,4);e.qty=mini(47,int(C.items()[id].get("stack_max",1)));check(game.state.receive_entry(e),"fixture supply "+id)
	for id in ["medkit","scar_h","plugin_damage","ballistic_helmet","crowbar","machete","fire_axe","spear"]:game.expedition.warehouse.append(make(id,25,4))
	game.expedition.credits=100000000;game.expedition.revision+=1
	baseline=game.state.serialize().duplicate(true)

func open_context(context:String):
	game.hud.close_panels();game.in_raid=context in ["raid_inventory","loot"]
	game.hud.selected_uid=med_uid;game.hud.selected_external_key=""
	if context in ["inventory","raid_inventory"]:game.hud.toggle_panel("inventory")
	elif context=="loot":
		game.active_container="reflow_box";game.hud.toggle_panel("loot")
	elif context=="settlement":
		game.raid_report={"success":true,"map":"dam","tier":"normal","kills":20,"duration":645,"entry_value_known":true,"entry_value":1000,"carried_value":99999,"net_value":98999,"entry_fee":0}
		game.hud.toggle_panel("settlement")
	elif context=="deploy_loadout":
		game.open_base_panel("deploy");game.hud.base_ui.deploy_zone="dam";game.hud.base_ui._go_deploy_step(3)
	else:game.open_base_panel(context)
	await frame()

func bounds_case(context:String,dims:Vector2i,ui:float):
	var grid:InventoryGrid=game.hud.inventory_grid
	var sheet:Control=game.hud.modal.find_child("ModalSheet",true,false)
	var viewport:Rect2=game.get_viewport().get_visible_rect()
	var label:String="%s_%dx%d_ui%.2f"%[context,dims.x,dims.y,ui]
	check(is_instance_valid(grid) and grid.is_visible_in_tree(),label+" inventory grid visible")
	check(viewport.grow(1).encloses(sheet.get_global_rect()),label+" full sheet fits")
	check(viewport.grow(1).encloses(grid.get_global_rect()),label+" whole backpack fits")
	check(not grid.get_parent() is ScrollContainer,label+" no bag scrolling")
	check(grid.custom_minimum_size.is_equal_approx(grid.minimum_size_for_cell(grid.cell_size)),label+" control size uses actual layout")
	var minimum:float=20.0 if context in ["inventory","raid_inventory"] and dims==Vector2i(1440,900) and ui==1.0 else 17.0 if context in ["inventory","raid_inventory"] else 12.0
	check(grid.cell_size>=minimum,label+" cell size readable (%.2f >= %.1f)"%[grid.cell_size,minimum])
	var bag_rect:Rect2=grid.section_rect("backpack");var rig_rect:Rect2=grid.section_rect("rig")
	check(not bag_rect.intersects(rig_rect),label+" sections do not overlap")
	if context=="deploy_loadout":
		var confirm:Button=button_text("整备完成")
		check(game.hud.base_ui.deployment_active and is_instance_valid(confirm),label+" real deployment steps and confirmation footer present")
		if is_instance_valid(confirm):check(viewport.grow(1).encloses(confirm.get_global_rect()),label+" deployment confirm button fully visible")
	if context=="loot" and dims==Vector2i(1440,900) and ui==1.0:
		var deposit:Button=game.hud.modal.find_child("DepositContainer_"+med_uid,true,false)
		check(is_instance_valid(deposit),label+" medicine deposit action exists")
		if is_instance_valid(deposit):check(game.hud.inventory_detail.get_parent().get_global_rect().grow(1).encloses(deposit.get_global_rect()),label+" medicine deposit action visible without detail scrolling")
	if context in ["inventory","raid_inventory"] and dims==Vector2i(1440,900) and ui==1.0:
		check(grid.section_layout=="split",label+" large bag uses horizontal space")
		check(grid.size.x>sheet.size.x*.44,label+" bag takes principal screen width")
		for slot in ["weapon","secondary"]:
			var uid:String=str(game.state.equipped[slot]);var chips:Control=game.hud.modal.find_child("ChipSlots_"+uid,true,false)
			check(is_instance_valid(chips),label+" full five-chip row visible "+slot)
			if is_instance_valid(chips):check(viewport.grow(1).encloses(chips.get_global_rect()),label+" full chip row lies on screen "+slot)
	for section in ["backpack","rig"]:
		var logical:Vector2i=game.state.backpack_grid_size() if section=="backpack" else game.state.rig_grid_size()
		var offset:int=0 if section=="backpack" else game.state.backpack_grid_size().y
		for p in [Vector2i(0,0),Vector2i(logical.x-1,0),Vector2i(0,logical.y-1),logical-Vector2i.ONE]:
			var cell:=Vector2i(p.x,p.y+offset)
			check(grid.cell_at_global(global_cell(grid,cell))==cell,label+" corner hit roundtrip "+section+str(p))
	var detail_width:float=0
	if is_instance_valid(game.hud.inventory_detail):detail_width=game.hud.inventory_detail.get_parent().size.x
	layout_cases.append({"case":label,"cell_size":grid.cell_size,"layout":grid.section_layout,"bag_pixels":str(grid.size),"sheet":str(sheet.get_global_rect()),"detail_width":detail_width,"viewport":str(viewport)})

func button_text(text:String)->Button:
	for node in game.hud.modal.find_children("*","Button",true,false):
		if node.text.begins_with(text):return node
	return null

func run():
	directory="/tmp/homeward-reflow421-"+str(OS.get_process_id());native=DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame();game.start_profile(1,false,"宽屏携行回归");game.hud.close_panels();fixture()
	game.world.objects.append({"id":"reflow_box","type":"crate","name":"横向分舱验证箱","pos":game.player_pos,"contents":[],"looted":false})
	for dims in [Vector2i(1440,900),Vector2i(1024,768),Vector2i(1920,1080)]:
		for ui in [1.0,1.1]:
			game.user_preferences.values.ui_scale=ui;game.user_preferences.apply_runtime();root.size=dims
			for context in ["inventory","raid_inventory","loot","warehouse","loadout","deploy_loadout","settlement"]:
				await open_context(context);bounds_case(context,dims,ui)
				if dims==Vector2i(1440,900) and ui==1.0:await capture("421_"+context)
	check(game.state.serialize()==baseline,"opening/reflowing all pages preserves physical inventory and coordinates")
	game.user_preferences.values.ui_scale=1.0;game.user_preferences.apply_runtime();root.size=Vector2i(1440,900)
	await open_context("warehouse");var prior:int=game.hud.inventory_grid.get_instance_id()
	root.size=Vector2i(1920,1080);await frame()
	check(game.hud.inventory_grid.get_instance_id()!=prior,"open warehouse window aspect triggers full reflow")
	bounds_case("warehouse",Vector2i(1920,1080),1.0)
	await open_context("loadout");prior=game.hud.inventory_grid.get_instance_id()
	root.size=Vector2i(1440,900);await frame()
	check(game.hud.inventory_grid.get_instance_id()!=prior,"open loadout window aspect triggers full reflow")
	game.hud.base_ui.deployment_active=true;game.hud.base_ui.deploy_step=3;game.hud.base_ui.deploy_zone="dam";game.hud.rebuild_current_panel();await frame()
	check(is_instance_valid(game.hud.modal.find_child("LoadoutContinue",true,false)),"same-tab deployment state invalidates compact loadout cache")
	game.hud.base_ui.deployment_active=false;game.hud.rebuild_current_panel();await frame()
	check(not is_instance_valid(game.hud.modal.find_child("LoadoutContinue",true,false)),"same-tab standalone loadout state removes deployment footer")
	var warehouse_tab: Button = game.hud.modal.find_child("BaseNav_warehouse",true,false)
	check(is_instance_valid(warehouse_tab),"primary navigation exposes warehouse")
	if is_instance_valid(warehouse_tab): warehouse_tab.pressed.emit()
	await frame();check(game.hud.base_ui.tab=="warehouse","warehouse navigation uses real handler")
	var medicines:Button=game.hud.modal.find_child("WarehouseCategory_supply",true,false)
	check(is_instance_valid(medicines),"compact category exposes medicine tab")
	if is_instance_valid(medicines):medicines.pressed.emit()
	await frame();check(game.hud.base_ui.warehouse_filter=="supply" and game.hud.base_ui.warehouse_grid.current_records().all(func(r):return C.items()[r.item.id].kind=="medicine"),"warehouse category changes real contents")
	root.size=Vector2i(1024,768)
	game.user_preferences.values.ui_scale=1.1
	game.user_preferences.apply_runtime()
	await open_context("warehouse")
	var ui=game.hud.base_ui
	var melee:Button=game.hud.modal.find_child("WarehouseCategory_melee",true,false)
	var firearms:Button=game.hud.modal.find_child("WarehouseCategory_weapon",true,false)
	var subtype_row:Control=game.hud.modal.find_child("WarehouseMeleeFilters",true,false)
	check(is_instance_valid(subtype_row) and not subtype_row.visible,"subtype filter is hidden outside melee")
	var grid_id:int=ui.warehouse_grid.get_instance_id()
	melee.pressed.emit();await frame()
	check(subtype_row.visible and ui.warehouse_grid.records.size()==4,"melee opens with all four test weapons")
	check(game.get_viewport().get_visible_rect().grow(1).encloses(subtype_row.get_global_rect()) and game.get_viewport().get_visible_rect().grow(1).encloses(ui.warehouse_grid.get_global_rect()),"4:3 keeps warehouse filters and grid visible")
	for key: String in C.MELEE_SUBTYPES:
		var pick:Button=game.hud.modal.find_child("WarehouseMelee_"+key,true,false)
		pick.pressed.emit();await frame()
		check(pick.button_pressed and ui.warehouse_grid.records.size()==1 and C.items()[ui.warehouse_grid.records[0].item.id].melee_subtype==key,"melee subtype selects the matching warehouse entries "+key)
	firearms.pressed.emit();await frame()
	check(not subtype_row.visible and ui.warehouse_grid.records.size()==1 and C.items()[ui.warehouse_grid.records[0].item.id].kind=="gun","firearms are independent of melee filter")
	melee.pressed.emit();await frame()
	check(subtype_row.visible and ui.warehouse_grid.records.size()==1,"melee remembers the previous subtype")
	var all_melee:Button=game.hud.modal.find_child("WarehouseMelee_all",true,false)
	all_melee.pressed.emit();await frame()
	check(ui.warehouse_grid.records.size()==4 and ui.warehouse_grid.get_instance_id()==grid_id,"all melee uses the same grid without rebuilding the page")
	game.user_preferences.values.ui_scale=1.0
	game.user_preferences.apply_runtime()
	root.size=Vector2i(1440,900);await frame()
	var loadout_tab: Button = game.hud.modal.find_child("BaseNav_loadout",true,false)
	check(is_instance_valid(loadout_tab),"primary navigation exposes loadout")
	if is_instance_valid(loadout_tab): loadout_tab.pressed.emit()
	await frame();var ammo_tab:Button=button_text("补弹药")
	check(is_instance_valid(ammo_tab),"compact loadout keeps ammunition page")
	ammo_tab.pressed.emit();await frame()
	check(game.hud.modal.find_child("AmmoAdvancedToggle",true,false)==null,"ammunition panel no longer includes automatic target controls")
	var quantity:SpinBox=game.hud.modal.find_child("BuyAmmoQuantity_weapon",true,false)
	var purchase:Button=game.hud.modal.find_child("BuyAmmo_weapon",true,false)
	check(is_instance_valid(quantity) and is_instance_valid(purchase),"compact ammunition panel keeps manual purchase")
	if is_instance_valid(quantity) and is_instance_valid(purchase):
		quantity.get_line_edit().text="137";quantity.apply();await frame()
		check(purchase.text.contains("137"),"typed ammunition quantity updates the manual price")
	await open_context("raid_inventory")
	var before_nearby:Dictionary=game.state.serialize()
	var nearby:Button=game.hud.modal.find_child("NearbyToggle",true,false)
	check(is_instance_valid(nearby),"raid retains compact nearby access")
	nearby.pressed.emit();await frame()
	check(game.state.serialize()==before_nearby,"collapsing nearby only changes layout, never picks or discards items")
	game.hud._select_grid_item(str(game.state.equipped.weapon));await frame()
	var more:Button=game.hud.modal.find_child("MoreItemDetails",true,false)
	check(is_instance_valid(more),"compact gun detail keeps advanced-attribute disclosure")
	if is_instance_valid(more):more.pressed.emit();await frame()
	var details:PopupPanel=game.hud.modal.find_child("HarborInformation",true,false)
	check(is_instance_valid(details) and details.visible,"advanced attributes open in a separate panel")
	if is_instance_valid(details):details.hide();await frame()
	check(game.state.serialize()==before_nearby,"expanding gun details never mutates equipment")
	# Use the actual external drag route into the right-hand rig's bottom corner.
	await open_context("loot")
	var med:Dictionary=game.state.get_item(med_uid).duplicate(true)
	check(game.store_container_item(med_uid,Vector2i(0,0),false,0),"medical stack deposited into container")
	await frame();var records:Array=game.external_items("loot");var container:ExternalItemGrid=game.hud.external_grid;var grid:InventoryGrid=game.hud.inventory_grid
	check(records.size()==1 and records[0].item.uid==med_uid,"container owns one original medicine stack")
	var region:Rect2=grid.section_rect("rig",true)
	var header_point:Vector2=grid.get_global_transform()*(region.position+Vector2(region.size.x*.5,14))
	check(not game.hud.external_drop_preview(med,header_point,false),"right-hand rig header rejects item preview")
	check(not game.hud.try_external_source_drop("loot",str(records[0].key),header_point,false),"right-hand rig header never auto-takes")
	check(game.state.get_item(med_uid).is_empty(),"invalid header release keeps ownership in box")
	click_external(container,str(records[0].key),Vector2i(1,1))
	var target:=Vector2i(13,28);var point:Vector2=global_cell(grid,target+container.drag_offset)
	container._update_ghost(point)
	check(container.ghost.valid,"right-hand rig bottom medicine preview valid")
	check(container.ghost.global_position.is_equal_approx(grid.get_global_transform()*grid._cell_position(target)),"rig preview snaps to same logical origin")
	container._finish_external_drag(point);await frame()
	var returned:Dictionary=game.state.get_item(med_uid)
	check(returned.get("grid_x",-1)==13 and returned.get("grid_y",-1)==28 and returned.get("qty",0)==med.qty,"same medicine UID and quantity land at exact far rig corner")
	check(game.external_items("loot").is_empty(),"box and bag transfer never duplicates stack")
	# The compact settlement page must preserve sale protections and real controls.
	await open_context("settlement");var gear_ids:Array=game.state.equipped.values().duplicate()
	var coins:int=game.expedition.credits;var expected:int=C.item_value(returned)
	game.hud.base_ui._toggle_settlement_sale(med_uid)
	var sale:Button=game.hud.base_ui.settlement_sale_button
	check(not sale.disabled and sale.is_visible_in_tree(),"selected settlement item enables real sale button")
	check(game.get_viewport().get_visible_rect().grow(1).encloses(sale.get_global_rect()),"settlement sale button remains reachable")
	sale.pressed.emit();await frame()
	check(game.state.get_item(med_uid).is_empty() and game.expedition.credits==coins+expected,"compact settlement sells exact chosen stack")
	for uid in gear_ids:check(not game.state.get_item(uid).is_empty(),"settlement keeps equipped instance "+uid)
	var result:Dictionary={"checks":checks,"failures":failures,"layout_cases":layout_cases,"display":DisplayServer.get_name(),"directory":directory,"formal_saves_touched":false,"multiplayer_tested":false}
	FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("INVENTORY_REFLOW421 ",checks," checks / ",failures.size()," failures | ",directory)
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.audio.music_cache.clear();await create_timer(.25).timeout;game.queue_free();await process_frame;quit(1 if failures.size()>0 else 0)
