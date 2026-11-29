extends RefCounted
## Local raid routes use the same actor footprint as the movement sweeps.

const CELL := 24
const BLOCK := 12
const LIMIT := 24
var patches := {}

static func radius(kind:String) -> float:
	if kind=="boss":return 20.0
	if kind in ["brute","rock_thrower","depth_yeti","puppet_bear","hollow_core"]:return 18.0
	return 15.0 if kind=="depth_wolf" else 13.0

static func corridor(world,origin:Vector2,target:Vector2,body:float) -> bool:
	var steps:=maxi(1,ceili(origin.distance_to(target)/9.0))
	for i in range(1,steps+1):
		if not world.is_walkable(origin.lerp(target,float(i)/steps),body):return false
	return true

func direction(game,enemy:Dictionary,target:Vector2,delta:float) -> Vector2:
	var origin:Vector2=enemy.pos
	if origin.distance_squared_to(target)<25:return Vector2.ZERO
	var body:=radius(str(enemy.kind))
	var remaining:=float(enemy.get("repath",0.0))-delta
	var goal:Vector2=enemy.get("footpath_goal",Vector2.INF)
	var direct:bool=enemy.get("footpath_direct",false)
	var path:PackedVector2Array=enemy.get("footpath",PackedVector2Array())
	var index:int=enemy.get("footpath_index",0)
	if remaining<=0.0 or goal.distance_squared_to(target)>24*24:
		direct=corridor(game.world,origin,target,body)
		if direct:
			path=PackedVector2Array()
		elif path.is_empty() or index>=path.size() or goal.distance_squared_to(target)>24*24 or not corridor(game.world,origin,path[index],body):
			game.navigation_query_count+=1
			path=route(game.world,origin,target,body)
			index=0
		enemy.footpath=path
		enemy.footpath_goal=target
		enemy.footpath_direct=direct
		remaining=.28 if direct else .60
	enemy.repath=remaining
	if direct:return origin.direction_to(target)
	# Never skip a corner waypoint unless the whole footprint clears the next leg.
	while index+1<path.size() and origin.distance_squared_to(path[index])<CELL*CELL and corridor(game.world,origin,path[index+1],body):
		index+=1
	enemy.footpath_index=index
	if index>=path.size() or origin.distance_squared_to(path[index])<9:return Vector2.ZERO
	return origin.direction_to(path[index])

func route(world,origin:Vector2,target:Vector2,body:float) -> PackedVector2Array:
	var start:=Vector2i((origin/CELL).floor())
	var finish:=Vector2i((target/CELL).floor())
	var key_rect:=Rect2i(start,Vector2i.ONE).expand(finish)
	var block_start:=Vector2i((Vector2(key_rect.position)/BLOCK).floor())-Vector2i.ONE
	var block_end:=Vector2i((Vector2(key_rect.end)/BLOCK).ceil())+Vector2i.ONE
	var key:=[block_start,block_end,body]
	if not patches.has(key):
		var grid:=AStarGrid2D.new()
		grid.region=Rect2i(block_start*BLOCK,(block_end-block_start)*BLOCK).intersection(Rect2i(Vector2i.ZERO,Vector2i((world.world_size/CELL).ceil())))
		if not grid.region.has_area():return PackedVector2Array()
		grid.cell_size=Vector2.ONE*CELL
		grid.offset=Vector2.ONE*CELL*.5
		grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for y in range(grid.region.position.y,grid.region.end.y):
			for x in range(grid.region.position.x,grid.region.end.x):
				var cell:=Vector2i(x,y)
				if not world.is_walkable(grid.get_point_position(cell),body+1):grid.set_point_solid(cell)
		if patches.size()>=LIMIT:patches.erase(patches.keys()[0])
		patches[key]=grid
	var grid:AStarGrid2D=patches[key]
	var first:=_link_cell(world,grid,origin,body)
	# The player's smaller body may stand closer to a wall than this creature can.
	var last:=_link_cell(world,grid,target,body if world.is_walkable(target,body) else 3.0)
	if first.x<0 or last.x<0:return PackedVector2Array()
	return grid.get_point_path(first,last)

func _link_cell(world,grid:AStarGrid2D,point:Vector2,body:float) -> Vector2i:
	var near:=Vector2i((point/CELL).floor())
	var best:=Vector2i(-1,-1)
	var distance:=INF
	for y in range(-2,3):
		for x in range(-2,3):
			var cell:=near+Vector2i(x,y)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
			var center:=grid.get_point_position(cell)
			var squared:=center.distance_squared_to(point)
			if squared<distance and corridor(world,point,center,body):
				distance=squared
				best=cell
	return best
