extends "res://tests/world_test.gd"
## Compare actual generated crate budgets and navigation against the legacy layout.
const CHART = preload("res://scripts/raid_atlas_layout.gd")
const SEEDS := [42, 139, 416091]
var samples := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	super.check(condition, message)

func contents_by_id(instance: IslandWorld) -> Dictionary:
	var result := {}
	for o: Dictionary in instance.objects:
		if o.type == "crate":
			result[o.id] = [o.loot_kind, o.items]
	return result

func run() -> void:
	world = IslandWorld.new()
	world.raid_layout_version = 2
	var previous := IslandWorld.new()
	previous.raid_layout_version = 1
	root.add_child(world)
	root.add_child(previous)
	for zone: String in IslandWorld.RAID_ZONES:
		for seed_value: int in SEEDS:
			previous.generate_zone(zone, seed_value)
			var inventory := contents_by_id(previous)
			var guardian_count: int = previous.get_spawn_points().filter(func(e): return e.kind == "boss").size()
			for tier: String in RaidCatalog.available_tiers(zone):
				samples += 1
				var prefix := "%s/%s/%s " % [zone, tier, seed_value]
				world.raid_tier = tier
				world.generate_zone(zone, seed_value)
				check(world.world_size == previous.world_size, prefix+"same playable extents")
				check(world.buildings.size() == previous.buildings.size(), prefix+"same building budget")
				check(contents_by_id(world) == inventory, prefix+"all crate IDs, roles, items and quantities match")
				check(world.objects.filter(func(o): return o.get("loot_kind","") == "signature").size() == 3, prefix+"three signature crates")
				check(world.get_spawn_points().filter(func(e): return e.kind == "boss").size() == guardian_count, prefix+"boss budget")
				var reached := reachable_cells(48)
				var exits := world.get_extraction_points(tier)
				check(exits.size() == previous.get_extraction_points(tier).size(), prefix+"tier exit budget")
				for exit_point: Dictionary in exits:
					check(can_approach(exit_point.pos,reached,48) and world._extraction_room_clear(exit_point.pos),prefix+"clear exit "+ exit_point.id)
				check(can_approach(world.get_object(zone+"_relay").pos,reached,48),prefix+"relay")
				for object: Dictionary in world.objects:
					if object.type == "crate":
						check(can_approach(object.pos,reached,48),prefix+object.id+" available from insertion")
				for b: Dictionary in world.buildings:
					if b.get("through_door",false):
						var r: Rect2 = b.rect
						for door_y in [r.position.y,r.end.y]:
							for offset in [-22,0,22]:
								var p := Vector2(r.get_center().x,door_y+offset)
								check(world.is_walkable(p,12) and can_approach(p,reached,48),prefix+"passage "+b.id)
				for bridge: Rect2 in world.raid_bridges:
					check(world.is_walkable(bridge.get_center(),12) and can_approach(bridge.get_center(),reached,48),prefix+"bridge crossing")
				for e: Dictionary in world.get_spawn_points():
					check(world.is_walkable(e.pos,12) and e.pos.distance_to(world.spawn_position)>=600,prefix+"safe spawn "+e.spawn_id)
					if e.kind == "boss":
						check(can_approach(e.pos,reached,48),prefix+"reachable boss "+e.spawn_id)
				var minimap := world.get_map_data()
				check(minimap.extractions == exits and minimap.landmarks == CHART.REGIONS[zone].landmarks,prefix+"chart matches actual battlefield")
			# Block the nearest shortcut, then actually flood from insertion again.
			var destination: String = {"dam":"west_pump","lab":"main","harbor":"ship","hell":"foundry","heaven":"spire"}[zone]
			var b: Dictionary = world.buildings.filter(func(site):return site.id==zone+"_"+destination)[0]
			var footprint: Rect2 = b.rect
			if zone == "lab":
				b.collision_walls.append(Rect2(Vector2(footprint.get_center().x-40,footprint.end.y-12),Vector2(80,12)))
			else:
				world.raid_bridges.remove_at(1 if zone == "hell" else 0)
			var detour := reachable_cells(48)
			check(can_approach(footprint.get_center(),detour,48),zone+" retains another route to "+destination)
			if seed_value == SEEDS[0]:
				var counts := {}
				for row: Array in inventory.values():
					counts[row[0]] = int(counts.get(row[0], 0)) + 1
				print("BUDGET ",zone," ",inventory.size()," ",JSON.stringify(counts))
	previous.queue_free()
	world.queue_free()
	await process_frame
	print("RAID_ATLAS_LAYOUT ",samples," deployments, ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
