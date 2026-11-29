class_name CoopCombat
extends RefCounted
## Host owns all damage and timers. Context switches are synchronous, never awaited.
var game:Node
var session:Node
var party_size:int=1
var team_multiplier:float=1.0
var _enemy_token:Dictionary={}
var _live_ids:Array=[]
var _reveal:Dictionary={}
var _shot_serial:Dictionary={}
var _received_serial:Dictionary={}
var _appearances:Dictionary={}
var _remote_frames:Dictionary={}
var _remote_clock:float=0
var _pending_inputs:Array=[]
var _predicted_cooldown:float=0
var _correction:Vector2=Vector2.INF
var _last_prediction_seq:int=-1
const INTERPOLATION:float=0.10
const MAX_INPUT_HISTORY:int=120
const HeldArt=preload("res://scripts/held_weapon_art.gd")
const DepthInfected=preload("res://scripts/depth_infected.gd")
const MeleeCombat=preload("res://scripts/melee_combat.gd")

func setup(owner:Node,coordinator:Node):
	game=owner;session=coordinator

func start_raid(count:int):
	party_size=clampi(count,1,4);team_multiplier=1.0+0.5*(party_size-1)
	_reveal.clear();_shot_serial.clear();_received_serial.clear();_remote_frames.clear();_pending_inputs.clear();_enemy_token.clear()
	_predicted_cooldown=0;_correction=Vector2.INF;_last_prediction_seq=-1

func active()->bool:return is_instance_valid(session) and session.active_raid()
func host()->bool:return active() and session.host_raid()
func _actor(id:int)->Dictionary:return session.actors.get(id,{})
func _ids()->Array:return session.live_actor_ids() if active() else []
func _position(actor:Dictionary)->Vector2:
	if active() and is_same(actor,_actor(int(session.bound_peer_id))):return game.player_pos
	return vector(actor.get("player_pos",Vector2.ZERO))
static func vector(value,fallback:Vector2=Vector2.ZERO)->Vector2:
	if value is Vector2:return value if value.is_finite() else fallback
	if value is Array and value.size()>=2:
		if not (value[0] is int or value[0] is float) or not (value[1] is int or value[1] is float):return fallback
		var result:=Vector2(float(value[0]),float(value[1]));return result if result.is_finite() else fallback
	return fallback
static func wire(p:Vector2)->Array:return [p.x,p.y]

func _operator_state(actor:Dictionary)->Dictionary:
	if is_instance_valid(actor.get("operators")):return actor.operators.serialize()
	return actor.get("operator_state",{})

func reveal_remaining(id:int)->float:return float(_reveal.get(id,0))

func actor_concealed(id:int)->bool:
	if not active() or float(_reveal.get(id,0))>0:return false
	var actor:Dictionary=_actor(id)
	if actor.is_empty():return false
	if float(_operator_state(actor).get("revealed_remaining",0))>0:return false
	var point:Vector2=_position(actor)
	# A friendly smoke hides each occupant independently; another player's shot cannot reveal them.
	for ally_id in _ids():
		var op:Dictionary=_operator_state(_actor(int(ally_id)))
		if float(op.get("smoke_remaining",0))>0 and point.distance_to(vector(op.get("smoke_center",[])))<=175:return true
	return false

func bound_concealed()->bool:return actor_concealed(int(session.bound_peer_id))
func blocks_sight(from:Vector2,to:Vector2)->bool:
	if not bound_concealed():return false
	for id in _ids():
		var op:Dictionary=_operator_state(_actor(int(id)))
		if float(op.get("smoke_remaining",0))<=0:continue
		if Geometry2D.get_closest_point_to_segment(vector(op.get("smoke_center",[])),from,to).distance_to(vector(op.get("smoke_center",[])))<=175:return true
	return false

func tick_actor(peer_id:int,input:Dictionary,delta:float):
	if not host() or not session.live_actor_ids().has(peer_id):return
	var actor:Dictionary=_actor(peer_id);actor["combat_input"]=input.duplicate()
	session.with_actor(peer_id,func():_tick_bound_actor(input,clampf(delta,0,0.1)))

