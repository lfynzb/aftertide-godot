extends SceneTree
## Exercises the retained surface stack for every saved layout. With a native
## renderer, also verifies moving pixels and CanvasModulate on production meshes.
const World := preload("res://scripts/world.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var world := World.new()
	root.add_child(world)
	# Off-screen rendering uses a private canvas to isolate a water sample from
	# combat, project window stretch, weather overlays and actors.
	var view := SubViewport.new()
	view.size = Vector2i(128,80)
	view.world_2d = World2D.new()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var lighting := CanvasModulate.new()
	view.add_child(lighting)
	for layout in range(1,5):
		world.raid_layout_version = layout
		for zone: String in world.RAID_ZONES:
			world.generate_zone(zone,139)
			var scene := world._raid_dressing
			var surfaces := scene.get_node("MovingSurface")
			check(surfaces.get_index() < scene.get_node("BanksAndDecks").get_index(), "bridges must occlude "+zone)
			var old_count := world.raid_water.size() + world.raid_hazards.size()
			var annex_count := int(world.annex_terrain.get("water",[]).size())
			check(old_count > 0 and surfaces.get_child_count() == old_count+annex_count, "%s/%d surface coverage"%[zone,layout])
			for body: Polygon2D in surfaces.get_children():
				check(body.texture != null and body.texture == body.material.get_shader_parameter("surface_art"), "mesh uploads UVs on its illustrated surface")
				if body.texture:
					var tangent := body.uv[0]/body.texture.get_size()
					check(is_equal_approx(tangent.length(),1.), "pixel UV decodes to a unit flow direction")
				check(body.polygon.size()==body.uv.size(), "flow exists at each bank vertex")
			if DisplayServer.get_name()!="headless" and layout in [1,4]:
				await verify_motion(view,lighting,surfaces.get_child(0),zone+" original "+str(layout))
				if annex_count:
					await verify_motion(view,lighting,surfaces.get_child(world.raid_water.size()),zone+" east")
	world.generate_zone("base")
	check(not is_instance_valid(world._raid_dressing), "returning to port clears the previous animation")
	world.free()
	view.free()
	print("RAID_SURFACE_MOTION %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)

func verify_motion(view: SubViewport, lighting: CanvasModulate, source: Polygon2D, name: String) -> void:
	var body := source.duplicate() as Polygon2D
	view.add_child(body)
	# Put an interior triangle centre under the sampler, even for a bent channel.
	var tri := Geometry2D.triangulate_polygon(body.polygon)
	var area := -1.
	var focus := Vector2.ZERO
	for i in range(0,tri.size(),3):
		var a := body.polygon[tri[i]]
		var b := body.polygon[tri[i+1]]
		var c := body.polygon[tri[i+2]]
		var weight := absf((b-a).cross(c-a))
		if weight > area:
			area = weight
			focus = (a+b+c)/3.
	view.canvas_transform = Transform2D(0,Vector2(view.size)*.5-focus)
	lighting.color = Color.WHITE
	var first: Image = await snapshot(view)
	await create_timer(.42,true,false,true).timeout
	var second: Image = await snapshot(view)
	lighting.color = Color(.28,.34,.43)
	var night: Image = await snapshot(view)
	var motion := 0.
	var daylight := 0.
	var moonlight := 0.
	for x in range(52,77,2):
		for y in range(32,49,2):
			var ref := first.get_pixel(x,y)
			var value := second.get_pixel(x,y)
			motion += absf(ref.r-value.r)+absf(ref.g-value.g)+absf(ref.b-value.b)
			daylight += value.get_luminance()
			moonlight += night.get_pixel(x,y).get_luminance()
	check(motion > .1, name+" animates while the camera is stationary")
	check(daylight>1. and moonlight<daylight*.62, name+" follows the night lighting")
	body.free()

func snapshot(view: SubViewport) -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()
