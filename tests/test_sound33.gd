extends SceneTree
## Standalone: also runs against the exported game without importing other tests.
const WeaponAudio = preload("res://scripts/weapon_audio.gd")
var game
var checks:int=0
var failures:int=0
var origin:=Vector2.ZERO
var axis:=Vector2.RIGHT
var report:Dictionary={}

func _initialize():call_deferred("run")
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("SOUND33: "+message)

func enemy(kind:String,pos:Vector2,id:String="listener")->Dictionary:
	return {"id":id,"kind":kind,"pos":pos,"home":pos,"spawn_anchor":pos,"health":500.0,"max_health":500.0,"shield":0.0,"shield_max":0.0,"shield_regen":0.0,"alert":0.0,"cooldown":2.0,"stun":0.0,"facing":Vector2.RIGHT,"path":[],"repath":0.0,"wander":0.0,"windup":0.0,"phase":0.0,"leashing":false,"territory_radius":900.0,"boss_action":"idle","phase_max":1.0,"attack_counter":0,"charge_time":0.0,"loadout":[],"loot_dropped":false,"last_seen_pos":pos,"strafe_sign":1.0,"tactic_timer":2.0,"search_time":0.0,"normal_loadout_checked":true,"patrol_timer":30.0,"patrol_target":pos}

func reset():
	game.world.structures.clear();game.player_pos=origin;game.player_facing=-axis;game.cooldown=0;game.reload_timer=0;game.focus_paused=false;game.paused=false
	game.state.health=100;game.state.shield=0;game.state.stamina=100;game.state.buffs.clear();game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.active_weapon_slot="weapon";game.effects.clear();game.projectiles.clear();game.zombies.clear();game.operators.select("medic")
	game.game_mode="extraction";game.in_raid=true;game.raid_tier="black";game.hurt_timer=0;game.hud.close_panels()

func weapon(id:String,attachments:Dictionary={})->Dictionary:
	var gun:Dictionary=game.state._entry(id,1,0);gun.ammo=10;gun.ammo_rarity=0;gun.attachments=attachments.duplicate(true)
	return gun

func equip(gun:Dictionary):
	game.state.inventory=[gun];game.state.equipped.weapon=gun.uid;game.state.active_weapon_slot="weapon";game.cooldown=0;game.reload_timer=0

func find_lane()->bool:
	for y in range(200,int(game.world.world_size.y)-200,100):
		for x in range(200,int(game.world.world_size.x)-200,100):
			var point:=Vector2(x,y)
			if not game.world.is_walkable(point,25):continue
			for dir in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
				var end:Vector2=point+dir*1050
				if not game.world.is_walkable(end,25) or not game._line_clear(point,end):continue
				var clear:bool=true
				for i in range(22):
					if not game.world.is_walkable(point+dir*i*50,25):clear=false;break
				if clear:origin=point;axis=dir;return true
	return false