func _tick_bound_actor(input:Dictionary,delta:float):
	var id:int=int(session.bound_peer_id)
	_reveal[id]=maxf(0,float(_reveal.get(id,0))-delta)
	game.operators.tick(delta);game.medicine_action.tick(delta)
	for key in ["focus_input_grace","hit_marker_timer","damage_feedback_timer","hurt_timer"]:game.set(key,maxf(0,float(game.get(key))-delta))
	game._advance_attack_animation(delta)
	var wants_fire: bool = bool(input.get("fire",false)) and game.focus_input_grace<=0
	var machinegun: bool = game._uses_machinegun_cadence()
	game._advance_attack_cooldown(delta,wants_fire and machinegun)
	var direction:Vector2=vector(input.get("move",[])).limit_length(1)
	var facing:Vector2=vector(input.get("aim",[]),game.player_facing)
	if facing.length_squared()>.001:game.player_facing=facing.normalized()
	game.moving=direction.length_squared()>.01
	game.sprinting=bool(input.get("sprint",false)) and game.moving and game.state.stamina>4
	var speed:float=_movement_speed(bool(input.get("aiming",false)))
	if speed<=0:game.moving=false;game.sprinting=false
	game.player_pos=game._move(game.player_pos,direction*speed*delta,12)
	game.state.tick(delta,game.sprinting,false)
	if machinegun:game._advance_reload_timer(delta,true)
	if wants_fire:game._attack_held(machinegun)
	if not machinegun:game._advance_reload_timer(delta,false)
	_actor(id)["ack_seq"]=maxi(int(_actor(id).get("ack_seq",-1)),int(input.get("seq",-1)))

func _movement_speed(aiming:bool)->float:
	var speed:float=game.player_movement_speed()
	if game.sprinting:speed*=1.65
	if not game.medicine_action.uid.is_empty() or (active() and not host() and game.medicine_action.remaining>0):speed*=.55
	if aiming:speed*=.65
	return speed

func bound_aiming()->bool:return bool(_actor(int(session.bound_peer_id)).get("combat_input",{}).get("aiming",false))

func begin_enemy_frame():
	_live_ids=_ids();_enemy_token={}

func _detect_range(z:Dictionary,actor:Dictionary)->float:
	if z.kind=="boss":return float(RaidCatalog.boss_profile(str(z.get("boss_variant",""))).get("range",470))*RaidCatalog.RAID_BOSS_REACH_SCALE+80
	if RaidCatalog.is_human(str(z.kind)):return (580 if RaidCatalog.is_elite_gunner(str(z.kind)) else 540)+(80 if game.raid_tier in ["black","despair","no_return"] else 0)
	if z.kind in ["demon","angel","binder","bombardier","herald","brute","stalker"]:return 450
	return 410 if z.kind=="spitter" else 320 if actor.get("sprinting",false) else 250

func select_enemy_target(z:Dictionary)->int:
	var best:int=0;var best_distance:float=INF
	for raw in _live_ids:
		var id:int=int(raw);var actor:Dictionary=_actor(id);var position:Vector2=_position(actor)
		if z.kind=="boss" and position.distance_to(z.get("home",z.pos))>float(z.get("territory_radius",620)):continue
		var distance:float=z.pos.distance_to(position)
		if distance>=best_distance or distance>=_detect_range(z,actor) or actor_concealed(id):continue
		var clear:bool=game._shot_line_clear(z.pos,position) if RaidCatalog.is_human(str(z.kind)) or z.kind=="boss" else game._line_clear(z.pos,position)
		if not clear:continue
		best=id;best_distance=distance
	if best!=0:return best
	var previous:int=int(z.get("target_peer_id",0))
	if _live_ids.has(previous):return previous
	var heard:int=int(z.get("heard_peer_id",0))
	if float(z.get("heard_left",0))>0 and _live_ids.has(heard):return heard
	# No visible target: bind a real surviving actor for timers, never manufacture a sighting.
	for raw in _live_ids:
		var distance:float=z.pos.distance_to(_position(_actor(int(raw))))
		if distance<best_distance:best=int(raw);best_distance=distance
	return best

