extends SceneTree
var game
func _initialize():call_deferred("_run")
func _run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.save_path="/tmp/homeward-capture-v2.json"
	game.session_started=true
	game.set_process(false)
	game.hud.close_panels()
	await _capture("island_v2",game.world.spawn_position,1.2)
	game.change_zone("city")
	game.hud.close_panels()
	var police:Dictionary={}
	for building in game.world.buildings:
		if building.get("profile","")=="police":police=building;break
	var outside=police.rect.get_center()+Vector2(0,police.rect.size.y/2+100) if not police.is_empty() else game.world.spawn_position
	await _capture("city_v2",outside,1.12)
	if not police.is_empty():await _capture("police_interior",police.rect.get_center()+Vector2(0,40),1.65)
	game.change_zone("hometown")
	game.state.flags["family_reunited"]=true
	var home=game._object_by_type("family_door")
	await _capture("hometown_v2",home.pos+Vector2(0,100),1.15)
	for voice in game.audio.voices:voice.stop()
	game.queue_free()
	await create_timer(0.3).timeout
	quit()
func _capture(name:String,position:Vector2,zoom:float):
	game.player_pos=game._safe_point(position)
	game.camera.position=game.player_pos
	game.camera.zoom=Vector2.ONE*zoom
	game.camera.rotation=0
	game.world.set_player_position(game.player_pos)
	game._update_interaction()
	game.hud.refresh(1)
	game.actors.queue_redraw()
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/"+name+".png")
	print("Captured ",name)
