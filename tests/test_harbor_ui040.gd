extends SceneTree
## Pass -- --capture to write a full set of native 1280×800 screenshots under the system temp directory.
const SIZES := [Vector2i(1024,768),Vector2i(1280,800),Vector2i(1920,1080),Vector2i(2520,1080)]
var game
var ui
var failures := PackedStringArray()
var checks := 0
var shot_dir := OS.get_temp_dir().path_join("aftertide-040-screens")

class PackedBlade extends InventoryGrid:
	var entry:Dictionary
	func _draw()->void:
		if not entry.is_empty():
			var box:=Rect2(Vector2(6,6),Vector2(state.item_size(entry))*cell_size)
			_draw_item_icon(box.grow(-2),entry,1,true)

func inspect_forge_equipment()->void:
	var state:SurvivalState=game.state
	var ordinary:Dictionary=state._entry("plate_carrier",1,0)
	var hover=game.hud.item_hover
	hover.item=ordinary
	hover._build_card()
	var effect:Label=hover.find_child("ItemHoverEffect",true,false)
	verify(effect.text=="当前护甲 %.1f 点"%GameCatalog.armor_points(ordinary),"plain armor hover shows one actual number")
	var worn:=state.equipped.duplicate()
	var created:Array[Dictionary]=[]
	for slot:String in ["helmet","vest","legs","weapon","secondary"]:
		var part:String="gun" if slot=="weapon" else "melee" if slot=="secondary" else slot
		var model:Dictionary=state._entry("forge_heaven_"+part,1,6)
		created.append(model)
		state.inventory.append(model)
		state.equipped[slot]=model.uid
		hover.item=model
		hover._build_card()
		var count:=created.size()
		var note:Label=hover.find_child("ItemHoverSet",true,false)
		verify(note!=null and (str(count)+"/5") in note.text,"set hover counts distinct worn pieces")
		verify(("三件已生效" in note.text)==(count>=3) and ("五件已生效" in note.text)==(count==5),"set hover reflects activation thresholds")
		if slot=="helmet":
			effect=hover.find_child("ItemHoverEffect",true,false)
			verify("当前护甲" in effect.text and "暗黑" in effect.text and "基础护甲" not in effect.text,"engraved armor shows its direct bonus")
	hover.item=state._entry("forge_heaven_ammo",1,6)
	hover._build_card()
	effect=hover.find_child("ItemHoverEffect",true,false)
	verify("×4.50" in effect.text,"regional ammunition hover uses the real multiplier")
	state.equipped=worn
	for item:Dictionary in created:state.inventory.erase(item)
	hover.dismiss()
	if DisplayServer.get_name()=="headless":return
	var blade:Dictionary=state._entry("forge_heaven_melee",1,6)
	for turned:bool in [false,true]:
		blade.rotated=turned
		var area:=SubViewport.new()
		area.size=state.item_size(blade)*40+Vector2i(12,12)
		area.transparent_bg=true
		area.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(area)
		var icon:=PackedBlade.new()
		icon.entry=blade
		icon.state=state
		icon.catalogue=state.catalog
		icon.cell_size=40
		area.add_child(icon)
		await process_frame
		RenderingServer.force_draw(false)
		var image:=area.get_texture().get_image()
		var spill:=0
		var covered:Dictionary={}
		var rows:=state.item_grid_rows(blade,turned)
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x,y).a<.20:continue
				var cell:=Vector2i(((Vector2(x+.5,y+.5)-Vector2(6,6))/40).floor())
				if cell.x<0 or not SurvivalState.Footprint.contains(rows,cell):spill+=1
				covered[cell]=true
		verify(spill==0 and covered.size()==8,"Nyx blade pixels stay in the eight occupied cells; rotated="+str(turned))
		area.queue_free()
		await process_frame

func _initialize() -> void:
	run.call_deferred()

func ready_ui() -> void:
	for i in range(5):
		game.hud.refresh(.1)
		await process_frame

