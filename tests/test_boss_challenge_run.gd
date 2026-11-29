extends SceneTree

const Rules = preload("res://scripts/boss_challenge_rules.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks+=1
	if condition:return
	failures+=1
	push_error(description)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-boss-challenge-run-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"首领挑战验收").is_empty(),"isolated profile")
	game.expedition.credits=0
	game.state.skills.health=12
	game.state.skills.stamina=4
	game.state.skills.speed=5
	var gear: Dictionary = game.state.get_active_weapon()
	gear.upgrade=100
	gear.rarity=6
	game.state.add_item("medkit",1,1)
	game.state.add_item("ammo_9mm",10,5)
	game.state.health=84.0
	game.state.stamina=76.0
	var base_position: Vector2=game.player_pos
	var base_objects: Array=game.world.objects
	var official: Dictionary=game.state.serialize()
	official.erase("next_uid")
	for boss: String in Rules.ROSTER:
		for difficulty in Rules.DIFFICULTIES.size():
			check(game.start_boss_challenge(boss,difficulty,"standard"),"enter for free "+boss+str(difficulty))
			var battle=game.boss_challenge_run
			check(battle.zone()==Rules.ROSTER[boss] and battle.arena.visible and not game.world.visible,"themed arena opens")
			check(game.zombies.size()==1 and game.zombies.front().boss_variant==boss,"only the selected boss spawns")
			check(game.state.health==220.0 and game.state.stamina==120.0 and is_equal_approx(game.state.move_speed(),1.05),"role attributes come from profile growth")
			check(battle.remaining_health()==Rules.HEALTH[difficulty] and battle.total_health()==Rules.HEALTH[difficulty],"fixed total life")
			check(game.expedition.credits==0 and game.state.get_active_weapon().id=="m4a1","preset doesn't draw from the official stash or wallet")
			for size in [Vector2(1024,768),Vector2(1600,900),Vector2(1920,1080),Vector2(3840,2160)]:
				var visible: Vector2=size/battle.camera_zoom(size)
				check(visible.x<=760.01 and visible.y<=540.01,"challenge has a reduced field of view at "+str(size))
				var middle: Vector2=battle.camera_position(size,battle.center)
				var focus: Vector2=battle.camera_position(size,battle.center+Vector2(30,-35))
				check(focus!=middle,"camera follows player movement at "+str(size))
				for heading in range(8):
					var near_edge: Vector2=battle.center+Vector2.from_angle(heading*TAU/8.0)*478.0
					var view_center: Vector2=battle.camera_position(size,near_edge)
					var bounds: Rect2=Rect2(view_center-visible*.5,visible)
					var arena_box := Rect2(battle.center-Vector2.ONE*battle.RADIUS,Vector2.ONE*battle.RADIUS*2.0)
					check(arena_box.grow(.01).encloses(bounds),"camera stops before its viewport crosses the arena bounds")
			var starts: float=battle.remaining_health()
			for step in range(15):battle.tick(1.0/60.0)
			var emitter: Vector2 = battle.target.pos
			check((emitter!=battle.center)==(difficulty>=1),"boss repositions only on normal and above")
			game.player_pos=emitter+Vector2(0,125)
			game.player_facing=game.player_pos.direction_to(emitter)
			game._attack()
			check(battle.remaining_health()<starts,"a real projectile can hit the challenge boss")
			check_thresholds(battle, Rules.trial_thresholds(difficulty), Rules.two_forms(boss,difficulty))
			var skill_supply := Rules.reward_item(boss,difficulty)
			var before := count_material(skill_supply)
			var history_size: int=game.expedition.history.size()
			game._hit_enemy(battle.target,Rules.HEALTH[difficulty])
			check(battle.pending_victory,"final lethal hit queues victory")
			game._hit_enemy(battle.target,Rules.HEALTH[difficulty])
			await process_frame
			check(not battle.active and same_loadout(official),"victory restores the official loadout, health and supplies")
			check(is_same(game.world.objects,base_objects) and game.player_pos==base_position,"base map was never regenerated")
			check(count_material(skill_supply)==before+Rules.reward_count(difficulty) and game.expedition.history.size()==history_size,"reward settles once without recording the challenge as a raid")
			check(battle.current_result().reward_id==skill_supply,"result displays the exact reward")
			check(battle.current_result().saved,"result persists")
			var disk: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
			check(not disk.raid.active and disk.active_zone=="base" and disk.expedition.credits==0,"disk snapshot remains the official profile")
	test_healing()
	test_terrain()
	test_failed_outcomes(official)
	print("BOSS_CHALLENGE_RUN %d checks / %d failures"%[checks,failures])
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

func check_thresholds(battle,thresholds: Array,two_forms: bool) -> void:
	for index in thresholds.size():
		var threshold: float = thresholds[index]
		check(battle.next_trial_threshold()==threshold,"the next gate is shown in descending order")
		if two_forms and threshold<.40:
			game._hit_enemy(battle.target,battle.total_health()*2)
			var form_health: float = battle.total_health()*.40
			check(battle.target.boss_form==2 and battle.remaining_health()==form_health and not battle.in_trial,"damage cannot start a later-form gate before rebirth")
			game._hit_enemy(battle.target,battle.total_health()*2)
			check(battle.remaining_health()==form_health and not battle.pending_victory,"rebirth blocks damage")
			for step in range(59):battle.tick(1.0/60.0)
		var gate_health: float = battle.total_health()*threshold
		game._hit_enemy(battle.target,battle.total_health()*2)
		check(battle.in_trial and battle.completed_trials==index+1 and battle.remaining_health()==gate_health and not battle.pending_victory,"a burst cannot skip or advance past the current gate")
		check(battle.barrage.trial_remaining()==10.0 and battle.barrage._events.is_empty(),"entry starts a fresh ten-second schedule")
		game._hit_enemy(battle.target,250)
		check(battle.remaining_health()==gate_health,"boss is immune during the mechanic")
		battle.hit_grace=11.0
		for step in range(599):battle.tick(1.0/60.0)
		check(battle.in_trial and not battle.pending_victory,"mechanic stays active through the last fixed step")
		battle.tick(1.0/60.0)
		check(not battle.in_trial and battle.barrage._events.is_empty() and battle.barrage._hazards.is_empty(),"mechanic ends without leaving hazards behind")
	check(battle.next_trial_threshold()==0.0 and battle.completed_trials==thresholds.size(),"no extra mechanics appear after the configured gates")

