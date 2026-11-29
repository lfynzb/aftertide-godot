extends SceneTree
const Combat=preload("res://scripts/net/coop_combat.gd")
const CONTEXT=["state","expedition","operators","medicine_action","player_pos","player_facing","moving","sprinting","cooldown","hurt_timer","attack_anim","reload_timer","reload_uid","focus_input_grace","hit_marker_timer","hit_marker_critical","hit_marker_kill","damage_feedback_timer","last_hit_direction","shield_feedback","focus_paused","paused","extracting","extraction_progress","kills"]

class FakeSession extends Node:
	var game:Node
	var actors:Dictionary={}
	var local_peer_id:int=1
	var bound_peer_id:int=1
	var combat
	var enabled:bool=true
	var server:bool=true
	var is_host:bool:
		get:return server
	var events:Array=[]
	func blocks_local_save()->bool:return enabled
	func request_action(_operation:String,_args:Array=[])->bool:return false
	func active_raid()->bool:return enabled
	func host_raid()->bool:return enabled and server
	func live_actor_ids()->Array:
		var result:Array=[]
		for id in actors:
			if actors[id].get("state") is SurvivalState and actors[id].state.health>0 and actors[id].get("status","active")=="active":result.append(id)
		return result
	func capture()->Dictionary:
		var result:Dictionary={}
		for key in CONTEXT:result[key]=game.get(key)
		return result
	func apply(data:Dictionary):
		for key in CONTEXT:
			if data.has(key):game.set(key,data[key])
	func push_actor(id:int)->Dictionary:
		var token:Dictionary={"previous":bound_peer_id,"fallback":capture()}
		if actors.has(bound_peer_id):actors[bound_peer_id].merge(capture(),true)
		bound_peer_id=id;apply(actors[id]);return token
	func pop_actor(token:Dictionary):
		actors[bound_peer_id].merge(capture(),true);bound_peer_id=int(token.previous)
		apply(actors.get(bound_peer_id,token.fallback))
	func with_actor(id:int,action:Callable):
		var token:Dictionary=push_actor(id);var result=action.call();pop_actor(token);return result
	func broadcast_event(event:Dictionary):events.append(event.duplicate(true))

var game
var session:FakeSession
var combat
var origin:=Vector2(200,200)
var checks:int=0
var failures:int=0
var result:Dictionary={}
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("COOP40 COMBAT: "+label)