func bind_enemy_target(z:Dictionary)->bool:
	if not _enemy_token.is_empty():session.pop_actor(_enemy_token);_enemy_token={}
	_live_ids=_ids()
	var id:int=select_enemy_target(z)
	if id==0:return false
	if int(z.get("target_peer_id",0))!=id:
		z.last_seen_pos=z.pos;z.search_time=0.0;z.seen_tracking=false;z.repath=0.0
		z.target_peer_id=id
	_enemy_token=session.push_actor(id)
	return true

func end_enemy_frame():
	if not _enemy_token.is_empty():session.pop_actor(_enemy_token)
	_enemy_token={};_live_ids=[]

func scale_spawn(z:Dictionary):
	if not host() or z.get("coop_scaled",false):return
	z.health*=team_multiplier;z.max_health*=team_multiplier;z.coop_scaled=true;z.coop_scale=team_multiplier

func scale_defense(z:Dictionary):
	if host():z.shield_max=float(z.get("shield_max",0))*team_multiplier

func scale_profile(profile:Dictionary)->Dictionary:
	if not host():return profile
	var result:Dictionary=profile.duplicate();result.damage_mult=float(result.get("damage_mult",1))*team_multiplier
	return result

func hurt_actor(id:int,amount:float,ammo:int=-1,slot:String="vest",penetration:float=0,source:Vector2=Vector2.INF,bypass_shield:bool=false):
	if not host() or not _ids().has(id):return
	session.with_actor(id,func():game._hurt_by_enemy(amount,ammo,slot,penetration,source,bypass_shield))

func area_hit(center:Vector2,radius:float,damage:float,source:Vector2=Vector2.INF,require_visible:bool=false)->int:
	var hits:int=0
	for raw in _ids():
		var id:int=int(raw);var p:Vector2=_position(_actor(id))
		if p.distance_to(center)>=radius or not game._line_clear(center,p):continue
		if require_visible and actor_concealed(id):continue
		hurt_actor(id,damage,-1,"vest",0,center if not source.is_finite() else source);hits+=1
	return hits

func swept_hit(z:Dictionary,from:Vector2,to:Vector2,radius:float,damage:float,key:String,capacity_fraction:float=0.0)->int:
	var hit_ids:Dictionary=z.get(key,{})
	var count:int=0
	for raw in _ids():
		var id:int=int(raw);var p:Vector2=_position(_actor(id))
		if hit_ids.has(id) or Geometry2D.get_closest_point_to_segment(p,from,to).distance_to(p)>=radius or not game._line_clear(to,p):continue
		if capacity_fraction>0.0:
			session.with_actor(id,func():game._hurt_by_enemy(game._capacity_based_enemy_hit(capacity_fraction),-1,"legs",0,to))
		else:hurt_actor(id,damage,-1,"legs",0,to)
		hit_ids[id]=true;count+=1
	z[key]=hit_ids
	return count

func emit_player_noise(radius:float):
	game._emit_noise(game.player_pos,radius)
	for z in game.zombies:
		if z.get("heard_source","")=="player" and z.get("heard_pos")==game.player_pos and float(z.get("heard_left",0))==6.0:z.heard_peer_id=int(session.bound_peer_id)

func on_player_shot(gun:Dictionary,new_effects:Array):
	if not host():return
	var id:int=int(session.bound_peer_id);_reveal[id]=2.5
	_shot_serial[id]=int(_shot_serial.get(id,0))+1
	var ends:Array=[]
	for effect in new_effects:
		if effect.get("kind","")=="tracer":ends.append(wire(effect.end))
	session.broadcast_event({"type":"shot","peer_id":id,"shot_seq":_shot_serial[id],"pos":wire(game.player_pos),"facing":wire(game.player_facing),"weapon_id":gun.get("id",""),"ends":ends})

func on_player_hit(critical:bool,killed:bool):
	if host():session.broadcast_event({"type":"hit_feedback","peer_id":int(session.bound_peer_id),"critical":critical,"kill":killed})

func on_player_hurt(amount:float):
	if host():session.broadcast_event({"type":"hurt","peer_id":int(session.bound_peer_id),"amount":amount,"health":game.state.health,"shield":game.state.shield,"shield_recharge_delay":game.state.shield_recharge_delay,"direction":wire(game.last_hit_direction),"shield_feedback":game.shield_feedback})

