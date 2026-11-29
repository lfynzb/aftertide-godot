extends SceneTree

var game
var rifle_uid := ""
var checks := 0
var failures := 0
var native := DisplayServer.get_name() != "headless"
var capture_directory := ""

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func frames(count: int = 5) -> void:
	for index in count:
		game.hud.refresh(0.12)
		await process_frame

func rifle() -> Dictionary:
	return game.state.get_item(rifle_uid)

func find_control(id: String) -> Control:
	return game.hud.modal.find_child(id,true,false) as Control

func button_at(point: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	return event

func drag_socket(source: Control, point: Vector2) -> bool:
	if not is_instance_valid(source):
		return false
	var start := source.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.relative = point-start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	if native:
		root.warp_mouse(start)
		await process_frame
		root.push_input(button_at(start,true),true)
		root.warp_mouse(point)
		root.push_input(motion,true)
	else:
		source.gui_input.emit(button_at(source.size*0.5,true))
		game.hud.module_drag._input(motion)
	if not game.hud.module_drag.visible:
		if native:root.push_input(button_at(point,false),true)
		return false
	if native:root.push_input(button_at(point,false),true)
	else:game.hud.module_drag._input(button_at(point,false))
	await frames()
	return true

func empty_cell_for(entry: Dictionary) -> Vector2i:
	var carried: InventoryGrid = game.hud.inventory_grid
	for y in carried._bag_dims.y:
		for x in carried._bag_dims.x:
			var cell := Vector2i(x,y)
			if game.state.can_insert_entry_at(entry,cell,false):
				return cell
	return Vector2i(-1,-1)

func carried_point(cell: Vector2i) -> Vector2:
	var bag: InventoryGrid = game.hud.inventory_grid
	return bag.get_global_transform() * (bag._cell_position(cell) + Vector2.ONE*bag.cell_size*0.5)

func show_tooltip(control: Control, point: Vector2) -> void:
	if native:
		await mouse_travel(point)
	else:
		control.mouse_entered.emit()
	game.hud.item_hover._process(0.25)
	await process_frame

func mouse_travel(point: Vector2) -> void:
	root.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event,true)
	await process_frame