func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-coop40-combat")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-coop40-combat/state_%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels();game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="normal"
	origin=find_arena();result.arena=[origin.x,origin.y]
	session=FakeSession.new();session.game=game;root.add_child(session);combat=Combat.new();combat.setup(game,session);session.combat=combat;game.coop=session
	for id in range(1,5):
		var ctx:Dictionary=session.capture().duplicate(false);ctx.state=SurvivalState.new();ctx.state.reset();ctx.state.inventory.clear();ctx.state.health=100;ctx.state.shield=0;ctx.state.stamina=100
		for slot in ctx.state.equipped:ctx.state.equipped[slot]=""
		ctx.expedition=ExpeditionState.new();ctx.name="队员%d"%id
		ctx.operators=preload("res://scripts/operators.gd").new();ctx.operators.game=game;game.add_child(ctx.operators)
		ctx.medicine_action=preload("res://scripts/medicine_action.gd").new();ctx.medicine_action.game=game
		ctx.player_pos=origin+Vector2(id*80,0);ctx.player_facing=Vector2.RIGHT;ctx.kills=0;ctx.status="active";ctx.focus_paused=false;ctx.paused=false
		session.actors[id]=ctx
	session.apply(session.actors[1]);combat.start_raid(4)
	check(Combat.vector([{},0],Vector2.ONE)==Vector2.ONE and Combat.vector([NAN,0],Vector2.ONE)==Vector2.ONE,"malformed network vectors fail closed without conversion errors")
	test_scaling();test_context_and_fire();test_targeting();test_smoke();test_projectiles();test_more_hazards();test_special_contacts();test_kill_credit();test_remote_actions();test_client_visuals()
	result.checks=checks;result.failures=failures
	FileAccess.open("/tmp/homeward-coop40-combat/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	session.enabled=false;game.coop=null
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();session.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout
	print("COOP40_COMBAT_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func reset():
	session.enabled=true;session.server=true;session.events.clear();game.zombies.clear();game.effects.clear();game.projectiles.clear();game.world.structures.clear();game.hud.close_panels()
	for id in session.actors:
		var actor:Dictionary=session.actors[id];actor.state.health=100;actor.state.shield=0;actor.state.stamina=100;actor.state.buffs.clear();actor.state.inventory.clear()
		for slot in actor.state.equipped:actor.state.equipped[slot]=""
		actor.state.active_weapon_slot="weapon";actor.operators.select("medic");actor.medicine_action.cancel()
		actor.player_pos=origin+Vector2(id*100,0);actor.player_facing=Vector2.RIGHT;actor.cooldown=0;actor.reload_timer=0;actor.hurt_timer=0;actor.attack_anim=0;actor.moving=false;actor.sprinting=false;actor.kills=0;actor.focus_paused=false;actor.paused=false;actor.focus_input_grace=0;actor.extracting=false;actor.extraction_progress=0;actor.status="active"
	session.bound_peer_id=1;session.apply(session.actors[1]);combat.start_raid(4)

func find_arena()->Vector2:
	for y in range(450,2500,80):
		for x in range(450,3500,80):
			var center:=Vector2(x,y);var clear:bool=true
			for dy in range(-192,193,48):
				for dx in range(-192,577,48):
					if not game.world.is_walkable(center+Vector2(dx,dy),26):clear=false;break
				if not clear:break
			if clear:return center
	check(false,"physical multiplayer test arena has a clear collision footprint")
	return Vector2(800,800)

func gun(id:String,owner:int)->Dictionary:
	var entry:Dictionary=session.actors[owner].state._entry(id,1,0);entry.ammo=10;entry.ammo_rarity=0
	session.actors[owner].state.inventory.append(entry);session.actors[owner].state.equipped.weapon=entry.uid
	return entry

func enemy(kind:String,p:Vector2)->Dictionary:
	return {"id":"test_"+kind,"kind":kind,"pos":p,"home":p,"health":500.0,"max_health":500.0,"shield":0.0,"shield_max":0.0,"shield_regen":0.0,"alert":0.0,"cooldown":5.0,"stun":0.0,"facing":Vector2.RIGHT,"path":[],"repath":0.0,"wander":0.0,"windup":0.0,"phase":0.0,"leashing":false,"territory_radius":900.0,"boss_action":"idle","phase_max":1.0,"attack_counter":0,"charge_time":0.0,"loadout":[],"loot_dropped":false,"last_seen_pos":p,"strafe_sign":1.0,"tactic_timer":2.0,"search_time":0.0,"normal_loadout_checked":true,"patrol_target":p,"patrol_timer":20.0}

func test_scaling():
	reset();result.team_scaling=[]
	for count in range(1,5):
		combat.start_raid(count);var z:Dictionary=enemy("elite",origin);z.health=80;z.max_health=100
		var armor:Dictionary=session.actors[1].state._entry("plate_carrier",1,5);armor.upgrade=25;armor.progression_version=1;GameCatalog.normalize_enhancement(armor);z.loadout=[armor]
		combat.scale_spawn(z);combat.scale_spawn(z)
		var factor:float=1.0+(count-1)*.5
		check(z.health==80*factor and z.max_health==100*factor,"party%d scales HP once and preserves wounds"%count)
		game._sync_enemy_defense(z);var shield:float=z.shield_max;game._sync_enemy_defense(z)
		check(shield>0 and z.shield_max==shield,"party%d real nonzero defense refresh does not stack shield multiplier"%count)
		session.enabled=false;game._sync_enemy_defense(z);var base_shield:float=z.shield_max;session.enabled=true;game._sync_enemy_defense(z)
		check(is_equal_approx(z.shield_max,base_shield*factor),"party%d actual equipped shield receives the same frozen multiplier"%count)
		var scaled:Dictionary=game._enemy_combat_profile(z);session.enabled=false;var base:Dictionary=game._enemy_combat_profile(z);session.enabled=true
		check(is_equal_approx(float(scaled.damage_mult),float(base.damage_mult)*factor),"party%d actual enemy damage profile receives its fixed multiplier"%count)
		check(scaled.get("movement_mult",1)==base.get("movement_mult",1),"party size never changes movement difficulty")
		result.team_scaling.append({"players":count,"factor":factor,"health":z.max_health,"shield":shield})
	combat.start_raid(4);session.actors[4].status="left";check(combat.team_multiplier==2.5,"leaving the raid does not reduce its frozen difficulty")

func test_context_and_fire():
	reset();var first:Dictionary=gun("m1911",1);var second:Dictionary=gun("m4a1",2)
	var before:Vector2=game.player_pos;var original2:Vector2=session.actors[2].player_pos
	combat.tick_actor(2,{"move":[1,0],"aim":[1,0],"fire":false,"seq":1},.1)
	check(session.actors[2].player_pos.distance_to(original2)>13 and game.player_pos==before,"remote movement updates only that actor and restores local context")
	var z:Dictionary=enemy("zombie",session.actors[2].player_pos+Vector2(180,0));game.zombies=[z]
	var ally_health:float=session.actors[3].state.health
	combat.tick_actor(2,{"move":[0,0],"aim":[1,0],"fire":true,"seq":2},.01)
	check(second.ammo==9 and first.ammo==10 and z.health<500,"remote actual attack consumes its own ammo and damages the shared enemy once")
	check(session.actors[3].state.health==ally_health,"player hitscan passes a teammate without friendly damage")
	check(session.events.any(func(event):return event.type=="shot" and event.peer_id==2),"confirmed shot event carries its real owner")
	session.actors[2].extracting=true;session.actors[2].extraction_progress=3
	session.with_actor(2,func():combat.hurt_actor(2,10,0,"vest"))
	check(session.actors[2].damage_feedback_timer==.55 and session.actors[2].hurt_timer==0 and not session.actors[2].extracting and session.actors[2].state.health<100,"nested same-actor damage preserves feedback and extraction cancellation")
	check(game.state==session.actors[1].state and game.player_pos==before,"nested damage returns to the correct caller without cross-player mutation")

func test_targeting():
	reset();session.actors[1].player_pos=origin+Vector2(500,0);session.actors[2].player_pos=origin+Vector2(200,0);session.actors[3].player_pos=origin+Vector2(220,0);session.actors[4].player_pos=origin+Vector2(-100,0)
	session.actors[4].operators.smoke_center=session.actors[4].player_pos;session.actors[4].operators.smoke_remaining=7
	session.apply(session.actors[1]);var z:Dictionary=enemy("zombie",origin);game.zombies=[z]
	game._update_enemies(.1);check(z.target_peer_id==2 and z.pos.x>origin.x,"actual AI chooses the closest visible living teammate rather than host or concealed nearer actor")
	check(game.state==session.actors[1].state and game.player_pos==session.actors[1].player_pos,"enemy loop restores the local player after target binding")
	session.actors[2].state.health=0;game._update_enemies(.1)
	check(z.target_peer_id==3,"AI stops targeting a teammate who died earlier in the simulation")
	var wall:Vector2=origin+Vector2(100,0);game.world.structures=[{"type":"wall","pos":wall,"rotation":0,"health":120}]
	game._update_enemies(.1);check(not z.get("seen_tracking",false),"world walls still prevent actual multiplayer visual tracking")
	game.world.structures.clear()

func test_more_hazards():
	reset();session.actors[1].player_pos=origin;session.actors[2].player_pos=origin+Vector2(100,0);session.actors[3].player_pos=origin+Vector2(200,0);session.actors[4].player_pos=origin+Vector2(0,-100);session.apply(session.actors[1])
	game.projectiles=[{"kind":"judgment_ring","pos":origin,"life":.1,"max":.1,"inner_radius":60.0,"radius":160.0,"damage":10.0,"color":Color.WHITE}];game._tick_projectiles(.2)
	check(session.actors[1].state.health==100 and session.actors[2].state.health<100 and session.actors[3].state.health==100 and session.actors[4].state.health<100,"judgment ring preserves safe inner circle and outer range for every member")
	reset();session.actors[1].player_pos=origin+Vector2(100,0);session.actors[2].player_pos=origin+Vector2(100,80);session.actors[3].player_pos=origin+Vector2(200,0);session.actors[4].player_pos=origin+Vector2(-100,0);session.apply(session.actors[1])
	game.projectiles=[{"kind":"boss_beam","pos":origin,"direction":Vector2.RIGHT,"length":300.0,"radius":20.0,"life":.1,"damage":10.0,"color":Color.WHITE}];game._tick_projectiles(.2)
	check(session.actors[1].state.health<100 and session.actors[2].state.health==100 and session.actors[3].state.health<100 and session.actors[4].state.health==100,"one beam hits each exposed teammate along its finite segment only")
	reset();session.actors[1].player_pos=origin+Vector2(-50,0);session.actors[2].player_pos=origin+Vector2(50,0);session.apply(session.actors[1])
	var pool:Dictionary={"kind":"boss_pool","pos":origin,"life":2.0,"pulse":.8,"radius":120.0,"damage":10.0,"color":Color.GREEN};game.projectiles=[pool];game._tick_projectiles(.4)
	check(session.actors[1].state.health==100 and session.actors[2].state.health==100 and is_equal_approx(pool.pulse,.4),"toxic pool pulse timer advances once for the whole party without early damage")
	game._tick_projectiles(.41);check(session.actors[1].state.health<100 and session.actors[2].state.health<100 and is_equal_approx(pool.pulse,.8),"one due toxic pulse independently hurts both occupants")
	reset();game.projectiles=[{"kind":"boss_blast","pos":origin,"life":.1,"radius":120.0,"damage":10.0,"toxic":true,"color":Color.GREEN}];game._tick_projectiles(.2)
	check(game.projectiles.size()==1 and game.projectiles[0].kind=="boss_pool" and game.projectiles[0].life==3.2,"toxic blast creates exactly one unadvanced pool, not one per player")

func test_smoke():
	reset();session.actors[1].player_pos=origin;session.actors[2].player_pos=origin+Vector2(60,0);session.actors[3].player_pos=origin+Vector2(400,0);session.actors[4].player_pos=origin+Vector2(500,0);session.apply(session.actors[1])
	session.actors[1].operators.smoke_remaining=7;session.actors[1].operators.smoke_center=origin;session.actors[2].operators.select("weichong")
	check(combat.actor_concealed(1) and combat.actor_concealed(2) and not combat.actor_concealed(3),"one friendly smoke conceals only occupants")
	var second:Dictionary=gun("m4a1",2);combat.tick_actor(2,{"aim":[1,0],"move":[0,0],"fire":true,"seq":1},.01)
	check(second.ammo==9 and not combat.actor_concealed(2) and combat.actor_concealed(1),"shooting reveals only the shooter, including Weichong inside a medic cloud")
	for i in range(26):combat.tick_actor(2,{"aim":[1,0],"move":[0,0],"fire":false,"seq":i+2},.1)
	check(combat.actor_concealed(2),"the teammate becomes concealed again after2.5seconds")

func test_projectiles():
	reset();game.projectiles=[{"kind":"bullet","pos":origin,"velocity":Vector2(600,0),"life":2.0,"radius":4.0,"damage":10.0,"ammo_rarity":0,"color":Color.WHITE}]
	game._tick_projectiles(.8)
	check(session.actors[1].state.health<100 and session.actors[2].state.health==100 and game.projectiles.is_empty(),"one swept bullet hits the nearest teammate once and never traverses a consumed projectile")
	reset();session.actors[1].player_pos=origin+Vector2(-70,0);session.actors[2].player_pos=origin+Vector2(70,0);session.apply(session.actors[1])
	game.projectiles=[{"kind":"boss_blast","pos":origin,"velocity":Vector2.ZERO,"life":.1,"radius":120.0,"damage":10.0,"color":Color.RED}];game._tick_projectiles(.2)
	check(session.actors[1].state.health<100 and session.actors[2].state.health<100 and session.actors[3].state.health==100,"one blast independently damages all occupants and leaves distant members safe")
	check(game.effects.filter(func(effect):return effect.kind=="boss_slam").size()==1,"shared blast visualization is emitted once, not once per player")
	reset();session.actors[1].player_pos=origin+Vector2(-100,0);session.actors[2].player_pos=origin+Vector2(0,100);session.actors[3].player_pos=origin+Vector2(100,0);session.apply(session.actors[1])
	var wave:Dictionary={"kind":"surge_wave","pos":origin,"velocity":Vector2.ZERO,"life":3.0,"radius":0.0,"speed":200.0,"max_radius":500.0,"gap_angle":0.0,"gap_half":.3,"hit":false,"damage":10.0,"color":Color.RED};game.projectiles=[wave];game._tick_projectiles(.6)
	check(is_equal_approx(wave.radius,120) and is_equal_approx(wave.life,2.4),"a4-person wave advances its global radius and lifetime only once")
	check(session.actors[1].state.health<100 and session.actors[2].state.health<100 and session.actors[3].state.health==100,"wave tracks separate victims and honors its safe sector per teammate")
	var health:float=session.actors[1].state.health;session.actors[1].hurt_timer=0;session.apply(session.actors[1]);game._tick_projectiles(.1)
	check(session.actors[1].state.health==health and wave.hit_peers.size()==2,"wave remembers each hit even when that player's general hurt grace has elapsed")
	reset();game.projectiles=[{"kind":"tether","pos":origin,"velocity":Vector2(600,0),"life":2.0,"radius":8.0,"damage":7.0,"color":Color.WHITE}];game._tick_projectiles(.3)
	check(session.actors[1].state.stamina==72 and game.player_pos.x<origin.x+100 and session.actors[2].state.stamina==100,"tether drains and displaces only its actual victim through nested context")
	reset();session.actors[1].player_pos=origin+Vector2(-100,0);session.actors[2].player_pos=origin+Vector2(100,0);session.apply(session.actors[1]);game.world.structures=[{"type":"wall","pos":origin+Vector2(50,0),"rotation":0,"health":120}]
	game.projectiles=[{"kind":"boss_blast","pos":origin,"velocity":Vector2.ZERO,"life":.1,"radius":200.0,"damage":10.0,"color":Color.RED}];game._tick_projectiles(.2)
	check(session.actors[1].state.health<100 and session.actors[2].state.health==100,"AOE checks walls for each actor separately")
	game.world.structures.clear()

func test_special_contacts():
	reset();session.actors[1].player_pos=origin+Vector2(-50,0);session.actors[2].player_pos=origin+Vector2(50,0);session.apply(session.actors[1])
	var z:Dictionary=enemy("brute",origin);z.leap_origin=origin;z.leap_target=origin;z.leap_left=.1;z.leap_duration=.44
	game._tick_brute_leap(z,.2,game._enemy_combat_profile(z))
	check(session.actors[1].state.health<100 and session.actors[2].state.health<100,"one brute landing hits every exposed nearby teammate")
	reset();z=enemy("stalker",origin);var count:int=combat.swept_hit(z,origin,origin+Vector2(230,0),30,10,"test_hits")
	check(count==2 and session.actors[1].state.health<100 and session.actors[2].state.health<100,"a swept rush can physically contact two different teammates")
	check(combat.swept_hit(z,origin,origin+Vector2(230,0),30,10,"test_hits")==0,"the same rush never repeatedly damages its previous victims")

func test_kill_credit():
	reset();var z:Dictionary=enemy("zombie",origin+Vector2(200,0));z.health=.01;game.zombies=[z]
	session.actors[2].operators.select("weichong");session.actors[2].operators.cooldown=10
	session.with_actor(2,func():game._hit_enemy(z,40.0))
	check(z.health<=0 and session.actors[2].kills==1 and session.actors[1].kills==0,"direct kill belongs to the attacking actor")
	check(session.actors[2].operators.cooldown==0,"kill refreshes the correct Weichong skill")
	var objects:int=game.world.objects.size();session.with_actor(2,func():game._hit_enemy(z,40.0))
	check(game.world.objects.size()==objects and session.actors[2].kills==1,"dead enemies cannot generate duplicate multiplayer loot or kill credit")

func test_remote_actions():
	reset();game.hud.toggle_panel("inventory");var panel:String=game.hud.panel_name
	session.actors[2].paused=true;session.actors[2].focus_paused=true
	var activated:bool=session.with_actor(2,func():return game.operators.activate(Vector2.RIGHT))
	check(activated and session.actors[2].operators.smoke_remaining==7,"remote skill is not blocked by the host's local panel or focus state")
	check(game.hud.panel_name==panel and session.events.any(func(event):return event.type=="notice" and event.peer_id==2),"remote skill notices route to their owner without closing host menus")
	var med:Dictionary=session.actors[2].state._entry("medkit",1,0);session.actors[2].state.inventory.append(med);session.actors[2].state.health=30
	session.with_actor(2,func():game.medicine_action.start(med.uid));check(game.hud.panel_name==panel,"remote medicine start never closes the host panel")
	session.with_actor(2,func():game.medicine_action.tick(5))
	check(session.actors[2].state.health>30 and session.actors[2].state.get_item(med.uid).is_empty() and session.actors[1].state.health==100,"remote medicine consumes and heals only its owner")
	game.hud.close_panels()

func test_client_visuals():
	reset();var first:Dictionary=gun("akm",1);session.server=false
	var z:Dictionary=enemy("zombie",origin+Vector2(250,0));game.zombies=[z];var hp:float=z.health
	game._attack();game._hurt_player(99,0)
	check(z.health==hp and session.actors[1].state.health==100 and first.ammo==10,"client cannot execute authoritative damage or consume real ammunition")
	var before:Vector2=game.player_pos;combat.predict_local({"move":[1,0],"aim":[1,0],"fire":true,"seq":1},.05)
	check(game.player_pos.x>before.x and not game.effects.is_empty() and first.ammo==10 and z.health==hp,"client predicts movement and muzzle feedback while preserving real ammo and health")
	var appearance:Dictionary={"name":"御龙队员","operator_id":"weichong","gear":{"weapon":{"id":"awm","rarity":5,"upgrade":25,"weapon_skin":{"id":"dragon","series":"awm_dragon","variant":"dragon","wear":.02,"hidden":true},"attachments":{"optic":"scope_8x"}}}}
	var remote_state=session.actors[2].state;session.actors[2].erase("state");combat.set_appearance(2,appearance)
	combat.ingest_snapshot([{"peer_id":2,"player_pos":[300,300],"player_facing":[1,0],"health":80,"max_health":125,"moving":true}],1.0)
	combat.ingest_snapshot([{"peer_id":2,"player_pos":[400,300],"player_facing":[0,1],"health":80,"max_health":125,"moving":true}],1.1)
	var entities:Array=combat.remote_entities(.05);var remote:Dictionary={}
	for item in entities:
		if item.peer_id==2:remote=item
	check(not remote.is_empty() and absf(remote.pos.x-350)<.01,"remote actor renders at100ms buffered interpolation, not abrupt latest position")
	check(remote.health==80 and remote.max_health==125,"remote health bar uses authority maximum instead of empty local placeholder state")
	check(remote.gear.weapon.weapon_skin.series=="awm_dragon" and remote.gear.weapon.attachments.optic=="scope_8x" and remote.operator_id=="weichong","remote appearance retains the actual skin, attachments and operator")
	check(game.actors._visual_equipment(remote)==remote.gear,"actual character renderer reads remote gear instead of host equipment")
	remote.gear.helmet={};remote.gear.legs={};remote.gear.vest={}
	check(not game.actors._visual_equipment(remote).has("helmet") and not game.actors._visual_equipment(remote).has("legs"),"remote unequipped slots cannot reach worn-gear drawing as empty item dictionaries")
	for index in range(40):combat.ingest_snapshot([{"peer_id":2,"player_pos":[400+index,300],"player_facing":[1,0]}],2+index*.05)
	check(combat._remote_frames[2].size()==12,"remote pose history remains bounded to12 snapshots")
	for index in range(160):combat.predict_local({"move":[0,0],"aim":[1,0],"fire":false,"seq":index+2},.01)
	check(combat._pending_inputs.size()==120,"unacknowledged prediction history remains bounded")
	combat.ingest_snapshot([{"peer_id":1,"player_pos":Combat.wire(game.player_pos),"ack_seq":161}],5)
	check(combat._pending_inputs.is_empty(),"server acknowledgements retire local prediction history")
	session.actors[2].state=remote_state;session.server=true
