extends "res://tests/test_combat30.gd"
const Art32=preload("res://scripts/skin_art.gd")
const Held32=preload("res://scripts/held_weapon_art.gd")
const Assets32=preload("res://scripts/weapon_assets.gd")
const FX32=preload("res://scripts/weapon_fx.gd")
const Templates32=preload("res://scripts/weapon_templates.gd")
const PARTS32={"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}
var results32:Dictionary={}

func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual32")
	test_anchors32();test_mounted_pixels32();test_diamond32()
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-visual32/state";root.add_child(game);game.set_process(false)
	game.start_mode("extraction",false);game.hud.close_panels();game._switch_raid_world("harbor",true);game.in_raid=true;center=find_clear()
	test_tempo32();test_warnings32();test_smoke_perception();test_operator_kills();test_blink_wall();test_virtual_ammunition();test_cosmetic_skin30()
	results32.checks=checks;results32.failures=failures
	FileAccess.open("/tmp/homeward-visual32/checks.json",FileAccess.WRITE).store_string(JSON.stringify(results32,"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	for music in game.audio.music_players:music.stop();music.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear();game.queue_free();await create_timer(.1).timeout
	print("VISUAL32_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func test_anchors32():
	var box:=Rect2(30,40,720,360)
	for series in ["akm_vulcan","scar_prism","awm_dragon"]:
		var definition:Dictionary=SkinCollection.series_defs()[series]
		var entry:Dictionary={"id":definition.weapon_id,"weapon_skin":SkinCollection.preview_skin(series,definition.hidden_variant,.02),"attachments":{},"_preview_slots":true}
		var baseline:Transform2D=Art32.preview_transform(box,entry,true)
		for full in [false,true]:
			entry.attachments=PARTS32.duplicate(true) if full else {}
			Art32.prepare(entry,"side");Held32.prepare(entry)
			check(Art32.preview_transform(box,entry,true).is_equal_approx(baseline),series+" gunsmith framing remains fixed when attachments change")
			for rotated in [false,true]:
				entry.rotated=rotated
				var transform:Transform2D=Art32.preview_transform(box,entry,true);var anchors:Dictionary=Art32.attachment_anchors(box,entry,true)
				for slot in Templates32.SLOTS:
					check(anchors[slot].is_equal_approx(transform*Templates32.rect(entry,slot).get_center()),series+" "+slot+" connector uses exact painted rotation/scale")
					check(box.has_point(anchors[slot]),series+" "+slot+" connector remains in the preview")
			entry.rotated=false
			for angle_index in range(8):
				var angle:float=angle_index*TAU/8;var origin:=Vector2(400,300)
				var rest:Transform2D=Held32.pose_transform(origin,angle,entry)
				var recoil:Transform2D=Held32.pose_transform(origin,angle,entry,.125)
				var muzzle:Vector2=Held32._muzzle_point(entry)
				check((rest*muzzle).is_equal_approx(origin+Held32.muzzle_local(entry).rotated(angle)),series+" actual barrel/tracer anchor agrees at angle"+str(angle_index))
				for slot in Templates32.SLOTS:
					var local:Vector2=Templates32.rect(entry,slot,"top").get_center()
					check(((rest*local)-(recoil*local)).distance_to(Vector2.from_angle(angle)*2.2)<.001,series+" "+slot+" shares body recoil without drift")
			if full:
				for view in ["side","top"]:
					for part in Assets32.model(entry,view).parts:
						check(part.rect==Templates32.rect(entry,str(part.slot),view),series+" cached textured part uses the canonical mount")
				check(Templates32.rect(entry,"barrel","top").intersects(Templates32.rect(entry,"muzzle","top")),series+" barrel and suppressor have a real overlapping joint")
		var changed:Dictionary=entry.duplicate(true);changed.attachments.optic="red_dot"
		for slot in Templates32.SLOTS:
			if slot!="optic":check(Templates32.rect(entry,slot)==Templates32.rect(changed,slot),series+" replacing the optic never moves "+slot)
	results32.asset_cache=Assets32.stats()

func alpha_in_canonical(image:Image,area:Rect2)->int:
	var count:int=0
	var begin:Vector2i=Vector2i((area.position+Vector2(500,250))*Vector2(image.get_width()/1000.0,image.get_height()/500.0))
	var end:Vector2i=Vector2i((area.end+Vector2(500,250))*Vector2(image.get_width()/1000.0,image.get_height()/500.0))
	for y in range(maxi(0,begin.y),mini(image.get_height(),end.y)):
		for x in range(maxi(0,begin.x),mini(image.get_width(),end.x)):
			if image.get_pixel(x,y).a>.1:count+=1
	return count

func test_mounted_pixels32():
	for series in ["akm_vulcan","scar_prism","awm_dragon"]:
		var definition:Dictionary=SkinCollection.series_defs()[series]
		for variant in ["blue",definition.hidden_variant]:
			var entry:Dictionary={"id":definition.weapon_id,"weapon_skin":SkinCollection.preview_skin(series,variant,.02),"attachments":{}}
			Art32.prepare(entry,"side");var bare:Image=Assets32.model(entry,"side").texture.get_image()
			entry.attachments=PARTS32.duplicate(true);Art32.prepare(entry,"side")
			var model:Dictionary=Assets32.model(entry,"side");var mounted:Image=model.texture.get_image()
			var neck:=Rect2(150,10,70,160)
			check(alpha_in_canonical(bare,neck)>10,series+variant+" fixture contains actual rear-grip pixels")
			check(alpha_in_canonical(bare,neck)==alpha_in_canonical(mounted,neck),series+variant+" stock replacement preserves the real rear-grip neck pixels")
			var sockets:=Templates32.Mounts.sockets(Templates32.style(entry),"side")
			var seam:Vector2=sockets[Templates32.Mounts.Point.FRONT]
			check(alpha_in_canonical(mounted,Rect2(-500,-250,seam.x+498,500))==0,series+variant+" original front sight and complete barrel are removed together")
			for part in model.parts:
				if part.slot in ["grip","magazine"]:
					check(is_equal_approx(Art32.part_draw_rect(part,"side").position.y,part.rect.position.y),series+variant+" visible "+part.slot+" texture is top-socket mounted, not vertically centered")
			if series=="akm_vulcan":
				var residual:=Rect2(40,75,40,85) if variant=="blue" else Rect2(-80,129,37,35)
				check(alpha_in_canonical(bare,residual)>10 and alpha_in_canonical(mounted,residual)==0,variant+" actual original AK magazine right edge cannot remain beside its replacement")

func test_diamond32():
	var hidden:int=0
	for variant in SkinCollection.series_defs().scar_prism.variants.values():
		if variant.hidden:hidden+=1
	check(hidden==1,"SCAR still has exactly one hidden variant")
	var begin:int=Time.get_ticks_usec();var limit:=Rect2(-450,-195,900,370)
	for index in range(120):
		for view in ["side","top"]:
			var frame:Dictionary=FX32.diamond_frame(index*.21,view);var legal:bool=true
			for ring in frame.rings:
				for point in ring.points:legal=legal and limit.grow(-5).has_point(point)
			for gem in frame.gems:legal=legal and limit.grow(-30 if not gem.small else -6).has_point(gem.pos)
			check(legal,"diamond ring/crystal animation remains inside declared bounds "+str(index)+view)
			check(frame.rings.size()==4 and frame.gems.size()==13,"diamond geometry count stays fixed across animation")
	check(FX32._diamond_frames.size()==2,"only one latest diamond frame is retained per view")
	results32.diamond_240_frames_geometry_ms=(Time.get_ticks_usec()-begin)/1000.0

func fixture32(kind:String,tier:String,distance:float=240)->Dictionary:
	var z:Dictionary=setup20(kind,distance);game.raid_tier=tier;z.normal_loadout_checked=true;return z

func test_tempo32():
	results32.tempo={}
	for tier in ["normal","confidential","black","despair","no_return"]:
		var tempo:Dictionary=RaidCatalog.biological_tempo(tier);var row:Dictionary={"move":tempo.move,"cooldown":tempo.cooldown,"windup":tempo.windup}
		for kind in ["zombie","runner","stalker","brute","demon","angel","binder","bombardier","herald","spitter","gunner","elite"]:
			var z:Dictionary=fixture32(kind,tier,400);z.cooldown=5
			if RaidCatalog.is_human(kind):z.loadout=[gun_entry("m4a1")]
			var expected:float=5-.1/(1.0 if RaidCatalog.is_human(kind) else float(tempo.cooldown));game._update_enemies(.1)
			check(is_equal_approx(z.cooldown,expected),tier+" "+kind+" cooldown receives exactly one eligible multiplier")
			if kind in ["zombie","runner","stalker"]:
				z=fixture32(kind,tier,400);game._update_enemies(.1)
				var nominal:float={"zombie":48.0,"runner":87.0,"stalker":122.0}[kind]
				check(absf(z.pos.distance_to(center)-nominal*float(game._combat_settings().speed)*float(tempo.move)*.1)<.001,tier+" "+kind+" real collision movement uses the declared tempo")
				row[kind+"_speed"]=z.pos.distance_to(center)/.1
		for kind in ["gunner","elite"]:
			var human:Dictionary=fixture32(kind,tier,180);human.loadout=[gun_entry("m4a1")]
			var tactics:Dictionary=game._enemy_combat_profile(human);game._update_enemies(.01)
			check(is_equal_approx(human.windup,float(tactics.aim_time)),tier+" "+kind+" actual human aiming duration is unchanged by biological tempo")
			game._update_enemies(float(human.windup)+.001)
			check(game.projectiles.size()==1 and is_equal_approx(human.cooldown,game._enemy_shot_cooldown(human)),tier+" "+kind+" still fires one shot at its actual firearm cadence")
		results32.tempo[tier]=row
	for mode in ["classic","dungeon"]:
		game.game_mode=mode;game.raid_tier="no_return";check(game._biological_tempo()=={"move":1.0,"cooldown":1.0,"windup":1.0},mode+" existing simulation tempo remains unchanged")
	game.game_mode="extraction"

func test_warnings32():
	for tier in ["normal","confidential","black","despair","no_return"]:
		for pair in [["stalker",.55],["brute",1.05],["demon",.9],["angel",1.05],["binder",1.0],["bombardier",1.2],["herald",1.2]]:
			var z:Dictionary=fixture32(pair[0],tier);game._update_enemies(.01)
			var warning:float=z.windup;var expected:float=maxf(.75 if pair[0]=="brute" else .5,float(pair[1])*float(RaidCatalog.biological_tempo(tier).windup))
			check(is_equal_approx(warning,expected),tier+" "+pair[0]+" actual cast has scaled but bounded warning")
			game._update_enemies(warning-.02)
			check(game.projectiles.is_empty() and game.state.health==100 and float(z.get("leap_left",0))==0 and float(z.get("rush_left",0))==0,tier+" "+pair[0]+" cannot release or damage during its warning")
			game.operators.select("medic");game.operators.activate();game._update_enemies(.1)
			check(z.windup==0 and game.projectiles.is_empty(),tier+" "+pair[0]+" accelerated cast is still canceled by smoke")
		game.operators.reset_combat()
		var boss:Dictionary=make_boss("captain",2);game.raid_tier=tier;boss.health=200
		game._update_boss(boss,.01,game._combat_settings())
		check(boss.boss_action=="surge_ring" and boss.phase>=1.0,tier+" Boss expanding ring retains at least one second of warning")
		var warning:float=boss.phase;game._update_boss(boss,warning-.01,game._combat_settings());check(game.projectiles.is_empty(),tier+" Boss cannot release early")
		game._update_boss(boss,.02,game._combat_settings());var waves:Array=game.projectiles.duplicate(true)
		check(waves.size()==1,tier+" shortened Boss warning still releases exactly one physical wave")
		reset_player(center+Vector2(0,260));game.projectiles=waves.duplicate(true);advance_projectiles(2.1)
		check(game.state.health==100,tier+" unchanged ninety-degree sector remains safe")
		reset_player(center+Vector2(260,0));game.projectiles=waves.duplicate(true);advance_projectiles(1.2)
		check(game.state.health<100,tier+" actual wave still damages an exposed player")
		boss.pos+=Vector2(100,0);game.player_pos=center+Vector2(1200,0);var hp:float=boss.health
		game._update_boss(boss,.01,game._combat_settings());check(boss.leashing and boss.health==hp and game.projectiles.is_empty(),tier+" faster Boss disengages without healing while returning")