func tick_projectiles(delta:float):
	if not host():return
	for i in range(game.projectiles.size()-1,-1,-1):
		var shot:Dictionary=game.projectiles[i];shot.life-=delta
		var kind:String=str(shot.get("kind",""))
		if kind=="surge_wave":
			var active_delta:float=maxf(0,delta-maxf(0,float(shot.get("delay",0))))
			shot.delay=maxf(0,float(shot.get("delay",0))-delta)
			var previous:float=shot.radius;shot.radius+=float(shot.speed)*active_delta
			var hits:Dictionary=shot.get("hit_peers",{})
			for raw in _ids():
				var id:int=int(raw);var point:Vector2=_position(_actor(id));var offset:Vector2=point-shot.pos
				var safe:bool=absf(wrapf(offset.angle()-float(shot.gap_angle),-PI,PI))<float(shot.gap_half)
				if active_delta>0 and not hits.has(id) and not safe and offset.length()>=previous-26 and offset.length()<=float(shot.radius)+26 and game._line_clear(shot.pos,point):hurt_actor(id,shot.damage,-1,"vest",0,shot.pos);hits[id]=true
			shot.hit_peers=hits
			if shot.life<=0 or shot.radius>shot.max_radius:game.projectiles.remove_at(i)
			continue
		if kind in ["judgment_ring","boss_beam","boss_blast","boss_pool"]:
			var snowburst:=str(shot.get("style",""))=="depth_snowburst"
			if kind=="boss_pool":shot.pulse=float(shot.get("pulse",0))-delta
			var pulse:bool=kind=="boss_pool" and shot.life>0 and shot.pulse<=0
			if shot.life<=0 or pulse:
				if pulse:shot.pulse=0.8
				if kind!="boss_pool" or pulse:
					for raw in _ids():
						var id:int=int(raw);var p:Vector2=_position(_actor(id));var distance:float=shot.pos.distance_to(p);var inside:bool=false
						match kind:
							"judgment_ring":inside=distance+12>=float(shot.inner_radius) and distance-12<=float(shot.radius)
							"boss_beam":inside=Geometry2D.get_closest_point_to_segment(p,shot.pos,shot.pos+shot.direction*float(shot.length)).distance_to(p)<float(shot.radius)+12
							"boss_blast":inside=distance<float(shot.radius)+12
							"boss_pool":inside=distance<float(shot.radius)
						if inside and game._line_clear(shot.pos,p):
							if not snowburst:hurt_actor(id,shot.damage,-1,"vest",0,shot.pos)
							elif id!=int(shot.get("direct_peer_id",0)):
								session.with_actor(id,func():
									if game._hurt_by_enemy(float(shot.damage),-1,"vest",0,shot.pos) and game.state.health>0.0:
										game._apply_snow_freeze())
				if kind=="judgment_ring":game.effects.append({"kind":"judgment_flash","pos":shot.pos,"inner_radius":shot.inner_radius,"radius":shot.radius,"color":shot.color,"life":.36,"max":.36})
				elif kind=="boss_beam":game.effects.append({"kind":"beam_flash","pos":shot.pos,"end":shot.pos+shot.direction*float(shot.length),"color":shot.color,"life":.22,"max":.22})
				elif kind=="boss_blast":
					var style:=str(shot.get("style",""))
					game._effect(style if style=="hell_pillar" or style.begins_with("depth_") else "boss_slam",shot.pos,shot.get("color",Color("e8ac6f")),.35)
					if shot.get("toxic",false):game.projectiles.append({"kind":"boss_pool","pos":shot.pos,"velocity":Vector2.ZERO,"life":3.2,"pulse":.8,"radius":shot.radius,"damage":float(shot.damage)*.45,"source_id":shot.get("source_id",""),"color":shot.get("color",Color("b5d66f"))})
				if not pulse:game.projectiles.remove_at(i)
			continue
		var snow:=kind=="depth_snowball"
		if snow:
			var target_id:=int(shot.get("target_peer_id",0))
			var target:=_position(_actor(target_id)) if _ids().has(target_id) else Vector2.INF
			DepthInfected.track_snowball(shot,target if target.is_finite() and game._line_clear(shot.pos,target) else Vector2.INF,delta)
		var motion:Vector2=shot.velocity*delta;var steps:int=maxi(1,ceili(motion.length()/8.0));var dead:bool=shot.life<=0
		for step in range(steps):
			if dead:break
			shot.pos+=motion/steps
			var clear:bool=game.world.is_walkable(shot.pos,3) if snow else game.world.is_projectile_clear(shot.pos,3)
			if not clear:
				if snow:shot.pos-=motion/steps
				dead=true;game._effect("impact",shot.pos,Color("dcc4a1"),.18);break
			var closest:int=0;var nearest:float=INF
			for raw in _ids():
				var id:int=int(raw);var position:=_position(_actor(id));var distance:float=shot.pos.distance_squared_to(position)
				if distance<pow(float(shot.radius)+12,2) and distance<nearest and (not snow or game._line_clear(shot.pos,position)):closest=id;nearest=distance
			if closest!=0:
				var source:Vector2=shot.pos-shot.velocity.normalized()*100
				if snow:
					session.with_actor(closest,func():game._hurt_snowball(shot))
					shot.direct_peer_id=closest
				else:hurt_actor(closest,float(shot.get("damage",10)),int(shot.get("ammo_rarity",-1)),str(shot.get("hit_slot","vest")),float(shot.get("penetration",0)),source,bool(shot.get("bypass_shield",false)))
				if kind=="tether":session.with_actor(closest,func():
					game.state.stamina=maxf(0,game.state.stamina-28);game.player_pos=game._move(game.player_pos,-shot.velocity.normalized()*game.enemy_displacement(65.0),12);game._effect("tether_hit",game.player_pos,Color("d2b8de"),.65))
				dead=true
		if dead:
			game.projectiles.remove_at(i)
			if snow:game.projectiles.append(DepthInfected.snow_break(shot))

