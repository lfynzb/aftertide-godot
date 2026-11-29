extends SceneTree

var game
var errors: Array[String] = []
var checks := 0
var pictures := ""

func _initialize() -> void:
	run.call_deferred()

func check(good: bool, title: String) -> void:
	checks += 1
	if not good:
		errors.append(title)
		push_error(title)

func frames() -> void:
	for i in 4:
		game.hud.refresh(.2)
		await process_frame

func snap(label: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not pictures.is_empty():image.save_png(pictures.path_join(label+".png"))
	return image

func live_enemies() -> Array:
	return game.zombies.filter(func(enemy):return enemy.kind=="boss" and enemy.health>0.0)

func check_map(chart, note: String) -> void:
	var live := live_enemies()
	check(chart._boss_markers.size()==live.size(),note+" live count")
	for enemy: Dictionary in live:
		var point: Vector2=chart.project(enemy.pos).snapped(Vector2(.5,.5))
		var pin: Dictionary=chart._boss_markers.get(enemy.id,{})
		check(pin.get("point",Vector2.INF)==point and pin.get("form",0)==enemy.get("boss_form",1),note+" live location/form "+str(enemy.id))

func check_count(label: Label, expected: int, note: String) -> void:
	check(is_instance_valid(label) and label.is_visible_in_tree(),note+" visible")
	if is_instance_valid(label):
		check(label.text=="剩余首领 %d"%expected,note+" correct remaining")
		check(root.get_visible_rect().encloses(label.get_global_rect()),note+" fits viewport")

func test_map(zone: String) -> void:
	game.raid_tier="no_return"
	game.in_raid=true
	game.world_seed=17521
	game._switch_raid_world(zone,true)
	await frames()
	var map=game.hud.minimap
	var roster_size := ["dam","lab","harbor","hell","heaven"].find(zone)+1
	check(live_enemies().size()==roster_size,zone+" full raid roster")
	check_count(game.hud.raid_boss_count_label,roster_size,zone+" upper-left field readout")
	check(game.hud.raid_boss_count_label.get_global_rect().position.x<root.get_visible_rect().size.x*.25,zone+" field readout stays on left")
	check_map(map,zone+" minimap")
	var selected: Dictionary=live_enemies()[0]
	if zone in ["hell","heaven"]:
		var variant: String="satan" if zone=="hell" else "michael"
		selected=live_enemies().filter(func(boss):return boss.get("boss_variant","")==variant)[0]
	var start:Vector2=selected.pos
	var next:=start
	for distance: int in [150,230,350,500]:
		for i in 24:
			var candidate:=start+Vector2.from_angle(TAU*i/24.0)*distance
			if game.world.is_walkable(candidate,20):
				next=candidate
				break
		if next!=start:break
	check(next!=start,zone+" accessible second position")
	selected.pos=next
	await frames()
	check(map._boss_markers[selected.id].point==map.project(next).snapped(Vector2(.5,.5)),zone+" movement updates with stationary player ("+game.hud.panel_name+")")
	game.hud.journal_tab="map"
	game.hud.toggle_panel("journal")
	await frames()
	var chart=game.hud.modal.find_child("ExpandedTacticalChart",true,false)
	check(chart!=null and chart.is_visible_in_tree(),zone+" actual tactical page")
	if chart==null:return
	check_map(chart,zone+" tactical")
	check_count(game.hud.chart_boss_count_label,roster_size,zone+" tactical readout")
	check(not game.hud.raid_boss_count_label.visible,zone+" field readout hidden when the tactical chart has its own")
	selected.pos=start
	await frames()
	check(chart._boss_markers[selected.id].point==chart.project(start).snapped(Vector2(.5,.5)),zone+" open tactical chart follows movement")
	if zone=="heaven":
		for extent:Vector2i in [Vector2i(1024,768),Vector2i(1280,720)]:
			root.size=extent
			await frames()
			chart=game.hud.expanded_map
			check_map(chart,"resized tactical "+str(extent))
			check(root.get_visible_rect().encloses(chart.get_global_rect()),"tactical chart fits "+str(extent))
			check_count(game.hud.chart_boss_count_label,roster_size,"resized tactical readout "+str(extent))
			if DisplayServer.get_name()!="headless":await snap("heaven-map-"+str(extent.x))
	game.hud.close_panels()
	var id:String=selected.id
	game.player_pos=selected.pos
	game._hit_enemy(selected,1.0e10)
	await frames()
	if zone in ["heaven","hell"]:
		check(map._boss_markers.has(id) and map._boss_markers[id].form==2,zone+" lethal hit keeps phase two visible")
		check_count(game.hud.raid_boss_count_label,roster_size,zone+" phase two counts once")
		check(game.save_game(false) and game.load_game(),zone+" save and restore during phase transition")
		game.hud.close_panels()
		await frames()
		check(map._boss_markers.has(id) and map._boss_markers[id].form==2,zone+" loaded phase two")
		check_count(game.hud.raid_boss_count_label,roster_size,zone+" phase two after reloading")
		selected=live_enemies().filter(func(enemy):return enemy.id==id)[0]
		game._update_boss(selected,1.1,game._combat_settings())
		game.player_pos=selected.pos
		game._hit_enemy(selected,1.0e10)
		await frames()
	check(not map._boss_markers.has(id),zone+" final death removes the pin")
	check_count(game.hud.raid_boss_count_label,roster_size-1,zone+" final kill reduces remaining")
	check_map(map,zone+" survivors")
	var snapshot:Dictionary=game._snapshot_zone()
	game._restore_zone(snapshot)
	await frames()
	check(not map._boss_markers.has(id),zone+" defeated boss stays off map after restore")
	check_count(game.hud.raid_boss_count_label,roster_size-1,zone+" restored raid keeps remaining")
	game.hud.toggle_panel("journal")
	await frames()
	check_count(game.hud.chart_boss_count_label,roster_size-1,zone+" restored raid keeps remaining on tactical chart")
	game.hud.close_panels()

func test_beam() -> void:
	game.raid_tier="normal"
	game.in_raid=true
	game.raid_night=true
	game._switch_raid_world("dam",true)
	game.hud.close_panels()
	game._sync_world_visibility()
	var spot:=Vector2.INF
	for building:Dictionary in game.world.buildings:
		for wall:Rect2 in building.collision_walls:
			if wall.size.y<35:continue
			var origin:=wall.get_center()-Vector2(58,0)
			if not game.world.is_walkable(origin,12):continue
			if game.world.is_walkable(origin+Vector2(58,0),2.5):continue
			var world_rect:=Rect2(Vector2.ZERO,game.world.world_size)
			if not world_rect.grow(-400).has_point(origin):continue
			spot=origin
			break
		if spot.is_finite():break
	check(spot.is_finite(),"real solid wall directly ahead")
	if not spot.is_finite():return
	game.player_pos=spot
	game.player_facing=Vector2.RIGHT
	game.world.set_player_position(spot)
	game.camera.position=spot
	game.camera.zoom=Vector2.ONE
	game.camera.force_update_scroll()
	game.world.queue_redraw()
	game.actors.queue_redraw()
	await frames()
	var gun:Dictionary=game.state._entry("m4a1",1,2)
	gun.attachments={}
	game.state.inventory.append(gun)
	game.state.equipped.weapon=gun.uid
	game.state.active_weapon_slot="weapon"
	var mat:ShaderMaterial=game.night_view.material
	for lamp:String in ["weapon_light","wide_light","spectral_light","prism_light"]:
		gun.attachments.light=lamp
		game.night_view.refresh(game,.2)
		check(game.night_view.visible and mat.get_shader_parameter("beam_enabled"),"night light enabled "+lamp)
		check(is_equal_approx(mat.get_shader_parameter("reach"),preload("res://scripts/night_raid.gd").lamp(lamp).x),"attachment reach "+lamp)
	if DisplayServer.get_name()!="headless":
		for extent:Vector2i in [Vector2i(1024,768),Vector2i(1280,720)]:
			root.size=extent
			await frames()
			game.camera.force_update_scroll()
			gun.attachments.erase("light")
			game.night_view.refresh(game,.2)
			var off:=await snap("no-lamp-"+str(extent.x))
			gun.attachments.light="spectral_light"
			game.night_view.refresh(game,.2)
			var on:=await snap("through-wall-"+str(extent.x))
			var xform:=root.get_final_transform()*root.get_canvas_transform()
			for sample in [Vector2(237,0),Vector2(237,35),Vector2(237,-35)]:
				var delta:=brightness(on,xform*(spot+sample))-brightness(off,xform*(spot+sample))
				check(delta>.03,"lit through wall "+str(sample)+" "+str(extent)+" difference "+str(delta))
			for sample in [Vector2(0,240),Vector2(-190,0)]:
				var delta:=brightness(on,xform*(spot+sample))-brightness(off,xform*(spot+sample))
				check(absf(delta)<.017,"outside fan remains dark "+str(sample)+" "+str(extent))
	game.raid_night=false
	game.night_view.refresh(game,.2)
	check(not game.night_view.visible,"day hides night overlay")

func brightness(image:Image, p:Vector2)->float:
	var point:=Vector2i(p.round())
	var limit:=image.get_size()
	if point.x<2 or point.y<2 or point.x+2>=limit.x or point.y+2>=limit.y:return 0
	var value:=0.0
	for y in range(-2,3):
		for x in range(-2,3):
			value+=image.get_pixel(point.x+x,point.y+y).get_luminance()
	return value/25.0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures=arg.trim_prefix("--pictures=")
			DirAccess.make_dir_recursive_absolute(pictures)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-field-radar-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"战区地图").is_empty(),"isolated save")
	await frames()
	check(not game.hud.raid_boss_count_label.is_visible_in_tree(),"station has no remaining-boss readout")
	for zone in ["dam","lab","harbor","hell","heaven"]:
		await test_map(zone)
	await test_beam()
	game.in_raid=false
	game._switch_raid_world("base",true)
	check(game.start_boss_challenge("breaker",0,"standard"),"isolated preset challenge opens")
	await frames()
	check(not game.hud.raid_boss_count_label.is_visible_in_tree(),"standalone challenge has no field counter")
	if game.is_boss_challenge():game.boss_challenge_run.stop("qa",false)
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	print("LIVE_RAID_MAP ",JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
