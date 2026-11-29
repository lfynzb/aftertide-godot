extends SceneTree

const Elements=preload("res://scripts/elemental.gd")
var game
var checks:=0
var errors:Array[String]=[]
var screenshots:=""

func _initialize()->void:
	run.call_deferred()

func check(success:bool,label:String)->void:
	checks+=1
	if not success:
		errors.append(label)
		push_error(label)

func frames()->void:
	for i in 4:
		game.hud.refresh(.2)
		await process_frame

func control(id:String)->Control:
	return game.hud.modal.find_child(id,true,false) as Control

func fits(id:String)->bool:
	var node:=control(id)
	return node!=null and node.is_visible_in_tree() and root.get_visible_rect().grow(2).encloses(node.get_global_rect())

func press(id:String)->void:
	var node:=control(id) as Button
	check(node!=null and node.is_visible_in_tree() and not node.disabled,"usable "+id)
	if node!=null and node.is_visible_in_tree() and not node.disabled:node.pressed.emit()
	await frames()

func click(id: String) -> void:
	var node := control(id) as Button
	check(node != null and not node.disabled, "clickable " + id)
	if node == null or node.disabled:return
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = node.get_global_rect().get_center()
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		root.push_input(input, true)
	await frames()

func capture(label:String)->void:
	if screenshots.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(screenshots.path_join(label+".png"))==OK,"capture "+label)

func run()->void:
	if not OS.get_cmdline_user_args().is_empty():
		screenshots=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(screenshots)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-elements-ui-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"元素界面验收").is_empty(),"test slot")
	game.skip_tutorial()
	var hud=game.hud
	var state:SurvivalState=game.state
	var bank=game.expedition
	game.open_base_panel("home")
	await frames()
	check(control("BaseNav_elemental")!=null,"development menu route exists")
	await press("BaseNavGroup_development")
	await press("BaseNav_elemental")
	check(hud.base_ui.tab=="elemental" and control("ElementalSubmit").disabled,"no +100 guns")
	check(control("ElementalGemHero")!=null and control("ElementalWeaponIcon")==null,"empty layout retains the element preview")
	var carried:Dictionary=state._entry("m4a1",1,2)
	carried.upgrade=100
	check(state.receive_and_equip(carried,"weapon").ok,"equip training rifle")
	var gun_uid:=str(state.equipped.weapon)
	var stored:Dictionary=state._entry("m4a1",1,2)
	stored.upgrade=100
	bank.warehouse.append(stored)
	var low:Dictionary=state._entry("glock17",1,0)
	low.upgrade=99
	bank.warehouse.append(low)
	var melee:Dictionary=state._entry("crowbar",1,0)
	melee.upgrade=100
	bank.warehouse.append(melee)
	var fire:=str(Elements.ELEMENTS.fire.core)
	var frost:=str(Elements.ELEMENTS.frost.core)
	state.add_item(fire,4,int(state.catalog[fire].rarity))
	bank.warehouse.append(state._entry(fire,6,int(state.catalog[fire].rarity)))
	bank.warehouse.append(state._entry(frost,10,int(state.catalog[frost].rarity)))
	for size:Vector2i in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1440,900),Vector2i(1920,1080),Vector2i(2560,1080),Vector2i(3840,2160)]:
		root.content_scale_size=size
		root.size=size
		hud.rebuild_current_panel()
		await frames()
		for id:String in ["ElementalStage","ElementalWeaponList","ElementalGun_"+gun_uid,"ElementalGun_"+str(stored.uid),"ElementalGun_"+str(melee.uid),"ElementalWeaponTitle","ElementalDetails","ElementalSubmit","ElementalEffect","ElementCoreCount_fire"]:
			check(fits(id),"visible "+id+" "+str(size))
		for id:String in Elements.ELEMENTS:
			check(fits("ElementChoice_"+id),"visible core "+id+" "+str(size))
		for rank:int in Elements.STAGES:
			check(fits("ElementalStage_"+str(rank)),"visible stage "+str(rank)+" "+str(size))
		if size in [Vector2i(1024,768),Vector2i(1440,900),Vector2i(1920,1080)]:await capture("elements-%d-%d"%[size.x,size.y])
	check(control("ElementalGun_"+str(low.uid))==null and control("ElementalGun_"+str(melee.uid))!=null,"only maximum-level weapons are listed")
	check(control("ElementCoreCount_fire").text=="10 / 10","cores combine warehouse and carried balance")
	check(control("ElementalStageProgress")!=null and control("ElementalBackground").texture.resource_path.ends_with("fire.jpg"),"stage and fire artwork present at entry")
	await click("ElementChoice_thunder")
	check(control("ElementalBackground").texture.resource_path.ends_with("thunder.jpg"),"mouse click works through the gem and label")
	await press("ElementChoice_dark")
	check(control("ElementalBackground").texture.resource_path.ends_with("dark.jpg"),"dark selects its own backdrop")
	await press("ElementChoice_gale")
	check(control("ElementalSubmit").disabled and control("ElementalEffect").text==Elements.ELEMENTS.gale.description,"missing core disables the selected effect")
	check(control("ElementalBackground").texture.resource_path.ends_with("gale.jpg"),"gale selects its own backdrop")
	await press("ElementChoice_fire")
	await click("ElementalGun_"+str(stored.uid))
	await click("ElementalStage_5")
	check(control("ElementalBonusAfter").text=="+100%" and control("ElementalConversionAfter").text=="100%" and control("ElementalWeaponIcon").entry.element_stage==5,"stage 5 previews the final damage")
	check(game.elemental_quote(stored.uid,"fire").target_stage==1,"read-only preview does not skip progression")
	check(control("ElementalSubmit").disabled and control("ElementalSubmit").text=="逐阶觉醒","future-stage preview disables the commit button")
	await press("ElementalStage_1")
	await press("ElementalSubmit")
	check(fits("ElementalConfirm") and control("ElementalConfirmation")!=null,"confirmation is in viewport")
	await capture("elements-confirm")
	await press("ElementalCancel")
	check(bank.material_count(state,fire)==10 and game.elemental_quote(stored.uid,"fire").current=="","cancel keeps gun and materials")
	await press("ElementalSubmit")
	await press("ElementalConfirm")
	check(bank.material_count(state,fire)==0 and game.elemental_quote(stored.uid,"fire").current=="fire","confirm spends ten across both inventories on correct gun")
	check(control("ElementalAwakeningPulse")!=null,"successful confirmation plays the awakening pulse")
	check(control("ElementalCurrent").text.contains("一阶火焰") and control("ElementalConversionBefore").text=="0% →" and control("ElementalConversionAfter").text=="50%","preview shows the applied stage and next conversion")
	check(game.elemental_quote(gun_uid,"fire").current=="","same model on player is separate")
	check(control("ElementalSubmit").disabled and control("ElementalSubmit").text=="升至二阶","insufficient material disables sequential upgrade")
	await press("ElementChoice_frost")
	check(control("ElementalBackground").texture.resource_path.ends_with("frost.jpg"),"frost selects its own backdrop")
	check(control("ElementalSubmit").text=="更换元素","different element offers replacement")
	await press("ElementalSubmit")
	await press("ElementalConfirm")
	check(bank.material_count(state,frost)==0 and game.elemental_quote(stored.uid,"frost").current=="frost","replacement keeps one element and spends ten matching cores")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop();voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	print("ELEMENTAL_UI ", JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
