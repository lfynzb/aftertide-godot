extends SceneTree

var game
var checks := 0
var failures: Array[String] = []
var output := ""

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func wait_for_ui(count: int = 4) -> void:
	for index in count:
		game.hud.refresh(.1)
		await process_frame

func find_control(id: String) -> Control:
	return game.hud.modal.find_child(id, true, false) as Control

func click(id: String) -> void:
	var button := find_control(id) as Button
	check(is_instance_valid(button) and not button.disabled, "Enabled button: " + id)
	if is_instance_valid(button) and not button.disabled:
		button.pressed.emit()
	await wait_for_ui()

func check_layout(id: String) -> void:
	var stage := find_control("DeploymentStage")
	var control := find_control(id)
	if stage == null or control == null:
		check(false, "Missing " + id)
		return
	var bounds := stage.get_global_rect().intersection(game.hud.get_viewport().get_visible_rect())
	check(bounds.grow(2).encloses(control.get_global_rect()), "Visible " + id + " at " + str(root.size) + " | " + str(control.get_global_rect()) + " in " + str(bounds))

func check_art(zone: String, expected: Texture2D = null) -> Texture2D:
	var backdrop := find_control("DeploymentBackdrop") as TextureRect
	var matching: bool = backdrop != null and backdrop.get_meta("zone", "") == zone and backdrop.texture.resource_path.ends_with("/" + zone + ".webp")
	check(matching, "Regional artwork: " + zone)
	if expected != null:
		check(backdrop != null and backdrop.texture == expected, "Selected background is the same texture across stages")
	return backdrop.texture if backdrop != null else null

