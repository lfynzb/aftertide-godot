extends SceneTree

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func shot(game, target: Dictionary, tier: int, extra: float = 0.0, bypass: float = 0.0) -> float:
	return game._damage_after_enemy_armor(target, 100.0, tier, "vest", extra, bypass)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_temp_dir().path_join("armor-points-022-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	var game = load("res://main.tscn").instantiate()
	game.save_directory_override = folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)

	for tier in range(7):
		var expected: float = [0.0, 5.0, 10.0, 20.0, 30.0, 50.0, 100.0][tier]
		check(GameCatalog.ammo_stats(tier).penetration == expected, "Ammo penetration points at tier %d" % tier)
	var m4: Dictionary = {"id":"m4a1","upgrade":0,"ammo_rarity":0}
	var plain := GameCatalog.weapon_stats(m4)
	var loaded := GameCatalog.weapon_stats(m4.merged({"ammo_rarity":6}, true))
	check(is_equal_approx(float(loaded.penetration), float(plain.penetration_bonus)+100.0), "Ammo points contribute once")
	var sniper := GameCatalog.weapon_stats({"id":"barrett_m82","upgrade":0,"ammo_rarity":0})
	check(sniper.armor_bypass == 0.0 and sniper.penetration_bonus > plain.penetration_bonus and sniper.penetration_bonus < 25.0, "Sniper keeps a fixed chassis advantage")
	check(GameCatalog.SNIPER_PENETRATION_POINTS==10.0, "Sniper chassis contributes ten starting penetration points")
	var chip := {"id":"plugin_penetration", "rarity":0, "plugin_affixes":[]}
	var fitted := GameCatalog.weapon_stats(m4.merged({"plugins":["plugin_penetration"],"plugin_instances":[chip]}, true))
	check(is_equal_approx(float(fitted.penetration_bonus)-float(plain.penetration_bonus),8.4), "Basic penetration chip adds fixed points")
	var modifier := {"id":"penetration","rarity":6,"value":.246}
	check(GameCatalog.affix_label(modifier,.5).contains("+51.66 点"), "Affix tooltip shows the applied amount in points")
	check(WeaponSummary.tooltip(m4).contains("穿甲构成") and not WeaponSummary.tooltip({"id":"barrett_m82"}).contains("狙击穿甲 · 忽略"), "Gun details explain the penetration components")

	var zombie := {"kind":"zombie","innate_armor":.25}
	game.game_mode = "base"
	check(is_equal_approx(shot(game,{"kind":"zombie"},6,200.0),100.0), "Penetration never increases damage against zero armor")
	game.world.zone_id = "dam"
	game.game_mode = "extraction"
	game.raid_tier = "normal"
	var normal_white := shot(game,zombie,0)
	var normal_red := shot(game,zombie,5)
	var normal_rainbow := shot(game,zombie,6)
	check(normal_white < 75.0 and normal_white < normal_red and normal_red<=normal_rainbow and normal_rainbow==100.0, "High grade ammunition can remove all the armor of an ordinary enemy")
	check(is_equal_approx(shot(game,zombie,0,999.0),100.0),"Penetration cannot make armor negative")
	var boss := {"kind":"boss","innate_armor":.42, "gear_pressure":{"armor":2.6}}
	game.raid_tier = "no_return"
	game.raid_depth = 1
	var rank_one: float = game._enemy_armor_rating(boss,"vest")
	game.raid_depth = 10
	var rank_ten: float = game._enemy_armor_rating(boss,"vest")
	var rank_white := shot(game,boss,0)
	var rank_rainbow := shot(game,boss,6)
	var rank_built := shot(game,boss,6,100.0)
	check(rank_ten > rank_one and rank_white < rank_rainbow and rank_rainbow < rank_built, "Higher ranks increase armor, and building penetration improves each hit")
	check(is_equal_approx(shot(game,boss,-1,0.0,.5),100.0*(1.0-GameCatalog.armor_reduction(rank_ten*.5))),"Melee ignores half of armor rating once")
	var plate := {"id":"plate_carrier","upgrade":0,"progression_version":1}
	var rating := GameCatalog.armor_points(plate)
	check(is_equal_approx(GameCatalog.armor_protection(plate,5),GameCatalog.armor_reduction(rating-50.0)), "Incoming ammo subtracts from equipped armor points")
	var max_plate := plate.merged({"upgrade":100},true)
	check(is_equal_approx(GameCatalog.armor_points(max_plate),6566.6666667),"Unmodified +100 heavy plate retains its original rating")
	check(game.hud._armor_summary(max_plate).contains("当前护甲 6566.7 点"),"Equipment summary presents armor as points")
	var armor_line := {"id":"armor","rarity":6,"value":.123}
	var rolled := max_plate.merged({"affixes":[armor_line]},true)
	check(is_equal_approx(GameCatalog.armor_points(rolled)-GameCatalog.armor_points(max_plate),92.25),"Existing armor rolls gain three times their fixed points")
	check("armor" in GameCatalog.affix_pool({"id":"cargo_pack"}) and "armor" in GameCatalog.plugin_affix_pool({"id":"plugin_storage"}),"Backpack and rig can roll armor on their own body or their chips")
	for rank in range(1,11):
		check(RaidCatalog.enemy_armor_penetration("no_return",rank)==500.0*rank,"Monster rank penetration %d"%rank)
	check(RaidCatalog.enemy_armor_penetration("no_return")==250.0 and RaidCatalog.enemy_armor_penetration("despair",10)==0.0,"Only No Return grants the monster layer")
	var state: SurvivalState=game.state
	state.buffs.clear()
	var chest := state._entry("plate_carrier",1,6)
	chest.upgrade=100
	check(state.receive_and_equip(chest,"vest").ok,"Equip a heavy plate for real incoming-hit checks")
	var actual_points := GameCatalog.armor_points(state.get_equipped("vest"))
	var full_body_points := state.area_armor_points()
	check(is_equal_approx(full_body_points,7400.0),"Whole-body armor preserves the previous 80 percent ceiling")
	check(is_equal_approx(state.armor(5000),2400.0/4250.0),"Fixed rank penetration applies to the whole-body point pool")
	var slot_reduction := GameCatalog.armor_reduction(actual_points-5000.0-50.0-20.0)
	check(is_equal_approx(state.armor_for_slot("vest",5,20.0,5000.0),slot_reduction),"Raid bonus, ammo and weapon penetration all subtract exactly once")
	game.in_raid=true
	var multiplier: float = game._combat_settings().damage
	var raw := 40.0
	state.shield=0.0
	state.health=state.max_health()
	var before := state.health
	game.hurt_timer=0.0
	game._hurt_by_enemy(raw,-1,"vest",0.0,game.player_pos)
	check(is_equal_approx(before-state.health,state.damage_after_flat_guard(raw*multiplier*(1.0-state.armor(5000)))),"Live no-ammo attacks use the full-body penetration path")
	state.health=state.max_health()
	game._hurt_by_enemy(raw,5,"vest",20.0,game.player_pos)
	check(is_equal_approx(before-state.health,state.damage_after_flat_guard(raw*multiplier*(1.0-slot_reduction))),"Live bullets use hit-slot armor and both penetration sources")
	print("ARMOR_POINTS_022 ",JSON.stringify({"checks":checks, "errors":failures,
		"normal_target_100_damage":[normal_white,normal_red,normal_rainbow], "rank_ten_boss_100_damage":[rank_white,rank_rainbow,rank_built]}))
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