func set_appearance(peer_id:int,data:Dictionary):
	_appearances[peer_id]=data.duplicate(true)

func _appearance(peer_id:int)->Dictionary:
	var ctx:Dictionary=_actor(peer_id)
	if ctx.get("state") is SurvivalState and (host() or peer_id==int(session.local_peer_id)):
		var gear:Dictionary={}
		for slot in ["helmet","vest","legs","backpack","rig"]:gear[slot]=ctx.state.get_equipped(slot)
		gear.weapon=ctx.state.get_active_weapon()
		return {"gear":gear,"name":str(ctx.get("appearance",{}).get("name",ctx.get("name","队员 %d"%peer_id))),"operator_id":str(_operator_state(ctx).get("id","medic"))}
	return _appearances.get(peer_id,ctx.get("appearance",{}))

func ingest_snapshot(players:Array,server_time:float):
	if not active() or host():return
	_remote_clock=maxf(_remote_clock,server_time)
	for row in players:
		if not row is Dictionary:continue
		var id:int=int(row.get("peer_id",row.get("id",0)))
		if id==0:continue
		if row.has("shot_reveal"):_reveal[id]=maxf(0,float(row.shot_reveal))
		if row.get("appearance") is Dictionary:set_appearance(id,row.appearance)
		if id==int(session.local_peer_id):
			var ack:int=int(row.get("ack_seq",-1))
			while not _pending_inputs.is_empty() and int(_pending_inputs[0].seq)<=ack:_pending_inputs.pop_front()
			var corrected:Vector2=vector(row.get("player_pos",game.player_pos))
			for command in _pending_inputs:corrected=game._move(corrected,command.motion,12)
			if corrected.distance_to(game.player_pos)>160:game.player_pos=corrected;_correction=Vector2.INF
			else:_correction=corrected
			continue
		var frames:Array=_remote_frames.get(id,[])
		if not frames.is_empty() and float(frames[-1].time)>=server_time:continue
		var frame:Dictionary=row.duplicate(true);frame.time=server_time
		frames.append(frame)
		while frames.size()>12:frames.pop_front()
		_remote_frames[id]=frames

