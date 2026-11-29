extends SceneTree

const Loadout := preload("res://scripts/boss_challenge_loadout.gd")
const Catalog := preload("res://scripts/catalog.gd")
const State := preload("res://scripts/survival.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, topic: String) -> void:
	checks += 1
	if not ok:
		failures.append(topic)
		push_error(topic)

func run() -> void:
	var state := State.new()
	state.set_progression_mode("extraction")
	check(Loadout.DEFAULT=="standard","unarmed players get free default")
	check(not Loadout.PRESETS.has("carry") and not Loadout.PRESETS.has("invalid"),"reject empty carried choice and unknown kit")
	for preset: String in Loadout.PRESETS:
		check(Loadout.saved_choice(preset)==preset,"free preset available "+preset)
		Loadout.equip(state,preset)
		for index in Loadout.WEAPON_SLOTS.size():
			var item := state.get_equipped(Loadout.WEAPON_SLOTS[index])
			var stats := Loadout.weapon_stats(item)
			check(item.id==Loadout.PRESETS[preset].weapons[index],"selected preset keeps model")
			check(int(item.ammo)==int(stats.magazine),"starts with base loaded magazine")
		check(state.count_item("ammo_9mm")==0,"unlimited reserve is not a physical stack")
		check(state.health==100.0 and state.stamina==100.0 and state.move_speed()==1.0,"new profiles start at their own untrained stats")

	for id: String in Catalog.items():
		var definition: Dictionary = Catalog.items()[id]
		if definition.kind not in ["gun","melee"]:continue
		var base := Catalog.weapon_stats({"id":id})
		var actual := Loadout.weapon_stats({"id":id,"upgrade":100,"ammo_rarity":5,"attachments":{"optic":"scope_8x"}})
		var shots := maxi(1,int(actual.magazine))
		var dps := float(actual.damage)*float(shots)/(float(actual.cooldown)*float(shots)+float(actual.reload))
		var weapon_class := str(actual.gun_class)
		var expected_dps := 120.0 if weapon_class in ["melee","shotgun"] else 110.0 if weapon_class in ["sniper","bow"] else 100.0
		check(is_equal_approx(dps,expected_dps),"calibrated full cycle "+id)
		for key in ["range","cooldown","magazine","reload","spread","accuracy"]:
			check(actual[key]==base[key],"base weapon handling "+id+" "+key)
		check(actual.crit_chance==0.0 and actual.penetration==0.0 and actual.ammo_damage_mult==1.0,"fixed attack roll "+id)

	state.reset()
	state.set_progression_mode("extraction")
	state.skills.health=20
	state.skills.stamina=7
	state.skills.speed=20
	state.skills.recovery=11
	state.skills.carry=17
	state.operator_bonuses={"health":600.0,"stamina":1.0,"damage":2.0,"speed":0.2,"recovery":0.5,"carry":0.1}
	state.auto_organize=false
	var owned := state._entry("mp5",1,6)
	owned.upgrade=100
	owned.ammo=21
	owned.ammo_rarity=5
	owned.attachments={"optic":"red_dot","muzzle":"suppressor"}
	owned.weapon_skin={"id":"venom","variant":"toxin","wear":0.1}
	var vest := state._entry("vest",1,6)
	var backpack := state._entry("expedition_pack",1,6)
	var reserve := state._entry("ammo_9mm",40,5)
	reserve.grid_x=0
	reserve.grid_y=0
	state.inventory=[owned,vest,backpack,reserve]
	for slot in state.equipped:state.equipped[slot]=""
	state.equipped.secondary=owned.uid
	state.equipped.vest=vest.uid
	state.equipped.backpack=backpack.uid
	state.active_weapon_slot="secondary"
	owned.grid_x=-1;owned.grid_y=-1
	vest.grid_x=-1;vest.grid_y=-1
	backpack.grid_x=-1;backpack.grid_y=-1
	var before := state.serialize()
	check(Loadout.saved_choice("carry")=="standard","a legacy result retries with a free preset")
	Loadout.equip(state,Loadout.saved_choice("carry"))
	var challenge_gun := state.get_active_weapon()
	check(challenge_gun.id=="m4a1" and challenge_gun.uid!=owned.uid and not challenge_gun.has("weapon_skin"),"challenge uses standard issued weapon, excluding the formal weapon")
	check(state.get_equipped("vest").is_empty() and state.armor()==0.0 and state.armor_for_slot("vest")==0.0 and state.max_shield()==0.0,"personal armor stays in the formal loadout")
	check(state.health==900.0 and state.max_health()==900.0 and state.stamina==270.0 and state.max_stamina()==270.0,"health and stamina use current character growth")
	check(is_equal_approx(state.move_speed(),1.4) and is_equal_approx(state.capacity(),22.86) and state.encumbrance_multiplier()==1.0,"walk speed and load capacity inherit character growth without weight penalties or gear bonuses")
	check(state.operator_bonus("damage")==2.0 and state.weapon_stats()==Loadout.weapon_stats({"id":"m4a1"}),"available role damage bonus leaves the shared weapon statistics unchanged")
	state.select_weapon("secondary")
	check(state.get_active_weapon().id=="glock17","the secondary issued pistol is usable")
	state.select_weapon("weapon")
	check(state.unequip("weapon")=="挑战配装已锁定。" and state.get_active_weapon()==challenge_gun,"issued gear stays locked in its slot")
	challenge_gun.ammo=0
	check(state.ammo_available(challenge_gun)>0 and state.count_item("ammo_9mm")==0,"no owned bullets consumed by infinite reserve")
	state.reload_weapon(challenge_gun.uid)
	check(challenge_gun.ammo==state.weapon_stats().magazine and challenge_gun.ammo_rarity==0,"reload into full normalized magazine")
	state.stamina=100.0
	state.tick(1.0,true)
	check(state.stamina==84.0,"fixed sprint drain")
	state.tick(1.0,false)
	check(is_equal_approx(state.stamina,103.32),"stamina recovery uses both talent sources without equipment")
	check(not state.serialize().has("challenge_kit"),"challenge mode is never serialized")
	state.deserialize(before,"extraction")
	check(not state.challenge_kit and state.max_health()==900.0 and state.move_speed()>1.0,"official growth is restored")
	check(state.get_active_weapon().uid==owned.uid and state.get_active_weapon().ammo==21 and state.count_ammo("ammo_9mm",5)==40,"old UID, ammunition and gear restored")
	await check_combat_cadence()
	print("BOSS_CHALLENGE_LOADOUT %d checks / %d failures"%[checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func check_combat_cadence() -> void:
	var game = load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("homeward-challenge-cadence-%d"%OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	await process_frame
	# The timing harness steps several minutes without yielding to the audio mixer.
	game.audio.set_process(false)
	game.audio.sounds.clear()
	for music in game.audio.music_players:
		music.stop()
		music.stream=null
	game.audio.music_cache.clear()
	game.start_mode("extraction",false)
	game.skip_tutorial()
	var started: bool = game.start_boss_challenge("breaker",0,"standard")
	check(started,"open real arena for timing checks")
	if started:
		for fps in [30,60,120]:
			for setup in [["standard","weapon",100.0],["close","weapon",120.0],["close","secondary",120.0],["precision","weapon",110.0],["precision","secondary",100.0]]:
				var actual := measure_cadence(game,int(fps),str(setup[0]),str(setup[1]))
				check(absf(actual-float(setup[2]))<1.0,"real damage per second at %d FPS (%s %s): %.3f"%[fps,setup[0],setup[1],actual])
		game.boss_challenge_run.stop("测试结束",false)
	await create_timer(0.25).timeout
	game.queue_free()
	await process_frame

func measure_cadence(game,fps: int,kit: String,slot: String) -> float:
	var run = game.boss_challenge_run
	Loadout.equip(game.state,kit)
	game.state.select_weapon(slot)
	game.cooldown=0.0
	game.reload_timer=0.0
	game.raid_elapsed=0.0
	run.hit_grace=1000.0
	run.target.health=200000.0
	game.player_pos=run.center+Vector2.DOWN*52.0
	var stats: Dictionary = game.player_weapon_stats()
	var target_hits := maxi(1,int(stats.magazine))*4+1 if stats.kind=="gun" else 81
	var hits := 0
	var first_frame := 0
	var first_health := 0.0
	for frame in range(fps*120):
		var before: float = run.target.health
		game._tick_game(1.0/fps)
		game.player_facing=Vector2.UP
		game._attack()
		if run.target.health>=before:continue
		hits+=1
		if hits==1:
			first_frame=frame
			first_health=run.target.health
		if hits==target_hits:
			return (first_health-float(run.target.health))*fps/float(frame-first_frame)
	return -1.0
