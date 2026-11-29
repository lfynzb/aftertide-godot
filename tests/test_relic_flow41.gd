extends SceneTree

const Rules := preload("res://scripts/boss_challenge_rules.gd")
const Raids := preload("res://scripts/raid_catalog.gd")

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var folder := "/tmp/homeward-relic-rewards-" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"专属武器测试").is_empty(),"create isolated profile")
	test_old_field_contents()
	var challenge = game.boss_challenge_run
	game.expedition.mark_boss_reward("michael",3)
	check(game.save_game(false) and game.load_game(),"load profile with a legacy extreme reward claim")
	check(not game.expedition.has_boss_weapon_reward("michael"),"legacy awakening reward is independent of the weapon")
	for boss_id: String in Rules.ROSTER:
		var weapon_id := Rules.weapon_reward_item(boss_id,3)
		check(not weapon_id.is_empty() and Rules.weapon_reward_item(boss_id,2).is_empty(),"extreme-only weapon "+boss_id)
		var stone_before := quantity("awaken_stone")
		var weapon_before := quantity(weapon_id)
		var definition: Dictionary = game.state.catalog[weapon_id]
		check(definition.kind=="melee" and definition.challenge_exclusive and definition.shop_disabled,"challenge weapon catalogue source "+weapon_id)
		check(not ExpeditionState._shop_allowed(weapon_id) and not weapon_id in Raids._kind_pool(["melee"]),"excluded from shop and generic field pool "+weapon_id)
		check(game.start_boss_challenge(boss_id,3,"standard"),"enter extreme "+boss_id)
		game.abandon_raid()
		check(quantity(weapon_id)==weapon_before and not game.expedition.has_boss_weapon_reward(boss_id),"a failure grants no weapon "+boss_id)
		check(game.start_boss_challenge(boss_id,3,"standard"),"enter extreme after failure "+boss_id)
		finish_extreme(challenge)
		await process_frame
		var result: Dictionary = challenge.current_result()
		var weapon: Dictionary = result.get("weapon_reward",{})
		check(result.success and result.saved and weapon.get("id","")==weapon_id,"victory records matching weapon "+boss_id)
		check(weapon.get("upgrade",0)==50 and weapon.get("rarity",0)==5 and weapon.get("favorite",false),"reward is red, +50 and locked "+boss_id)
		check(quantity(weapon_id)==weapon_before+1,"weapon granted to warehouse once "+boss_id)
		check(quantity("awaken_stone")==stone_before+(0 if boss_id=="michael" else 1),"awakening stone is granted once independently "+boss_id)
		check(game.hud.modal_body.find_child("ChallengeResultRewardNameWeapon",true,false).text==definition.name+" +50","weapon shown in results "+boss_id)
		check(game.load_game() and game.expedition.has_boss_weapon_reward(boss_id),"weapon claim recorded after reload "+boss_id)
		check(game.start_boss_challenge(boss_id,3,"standard"),"repeat extreme "+boss_id)
		finish_extreme(challenge)
		await process_frame
		check(not challenge.current_result().has("weapon_reward") and quantity(weapon_id)==weapon_before+1,"repeat clear grants no duplicate "+boss_id)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("RELIC_REWARDS_66 %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func finish_extreme(challenge) -> void:
	challenge.completed_trials=Rules.trial_thresholds(3).size()
	game._hit_enemy(challenge.target,Rules.HEALTH[3])
	if challenge.active and int(challenge.target.get("boss_form",1))==2:
		challenge.target.boss_rebirth=0.0
		game._hit_enemy(challenge.target,Rules.HEALTH[3])

func test_old_field_contents() -> void:
	var stored: Dictionary = game.state._entry("angel_sword",1,5)
	stored.upgrade=73
	stored._container_player_item=true
	GameCatalog.normalize_enhancement(stored)
	var unclaimed := {"id":"angel_sword","qty":1,"rarity":5,"upgrade":50}
	game.expedition.warehouse.append(stored.duplicate(true))
	game._switch_raid_world("heaven",true)
	game.in_raid=true
	game.raid_tier="no_return"
	var saved := {
		"id":"old_claim_fixture","dynamic_loot":true,"pos":[500,500],
		"contents":[unclaimed,stored,["reaper_scythe",1,5],{"id":"bandage","qty":1}],
	}
	game._restore_zone({"objects":[saved],"material_rules":Raids.TALENT_MATERIAL_RULES})
	var object: Dictionary = game._find_object("old_claim_fixture")
	check(object.contents.size()==2 and object.contents[0].upgrade==73 and object.contents[1].id=="bandage","retired generated drops are removed while player-stored gear persists")
	game.in_raid=false
	game._switch_raid_world("base",true)
	check(game.save_game(false) and game.load_game() and quantity("angel_sword")==1,"previously acquired weapon persists in the old profile")

func quantity(id: String) -> int:
	return game.expedition.material_count(game.state,id)

func check(value: bool, label: String) -> void:
	checks+=1
	if value:return
	failures+=1
	push_error(label)