func remote_entities(delta:float=0)->Array:
	var result:Array=[]
	if not active():return result
	_remote_clock+=maxf(0,delta)
	var identities:Dictionary={}
	for id in session.actors:identities[int(id)]=true
	for id in _remote_frames:identities[int(id)]=true
	for raw in identities:
		var id:int=int(raw)
		if id==int(session.local_peer_id):continue
		var ctx:Dictionary=_actor(id)
		if str(ctx.get("status","active")) in ["extracted","left"]:continue
		var pose:Dictionary=ctx.duplicate(false)
		if not host():
			var frames:Array=_remote_frames.get(id,[])
			if frames.is_empty():continue
			var a:Dictionary=frames[0];var b:Dictionary=frames[-1];var display_time:float=_remote_clock-INTERPOLATION
			for frame in frames:
				if float(frame.time)<=display_time:a=frame
				if float(frame.time)>=display_time:b=frame;break
			var factor:float=clampf((display_time-float(a.time))/maxf(.001,float(b.time)-float(a.time)),0,1)
			pose=b.duplicate(false)
			pose.player_pos=vector(a.get("player_pos",[])).lerp(vector(b.get("player_pos",[])),factor)
			pose.player_facing=vector(a.get("player_facing",[]),Vector2.RIGHT).slerp(vector(b.get("player_facing",[]),Vector2.RIGHT),factor).normalized()
		var appearance:Dictionary=_appearance(id)
		var state=ctx.get("state")
		if not host():state=null # Remote client states are inventory placeholders; vitals come from pose snapshots.
		result.append({"kind":"player","remote":true,"peer_id":id,"name":str(appearance.get("name",ctx.get("name","队员 %d"%id))),"pos":vector(pose.get("player_pos",[])),"facing":vector(pose.get("player_facing",[]),Vector2.RIGHT),"gear":appearance.get("gear",{}),"operator_id":appearance.get("operator_id","medic"),"moving":bool(pose.get("moving",false)),"sprinting":bool(pose.get("sprinting",false)),"attack_anim":float(pose.get("attack_anim",0)),"reload_timer":float(pose.get("reload_timer",0)),"hurt_timer":float(pose.get("hurt_timer",0)),"damage_feedback_timer":float(pose.get("damage_feedback_timer",0)),"health":float(state.health) if state is SurvivalState else float(pose.get("health",100)),"max_health":float(state.max_health()) if state is SurvivalState else float(pose.get("max_health",100)),"operator_state":pose.get("operator_state",_operator_state(ctx))})
	return result

func predict_local(input:Dictionary,delta:float):
	if not active() or host() or game.state.health<=0:return
	_reveal[int(session.local_peer_id)]=maxf(0,reveal_remaining(int(session.local_peer_id))-delta)
	var direction:Vector2=vector(input.get("move",[])).limit_length(1);var facing:Vector2=vector(input.get("aim",[]),game.player_facing)
	if facing.length_squared()>.001:game.player_facing=facing.normalized()
	game.moving=direction.length_squared()>.01;game.sprinting=bool(input.get("sprint",false)) and game.moving and game.state.stamina>4
	var motion:Vector2=direction*_movement_speed(bool(input.get("aiming",false)))*clampf(delta,0,.1)
	if _correction.is_finite():
		game.player_pos=game._move(game.player_pos,(_correction-game.player_pos)*minf(1,delta*12),12)
		_correction=game._move(_correction,motion,12)
		if _correction.distance_to(game.player_pos)<.25:_correction=Vector2.INF
	game.player_pos=game._move(game.player_pos,motion,12)
	var seq:int=int(input.get("seq",-1))
	if seq>=_last_prediction_seq:
		_pending_inputs.append({"seq":seq,"motion":motion});_last_prediction_seq=seq
		while _pending_inputs.size()>MAX_INPUT_HISTORY:_pending_inputs.pop_front()
	var wants_fire := bool(input.get("fire",false))
	var machinegun: bool = game._uses_machinegun_cadence()
	_predicted_cooldown=game._machinegun_fire_countdown(_predicted_cooldown,delta,wants_fire and machinegun)
	game.attack_anim=maxf(0,game.attack_anim-delta)
	game.hit_marker_timer=maxf(0,game.hit_marker_timer-delta);game.damage_feedback_timer=maxf(0,game.damage_feedback_timer-delta)
	if wants_fire and _predicted_cooldown<=0 and game.reload_timer<=0:
		var gun: Dictionary = game.state.get_active_weapon()
		var stats: Dictionary = game.player_weapon_stats()
		var limit := maxi(1,int(gun.get("ammo",0))) if machinegun else 1
		if stats.kind=="gun" and int(gun.get("ammo",0))<=0:
			_predicted_cooldown=0.0
			return
		for index in limit:
			_predicted_cooldown=float(stats.cooldown)+minf(0.0,_predicted_cooldown) if machinegun else float(stats.cooldown)
			_predict_shot(gun,stats)
			if _predicted_cooldown>0.0:break
	_predicted_cooldown=maxf(0.0,_predicted_cooldown)