func count_material(id: String) -> int:
	var amount := 0
	for item: Dictionary in game.expedition.warehouse:
		if item.id==id:amount+=int(item.qty)
	return amount

func same_loadout(official: Dictionary) -> bool:
	var current: Dictionary=game.state.serialize()
	current.erase("next_uid")
	return current==official

func test_healing() -> void:
	game.start_boss_challenge("frost",2,"precision")
	var battle=game.boss_challenge_run
	game._quick_use("medical")
	check(battle.heal_remaining==0.0,"full life doesn't consume an aid")
	battle.receive_hit(60.0,battle.center)
	battle.receive_hit(60.0,battle.center)
	check(game.state.health==160.0,"overlap is suppressed by protection")
	game._quick_use("medical")
	check(game.medicine_progress().remaining==2.0,"first aid starts a two-second readout")
	for step in range(33):battle.tick(1.0/60.0)
	battle.receive_hit(30.0,battle.center,1.0)
	check(battle.heal_remaining==0.0 and battle.heal_available and is_equal_approx(battle.movement_scale(),.72),"real hit after grace interrupts aid and frost slows movement")
	for step in range(30):battle.tick(1.0/60.0)
	game.player_pos=battle.center+Vector2(350,-210)
	battle.barrage.sync_player(game.player_pos)
	game._quick_use("medical")
	for step in range(119):battle.tick(1.0/60.0)
	check(battle.heal_available and game.state.health==130.0,"aid does not apply early")
	battle.tick(1.0/60.0)
	check(not battle.heal_available and game.state.health==190.0,"one aid heals exactly sixty")
	game._quick_use("medical")
	check(battle.heal_remaining==0.0,"aid is limited to one completed application")
	game.abandon_raid()

func test_terrain() -> void:
	for difficulty in [1,2,3]:
		game.start_boss_challenge("michael",difficulty,"standard")
		var battle=game.boss_challenge_run
		var cover: Rect2 = battle.arena.COVER.heaven[1]
		var middle: Vector2 = battle.center+cover.get_center()
		var entry_point := middle-Vector2(112,0)
		var far_point := middle+Vector2(112,0)
		check(is_equal_approx(float(battle.arena.cover_hit_fraction(entry_point,far_point,0)),.5-cover.size.x*.5/224.0),"rays hit the cover's visible edge")
		check(not game._line_clear(entry_point,far_point),"intact cover blocks aimed shots")
		var stopped: Vector2=game._move(entry_point,far_point-entry_point,12.0)
		check(stopped.x<middle.x and game._combat_walkable(stopped,12.0),"walking cannot enter cover")
		game.player_pos=far_point
		battle.hit_grace=1000.0
		battle.barrage._recovery=0
		battle.barrage._elapsed_steps=1
		battle.barrage._duration=120
		battle.barrage._blast(2,middle,30.0)
		battle.tick(1.0/60.0)
		check(battle.arena.broken.has(1)==(difficulty>=2),"only hard and extreme boss skills destroy cover")
		check(game._line_clear(entry_point,far_point)==(difficulty>=2),"destroyed cover opens the firing lane")
		game.abandon_raid()

func test_failed_outcomes(official: Dictionary) -> void:
	var material := Rules.reward_item("michael",3)
	check(GameCatalog.quality_tier({"id":material})==6,"extreme reward is rainbow quality")
	var amount := count_material(material)
	check(game.start_boss_challenge("michael",3,"close"),"choose a free close-range preset")
	game.raid_elapsed=Rules.DURATION[3]-.01
	game._tick_raid(.02)
	var battle=game.boss_challenge_run
	check(battle.current_result().reason=="挑战超时" and not battle.active,"time limit routes to challenge result")
	check(same_loadout(official) and count_material(material)==amount,"timeout restores the loadout without reward")
	var retry: Button=game.hud.modal_body.find_child("RetryBossChallenge",true,false)
	check(is_instance_valid(retry),"result has immediate retry")
	if is_instance_valid(retry):retry.pressed.emit()
	check(battle.active and battle.boss_id=="michael" and battle.difficulty==3 and battle.kit=="close","retry uses the exact selected boss, tier, and kit")
	game.state.health=0
	game.return_after_death()
	check(battle.current_result().reason=="阵亡" and same_loadout(official),"death restores the formal equipment")
	check(not game.start_boss_challenge("captain",1,"carry") and not battle.active,"direct personal loadout requests are rejected")
	check(game.start_boss_challenge("captain",1) and battle.kit=="standard","default entrance uses the free standard preset with official weapons equipped")
	check(game._prepare_exit() and not battle.active,"normal game exit restores the official profile")
	check(same_loadout(official) and game.expedition.credits==0 and count_material(material)==amount,"exit makes no change to official items, currency or materials")
	check(game.load_game() and game.state.get_active_weapon().upgrade==100,"existing equipment is still readable after all outcomes")
	check(count_material(material)==amount,"rainbow stones remain in the warehouse after reopening the profile")
