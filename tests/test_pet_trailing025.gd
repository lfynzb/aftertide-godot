extends SceneTree

const Follower:=preload("res://scripts/pet_follower.gd")

class WallMap extends RefCounted:
	var zone_id:="dam"
	var walls:Array[Rect2]=[]
	func is_walkable(point:Vector2,radius:float)->bool:
		for wall in walls:
			if wall.grow(radius).has_point(point):return false
		return true

class Walk extends RefCounted:
	var player_pos:=Vector2.ZERO
	var player_facing:=Vector2.RIGHT
	var expedition:={"equipped_pet":"otter"}
	var world:=WallMap.new()
	var in_raid:=true
	var raid_uid:="first"
	func is_boss_challenge()->bool:return false

var checks:=0
var errors:Array[String]=[]
var phase_samples:Dictionary={}

func expect(condition:bool,message:String)->void:
	checks+=1
	if not condition:errors.append(message);push_error(message)

func _initialize()->void:run.call_deferred()

func run()->void:
	for fps:int in [30,60,120]:
		test_route(fps)
	var reference:PackedFloat32Array=phase_samples["60"]
	for fps:int in [30,120]:
		var actual:PackedFloat32Array=phase_samples[str(fps)]
		for idx in reference.size():
			expect(absf(actual[idx]-reference[idx])<3.2,"comparable motion phase %s at %s Hz"%[idx,fps])
	if "--live" in OS.get_cmdline_user_args():
		await test_render_clock()
	print("PET_TRAIL025 ",JSON.stringify({"checks":checks,"errors":errors,"gaps":phase_samples}))
	quit(int(not errors.is_empty()))

func test_route(fps:int)->void:
	var dt:=1.0/fps
	var game:=Walk.new()
	var pet:=Follower.new()
	pet.step(game,dt)
	var samples:=PackedFloat32Array()
	for speed:float in [140.,280.,0.]:
		var largest_step:=0.0
		var overshoot:=false
		for tick in fps*3:
			var before:Vector2=pet.position
			game.player_pos.x+=speed*dt
			pet.step(game,dt)
			largest_step=maxf(largest_step,before.distance_to(pet.position))
			if speed==0.0 and pet.position.x+.001<before.x:overshoot=true
		samples.append(pet.position.distance_to(game.player_pos))
		expect(largest_step*fps<=Follower.MAX_SPEED+.2 and not overshoot,"bounded catch-up without oscillation at %s Hz"%fps)
	expect(samples[0]>85 and samples[1]>samples[0]+33 and absf(samples[2]-Follower.REST_DISTANCE)<1.0,"sprinting opens the gap and resting closes it at %s Hz"%fps)
	phase_samples[str(fps)]=samples
	var idle:=pet.position
	var faced:=pet.heading
	for tick in fps*2:pet.step(game,dt)
	expect(idle.distance_to(pet.position)<.2 and pet.heading==faced,"no stationary jitter")
	# Three sides of a rectangular building. Cutting inside a corner hits its wall.
	game=Walk.new()
	pet=Follower.new()
	game.world.walls.append(Rect2(20,15,143,75))
	pet.step(game,dt)
	var crossed:=false
	for leg:Vector2 in [Vector2(180,0),Vector2(0,120),Vector2(-180,0)]:
		var start:=game.player_pos
		game.player_facing=leg.normalized()
		for tick in fps:
			game.player_pos=start+leg*float(tick+1)/fps
			pet.step(game,dt)
			if not game.world.is_walkable(pet.position,5):crossed=true
	for tick in fps*3:pet.step(game,dt)
	expect(not crossed and pet.heading==-1 and pet.position.distance_to(game.player_pos)<67,"corner-safe waypoints and left-facing orientation")
	# Cross a wall in a single short blink, and later warp to another sector.
	game.player_facing=Vector2.UP
	game.player_pos=Vector2(100,110)
	pet.step(game,dt)
	game.player_pos=Vector2(100,0)
	pet.step(game,dt)
	expect(game.world.is_walkable(pet.position,5) and pet.position.distance_to(game.player_pos)<=66 and pet._route.size()==1,"blink re-enters on the destination side")
	game.player_pos=Vector2(-1700,-600)
	pet.step(game,dt)
	expect(game.world.is_walkable(pet.position,5) and pet.position.distance_to(game.player_pos)<=66,"long teleport regroups")
	game.in_raid=false
	pet.step(game,dt)
	expect(pet.id.is_empty() and pet._route.is_empty(),"leaving a field clears stale positions")

func test_render_clock()->void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var observed:Dictionary={}
	for hz:int in [30,60,120]:
		Engine.max_fps=hz
		for tick in 8:await process_frame
		var game:=Walk.new()
		var pet:=Follower.new()
		pet.step(game,0.0)
		var start:=Time.get_ticks_usec()
		var previous:=start
		var frame_count:=0
		while Time.get_ticks_usec()-start<1500000:
			await process_frame
			var now:=Time.get_ticks_usec()
			var dt:float=(now-previous)*.000001
			previous=now
			game.player_pos.x+=280.0*dt
			pet.step(game,dt)
			frame_count+=1
		var measured:float=frame_count*1000000.0/(previous-start)
		var gap:=pet.position.distance_to(game.player_pos)
		observed[str(hz)]={"fps":snappedf(measured,.1),"gap":snappedf(gap,.1)}
		expect(absf(measured-hz)<hz*.22 and gap>150.0 and gap<164.0,"rendered follower at %s FPS"%hz)
	print("PET_RENDER025 ",JSON.stringify(observed))