func capture(file_name: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(file_name + ".png"))

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		output = arguments[0]
		DirAccess.make_dir_recursive_absolute(output)
	var save_folder := "/tmp/homeward-deployment-test-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(save_folder)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = save_folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.audio.set_process(false)
	check(game.start_profile(1, false, "部署验收").is_empty(), "Independent profile")
	game.expedition.credits = 6000000
	game.buy_loadout("blue_3")
	check(not game.state.get_equipped("weapon").is_empty() and game.state.get_equipped("secondary").is_empty(), "Deployment quick kit supplies one weapon")
	game.hud.base_ui.navigate("deploy")
	await wait_for_ui()
	check(find_control("CoopSolo") == null, "No redundant action-mode row")
	check(find_control("BaseNav_loadout")==null and find_control("LoadoutContinue")!=null, "Prepare before choosing a destination")
	await click("LoadoutContinue")
	var original_funds: int = game.expedition.credits
	for zone: String in RaidCatalog.maps():
		await click("MapPreview_" + zone)
		check_art(zone)
		check(game.hud.base_ui.deploy_zone.is_empty() and game.expedition.credits == original_funds, "Preview does not commit or charge")

	for dimensions: Vector2i in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1440,900)]:
		root.size = dimensions
		game.hud.base_ui.navigate("deploy")
		await wait_for_ui()
		check_layout("LoadoutContinue")
		if dimensions == Vector2i(1440,900):
			await capture("00-deployment-loadout")
		await click("LoadoutContinue")
		await click("MapPreview_heaven")
		var chosen := check_art("heaven")
		check_layout("ConfirmDestination")
		if dimensions == Vector2i(1440,900):
			await capture("01-deployment-map")
		await click("ConfirmDestination")
		check_art("heaven", chosen)
		check_layout("ConfirmOperator")
		var monkey := find_control("Operator_monkey") as Button
		var neighbor := find_control("Operator_dualgun") as Button
		var idle_width := monkey.size.x
		var idle_neighbor := neighbor.size.x
		monkey.mouse_entered.emit()
		await create_timer(.25).timeout
		check(monkey.size.x > idle_width and neighbor.size.x < idle_neighbor, "Operator hover expands the card and reflows the adjacent cards")
		if dimensions == Vector2i(1440,900):
			await capture("02-deployment-operator")
		monkey.mouse_exited.emit()
		await create_timer(.25).timeout
		check(absf(monkey.size.x - idle_width) < 2.0 and absf(neighbor.size.x - idle_neighbor) < 2.0, "Operator hover restores the original layout")
		await click("Operator_monkey")
		check(game.operators.selected_id == "monkey", "Operator selection applies")
		await click("ConfirmOperator")
		check_art("heaven", chosen)
		check_layout("ConfirmDeploymentTier")
		var rail := find_control("DeploymentTierRail")
		var docked: float = rail.global_position.x
		var max_rank := RaidCatalog.MAX_NO_RETURN_DEPTH
		var unlocked := max_rank - 1 if dimensions == Vector2i(1024,768) else (2 if dimensions == Vector2i(1280,720) else max_rank)
		game.expedition.no_return_map_ranks.heaven = unlocked
		await click("DeploymentTier_no_return")
		await create_timer(.32).timeout
		var ranks := find_control("NoReturnRankReveal")
		check(ranks.visible and ranks.size.x>=300 and rail.global_position.x<docked-100,"Picking No Return slides the difficulty list left to make room")
		for depth in range(max_rank + 1):
			var rank := find_control("NoReturnDepth_%d"%depth) as Button
			check(is_instance_valid(rank) and rank.disabled==(depth>unlocked),"Rank %d reflects the profile unlock"%depth)
			check_layout("NoReturnDepth_%d"%depth)
			check(rank != null and ranks.get_global_rect().grow(2).encloses(rank.get_global_rect()),"Rank %d is fully visible within its slide panel"%depth)
		var far_rank := find_control("NoReturnDepth_%d"%max_rank)
		var previous_rank := find_control("NoReturnDepth_%d"%(max_rank-1))
		check(far_rank.get_parent() == previous_rank.get_parent(),"Ranks 9 and 10 share the second animated row")
		var first_rank := find_control("NoReturnDepth_%d"%(unlocked-1))
		var second_rank := find_control("NoReturnDepth_%d"%unlocked)
		var base_width: float = second_rank.size.x
		var sibling_width: float = first_rank.size.x
		second_rank.mouse_entered.emit()
		await create_timer(.22).timeout
		check(second_rank.size.x>base_width and first_rank.size.x<sibling_width,"Hovered No Return rank widens as its neighbor gives way")
		second_rank.mouse_exited.emit()
		await create_timer(.22).timeout
		if unlocked < max_rank:
			game.hud.base_ui._select_no_return_depth(max_rank)
			check(game.hud.base_ui._selected_raid_depth("no_return")==0,"A locked rank cannot bypass the profile requirement")
		var armor := find_control("NoReturnArmorBonus") as Label
		check(is_instance_valid(armor) and not armor.is_visible_in_tree(),"Standard difficulty has no extra armor line")
		if unlocked == max_rank - 1:
			for rank in range(5, unlocked):
				await click("NoReturnDepth_%d"%rank)
				var bonus := RaidCatalog.enemy_bonus_armor_points("boss",rank)
				check(armor.is_visible_in_tree() == (bonus > 0.0),"Rank %d armor visibility matches its tuning"%rank)
				if bonus > 0.0:
					check(armor.text.contains("首领 +%d"%roundi(bonus)),"Rank %d shows its additional armor points"%rank)
		await click("NoReturnDepth_%d"%unlocked)
		check(game.hud.base_ui._selected_raid_depth("no_return")==unlocked,"Selecting a rank stays inline and selects the correct deployment depth")
		check(armor.is_visible_in_tree() and armor.text.contains("首领 +%d"%RaidCatalog.enemy_bonus_armor_points("boss",unlocked)),"Each unlocked rank shows its additional armor")
		check_layout("NoReturnArmorBonus")
		check(ranks.get_global_rect().grow(2).encloses(armor.get_global_rect()),"Armor line fits below combat stats within the rank panel")
		if unlocked>=6:
			var effect: Label = game.hud.base_ui.deployment_difficulty_controls.effect
			var bonus := RaidCatalog.rainbow_route_depth_bonus("heaven","no_return",unlocked)
			check(effect.text.contains("%s 个百分点"%String.num(bonus*100.0,2)), "Top rank shows the chosen map's rainbow drop bonus")
		if dimensions == Vector2i(1024,768):
			await capture("03-deployment-no-return-4x3")
		if dimensions == Vector2i(1440,900):
			await capture("03-deployment-no-return")
		await click("DeploymentTier_despair")
		await create_timer(.32).timeout
		check(not ranks.visible and absf(rail.global_position.x-docked)<2.0,"Changing back slides the rail to its initial location")
		if dimensions == Vector2i(1440,900):
			await capture("03-deployment-risk")
			await click("DeploymentTier_no_return")
			await create_timer(.32).timeout
		await click("ConfirmDeploymentTier")
		check_art("heaven", chosen)
		check_layout("ConfirmRaidInsurance")
		check(find_control("InsuranceCard_super") != null,"Super insurance card is present")
		var selection := find_control("InsuranceSelection")
		var stage := find_control("DeploymentStage")
		check(selection.get_global_rect().get_center().distance_to(stage.get_global_rect().get_center())<8.0,"Insurance options are centered in the deployment stage")
		var coins_card := find_control("InsuranceCard_coins")
		var neighbor_card := find_control("InsuranceCard_none")
		var coins_width := coins_card.size.x
		var neighbor_width := neighbor_card.size.x
		coins_card.mouse_entered.emit()
		await create_timer(.25).timeout
		check(coins_card.size.x>coins_width and neighbor_card.size.x<neighbor_width,"The hovered insurance card reallocates space within its row")
		coins_card.mouse_exited.emit()
		await create_timer(.25).timeout
		check(absf(coins_card.size.x-coins_width)<2.0,"Insurance cards return to their normal widths")
		await click("SelectInsurance_coins")
		check(game.hud.base_ui.selected_insurance=="coins" and game.expedition.credits==original_funds,"Selecting insurance is free until deployment")
		if dimensions == Vector2i(1440,900):
			await capture("05-deployment-insurance")
		await click("ConfirmRaidInsurance")
		check_art("heaven", chosen)
		check_layout("ConfirmRaidDeployment")
		if dimensions == Vector2i(1440,900):
			await capture("06-deployment-confirm")

	check(not game.in_raid and game.expedition.credits == original_funds, "Planning does not charge an entry fee")
	var tier: String = game.hud.base_ui._selected_tier("heaven")
	var fee: int = RaidCatalog.entry_fee("heaven", tier)
	var premium := floori(float(game.state.carried_value())*.1)
	await click("ConfirmRaidDeployment")
	check(game.in_raid and game.world.zone_id == "heaven" and game.raid_tier == tier, "Confirmation launches the chosen territory and difficulty")
	check(game.raid_depth==10,"Final confirmation launches No Return rank 10")
	check(game.expedition.credits == original_funds - fee - premium, "Final confirmation charges the fee and insurance once")
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	await process_frame
	print("DEPLOYMENT_WORKFLOW %d checks / %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
