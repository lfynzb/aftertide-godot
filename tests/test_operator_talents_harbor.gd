extends "res://tests/test_combat08.gd"

const Roster = preload("res://scripts/operator_progression.gd")
var folder := "/tmp/homeward-operator-talents-%d" % OS.get_process_id()

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"角色天赋验证").is_empty(),"independent profile created")
	for map_id in Roster.MAP_OPERATORS:
		var operator_id: String = Roster.MAP_OPERATORS[map_id]
		var material: String = game.operators.talent_material(operator_id,"skill")
		var stat_material: String = game.operators.talent_material(operator_id,"stat")
		check(material!=stat_material and GameCatalog.items().has(material) and GameCatalog.items().has(stat_material),"role uses two registered material types")
		check(game.operators.talent_level(operator_id)==0 and game.operators.talent_stats(operator_id).is_empty(),"old/default state begins at the base node")
		check(not game.unlock_operator_talent(operator_id,"stat",3),"cannot learn without payment")
		check(game.state.add_item(material,1,3),"carried material added")
		game.expedition.warehouse.append(game.state._entry(material,5,3))
		check(not game.unlock_operator_talent(operator_id,"stat",3),"skill materials cannot buy attributes")
		game.expedition.warehouse.append(game.state._entry(stat_material,8,4))
		check(game.operators.talent_currency(operator_id,"skill")==6 and game.operators.talent_currency(operator_id,"stat")==8,"material count combines carrying and warehouse by type")
		check(not game.unlock_operator_talent(operator_id,"skill",2),"skill prerequisite enforced")
		check(game.unlock_operator_talent(operator_id,"stat",3),"last stat unlocks independently before first")
		check(not game.unlock_operator_talent(operator_id,"stat",3),"repeat payment rejected")
		for index in range(3):check(game.unlock_operator_talent(operator_id,"stat",index),"independent stat unlocked")
		for index in range(1,4):check(game.unlock_operator_talent(operator_id,"skill",index),"sequential node unlocked")
		check(game.operators.talent_currency(operator_id,"skill")==0 and game.operators.talent_currency(operator_id,"stat")==0,"all materials spent only on their node type")

	game.select_operator("medic")
	check(is_equal_approx(game.state.max_health(),500.0),"medic receives both health bonuses")
	check(is_equal_approx(game.state.operator_bonus("speed"),0.10) and is_equal_approx(game.state.operator_bonus("carry"),0.10),"medic speed and loadout gains applied")
	game.state.health=417
	check(game.save_game(false) and game.load_game(),"new talent save can be read")
	check(game.state.health==500 and game.state.max_health()==500,"loading a wounded shelter save refills the learned health cap")
	check(game.start_profile(2,false,"独立存档").is_empty() and game.operators.talent_level("medic")==0 and game.state.max_health()==100,"new slot inherits no talents")
	check(game.start_profile(1,true).is_empty() and game.operators.talent_level("medic")==3 and game.state.health==500,"return to first career restores talents and full health")
	game.select_operator("weichong")
	check(game.state.max_health()==300 and is_equal_approx(game.state.max_stamina(),110.0),"Weichong has independent attribute totals")
	var weapon:Dictionary=game.state.get_active_weapon()
	var normal_damage:float=GameCatalog.weapon_stats(weapon).damage
	check(is_equal_approx(float(game.player_weapon_stats().damage),normal_damage*1.20),"both damage nodes apply once to player damage")
	game.select_operator("monkey")
	check(is_equal_approx(game.state.operator_bonus("speed"),0.20) and game.state.operator_bonus("damage")==0,"role switch removes old modifiers and applies both speed nodes")
	game.select_operator("dualgun")
	game.state.stamina=0.0
	game.state.tick(1.0,false,false)
	check(is_equal_approx(game.state.stamina,14.4) and game.state.max_health()==300.0 and is_equal_approx(game.state.operator_bonus("speed"),.1),"dual gunner regeneration, life and speed nodes apply")
	game.select_operator("xuanwu")
	check(game.state.max_health()==700.0 and is_equal_approx(game.state.operator_bonus("carry"),.1),"guardian receives all three life nodes and carrying gain")

	game.expedition.credits=100000000
	game.deploy_raid("harbor","normal")
	game.hud.close_panels()
	game.paused=false
	game.focus_paused=false
	center=find_clear()
	check(game.world.is_walkable(center,90),"clear combat fixture")
	test_dualgun_growth()
	test_xuanwu_growth()
	test_medic_growth()
	test_blink_growth()
	test_monkey_growth()
	check(not game.unlock_operator_talent("medic","stat",0),"cannot change talents during an action")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	print("OPERATOR_TALENTS %d checks / %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func test_dualgun_growth() -> void:
	game.operators.select("dualgun")
	game.player_pos=center
	game.player_facing=Vector2.RIGHT
	game.zombies=[]
	var original_weapon: Dictionary = game.state._entry("glock17",1,0)
	original_weapon.ammo=7
	game.state.receive_and_equip(original_weapon,"secondary")
	game.state.select_weapon("secondary")
	var stock: Dictionary = game.state.serialize()
	var talent_before: Dictionary = game.operators.talents.dualgun.duplicate()
	for level in range(4):
		game.operators.talents.dualgun.skill=level
		game.operators.reset_combat()
		game.reload_timer=2.0
		game.reload_uid=original_weapon.uid
		check(game.use_operator_skill() and game.reload_timer==0.0,"summoning guns restarts a regular reload safely")
		check(game.operators.divine_remaining==[5.0,5.0,10.0,10.0][level] and game.player_weapon_stats().damage==[50.0,70.0,70.0,100.0][level],"duration and damage match talent level")
		game.select_weapon_slot("weapon")
		game._attack()
		game._reload()
		check(game.effects.back().kind=="tracer" and game.reload_timer==0.0,"temporary guns fire while reserves are empty")
		check(game.state.serialize()==stock and game.combat_weapon().operator_weapon,"casting, firing, reloading and swapping never mutate ordinary guns")
		game.operators.tick(game.operators.divine_duration())
		check(game.combat_weapon().get("uid","")==original_weapon.uid and game.state.active_weapon_slot=="secondary","timer restores original weapon")
	game.operators.talents.dualgun=talent_before
	game.operators.reset_combat()
	game.use_operator_skill()
	game.operators.tick(1.0)
	check(game.save_game(false) and game.load_game(),"timed divine cast saves and reloads")
	check(game.operators.divine_remaining==9.0 and game.combat_weapon().operator_weapon and game.state.inventory==stock.inventory and game.state.equipped==stock.equipped,"save keeps the timer separate from the original gun")
	game.focus_paused=false
	game.paused=false
	game.hud.close_panels()

func test_xuanwu_growth() -> void:
	game.operators.select("xuanwu")
	game.player_pos=center
	game.player_facing=Vector2.RIGHT
	var target: Dictionary = enemy("gunner",center+Vector2(55,0))
	var distant: Dictionary = enemy("gunner",center+Vector2(196,0))
	var target_health: float = target.health
	game.zombies=[target,distant]
	var talent_before: Dictionary = game.operators.talents.xuanwu.duplicate()
	var damage_scale: float = game._combat_settings().damage
	for level in range(4):
		game.operators.talents.xuanwu.skill=level
		game.operators.reset_combat()
		target.pos=center+Vector2(55,0)
		var cap: float = [500.0,500.0,1000.0,2000.0][level]
		check(game.use_operator_skill() and game.operators.guardian_shield==cap,"guardian shields use a fixed raw cap")
		var health: float = game.state.health
		var shield: float = game.state.shield
		game._hurt_player(200.0/damage_scale,0)
		check(is_equal_approx(game.operators.guardian_shield,cap-200.0) and game.state.health==health and game.state.shield==shield,"independent guardian shields absorb before armor or ordinary shield")
		game._hurt_player(cap/damage_scale,0)
		check(game.operators.guardian_shield==0.0 and game.state.health<health,"only damage exceeding the cap reaches normal armor")
		check((target.pos.distance_to(center)>60.0)==(level>=1) and distant.pos==center+Vector2(196,0),"only upgraded broken shields knock enemies inside the radius back")
		check(target.health==target_health,"knockback does not hurt enemy")
	game.operators.talents.xuanwu=talent_before
	game.operators.reset_combat()
	target.pos=center+Vector2(55,0)
	game.state.health=game.state.max_health()
	game.use_operator_skill()
	game.operators.tick(8.0)
	check(game.operators.guardian_shield==0.0 and target.pos==center+Vector2(55,0),"expiration has no knockback or shield refill")
	game.operators.reset_combat()
	game.use_operator_skill()
	game._hurt_player(375.0/damage_scale,0)
	game.operators.tick(2.0)
	check(game.save_game(false) and game.load_game(),"partly used guardian effect saves and reloads")
	check(is_equal_approx(game.operators.guardian_shield,1625.0) and game.operators.guardian_remaining==6.0,"save never refreshes guardian protection or duration")
	game.paused=false
	game.focus_paused=false
	game.hud.close_panels()

func test_medic_growth() -> void:
	game.operators.select("medic")
	game.player_pos=center
	game.state.health=200
	check(game.use_operator_skill(),"medic activates normally")
	game.player_pos+=Vector2(40,0)
	game.operators.tick(1.0)
	check(game.operators.smoke_center==game.player_pos and game.state.health==210,"moving cloud tracks player and heals ten per second")
	game.player_pos+=Vector2(40,0)
	game.operators.tick(1.0)
	var smoke_center: Vector2=game.operators.smoke_center
	game.player_pos=smoke_center+Vector2(250,0)
	game.operators.reveal_by_shot()
	game.operators.tick(1.0)
	check(game.operators.smoke_center==smoke_center and game.operators.smoke_radius()==350,"cloud stops after two seconds and cover radius doubles")
	check(not game.player_is_concealed() and game.state.health==230,"gunfire reveals only; heals within enlarged smoke")
	game.player_pos=smoke_center+Vector2(351,0)
	game.operators.tick(1.0)
	check(game.state.health==230,"smoke cannot heal outside its radius")

func test_blink_growth() -> void:
	game.operators.select("weichong")
	game.player_pos=center
	game.player_facing=Vector2.RIGHT
	var start: Vector2 = game.player_pos
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_SPACE
	press.pressed=true
	game._unhandled_input(press)
	check(game.operators.blink_aiming and game.player_pos==start,"pressing space shows aim without moving")
	check(game.operators.release_blink_aim(Vector2.RIGHT),"releasing uses the chosen direction")
	check(game.player_pos.x>start.x and game.operators.blink_charges==1 and game.operators.blink_guard_remaining==2.0,"full talent tier provides one spare charge and two seconds invulnerability")
	game.operators.tick(.25)
	check(game.operators.activate(Vector2.LEFT),"second charge usable while recharging")
	check(game.operators.blink_guard_remaining==2.0 and game.operators.blink_charges==0,"second cast refreshes duration without adding it")
	var health: float=game.state.health
	game._hurt_player(10.0)
	check(game.state.health==health,"enemy damage blocked during invulnerability")
	game.operators.on_kill()
	check(game.operators.blink_charges==1,"kill restores one charge")
	game.operators.tick(18.0)
	check(game.operators.blink_charges==2 and game.operators.blink_guard_remaining==0,"natural recharge restores remaining charge")
	game.operators.deserialize({"id":"weichong","blink_guard_remaining":1.0})
	game.player_pos=center
	var expected: Vector2=game.operators._blink_destination(game.get_global_mouse_position()-game.player_pos)
	game._unhandled_input(press)
	var release := InputEventKey.new()
	release.physical_keycode=KEY_SPACE
	game._unhandled_input(release)
	check(game.player_pos==expected and game.player_pos!=center,"actual key release casts at the previewed point")
	check(not game.operators.blink_protected(),"base blink and legacy save have no invulnerability")

func test_monkey_growth() -> void:
	game.operators.talents={"monkey":{"skill":3,"stats":[3]}}
	game.operators.select("monkey")
	game.player_pos=center
	game.state.health=game.state.max_health()
	check(game.use_operator_skill(),"monkey activates normally")
	check(is_equal_approx(game.operators.decoy_max_health,720.0),"decoy health doubles after role max health is applied")
	game.operators.tick(16.0)
	check(game.operators.decoy_active() and not game.operators.player_concealed(),"untouched clone persists after stealth and base lifetime")
	var target: Dictionary=enemy("gunner",center+Vector2(40,0))
	var far: Dictionary=enemy("gunner",center+Vector2(170,0))
	target.health=1000.0
	target.loadout=[game.state._entry("vest",1,0)]
	far.health=1000.0
	game.zombies=[target,far]
	check(game._enemy_targets_decoy(target),"persistent clone still attracts enemies")
	game.operators.damage_decoy(10000.0)
	check(not game.operators.decoy_active() and game.operators.decoy_blast_remaining>0,"destruction triggers distinct explosion")
	check(target.health>500 and target.health<1000 and far.health==1000,"500 base damage respects armor and range")
	var remaining:float=target.health
	game.operators.damage_decoy(10000.0)
	check(target.health==remaining and game.state.health==game.state.max_health(),"explosion can trigger only once and won't harm the player")
