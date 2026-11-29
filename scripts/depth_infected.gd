extends RefCounted
## Earlier depth variants remain eligible as additional variants join the roster.

const MAGIC := "depth_dirge"
const MAGIC_DEPTH := 4
const MAGIC_RADIUS := 350.0
const MAGIC_PACE := 1.35
const MAGIC_RETREAT_DISTANCE := 205.0
const MAGIC_HOLD_DISTANCE := 275.0
const NAMES := {"depth_flame":"熔息者","depth_frost":"封霜者","depth_wolf":"裂牙狼人",
	"depth_pumpkin":"南瓜卫士","depth_blink":"裂隙行者","depth_yeti":"滚雪巨兽",
	"depth_bomber":"火药疯徒","depth_vampire":"血契者","depth_binder":"锁链执事","depth_mirror":"镜噬者",
	MAGIC:"魔音"}

# reach, warning seconds, cooldown, base health, movement, hit power
const ATTRIBUTES := {
	"depth_flame":[280.0,.65,2.9,104.0,51.0,17.0],
	"depth_frost":[360.0,.72,3.2,95.0,50.0,12.0],
	"depth_wolf":[95.0,.43,1.6,55.0,138.0,23.0],
	"depth_pumpkin":[115.0,.80,2.7,162.0,45.0,20.0],
	"depth_blink":[365.0,.73,3.05,92.0,75.0,19.0],
	"depth_yeti":[450.0,.75,3.5,175.0,39.0,21.0],
	"depth_bomber":[320.0,.62,3.15,105.0,62.0,25.0],
	"depth_vampire":[285.0,.62,2.8,126.0,81.0,19.0],
	"depth_binder":[385.0,.78,3.2,126.0,53.0,15.0],
	"depth_mirror":[400.0,.77,3.4,142.0,57.0,17.0],
	MAGIC:[MAGIC_RADIUS,0.0,0.0,105.0,67.0,0.0],
}
const Encounters = preload("res://scripts/depth_encounters.gd")
const Special = preload("res://scripts/raid_special_infected.gd")
const Night = preload("res://scripts/night_raid.gd")
const Ghost = preload("res://scripts/raid_ghost.gd")
const FIRST_RANK_CANDIDATES := ["zombie","runner","spitter","crawler","volatile","flamer","stalker"]
const WOLF_CAPACITY_HIT := 0.30
const SNOW_MIN_RADIUS := 8.0
const SNOW_MAX_RADIUS := 38.0
const SNOW_TRACK_RADS := 1.42

static func promote(samples: Array, seed_value: int, depth: int) -> void:
	if depth<1:return
	var candidates := samples.filter(func(entry): return entry.get("kind") in FIRST_RANK_CANDIDATES)
	candidates.sort_custom(func(a,b):return hash(str(a.spawn_id)+":"+str(seed_value))<hash(str(b.spawn_id)+":"+str(seed_value)))
	var count := mini(candidates.size(),maxi(depth,roundi(samples.size()*.12)))
	_assign_variants(candidates,count,_eligible_variants(depth,false),seed_value+depth*17027)

static func _eligible_variants(depth:int,include_support:bool)->Array:
	var variants := ATTRIBUTES.keys()
	if depth<RaidCatalog.MAX_NO_RETURN_DEPTH:
		variants=variants.slice(0,depth)
		if depth>=MAGIC_DEPTH:variants.append(MAGIC)
	if include_support:
		for id: String in Encounters.DEPTHS:
			if depth>=int(Encounters.DEPTHS[id]) or depth>=RaidCatalog.MAX_NO_RETURN_DEPTH:variants.append(id)
	return variants

static func _assign_variants(candidates:Array,count:int,variants:Array,seed_value:int)->void:
	if variants.is_empty() or count<=0:return
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	# Draw without replacement in each cycle so lower-frequency variants remain discoverable.
	var deck: Array = []
	for index:int in count:
		if deck.is_empty():deck=variants.duplicate()
		var draw:=rng.randi_range(0,deck.size()-1)
		candidates[index].kind=deck.pop_at(draw)

