extends SceneTree

const Sim = preload("res://scripts/racing_sim.gd")
const Course = preload("res://scripts/racing_course.gd")
const Cars = preload("res://scripts/racing_car_specs.gd")
const MeleeArt = preload("res://scripts/melee_art.gd")
const MeleeCombat = preload("res://scripts/melee_combat.gd")
const DRIVER := "harbor_driver"
const LEADER := "track_leader"
const CHAMPION := ExpeditionState.RACING_CHAMPION
const NEW := ["dyke_beacon","slate_quarry","freight_night"]
const OLD_MAXIMA := {
	"fog_harbor":20800, "willow_park":23000, "ridge_circuit":21600, "tide_coast":20000,
	"saltworks_ring":20400, "ironworks_district":22400, "cloudbank_pass":23600,
}

var checks := 0
var errors: Array[String] = []
var game

class UnwritableSave extends "res://scripts/save_io.gd":
	func write_json(_path: String,_content: Dictionary)->bool:
		return false

class BladeArena:
	var player_pos := Vector2.ZERO
	var player_facing := Vector2.RIGHT
	var effects: Array[Dictionary] = []
	var zombies: Array[Dictionary] = []
	var hits: Array[Dictionary] = []

	func _line_clear(_origin: Vector2,_end: Vector2) -> bool:
		return true

	func _apply_weapon_hit(enemy: Dictionary,_damage: float,_ammo: int,_slot: String,_penetration: float,_critical: bool,_bypass: float,_melee: bool,element: String,stage: int,_noise: bool,_chain: bool,_crit_scale: float) -> void:
		hits.append({"distance":enemy.pos.x,"element":element,"stage":stage})

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool,label: String) -> void:
	checks+=1
	if not condition:
		errors.append(label)
		push_error(label)

