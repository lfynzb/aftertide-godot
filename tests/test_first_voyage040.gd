extends SceneTree

const Gear = preload("res://scripts/raid_workshop_gear.gd")

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func run() -> void:
	var folder := OS.get_temp_dir().path_join("aftertide-first-voyage-040-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.start_profile(1,false,"首航验收").is_empty(),"new voyage")
	check(game.first_voyage_available(),"first voyage shortcut")
	var wallet: int = game.expedition.credits
	check(game.start_first_voyage(),"start the formal voyage without purchasing")
	check(game.in_raid and game.world.zone_id == "dam" and game.raid_tier == "normal" and not game.raid_night,"real day dam")
	var starter: Dictionary = game.state.get_equipped("weapon")
	check(starter.id == "glock17" and starter.ammo > 0 and game.expedition.credits == wallet,"starter pistol and real warehouse ammo")
	check(game.first_voyage_active() and not game.first_voyage_hint().is_empty(),"first voyage shows current task")
	check(game.load_game() and game.first_voyage_active(),"first voyage restores after reload")
	for step in ["start","finish"]:
		var job: Dictionary = game.world.get_object("dam_job_"+step)
		check(game.quest_target().get("id")==job.id and game.first_voyage_hint()==job.name, "map and first-voyage instruction refer to the same station")
		game.player_pos = job.pos
		game._interact()
		check(not game.hud.status_text.contains(game.first_voyage_hint()), "interaction confirms the previous step without repeating the next instruction")
	check(game.raid_contract_view().completed,"gate wheel goes into the player's backpack")
	check(game.extraction_points.any(func(point):return point.pos==game.quest_target().get("pos")), "map changes to an extraction point after collecting the wheel")
	game.player_pos = game.extraction_point
	game._interact()
	game._tick_raid(5.1)
	check(not game.in_raid and game.raid_report.success and game.raid_report.first_voyage,"successful extraction goes through the settlement")
	check(game.raid_report.contract.delivered and game.raid_report.contract.cores == 0,"ordinary contract delivers, no endgame grants")
	check(game.raid_report.get("featured_item",{}).get("id") == "dam_tide_atlas","real starter loot appears on the dispatch report")
	var souvenir: String = str(game.raid_report.featured_item.get("uid",""))
	check(game.store_base_item(souvenir) and not game.expedition._warehouse_entry(souvenir).is_empty(),"the displayed loot can be put away")
	check(game.state.health == game.state.max_health() and not game.first_voyage_available(),"recover and retire the guide")

	check(game.start_profile(2,false,"阵亡返还验收").is_empty(),"second isolated voyage")
	check(game.start_first_voyage(),"second slot can do its own first voyage")
	var lost_uid: String = game.state.get_equipped("weapon").uid
	game.return_after_death()
	check(game.raid_report.starter_pistol_returned and not game.expedition._warehouse_entry(lost_uid).is_empty(),"one return of the same pistol")
	check(game.load_game() and not game.first_voyage_available(),"refund state survives reload")
	var copies := 0
	for item: Dictionary in game.expedition.warehouse:
		if item.uid == lost_uid:copies += 1
	check(copies == 1,"the recovered pistol cannot duplicate")

	var weapon: Dictionary = game.expedition._warehouse_entry(lost_uid)
	weapon.upgrade = 99
	weapon.protected_upgrade_target = 100
	weapon.protected_upgrade_failures = 2
	game.state.receive_and_equip(weapon,"weapon")
	game.expedition.warehouse.erase(weapon)
	game.expedition.credits = 1000000000
	game.expedition.warehouse.append(game.state._entry("protection_card",10,5))
	check(game.save_game(false) and game.load_game(),"pity persists on the item")
	var quote: Dictionary = game.expedition.cost_preview(game.state,lost_uid)
	check(is_equal_approx(quote.success_rate,0.36) and quote.protected_success_rate == 1.0 and quote.pity_failures == 2,"protected quote and 36 percent raw rate")
	var result: Dictionary = game._enhancement_transaction(lost_uid,true)
	var upgraded: Dictionary = game.state.get_item(lost_uid)
	check(result.saved and upgraded.upgrade == 100 and not upgraded.has("protected_upgrade_target"),"third protected attempt succeeds and consumes pity")
	check(game.expedition.material_count(game.state,"protection_card") == 0,"the successful protected attempt pays the existing cost")
	check(not game.has_method("install_workshop_mod"),"regional fitting retired")
	check(Gear.active(upgraded).is_empty(),"the starter pistol has no incompatible gear")

	var legacy_dir := folder.path_join("0.3.1")
	DirAccess.make_dir_recursive_absolute(legacy_dir)
	var legacy_path: String = game.profiles.previous_path(3,legacy_dir)
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	old.game_version = "0.3.1"
	old.expedition.erase("first_voyage")
	old.profile = {"slot":3,"name":"迁移测试","saved_at":0}
	var old_bytes := JSON.stringify(old)
	var legacy := FileAccess.open(legacy_path,FileAccess.WRITE)
	legacy.store_string(old_bytes)
	legacy.close()
	game.profiles.previous_directories_override = PackedStringArray([legacy_dir])
	check(game.start_profile(3,true).is_empty(),"0.3.1 legacy slot imports")
	check(FileAccess.get_file_as_string(legacy_path) == old_bytes and game.save_path != legacy_path,"legacy source stays untouched")
	check(not game.first_voyage_available() and game.expedition.first_voyage.is_empty(),"old players are not put in the new tutorial")
	print("FIRST_VOYAGE_040 %d checks, %d failures"%[checks,failures])
	for player in game.audio.voices + game.audio.music_players:
		player.stop()
		player.stream = null
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
