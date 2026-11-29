extends SceneTree
## The chart and non-combat prompts share the live field, including on 4:3 displays.

var game
var failures:=0
var checks:=0
var capture_dir:=""

func _initialize() -> void:
	run.call_deferred()

func check(value:bool,message:String) -> void:
	checks+=1
	if not value:
		push_error(message)
		failures+=1

func frames(count:int=4) -> void:
	for frame in range(count):
		game.hud.refresh(0.18)
		await process_frame

func capture_scene(plate:String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture_dir.path_join(plate+".png"))

func run() -> void:
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--capture="):capture_dir=option.trim_prefix("--capture=")
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-atlas-field-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"战场图册").is_empty(),"isolated profile")
	game.close_training_menu()
	game.focus_paused=false
	game.select_operator("weichong")
	game.expedition.credits=150000000
	game.open_base_panel("boss_challenge")
	for dimensions in [Vector2i(1024,768),Vector2i(1440,810),Vector2i(3840,2160)]:
		root.size=dimensions
		root.content_scale_size=dimensions
		game.hud.rebuild_current_panel()
		await frames()
		var view:=root.get_visible_rect().grow(1)
		for id in ["SelectBoss_michael","BossDifficulty_3","BossChallengeOperator","ChallengeKit_precision","BeginBossChallenge"]:
			var target:=game.hud.modal.find_child(id,true,false) as Control
			check(target!=null and view.encloses(target.get_global_rect()),"%s reachable in roster at %s"%[id,dimensions])
		var scene := game.hud.modal.find_child("BossPortrait_breaker",true,false) as TextureRect
		check(scene != null and scene.texture != null and scene.texture.resource_path.ends_with("_scene.jpg"),
			"thematic full-frame scene loaded at %s"%dimensions)
		check(game.hud.modal.find_child("ChallengeKit_carry",true,false)==null,"free challenge presets only")
	root.size=Vector2i(1280,800)
	root.content_scale_size=Vector2i(1440,900)
	if not capture_dir.is_empty():
		game.hud.base_ui.boss_challenge.boss_index=4
		game.hud.base_ui.boss_challenge.difficulty_index=3
		game.hud.rebuild_current_panel()
		await capture_scene("05-challenge")
		check(game.start_boss_challenge("michael",3,"precision"),"challenge opens")
		game.world.hide()
		game.actors.show()
		var challenge=game.boss_challenge_run
		game.player_pos=challenge.center+Vector2(130,125)
		challenge.barrage.trial_rng.seed=719
		game._hit_enemy(challenge.target,3001)
		for frame in range(90):challenge.tick(1.0/60.0)
		var best_margin:=-INF
		for x in range(-150,151,15):
			var candidate:Vector2=challenge.center+Vector2(x,90)
			var clearance:=300.0
			for beam:Dictionary in challenge.barrage._hazards:
				if beam.kind!="beam":continue
				var closest:=Geometry2D.get_closest_point_to_segment(candidate,beam.from,beam.to)
				clearance=minf(clearance,closest.distance_to(candidate)-float(beam.width))
			if clearance>best_margin:
				best_margin=clearance
				game.player_pos=candidate
		game.player_facing=game.player_pos.direction_to(challenge.target.pos)
		game._update_zone_lighting()
		game.lighting.color=Color.WHITE
		game.hurt_timer=0
		game.damage_feedback_timer=0
		for frame in range(30):game.hud.refresh(.2)
		game.raid_elapsed=112
		challenge.update_camera()
		game.actors.queue_redraw()
		await capture_scene("06-boss-fight")
		game.return_after_death()
		await capture_scene("07b-defeat")
		check(game.start_boss_challenge("breaker",0,"standard"),"second challenge opens")
		game.raid_elapsed=73
		game._hit_enemy(challenge.target,2000)
		await process_frame
		await capture_scene("07a-victory")
		game.open_base_panel()
	game.deploy_raid("heaven","black")
	check(game.in_raid,"raid opens")
	if not game.in_raid:
		quit(1)
		return
	game.world.show()
	game.actors.show()
	game.camera.zoom=Vector2.ONE*game.effective_camera_zoom()
	game.world.set_player_position(game.player_pos)
	game.camera.position=game.player_pos
	game.camera.force_update_scroll()
	var hud=game.hud
	for dimensions in [Vector2i(1024,768),Vector2i(1440,810),Vector2i(3840,2160)]:
		root.size=dimensions
		root.content_scale_size=dimensions
		hud.toggle_panel("journal")
		await frames()
		var chart:Control=hud.modal.find_child("ExpandedTacticalChart",true,false)
		var sheet:Control=hud.modal.find_child("TacticalMapSheet",true,false)
		var view:=root.get_visible_rect()
		check(chart!=null and sheet!=null,"right chart exists")
		if chart!=null and sheet!=null:
			check(sheet.position.x>=view.size.x*.45 and view.grow(1).encloses(sheet.get_global_rect()),"chart leaves left of field visible %s"%dimensions)
			check(chart.size.x>200 and sheet.get_global_rect().encloses(chart.get_global_rect()),"real terrain fits sheet %s"%dimensions)
		hud.close_panels()
	root.size=Vector2i(1280,800)
	root.content_scale_size=Vector2i(1440,900)
	hud.toggle_panel("journal")
	await capture_scene("14b-tactical")
	hud.close_panels()
	hud.toggle_panel("pause")
	await frames()
	var pause:Control=hud.modal.find_child("FieldPauseSheet",true,false)
	check(pause!=null and pause.size.x<=500,"field pause is compact")
	await capture_scene("17a-pause")
	var give_up:=hud.modal.find_child("AbandonRaid",true,false) as Button
	check(give_up!=null,"pause has surrender action")
	give_up.pressed.emit()
	await frames()
	check(game.in_raid and hud.modal.find_child("ConfirmAbandonRaid",true,false)!=null,"surrender requires separate confirmation")
	await capture_scene("17b-abandon")
	hud.close_panels()
	game.raid_relay_active=true
	game.player_pos=game.extraction_point
	game.camera.position=game.player_pos
	game.camera.force_update_scroll()
	game.world.set_player_position(game.player_pos)
	game.actors.queue_redraw()
	game.raid_elapsed=game.raid_remaining()+game.raid_elapsed-300
	game._tick_raid(.15)
	game.extracting=true
	game.extraction_progress=2.6
	game.interaction_hint="撤离中　留在接应区"
	await frames()
	check(hud.raid_warning.visible and hud.raid_clock.text=="05:00","five-minute clock warning")
	check(hud.extraction_bar.visible and is_equal_approx(hud.extraction_bar.value,2.6),"live extraction progress displayed")
	await capture_scene("17c-evac")
	game.extracting=false
	game.extraction_progress=0
	await frames()
	check(not hud.extraction_bar.visible,"interrupted extraction clears progress")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("ATLAS_FIELD_STATES %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)
