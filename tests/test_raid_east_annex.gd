extends "res://tests/world_test.gd"

const Annex := preload("res://scripts/raid_east_annex.gd")
const Reference := "res://design/余潮信标-界面与战区美术图册/五区点位与扩建方案.json"
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	super.check(condition,message)

func run() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Reference))
	world = IslandWorld.new()
	root.add_child(world)
	for zone: Dictionary in source.zones:
		world.raid_layout_version = 3
		world.generate_zone(zone.id,42)
		var old_count := world.buildings.size()
		var old_objects := {}
		for object: Dictionary in world.objects:
			if object.type=="crate":
				old_objects[object.id]=object.pos
		for seed_value in [42,139,416091]:
			var prefix := "%s/%s "%[zone.id,seed_value]
			world.raid_layout_version = Annex.VERSION
			world.generate_zone(zone.id, seed_value)
			check(world.world_size == Vector2(zone.planBounds[2],zone.planBounds[3]),prefix+"field extent")
			check(world.buildings.size() == old_count+6,prefix+"six chart buildings")
			var reached := reachable_cells(48)
			var data: Dictionary = Annex.DATA[zone.id]
			for i in 6:
				var ref: Dictionary = zone.plans[i]
				var actual: Dictionary = world.buildings[old_count+i]
				check(actual.id == ref.id and actual.label == ref.name and actual.rect == Rect2(Vector2(ref.x,ref.y)-Vector2(ref.w,ref.h)*.5,Vector2(ref.w,ref.h)),prefix+"chart footprint "+ref.id)
				check(can_approach(actual.rect.get_center(),reached,48),prefix+"interior "+ref.id)
				check(world.is_walkable(Vector2(ref.x,actual.rect.end.y),12),prefix+"entrance "+ref.id)
				check(not world.is_projectile_clear(actual.rect.position+Vector2(2,27)),prefix+"solid wall "+ref.id)
				var containers := world.objects.filter(func(o): return o.type=="crate" and str(o.id).begins_with(str(ref.id)+"_"))
				check(not containers.is_empty(),prefix+"furniture for "+ref.id)
				for crate in containers:
					check(can_approach(crate.pos,reached,48) and actual.rect.has_point(crate.pos),prefix+crate.id)
			for gate: Vector2 in data.gates:
				check(can_approach(gate,reached,48),prefix+"two reachable entries")
			var blocked := false
			var x := int(zone.size[0])+35
			while x<int(world.world_size.x)-160 and not blocked:
				for y in range(180,int(world.world_size.y)-160,90):
					var p := Vector2(x,y)
					if Annex.over_gap(world.annex_terrain,p) and world.is_projectile_clear(p):
						blocked=not world.is_walkable(p)
						break
				x+=60
			check(blocked,prefix+"water/void stops feet, admits shot")
			if zone.id=="harbor":
				check(world.annex_terrain.decks.is_empty(),prefix+"cargo piers run on solid fill between the four dock basins")
			else:
				check(not world.annex_terrain.decks.is_empty(),prefix+"actual bridge deck")
			for object_id: String in old_objects:
				check(world.get_object(object_id).get("pos")==old_objects[object_id],prefix+"preserved original crate "+object_id)
			for i in 4:
				var fixture: Dictionary = Annex.next_object(world)
				check(fixture.step==i and world.get_map_data().pois.any(func(m):return m.get("id","")==fixture.id),prefix+"charted active stage")
				check(can_approach(fixture.pos,reached,48) and world.is_walkable(fixture.pos,12),prefix+"reachable station "+str(i))
				if i<3:
					var later := world.get_object("%s_plan_check_%d"%[zone.id,i+1])
					Annex.inspect(world,later)
					check(not later.looted,prefix+"sequence enforced")
				Annex.inspect(world,fixture)
			check(Annex.next_object(world).is_empty(),prefix+"successful return to original area")
			print("ANNEX ",prefix,world.buildings.size()," sites; ",world.annex_terrain.water.size()," channels; ",world.annex_terrain.decks.size()," deck sections")
	world.queue_free()
	await process_frame
	print("RAID_EAST_ANNEX %d checks / %d failures"%[checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
