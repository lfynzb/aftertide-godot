extends RefCounted
## Deep-raid support creatures and the armed light-shield guard.

const BLINDER:="mist_spitter"
const MEDIC:="bloom_mender"
const CORE:="hollow_core"
const MASTER:="string_keeper"
const BEAR:="puppet_bear"
const GUARD:="shield_guard"
const FIELD:="bloom_field"
const WELL:="collapse_well"
const TOXIN:="mist_venom"
const FIGURES:={BLINDER:0,MEDIC:1,CORE:2,MASTER:3,BEAR:4,GUARD:5}
const NAMES:={BLINDER:"雾毒投手",MEDIC:"愈铃花医",CORE:"塌星囊兽",MASTER:"牵丝傀儡师",BEAR:"缚线巨熊",GUARD:"光盾卫兵"}
const DEPTHS:={MEDIC:3,BLINDER:4,MASTER:5,CORE:7}
const HEALTH:={BLINDER:77.0,MEDIC:92.0,CORE:108.0,MASTER:96.0,GUARD:104.0}
const HINTS:={BLINDER:"投出雾毒弹，命中后致盲 3 秒。",MEDIC:"绽开治愈领域，持续恢复附近感染者的生命。",CORE:"死亡后留下引力井，2 秒后核心爆炸。",MASTER:"保持距离并召唤缚线巨熊。巨熊会举爪蓄力，随后向前扑击。击败傀儡师可令巨熊消散。",GUARD:"光盾吸收 80% 子弹伤害。"}
const ATLAS=preload("res://assets/world_lighthouse/depth_encounters.webp")
const FIELD_RADIUS:=152.0
const FIELD_DURATION:=4.5
const PULL_RADIUS:=201.0
const BLAST_RADIUS:=110.0
const PULL_SPEED:=113.0
const SUPPORT_HIT_DAMAGE := 6.0
const FIELD_HEAL_INTERVAL := .75
const INFECTED_HEAL_FRACTION := .20
const BOSS_HEAL_FRACTION := .015
const MASTER_RETREAT_DISTANCE := 218.0
const MASTER_HOLD_DISTANCE := 300.0
const MASTER_SUMMON_DISTANCE := 330.0
const BEAR_PURSUIT_RADIUS := 430.0
const BEAR_ATTACK_RANGE := 58.0
const BEAR_ATTACK_HALF_ANGLE := 1.10
const BEAR_WINDUP := .40
const BEAR_SWING_TIME := .29
const BEAR_DAMAGE := 32.0

static func promote(samples:Array,seed_value:int,tier:String,depth:int) -> void:
	if tier not in ["confidential","black","despair","no_return"]:return
	var guards:Array=[]
	var hosts:Array=[]
	for slot:Dictionary in samples:
		if slot.kind=="gunner":guards.append(slot)
		elif slot.kind in ["zombie","runner","crawler","spitter","volatile","screamer","herald","binder","bombardier"]:hosts.append(slot)
	var by_seed:=func(a,b):return hash("%s:%s:024"%[a.spawn_id,seed_value])<hash("%s:%s:024"%[b.spawn_id,seed_value])
	guards.sort_custom(by_seed)
	hosts.sort_custom(by_seed)
	var quota:int={"confidential":1,"black":2,"despair":2,"no_return":3}[tier]
	for i in mini(quota,guards.size()):guards[i].kind=GUARD
	if tier!="no_return":return
	for id:String in DEPTHS:
		if depth>=DEPTHS[id] and not hosts.is_empty():hosts.pop_back().kind=id

