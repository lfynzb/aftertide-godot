extends SceneTree

var game
var count := 0
var errors := 0
var folder := ""

func _initialize():
	run.call_deferred()

func verify(value:bool,desc:String):
	count+=1
	if not value:
		errors+=1
		push_error(desc)

func frame():
	for n in 5:
		game.hud.refresh(.12)
		await process_frame

func node(id:String):
	return game.hud.modal.find_child(id,true,false)

func press(id:String):
	var button:Button=node(id)
	verify(button!=null and button.is_visible_in_tree() and not button.disabled,id)
	if button!=null:button.pressed.emit()
	await frame()

func picture(id:String):
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(id+".jpg"), .91)

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		folder=args[0]
		DirAccess.make_dir_recursive_absolute(folder)
	var safe:=OS.get_temp_dir().path_join("aftertide-menu-atlas-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(safe)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=safe
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	root.size=Vector2i(1280,800)
	await frame()
	await picture("01-title")
	await press("StartGame")
	await picture("02-modes")
	var selector:Button=node("Mode_rogue")
	selector.grab_focus()
	await frame()
	verify(node("ModeConfirm").text.contains("宠物"),"rogue mode previews without launch")
	await press("Mode_extraction")
	await press("JourneySlot_2")
	verify(node("ProfileCard_2").visible and not node("ProfileCard_1").visible,"registry selection detail")
	await picture("03-profiles")
	node("ProfileName_2").text="港务测试"
	await press("ProfileNew_2")
	verify(game.active_profile_slot==2 and game.profile_name=="港务测试","creates selected slot")
	game.open_base_panel("home");await frame()
	await picture("04-port")
	await press("HarborWarehouse")
	verify(game.hud.base_ui.tab=="warehouse","warehouse accessible from desk")
	game.open_base_panel("deploy")
	game.hud.base_ui._go_deploy_step(1)
	await frame()
	await picture("05-deploy")
	await press("ToggleDistrictSurvey")
	verify(node("DistrictSurvey").visible,"chart opens")
	await picture("06-chart")
	await press("MapPreview_heaven")
	verify(node("DistrictSurvey").zone=="heaven","chart follows selected region")
	var item:Dictionary=game.state._entry("dam_tide_atlas",1,4)
	game.state.inventory.append(item)
	game.raid_report={"success":true,"raid":7,"map":"dam","tier":"normal","duration":206,"kills":6,"entry_value":20000,"carried_value":35000,"net_value":15000,"featured_item":item.duplicate(true),"new_collections":["dam_tide_atlas"]}
	game.hud.close_panels();game.hud.toggle_panel("settlement")
	await frame()
	await picture("07-receipt")
	await press("ManifestStoreSpecimen")
	verify(game.state.get_item(item.uid).is_empty() and game.expedition.warehouse.any(func(v):return v.uid==item.uid),"stores only the representative item")
	verify(node("ManifestStoreSpecimen")==null and game.raid_report.net_value==15000,"receipt uses frozen net and no repeated transaction")
	await press("SettlementShowDetails");verify(game.hud.inventory_grid!=null,"detailed receipt keeps inventory")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop();voice.stream=null
	game.audio.music_cache.clear()
	game.queue_free();await process_frame;await process_frame
	print("ATLAS_MENU_CHECKS ",count," failures ",errors)
	quit(0 if errors==0 else 1)
