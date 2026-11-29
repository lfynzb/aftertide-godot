extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	var folder := "/tmp/homeward-raid-layout-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.tutorial.set_process(false)
	await process_frame

	game.start_mode("extraction", false)
	if game.hud.panel_name == "training_offer":
		game.hud.answer_training_offer(false)
	game.deploy_raid("dam", "normal")
	check(game.in_raid and game.world.raid_layout_version == IslandWorld.EastAnnex.VERSION, "A new raid uses the new layout.")
	var station: Dictionary = IslandWorld.EastAnnex.next_object(game.world)
	game.player_pos = station.pos
	game._update_interaction()
	check(game.interaction_hint.contains("校准三座浮标"), "The existing interact key identifies the east-bank meter.")
	game._interact()
	check(station.looted and IslandWorld.EastAnnex.next_step(game.world)==1, "Using the actual meter advances the field survey.")
	check(game.load_game() and IslandWorld.EastAnnex.next_step(game.world)==1 and game.world.get_map_data().pois.any(func(p):return p.get("id","")=="dam_plan_check_1"), "Reload retains the reading and maps the next station.")
	# A playable point on the former diagonal deck below Tide Observatory (v4).
	var retired_deck := Vector2(4759, 2884)
	check(IslandWorld.EastAnnex.over_gap(game.world.annex_terrain, retired_deck), "Former roadside deck now lies in the river.")
	game.player_pos = retired_deck
	game.world.add_loot_bag("test_retired_deck_bag", retired_deck, [{"id":"bandage", "qty":2}])
	game._add_drop(retired_deck, "cloth", 3)
	check(game.save_game(false) and game.load_game(), "Read a v4 action saved on a retired deck.")
	var local_landing: Vector2 = game.player_pos
	var bag: Dictionary = game.world.get_object("test_retired_deck_bag")
	check(game.world.is_walkable(local_landing,12) and local_landing.distance_to(retired_deck)<180, "The player resumes on the adjacent shore.")
	check(bag.get("pos")==local_landing and bag.contents[0].qty==2, "The saved loot bag and its inventory reach the same shore.")
	check(game.drops.any(func(item): return item.pos==local_landing and item.id=="cloth" and item.qty==3), "Loose items on the old deck can still be picked up.")
	check(game.save_game(false) and game.load_game() and game.player_pos==local_landing, "The recovered landing remains stable on subsequent loads.")
	game.world.raid_layout_version = 1
	game.world.generate_zone("dam", game.world_seed)
	game._restore_zone({})
	game._build_navigation()
	game._refresh_extraction_points()
	var old_spawn: Vector2 = game.world.spawn_position
	var old_exit_id: String = game.extraction_target_id
	var old_exit: Vector2 = game.extraction_point
	var containers: Array = game.world.objects.filter(func(object): return object.type == "crate")
	check(not containers.is_empty(), "The legacy map has searchable containers.")
	var box: Dictionary = containers[0]
	var identifier := str(box.id)
	var old_position: Vector2 = box.pos
	box.contents = []
	box.searched = true
	game.world.mark_looted(identifier)
	var wallet: int = game.expedition.credits
	var equipment: Dictionary = game.state.equipped.duplicate()
	game.raid_elapsed = 89.5
	check(game.save_game(false), "A copied legacy raid can save.")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	data.raid.erase("layout_version")
	check(game.save_io.write_json(game.save_path, data), "The no-version fixture was written.")

	check(game.load_game() and game.world.raid_layout_version == 1, "Old active saves choose the legacy layout.")
	var restored: Dictionary = game._find_object(identifier)
	check(restored.get("pos") == old_position and restored.get("looted", false) and restored.get("contents") == [], "An open legacy container keeps its location and empty inventory.")
	check(game.player_pos == old_spawn and game.extraction_point == old_exit and game.extraction_target_id == old_exit_id, "Player and extraction coordinates survive readback.")
	check(game.raid_elapsed == 89.5 and game.expedition.credits == wallet and game.state.equipped == equipment, "Timer, wallet, and gear survive readback.")
	check(game.save_game(false) and game.load_game() and game.world.raid_layout_version == 1, "Saving again keeps the legacy layout for the whole raid.")
	var prior: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	prior.raid.layout_version=2
	prior.raid.erase("contract")
	check(game.save_io.write_json(game.save_path,prior) and game.load_game() and game.world.raid_layout_version==2 and game.raid_contract_view().is_empty(),"Active 0.3.1 raids retain layout 2 without a synthetic field job.")
	prior.raid.layout_version=3
	check(game.save_io.write_json(game.save_path,prior) and game.load_game() and game.world.raid_layout_version==3 and game.world.annex_terrain.is_empty(),"An active 0.5.9 sortie retains the v3 map.")
	game._finish_extraction()
	check(not game.in_raid and game.expedition.history.size() == 1, "Legacy extraction awards a single history record.")
	game.deploy_raid("dam", "normal")
	check(game.in_raid and game.world.raid_layout_version == IslandWorld.EastAnnex.VERSION, "The next deployment uses the new layout.")
	check(game.load_game() and game.world.raid_layout_version == IslandWorld.EastAnnex.VERSION, "An active new layout is stored and restored.")
	var current_raid_number: int = game.raid_number
	var reachable_box: Dictionary = {}
	var crates: Array = game.world.objects.filter(func(object): return object.type == "crate")
	var spawn: Vector2 = game.player_pos
	crates.sort_custom(func(a, b): return spawn.distance_squared_to(a.pos) < spawn.distance_squared_to(b.pos))
	for crate in crates:
		if _walk_to(game, crate.pos, 92.0) and game._line_clear(game.player_pos, crate.pos):
			reachable_box = crate
			break
	check(not reachable_box.is_empty(), "The new map has a reachable crate.")
	if not reachable_box.is_empty():
		game.open_nearby_container(str(reachable_box.id))
		check(game.hud.panel_name == "loot" and not game.loot_items().is_empty(), "Opening it shows physical loot.")
		game.take_all_loot()
		check(game.state.inventory.any(func(entry): return int(entry.get("raid_found", 0)) == current_raid_number), "Loot transfers to the player's inventory.")
		game.hud.close_panels()
	check(_walk_to(game, game.extraction_point, 60.0), "The northern or southern return route reaches an exit.")
	game._interact()
	check(game.extracting, "The interaction starts the extraction hold.")
	for tick in range(50):
		game._tick_raid(0.11)
	check(not game.in_raid and game.hud.panel_name == "settlement" and game.raid_report.get("success", false), "Holding the exit opens the real success settlement.")
	for voice in game.audio.voices + game.audio.music_players:
		voice.stop()
		voice.stream = null
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	await create_timer(.3).timeout
	print("RAID_LAYOUT_SAVE %d checks / %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _walk_to(game, destination: Vector2, reach: float) -> bool:
	var grid: AStarGrid2D = game.navigation
	var start := Vector2i(Vector2(game.player_pos) / game.GRID)
	var target := Vector2i(destination / game.GRID)
	var best_path := PackedVector2Array()
	for offset_y in range(-2, 3):
		for offset_x in range(-2, 3):
			var finish := target + Vector2i(offset_x, offset_y)
			if not grid.is_in_boundsv(finish) or grid.is_point_solid(finish):
				continue
			if grid.get_point_position(finish).distance_to(destination) > reach:
				continue
			var path := grid.get_point_path(start, finish)
			if not path.is_empty() and (best_path.is_empty() or path.size() < best_path.size()):
				best_path = path
	for point: Vector2 in best_path:
		for move in range(20):
			var remaining := point - Vector2(game.player_pos)
			if remaining.length_squared() < 1:
				break
			game.player_pos = game._move(game.player_pos, remaining.limit_length(8), 12)
	return Vector2(game.player_pos).distance_to(destination) < reach