static func step(game,z:Dictionary,dt:float,visible:bool,decoy:bool,target:Vector2,speed:float,power:float,attack_pace:float=1.0) -> void:
	var dir:Vector2=z.pos.direction_to(target)
	var gap:float=z.pos.distance_to(target)
	if z.get("stun",0.0)>0:return
	if z.windup>0:
		z.windup=maxf(0.0,z.windup-dt*attack_pace)
		if z.windup>0:
			if z.kind==MASTER and visible and gap<MASTER_RETREAT_DISTANCE:
				var retreat:=standoff_destination(game,z,target,MASTER_RETREAT_DISTANCE,MASTER_HOLD_DISTANCE)
				_move_support(game,z,retreat,dt,speed)
			return
		match str(z.kind):
			BLINDER:
				var heading:Vector2=z.shot_dir
				game.projectiles.append({"kind":TOXIN,"pos":z.pos+heading*15,"velocity":heading*282,"life":1.45,"radius":7.0,"damage":SUPPORT_HIT_DAMAGE*power,"source_id":z.id,"color":Color("79bca0")})
				z.cooldown=5.0
			MEDIC:
				game.projectiles.append({"kind":FIELD,"pos":z.pos,"life":FIELD_DURATION,"max":FIELD_DURATION,"pulse":.5,"source_id":z.id,"radius":FIELD_RADIUS})
				z.cooldown=10.0
			MASTER:
				_summon(game,z)
				z.cooldown=3.4
		return
	if z.alert<=0:return
	if z.kind==MEDIC and z.cooldown<=0:
		# This chapter guarantees a visible treatment to interrupt in every wave,
		# including when the player kills the medic's escorts in one hit.
		if z.get("forge_wave",false) and game.raid_forge.get("zone","")=="lab" and int(game.raid_forge.get("chapter",0))==8:
			z.windup=.70
			return
		for ally:Dictionary in game.zombies:
			if ally.health<=0 or ally.health>=ally.max_health or not _can_heal(game,z.pos,ally):continue
			z.windup=.70
			return
	if visible and z.cooldown<=0:
		if z.kind==BLINDER and gap<370:
			z.windup=.74;z.shot_dir=dir if not dir.is_zero_approx() else Vector2.RIGHT
			return
		if z.kind==MASTER and not z.get("bear_called",false) and gap<MASTER_SUMMON_DISTANCE:
			z.windup=.95
			return
		if gap<35 and z.kind!=MASTER:
			game._hurt_target(decoy,(9.0 if z.kind==CORE else SUPPORT_HIT_DAMAGE)*power,"vest",z.pos)
			z.cooldown=1.9
			return
	var path_target:Vector2=target if visible else z.heard_pos if z.get("heard_left",0)>0 and z.get("heard_pos") is Vector2 else z.get("last_seen_pos",z.pos)
	if z.kind==MASTER:path_target=standoff_destination(game,z,path_target,MASTER_RETREAT_DISTANCE,MASTER_HOLD_DISTANCE)
	elif visible and gap<132 and z.kind==BLINDER:path_target=z.pos-dir*60
	_move_support(game,z,path_target,dt,speed)

static func standoff_destination(game,enemy:Dictionary,target:Vector2,retreat_at:float,hold_until:float) -> Vector2:
	var origin: Vector2 = enemy.pos
	var distance := origin.distance_to(target)
	if distance>hold_until:return target
	if distance>=retreat_at:return origin
	var away := target.direction_to(origin)
	if away.is_zero_approx():away=Vector2(enemy.get("facing",Vector2.UP))
	var anchor: Vector2 = enemy.get("spawn_anchor",origin)
	var bounded: bool = game._bounded_raid_pursuit()
	var leash := RaidCatalog.enemy_pursuit_range(str(enemy.kind))-8.0
	var radius: float = game.raid_footpaths.radius(str(enemy.kind))
	for angle: float in [0.0,-.55,.55,-1.18,1.18,-1.57,1.57]:
		var candidate := origin+away.rotated(angle)*54.0
		if bounded and candidate.distance_to(anchor)>leash:continue
		if game.raid_footpaths.corridor(game.world,origin,candidate,radius):return candidate
	return origin

static func _move_support(game,z:Dictionary,path_target:Vector2,dt:float,speed:float) -> void:
	var heading:Vector2=game._enemy_move_toward(z,path_target,dt)
	if not heading.is_zero_approx():
		z.facing=heading
		z.pos=game._move(z.pos,heading*speed*dt,game.raid_footpaths.radius(z.kind))

static func _summon(game,master:Dictionary) -> void:
	if master.get("bear_called",false):return
	var body:Dictionary=master.duplicate(true)
	for key in ["elemental_burn_ticks","elemental_freeze","footpath","footpath_goal","footpath_index","footpath_direct","ghost_swing"]:body.erase(key)
	body.id=str(master.id)+":bear";body.kind=BEAR;body.master_id=master.id
	body.pos=game._safe_actor_point(master.pos-master.get("facing",Vector2.DOWN)*28,18)
	body.home=body.pos;body.repath=0.0;body.windup=0.0;body.stun=0.0;body.cooldown=.7
	body.bear_swing=0.0
	body.health=1.0;body.max_health=1.0;body.shield=0.0;body.shield_max=0.0;body.loadout=[]
	master.bear_called=true
	game.zombies.append(body)