func _predict_shot(gun: Dictionary,stats: Dictionary) -> void:
	game.attack_anim=.25
	if stats.kind=="gun":
		_reveal[int(session.local_peer_id)]=2.5
		var end:Vector2=game.player_pos+game.player_facing*float(stats.range)
		for step in range(1,maxi(2,ceili(float(stats.range)/8))):
			var point:Vector2=game.player_pos+game.player_facing*step*8
			if not game.world.is_walkable(point,3):end=point;break
		_draw_shot_feedback({"peer_id":int(session.local_peer_id),"pos":wire(game.player_pos),"facing":wire(game.player_facing),"weapon_id":gun.id,"ends":[wire(end)]},gun)
	else:game.audio.play_sfx(MeleeCombat.swing_sound(stats),-18)

func _draw_shot_feedback(event:Dictionary,gun:Dictionary):
	var pos:Vector2=vector(event.get("pos",[]));var direction:Vector2=vector(event.get("facing",[]),Vector2.RIGHT)
	var bow: bool = GameCatalog.items().get(gun.get("id",""),{}).get("gun_class","")=="bow"
	var visual := HeldArt.bow_tip_world(pos,direction.angle()) if bow else HeldArt.muzzle_world(pos+HeldArt.POSE_OFFSET,direction.angle(),gun)
	for endpoint in event.get("ends",[]):
		var end:Vector2=vector(endpoint);var start:Vector2=pos
		for step in range(1,maxi(2,ceili(pos.distance_to(visual)/4))+1):
			var p:Vector2=pos.lerp(visual,float(step)/maxi(2,ceili(pos.distance_to(visual)/4)))
			if not game.world.is_walkable(p,2) or p.distance_to(pos)>end.distance_to(pos):break
			start=p
		game.effects.append({"kind":"tracer","pos":pos,"visual_from":start,"end":end,"color":Color("ffdc9a"),"life":.12,"max":.12})
	var stats:Dictionary=GameCatalog.weapon_stats(gun)
	if pos.distance_to(game.player_pos)<1200:game.audio.play_sfx(game._gun_sound(gun,stats),game._gun_volume(stats,-14 if int(event.get("peer_id",0))==int(session.local_peer_id) else -20))

func receive_event(event:Dictionary):
	if not active() or host():return
	var id:int=int(event.get("peer_id",0));var local:bool=id==int(session.local_peer_id)
	match str(event.get("type","")):
		"shot":
			var serial:int=int(event.get("shot_seq",0))
			if serial<=int(_received_serial.get(id,0)):return
			_received_serial[id]=serial
			if local:return # Already predicted locally. Hit/health are still confirmed separately.
			var gun:Dictionary=_appearance(id).get("gear",{}).get("weapon",{"id":event.get("weapon_id","")})
			_draw_shot_feedback(event,gun)
			if _remote_frames.has(id) and not _remote_frames[id].is_empty():_remote_frames[id][-1].attack_anim=.25
		"hit_feedback":
			if local:game.hit_marker_timer=.2;game.hit_marker_critical=bool(event.get("critical",false));game.hit_marker_kill=bool(event.get("kill",false))
		"hurt":
			if local:
				game.damage_feedback_timer=.55;game.last_hit_direction=vector(event.get("direction",[]));game.shield_feedback=bool(event.get("shield_feedback",false))
		"notice":
			if local:game.hud.notify(str(event.get("message","")))