func _scores_at(total: int) -> Dictionary:
	var scores := {}
	for id: String in Course.TRACKS:
		var score := mini(Sim.maximum_score(id),total)
		scores[id]=score
		total-=score
	return {"best_scores":scores}

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var folder:=args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-racing-024-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"单车成就验收").is_empty(),"Isolated account opens")
	game.skip_tutorial()
	check(Course.TRACKS.size() == OLD_MAXIMA.size()+NEW.size(),"Exactly three additional tracks")
	for id: String in OLD_MAXIMA:
		check(Sim.maximum_score(id)==OLD_MAXIMA[id],"Existing route score unaffected "+id)
	for id:String in NEW:
		var course:=Course.new(id)
		check(course.id==id and course.gates.size()==6 and course.length>2950.0,"Complete independent course and lap gates "+id)
		check(ResourceLoader.exists("res://assets/ui/racing_venues/"+id+".jpg"),"Dedicated venue backdrop "+id)
		check(ResourceLoader.exists("res://assets/ui/racing_surfaces/"+id+".png"),"Dedicated track surface "+id)
		var race:=Sim.new(id)
		race.reset(Cars.profile("car_m4",2))
		check(race.course.id==id and not race.completed,"Real race can be started with the M4 "+id)

	var bank: ExpeditionState = game.expedition
	var legacy := {"racing_score_rule":1,"racing_record_season":1,
		"racing_records":{"car_m4":{"best_times":{"fog_harbor":48123},"best_scores":{"fog_harbor":9342}}}}
	var proof := ExpeditionState.new()
	proof.deserialize(legacy)
	check(proof.racing_car_power("car_m4")==9342 and proof.racing_records.car_m4.best_times.fog_harbor==48123,"Old weighted rank and time round trip verbatim")
	_test_legacy_claims(bank)

	check(bank.has_collected_car("car_m4") and not bank.owns_pet("corgi"),"Starter car belongs to the profile, corgi starts locked")
	check(not game.claim_racing_achievement("car_m4",DRIVER) and not game.claim_racing_achievement("car_m4",CHAMPION),"Reward fails before threshold")
	var before:=bank.credits
	bank._grant_redeemed_vehicle(game.state,"car_911")
	bank.racing_records["car_m4"]=_scores_at(49999)
	bank.racing_records["car_911"]=_scores_at(50000)
	check(bank.racing_total_power()==99999 and not bank.racing_achievement_quote("car_m4",DRIVER).claimable,"Other cars cannot move a selected car across its threshold")
	bank.racing_records["car_m4"]=_scores_at(50000)
	check(bank.racing_car_power("car_m4")==50000 and not bank.racing_achievement_quote("car_m4",LEADER).claimable,"Power sums the selected car's track bests")
	check(game.claim_racing_achievement("car_m4",DRIVER) and bank.credits==before+1000000,"First reward is exactly one million at the precise threshold")
	check(not game.claim_racing_achievement("car_m4",DRIVER) and bank.credits==before+1000000,"First payment and journal update happen once per car")
	check(game.claim_racing_achievement("car_911",DRIVER) and bank.credits==before+2000000,"The same coin tier can be achieved by a second car")
	bank.racing_records["car_m4"]=_scores_at(100000)
	var save = game.save_io
	game.save_io=UnwritableSave.new()
	check(not game.claim_racing_achievement("car_m4",LEADER) and bank.credits==before+2000000 and bank.racing_achievement_quote("car_m4",LEADER).claimable,"Write failure restores wallet and pending reward")
	game.save_io=save
	check(game.claim_racing_achievement("car_m4",LEADER) and bank.credits==before+12000000,"Second reward is exactly ten million")
	var scores := {}
	for id:String in Course.TRACKS:
		scores[id]=Sim.maximum_score(id)
	bank.racing_records["car_911"]={"best_scores":scores}
	var ordinary_champion := bank.racing_achievement_quote("car_911",CHAMPION)
	check(ordinary_champion.power==150000 and ordinary_champion.achieved and not ordinary_champion.claimable,"15w records completion for a car with no special reward")
	check(not bank.racing_achievement_quote("car_m4",CHAMPION).claimable,"Other cars do not add to the M4 reward")
	var under_target := _scores_at(149999)
	var at_target := _scores_at(150000)
	bank.racing_records["car_m4"]=under_target
	check(not bank.racing_achievement_quote("car_m4",CHAMPION).claimable,"M4 requires the entire 150k")
	bank.racing_records["car_m4"]=at_target
	check(bank.racing_achievement_quote("car_m4",CHAMPION).claimable,"M4 champion reward unlocks at exactly 150k")
	check(ExpeditionState.racing_power_for_record({"best_scores":scores})>=200000,"Current courses retain the previous theoretical individual score cap")
	game.save_io=UnwritableSave.new()
	check(not game.claim_racing_achievement("car_m4",CHAMPION) and not bank.owns_pet("corgi"),"A failed claim does not leak a pet")
	game.save_io=save

	game.open_base_panel("car_collection")
	var ui=game.hud.base_ui.car_collection
	ui.detail_car="car_m4"
	ui.show_achievements=true
	game.hud.rebuild_current_panel()
	for frame in range(4):
		game.hud.refresh(.2)
		await process_frame
	var card=game.hud.modal.find_child("CarAchievement_"+CHAMPION,true,false)
	var claim=card.find_child("ClaimCarAchievement_"+CHAMPION,true,false) if card else null
	check(claim is Button and not claim.disabled and game.hud.modal.find_child("CarAchievement_m4_corgi",true,false)==null,"M4 reward belongs to the third tier in the actual UI")
	check(game.hud.modal.find_child("CarAchievementsTab",true,false).text=="单车成就","Vehicle tab explicitly names its scope")
	if claim is Button and not claim.disabled:claim.pressed.emit()
	check(bank.owns_pet("corgi") and bank.racing_achievement_quote("car_m4",CHAMPION).claimed,"Real claim unlocks the corgi")
	check(not game.claim_racing_achievement("car_m4",CHAMPION) and bank.credits==before+12000000,"Corgi reward cannot repeat or change the wallet")
	check(game.load_game() and bank.owns_pet("corgi") and bank.racing_achievement_quote("car_m4",LEADER).claimed and not bank.racing_achievement_quote("car_911",LEADER).claimed,"Per-car milestones and corgi persist in the profile")
	check(bank.racing_car_power("car_m4")==150000,"Save reload applies no scoring multiplier")
	await _test_lightsaber_reward(bank,save,under_target,at_target)
	game.open_base_panel("racing")
	for frame in range(4):
		game.hud.refresh(.2)
		await process_frame
	for id: String in NEW:
		var selector=game.hud.modal.find_child("RacingVenue_"+id,true,false)
		check(selector is Button and not selector.disabled,"New course appears in the normal venue selector "+id)
		if selector is Button:selector.pressed.emit()
		for frame in range(3):
			game.hud.refresh(.2)
			await process_frame
		var backdrop=game.hud.modal.find_child("RacingTrackBackdrop",true,false)
		check(backdrop!=null and backdrop.scene.resource_path.ends_with(id+".jpg"),"Selecting the course loads its new backdrop "+id)
	print("RACING_REWARDS_024 ",JSON.stringify({"checks":checks,"errors":errors,"max_power":ExpeditionState.racing_power_for_record({"best_scores":scores})}))
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop();voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	quit(int(not errors.is_empty()))

