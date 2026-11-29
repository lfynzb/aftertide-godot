extends RefCounted

const WorkshopGear := preload("res://scripts/raid_workshop_gear.gd")
const ForgePatterns := preload("res://scripts/forge_melee_patterns.gd")
const ATTACK_TIME := .25
const SWEEP_START := .18
const SWEEP_END := .78
const SOUL_COUNT := 3
const SOUL_STAGGER := .045
const SPECIAL := {
	"tide_surge":{"damage":.38,"reach":1.57,"limit":230.0,"speed":670.0,"color":Color("68d9cb"),"width":Vector3(.53,42.0,90.0),"curve":26.0},
	"frost_shards":{"damage":.34,"reach":1.37,"limit":245.0,"speed":995.0,"color":Color("9fe5ff"),"width":Vector3(.20,22.0,40.0),"curve":10.0},
	"ember_cross":{"damage":.28,"reach":1.53,"limit":218.0,"speed":890.0,"color":Color("ff8255"),"width":Vector3(.40,31.0,76.0),"curve":14.0},
	"angel_wave":{"damage":.45,"reach":1.70,"limit":250.0,"speed":820.0,"color":Color("f7d892"),"width":Vector3(.50,46.0,96.0),"curve":18.0},
	"reaper_soul":{"damage":.35,"reach":1.55,"limit":235.0,"speed":1450.0,"color":Color("f56a6a")},
}

static func swing_sound(stats: Dictionary) -> String:
	var signature: String=stats.get("melee_signature","")
	return "plasma_swing" if signature=="lightsaber" or signature.begins_with("forge_") else "swing"

static func attack_duration(stats: Dictionary) -> float:
	if stats.get("melee_signature","")=="lightsaber" or str(stats.get("melee_signature","")).begins_with("forge_"):
		return clampf(float(stats.get("cooldown",ATTACK_TIME)),0.02,ATTACK_TIME)
	return ATTACK_TIME

static func pose_angle(stats: Dictionary,aim: float,time_left: float) -> float:
	if time_left<=0.0 or stats.get("melee_style","slash")=="thrust":return aim
	var progress := 1.0-clampf(time_left/ATTACK_TIME,0.0,1.0)
	match str(stats.get("melee_signature","")):
		"forge_thunder":
			var lift := smoothstep(0.0,.20,progress)*(1.0-smoothstep(.20,.30,progress))
			return aim-1.65*lift
		"forge_gale":
			return aim+sin((progress-.25)*TAU*1.5)*sin(progress*PI)*.94
		"forge_fire":
			return aim-1.25*smoothstep(0.0,.10,progress)*(1.0-smoothstep(.10,.25,progress))
		"forge_dark":return aim
	var half_arc := acos(clampf(float(stats.get("melee_arc_cos",.30)),-1.0,1.0))
	var windup := smoothstep(0.0,SWEEP_START,progress)
	var recovery := 1.0-smoothstep(SWEEP_END,1.0,progress)
	return aim + lerpf(-half_arc,half_arc,sweep_progress(progress))*windup*recovery

static func sweep_progress(elapsed: float) -> float:
	return smoothstep(SWEEP_START,SWEEP_END,elapsed)

static func pose_extension(stats: Dictionary,time_left: float) -> float:
	if time_left<=0.0 or stats.get("melee_style","slash")!="thrust":return 0.0
	var progress := 1.0-clampf(time_left/ATTACK_TIME,0.0,1.0)
	var extension := clampf(float(stats.get("range",100))*.23,15.0,36.0)
	return sin(PI*pow(progress,.72))*extension