func capture(label: String) -> void:
	if not native or capture_directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture_directory.path_join(label+".png"))==OK,"capture "+label)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			capture_directory = argument.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture_directory)
	var directory := "/tmp/homeward-hover-drag-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	root.size=Vector2i(1440,900)
	await frames()
	check(game.start_profile(1,false,"部件交互测试").is_empty(),"new isolated profile")
	check(game.hud.panel_name=="base" and game.hud.base_ui.tab=="home" and not game.world.visible and not game.actors.visible,"new profile hides the legacy walkable base immediately")
	check(game.save_game(false),"save original shelter")
	game.in_raid=true
	game._switch_raid_world("dam",true)
	check(game.world.visible and game.actors.visible,"raid terrain displays before gameplay processing")
	check(game.load_game() and game.hud.panel_name=="base" and game.hud.base_ui.tab=="home" and not game.world.visible,"reading a shelter save immediately opens the new lobby")
	game.hud.toggle_panel("pause")
	game.hud._pause_action("load")
	check(game.hud.panel_name=="base" and not game.world.visible,"loading with pause menu keeps the lobby open")
	game.hud.close_panels()
	check(not game.world.visible and not game.actors.visible,"closing a test panel cannot reveal the wooden stage")
	game.open_base_panel()
	await frames()
	await capture("lobby-after-load")

	var gun: Dictionary = game.state._entry("m4a1",1,1)
	rifle_uid = str(gun.uid)
	check(game.state.receive_and_equip(gun,"weapon").ok,"equips one-slot rifle")
	var initial_chip: Dictionary = game.state._entry("plugin_damage",1,2)
	var next_chip: Dictionary = game.state._entry("plugin_overclock",1,5)
	GameCatalog.normalize_plugin(next_chip)
	next_chip.favorite = true
	next_chip.plugin_locks = [0]
	for entry in [initial_chip,next_chip]:
		check(game.state.receive_entry(entry),"stock chip for drag")
	check(game.install_chip(rifle_uid,str(initial_chip.uid),0).ok,"mount initial chip")
	game.open_base_panel("loadout")
	await frames()
	var chip_id := "ChipSlot_%s_0" % rifle_uid
	var chip_button := find_control(chip_id)
	check(is_instance_valid(chip_button),"loadout chip target visible")
	check(game.hud.try_external_item_drop(str(next_chip.uid),chip_button.get_global_rect().get_center()),"dispatch mounted slot replacement drag")
	await frames()
	check(rifle().plugins==["plugin_overclock"] and game.expedition.material_count(game.state,"plugin_damage")==1,"a full chip slot is replaced and prior chip returned once")

	chip_button=find_control(chip_id)
	await show_tooltip(chip_button,chip_button.get_global_rect().get_center())
	var hover: Control = game.hud.item_hover
	var name: Label = hover.find_child("ItemHoverName",true,false)
	var effect: Label = hover.find_child("ItemHoverEffect",true,false)
	check(hover.visible and name.text==game.state.catalog.plugin_overclock.name and effect.text=="基础效果  "+GameCatalog.plugin_core_description(GameCatalog.installed_plugins(rifle())[0]),"mounted chip uses shared effect card")
	check(hover.get_viewport_rect().grow(1).encloses(hover.get_global_rect()),"tooltip remains inside viewport (%s / %s)" % [hover.get_viewport_rect(),hover.get_global_rect()])
	await capture("chip-hover")
	if native:
		await mouse_travel(Vector2(5,5))
	else:
		chip_button.mouse_exited.emit()
	check(not hover.visible,"leaving a mounted chip closes the card")

	var mounted: Dictionary = game.hud.mounted_module(rifle_uid,"plugin",0)
	var chip_cell := empty_cell_for(mounted)
	check(chip_cell.x>=0,"valid cell to return chip")
	var bag: InventoryGrid = game.hud.inventory_grid
	var blocked := bag._point_to_cell(bag._item_rect(game.state.get_equipped("secondary")).position) if not game.state.get_equipped("secondary").is_empty() else Vector2i(-1,-1)
	if blocked.x < 0:
		for entry in game.state.inventory:
			if int(entry.grid_x)>=0:
				blocked=Vector2i(entry.grid_x,entry.grid_y)
				break
	check(not game.unmount_module(rifle_uid,"plugin",0,blocked,false),"occupied return cell safely rejects a chip")
	check(rifle().plugins==["plugin_overclock"],"failed unload leaves mount unchanged")
	check(await drag_socket(find_control(chip_id),carried_point(chip_cell)),"drag socket to selected backpack cell")
	var returned: Dictionary = game.state.get_item(str(next_chip.uid))
	check(rifle().plugins.is_empty() and returned.favorite and returned.plugin_locks==[0] and Vector2i(returned.grid_x,returned.grid_y)==chip_cell,"drag keeps chip identity, lock, metadata and exact cell")

	var part: Dictionary = game.state._entry("scope_4x",1,4)
	part.favorite = true
	game.expedition.warehouse.append(part)
	game.expedition.revision+=1
	game.hud.base_ui.gunsmith_ui.gun_uid=rifle_uid
	game.open_base_panel("gunsmith")
	await frames()
	var socket_id := "GunsmithSlot_optic"
	check(await drag_socket(find_control("GunsmithPart_"+str(part.uid)),find_control(socket_id).get_global_rect().get_center()),"drag gunsmith candidate row onto socket")
	check(rifle().attachments.get("optic")=="scope_4x" and rifle().attachment_favorites.optic,"gunsmith attachment moved with original metadata")
	await show_tooltip(find_control(socket_id),find_control(socket_id).get_global_rect().get_center())
	effect=hover.find_child("ItemHoverEffect",true,false)
	check(hover.visible and effect.text.contains("精度"),"mounted attachment tooltip shows functional effect")
	await capture("gunsmith-hover")
	check(await drag_socket(find_control(socket_id),find_control("GunsmithModuleReturn").get_global_rect().get_center()),"drag mounted attachment to gunsmith return tray")
	check(not rifle().attachments.has("optic") and game.expedition.warehouse.any(func(item):return item.id=="scope_4x" and item.favorite and item.rarity==4),"returned attachment is present once in warehouse with quality and lock")

	check(game.install_chip(rifle_uid,str(next_chip.uid),0).ok,"restore installed chip for raid hover")
	var muzzle: Dictionary = game.state._entry("suppressor",1,4)
	muzzle.favorite = true
	check(game.state.receive_entry(muzzle) and game.install_mod(rifle_uid,str(muzzle.uid)),"mount carrying attachment for raid drag")
	game.deploy_raid("dam","normal")
	check(game.in_raid,"deploy normal raid")
	var container := {"id":"hover_supply","type":"crate","name":"医疗柜","pos":game.player_pos,
		"contents":[game.state._entry("medkit",1,3),game.state._entry("dam_tidal_seal",1,5)],"searched":true,"looted":false}
	game.world.objects.append(container)
	game.active_container=str(container.id)
	game.hud.toggle_panel("loot")
	await frames()
	chip_button=find_control(chip_id)
	await show_tooltip(chip_button,chip_button.get_global_rect().get_center())
	check(hover.visible and chip_button.disabled and str(hover.context).contains("锁定"),"in-raid chips keep tooltip with maintenance disabled")
	check(not game.unmount_module(rifle_uid,"plugin",0,Vector2i(1,1),false),"in-raid chip mutation still rejected")
	var attachment_cell := empty_cell_for(game.hud.mounted_module(rifle_uid,"attachment","muzzle"))
	var raid_socket := find_control("AttachmentSlot_%s_muzzle" % rifle_uid)
	check(await drag_socket(raid_socket,carried_point(attachment_cell)),"loot screen supports dragging an installed attachment to the bag")
	check(not rifle().attachments.has("muzzle") and game.state.inventory.any(func(entry):
		return entry.id=="suppressor" and entry.favorite and entry.rarity==4 and Vector2i(entry.grid_x,entry.grid_y)==attachment_cell
	),"raid attachment returns with its lock and rarity to the exact selected cell")
	var loot: ExternalItemGrid = game.hud.external_grid
	for key in loot.current_records():
		var position := loot.get_global_transform()*loot.record_rect(key).get_center()
		if native:
			await mouse_travel(position)
		else:
			var action := InputEventMouseMotion.new()
			action.position=loot.local_point(position)
			loot._gui_input(action)
		game.hud.item_hover._process(0.25)
		await process_frame
		effect=hover.find_child("ItemHoverEffect",true,false)
		var expected := "恢复" if key.item.id=="medkit" else "带出后可出售"
		check(hover.visible and effect != null and effect.text.contains(expected),"loot tooltip shows "+expected)
		if key.item.id=="medkit":await capture("loot-hover")

	game.audio.last_played.clear()
	game.hurt_timer=0
	game._hurt_player(5.0,0)
	check(not game.audio.last_played.has("hurt") and not game.audio.last_played.has("shield_hit") and not game.audio.last_played.has("shield_break"),"bullet damage plays no hit response audio")
	var target: Dictionary = game.zombies.filter(func(enemy):return enemy.kind!="boss")[0]
	target.shield = 0.0
	var previous_health: float = target.health
	target.normal_loadout_checked = true
	game._hit_enemy(target,5.0,0)
	check(target.health<previous_health and not game.audio.last_played.has("hit"),"bullets still damage enemies without the impact sound")
	game._hurt_player(30.0,-1)
	check(game.audio.last_played.has("hurt") or game.audio.last_played.has("shield_hit") or game.audio.last_played.has("shield_break"),"melee and hazard response audio remains")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	await create_timer(.3).timeout
	print("ITEM_HOVER_DRAG_HARBOR %d checks / %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