static func step_bear(game,bear:Dictionary,dt:float,attack_pace:float=1.0) -> void:
	var master:Dictionary={}
	for actor:Dictionary in game.zombies:
		if actor.id==bear.get("master_id","") and actor.health>0 and actor.kind==MASTER:
			master=actor;break
	if master.is_empty():bear.health=0.0;bear.loot_dropped=true;return
	if bear.pos.distance_squared_to(game.player_pos)>800*800 and bear.pos.distance_squared_to(master.pos)<70*70:return
	var decoy:bool=game._enemy_targets_decoy(bear)
	var target:Vector2=game.operators.decoy_pos if decoy else game.player_pos
	var within_leash:bool=target.distance_squared_to(master.get("spawn_anchor",master.pos))<=BEAR_PURSUIT_RADIUS*BEAR_PURSUIT_RADIUS
	var can_see:bool=within_leash and (decoy or (not game.player_is_concealed() and not game.smoke_blocks_sight(bear.pos,target))) and game._line_clear(bear.pos,target)
	var attack_delta:=dt*attack_pace
	bear.cooldown=maxf(0.0,float(bear.cooldown)-attack_delta)
	bear.bear_swing=maxf(0.0,float(bear.get("bear_swing",0.0))-attack_delta)
	if bear.windup>0.0:
		bear.windup=maxf(0.0,float(bear.windup)-attack_delta)
		if bear.windup<=0.0:
			var heading:Vector2=bear.get("shot_dir",bear.facing)
			var offset:Vector2=target-bear.pos
			bear.pos=game._move(bear.pos,heading*10.0,18.0)
			bear.bear_swing=BEAR_SWING_TIME
			bear.cooldown=1.25
			if can_see and offset.length_squared()<=BEAR_ATTACK_RANGE*BEAR_ATTACK_RANGE and offset.dot(heading)>=cos(BEAR_ATTACK_HALF_ANGLE)*offset.length() and game._line_clear(bear.pos,target):
				var power:float=game._enemy_combat_profile(master).damage_mult
				game._hurt_target(decoy,BEAR_DAMAGE*power,"vest",bear.pos)
		return
	if bear.bear_swing>0.0:return
	if can_see and bear.pos.distance_squared_to(target)<=BEAR_ATTACK_RANGE*BEAR_ATTACK_RANGE:
		if bear.cooldown<=0.0:
			var heading:Vector2=bear.pos.direction_to(target)
			if not heading.is_zero_approx():bear.facing=heading
			bear.shot_dir=bear.facing
			bear.windup=BEAR_WINDUP
		return
	if not can_see:target=master.get("last_seen_pos",master.pos) if within_leash and master.get("search_time",0)>0 else master.pos
	var dir:Vector2=game._enemy_move_toward(bear,target,dt)
	if not dir.is_zero_approx():
		bear.facing=dir;bear.pos=game._move(bear.pos,dir*176.0*dt*attack_pace,18)

static func on_death(game,z:Dictionary) -> void:
	if z.kind==MASTER:
		for actor:Dictionary in game.zombies:
			if actor.kind==BEAR and actor.get("master_id","")==z.id:
				actor.health=0.0;actor.loot_dropped=true
				game._effect("ghost_disperse",actor.pos,Color("d7af77"),.46)
	elif z.kind==CORE:
		game.projectiles.append({"kind":WELL,"pos":z.pos,"life":2.0,"max":2.0,"radius":PULL_RADIUS,"source_id":z.id,
			"damage":24.0*float(game._enemy_combat_profile(z).damage_mult)})

static func _can_heal(game,origin:Vector2,ally:Dictionary) -> bool:
	return ally.kind!=BEAR and not ally.get("loot_dropped",false) and not RaidCatalog.is_human(ally.kind) and not ally.get("leashing",false) and ally.get("boss_rebirth",0.0)<=0 and origin.distance_squared_to(ally.pos)<=FIELD_RADIUS*FIELD_RADIUS and game._line_clear(origin,ally.pos)