func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-sound33/state")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-sound33/state";root.add_child(game);game.set_process(false)
	# The acoustic harness tests SFX, not ambient looping playback in the dummy driver.
	for music in game.audio.music_players:music.stop();music.stream=null
	game.audio.music_cache.clear();game.audio.set_process(false)
	await process_frame
	game.start_mode("extraction",false);game.hud.close_panels();game._switch_raid_world("harbor",true);game.in_raid=true
	check(find_lane(),"a real unblocked 1050-unit acoustic test lane exists")
	report.lane={"origin":[origin.x,origin.y],"direction":[axis.x,axis.y]}
	test_model_ranges();test_suppressors();test_walls();test_memory();test_npc_shots();test_npc_sustain();test_smoke_and_blink();test_boss();test_save();test_ui_and_audio();test_cost();test_actual_crowd()
	report.checks=checks;report.failures=failures
	FileAccess.open("/tmp/homeward-sound33/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	for music in game.audio.music_players:music.stop();music.stream=null
	await create_timer(.1).timeout
	game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free();await process_frame;game=null
	# Two fast headless frames are not an audio-mixer synchronization barrier.
	await create_timer(.25).timeout
	print("SOUND33_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func test_model_ranges():
	report.models={}
	for id in GameCatalog.weapon_models():
		reset();var gun:Dictionary=weapon(id);var stats:Dictionary=GameCatalog.weapon_stats(gun);equip(gun)
		var near:Dictionary=enemy("zombie",origin+axis*float(stats.noise)*.99,"near")
		var far:Dictionary=enemy("zombie",origin+axis*float(stats.noise)*1.01,"far");game.zombies=[near,far]
		check(is_equal_approx(stats.noise,GameCatalog.weapon_models()[id].noise),id+" uses authoritative model noise")
		check(is_equal_approx(stats.noise_base,stats.noise) and stats.noise_reduction==0,id+" bare stats expose exact base/final/benefit")
		game._attack()
		check(gun.ammo==9 and near.get("heard_left",0)==6,id+" real shot reaches a listener just inside its declared radius")
		check(far.get("heard_left",0)==0,id+" real shot excludes a listener just outside its declared radius")
		report.models[id]={"class":stats.gun_class,"radius":stats.noise,"sound":game._gun_sound(gun,stats)}
	check(report.models.compound_bow.radius<report.models.glock17.radius and report.models.glock17.radius<report.models.mp5.radius,"bow/pistol/SMG have substantially distinct propagation")
	check(report.models.m4a1.radius<report.models.remington870.radius and report.models.remington870.radius<report.models.m249.radius and report.models.m249.radius<report.models.barrett_m82.radius,"rifle/shotgun/machinegun/heavy-sniper propagate progressively farther")

func test_suppressors():
	report.attachments={}
	for item in [[{},1.0],[{"muzzle":"suppressor"},.35],[{"muzzle":"hybrid_suppressor"},.24],[{"muzzle":"flash_hider"},.85],[{"muzzle":"compensator"},1.1],[{"barrel":"short_barrel"},1.15],[{"barrel":"long_barrel"},.92],[{"barrel":"match_barrel"},.90],[{"muzzle":"hybrid_suppressor","barrel":"match_barrel"},.216]]:
		reset();var gun:Dictionary=weapon("m4a1",item[0]);var stats:Dictionary=GameCatalog.weapon_stats(gun);equip(gun)
		check(is_equal_approx(stats.noise,500*float(item[1])),"attachment radius applies multiplicatively: "+str(item[0]))
		var close:Dictionary=enemy("zombie",origin+axis*stats.noise*.98,"close");var edge:Dictionary=enemy("zombie",origin+axis*stats.noise*1.02,"edge");game.zombies=[close,edge]
		game._attack();check(close.get("heard_left",0)>0 and edge.get("heard_left",0)==0,"actual attachment hearing boundary: "+str(item[0]))
		check(is_equal_approx(stats.noise_reduction,maxf(0,1-float(item[1]))),"reported suppression benefit matches actual radius")
		report.attachments[str(item[0])]={"radius":stats.noise,"reduction":stats.noise_reduction,"sound":game._gun_sound(gun,stats),"volume_db":game._gun_volume(stats,-14)}
	reset();var bare:Dictionary=weapon("m4a1");var suppressed:Dictionary=weapon("m4a1",{"muzzle":"suppressor"})
	var listener:Dictionary=enemy("zombie",origin+axis*300);game.zombies=[listener];equip(suppressed);game._attack();check(listener.alert==0,"suppressed M4 cannot attract a300-distance zombie")
	equip(bare);game._attack();check(listener.get("heard_left",0)>0,"the same bare M4 attracts the same zombie")
	listener.heard_left=0;listener.alert=0;bare.attachments.muzzle="suppressor";game.cooldown=0;game._attack()
	check(listener.heard_left==0,"installing a suppressor on the same UID changes the very next shot")
	bare.attachments.erase("muzzle");game.cooldown=0;game._attack();check(listener.heard_left>0,"removing it takes effect immediately without a stale hearing cache")
	listener.heard_left=0;listener.alert=0;bare.ammo=0;game.cooldown=0;game._attack();check(listener.heard_left==0,"an empty player trigger and reload attempt generate no gunshot event")

func test_walls():
	reset();var point:Vector2=origin+axis*100;game.world.structures=[{"type":"wall","pos":point,"rotation":0,"health":120}]
	var near:Dictionary=enemy("zombie",origin+axis*260,"near");var far:Dictionary=enemy("zombie",origin+axis*290,"far");game.zombies=[near,far]
	check(not game._line_clear(origin,near.pos),"wall fixture genuinely occludes source and listeners")
	check(is_equal_approx(game._audible_radius(origin,near.pos,500),275),"solid obstruction attenuates hearing radius to55percent")
	equip(weapon("m4a1"));game._attack()
	check(near.get("heard_left",0)>0 and far.get("heard_left",0)==0,"actual wall-muffled shot reaches only its reduced radius")
	var health:float=game.state.health;game.player_pos=origin-axis*200;game._build_navigation();game._update_enemies(.2)
	check(near.heard_pos==origin and game.state.health==health,"hearing through a wall supplies a source to navigate to, not a through-wall attack")
	game.world.structures.clear();game._build_navigation()

func test_memory():
	reset();var listener:Dictionary=enemy("zombie",origin+axis*600);game.zombies=[listener];equip(weapon("barrett_m82"));game._attack()
	var initial_seen:Vector2=listener.last_seen_pos;game.player_pos=origin+axis*100
	var before:Vector2=listener.pos;game._update_enemies(.1)
	check(listener.pos.distance_to(origin)<before.distance_to(origin),"actual AI approaches the last heard source")
	check(listener.heard_pos==origin and listener.last_seen_pos==initial_seen,"moving silently does not update either source memory or fake visual contact")
	check(not listener.get("seen_tracking",false) and listener.heard_source=="player","hearing does not masquerade as seeing")
	game.player_pos=origin;equip(weapon("m4a1"));game.zombies[0].pos=origin+axis*480
	for shot in range(12):
		game.cooldown=0;game.state.get_active_weapon().ammo=10;game._attack();game._update_enemies(.1)
		check(listener.heard_left>5.8 and listener.heard_pos==origin,"continuous real shots refresh only the actual sound location")
	game.player_pos=origin;listener.pos=origin+axis*800;game._update_enemies(6.1)
	check(listener.heard_left==0 and listener.heard_source=="" and listener.alert==0,"sound search expires without an unseen live target")
	game._emit_noise(origin,960);listener.pos=origin+axis*12;game.player_pos=origin+axis*900;game._update_enemies(.1)
	check(listener.heard_left<=.75 and listener.pos==origin+axis*12,"reaching an empty sound location stops movement and limits further search")
	game._update_enemies(1);check(listener.heard_left==0 and listener.alert==0,"empty sound location does not sustain permanent pursuit")
	reset();listener=enemy("gunner",origin+axis*800);listener.loadout=[weapon("m4a1")];game.zombies=[listener]
	game._emit_noise(origin,960);game.player_pos=origin+axis*50;before=listener.pos;game._update_enemies(.1)
	check(listener.pos.distance_to(origin)<before.distance_to(origin) and listener.heard_pos==origin,"human guard also investigates a heard source before returning home")
	check(game.projectiles.is_empty() and listener.windup==0 and not listener.seen_tracking,"heard-only guard cannot aim or fire at an unseen player")
	reset();var screamer:Dictionary=enemy("screamer",origin,"screamer");listener=enemy("zombie",origin+axis*120)
	screamer.alert=8;screamer.windup=.01;screamer.last_seen_pos=origin+axis*80;game.player_pos=origin+axis*900;game.zombies=[screamer,listener];game._update_enemies(.02)
	check(listener.last_seen_pos==origin+axis*80,"a delayed scream shares its prior sighting instead of the hidden player's live coordinates")

func test_npc_shots():
	reset();game.player_pos=origin+axis*950
	var shooter:Dictionary=enemy("gunner",origin,"shooter");shooter.loadout=[weapon("m249")];shooter.aim_point=origin-axis*200
	var listener:Dictionary=enemy("zombie",origin+axis*500,"listener");var guard:Dictionary=enemy("gunner",origin+axis*480,"ally");var boss:Dictionary=enemy("boss",origin+axis*470,"boss")
	game.zombies=[shooter,listener,guard,boss];var original:Array=shooter.loadout.duplicate(true)
	game._fire_enemy_weapon(shooter)
	check(listener.heard_pos==shooter.pos and listener.heard_source=="shooter","NPC actual gunfire reports the NPC source, never the player")
	check(guard.alert==0 and boss.alert==0 and shooter.alert==0,"NPC sound does not create player aggro in allied guards, Boss or itself")
	check(listener.last_seen_pos!=game.player_pos,"NPC gunfire cannot inject player coordinates into visual memory")
	game.zombies=[listener];var before:Vector2=listener.pos;game._update_enemies(.1)
	check(listener.pos.distance_to(origin)<before.distance_to(origin) and listener.pos.distance_to(game.player_pos)>before.distance_to(game.player_pos),"zombie really walks toward the gunman and away from an unseen player")
	check(game.projectiles.size()==1 and shooter.loadout==original,"audible NPC shooting preserves physical ammunition and one projectile per shot")
	shooter.combat_magazines={"0":0};listener.heard_left=0;listener.alert=0;game.zombies=[listener];game._fire_enemy_weapon(shooter)
	check(listener.heard_left==0,"an empty virtual trigger generates no fake noise")
	check(game._enemy_reload(shooter),"NPC reload remains available without consuming loot reserves")
	game._fire_enemy_weapon(shooter);check(listener.heard_left==6 and shooter.loadout==original,"actual post-reload shots resume sound with identical physical loot")

func test_npc_sustain():
	reset();game.player_pos=origin+axis*180
	var shooter:Dictionary=enemy("gunner",origin,"continuous_shooter");shooter.loadout=[weapon("akm")];shooter.loadout[0].ammo=0;shooter.cooldown=0
	var listener:Dictionary=enemy("zombie",origin+axis*530,"continuous_listener");game.zombies=[shooter,listener]
	var original:Array=shooter.loadout.duplicate(true);var heard_shots:int=0;var reload_seen:bool=false;var last_shot:float=0
	for frame in range(400):
		shooter.pos=origin;listener.pos=origin+axis*530;listener.stun=1.0;game.projectiles.clear();game._update_enemies(.1)
		if not game.projectiles.is_empty():
			heard_shots+=1;last_shot=frame*.1
			check(listener.heard_source=="continuous_shooter" and listener.heard_pos==origin,"every actual AI shot in repeated magazines exposes only its real firing position")
		if shooter.cooldown>=1.5 and game._enemy_combat_ammo(shooter)==int(game._enemy_weapon_stats(shooter).magazine):reload_seen=true
	check(heard_shots>60 and last_shot>37 and reload_seen,"actual AI fires throughout40seconds including timed reload windows")
	check(shooter.loadout==original,"sustained audible AI combat never consumes or replenishes dropped physical ammunition")
	report.npc_sustain={"simulated_seconds":40,"audible_actual_shots":heard_shots,"last_shot_second":last_shot,"reload_observed":reload_seen}

func test_smoke_and_blink():
	reset();game.operators.select("medic");check(game.operators.activate(),"medic activates real smoke in the isolated raid")
	var listener:Dictionary=enemy("zombie",origin+axis*160);game.zombies=[listener];game._emit_noise(origin,500)
	var old_seen:Vector2=listener.last_seen_pos;game.player_pos=origin+axis*55;game._update_enemies(.1)
	check(game.player_is_concealed() and listener.heard_pos==origin and listener.last_seen_pos==old_seen,"smoke does not silence sound, and concealed movement never relocates its source")
	check(game.state.health==100 and not listener.get("seen_tracking",false),"approaching a sound in smoke does not grant sight or contact damage")
	var gun:Dictionary=weapon("m4a1",{"muzzle":"suppressor"});equip(gun);game._attack()
	check(game.operators.revealed_remaining>2.4 and not game.player_is_concealed(),"even a suppressed actual shot reveals the medic for2.5seconds")
	game._update_enemies(.01);check(listener.seen_tracking and listener.last_seen_pos==game.player_pos,"revealed player is legitimately reacquired")
	game.operators.tick(2.6);var last_seen:Vector2=listener.last_seen_pos;game.player_pos=origin+axis*90;game._update_enemies(.1)
	check(game.player_is_concealed() and listener.last_seen_pos==last_seen,"smoke concealment returns without tracking subsequent silent movement")
	game.projectiles=[{"kind":"bullet","pos":game.player_pos-axis*20,"velocity":axis*500,"life":1.0,"radius":4.0,"damage":15.0,"color":Color.WHITE}]
	game._tick_projectiles(.1);check(game.state.health<100,"an already-released bullet still damages through smoke")
	reset();game.operators.select("weichong");listener=enemy("zombie",origin+axis*600);game.zombies=[listener];equip(weapon("barrett_m82"));game._attack()
	check(game.operators.activate(axis),"Weichong performs a real displacement")
	game._update_enemies(.1);check(listener.heard_pos==origin and not listener.get("seen_tracking",false),"blink does not teleport the earlier shot's source or grant omniscient pursuit")
	game.operators.cooldown=12;listener.health=1;listener.shield=0;game._hit_enemy(listener,10000)
	check(game.operators.cooldown==0,"actual kill still refreshes Weichong")

func test_boss():
	reset();var boss:Dictionary=enemy("boss",origin+axis*250);boss.boss_variant="captain";boss.home=boss.pos;game.zombies=[boss]
	game.world.structures=[{"type":"wall","pos":origin+axis*100,"rotation":0,"health":120}]
	for i in range(80):game._emit_noise(origin,960)
	check(boss.alert==0,"repeated blocked gunshots never force Boss to know a hidden player")
	game.world.structures.clear();game.operators.activate()
	for i in range(80):game._emit_noise(origin,960)
	check(boss.alert==0,"smoke-hidden sound cannot force Boss perception")
	game.operators.reset_combat();boss.leashing=true;boss.pos=origin+axis*400;boss.health=200
	game._emit_noise(origin,960);game._update_enemies(.1)
	check(boss.leashing and boss.alert==0 and boss.health==200,"gunshots do not interrupt return-to-home or grant healing en route")

func test_save():
	reset();var listener:Dictionary=enemy("zombie",origin+axis*600,"sound33_saved");game.zombies=[listener];game._emit_noise(origin,960);game._update_enemies(.4)
	var remaining:float=listener.heard_left
	check(game.save_game(false),"active heard-source state writes successfully to isolated storage")
	check(game.load_game(),"isolated saved hearing state reloads through the actual game loader")
	listener=game.zombies[0]
	check(listener.heard_pos==origin and is_equal_approx(listener.heard_left,remaining) and listener.heard_source=="player","source position, remaining lifetime and identity survive disk serialization")
	var before:Vector2=listener.pos;game._update_enemies(.1)
	check(listener.pos.distance_to(origin)<before.distance_to(origin) and listener.heard_left<remaining,"restored hearing resumes actual investigation without a fresh noise event")
	var old:Dictionary=game._snapshot_zone()
	for saved in old.enemies:
		saved.erase("heard_pos");saved.erase("heard_left");saved.erase("heard_source")
	game._restore_zone(old);check(float(game.zombies[0].get("heard_left",0))==0,"old saves without hearing fields do not gain invented sound memory")

func test_ui_and_audio():
	reset();var gun:Dictionary=weapon("m4a1");var quiet:Dictionary=weapon("m4a1",{"muzzle":"suppressor"});var loud:Dictionary=weapon("m4a1",{"barrel":"short_barrel"})
	var ui:=GunsmithUI.new();ui.setup(game.hud);ui.comparison_host=VBoxContainer.new();root.add_child(ui.comparison_host)
	ui._render_comparison(gun,quiet,true);var label:Label=ui.comparison_host.get_node("GunsmithSoundSummary")
	check(label.text.contains("175") and label.text.contains("500") and label.text.contains("65%"),"actual gunsmith preview displays effective175/base500/suppression65percent")
	ui._render_comparison(gun,loud,true);label=ui.comparison_host.get_node("GunsmithSoundSummary")
	check(label.text.contains("575") and label.text.contains("增响 15%"),"actual gunsmith preview also exposes louder barrel tradeoffs")
	ui.comparison_host.queue_free()
	var quiet_id: String = game._gun_sound(quiet)
	var normal_id: String = game._gun_sound(gun)
	check(quiet_id=="shot_ar_556_muffled" and game.audio.sounds[quiet_id].get_length()<game.audio.sounds[normal_id].get_length(),"suppressed rifle selects its own shorter report")
	var heavy: String = game._gun_sound(weapon("barrett_m82"))
	var medium: String = game._gun_sound(weapon("awm"))
	var automatic: String = game._gun_sound(weapon("m249"))
	check(heavy=="shot_sniper_50bmg" and medium=="shot_sniper_338" and automatic=="shot_machinegun_556","class and cartridge both select the report")
	check(game.audio.sounds[heavy].data!=game.audio.sounds[medium].data and game.audio.sounds[heavy].data!=game.audio.sounds[automatic].data,"report profiles produce distinct PCM waveforms")
	var handling := {}
	var seating := {}
	for id: String in ["glock17","mp5","m4a1","remington870","saiga12","svd","m24","m249","compound_bow"]:
		var entry: Dictionary=weapon(id)
		entry.ammo=0
		equip(entry)
		game.state.add_item(str(GameCatalog.items()[id].ammo_type),2,0)
		var family: String = GameCatalog.items()[id].gun_class
		var handle := WeaponAudio.reload_key(id,family,false)
		var seat := WeaponAudio.reload_key(id,family,true)
		game.audio.last_played.erase(handle)
		game.audio.last_played.erase(seat)
		game._reload()
		check(game.reload_timer>0.0 and game.audio.last_played.has(handle) and not game.audio.last_played.has(seat),id+" plays its own handling sound when reload starts")
		game._finish_reload()
		check(int(game.state.get_active_weapon().ammo)>0 and game.audio.last_played.has(seat),id+" plays its seating sound on a successful reload")
		handling[handle]=true
		seating[seat]=true
	check(handling.size()==9 and seating.size()==9,"all reload families and shotgun feed styles have unique cues")
	var count:int=game.audio.sounds.size();var voice_count:int=game.audio.voices.size()
	for i in range(600):game.audio.play_sfx(quiet_id,-22)
	check(game.audio.sounds.size()==count and game.audio.voices.size()==voice_count and voice_count==16,"repeated effects reuse a fixed16-voice pool without new resources")

func test_cost():
	reset();game.player_pos=origin+axis*1000
	for index in range(200):game.zombies.append(enemy("zombie",origin+axis*(40+index*5),"bench_%d"%index))
	var samples:Array=[]
	for frame in range(180):
		var start:int=Time.get_ticks_usec();game._emit_noise(origin,800,"bench_source");samples.append((Time.get_ticks_usec()-start)/1000.0)
	samples.sort();report.sound_event_200_listeners_ms={"median":samples[90],"p95":samples[170],"max":samples[-1],"samples":samples.size()}
	var keys:int=game.zombies[0].size()
	for i in range(1000):game._emit_noise(origin,80,"bench_source")
	check(game.zombies[0].size()==keys,"continuous sound reuses fixed per-enemy memory without growing event histories")

func statistics(samples:Array)->Dictionary:
	samples.sort()
	return {"median":samples[samples.size()/2],"p95":samples[int(samples.size()*.95)],"max":samples[-1],"samples":samples.size()}

func test_actual_crowd():
	reset();game._spawn_enemies();var natural:int=game.zombies.size();var hotspot:=Vector2.ZERO;var most:int=0
	for candidate in game.zombies:
		var nearby:int=0
		for other in game.zombies:
			if candidate.pos.distance_squared_to(other.pos)<960*960:nearby+=1
		if nearby>most:most=nearby;hotspot=candidate.pos
	game.player_pos=game._safe_actor_point(hotspot,12)
	game.zombies.sort_custom(func(a,b):return a.pos.distance_squared_to(hotspot)<b.pos.distance_squared_to(hotspot))
	game.zombies=game.zombies.slice(0,mini(100,game.zombies.size()));var original:Array=game.zombies.duplicate(true)
	report.actual_harbor_crowd={"generated":natural,"tested":original.size(),"within960":most,"position":[game.player_pos.x,game.player_pos.y],"models":{}}
	for row in [["m249",{}],["m4a1",{"muzzle":"suppressor"}],["barrett_m82",{}]]:
		game.zombies=original.duplicate(true);var gun:Dictionary=weapon(row[0],row[1]);equip(gun);var stats:Dictionary=GameCatalog.weapon_stats(gun)
		var emission:Array=[];var attacks:Array=[];var updates:Array=[]
		for frame in range(100):
			var start:int=Time.get_ticks_usec();game._emit_noise(game.player_pos,stats.noise);emission.append((Time.get_ticks_usec()-start)/1000.0)
			game.cooldown=0;gun.ammo=100;start=Time.get_ticks_usec();game._attack();attacks.append((Time.get_ticks_usec()-start)/1000.0)
			start=Time.get_ticks_usec();game._update_enemies(.1);updates.append((Time.get_ticks_usec()-start)/1000.0)
			game.projectiles.clear();game.effects.clear();game.state.health=100;game.hurt_timer=0
		report.actual_harbor_crowd.models[row[0]]={"noise_event_ms":statistics(emission),"actual_attack_ms":statistics(attacks),"enemy_update_ms":statistics(updates),"simulated_seconds":10.0}
	check(original.size()>=90,"real generated map stress includes roughly100 enemies without fabricating their positions")