static func perform(game,weapon: Dictionary,stats: Dictionary,damage: float,critical: bool,element: String = "",stage: int = 0) -> void:
	var origin: Vector2 = game.player_pos
	var direction: Vector2 = game.player_facing.normalized()
	if direction.is_zero_approx():direction=Vector2.RIGHT
	var reach: float = float(stats.get("range",48.0))
	var thrust: bool = stats.get("melee_style","slash")=="thrust"
	var half_width := float(stats.get("melee_thrust_width",18.0))
	var arc_cos := clampf(float(stats.get("melee_arc_cos",.30)),-1.0,1.0)
	var duration := attack_duration(stats)
	var signature: String=stats.get("melee_signature","")
	if signature=="forge_frost":duration = maxf(.21,duration)
	var attack := {
		"kind":"melee_thrust" if thrust else "melee_slash","pos":origin,
		"end":origin+direction*reach,"direction":direction,
		"reach":reach,"half_width":half_width,"arc":acos(arc_cos),
		"life":duration,"max":duration,"color":stats.get("melee_tint",Color("eee0bb")),
		"signature":signature,
	}
	var special := str(stats.get("melee_special",""))
	if SPECIAL.has(special):attack.color=SPECIAL[special].color
	game.effects.append(attack)
	if ForgePatterns.DESCRIPTIONS.has(signature):
		if signature=="forge_thunder" and not game._line_clear(origin,ForgePatterns.hammer_center(attack)):
			var travel := _clear_travel(game,origin,direction,origin.distance_to(ForgePatterns.hammer_center(attack)))
			attack.impact=origin+direction*travel
		attack.tracks=ForgePatterns.segments(attack)
		attack.forge_powered=float(stats.get("forge_set_ratio",0.0))>0.0
		attack.victims=[]
		attack.target_limit=clampi(int(stats.get("melee_targets",3)),1,12)
		attack.damage=damage
		attack.critical=critical
		attack.critical_multiplier=maxf(1.0,float(stats.get("crit_damage",1.0))) if critical else 1.0
		attack.element=element
		attack.element_stage=stage
		attack.element_flat=float(stats.get("forge_element_flat",0.0))
		attack.resonance_counts=game.state.elemental_affix_counts() if stage>0 or attack.forge_powered else {}
		attack.set_ratio=float(stats.get("forge_set_ratio",0.0))
		attack.set_element=str(stats.get("forge_set_element",""))
		attack.weapon_id=weapon.id
		attack.source_peer=int(game.coop.bound_peer_id) if game._coop_combat_active() else 0
		return
	var targets: Array[Dictionary] = []
	var hinges := {}
	for enemy: Dictionary in game.zombies:
		if not _valid_target(enemy):continue
		var offset: Vector2 = enemy.pos-origin
		if WorkshopGear.exposed(enemy) and game.has_method("_bounded_raid_pursuit") and game._bounded_raid_pursuit():
			var hinge := WorkshopGear.wing_position(enemy)
			if _contains(hinge-origin,direction,reach,thrust,half_width,arc_cos) and game._line_clear(origin,hinge) and origin.distance_to(enemy.home)<=game._boss_leash_range(enemy):
				hinges[enemy.id]=true
		if _contains(offset,direction,reach,thrust,half_width,arc_cos) and game._line_clear(origin,enemy.pos) or hinges.has(enemy.get("id","")):
			targets.append(enemy)
	targets.sort_custom(func(left: Dictionary,right: Dictionary):
		return origin.distance_squared_to(left.pos)<origin.distance_squared_to(right.pos))
	var armed_melee: bool = GameCatalog.items().get(weapon.get("id",""),{}).get("kind","")=="melee"
	var armor_bypass := GameCatalog.MELEE_ARMOR_BYPASS if armed_melee else 0.0
	var limit := clampi(int(stats.get("melee_targets",3)),1,12)
	var critical_multiplier := maxf(1.0,float(stats.get("crit_damage",1.0))) if critical else 1.0
	for index in range(mini(targets.size(),limit)):
		var enemy := targets[index]
		if hinges.has(enemy.get("id","")) and WorkshopGear.breach(enemy):
			game._effect("text",WorkshopGear.wing_position(enemy),Color("ffe49e"),.7,"翼甲击破")
		if float(stats.get("forge_element_flat",0.0))>0.0 or float(stats.get("forge_set_ratio",0.0))>0.0:
			game._apply_weapon_hit(enemy,damage,-1,"vest",0.0,critical,armor_bypass,armed_melee,element,stage,false,false,critical_multiplier,float(stats.get("forge_element_flat",0.0)),float(stats.get("forge_set_ratio",0.0)),str(stats.get("forge_set_element","")))
		else:
			game._apply_weapon_hit(targets[index],damage,-1,"vest",0.0,critical,armor_bypass,armed_melee,element,stage,false,false,critical_multiplier)
	if SPECIAL.has(special):
		_spawn_special(game,special,origin,direction,reach,damage/critical_multiplier,limit,element,stage)

static func _contains(offset: Vector2,direction: Vector2,reach: float,thrust: bool,half_width: float,arc_cos: float) -> bool:
	if offset.length_squared()>reach*reach:return false
	if thrust:
		return offset.dot(direction)>=0.0 and absf(offset.cross(direction))<=half_width
	return offset.is_zero_approx() or direction.dot(offset.normalized())>=arc_cos