static func expand_raid_variants(samples:Array,seed_value:int,depth:int,rank_one_share:float)->void:
	if depth<=1:return
	var candidates: Array = []
	var occupied:=0
	for entry: Dictionary in samples:
		var kind:=str(entry.get("kind",""))
		if RaidCatalog.is_human(kind) or kind in ["boss",Encounters.BEAR]:continue
		if ATTRIBUTES.has(kind) or Encounters.DEPTHS.has(kind):occupied+=1
		else:candidates.append(entry)
	var total:=occupied+candidates.size()
	var fraction:=float(clampi(depth,1,RaidCatalog.MAX_NO_RETURN_DEPTH)-1)/(RaidCatalog.MAX_NO_RETURN_DEPTH-1)
	var goal:=roundi(total*lerpf(clampf(rank_one_share,0.0,1.0),1.0,fraction))
	candidates.sort_custom(func(a,b):return hash("%s:%d:deep"%[a.spawn_id,seed_value])<hash("%s:%d:deep"%[b.spawn_id,seed_value]))
	_assign_variants(candidates,clampi(goal-occupied,0,candidates.size()),_eligible_variants(depth,true),seed_value+depth*210027)

static func rank_one_share(samples:Array,seed_value:int,night:bool=false)->float:
	var reference:=samples.duplicate(true)
	Special.promote_for_depth(reference,seed_value,1)
	if night:
		for entry:Dictionary in reference:Night.promote(entry,seed_value,1)
	promote(reference,seed_value,1)
	Ghost.promote(reference,seed_value,night,1)
	Encounters.promote(reference,seed_value,"no_return",1)
	thin_basic_patrols(reference,seed_value,1)
	var total:=0
	var converted:=0
	for entry:Dictionary in reference:
		if RaidCatalog.is_human(str(entry.kind)):continue
		total+=1
		if ATTRIBUTES.has(str(entry.kind)):converted+=1
	return float(converted)/maxi(1,total)

static func melee_multiplier(kind: String) -> float:
	if kind=="depth_pumpkin":return 0.0
	if NAMES.has(kind) or Encounters.DEPTHS.has(kind):return .50
	return .70 if kind.begins_with("night_") else 1.0

static func knockback_resistance(depth: int) -> float:
	return 4.0*clampi(depth-5,0,5)

static func magic_aura_recipients(enemies: Array) -> Dictionary:
	var boosted := {}
	for caster: Dictionary in enemies:
		if caster.kind!=MAGIC or caster.health<=0.0 or caster.get("pursuit_return",false):continue
		var origin: Vector2 = caster.pos
		for ally: Dictionary in enemies:
			if origin.distance_squared_to(ally.pos)>MAGIC_RADIUS*MAGIC_RADIUS:continue
			if ally.health<=0.0 or ally.kind in [MAGIC,"boss"] or RaidCatalog.is_human(str(ally.kind)):continue
			boosted[ally.id]=true
	return boosted

static func thin_basic_patrols(samples:Array,world_seed:int,depth:int) -> void:
	var rank:=clampi(depth,0,10)
	var basics:Array=[]
	var lower:Array=[]
	for entry:Dictionary in samples:
		match str(entry.kind):
			"zombie","runner","crawler":basics.append(entry.spawn_id)
			"spitter","screamer","volatile":lower.append(entry.spawn_id)
	var removed:Dictionary={}
	for ids:Array in [basics,lower]:
		ids.sort_custom(func(a,b):return hash("%s:%d:patrol"%[a,world_seed])<hash("%s:%d:patrol"%[b,world_seed]))
		var share:=.55+.015*rank if is_same(ids,basics) else .30+.015*rank
		for i in roundi(ids.size()*share):removed[ids[i]]=true
	for i in range(samples.size()-1,-1,-1):
		if removed.has(samples[i].spawn_id):samples.remove_at(i)

static func cooldown(kind: String) -> float:
	return float(ATTRIBUTES[kind][2])

