extends "res://tests/capture_world12.gd"
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual122")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual122"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["weapon","akm"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var item:Dictionary=game.state._entry(pair[1],1,5);item.upgrade=50;item.progression_version=1;GameCatalog.normalize_enhancement(item);item.grid_x=-1;item.grid_y=-1
		if pair[0]=="weapon":item.ammo=30
		game.state.inventory.append(item);game.state.equipped[pair[0]]=item.uid
	game.operators.select("weichong");game.raid_tier="black";game.world_seed=42
	for zone in ["hell","heaven"]:
		game._switch_raid_world(zone,true);game.in_raid=true;game.raid_relay_active=true;game.raid_elapsed=340
		var boss:Dictionary={};var mob:Dictionary={}
		for z in game.zombies:
			if z.get("boss_variant","")==("satan" if zone=="hell" else "michael"):boss=z
			if z.kind==("demon" if zone=="hell" else "angel"):mob=z
		game.zombies=[boss];game.effects.clear();game.projectiles.clear()
		for i in range(36):
			var p:Vector2=boss.pos+Vector2.from_angle(i*TAU/36)*245
			if game.world.is_walkable(p,16) and game._line_clear(boss.pos,p):game.player_pos=p;break
		boss.alert=8;boss.cooldown=0;boss.stun=0;boss.attack_counter=0
		game._update_boss(boss,0.01,game._combat_settings());boss.phase=0.55
		await capture("satan_fan" if zone=="hell" else "michael_cross",boss.pos.lerp(game.player_pos,0.40),1.15)
		boss.phase=0;boss.cooldown=0;boss.attack_counter=1;game._update_boss(boss,0.01,game._combat_settings())
		game._update_boss(boss,1.6,game._combat_settings())
		for shot in game.projectiles:shot.life=float(shot.max)*0.65
		await capture("satan_pillars" if zone=="hell" else "michael_ring",boss.pos.lerp(game.player_pos,0.28),0.98)
		game.projectiles.clear();game.effects.clear();game.zombies=[mob]
		mob.pos=boss.pos;mob.home=boss.pos;mob.alert=8;mob.cooldown=0;mob.stun=0;mob.windup=0
		game._update_enemies(0.01);game._update_enemies(1.1);game._tick_projectiles(0.18)
		var companion:Dictionary=mob.duplicate(true);companion.id="visual_companion";companion.pos=game._safe_point(mob.pos+Vector2(-110,70));companion.windup=0.55;companion.shot_dir=companion.pos.direction_to(game.player_pos);companion.facing=companion.shot_dir
		game.zombies.append(companion)
		await capture("hell_demons" if zone=="hell" else "heaven_angels",mob.pos.lerp(game.player_pos,0.4),1.6)
		game.projectiles.clear();game.effects.clear();game.zombies=[boss];boss.leashing=true;boss.phase=0;boss.boss_action="return";boss.health=boss.max_health*0.6
		await capture("satan_return" if zone=="hell" else "michael_return",boss.pos.lerp(game.player_pos,0.3),1.45)
	await _close_capture()
func capture(label:String,p:Vector2,zoom:float):
	game.focus_paused=false;game.paused=false;game.hud.close_panels()
	for notification in game.hud.notifications:notification.node.queue_free()
	game.hud.notifications.clear();game.hud.toast_box.hide()
	game.camera.position=p;game.camera.zoom=Vector2.ONE*zoom;game.camera.rotation=0;game.lighting.color=Color.WHITE
	game.clock=5.2;game.hurt_timer=0;game.player_facing=Vector2.RIGHT
	game.world.set_player_position(game.player_pos);game._update_interaction();game.hud.refresh(1)
	game.actors.queue_redraw();game.world.queue_redraw();game.world._canopy.queue_redraw();game.operators.queue_redraw()
	await create_timer(0.3).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/122_"+label+".png");print("CAPTURE122: ",label)