static func _step_forge(game,attack: Dictionary,delta: float,contacts: Array[Dictionary]) -> void:
	if attack.victims.size()>=int(attack.target_limit):return
	var previous := clampf(1.0-float(attack.life)/float(attack.max),0.0,1.0)
	var current := minf(1.0,previous+delta/float(attack.max))
	var origin: Vector2=attack.pos
	var hammer: bool=attack.signature=="forge_thunder"
	var center := ForgePatterns.hammer_center(attack)
	var inner := 0.0
	var outer := 0.0
	var edges := PackedVector2Array()
	if hammer:
		inner=ForgePatterns.hammer_radius(attack)*ForgePatterns.sweep_fraction(attack,0,previous)
		outer=ForgePatterns.hammer_radius(attack)*ForgePatterns.sweep_fraction(attack,0,current)
		if outer<=inner or not game._line_clear(origin,center):return
	else:
		edges=ForgePatterns.swept_edges(attack,previous,current)
		if edges.is_empty():return
	var margin := ForgePatterns.width(attack)
	for enemy: Dictionary in game.zombies:
		if attack.victims.size()>=int(attack.target_limit):break
		if not _valid_target(enemy) or attack.victims.has(enemy.id):continue
		var wing := false
		if WorkshopGear.exposed(enemy) and game._bounded_raid_pursuit() and origin.distance_to(enemy.home)<=game._boss_leash_range(enemy):
			var hinge := WorkshopGear.wing_position(enemy)
			wing=_forge_covers(hinge,attack,hammer,edges,center,inner,outer,margin) and game._line_clear(origin,hinge)
		if not wing and (not _forge_covers(enemy.pos,attack,hammer,edges,center,inner,outer,margin) or not game._line_clear(origin,enemy.pos) or (hammer and not game._line_clear(center,enemy.pos))):continue
		attack.victims.append(enemy.id)
		contacts.append({"target":enemy,"source_peer":attack.source_peer,"forge_strike":attack,"wing":wing})

static func _forge_covers(p: Vector2,attack: Dictionary,hammer: bool,edges: PackedVector2Array,center: Vector2,inner: float,outer: float,margin: float) -> bool:
	if p.distance_squared_to(attack.pos)>float(attack.reach)*float(attack.reach):return false
	if hammer:
		var radial := p.distance_to(center)
		return radial>=inner-margin and radial<=outer+margin
	for i in range(0,edges.size(),2):
		var foot := edges[i]
		if not foot.is_equal_approx(edges[i+1]):
			foot=Geometry2D.get_closest_point_to_segment(p,edges[i],edges[i+1])
		if foot.distance_squared_to(p)<=margin*margin:return true
	return false

static func _valid_target(enemy: Dictionary) -> bool:
	return float(enemy.get("health",0.0))>0.0 and not preload("res://scripts/raid_ghost.gd").phased(enemy) and not enemy.get("loot_dropped",false) and not enemy.get("leashing",false)

static func _spawn_special(game,kind: String,origin: Vector2,direction: Vector2,reach: float,damage: float,limit: int,element: String,stage: int) -> void:
	var tuning: Dictionary = SPECIAL[kind]
	var distance := minf(reach*float(tuning.reach),float(tuning.limit))
	var shot := {
		"kind":kind,"pos":origin,"end":origin+direction*distance,
		"head":origin,"direction":direction,"distance":distance,"reach_limit":distance,"travel":0.0,
		"victims":[],"target_limit":limit,"damage":damage*float(tuning.damage),"element":element,"element_stage":stage,
		"speed":float(tuning.speed),"color":tuning.color,
		"source_peer":int(game.coop.bound_peer_id) if game._coop_combat_active() else 0,
	}
	if stage>0:
		shot.resonance_counts=game.state.elemental_affix_counts()
	var duration := distance/float(tuning.speed)
	if kind=="reaper_soul":
		_spawn_souls(game,shot,origin,direction,distance,reach,duration)
		return
	var widths: Vector3 = tuning.width
	shot.half_width=clampf(reach*widths.x,widths.y,widths.z)
	shot.curve=tuning.curve
	shot.distance=_clear_travel(game,origin,direction,distance)
	shot.end=origin+direction*float(shot.distance)
	duration=float(shot.distance)/float(tuning.speed)+.12
	shot.life=duration
	shot.max=duration
	game.effects.append(shot)

static func _spawn_souls(game,prototype: Dictionary,origin: Vector2,direction: Vector2,distance: float,reach: float,duration: float) -> void:
	var selected: Array[Dictionary] = []
	for index in range(SOUL_COUNT):
		var shot := prototype.duplicate()
		shot.target=_nearest_soul_target(game,origin,direction,distance,selected)
		if shot.target.is_empty():shot.target=_nearest_soul_target(game,origin,direction,distance)
		if shot.target.is_empty():shot.end=origin+direction*minf(distance,reach)
		else:
			selected.append(shot.target)
			shot.end=shot.target.pos
		var side := float(index-1)*11.0
		var launch := origin+direction.orthogonal()*side
		if game._line_clear(origin,launch):shot.head=launch
		shot.trail=PackedVector2Array()
		shot.delay=float(index)*SOUL_STAGGER
		shot.life=maxf(.23,duration+.18)+float(shot.delay)
		shot.max=shot.life
		shot.soul_index=index
		game.effects.append(shot)

