extends SceneTree

const Rooms := preload("res://scripts/forge_rooms.gd")
const World := preload("res://scripts/world.gd")
const Barrage := preload("res://scripts/boss_barrage.gd")
const SHIELD_ROOMS := ["dam_forge_5","harbor_forge_10","heaven_forge_5"]
const AIM := Vector2(864,640)
var checked := 0
var failed := 0

class AudioProbe extends RefCounted:
	func play_sfx(_key: String,_level: float): pass

class ArenaProbe extends RefCounted:
	var player_pos := AIM
	var world
	var audio := AudioProbe.new()
	var zombies: Array = []
	var hits := 0
	var last_damage := 0.0
	var gun_used := ""
	func _enemy_move_toward(_z,_point,_delta): return Vector2.ZERO
	func _move(from,vector,_radius): return from+vector
	func _enemy_combat_profile(_z): return {"damage_mult":1.0}
	func _raid_enemy_damage_scale(_z): return 1.0
	func _hurt_by_enemy(damage,_tier,_part,_pen,_source):
		hits += 1
		last_damage = damage
	func _effect(_type,_place,_color,_duration,_text = ""): pass
	func forge_note_mechanism(_enemy,gun): gun_used = gun
	func _line_clear(a: Vector2,b: Vector2,radius: float = 3.0) -> bool:
		var steps := maxi(1,ceili(a.distance_to(b)/8.0))
		for i in range(1,steps+1):
			if not world.is_walkable(a.lerp(b,float(i)/steps),radius):
				return false
		return true

func _initialize() -> void:
	evaluate.call_deferred()

