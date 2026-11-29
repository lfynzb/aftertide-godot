extends SceneTree
## Exercise the result controls from the real victory, death, timeout and surrender routes.

const Rules := preload("res://scripts/boss_challenge_rules.gd")
var game
var checks := 0
var failures := 0
var profile_dir := "/tmp/homeward-challenge-result-"+str(OS.get_process_id())
var capture_dir := ""

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--capture="):capture_dir=option.trim_prefix("--capture=")
	DirAccess.make_dir_recursive_absolute(profile_dir)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=profile_dir
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"挑战结算测试").is_empty(),"isolated profile")
	var old_history: Dictionary=game.expedition.serialize()
	old_history.history=[{"raid_id":"challenge_previous","kind":"boss_challenge","success":true},{"raid_id":81,"map_id":"dam","success":true},{"raid_id":"challenge_retired","success":false}]
	old_history.history_ids={"challenge_previous":true,"challenge_retired":true,"81":true}
	game.expedition.deserialize(old_history)
	check(game.expedition.history.size()==1 and int(game.expedition.history[0].raid_id)==81,"legacy challenge history is excluded while the raid entry survives")
	check(not game.expedition.record_result({"raid_id":81}) and not game.expedition.record_result({"raid_id":"challenge_new","kind":"boss_challenge"}),"raid deduplication and challenge exclusion survive migration")
	check(game.select_operator("weichong"),"select actual operator before entering")
	var challenge = game.boss_challenge_run
	var rewards_before := quantity(Rules.reward_item("breaker",0))
	check(game.start_boss_challenge("breaker",0,"precision"),"start breaker with preset")
	var attempt: String = challenge.run_id
	game.raid_elapsed=12.0
	game.state.health=1.0
	var escape := InputEventKey.new()
	escape.pressed=true
	escape.physical_keycode=KEY_ESCAPE
	game._unhandled_input(escape)
	check(game.hud.panel_name=="pause" and challenge.run_id==attempt and game.raid_elapsed==12.0,"escape pauses without discarding the attempt")
	check(find_control("AbandonRaid")!=null and find_control("RestartCurrentBossChallenge")!=null,"restart is alongside other pause actions")
	press("RestartCurrentBossChallenge")
	check(challenge.active and challenge.run_id!=attempt and game.raid_elapsed==0.0 and game.hud.panel_name.is_empty(),"restart action enters a fresh attempt")
	check(challenge.boss_id=="breaker" and challenge.difficulty==0 and challenge.kit=="precision" and game.operators.selected_id=="weichong","restart preserves boss and preset")
	check(game.state.health==game.state.max_health() and quantity(Rules.reward_item("breaker",0))==rewards_before,"restart refills health without granting a reward")
	game.raid_elapsed=91.0
	game._hit_enemy(challenge.target,Rules.HEALTH[0])
	await process_frame
	check(game.hud.base_ui.tab=="boss_challenge_result" and not challenge.active,"victory opens independent result route")
	check(text("ChallengeResultTitle")=="挑战成功" and text("ChallengeResultDuration")=="01:31","victory shows actual time")
	check(text("ChallengeResultOperator")=="威虫" and text("ChallengeResultKit")=="远距狙击","victory shows selected operator and kit")
	check(not text("ChallengeResultRewardName").is_empty() and text("ChallengeResultRewardCount")=="×1","victory shows granted reward")
	check(find_control("BeginBossChallenge")==null and find_control("HarborNavigation")==null,"result screen has its own layout")
	check(quantity(Rules.reward_item("breaker",0))==rewards_before+1,"victory grant occurs once")
	check(game.expedition.history.size()==1,"challenge victory does not create a raid history entry")
	await check_layout()
	await capture("victory")
	check(game.load_game() and game.expedition.has_boss_reward("breaker",0),"first-clear receipt survives load")
	check(not game.expedition.has_boss_reward("breaker",1) and not game.expedition.has_boss_reward("frost",0),"first clear is specific to boss and difficulty")
	check(game.start_boss_challenge("breaker",0,"precision"),"re-enter a cleared challenge")
	game._hit_enemy(challenge.target,Rules.HEALTH[0])
	await process_frame
	check(text("ChallengeResultTitle")=="挑战成功" and text("ChallengeRewardAlreadyClaimed")=="已领取首通奖励","repeat victory displays the prior claim")
	check(quantity(Rules.reward_item("breaker",0))==rewards_before+1,"repeat clear cannot grant another reward")
	press("BackToBossChallenges")
	await settle_layout()
	check(game.hud.base_ui.tab=="boss_challenge" and find_control("BeginBossChallenge")!=null,"result can return to the roster")
	check(game.start_boss_challenge("michael",3,"close"),"start Michael")
	game._hit_enemy(challenge.target,600)
	game.raid_elapsed=43.0
	game.state.health=0.0
	game.return_after_death()
	check(text("ChallengeResultTitle")=="挑战失败" and text("ChallengeFailureReason")=="阵亡","death shows independent defeat page and reason")
	check(find_control("ChallengeResultReward")==null and text("ChallengeNoReward")=="未获得挑战奖励","defeat shows no reward")
	check(game.expedition.history.size()==1,"challenge defeat does not create a raid history entry")
	var remaining := find_control("ChallengeFailureProgress") as ProgressBar
	check(remaining!=null and remaining.value==5400.0 and remaining.max_value==6000.0,"defeat retains actual total boss HP")
	await check_layout()
	await capture("defeat")
	press("RetryBossChallenge")
	check(challenge.active and challenge.boss_id=="michael" and challenge.difficulty==3 and challenge.kit=="close" and game.operators.selected_id=="weichong","retry preserves boss, difficulty, loadout and operator")
	game.raid_elapsed=Rules.DURATION[3]
	game._tick_raid(.01)
	check(text("ChallengeFailureReason")=="挑战超时","timeout has distinct reason")
	press("RetryBossChallenge")
	game.abandon_raid()
	check(text("ChallengeFailureReason")=="主动放弃挑战","surrender has distinct reason")
	var header_button: Button
	for button: Button in game.hud.modal_body.find_children("*","Button",true,false):
		if button.text=="返回大厅":header_button=button
	check(header_button!=null,"shared header provides return to lobby")
	if header_button!=null:header_button.pressed.emit()
	check(game.hud.base_ui.tab=="home","return to lobby")
	challenge.result.kit="carry"
	game.open_base_panel("boss_challenge_result")
	await settle_layout()
	check(text("ChallengeResultKit")=="通用射击","retired carried equipment maps to the standard free kit")
	press("RetryBossChallenge")
	check(challenge.active and challenge.kit=="standard","legacy retry enters with the standard free kit")
	game.abandon_raid()
	await test_retry_save()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("BOSS_CHALLENGE_RESULT %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func test_retry_save() -> void:
	var challenge = game.boss_challenge_run
	var rewards := quantity(Rules.reward_item("frost",0))
	var history_count: int=game.expedition.history.size()
	check(game.start_boss_challenge("frost",0,"standard"),"enter before simulating unavailable save")
	var path: String=game.save_path
	var blocked_parent := profile_dir.path_join("save-blocker")
	var blocker := FileAccess.open(blocked_parent,FileAccess.WRITE)
	blocker.close()
	game.save_path=blocked_parent.path_join("profile.json")
	game._hit_enemy(challenge.target,Rules.HEALTH[0])
	await process_frame
	check(find_control("SaveBossChallengeResult")!=null and find_control("RetryBossChallenge")==null,"show save retry before rematch")
	game.save_path=path
	press("SaveBossChallengeResult")
	await settle_layout()
	check(challenge.current_result().saved and find_control("SaveBossChallengeResult")==null,"save retry marks result saved")
	check(game.load_game() and game.expedition.has_boss_reward("frost",0),"reward and receipt are saved together")
	check(quantity(Rules.reward_item("frost",0))==rewards+1 and game.expedition.history.size()==history_count,"retry preserves raid history and saves the reward once")

func check_layout() -> void:
	for dimensions in [Vector2i(1024,768),Vector2i(1440,810),Vector2i(3840,2160)]:
		root.content_scale_size=dimensions
		game.hud.rebuild_current_panel()
		await settle_layout()
		var viewport := root.get_visible_rect().grow(1.0)
		for id in ["ChallengeResultTitle","ChallengeResultPortrait","RetryBossChallenge","BackToBossChallenges"]:
			var control := find_control(id)
			check(control!=null and viewport.encloses(control.get_global_rect()),"%s fits in %s"%[id,dimensions])

func settle_layout() -> void:
	for index in range(4):
		game.hud.refresh(.18)
		await process_frame

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless" or capture_dir.is_empty():return
	root.size=Vector2i(1280,800)
	root.content_scale_size=Vector2i(1440,900)
	game.hud.rebuild_current_panel()
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle_layout()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))

func find_control(id: String) -> Control:
	return game.hud.modal_body.find_child(id,true,false) as Control

func text(id: String) -> String:
	var label := find_control(id) as Label
	return label.text if label!=null else ""

func press(id: String) -> void:
	var button := find_control(id) as Button
	check(button!=null and not button.disabled,"button is enabled: "+id)
	if button!=null and not button.disabled:button.pressed.emit()

func quantity(id: String) -> int:
	var amount := 0
	for item in game.expedition.warehouse:
		if item.id==id:amount+=int(item.qty)
	return amount

func check(ok: bool, detail: String) -> void:
	checks+=1
	if ok:return
	failures+=1
	push_error(detail)
