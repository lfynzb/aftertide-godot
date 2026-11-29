extends SceneTree

const Cast := preload("res://scripts/raid_boss_cast.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(passed: bool, message: String) -> void:
	checks+=1
	if passed:return
	failures+=1
	push_error(message)

func run() -> void:
	for signature: String in Cast.FIELD_PATTERNS:
		var names: Array[String] = []
		for index in range(3):
			var cast := Cast.new()
			var point := Vector2(232.0,0.0)
			check(cast.begin(signature,"",3,index,Vector2.ZERO,point,1,183,_open),"starts "+signature)
			names.append(cast.attack_name())
			check(cast._events.all(func(event):return int(event.at)>=66 and event.kind not in ["catastrophe","boss_move"]),"terrain-friendly warning for "+cast.attack_name())
			for step in range(Cast.MAX_CAST_STEPS+2):
				if not cast.active():break
				cast.advance(1.0/60.0,point,point,Vector2.INF)
			check(not cast.active(),"finite duration for "+cast.attack_name())
		check(names[0]!=names[1] and names[1]!=names[2] and names[0]!=names[2],"three distinct attacks for "+signature)
	check(_beam_hits(_open)==1,"live tracking beam can hit once across the warning/active phases")
	check(_beam_hits(_wall)==0,"a solid wall clips both the tracking beam and its damage")

	var game = load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-62-field-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"首领战区招式验证").is_empty(),"isolated game profile")
	game.raid_tier="no_return"
	for map_id: String in Cast.ZONE_SIGNATURES:
		game.raid_depth=3
		game._switch_raid_world(map_id,true)
		game.in_raid=true
		var variants := 0
		for boss: Dictionary in game.zombies:
			if boss.kind!="boss":continue
			var point := _attack_point(game,boss.pos)
			if not point.is_finite():continue
			variants+=1
			game.player_pos=point
			boss.alert=6.0
			boss.cooldown=0.0
			var old_boss := boss.duplicate(true)
			game.raid_depth=2
			game._update_boss(old_boss,.017,game._combat_settings())
			check(not old_boss.has("raid_cast"),"depth two uses existing attacks")
			game.raid_depth=3
			game._update_boss(boss,.017,game._combat_settings())
			check(boss.has("raid_cast") and boss.boss_action=="raid_signature","depth three casts in "+map_id+" / "+str(boss.boss_variant))
			if boss.has("raid_cast"):
				var snapshot: Dictionary=game._snapshot_zone()
				check(not str(snapshot.enemies).contains("raid_cast"),"ephemeral pattern never enters saves")
			game._boss_begin_leash(boss)
			check(not boss.has("raid_cast"),"leash clears pending and active attacks")
		check(variants>0,"map has tested open boss paths in "+map_id)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.audio.set_process(false)
	await create_timer(.15).timeout
	game.queue_free()
	await process_frame
	print("RAID_BOSS_CAST_62 %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _beam_hits(walkable: Callable) -> int:
	var cast := Cast.new()
	var point := Vector2(232.0,0.0)
	cast.begin("michael","",3,0,Vector2.ZERO,point,1,183,walkable)
	var hits := 0
	for step in range(Cast.MAX_CAST_STEPS):
		if not cast.active():break
		var result := cast.advance(1.0/60.0,point,point,Vector2.INF)
		hits+=result.hits.size()
	return hits

func _open(_point: Vector2, _clearance: float) -> bool:
	return true

func _wall(point: Vector2, _clearance: float) -> bool:
	return point.x<100.0 or point.x>118.0

func _attack_point(game,origin: Vector2) -> Vector2:
	for distance: float in [210.0,175.0,130.0,98.0]:
		for rotation in range(16):
			var point := origin+Vector2.from_angle(TAU*rotation/16.0)*distance
			if game.world.is_walkable(point,12.0) and game._line_clear(origin,point):
				return point
	return Vector2.INF