static func _clear_travel(game,origin: Vector2,direction: Vector2,distance: float) -> float:
	var steps := maxi(1,ceili(distance/8.0))
	for step in range(1,steps+1):
		var along := distance*float(step)/float(steps)
		if not game._combat_walkable(origin+direction*along,3.0):return distance*float(step-1)/float(steps)
	return distance

static func _nearest_soul_target(game,origin: Vector2,direction: Vector2,distance: float,excluded: Array[Dictionary]=[]) -> Dictionary:
	var nearest := distance*distance
	var selected := {}
	for enemy: Dictionary in game.zombies:
		if not _valid_target(enemy):continue
		if excluded.any(func(target: Dictionary):return is_same(target,enemy)):continue
		var offset: Vector2 = enemy.pos-origin
		if offset.length_squared()>nearest or direction.dot(offset.normalized())<-.18:continue
		if not game._line_clear(origin,enemy.pos):continue
		selected=enemy
		nearest=offset.length_squared()
	return selected

static func step(game,shot: Dictionary,delta: float,contacts: Array[Dictionary]) -> void:
	if shot.has("tracks"):
		_step_forge(game,shot,delta,contacts)
	elif shot.kind=="reaper_soul":
		_step_soul(game,shot,delta,contacts)
	else:
		_step_wave(game,shot,delta,contacts)

static func _step_wave(game,shot: Dictionary,delta: float,contacts: Array[Dictionary]) -> void:
	var previous := float(shot.travel)
	var current := minf(float(shot.distance),previous+float(shot.speed)*delta)
	if current<=previous:return
	var origin: Vector2 = shot.pos
	var direction: Vector2 = shot.direction
	var half_width := float(shot.half_width)
	var reach_squared := float(shot.reach_limit)*float(shot.reach_limit)
	shot.travel=current
	shot.head=origin+direction*current
	var victims: Array = shot.victims
	for enemy: Dictionary in game.zombies:
		if victims.size()>=int(shot.target_limit):break
		if not _valid_target(enemy):continue
		var offset: Vector2 = enemy.pos-origin
		if offset.length_squared()>reach_squared:continue
		var along := offset.dot(direction)
		var across := offset.cross(direction)/half_width
		if along<0.0 or absf(across)>1.0:continue
		var crest_distance := along+across*across*float(shot.curve)
		if crest_distance<previous-7.0 or crest_distance>minf(current+7.0,float(shot.distance)):continue
		if victims.any(func(target: Dictionary):return is_same(target,enemy)) or not game._line_clear(origin,enemy.pos):continue
		victims.append(enemy)
		_contact(shot,enemy,contacts)

static func _step_soul(game,shot: Dictionary,delta: float,contacts: Array[Dictionary]) -> void:
	if shot.get("spent",false):return
	var delay := float(shot.get("delay",0.0))
	if delay>0.0:
		shot.delay=maxf(0.0,delay-delta)
		delta=maxf(0.0,delta-delay)
		if delta<=0.0:return
	var enemy: Dictionary = shot.target
	if not enemy.is_empty() and not _valid_target(enemy):
		enemy={}
		shot.target={}
	var head: Vector2 = shot.head
	var destination: Vector2 = shot.end
	if not enemy.is_empty() and _valid_target(enemy):
		var origin: Vector2 = shot.pos
		var offset: Vector2 = enemy.pos-origin
		var distance_limit := float(shot.reach_limit)
		destination=origin+offset.limit_length(distance_limit)
		if offset.length_squared()>distance_limit*distance_limit:
			enemy={}
			shot.target={}
	var speed := float(shot.speed)*delta
	var next := head.move_toward(destination,speed)
	var ray := head.direction_to(next)
	var distance := head.distance_to(next)
	var clear := _clear_travel(game,head,ray,distance)
	if clear<distance:
		next=head+ray*clear
		shot.spent=true
	var trail: PackedVector2Array = shot.trail
	if trail.is_empty() or trail[trail.size()-1].distance_squared_to(head)>=9.0:trail.append(head)
	if trail.size()>6:trail.remove_at(0)
	shot.trail=trail
	shot.head=next
	shot.end=destination
	if shot.get("spent",false):return
	if next.distance_squared_to(destination)>9.0:return
	shot.spent=true
	if not enemy.is_empty() and _valid_target(enemy) and game.zombies.any(func(target: Dictionary):return is_same(target,enemy)):
		_contact(shot,enemy,contacts)

static func _contact(shot: Dictionary,enemy: Dictionary,contacts: Array[Dictionary]) -> void:
	contacts.append({"target":enemy,"damage":shot.damage,"source_peer":shot.source_peer,"element":shot.get("element",""),"element_stage":shot.get("element_stage",0),"resonance_counts":shot.get("resonance_counts")})