func _test_legacy_claims(bank: ExpeditionState) -> void:
	var legacy := bank.serialize()
	legacy.racing_achievement_claims={"garage_50000":true,"garage_100000":true,"m4_corgi":true,"ep9_lightsaber":true}
	legacy.racing_records={"car_m4":_scores_at(50000),"car_911":_scores_at(75000),"car_ep9":_scores_at(150000)}
	legacy.collection_log["car_911"]={"count":1}
	var restored := ExpeditionState.new()
	restored.deserialize(legacy)
	check(restored.credits==bank.credits,"Converting garage claims leaves the wallet unchanged")
	check(restored.racing_achievement_quote("car_911",DRIVER).claimed and restored.racing_achievement_quote("car_911",LEADER).claimed and restored.racing_achievement_quote("car_m4",DRIVER).claimable,"Legacy coin tiers apply to one highest-power collected car")
	check(restored.owns_pet("corgi") and restored.racing_achievement_quote("car_m4",CHAMPION).claimed and restored.racing_achievement_quote("car_ep9",CHAMPION).claimed,"Both special historical claims survive")
	var migrated := restored.serialize()
	migrated.racing_records["car_m4"]=_scores_at(100000)
	restored.deserialize(migrated)
	check(restored.racing_achievement_quote("car_911",DRIVER).claimed and restored.racing_achievement_quote("car_m4",DRIVER).claimable,"Paid claims stay attached after scores change and the save reloads")

