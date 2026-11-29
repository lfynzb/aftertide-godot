extends "res://tests/test_combat08.gd"

const Forge := preload("res://scripts/forge_gear.gd")
const Combat := preload("res://scripts/melee_combat.gd")

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-patterns-%d"%OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"神铸近战测试").is_empty(),"isolated formal profile")
	game.expedition.credits=10000000
	game.deploy_raid("harbor","normal",0)
	game.hud.close_panels()
	center=find_clear()
	for zone: String in ["lab","harbor","hell","heaven"]:
		for frames: int in [1,32]:
			probe(zone,false,frames)
		probe(zone,true,32)
	test_hammer_wave()
	test_flight_snapshot()
	test_cover()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.3).timeout
	print("Forge melee patterns · %d checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)

func slots(zone: String,full: bool) -> Dictionary:
	reset_player(center)
	var pairs := {"weapon":"melee"}
	if full:pairs.merge({"helmet":"helmet","vest":"vest","legs":"legs","secondary":"gun"})
	for slot: String in pairs:
		var item: Dictionary=game.state._entry(Forge.item_id(zone,pairs[slot]),1,6)
		game.state.inventory.append(item)
		game.state.equipped[slot]=item.uid
	game.state.active_weapon_slot="weapon"
	game.state.stamina=100.0
	game.player_facing=Vector2.RIGHT
	game.rng.seed=123
	return game.player_weapon_stats()

func target_at(id: String,offset: Vector2) -> Dictionary:
	var z:=enemy("zombie",center+offset)
	z.merge({"id":id,"health":50000.0,"max_health":50000.0,"biological_schema":2,"normal_loadout_checked":true,"innate_armor":0.0},true)
	return z

func probe(zone: String,full: bool,frames: int) -> void:
	var stats:=slots(zone,full)
	var near: Vector2
	var gap: Vector2
	match zone:
		"lab":near=Vector2(.58,0);gap=Vector2(.32,.56)
		"harbor":near=Vector2(.46,.35);gap=Vector2(-.6,0)
		"hell":near=Vector2(.88,.34);gap=Vector2(.91,0)
		"heaven":near=Vector2(.48,-.39);gap=Vector2(.48,0)
	var reach:float=stats.range
	var hit:=target_at("hit",near*reach)
	var miss:=target_at("miss",gap*reach)
	# Rotate the large powered target back into the open test lane.
	if full and zone=="hell":
		game.player_facing=Vector2.LEFT
		game.player_pos+=Vector2(190,0)
		hit.pos=game.player_pos-near*reach
		miss.pos=game.player_pos-gap*reach
	game.zombies=[hit,miss]
	game._attack()
	var stroke: Dictionary=game.effects[0]
	check(stroke.get("forge_powered",false)==full,zone+" correct unbound/bound attack")
	check(hit.health==50000 and miss.health==50000,zone+" no damage before blade arrives")
	var before:float=hit.health
	for i in range(frames):game._tick_effects((float(stroke.max)+.001)/frames)
	check(hit.health<before and miss.health==50000,zone+" shape hits its track but leaves gap; frames "+str(frames))
	check(stroke.victims.count("hit")==1,zone+" receives one direct contact")
	var copy:=target_at("control",Vector2.ZERO)
	game._apply_weapon_hit(copy,stroke.damage,-1,"vest",0.0,stroke.critical,GameCatalog.MELEE_ARMOR_BYPASS,true,stroke.element,stroke.element_stage,false,false,stroke.critical_multiplier,stroke.element_flat,stroke.set_ratio,stroke.set_element)
	check(is_equal_approx(float(copy.health),float(hit.health)),zone+" equal to one direct strike after all tracks")

func test_hammer_wave() -> void:
	var stats:=slots("harbor",false)
	var close:=target_at("close",Vector2(.46,0)*float(stats.range))
	var far:=target_at("far",Vector2(.46,.50)*float(stats.range))
	game.zombies=[far,close]
	game._attack()
	var attack: Dictionary=game.effects[0]
	var duration:float=attack.max
	game._tick_effects(duration*.40)
	check(close.health<50000 and far.health==50000,"wave hits the slam point before the outer ring")
	var health:float=close.health
	game._tick_effects(duration*.55)
	check(close.health==health and far.health<50000,"moving crest reaches the outer target once")

func test_cover() -> void:
	slots("harbor",true)
	var blocked:=target_at("behind wall",Vector2(144,0))
	game.zombies=[blocked]
	game.world.structures.append({"type":"workbench","pos":center+Vector2(70,0),"rotation":0})
	game._attack()
	game._tick_effects(.6)
	check(blocked.health==50000,"a wall stops the slam and shields targets behind it")
	game.world.structures.pop_back()

func test_flight_snapshot() -> void:
	var stats:=slots("heaven",false)
	var weapon: Dictionary=game.state.get_active_weapon()
	weapon.element="dark"
	weapon.element_stage=3
	weapon.affixes=[]
	for i in range(5):weapon.affixes.append({"id":"resonance_dark","value":1,"rarity":6})
	var hit:=target_at("scythe_target",Vector2(.48,-.39)*float(stats.range))
	game.zombies=[hit]
	game._attack()
	var stroke: Dictionary=game.effects[0]
	check(stroke.resonance_counts.dark==5,"outbound scythe snapshots all five darkness marks")
	weapon.affixes=[]
	game.state.equipped.weapon=""
	game._tick_effects(float(stroke.max))
	var shadow:=target_at("control",Vector2.ZERO)
	game._apply_weapon_hit(shadow,stroke.damage,-1,"vest",0.0,stroke.critical,GameCatalog.MELEE_ARMOR_BYPASS,true,"dark",3,false,false,stroke.critical_multiplier,0,0,"",{"dark":5})
	check(hit.health<50000 and is_equal_approx(float(hit.health),float(shadow.health)),"changing loadout during return keeps the original damage snapshot")
