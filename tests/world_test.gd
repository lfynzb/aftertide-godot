extends SceneTree
var world: IslandWorld
var failures: Array[String] = []
var catalogue: Dictionary

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func run() -> void:
	var begin := Time.get_ticks_msec()
	world = IslandWorld.new()
	root.add_child(world)
	catalogue = GameCatalog.items()
	var all_ids := {}
	var obtainable := {}
	for zone in ["island", "city", "hometown", "base", "training", "dungeon", "dam", "lab", "harbor", "hell", "heaven"]:
		var is_raid: bool = zone in IslandWorld.RAID_ZONES
		var time := Time.get_ticks_msec()
		world.generate_zone(zone, 42)
		print("%s generated in %d ms: %d buildings, %d objects, %d enemies" % [zone, Time.get_ticks_msec() - time, world.buildings.size(), world.objects.size(), world.get_spawn_points().size()])
		check(world.is_walkable(world.spawn_position), zone + " spawn must be walkable")
		check(not world.is_walkable(Vector2(20, 20)), zone + " boundary must block walking")
		check(world.buildings.size() >= (0 if zone in ["training","dungeon"] else (1 if zone == "base" else 10)), zone + " must contain meaningful settlement density")
		check(world.get_map_data().size == world.world_size, zone + " map dimensions must match gameplay")
		var bag_sources := 0
		var secure_count := 0
		for o in world.objects:
			check(not all_ids.has(o.id), "Object IDs must be globally unique: " + o.id)
			all_ids[o.id] = true
			if o.type == "crate":
				if o.loot_kind == "secure": secure_count += 1
				check(not o.items.is_empty(), "Every container must have explicit contents: " + o.id)
				for item in o.items:
					obtainable[item[0]] = true
					if item[0] in ["light_pack", "hiking_pack", "military_pack"]: bag_sources += 1
					check(catalogue.has(item[0]), "Unknown loot item %s in %s" % [item[0], o.id])
					if o.loot_kind == "house": check(catalogue.get(item[0], {}).get("kind", "") != "gun", "Homes must not contain military firearms")
		var spitter_count := 0
		var gunner_count := 0
		var elite_count := 0
		var boss_count:=0
		for entry in world.get_spawn_points():
			if entry.kind=="boss":boss_count+=1
			if entry.kind == "spitter": spitter_count += 1
			if entry.kind == "gunner": gunner_count += 1
			if entry.kind == "elite": elite_count += 1
			check(world.is_walkable(entry.pos, 12), "%s enemy spawn blocked at %s" % [zone, entry.pos])
			if is_raid: check(entry.pos.distance_to(world.spawn_position) >= 600, zone + " enemy must start beyond gunner detection range")
		if zone in ["training","dungeon"]:
			check(world.get_spawn_points().is_empty(),"Training has no natural enemies")
		elif zone == "base":
			check(world.get_spawn_points().is_empty(), "Base must remain safe without any enemies")
			check(world.zone_name == "归途避难所", "Base map has its own name")
			check(world.get_base_station_positions().size() == 5, "Base provides five separate workshop pads")
		elif not is_raid:
			check(bag_sources >= 3, zone + " needs multiple explicit backpack sources")
			var ratio := float(spitter_count) / world.get_spawn_points().size()
			check(ratio >= 0.10 and ratio <= 0.20, zone + " needs approximately 15 percent ranged enemies")
		if is_raid:
			for i in range(world.buildings.size()):
				for j in range(i+1,world.buildings.size()):check(not world.buildings[i].rect.intersects(world.buildings[j].rect),zone+" buildings must not overlap: "+str(world.buildings[i].id)+" / "+str(world.buildings[j].id))
			check(world.buildings.filter(func(b):return b.has("feature")).size()==3,zone+" has three accessible science-fiction facilities")
			check(boss_count=={"dam":1,"lab":2,"harbor":3,"hell":4,"heaven":5}[zone],"Tier-independent themed boss count: "+zone)
			check(secure_count >= 4, zone + " needs four valuable guarded safes")
			check(gunner_count > 0 and elite_count >= 4, zone + " needs armed raiders and safe guards")
			check(world.is_walkable(world.spawn_position, 26), zone + " insertion must have room to move")
			for cover in world.raid_cover:
				check(not world.is_walkable(cover.get_center(), 2), zone + " combat cover must stop projectiles")
			for bridge in world.raid_bridges:
				check(world.is_walkable(bridge.get_center(), 12), zone + " bridges and deck must be traversable")
			for water in world.raid_water:
				check(not world.is_walkable(water.position + Vector2(20, 20)), zone + " deep water must block walking")
		check(world.raid_hazards.size() == (6 if zone == "lab" else (2 if zone=="hell" else 0)), zone + " environmental damage zones must match their maps")
		for hazard in world.raid_hazards:
			check(world.is_walkable(hazard.pos, 12), "Acid pools are traversable damage zones, not invisible walls")
			check(hazard.damage > 0 and hazard.radius >= 60, "Acid pools carry usable damage metadata")
		var reached := reachable_cells(48)
		for entry in world.get_spawn_points():
			if entry.kind=="boss":check(can_approach(entry.pos,reached,48),"Boss arena reachable: "+zone)
		for o in world.objects:
			if o.type in ["tree", "rock"]: continue
			check(can_approach(o.pos, reached, 48), "Cannot approach %s via grid48 from %s" % [o.id, zone])
		var expected: Array = ["raid_relay", "raid_extract"] if is_raid else {"island": ["radio", "boat"], "city": ["archive", "hospital_note", "city_exit", "city_return"], "hometown": ["neighbor_note", "family_door", "home_return"], "dungeon":["dungeon_exit"],"training":["crate","workbench","base_market","base_upgrade","training_exit"], "base": ["base_stash", "base_deploy", "base_workshops", "base_market", "base_bed"]}[zone]
		for type in expected:
			var found := false
			for o in world.objects:
				if o.type == type: found = true
			check(found, "%s missing story object %s" % [zone, type])
		if is_raid:
			for tier in RaidCatalog.available_tiers(zone):
				var points:Array=world.get_extraction_points(tier)
				check(points.size()==(3 if tier=="normal" else (2 if tier=="confidential" else 1)),zone+" "+tier+" extraction count")
				world.raid_tier=tier
				check(world.get_map_data().extractions.size()==points.size(),zone+" map extraction markers match tier")
				for point in points:
					check(can_approach(point.pos,reached,48),zone+" exit is reachable: "+point.id)
					check(world._extraction_room_clear(point.pos),zone+" exit has safe standing space: "+point.id)
					for other in points:
						if other.id!=point.id:check(point.pos.distance_to(other.pos)>=800,zone+" exits belong to distinct regions")
			var extract: Dictionary = world.get_object(zone + "_extract")
			check(can_approach(extract.pos + Vector2(0, 48), reached, 48), zone + " extraction circle offset used by main must be reachable")
			for i in range(8):
				check(world.is_walkable(extract.pos + Vector2(0, 48) + Vector2.from_angle(i * TAU / 8) * 84, 12), zone + " extraction circle needs full standing room")
		print("%s navigation grid48: %d reachable cells; cumulative failures %d" % [zone, reached.size(), failures.size()])
		var center: Vector2 = world.spawn_position + Vector2(0, 80)
		world.structures = [{"pos": center, "type": "door", "rotation": 0, "opened": false}]
		check(not world.is_walkable(center), "Closed doors block movement")
		check(world.is_walkable(center, 12, false), "Placement terrain check ignores structures")
		world.structures[0].opened = true
		check(world.is_walkable(center), "Opened doors allow movement")
		for kind in ["workbench", "chest", "raincatcher"]:
			world.structures = [{"pos": center, "type": kind, "rotation": 0}]
			check(not world.is_walkable(center), "Built %s blocks movement" % kind)
			check(world.is_walkable(center + Vector2(48, 0)), "Built %s must not block adjacent tile" % kind)
		world.structures.clear()
		if is_raid:
			var signature:String=str(world.get_spawn_points())
			world.generate_zone(zone,42);check(signature==str(world.get_spawn_points()),"Same seed preserves exact patrol and empty-slot choices: "+zone)
			world.generate_zone(zone,43);check(signature!=str(world.get_spawn_points()),"New deployment changes patrols and spawn locations: "+zone)
			for entry in world.get_spawn_points():check(world.is_walkable(entry.pos,12),"Alternate seed spawn is walkable: "+zone)
		elif zone=="dungeon":
			var layout:Dictionary=world.get_dungeon_data();check(layout.rooms.size()==6 and layout.spawn_points.size()==24,"Dungeon exports six rooms and 24 wave points")
			for point in layout.spawn_points:check(can_approach(point,reached,48),"Dungeon wave point reachable")
			var signature:String=str(layout.rooms);world.generate_zone(zone,42);check(signature==str(world.dungeon_rooms),"Dungeon seed stable")
			world.generate_zone(zone,43);check(signature!=str(world.dungeon_rooms),"Dungeon seed changes rooms")
	var loot_rng:=RandomNumberGenerator.new();loot_rng.seed=1212
	for roll in range(1000):
		for entry in RaidCatalog.roll_loot([],"chips","dam","normal",loot_rng):obtainable[entry[0]]=true
	for roll in range(2000):
		for entry in RaidCatalog.roll_loot([],"weapons","harbor","black",loot_rng):obtainable[entry[0]]=true
	for item_id in catalogue:
		if catalogue[item_id].get("kind","")!="plugin":continue
		check(not ExpeditionState.shop_offers().has(item_id), "Chips must remain excluded from ordinary shop: " + item_id)
		check(obtainable.has(item_id), "Every chip has a real procedural field source: " + item_id)
	for item_id in ["p226", "usp45", "ump45", "p90", "aug", "scar_h", "svd", "m24", "m249", "benelli_m4","awm","barrett_m82","compound_bow","saiga12","ksg","g36c","vector"]:
		check(ExpeditionState.shop_offers().has(item_id), "New firearm must have a shop source: " + item_id)
		check(item_id in RaidCatalog._kind_pool(["gun"]), "New firearm must appear in field weapon containers: " + item_id)
		obtainable[item_id] = true
	for item_id in ["scope_8x"]:
		check(not ExpeditionState.shop_offers().has(item_id),"Optics must be discovered rather than directly purchased")
		check(item_id in RaidCatalog._kind_pool(["attachment"]),"New optic has field source")
		obtainable[item_id]=true
	for item_id in catalogue:
		if catalogue[item_id].get("kind", "") in ["gun", "attachment", "plugin", "food"]:
			check(obtainable.has(item_id), "Catalogue item must be naturally obtainable: " + item_id)
	world.generate_zone("island", 42)
	check(world.raid_cover.is_empty() and world.raid_water.is_empty() and world.raid_hazards.is_empty(), "Returning from raids must clear raid-only collision and hazards")
	print("Eleven-zone world validation: %d failures, %d unique objects, %d ms" % [failures.size(), all_ids.size(), Time.get_ticks_msec() - begin])
	world.queue_free()
	quit(0 if failures.is_empty() else 1)

func can_approach(pos: Vector2, reached: Dictionary, step: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var coord := Vector2i(pos / step) + Vector2i(dx, dy)
			var p := (Vector2(coord) + Vector2.ONE * 0.5) * step
			if reached.has(coord) and p.distance_to(pos) <= 70.0: return true
	return false

func reachable_cells(step: int) -> Dictionary:
	var walkable: Dictionary = {}
	var reached: Dictionary = {}
	for y in range(int(world.world_size.y / step)):
		for x in range(int(world.world_size.x / step)):
			var cell := Vector2i(x, y)
			if world.is_walkable((Vector2(cell) + Vector2.ONE * 0.5) * step, 12): walkable[cell] = true
	var first := Vector2i(world.spawn_position / step)
	var queue: Array[Vector2i] = [first]
	reached[first] = true
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + offset
			if reached.has(next) or not walkable.has(next): continue
			var clear := true
			var a := (Vector2(cell) + Vector2.ONE * 0.5) * step
			var b := (Vector2(next) + Vector2.ONE * 0.5) * step
			for j in range(1, 5):
				if not world.is_walkable(a.lerp(b, j / 4.0), 12):
					clear = false
					break
			if clear:
				reached[next] = true
				queue.append(next)
	return reached