func verify(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failures.append(what)
		push_error(what)

func button(id:String) -> BaseButton:
	return game.hud.modal.find_child(id,true,false) as BaseButton

func inspect(screen:String,window_size:Vector2i) -> void:
	await ready_ui()
	var visible:=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(3)
	for widget:Button in game.hud.modal.find_children("*","Button",true,false):
		if not widget.is_visible_in_tree() or widget.disabled:continue
		var node:=widget.get_parent()
		while node!=game.hud.modal and not node is ScrollContainer:node=node.get_parent()
		if node==game.hud.modal:
			verify(visible.encloses(widget.get_global_rect()),"%s %s %s fits the visible window" % [window_size,screen,widget.name])
	if window_size.x==1280 and "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(shot_dir)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg(shot_dir.path_join(screen+".jpg"),.88)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-040-ui-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	verify(game.start_profile(1,false,"港务交接测试")=="","created isolated profile")
	ui=game.hud.base_ui
	await inspect_forge_equipment()
	var m249:Dictionary=game.state._entry("m249",1,0)
	game.expedition.warehouse.append(m249)
	for window_size: Vector2i in SIZES:
		root.size=window_size
		game.open_base_panel("home")
		await inspect("lobby",window_size)
		verify(button("BaseNav_forge_tasks") == null and button("BaseNav_garage") == null,"lobby destinations are not duplicated in the top navigation")
		verify(button("BeginDeployment").text.begins_with("首航"),"new profile offers first voyage")
		var mission_door := button("HarborMissionDesk")
		verify(mission_door != null and mission_door.is_visible_in_tree(),"mission book is directly on the lobby")
		if mission_door: mission_door.pressed.emit()
		await ready_ui()
		verify(ui.tab == "forge_tasks", "lobby mission doorway opens the archive")
		game.open_base_panel("home")
		await ready_ui()
		var garage_door := button("HarborGarageDoor")
		verify(garage_door != null and garage_door.is_visible_in_tree(),"garage is directly on the lobby")
		if garage_door: garage_door.pressed.emit()
		await inspect("garage",window_size)
		verify(button("Garage_car_collection")!=null,"single-car records reachable")
		game.open_base_panel("deploy")
		ui._go_deploy_step(1)
		ui._preview_destination("lab")
		game.expedition.no_return_map_ranks.lab=1
		await inspect("field-chart",window_size)
		verify(button("ForgeDistrictFile")!=null,"regional task archive entry")
		game.open_base_panel("forge_tasks")
		ui.forge_ui.focus(ui,"lab",1)
		await inspect("folio",window_size)
		verify(button("ForgePrepare")!=null,"first open chapter is selectable")
		if button("ForgePrepare"):button("ForgePrepare").pressed.emit()
		verify(game.forge_selected.get("zone","")=="lab","task deployment tracks the region")
		ui._go_deploy_step(5)
		await inspect("contract",window_size)
		verify(button("ContractElement")==null and button("ContractBlueprint")==null,"fixed rewards replace old selectors")
		game.open_base_panel("blueprints")
		await inspect("workshop",window_size)
		verify(ui.tab == "workshop" and ui.workshop_page == "equipment", "old modification link opens the standard workshop")
		verify(game.hud.modal.find_child("CommissionWorkbench",true,false)==null and button("InstallWorkshopMod")==null,"retired fitting UI cannot be reached")
		game.raid_report={"success":true,"raid":7,"map":"lab","tier":"no_return","duration":206,"kills":6,"entry_value":12000,"net_value":45000,"featured_item":{"id":"dam_tide_atlas","qty":1,"rarity":4},"new_collections":["dam_tide_atlas"],"contract":{"title":"灰塔冷链","cargo":"低温样本","element":"frost","cores":2,"delivered":true,"blueprint":"survey_scope"}}
		game.hud.close_panels()
		game.raid_report.forge={"title":"错床号","chapter":1,"done":true,"rewards":["飓风核心 ×2","强化保护卡 ×10"],"room_open":false}
		game.hud.toggle_panel("settlement")
		ui.show_settlement_details(false)
		await inspect("receipt",window_size)
		verify(game.hud.modal.find_child("ForgeSettlement",true,false)!=null,"completed chapter appears on receipt")
		verify(game.hud.modal.find_child("ManifestSpecimen",true,false)!=null,"representative cargo uses real item art")
		var details:=button("SettlementShowDetails")
		verify(details!=null and button("SettlementSaleScope")!=null,"sale and cargo details reachable")
		if details:details.pressed.emit()
		await inspect("manifest",window_size)
		verify(game.hud.inventory_grid!=null,"detailed inventory remains available")
		game.raid_report={"success":false,"raid":8,"lost":6600,"map":"dam","tier":"normal","reason":"未能撤离","first_voyage":true,"starter_pistol_returned":true}
		game.hud.rebuild_current_panel()
		await inspect("recovery",window_size)
		verify(game.hud.modal.find_children("*","Label",true,false).any(func(label):return "手枪送回仓库" in label.text),"first voyage recovery explains the pistol return")
	game.raid_number=1
	game.expedition.first_voyage={"status":"complete"}
	game.open_base_panel("home")
	await ready_ui()
	var hint:=button("PortLearningHint")
	verify(hint!=null,"one next-voyage learning action available")
	if hint:hint.pressed.emit()
	verify(ui.tab=="forge_tasks","second-voyage lesson opens the district dossiers")
	ui.trace_workshop_source("dark")
	verify(ui.tab=="forge_tasks" and ui.forge_ui.zone=="heaven","dark reward opens heaven dossier")
	verify(game.load_game(),"profile reload")
	root.size=Vector2i(1280,800)
	game.expedition.no_return_map_ranks.dam=10
	game.expedition.no_return_unlocked=true
	game.expedition.credits=10000000
	game.expedition.forge_progress.dam=4
	game.open_base_panel("forge_workshop")
	await inspect("black-market",root.size)
	verify(ui.tab=="black_market" and button("BlackMarketExchange")!=null,"retired crafting shortcut points to the market")
	verify(button("ForgeCraftBlanks")==null,"retired recipe cannot be activated")
	game.state.secure_case_level=4
	game.expedition.forge_locks=2
	game.open_base_panel("secure_storage")
	await inspect("forge-secure",root.size)
	var grow:=button("SecureStorageUpgrade")
	verify(grow!=null and not grow.disabled and "2 枚深舱锁芯" in grow.text,"case upgrade quotes two locks")
	if grow:grow.pressed.emit()
	verify(game.state.secure_grid_size()==Vector2i(5,6) and game.expedition.forge_locks==0,"case consumes two locks for 5×6")
	game.expedition.forge_progress.erase("dam")
	game.select_forge_chapter("dam",1)
	game.deploy_raid("dam","no_return",1)
	verify(game.in_raid and game.raid_forge.get("chapter",0)==1,"first quest deployed")
	for idx in range(3):
		var clue:Dictionary=game.world.get_object("dam_forge_clue_"+str(idx))
		game.player_pos=clue.pos
		game._interact()
		verify(game.hud.journal_tab=="forge","physical evidence opens journal")
		game.hud.close_panels()
	var terminal:Dictionary=game.world.get_object("dam_forge_terminal")
	game.player_pos=terminal.pos
	game._interact()
	await inspect("forge-evidence",root.size)
	var keypad:LineEdit=game.hud.modal.find_child("ForgeCode",true,false)
	verify(keypad!=null,"three proofs at terminal unlock numeric submission")
	if keypad:
		keypad.text_submitted.emit(game.raid_forge.puzzle.answer)
		verify(game.raid_forge.done,"submit action completes a real clue chapter")
	game.audio.set_process(false)
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	# The audio thread releases its playing stream on the next mixer tick.
	await create_timer(.25,true,false,true).timeout
	game.queue_free()
	await process_frame
	await process_frame
	print("HARBOR_UI_040 ",JSON.stringify({"checks":checks,"failures":Array(failures),"sizes":SIZES.map(func(size):return str(size)),"native_display":DisplayServer.get_name(),"screens":shot_dir if "--capture" in OS.get_cmdline_user_args() else ""}))
	quit(int(not failures.is_empty()))