static func cast(game, enemy: Dictionary, power: float, live_target: Vector2 = Vector2.INF) -> void:
	var kind: String = enemy.kind
	var origin: Vector2 = enemy.pos
	var aim: Vector2 = enemy.shot_dir
	var target: Vector2 = enemy.aim_point
	var raw := float(ATTRIBUTES[kind][5])*power
	match kind:
		"depth_flame":
			# Each ember follows the warning cone and can be stopped by solid cover.
			for turn: float in [-.34,-.17,0.0,.17,.34]:
				game.projectiles.append(_bolt(enemy,aim.rotated(turn),350.0,.80,8.0,raw,Color("ffa369"),"depth_ember"))
		"depth_frost":
			for turn: float in [-.18,0.0,.18]:
				game.projectiles.append(_bolt(enemy,aim.rotated(turn),382.0,1.0,6.0,raw,Color("adcfff"),"depth_ice"))
		"depth_wolf":
			enemy.rush_left=.31
			enemy.rush_dir=aim
			enemy.rush_hit=false
			enemy.rush_decoy_hit=false
			enemy.coop_rush_hits={}
			enemy.depth_rush_damage=raw
		"depth_blink":
			if game.world.is_walkable(target,15):enemy.pos=target
			game.projectiles.append(_blast(enemy,enemy.pos,44.0,.36,raw,"depth_blink",Color("dfacff")))
		"depth_yeti":
			var shot:=_bolt(enemy,aim,214.0,2.20,SNOW_MIN_RADIUS,raw,Color("c8e7f2"),"depth_snowball")
			shot.target_peer_id=int(enemy.get("target_peer_id",0))
			game.projectiles.append(shot)
		"depth_bomber":
			var footfall:=live_target if live_target.is_finite() else target
			var sides: Array[float] = [0.0,-65.0,65.0]
			for index:int in sides.size():
				var landing:=footfall+aim.orthogonal()*sides[index]
				if game.world.is_walkable(landing,4.0):
					game.projectiles.append(_blast(enemy,landing,44.0,.84+index*.14,raw,"depth_bomb",Color("f0aa6d")))
		"depth_vampire":
			var destination:=live_target if live_target.is_finite() else target
			var direction:=origin.direction_to(destination)
			if not direction.is_zero_approx() and origin.distance_to(destination)>64.0:
				for offset:float in [0.0,.52,-.52]:
					var landing:=destination-direction.rotated(offset)*53.0
					if not game.world.is_walkable(landing,15.0):continue
					if game.has_method("_line_clear") and not game._line_clear(origin,landing):continue
					if game.has_method("_effect"):game._effect("depth_blink",origin,Color("e96f8e"),.24)
					enemy.pos=landing
					enemy.facing=landing.direction_to(destination)
					if game.has_method("_effect"):game._effect("depth_blink",landing,Color("e96f8e"),.30)
					break
			aim=Vector2(enemy.pos).direction_to(destination) if not Vector2(enemy.pos).is_equal_approx(destination) else aim
			var bite := _bolt(enemy,aim,290.0,.69,10.0,raw,Color("e96f8e"),"depth_blood")
			bite.bypass_shield=true
			game.projectiles.append(bite)
		"depth_binder":
			game.projectiles.append(_blast(enemy,target,51.0,.83,raw,"depth_bind",Color("bfbd92")))
		"depth_mirror":
			enemy.mirror_guard=1.45
			for angle: float in [-.34,.34]:
				game.projectiles.append(_bolt(enemy,aim.rotated(angle),410.0,1.02,8.0,raw,Color("b2f4dc"),"depth_shard"))
		"depth_pumpkin":
			game.projectiles.append(_blast(enemy,origin,77.0,.53,raw,"depth_pumpkin",Color("ffaa57")))

static func _bolt(enemy: Dictionary, direction: Vector2, speed: float, life: float, radius: float, damage: float, tint: Color, kind: String) -> Dictionary:
	return {"kind":kind,"pos":enemy.pos+direction*19,"velocity":direction*speed,"life":life,"max":life,
		"radius":radius,"damage":damage,"color":tint,"source_id":enemy.id}

static func _blast(enemy: Dictionary, point: Vector2, radius: float, time: float, damage: float, style: String, tint: Color) -> Dictionary:
	return {"kind":"boss_blast","style":style,"pos":point,"velocity":Vector2.ZERO,
		"life":time,"max":time,"radius":radius,"damage":damage,"color":tint,"source_id":enemy.get("id",enemy.get("source_id",""))}

static func snow_break(shot: Dictionary) -> Dictionary:
	var burst:=_blast(shot,shot.pos,float(shot.radius)+25.0,.30,float(shot.damage),"depth_snowburst",shot.color)
	burst.direct_hit=shot.get("direct_hit",false)
	burst.direct_peer_id=shot.get("direct_peer_id",0)
	return burst

static func track_snowball(shot:Dictionary,target:Vector2,delta:float)->void:
	var growth:=clampf(1.0-float(shot.life)/maxf(.01,float(shot.max)),0.0,1.0)
	shot.radius=lerpf(SNOW_MIN_RADIUS,SNOW_MAX_RADIUS,growth)
	var heading:Vector2=shot.velocity
	if target.is_finite() and Vector2(shot.pos).distance_squared_to(target)>1.0:
		var angle:=heading.angle()
		var desired:=Vector2(shot.pos).angle_to_point(target)
		heading=Vector2.from_angle(rotate_toward(angle,desired,delta*SNOW_TRACK_RADS))
	shot.velocity=heading.normalized()*lerpf(214.0,264.0,growth)