func check(ok: bool,note: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error(note)

func guardian(room: String,health: float = 920.0) -> Dictionary:
	return {"id":room+"_boss","boss_variant":room+"_boss","kind":"boss","health":health,
		"max_health":1000.0,"pos":Rooms.THRONE,"facing":Vector2.DOWN,"forge_cooldown":0.0}

func end_cast(game: ArenaProbe,z: Dictionary) -> void:
	for beat in range(3):
		var remaining := float(z.get("forge_timer",0.0))
		if remaining <= 0.0:
			return
		Rooms.advance_boss(game,z,remaining+0.001)
	check(float(z.get("forge_timer",0.0)) <= 0.0,"Unending cast "+str(z.id))

func covered_by_mark(position: Vector2,shapes: Array) -> bool:
	for shape: Array in shapes:
		var a := Vector2(shape[0],shape[1])
		var b := Vector2(shape[2],shape[3])
		var closest := a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(position,a,b)
		if position.distance_to(closest) <= shape[4]+8.0:
			return true
	return false

func threatened(game: ArenaProbe,z: Dictionary,room: String,point: Vector2,shapes: Array) -> bool:
	if not covered_by_mark(point,shapes):
		return false
	if room in SHIELD_ROOMS and not game._line_clear(z.pos,point):
		return false
	return room != "heaven_forge_5" or point.distance_to(Rooms._shelter(z)) > 68

func reachable_safety(game: ArenaProbe,z: Dictionary,room: String,shapes: Array) -> bool:
	# Check the whole swept path with a player's actual radius; an unwalkable endpoint is no escape.
	if not threatened(game,z,room,AIM,shapes):
		return true
	var reach := float(z.forge_timer)*140.0
	for fraction: float in [0.4,0.75,1.0]:
		for angle in range(24):
			var endpoint := AIM+Vector2.RIGHT.rotated(TAU*angle/24.0)*reach*fraction
			if game._line_clear(AIM,endpoint,12.0) and not threatened(game,z,room,endpoint,shapes):
				return true
	return false

func check_beat(game: ArenaProbe,z: Dictionary,room: String) -> Vector2:
	var shapes := Rooms._shapes(z,room)
	var label := "%s/%s/%s" % [room,z.get("forge_move",z.forge_sequence),z.get("forge_beat",0)]
	check(not shapes.is_empty(),label+" visible geometry")
	check(reachable_safety(game,z,room,shapes),label+" has a reachable opening before impact")
	# Probe the entire room, including behind cover, on and off the shared capsule silhouette.
	var points := PackedVector2Array([AIM])
	for x in range(230,1420,91):
		for y in range(215,1040,83):
			points.append(Vector2(x,y))
	var hit_point := Vector2.INF
	var mismatch := 0
	var clear_samples := 0
	var mark_samples := 0
	for point: Vector2 in points:
		if not game.world.is_walkable(point,12): continue
		var expected := threatened(game,z,room,point,shapes)
		var probe := z.duplicate(true)
		probe.forge_hit = false
		game.player_pos = point
		var prior := game.hits
		Rooms._strike(game,probe,room)
		if expected:
			mark_samples += 1
			hit_point = point
			if game.hits != prior+1 or game.last_damage != (24.0 if room.ends_with("_5") else 31.0):
				mismatch += 1
		else:
			clear_samples += 1
			if game.hits != prior: mismatch += 1
	check(mark_samples>0 and clear_samples>0,label+" has both danger and free floor")
	check(mismatch==0,"%s: %d warning/hit mismatches" % [label,mismatch])
	game.player_pos = AIM
	return hit_point

func rotations(game: ArenaProbe,room: String,health: float) -> void:
	var z := guardian(room,health)
	var inner := room.ends_with("_10")
	game.zombies = [z]
	game.player_pos = AIM
	var moves: Array = []
	var geometries: Array = []
	var double_beat := false
	for cast in range(4 if inner else 2):
		game.player_pos = AIM
		Rooms.advance_boss(game,z,float(z.get("forge_cooldown",0))+0.01)
		check(int(z.get("forge_sequence",0))==cast+1 and float(z.get("forge_timer",0))>=0.85,room+" starts a readable cast")
		if z.get("forge_timer",0.0)<=0: return
		moves.append(z.get("forge_move",""))
		geometries.append(JSON.stringify(Rooms._shapes(z,room)))
		var start_health := float(z.health)
		var dealt := 0
		for beat in range(2):
			var contact := check_beat(game,z,room)
			game.player_pos = contact if contact.is_finite() else AIM
			var before := game.hits
			Rooms.advance_boss(game,z,float(z.forge_timer)+0.001)
			dealt += game.hits-before
			if float(z.forge_timer)<=0.0: break
			double_beat = true
			check(beat==0 and int(z.get("forge_beat",0))==1 and z.forge_timer>=0.8,room+" second impact has its own tell")
		check(dealt==1,room+" one damage packet for the whole cast")
		check(z.forge_timer<=0.0 and z.forge_cooldown>0.0,room+" exits to a recovery gap")
		var expected_health := minf(1000.0,start_health+35.0) if room=="lab_forge_10" else start_health
		check(is_equal_approx(z.health,expected_health),room+" only one original healing packet")
	if inner:
		check(moves[0]!="" and moves[0]==moves[3] and moves[0]!=moves[1] and moves[0]!=moves[2] and moves[1]!=moves[2],room+" rotates A/B/C/A")
		check(geometries[0]!=geometries[1] and geometries[1]!=geometries[2] and geometries[0]!=geometries[2],room+" gives each move a distinct danger pattern")
		check(double_beat,room+" contains a multi-beat attack")

func check_challenge_pace(game: ArenaProbe,room: String,zone: String) -> void:
	var z := guardian(room,1000)
	game.zombies = [z]
	game.player_pos = AIM
	for frame in range(3600):
		Rooms.advance_boss(game,z,1.0/60.0)
	var task_casts := int(z.forge_sequence)
	var reference := "captain" if zone=="harbor" else Rooms.surface_reference(room+"_boss")
	var sample: Array[int] = []
	for seed_value: int in [139,236,617]:
		var challenge := Barrage.new()
		challenge.setup(reference,0,Vector2.ZERO,440.0,seed_value)
		var previous := -1
		var casts := 0
		for frame in range(3600):
			challenge.tick(1.0/60.0,Vector2(64,183),1.0,1)
			if challenge._elapsed_steps>0 and previous!=challenge._attack_index:
				casts += 1
				previous = challenge._attack_index
		sample.append(casts)
		check(casts>task_casts,"%s: task %d casts/minute, challenge %d (seed %d)" % [room,task_casts,casts,seed_value])
	print("%s · full-health casts in first minute %d · challenge easy %s" % [room,task_casts,sample])

func check_shield(game: ArenaProbe,room: String) -> void:
	# Target the first walkable point behind real steel. One of the room's warnings must cross it.
	var cover: Rect2 = game.world.raid_cover[0]
	var sightline := Rooms.THRONE.direction_to(cover.get_center())
	var target := cover.get_center()+sightline*(cover.size.length()/2+24.0)
	check(game.world.is_walkable(target,12) and not game._line_clear(Rooms.THRONE,target),room+" cover breaks line of sight")
	var z := guardian(room)
	game.zombies = [z]
	var blocked := false
	for cycle in range(3):
		game.player_pos = target
		Rooms.advance_boss(game,z,float(z.get("forge_cooldown",0.0))+0.01)
		var shapes := Rooms._shapes(z,room)
		var before := game.hits
		if covered_by_mark(target,shapes):
			end_cast(game,z)
			blocked = game.hits==before
			break
		end_cast(game,z)
	check(blocked,room+" cover actually stops a threatened hit")

func evaluate() -> void:
	var world := World.new()
	root.add_child(world)
	world.set_process(false)
	world.raid_layout_version = 3
	var game := ArenaProbe.new()
	game.world = world
	var outlines: Array = []
	for zone: String in Rooms.ZONES:
		world.generate_zone(zone,236)
		Rooms.install_entrance(world,4)
		check(world.objects.filter(func(o): return o.type=="forge_door").is_empty(),zone+" inaccessible before chapter 5")
		for chapter: int in [5,10]:
			Rooms.install_entrance(world,chapter)
			Rooms.install_entrance(world,chapter)
			var doors: Array = world.objects.filter(func(o): return o.type=="forge_door")
			check(doors.size()==(1 if chapter==5 else 2),zone+" independently unlocked doors")
			var room := Rooms.room_id(zone,chapter)
			var door: Dictionary = world.get_object(room+"_entrance")
			check(not door.is_empty() and world.is_walkable(door.pos,15),room+" surface landmark")
		for chapter: int in [5,10]:
			var room := Rooms.room_id(zone,chapter)
			world.generate_zone(zone,236,room)
			var outline := str(Rooms.floor_outline(room))
			check(not outlines.has(outline),room+" has a distinct boundary")
			outlines.append(outline)
			check(world.forge_room==room and world.zone_id==zone,room+" parent zone preserved")
			check(world.get_spawn_points().size()==1 and world.get_spawn_points()[0].spawn_id==room+"_boss",room+" one stable boss")
			check(world.locations.size()==2 and world.get_extraction_points("no_return").is_empty(),room+" no raid extraction inside")
			check(world.is_walkable(world.spawn_position) and world.is_walkable(Rooms.THRONE,28),room+" reachable floor")
			for o: Dictionary in world.objects:
				check(world.is_walkable(o.pos,12),room+" control or door reachable "+str(o.pos))
			check(world.raid_cover.is_empty()==(room not in SHIELD_ROOMS),room+" only shielding objects block movement")
			for rect: Rect2 in world.raid_cover:
				check(not world.is_walkable(rect.get_center()) and not world.is_projectile_clear(rect.get_center()),room+" solid functional cover")
			if room in SHIELD_ROOMS: check_shield(game,room)
			var z := guardian(room)
			game.zombies = [z]
			game.player_pos = AIM
			game.gun_used = ""
			check(Rooms.advance_boss(game,z,0.05) and z.forge_timer>=0.85,room+" visible warning")
			var aim: Vector2 = Rooms.CONTROL_POINTS[1]
			check(Rooms.shoot_fixture(game,aim+Vector2(0,100),aim,"rifle") and z.forge_disabled and game.gun_used=="rifle",room+" actuator credits the shot")
			check(not Rooms.shoot_fixture(game,aim+Vector2(0,100),aim,"rifle"),room+" one credit per sequence")
			var hits := game.hits
			end_cast(game,z)
			check(game.hits==hits and Rooms.damage_factor(z)>1 and z.health==920.0,room+" disruption interrupts hit and healing and opens armor")
			rotations(game,room,920.0)
			if chapter==10:
				rotations(game,room,240.0)
				check_challenge_pace(game,room,zone)
	world.free()
	print("Forge room checks %d, failures %d" % [checked,failed])
	quit(1 if failed else 0)
