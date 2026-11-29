extends SceneTree
## Projected wall and roof art must reveal actors without moving collision walls.

var world: IslandWorld
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func _expect(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func run() -> void:
	world = IslandWorld.new()
	root.add_child(world)
	world.set_process(false)
	for version in [1, 2, 3, 4]:
		world.raid_layout_version = version
		for zone: String in IslandWorld.RAID_ZONES:
			world.generate_zone(zone, 139)
			_check_layer("%s v%d" % [zone, version])
			if version == 4:
				var number := 0
				for layer in world._raid_roof_layers:
					if "_plan_site_" in str(layer.building.id):
						number += 1
						var roofline: Rect2 = layer.building.rect
						var mast := Vector2(roofline.get_center().x,roofline.position.y-56.)+layer.depth
						_expect(layer.visual_bounds.has_point(mast),layer.building.label+" aerial inside occlusion bounds")
				_expect(number == 6,zone+" has six individually painted annex roofs")
	for zone in ["island", "city", "hometown"]:
		world.generate_zone(zone, 139)
		_check_layer(zone)
	world.queue_free()
	await process_frame
	print("WORLD_FACADE_OCCLUSION %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_layer(label: String) -> void:
	_expect(not world._raid_roof_layers.is_empty(), label + " has cached foreground geometry")
	if world._raid_roof_layers.is_empty():
		return
	var roof := world._raid_roof_layers[0]
	var footprint: Rect2 = roof.building.rect
	var others := world._raid_roof_layers.size()
	var distant := footprint.get_center() - Vector2(0, footprint.size.y + 280.0)
	var obscured := Vector2(footprint.get_center().x, footprint.position.y + roof.depth.y * 0.65)
	var collision_probe := Vector2(footprint.position.x + 16.0, footprint.end.y - 3.0)
	var initially_walkable := world.is_walkable(collision_probe, 12)
	world.combat_visual_focus.clear()
	world.set_player_position(distant)
	world._advance_raid_roof_fade(0.4)
	_expect(is_equal_approx(roof.modulate.a, 1.0), label + " roof is opaque when clear")
	_expect(roof.visual_bounds.has_point(obscured) and not footprint.has_point(obscured), label + " elevation extends above the ground footprint")
	world.set_player_position(obscured)
	_expect(is_equal_approx(roof.fade_target, 0.16), label + " overhanging art reveals an actor outside the walls")
	world._advance_raid_roof_fade(0.04)
	_expect(roof.modulate.a > 0.16 and roof.modulate.a < 1.0, label + " occlusion fades smoothly")
	world._advance_raid_roof_fade(0.3)
	_expect(is_equal_approx(roof.modulate.a, 0.16), label + " overhang retains a faint silhouette")
	world.set_player_position(footprint.get_center())
	world._advance_raid_roof_fade(0.3)
	_expect(is_zero_approx(roof.modulate.a), label + " interior roof clears fully")
	_expect(world.is_walkable(collision_probe, 12) == initially_walkable and world._raid_roof_layers.size() == others, label + " alpha never changes walls or layer identity")
	world.set_player_position(distant)
	world.combat_visual_focus.append(footprint.get_center())
	world._refresh_combat_occlusion()
	world._advance_raid_roof_fade(0.3)
	_expect(is_equal_approx(roof.modulate.a, 0.32), label + " tracked enemies are visible through the overlay")
	world.combat_visual_focus.clear()
	world._refresh_combat_occlusion()
	world._advance_raid_roof_fade(0.4)
	_expect(is_equal_approx(roof.modulate.a, 1.0), label + " roof recovers after the foreground is clear")
