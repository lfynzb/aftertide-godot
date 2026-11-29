extends SceneTree
## Isolated native-window visual/performance capture. -- --baseline writes comparison images.
var game
var metrics:Dictionary={}
var tag:String="after"
func _initialize():call_deferred("run")
func run():
	tag="before" if "--baseline" in OS.get_cmdline_user_args() else "after"
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual07")
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-visual07"
	game.save_path="/tmp/homeward-visual07/classic.json"
	root.add_child(game);game.set_process(false)
	game.start_mode("extraction",false);game.hud.close_panels()
	for zone in ["dam","lab","harbor"]:
		game._switch_raid_world(zone,true)
		game.in_raid=true;game.raid_tier="normal";game.raid_number=1
		game.extraction_point=game._safe_point(game.world.get_object(zone+"_extract").pos+Vector2(0,48))
		var locations={"dam":Vector2(1770,1230),"lab":Vector2(1930,1190),"harbor":Vector2(2870,1400)}
		await capture(zone,locations[zone],0.86 if zone!="harbor" else 0.70)
	game._switch_raid_world("island",true);game.game_mode="classic";game.in_raid=false
	await capture("island",game.world.spawn_position,1.4)
	await capture("equipment",game.world.spawn_position+Vector2(70,40),2.8,true)
	if tag=="after":
		game.zombies.clear()
		var p:Vector2=game.player_pos
		game.world.add_loot_bag("visual07_bag",p+Vector2(0,70),[{"id":"glock17","qty":1}],"装备包")
		game.effects=[
			{"kind":"shield_hit","pos":p+Vector2(-48,0),"color":Color("b5e4e1"),"life":0.22,"max":0.35,"direction":Vector2.LEFT},
			{"kind":"shield_break","pos":p+Vector2(68,-25),"color":Color("8dd1d6"),"life":0.24,"max":0.4,"direction":Vector2.RIGHT},
			{"kind":"impact","pos":p+Vector2(50,-10),"color":Color("e4c68a"),"life":0.13,"max":0.2,"direction":Vector2.RIGHT},
			{"kind":"kill","pos":p+Vector2(80,40),"color":Color("e5b38c"),"life":0.18,"max":0.3}]
		await capture("combat",p,2.4)
	var file=FileAccess.open("/tmp/homeward-visual07/"+tag+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics,"\t"));file.close()
	print("VISUAL07_METRICS: ",JSON.stringify(metrics))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	await create_timer(0.2).timeout
	quit()
func capture(label:String,p:Vector2,zoom:float,equipment:bool=false):
	game.hud.close_panels();game.hud.toast_box.hide()
	game.focus_paused=false;game.paused=false
	game.player_pos=game._safe_point(p);game.camera.position=game.player_pos
	game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0
	game.world.set_player_position(game.player_pos);game.lighting.color=Color.WHITE
	game.clock=12.4;game.moving=false;game.attack_anim=0.22 if label=="combat" else 0.0;game.hurt_timer=0
	if equipment:
		for pair in [["weapon","akm"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
			var entry=game.state._entry(pair[1],1,4)
			entry.grid_x=-1;entry.grid_y=-1
			if GameCatalog.items()[pair[1]].kind=="gun":entry.ammo=30
			game.state.inventory.append(entry);game.state.equipped[pair[0]]=entry.uid
	if label=="combat":
		game.damage_feedback_timer=0.35;game.last_hit_direction=Vector2.LEFT;game.shield_feedback=true
		game.hit_marker_timer=0.2;game.hit_marker_critical=true
	game._update_interaction();game.hud.refresh(1)
	var geometry_before:int=hash([game.world.objects,game.world.buildings,game.world.raid_cover,game.world.get_spawn_points()])
	for frame in range(10):
		game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw()
		await process_frame
	var samples:Array=[]
	var draw_calls:Array=[]
	for frame in range(60):
		game.clock+=1.0/60.0
		game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw()
		await process_frame
		samples.append(float(game.world.visual_draw_usec+game.world.canopy_draw_usec+game.actors.visual_draw_usec)/1000.0)
		draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	assert(geometry_before==hash([game.world.objects,game.world.buildings,game.world.raid_cover,game.world.get_spawn_points()]),"Visual drawing must never change gameplay geometry or contents")
	samples.sort();draw_calls.sort()
	metrics[label]={"forced_redraw_cpu_median_ms":snappedf(samples[30],0.001),"forced_redraw_cpu_p95_ms":snappedf(samples[57],0.001),"draw_calls":draw_calls[30]}
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/07_"+tag+"_"+label+".png")
	print("VISUAL07_CAPTURE: ",tag," ",label)
