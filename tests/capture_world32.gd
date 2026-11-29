extends "res://tests/capture_world20.gd"
const Renderer32=preload("res://scripts/held_weapon_art.gd")
const Assets32=preload("res://scripts/weapon_assets.gd")
const PARTS32={"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}
var gun32:Dictionary={}
var report32:Dictionary={"screenshots":[],"performance":{},"save_directory":"/tmp/homeward-visual32/capture"}
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual32/capture")
	root.size=Vector2i(1280,800);root.content_scale_size=root.size
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual32/capture"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.raid_tier="black";game.world_seed=202020;game._switch_raid_world("dam",true);game.in_raid=true
	game.zombies.clear();game.projectiles.clear();game.effects.clear()
	game.player_pos=game.world.spawn_position+Vector2(120,0);game.player_pos=game._safe_point(game.player_pos)
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","military_pack"]]:
		var item:Dictionary=game.state._entry(pair[1],1,4);item.upgrade=20;item.progression_version=1;GameCatalog.normalize_enhancement(item);item.grid_x=-1;item.grid_y=-1
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	gun32=game.state._entry("scar_h",1,4);gun32.ammo=20;gun32.attachments=PARTS32.duplicate(true)
	game.state.inventory.append(gun32);game.state.equipped.weapon=gun32.uid
	game.player_facing=Vector2.RIGHT;game.operators.select("medic");game.paused=false;game.focus_paused=false
	await capture32("smoke_before")
	game.operators.activate();game.operators.smoke_remaining=5.4
	await capture32("smoke_concealed")
	game.operators.reveal_by_shot();await capture32("smoke_revealed")
	game.operators.revealed_remaining=0;game.player_pos+=Vector2(160,0);await capture32("smoke_edge",game.operators.smoke_center)
	game.player_pos=game.operators.smoke_center;game.operators.reset_combat()
	gun32.weapon_skin=SkinCollection.preview_skin("scar_prism","diamond",.02);Renderer32.prepare(gun32)
	await capture32("diamond_held")
	game.operators.activate();game.operators.smoke_remaining=5.4
	await capture32("diamond_smoke")
	await benchmark32()
	FileAccess.open("/tmp/homeward-visual32/native.json",FileAccess.WRITE).store_string(JSON.stringify(report32,"\t"))
	await _close_capture()

func capture32(label:String,view:Vector2=Vector2.INF):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=game.player_pos if view==Vector2.INF else view;game.camera.zoom=Vector2.ONE*1.55;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.clock=5.2;game.hurt_timer=0
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw();game.operators.queue_redraw()
	await create_timer(.2).timeout;await RenderingServer.frame_post_draw
	var path:String="res://screenshots/32_"+label+".png"
	root.get_texture().get_image().save_png(path);report32.screenshots.append(ProjectSettings.globalize_path(path));print("CAPTURE32: ",label)

func benchmark32():
	# Frozen gameplay: compare the same world and camera, independently of smoke stopping AI.
	var appearance:Dictionary=gun32.weapon_skin.duplicate(true)
	for mode in ["plain","diamond","smoke","diamond_smoke"]:
		gun32.erase("weapon_skin")
		if "diamond" in mode:gun32.weapon_skin=appearance.duplicate(true)
		Renderer32.prepare(gun32);game.operators.reset_combat()
		if "smoke" in mode:game.operators.smoke_center=game.player_pos;game.operators.smoke_remaining=5.4
		var initial:Dictionary=Assets32.stats();var memory_start:int=int(Performance.get_monitor(Performance.MEMORY_STATIC))
		var frames:Array=[];var actors:Array=[];var smoke:Array=[];var telemetry:Array=[];var before:int=Time.get_ticks_usec()
		for index in range(130):
			game.clock=5.2+index/60.0;game.actors.queue_redraw();game.operators.queue_redraw();game.focus_paused=false
			await process_frame
			var now:int=Time.get_ticks_usec()
			if index>=30:
				frames.append((now-before)/1000.0);actors.append(game.actors.visual_draw_usec/1000.0);smoke.append(game.operators.visual_draw_usec/1000.0 if "smoke" in mode else 0)
				telemetry.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
			before=now
		report32.performance[mode]={"sample_frames":100,"frame_intervals_ms":stats(frames),"actor_draw_cpu_ms":stats(actors),"smoke_draw_cpu_ms":stats(smoke),"godot_process_telemetry_ms":stats(telemetry),"memory_change_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC))-memory_start,"cache_before":initial,"cache_after":Assets32.stats()}
	report32.window=str(root.size)
	report32.performance_method="1280x800 native OpenGL, identical frozen gameplay/world/camera; 30 warmup +100 sampled frames per state. Frame intervals and draw-command CPU are separate measurements, not GPU timings."
	print("VISUAL32_PERF: ",JSON.stringify(report32.performance))
