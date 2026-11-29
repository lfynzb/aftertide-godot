extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
const Expedition = preload("res://scripts/expedition.gd")
const Raids = preload("res://scripts/raid_catalog.gd")
const Challenge = preload("res://scripts/boss_challenge_rules.gd")

var checks := 0
var failures := 0
var game: Node

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:return
	failures += 1
	push_error(description)

func clean_state() -> SurvivalState:
	var state := SurvivalState.new()
	state.set_progression_mode("extraction")
	state.inventory.clear()
	for slot: String in state.equipped:
		state.equipped[slot] = ""
	return state

func test_prices() -> void:
	var bank := Expedition.new()
	bank.credits = 2000000
	var blank := clean_state()
	var purple := bank.loadout_quote(blank,"purple_4")
	var gold := bank.loadout_quote(blank,"gold_5")
	var ratio := float(gold.credits)/float(purple.credits)
	check(purple.credits < 350000 and ratio > 1.8 and ratio < 2.1,"gold costs approximately twice purple, within raid income")
	for key: String in Expedition.loadout_presets():
		var state := clean_state()
		var quote := bank.loadout_quote(state,key)
		var purchase := bank.buy_loadout(state,key)
		check(purchase.ok and purchase.credits == quote.credits and state.get_equipped("weapon").id == "mp5","exact single entry firearm purchase "+key)
		check(state.get_equipped("secondary").is_empty(),"empty secondary stays empty "+key)
		var bought: Array = state.inventory.duplicate(true)
		var loose := bought.filter(func(item: Dictionary) -> bool: return item.uid not in state.equipped.values())
		for item: Dictionary in loose:
			bank.store(state,item.uid)
		for slot: String in ["weapon","helmet","vest","legs","rig","backpack"]:
			bank.store(state,state.equipped[slot],null,true)
		var before_sale := bank.credits
		bank.sell_items(state,bought.map(func(item: Dictionary) -> String: return item.uid))
		check(bank.credits-before_sale == purchase.resale_value and bank.credits-before_sale < purchase.credits,"full actual liquidation cannot profit "+key)
	for id: String in ["akm","scar_h","awm","heavy_helmet","plate_carrier","heavy_legs"]:
		var before_buy := bank.credits
		var bought := bank.buy_item(blank,id)
		check(bought.begins_with("购买完成"),"purchases offered "+id)
		bank.sell_items(blank,[bank.warehouse.back().uid])
		check(bank.credits < before_buy,"discounted individual purchase cannot be used for profit "+id)

	var existing := clean_state()
	var sidearm := existing._entry("p226",1,4)
	sidearm.ammo = 9
	sidearm.favorite = true
	sidearm.grid_x = -1
	sidearm.grid_y = -1
	existing.inventory.append(sidearm)
	existing.equipped.secondary = sidearm.uid
	var supplies := existing._entry("ammo_9mm",15,5)
	supplies.grid_x = 0
	supplies.grid_y = SurvivalState.SECURE_FIRST_ROW
	existing.inventory.append(supplies)
	bank.credits = 2000000
	var original := existing.serialize()
	var stock := bank.serialize()
	var quote := bank.loadout_quote(existing,"gold_5")
	check(existing.serialize() == original and bank.serialize() == stock,"quoting a kit leaves equipment and currency intact")
	check(bank.buy_loadout(existing,"gold_5").ok and existing.get_equipped("secondary") == sidearm,"existing sidearm retains UID, rounds and favorite")
	check(existing.get_item(supplies.uid) == supplies and existing.item_is_secured(supplies),"secure container contents retained in place")
	bank.credits = 0
	var state_before := existing.serialize()
	var before := bank.serialize()
	check(not bank.buy_loadout(existing,"gold_5").ok and existing.serialize() == state_before and bank.serialize() == before,"unaffordable replacement is atomic")
	check(quote.credits == gold.credits,"existing belongings do not change the kit quote")
	check(Expedition.enhancement_cost_at_level("vest",50) > Expedition.enhancement_cost_at_level("vest",49),"late enhancement premium still starts after +50")

func test_raid_damage() -> void:
	var range_ceiling := {"dam":99.0,"lab":111.0,"harbor":135.0,"hell":221.0,"heaven":247.0}
	for map_id: String in Raids.maps():
		game.world.zone_id = map_id
		var previous := 0.0
		for tier: String in Raids.available_tiers(map_id):
			game.raid_tier = tier
			var settings: Dictionary = game._combat_settings()
			check(is_equal_approx(settings.health,float(Raids.maps()[map_id].pressure)*float(Raids.tier_profile(tier).health)),"raid health curve preserved "+map_id+tier)
			var peak := 0.0
			var sample := {}
			for weapon_id: String in Raids.human_weapon_pool(map_id):
				var gear: Dictionary = game.state._entry(weapon_id,1,5)
				gear.upgrade = Raids.field_level_cap(map_id)
				gear.ammo_rarity = 5
				var shooter := {"id":"audit","kind":"elite","loadout":[gear],"pos":Vector2.ZERO,"facing":Vector2.RIGHT}
				var shot: float = game._enemy_bullet_damage(shooter,0.0)*float(settings.damage)
				if shot > peak:
					peak = shot
					sample = shooter
				check(shot >= float(game._enemy_bullet_damage(shooter,.999))*float(settings.damage),"limits preserve critical hit ordering "+map_id+tier+weapon_id)
			check(peak > previous and peak < float(range_ceiling[map_id]),"worst firearm shot scales smoothly by tier "+map_id+tier)
			previous = peak
			if tier!=Raids.available_tiers(map_id)[-1]:continue
			for quality in [2,3]:
				game.state.reset()
				game.state.set_progression_mode("extraction")
				game.expedition.credits = 2000000
				var purchased: Dictionary = game.expedition.buy_loadout(game.state,"blue_3" if quality==2 else "purple_4")
				check(purchased.ok,"equipped defense preset")
				game.state.skills.health = 10
				game.state.health = game.state.max_health()
				game.state.shield = game.state.max_shield()
				game.hurt_timer = 0.0
				var vitality: float = game.state.health+game.state.shield
				var stats: Dictionary = game._enemy_weapon_stats(sample)
				game._hurt_player(peak/float(settings.damage),5,"helmet",float(stats.penetration_bonus))
				var loss: float = vitality-game.state.health-game.state.shield
				check(loss>0.0 and loss<=peak+.01 and game.state.health>0.0,"a worst-case first shot from "+map_id+" still allows responding in +10/+15 full gear")
				print("BALANCE61 ", map_id, " ", tier, " R", quality, " peak=", snappedf(peak,.01), " damage=", snappedf(loss,.01))
	var stage_one: Dictionary = game._enemy_combat_profile({"kind":"boss","boss_form":1})
	var stage_two: Dictionary = game._enemy_combat_profile({"kind":"boss","boss_form":2})
	check(is_equal_approx(float(stage_two.damage_mult)/float(stage_one.damage_mult),1.4),"raid phase two adds 40% outgoing damage")
	check(Challenge.HIT_DAMAGE==[20.0,25.0,39.0,46.0] and Challenge.HEALTH==[2000.0,3000.0,4000.0,6000.0],"dedicated boss challenge stays on its own health and damage")

func run() -> void:
	test_prices()
	var fixture := "/tmp/homeward-balance61-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(fixture)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=fixture
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.game_mode = "extraction"
	test_raid_damage()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.2).timeout
	game.queue_free()
	await process_frame
	print("RAID_BALANCE61 %d checks / %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