func _test_lightsaber_reward(bank: ExpeditionState,save,under_target: Dictionary,at_target: Dictionary) -> void:
	const REWARD := "ep9_lightsaber"
	bank.racing_records["car_ep9"]=at_target
	check(not bank.racing_achievement_quote("car_ep9",CHAMPION).claimable,"EP9 must be collected even with a qualifying record")
	bank._grant_redeemed_vehicle(game.state,"car_ep9")
	bank.racing_records["car_ep9"]=under_target
	check(not bank.racing_achievement_quote("car_ep9",CHAMPION).claimable,"EP9 requires its own full 150k")
	bank.racing_records["car_ep9"]=at_target
	game.save_io=UnwritableSave.new()
	check(not game.claim_racing_achievement("car_ep9",CHAMPION) and bank.material_count(game.state,REWARD)==0 and bank.racing_achievement_quote("car_ep9",CHAMPION).claimable,"A failed save rolls back the weapon and claim")
	game.save_io=save
	game.open_base_panel("car_collection")
	var ui=game.hud.base_ui.car_collection
	ui.detail_car="car_ep9"
	ui.show_achievements=true
	game.hud.rebuild_current_panel()
	for frame in range(4):
		game.hud.refresh(.2)
		await process_frame
	var card=game.hud.modal.find_child("CarAchievement_"+CHAMPION,true,false)
	var claim=card.find_child("ClaimCarAchievement_"+CHAMPION,true,false) if card else null
	check(claim is Button and not claim.disabled and game.hud.modal.find_child("CarAchievement_"+REWARD,true,false)==null,"EP9 displays its personal reward inside the champion tier")
	if claim is Button and not claim.disabled:claim.pressed.emit()
	var weapons := bank.warehouse.filter(func(item: Dictionary):return item.id==REWARD)
	check(weapons.size()==1 and weapons[0].upgrade==50 and weapons[0].favorite,"Claim uses a real +50 warehouse weapon")
	check(game.load_game() and bank.racing_achievement_quote("car_ep9",CHAMPION).claimed and not game.claim_racing_achievement("car_ep9",CHAMPION) and bank.material_count(game.state,REWARD)==1,"The weapon and claimed flag persist without duplicates")
	check(not ExpeditionState._shop_allowed(REWARD) and not REWARD in RaidCatalog._kind_pool(["melee"]),"The achievement weapon does not enter normal loot or shop stock")
	var comparable := {"id":"angel_sword","qty":1,"upgrade":50,"progression_version":1,"rarity":5,"affixes":[]}
	var angel_stats := GameCatalog.weapon_stats(comparable)
	var saber := comparable.merged({"id":REWARD},true)
	var saber_stats := GameCatalog.weapon_stats(saber)
	var ratio := float(saber_stats.damage)/float(angel_stats.damage)
	check(ratio>=1.10 and ratio<=1.20 and is_equal_approx(saber_stats.range,136.0),"Equal enhancement gives 10–20% greater base damage and 20 extra world units of reach")
	var boosted := saber.merged({"affixes":[{"id":"melee_reach","value":200.0,"rarity":6}]},true)
	var extended := GameCatalog.weapon_stats(boosted)
	check(extended.range>saber_stats.range and MeleeArt.lightsaber_tip(extended.range)>MeleeArt.lightsaber_tip(saber_stats.range),"Reach bonuses extend the drawn blade")
	var reach_roll := game.test_lab._best_affix("melee_reach") as Dictionary
	var blade_rolls: Array = []
	blade_rolls.resize(5)
	blade_rolls.fill(reach_roll)
	var chip_rolls: Array = []
	chip_rolls.resize(7)
	chip_rolls.fill(reach_roll)
	var chips: Array = []
	for id: String in ["plugin_blade","plugin_melee_speed","plugin_melee_range","plugin_melee_coverage","plugin_melee_efficiency"]:
		chips.append({"id":id,"rarity":6,"plugin_affixes":chip_rolls})
	var reach_build := saber.merged({"upgrade":100,"rarity":6,"affixes":blade_rolls,
		"plugin_instances":chips,"plugins":chips.map(func(chip):return chip.id)},true)
	var capped := GameCatalog.weapon_stats(reach_build)
	var cap := float(angel_stats.melee_reach_limit)*1.5
	check(is_equal_approx(capped.range,cap) and is_equal_approx(MeleeArt.lightsaber_tip(capped.range),cap),"Maxed reach rolls extend the hard cap and visible tip to 1.5 times the relic limit")
	check(saber_stats.melee_special.is_empty() and MeleeCombat.swing_sound(saber_stats)=="plasma_swing" and game.audio.sounds.has("plasma_swing"),"The blade has its own swing sound and never spawns a wave")
	_test_lightsaber_modes(reach_build)
	var highest := GameCatalog.item_value(comparable.merged({"id":"barrett_m82"},true))
	check(GameCatalog.item_value(saber)>highest and GameCatalog.item_value(saber)<=highest*1.10,"Same-level lightsaber resale is slightly above the highest-end gun")
	var elite := GameCatalog.item_value(comparable.merged({"id":"awm"},true))
	for id in ["tidegate_anchor","frostline_lance","redtide_cutlass","reaper_scythe","angel_sword"]:
		var price := GameCatalog.item_value(comparable.merged({"id":id},true))
		check(price>=elite*.90 and price<elite,"Boss weapons resell slightly below AWM "+id)
	var legacy_cap := comparable.merged({"workshop_body_cap_nominal":500000})
	var body := GameCatalog.nominal_body_value(comparable)
	check(GameCatalog.nominal_body_value(legacy_cap)==body-100000,"Pre-rebalance relic resale keeps its old discount after repricing")
	var current_cap := legacy_cap.merged({"relic_resale_current":true})
	check(GameCatalog.nominal_body_value(current_cap)==500000,"Caps written with the new appraisal are left in their original denomination")

