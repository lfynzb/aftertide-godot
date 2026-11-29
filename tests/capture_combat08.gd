extends SceneTree
## Native scene captures; all game saves remain under /tmp.
var game
func _initialize():call_deferred("run")
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-capture08")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-capture08"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false)
	game.deploy_raid("dam","normal");game.hud.close_panels()
	var boss:Dictionary={}
	for z in game.zombies:
		if z.kind=="boss":boss=z;break
	game.zombies=[boss];game.player_pos=game._safe_point(boss.home+Vector2(-120,120))
	for pair in [["weapon","benelli_m4"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var item:Dictionary=game.state._entry(pair[1],1,4);item.grid_x=-1;item.grid_y=-1
		if GameCatalog.items()[pair[1]].kind=="gun":item.ammo=int(GameCatalog.weapon_stats(item).magazine)
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	boss.alert=10;boss.phase=0.50;boss.phase_max=0.86;boss.boss_action="slam";boss.shot_dir=boss.pos.direction_to(game.player_pos)
	await capture("boss_slam",boss.pos+Vector2(-30,50),1.4)
	boss.boss_action="fan";boss.phase=0.45;boss.phase_max=1.0;boss.shot_dir=Vector2.LEFT.rotated(-0.20)
	await capture("boss_fan",boss.pos+Vector2(-100,50),1.2)
	boss.boss_action="charge";boss.phase=0.50;boss.phase_max=1.1;boss.shot_dir=boss.pos.direction_to(game.player_pos)
	await capture("boss_charge",boss.pos+Vector2(-50,50),1.4)
	boss.phase=0;boss.boss_action="return";boss.leashing=true;boss.pos=boss.home+Vector2(-110,10);boss.health=boss.max_health*0.4;boss.shield=0
	await capture("boss_return",boss.home+Vector2(-40,40),1.4)
	game._switch_raid_world("harbor",true);game.in_raid=true
	game.player_pos=game._safe_point(Vector2(2850,1170));game.zombies.clear()
	for i in range(3):
		var level:int=[10,20,25][i]
		var loadout:Array=[]
		for id in ["m249" if i==0 else ("m24" if i==1 else "p90"),"ballistic_helmet","plate_carrier","armored_legs","expedition_pack","assault_rig"]:
			var item:Dictionary=game.state._entry(id,1,int(level/5));loadout.append(item)
		var p:Vector2=game._safe_point(game.player_pos+Vector2(-60+i*70,-50))
		game.zombies.append({"id":"visual_gear_%d"%i,"kind":"gunner","pos":p,"home":p,"facing":Vector2.RIGHT,"health":100,"max_health":100,"alert":0,"loadout":loadout,"windup":0.0})
	await capture("worn_quality",game.player_pos+Vector2(20,-15),2.5)
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	await create_timer(0.2).timeout
	quit()
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0
	game.clock=5.2;game.hurt_timer=0;game.lighting.color=Color.WHITE;game.player_facing=Vector2.RIGHT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw()
	await create_timer(0.35).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/08_"+label+".png")
	print("CAPTURE08: ",label)
