extends SceneTree

const Growth = preload("res://scripts/operator_progression.gd")
var game
var checks := 0
var failures := 0
var screenshot_folder := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func frames() -> void:
	for index in range(4):
		game.hud.refresh(.25)
		await process_frame

func find(id: String) -> Control:
	return game.hud.modal.find_child(id,true,false) as Control

func visible(id: String) -> bool:
	var control := find(id)
	return control!=null and control.is_visible_in_tree() and root.get_visible_rect().grow(1.0).encloses(control.get_global_rect())

func capture(file: String) -> void:
	if screenshot_folder.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.save_png(screenshot_folder.path_join(file+".png"))==OK,"native preview saved")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		screenshot_folder=args[0]
		DirAccess.make_dir_recursive_absolute(screenshot_folder)
	var profile := "/tmp/homeward-awakening-ui-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(profile)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=profile
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"觉醒界面验收").is_empty(),"isolated UI profile starts")
	game.skip_tutorial()
	game.user_preferences.values.ui_scale=1.10
	game.user_preferences.apply_runtime()
	await frames()
	game.open_base_panel("growth")
	await frames()
	for size: Vector2i in [Vector2i(1024,768),Vector2i(1280,720)]:
		root.size=size
		await frames()
		for role: String in Growth.AWAKENINGS:
			find("GrowthTab_"+role).pressed.emit()
			await frames()
			for id in ["OperatorAwakeningEntry","OperatorAwakeningTitle","OperatorAwakeningDescription","OperatorAwakeningPrerequisite","OperatorAwakeningStatus","OperatorAwakeningUnlock"]:
				check(visible(id),role+" fits "+str(size)+" "+id)
			check(find("OperatorAwakeningUnlock").disabled and find("OperatorAwakeningUnlock").text=="觉醒石不足","missing stone shows the correct unlock requirement")
			check(find("OperatorAwakeningPrerequisite").text=="消耗 1 枚觉醒石永久解锁","stone-only rule is visible without skill-level gates")
			for material: String in Growth.awakening_cost(role):
				check(visible("AwakeningCost_"+material),"cost and icon remain visible")
				check(find("AwakeningOwned_"+material).text.begins_with("0 /"),"owned and required counts start at zero")
			if size.x==1024 and role=="weichong":await capture("awakening-preview-4x3")
	game.expedition.credits=0
	for role: String in Growth.AWAKENINGS:
		for material: String in Growth.awakening_cost(role):
			var count: int=Growth.awakening_cost(role)[material]
			game.expedition.warehouse.append(game.state._entry(material,count,int(game.state.catalog[material].rarity)))
		find("GrowthTab_"+role).pressed.emit()
		await frames()
		check(visible("OperatorAwakeningUnlock") and not find("OperatorAwakeningUnlock").disabled,"base-rank role can unlock with one stone")
		if role=="medic":await capture("awakening-ready-16x9")
		find("OperatorAwakeningUnlock").pressed.emit()
		await frames()
		check(game.operators.is_awakened(role) and game.operators.talent_level(role)==0,"UI unlock commits awakening without granting skill ranks")
		check(find("OperatorAwakeningUnlock").disabled and find("OperatorAwakeningUnlock").text=="觉醒已激活","completed awakening has a permanent activated state")
		check(find("OperatorAwakeningEntry").text.contains("已觉醒"),"tree entry reflects the activated state")
	find("GrowthNode_skill_1").pressed.emit()
	await frames()
	check(visible("OperatorTalentUnlock") and find("OperatorAwakeningUnlock")==null,"ordinary skill detail stays available from the tree")
	find("OperatorAwakeningEntry").pressed.emit()
	await frames()
	check(visible("OperatorAwakeningUnlock"),"tree entry returns to the awakening summary")
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	await create_timer(.2).timeout
	game.queue_free()
	await process_frame
	print("AWAKENING_UI %d checks / %d failures"%[checks,failures])
	quit(int(failures>0))