func _test_lightsaber_modes(reach_build: Dictionary) -> void:
	var old_cache := GameCatalog.derived_cache_enabled
	GameCatalog.derived_cache_enabled=true
	var entry: Dictionary = game.state._entry("ep9_lightsaber",1,0)
	entry.merge(reach_build,true)
	entry.element="thunder"
	entry.element_stage=5
	check(game.state.receive_and_equip(entry,"secondary").ok,"Awakened lightsaber equips in the live secondary slot")
	game.state.select_weapon("secondary")
	game.hud.close_panels()
	var white: Dictionary = game.player_weapon_stats()
	var white_speed: float = game.player_movement_speed()
	var event := InputEventKey.new()
	event.keycode=KEY_0
	event.pressed=true
	for mode: String in ["red","blue","green","purple","white"]:
		game._unhandled_input(event)
		var weapon: Dictionary = game.combat_weapon()
		check(weapon.get("saber_mode","")==mode,"Regular 0 input cycles to "+mode)
		var adjusted: Dictionary = game.player_weapon_stats()
		var profile := GameCatalog.LightsaberModes.profile(weapon)
		check(adjusted.melee_tint==profile.color,"Held blade and slash share "+mode+" glow")
		check(is_equal_approx(game.player_movement_speed(),white_speed*float(profile.movement)),"Active movement speed uses "+mode+" multiplier")
		check(is_equal_approx(adjusted.cooldown,white.cooldown/float(profile.tempo)),"Cooldown follows the actual attack speed of "+mode)
		check(is_equal_approx(adjusted.range,white.range*float(profile.reach)),"Reach applies after the white range cap for "+mode)
		var expected_base_delta := 83.5 if mode=="red" else -83.5 if mode=="blue" else 0.0
		check(is_equal_approx(adjusted.damage,white.damage+expected_base_delta),"Only the chassis damage changes for "+mode)
		if mode=="green":
			var arena := BladeArena.new()
			arena.zombies=[{"pos":Vector2(90,0),"health":100.0},{"pos":Vector2(350,0),"health":100.0},{"pos":Vector2(420,0),"health":100.0}]
			MeleeCombat.perform(arena,weapon,adjusted,100.0,false,"thunder",5)
			check(arena.hits.size()==2 and arena.hits.back()=={"distance":350.0,"element":"thunder","stage":5},"Green can directly hit past the white cap, retains thunder V and cannot hit beyond its own blade")
			check(arena.effects.size()==1 and arena.effects[0].kind=="melee_slash" and arena.effects[0].end.x==MeleeArt.lightsaber_tip(adjusted.range),"Green slash displays the same powered reach without a traveling effect")
			game.state.select_weapon("weapon")
			check(is_equal_approx(game.player_movement_speed(),white_speed),"Stowing green immediately restores regular movement speed")
			game.state.select_weapon("secondary")
		if mode=="purple":
			check(game.save_game(false) and game.load_game() and game.combat_weapon().get("saber_mode","")=="purple","The selected color survives a genuine save/load")
			game.hud.close_panels()
	GameCatalog.derived_cache_enabled=old_cache
