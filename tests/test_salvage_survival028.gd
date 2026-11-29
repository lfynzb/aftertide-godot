extends SceneTree

const Sim := preload("res://scripts/salvage_survival_sim.gd")
const Cards := preload("res://scripts/salvage_survival_cards.gd")
const Records := preload("res://scripts/salvage_survival_records.gd")
const DT := 1.0 / 30.0

var failures := 0
var checks := 0

func _initialize() -> void:
	_test.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _test() -> void:
	_test_cards()
	_test_build_progression()
	_test_skill_casts()
	_test_claw_morphs()
	_test_polar_post()
	_test_roster()
	_test_record_storage()
	for pet: String in Sim.ROLES:
		_play_run(pet, 0)
	await _test_entry()
	print("SALVAGE_SURVIVAL_028 %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_cards() -> void:
	_check(Cards.COMMON.size() == 10, "ten shared card types")
	_check(Cards.OFFER_COUNT == 3, "upgrades offer exactly three choices")
	for rank in range(1, 9):
		var expected_quality: String = ["white", "blue", "blue", "blue", "purple", "purple", "gold", "gold"][rank - 1]
		_check(Cards.rank_quality(rank) == expected_quality and Cards.rank_quality(rank, true) == "red", "rank %d shows the correct numeric or mechanic frame" % rank)
	var rng := RandomNumberGenerator.new()
	rng.seed = 328
	for pet: String in Sim.ROLES:
		var families := Cards.families(pet)
		_check(families.size() == 5, "%s has five skill families" % pet)
		for family: String in families:
			var names := {}
			for rank in range(1, 9):
				var data := Cards.skill_at(pet, family, rank)
				if not data.is_empty():names[data.name] = true
			_check(names.size() == 8 and Cards.skill_at(pet, family, 9).is_empty(), "%s has eight distinct ranks" % family)
		for slots in range(4):
			var equipped := {}
			for index in slots:
				equipped[families.keys()[index]] = 8 if index == 1 else 3
			var valid := true
			for _draw in range(48):
				var offered := Cards.offers(pet, equipped, {}, rng)
				var ids := {}
				var has_activation := false
				for card in offered:
					ids[card.id] = true
					has_activation = has_activation or card.kind == "activate"
					if card.kind == "upgrade":valid = valid and card.rank == int(equipped.get(card.skill, 8)) + 1 and card.rank <= 8
					valid = valid and (card.quality == "red") == bool(card.get("morph", false))
					if card.kind == "common":valid = valid and card.quality == "white"
				valid = valid and ids.size() == 3 and has_activation == (slots < 3)
			_check(valid, "%s offers three unique eligible cards with %s occupied slots" % [pet, slots])
	var preview := Cards.offers("corgi", {"corgi_dash": 7, "corgi_orbit": 8, "corgi_bell": 8}, {}, rng)
	_check(preview[0].id == "corgi_dash:8" and preview[0].quality == "red", "double claw is offered with the mechanic frame")

func _test_build_progression() -> void:
	var run := Sim.new()
	run.start("octopus", 0, 328)
	var skill: String = run.offers[0].skill
	for rank in range(1, 9):
		var id := "%s:%d" % [skill, rank]
		_check(run.select_card(id) and run.skills.get(skill) == rank, "a player can deliberately advance one skill to rank %d" % rank)
		run.wave_left = 0.0
		run.tick(DT, Vector2.ZERO)
	for _slot in range(2):
		var activation := run.offers.filter(func(card): return card.kind == "activate")
		var selected := not activation.is_empty() and run.select_card(activation[0].id)
		_check(selected, "activation is offered until all three slots are occupied")
		if not selected:
			break
		run.wave_left = 0.0
		run.tick(DT, Vector2.ZERO)
	_check(run.skills.size() == 3 and run.skills.get(skill) == 8, "a live run supports one mastered skill and all three equipped slots")
	_check(run.offers.all(func(card): return card.kind != "activate"), "no fourth skill can activate once the tray is full")

func _test_skill_casts() -> void:
	for pet: String in Sim.ROLES:
		for skill: String in Cards.families(pet):
			for rank in [1, 8]:
				var run := _with_skill(pet, skill, rank)
				run.spawn("brute", run.player + Vector2(77, -30))
				run.tick(DT, Vector2.ZERO)
				_check("skill" in run.cues, "%s rank %d casts in live combat" % [skill, rank])

func _with_skill(pet: String, skill: String, rank: int) -> Sim:
	var run := Sim.new()
	run.start(pet, 0, 329)
	var card := Cards.skill_at(pet, skill, rank)
	card.merge({"kind": "activate" if rank == 1 else "upgrade", "skill": skill, "rank": rank, "id": "%s:%d" % [skill, rank]})
	run.offers.assign([card])
	_check(run.select_card(card.id), "%s rank %d enters the skill slot" % [skill, rank])
	run.fire_cooldown = 10.0
	run.spawn_in = 10.0
	return run

func _test_claw_morphs() -> void:
	var displacements: Array[float] = []
	for rank in [3, 4, 6]:
		var run := _with_skill("corgi", "corgi_dash", rank)
		var directly_ahead := run.player + Vector2(135, 0)
		run.spawn("brute", directly_ahead)
		run.spawn("brute", run.player + Vector2(170, 55))
		run.tick(DT, Vector2.ZERO)
		displacements.append(float(run.enemies[0].pos.x) - directly_ahead.x)
		var side_enemy := run.enemies[1]
		_check((side_enemy.health < side_enemy.max_health) == (rank == 6), "doubled claw width changes real impact coverage")
	_check(displacements[1] > displacements[0] + 20.0, "claw morph substantially increases knockback")
	var run := _with_skill("corgi", "corgi_dash", 8)
	run.spawn("boss", run.player + Vector2(160, 0))
	run.tick(DT, Vector2.ZERO)
	var after_first: float = run.enemies[0].health
	for step in 6:
		run.tick(DT, Vector2.ZERO)
	var after_second: float = run.enemies[0].health
	_check(absf(after_first - after_second - (31.0 * 0.72)) < 0.01, "delayed second claw lands at its displayed damage")
	_check(run.visuals.any(func(effect): return effect.get("flavor") == "corgi_dash_echo"), "second claw emits separate effect")

func _test_polar_post() -> void:
	var art := preload("res://scripts/salvage_survival_ui_art.gd")
	var seen_regions := {}
	for pet in ["penguin","moon_rabbit"]:
		for id: String in Cards.families(pet):
			var picture: AtlasTexture = art.illustration(id)
			_check(not seen_regions.has(picture.region), "%s has its own full-size illustration" % id)
			seen_regions[picture.region] = true
			for rank in [1,4,8]:
				var run := _with_skill(pet,id,rank)
				run.spawn("brute",run.player + Vector2(90,0))
				var targets := run._near_targets(run.player,500,1)
				var stats := Cards.skill_at(pet,id,rank)
				run._cast_skill(id,stats,targets)
				var count: int = stats.count
				if id in ["penguin_floe","rabbit_stamp"]:
					_check(run._zones.size() == count * (2 if rank >= 4 else 1),"%s creates the indicated traps and secondary pulses" % id)
				else:
					_check(run.bullets.size() == count,"%s casts %d active projectiles" % [id,count])
				if id == "rabbit_crescent":
					_check(run.bullets[0].has("return_distance") == (rank >= 4),"return flight starts with the relevant mechanism card")
					if rank >= 4:
						run.bullets[0].range = .01
						var previous:Vector2 = run.bullets[0].dir
						run._tick_bullets(.01)
						_check(run.bullets[0].dir.dot(previous) < -.99 and not run.bullets[0].has("return_distance"),"crescent actually reverses and returns just once")

func _test_roster() -> void:
	_check(Sim.ROLES.keys() == ["corgi", "wisp", "drake", "octopus", "penguin", "moon_rabbit"], "both new pets join the playable roster")
	_check(Sim.WAVE_LENGTHS.size() == 20 and Sim.DIFFICULTIES.size() == 6, "twenty floors and six difficulties")
	var run := Sim.new()
	_check(not run.start("otter", 0) and not run.start("corgi", 6), "locked pets and invalid difficulties rejected")
	var prior := Sim.roster_for_wave(10)
	for floor_number in range(11, 21):
		var roster := Sim.roster_for_wave(floor_number)
		var introduced := roster.filter(func(id): return id not in prior)
		_check(introduced.size() == 1 and introduced[0] == Sim.DEEP_VARIANTS[floor_number - 11], "floor %d introduces its deep variant" % floor_number)
		_check(roster.size() == prior.size() + 1, "earlier enemies stay in the floor %d roster" % floor_number)
		prior = roster
	run.start("corgi", 5, 812)
	_check(run.difficulty == 5 and run.phase == "upgrade" and run.wave == 1, "highest difficulty starts at the first skill selection")
	_check(not run.select_card("not-offered:1") and run.level == 0, "invalid card cannot consume the first level")
	run.select_card(run.offers[0].id)
	run.health = 1.0
	run.spawn("brute", run.player)
	run.tick(DT, Vector2.ZERO)
	_check(run.phase == "defeat", "enemy contact can end a run")
	run.start("wisp", 0, 812)
	_check(run.phase == "upgrade" and run.level == 0 and run.skills.is_empty() and run.kills == 0, "retry constructs a fresh pet run")

func _test_record_storage() -> void:
	var directory := _sandbox_directory("records")
	var records := Records.new()
	records.load_from(directory)
	_check(records.get_pet("corgi").floor == 0, "blank corgi record")
	_check(not records.record_run({"role_id": "corgi", "phase": "upgrade"}), "non-terminal run does not create a record")
	_check(records.record_run({"role_id": "corgi", "phase": "defeat", "wave": 7, "difficulty": 5, "elapsed": 120.0}), "defeat saves passed floor")
	_check(records.get_pet("corgi").floor == 6 and not records.get_pet("corgi").cleared, "unfinished floor credited correctly")
	for result: Vector2 in [Vector2(3, 550), Vector2(2, 500), Vector2(3, 540), Vector2(3, 545)]:
		records.record_run({"role_id": "corgi", "phase": "victory", "wave": 20, "difficulty": int(result.x), "elapsed": result.y})
	var reopened := Records.new()
	reopened.load_from(directory)
	_check(reopened.get_pet("corgi") == {"floor": 20, "cleared": true, "difficulty": 3, "time": 540.0}, "highest difficulty and fastest clear at that difficulty persist")
	_check(reopened.get_pet("wisp").floor == 0, "records are per pet")
	var original := FileAccess.get_file_as_bytes(directory.path_join(Records.FILE_NAME))
	var imported_dir := _sandbox_directory("migrated")
	reopened.load_from(imported_dir, PackedStringArray([directory]))
	_check(reopened.get_pet("corgi").time == 540.0, "eligible old record imported")
	_check(reopened.record_run({"role_id": "octopus", "phase": "defeat", "wave": 8}), "new pet receives a separate record")
	_check(FileAccess.get_file_as_bytes(directory.path_join(Records.FILE_NAME)) == original, "import and new runs leave the old record file byte-for-byte")
	reopened.load_from(imported_dir, PackedStringArray([directory]))
	_check(reopened.get_pet("octopus").floor == 7, "legacy records never replace a current record file")
	var transaction := directory.path_join(Records.FILE_NAME) + ".save40.transaction"
	var marker := FileAccess.open(transaction, FileAccess.WRITE)
	marker.store_string("unresolved")
	marker.close()
	reopened.load_from(_sandbox_directory("blocked"), PackedStringArray([directory]))
	_check(reopened.get_pet("corgi").floor == 0 and FileAccess.file_exists(transaction), "interrupted legacy record is untouched")

func _play_run(pet: String, difficulty: int) -> void:
	var run := Sim.new()
	run.start(pet, difficulty, 328)
	var floor_reached := 0
	var route_marker := 0
	var preferred: Array = {
		"corgi": ["corgi_biscuit", "corgi_bell", "corgi_bark"],
		"wisp": ["wisp_ember", "wisp_chain", "wisp_lantern"],
		"drake": ["drake_comet", "drake_meteor", "drake_halo"],
		"penguin": ["penguin_snow","penguin_floe","penguin_hail"],
		"moon_rabbit": ["rabbit_stamp","rabbit_letter","rabbit_star"],
		"octopus": ["octopus_bubble", "octopus_net", "octopus_tentacle"],
	}[pet]
	var route := [Vector2(890, 159), Vector2(1001, 350), Vector2(860, 536), Vector2(444, 532), Vector2(164, 440), Vector2(168, 215), Vector2(431, 142)]
	var frames := 0
	while run.phase in ["wave", "upgrade"] and frames < 30 * 900:
		frames += 1
		if run.phase == "upgrade":
			var picked: Dictionary = run.offers[0]
			var best := -INF
			for card in run.offers:
				var score := 0.0
				if card.kind != "common":
					var preference := preferred.find(card.skill)
					score = 30.0 if preference < 0 else 85.0 - float(preference) * 10.0
					if card.kind == "activate" and preference >= 0:score += 40.0
				else:
					score = 18.0 if card.skill not in ["vitality", "guard", "regen", "skill_power", "skill_haste"] else 51.0
				if score > best:
					best = score
					picked = card
			_check(run.select_card(picked.id) and run.level == run.wave, "%s selected a card at level %d" % [pet, run.wave])
			if run.wave > 10:
				var new_variant: String = Sim.DEEP_VARIANTS[run.wave - 11]
				_check(run.enemies.any(func(enemy): return enemy.kind == new_variant), "%s actually spawns at floor %d" % [new_variant, run.wave])
			continue
		if floor_reached != run.wave:
			floor_reached = run.wave
			route_marker = 0
		if run.player.distance_to(route[route_marker]) < 40.0:route_marker = (route_marker + 1) % route.size()
		run.tick(DT, _drive(run, route[route_marker]))
	print("SALVAGE_PET_PLAYTHROUGH %s / %d  %s floor %d, level %d, %d HP, %d kills, %.1f sec" % [pet, difficulty, run.phase, run.wave, run.level, ceili(run.health), run.kills, run.elapsed])
	_check(run.phase == "victory" and run.level == 20 and not run.boss_alive, "%s clears all twenty floors and defeats the boss" % pet)
	_check(not run.skills.is_empty() and run.skills.size() <= 3, "%s completes the run within the skill slot limit" % pet)

func _drive(run: Sim, target: Vector2) -> Vector2:
	var goal := run.player.direction_to(target)
	var best := Vector2.ZERO
	var best_score := -INF
	for index in 12:
		var direction := goal.rotated(index * TAU / 12.0)
		var at := run.player + direction * run.speed * 0.33
		if not Sim.BOUNDS.grow(-22.0).has_point(at):continue
		var score := goal.dot(direction) * 25.0
		var nearest := INF
		for enemy in run.enemies:
			var distance := at.distance_to(enemy.pos)
			nearest = minf(nearest, distance)
			score -= maxf(0.0, 91.0 - distance) * 0.59
			if enemy.kind == "boss" and run.wave_left < 15.0:
				score -= maxf(0.0, distance - (run.reach - 8)) * 0.36
		for bullet in run.bullets:
			if not bullet.hostile:continue
			for moment: float in [0.10, 0.21, 0.34]:
				var player_future := run.player + direction * run.speed * moment
				var bullet_future: Vector2 = bullet.pos + Vector2(bullet.dir) * float(bullet.speed) * moment
				score -= maxf(0.0, 43.0 - player_future.distance_to(bullet_future)) * 1.3
		for drop in run.salvage:
			score += maxf(0.0, 118.0 - at.distance_to(drop.pos)) * 0.12
		if run.role_id == "corgi" and nearest < run.reach and nearest > 52.0:
			score += 13.0
		if score > best_score:
			best_score = score
			best = direction
	return best

func _test_entry() -> void:
	var game = load("res://main.tscn").instantiate()
	game.save_directory_override = _sandbox_directory("live")
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	_check(game.start_profile(1, false, "肉鸽隔离验收").is_empty(), "temporary extraction save")
	game.show_mode_menu()
	game.hud.open_menu_page("modes")
	await process_frame
	var entry = game.hud.find_child("Mode_rogue", true, false)
	_check(is_instance_valid(entry) and not entry.disabled, "roguelite accessible from mode selection")
	if not is_instance_valid(entry):
		game.queue_free()
		return
	var before := FileAccess.get_file_as_string(game.save_path)
	var state: Dictionary = game.state.serialize()
	var expedition: Dictionary = game.expedition.serialize()
	entry.pressed.emit()
	await process_frame
	_check(is_instance_valid(game.salvage_survival) and not game.hud.visible, "opening mode hides career UI")
	var mode = game.salvage_survival.get_node("SalvageSurvival")
	_check(mode.screen == "roster", "opens pet roster first")
	var locked = mode.find_child("SurvivalPet_otter", true, false)
	_check(is_instance_valid(locked) and locked.disabled and locked.has_node("Lock"), "locked pets are visible with a lock")
	for id in ["drake", "octopus", "penguin", "moon_rabbit"]:
		var launched = mode.find_child("SurvivalPet_" + id, true, false)
		_check(is_instance_valid(launched) and not launched.disabled, "%s has a selectable portrait" % id)
	var pet = mode.find_child("SurvivalPet_wisp", true, false)
	pet.pressed.emit()
	_check(mode.screen == "roster", "choosing a pet keeps the roster open")
	_press(mode, "SurvivalToDifficulty")
	await process_frame
	_check(mode.screen == "difficulty", "difficulty has its own screen")
	_press(mode, "SurvivalDifficulty_1")
	_press(mode, "SurvivalStartRun")
	await process_frame
	_check(mode.screen == "upgrade" and mode.run.role_id == "wisp" and mode.run.difficulty == 1, "selected pet and difficulty reach level one")
	var candidates := {}
	for offer: Dictionary in mode.run.offers:
		candidates[offer.id] = offer.quality
	for option in range(3):
		var card = mode.find_child("SurvivalCard_" + str(option), true, false)
		var id := str(card.get_meta("card_id", "")) if is_instance_valid(card) else ""
		_check(candidates.has(id) and card.get_meta("card_quality", "") == candidates[id], "offered upgrade card %d displays the correct border tier" % option)
		candidates.erase(id)
	_check(candidates.is_empty(), "the overlay represents each live choice once")
	_check(mode.find_child("SurvivalCard_3", true, false) == null, "the live upgrade overlay shows exactly three cards")
	for slot in range(3):
		_check(is_instance_valid(mode.find_child("SurvivalSlot_" + str(slot), true, false)), "slot %d is visible" % slot)
	var first_skill: String = mode.run.offers[0].skill
	_press(mode, "SurvivalCard_0")
	await process_frame
	_check(mode.screen == "battle" and mode.field.visible and mode.run.phase == "wave" and mode.run.level == 1, "selecting one card advances one level and starts live pet combat")
	for index in range(3):
		var slot = mode.find_child("SurvivalBattleSlot_" + str(index), true, false)
		_check(is_instance_valid(slot), "skill slot %d is also visible during combat" % index)
		if index == 0 and is_instance_valid(slot):
			_check(slot.get_meta("skill_id", "") == first_skill and slot.get_meta("skill_rank", 0) == 1, "combat slot shows the just-selected skill with one pick")
	_press(mode, "SurvivalPause")
	var elapsed: float = mode.run.elapsed
	await physics_frame
	await physics_frame
	_check(mode.screen == "pause" and is_equal_approx(mode.run.elapsed, elapsed), "pause freezes combat time")
	_press(mode, "SurvivalResume")
	mode.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	_check(mode.screen == "pause", "losing window focus pauses at the next safe frame")
	_press(mode, "SurvivalResume")
	mode.run.wave = 7
	mode.run.health = 1.0
	mode.run.spawn("brute", mode.run.player)
	await physics_frame
	await physics_frame
	_check(mode.screen == "result", "losing combat opens the result screen")
	var reopened := Records.new()
	reopened.load_from(game.save_directory_override)
	_check(reopened.get_pet("wisp").floor == 6, "ending a live run persists the selected pet's record")
	_press(mode, "SurvivalRetry")
	await process_frame
	_check(mode.screen == "upgrade" and mode.run.wave == 1 and mode.run.difficulty == 1, "retry preserves selected difficulty and starts a fresh build")
	mode._close()
	await process_frame
	_check(not is_instance_valid(game.salvage_survival) and game.hud.visible and game.hud.menu_page == "modes", "leaving returns to mode selection")
	_check(before == FileAccess.get_file_as_string(game.save_path), "normal save file is unchanged")
	_check(state == game.state.serialize() and expedition == game.expedition.serialize(), "normal state remains isolated")
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.audio.set_process(false)
	game.queue_free()
	await create_timer(0.10).timeout

func _sandbox_directory(suffix: String) -> String:
	var base := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--profile="):
			base = argument.trim_prefix("--profile=")
	return base.path_join("aftertide-rogue-%d-%s" % [OS.get_process_id(), suffix])

func _press(mode: Node, button_name: String) -> void:
	var button = mode.find_child(button_name, true, false)
	_check(is_instance_valid(button) and not button.disabled, "%s is enabled" % button_name)
	if is_instance_valid(button) and not button.disabled:
		button.pressed.emit()