static func update_field(game,field:Dictionary,dt:float) -> void:
	if field.kind==FIELD:
		dt=maxf(0.0,dt+minf(0.0,float(field.life)))
		field.pulse=float(field.get("pulse",.5))-dt
		while field.pulse<=0:
			field.pulse+=FIELD_HEAL_INTERVAL
			for ally:Dictionary in game.zombies:
				if ally.health<=0 or ally.health>=ally.max_health or not _can_heal(game,field.pos,ally):continue
				var heal:=float(ally.max_health)*(BOSS_HEAL_FRACTION if ally.kind=="boss" else INFECTED_HEAL_FRACTION)
				ally.health=minf(float(ally.max_health),float(ally.health)+heal)
		return
	var sight:bool=game._line_clear(field.pos,game.player_pos)
	var distance:float=field.pos.distance_to(game.player_pos)
	if sight and distance<PULL_RADIUS and not game.operators.blink_protected():
		var before:float=float(field.life)+dt
		if not field.has("release_at"):
			field.release_at=before-game.raid_status.reduced_duration(before,game.state.control_resistance(),.18,game._isolation_seconds())
		var window:=clampf(before-float(field.release_at),0.0,dt)
		if window>0 and distance>1:
			var velocity:float=PULL_SPEED*(1.0+.15*(1.0-distance/PULL_RADIUS))
			var travel:=minf(distance,velocity*window)
			# A continuous pull is one displacement: spend resistance once per field.
			if not field.has("bracing"):field.bracing=30.0-game.enemy_displacement(30.0)
			var braced:=minf(travel,float(field.bracing))
			field.bracing-=braced
			game.player_pos=game._move(game.player_pos,game.player_pos.direction_to(field.pos)*(travel-braced),12)
	if field.life<=0:
		if game.player_pos.distance_to(field.pos)<=BLAST_RADIUS+12 and sight:game._hurt_by_enemy(float(field.damage),-1,"vest",0,field.pos)
		game._hurt_decoy_area(field.pos,BLAST_RADIUS,float(field.damage))
		game._effect("boss_slam",field.pos,Color("c5a2e4"),.38)

static func save_fields(shots:Array) -> Array:
	var saved:Array=[]
	for shot:Dictionary in shots:
		if shot.kind not in [FIELD,WELL] or shot.life<=0:continue
		var row:=shot.duplicate(true)
		row.pos=[shot.pos.x,shot.pos.y]
		saved.append(row)
	return saved

static func restore_fields(saved:Variant) -> Array:
	var active:Array=[]
	if not saved is Array:return active
	for entry in saved:
		if not entry is Dictionary or entry.get("kind","") not in [FIELD,WELL] or not entry.get("pos") is Array or entry.pos.size()!=2:continue
		var row:Dictionary=entry.duplicate(true)
		row.max=4.0 if row.kind==FIELD else 2.0;row.life=clampf(float(row.get("life",0)),0,row.max)
		if row.life<=0:continue
		row.pos=Vector2(float(row.pos[0]),float(row.pos[1]))
		active.append(row)
	return active

static func save_actor(actor:Dictionary,row:Dictionary) -> void:
	for key in ["bear_called","master_id","windup","cooldown","bear_swing"]:
		if actor.has(key):row[key]=actor[key]
	var aim:Vector2=actor.get("shot_dir",Vector2.ZERO)
	if not aim.is_zero_approx():row.encounter_aim=[aim.x,aim.y]

static func restore_actor(actor:Dictionary,row:Dictionary) -> void:
	for key in ["bear_called","master_id","windup","cooldown","bear_swing"]:
		if row.has(key):actor[key]=row[key]
	var aim=row.get("encounter_aim")
	if aim is Array and aim.size()==2:
		actor.shot_dir=Vector2(float(aim[0]),float(aim[1])).normalized()
		if actor.kind==BEAR:actor.facing=actor.shot_dir

static func reconcile_bears(roster:Array) -> Array:
	var masters:={}
	for actor:Dictionary in roster:
		if actor.kind==MASTER and actor.health>0:
			masters[actor.id]=actor
			actor.bear_called=false
	var reconciled:Array=[]
	for actor:Dictionary in roster:
		if actor.kind==BEAR:
			var owner:Dictionary=masters.get(actor.get("master_id",""),{})
			if owner.is_empty() or actor.health<=0 or owner.bear_called:continue
			owner.bear_called=true
		reconciled.append(actor)
	return reconciled
