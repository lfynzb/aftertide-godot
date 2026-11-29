extends RefCounted
## Purely visual companion. It trails the player's route and never enters combat or navigation entities.
const Pets:=preload("res://scripts/pet_catalog.gd")
const REST_DISTANCE:=65.0
const MAX_SPEED:=390.0
const TELEPORT_DISTANCE:=145.0
const MAX_TRAIL:=490.0
var id:=""
var position:=Vector2.ZERO
var heading:=1.0
var pace:=0.0
var phase:=0.0
var _speed:=0.0
var _leader_speed:=0.0
var _motion:=Vector2.ZERO
var _route:Array[Vector2]=[]
var _last_player:=Vector2.ZERO
var _scene:=""
static var _aura:GradientTexture2D

func step(game,delta:float)->void:
	var chosen:String=game.expedition.equipped_pet if game.in_raid and not game.is_boss_challenge() else ""
	if chosen.is_empty():
		id=""
		_route.clear()
		return
	var player:Vector2=game.player_pos
	var scene_key:=str(game.world.zone_id)+":"+str(game.raid_uid)
	var travel:=player.distance_to(_last_player)
	if chosen!=id or scene_key!=_scene or travel>TELEPORT_DISTANCE or (travel>14.0 and not _walkable_segment(game.world,_last_player,player)):
		_regroup(game,chosen,scene_key,player)
		return
	if delta<=0.0:return
	var dt:=minf(delta,.15)
	var steps:=maxi(1,ceili(dt*120.0-.00001))
	var start:=_last_player
	var player_speed:=minf(travel/dt,MAX_SPEED)
	for i in range(1,steps+1):
		_record_point(start.lerp(player,float(i)/steps))
		_follow(dt/steps,player_speed)
	_last_player=player

func _follow(dt:float,player_speed:float)->void:
	var length:=_trail_length()
	if length>MAX_TRAIL:
		# Long boosts can outpace even a sprinting pet. Rejoin along the walked trail.
		_advance(length-MAX_TRAIL)
		length=MAX_TRAIL
	_leader_speed=lerpf(_leader_speed,player_speed,1.0-exp(-4.5*dt))
	var spare:=maxf(0.0,length-REST_DISTANCE)
	var desired:=minf(MAX_SPEED,spare*2.3+_leader_speed*.23*smoothstep(0,40,spare))
	var prior_speed:=_speed
	_speed=lerpf(_speed,desired,1.0-exp(-5.0*dt))
	var distance:=minf(spare,(prior_speed+_speed)*.5*dt)
	var before:=position
	_advance(distance)
	var moved:=(position-before)/dt
	_motion=_motion.lerp(moved,1.0-exp(-10.0*dt))
	if absf(_motion.x)>maxf(9,_motion.length()*.16):
		heading=signf(_motion.x)
	if spare<.08 and _speed<.6:
		_speed=0.0
	pace=lerpf(pace,clampf(moved.length()/130.0,0,1),1.0-exp(-9.0*dt))
	phase=fmod(phase+dt*(3.2+pace*8.0),TAU)

func _regroup(game,chosen:String,scene_key:String,player:Vector2)->void:
	id=chosen
	_scene=scene_key
	pace=0.0
	phase=0.0
	_speed=0.0
	_leader_speed=0.0
	_motion=Vector2.ZERO
	var facing:Vector2=game.player_facing.normalized()
	if facing==Vector2.ZERO:facing=Vector2.RIGHT
	heading=-1.0 if facing.x<0 else 1.0
	position=player
	for angle:float in [0.0,.75,-.75,1.6,-1.6,PI]:
		var candidate:=player-facing.rotated(angle)*REST_DISTANCE
		if _walkable_segment(game.world,player,candidate):
			position=candidate
			break
	_route=[player]
	_last_player=player

static func _walkable_segment(world,origin:Vector2,target:Vector2)->bool:
	var steps:=maxi(1,ceili(origin.distance_to(target)/7.0))
	for i in range(1,steps+1):
		if not world.is_walkable(origin.lerp(target,float(i)/steps),5):
			return false
	return true

func _record_point(player:Vector2)->void:
	if _route.is_empty():
		_route.append(player)
		return
	var last:=_route.back() as Vector2
	var change:=player-last
	if change.length_squared()<.000001:return
	var anchor:=_route[_route.size()-2] if _route.size()>1 else position
	var previous:=last-anchor
	# Merge only straight sections. Corners, reversals and curves remain on the route.
	if previous.length_squared()<.000001 or previous.normalized().dot(change.normalized())>.99999:
		_route[_route.size()-1]=player
	else:
		_route.append(player)

func _trail_length()->float:
	var total:=0.0
	var previous:=position
	for point in _route:
		total+=previous.distance_to(point)
		previous=point
	return total

func _advance(distance:float)->void:
	while not _route.is_empty() and distance>0.0001:
		var next:Vector2=_route[0]
		var span:=position.distance_to(next)
		if span>distance:
			position=position.move_toward(next,distance)
			return
		position=next
		distance-=span
		_route.pop_front()

static func aura()->GradientTexture2D:
	if _aura!=null:return _aura
	var falloff:=Gradient.new()
	falloff.offsets=PackedFloat32Array([0.0,.38,1.0])
	falloff.colors=PackedColorArray([Color(1,1,1,.88),Color(1,1,1,.46),Color(1,1,1,0)])
	_aura=GradientTexture2D.new()
	_aura.width=64;_aura.height=64
	_aura.gradient=falloff
	_aura.fill=GradientTexture2D.FILL_RADIAL
	_aura.fill_from=Vector2(.5,.5);_aura.fill_to=Vector2(1,.5)
	return _aura

func paint(canvas:CanvasItem,night:bool)->void:
	if id.is_empty():return
	var flying:bool=Pets.PETS[id][4]
	var bob:=3.0+sin(phase)*2.0 if flying else absf(sin(phase))*2.6*pace
	var tint:=Pets.color(id)
	var location:=position-Vector2(0,bob)
	canvas.draw_set_transform(position,0,Vector2(1,.38))
	canvas.draw_circle(Vector2.ZERO,11.5,Color("101a20",.42))
	if night:
		canvas.draw_set_transform(location,0,Vector2.ONE)
		canvas.draw_texture_rect(aura(),Rect2(-30,-42,60,55),false,Color(tint,.60+.045*sin(phase)))
	canvas.draw_set_transform(location,0,Vector2(heading,1))
	var height:=34.0 if flying else 32.0
	var squish:=pace*cos(phase*2)*.033 if not flying else 0.0
	var dims:=Vector2(height*(1+squish),height*(1-squish))
	if night:
		for offset in [Vector2(0,-1.2),Vector2(-1.1,0),Vector2(1.1,0)]:
			canvas.draw_texture_rect(Pets.texture(id),Rect2(Vector2(-dims.x*.5,-dims.y)+offset,dims),false,Color(tint,.35))
	canvas.draw_texture_rect(Pets.texture(id),Rect2(Vector2(-dims.x*.5,-dims.y),dims),false,Color(1.20,1.18,1.15) if night else Color.WHITE)
	if night:
		for i in 3:
			var a:=phase*.65+i*TAU/3
			var p:=Vector2(cos(a)*16,-13+sin(a)*9)
			canvas.draw_circle(p,1.1,Color(tint,.63))
	canvas.draw_set_transform(Vector2.ZERO)
