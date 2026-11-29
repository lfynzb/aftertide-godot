extends SceneTree
const ReferenceWorld=preload("res://tests/fixtures/world_walkable30.gd")
class ReferenceGame:
	extends "res://scripts/main.gd"
	func _line_clear(a:Vector2,b:Vector2)->bool:return _line_clear_uncached(a,b)
	func _move(origin:Vector2,delta:Vector2,radius:float)->Vector2:
		var result:=origin;var steps:int=maxi(1,int(ceil(delta.length()/8.0)));var step:=delta/steps
		for i in range(steps):
			if world.is_walkable(result+Vector2(step.x,0),radius):result.x+=step.x
			if world.is_walkable(result+Vector2(0,step.y),radius):result.y+=step.y
		return result
var checks:int=0
var failures:int=0
var queries:int=0
var memory_rows:Array=[]
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error(label)
func compare(w:Node,p:Vector2,r:float,include:bool=true)->bool:
	queries+=1
	return w.is_walkable(p,r,include)==w.reference_walkable(p,r,include)
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-performance31/test")
	var w=ReferenceWorld.new();root.add_child(w);w.set_process(false)
	var dice:=RandomNumberGenerator.new();dice.seed=310031
	for zone in ["island","city","hometown","base","training","dungeon","dam","lab","harbor","hell","heaven"]:
		w.generate_zone(zone,202020);var equal:bool=true
		for i in range(2500):
			var p:=Vector2(dice.randf_range(-10,w.world_size.x+10),dice.randf_range(-10,w.world_size.y+10))
			for radius in [3.0,12.0,18.0,20.0,40.0,64.0]:equal=compare(w,p,radius) and equal
		for b in w.buildings:
			var r:Rect2=b.rect
			for side in [r.position,r.end,Vector2(r.get_center().x,r.end.y),r.get_center()]:
				for shift in [-41.0,-20.0,-3.0,0.0,3.0,20.0,41.0]:
					for radius in [3.0,12.0,20.0,40.0]:equal=compare(w,side+Vector2(shift,shift),radius) and equal
		for object in w.objects:
			if object.type not in ["tree","rock"]:continue
			for radius in [3.0,12.0,20.0]:
				for offset in [0.0,12.99,13.0,22.0,32.0,40.0]:equal=compare(w,object.pos+Vector2(offset,0),radius) and equal
			object.looted=true;equal=compare(w,object.pos,12) and equal
		w.structures=[{"type":"door","pos":w.spawn_position,"rotation":0,"opened":false},{"type":"chest","pos":w.spawn_position+Vector2(72,0),"rotation":1}]
		for radius in [3.0,12.0,20.0]:
			for x in range(-70,140,3):
				for include in [true,false]:equal=compare(w,w.spawn_position+Vector2(x,0),radius,include) and equal
		w.structures[0].opened=true;equal=compare(w,w.spawn_position,12) and equal
		check(equal,zone+" indexed queries match pre3.1 geometry at random points, edges, resources, depletion and player structures")
	w.queue_free();await process_frame
	var actual=load("res://scripts/main.gd").new();actual.save_directory_override="/tmp/homeward-performance31/test/actual";DirAccess.make_dir_recursive_absolute(actual.save_directory_override);root.add_child(actual);actual.set_process(false)
	var reference=ReferenceGame.new();reference.save_directory_override="/tmp/homeward-performance31/test/reference";DirAccess.make_dir_recursive_absolute(reference.save_directory_override);root.add_child(reference);reference.set_process(false)
	for game in [actual,reference]:
		game.start_mode("extraction",false);game.raid_tier="no_return";game.world_seed=202020;game._switch_raid_world("heaven",true);game.in_raid=true;game.focus_paused=false;game.hud.close_panels()
		game.player_pos=game.world._spawns[50].pos+Vector2(60,0);game.state.health=100000;game.hurt_timer=0
		for z in game.zombies:
			if z.pos.distance_to(game.player_pos)<1000:z.alert=8
	check(JSON.stringify(actual._snapshot_zone())==JSON.stringify(reference._snapshot_zone()),"reference and optimized runs start from identical seed/gear/positions")
	for frame in range(180):
		for game in [actual,reference]:
			game.hurt_timer=maxf(0,game.hurt_timer-1.0/60);game._update_enemies(1.0/60);game._tick_projectiles(1.0/60)
		if frame%30==29:
			check(JSON.stringify(actual._snapshot_zone())==JSON.stringify(reference._snapshot_zone()) and JSON.stringify(actual.zombies)==JSON.stringify(reference.zombies) and JSON.stringify(actual.projectiles)==JSON.stringify(reference.projectiles) and actual.state.health==reference.state.health,"same-step AI, hits, ammo, shields, transient action/path state and loot remain identical at frame%d"%frame)
		check(actual._sight_query_cache.is_empty() and not actual._sight_query_cache_enabled,"LOS cache is bounded to one update")
	actual._sight_query_cache_enabled=true;actual._sight_query_cache[Vector4(1,2,3,4)]=true;actual._build_navigation()
	check(actual._sight_query_cache.is_empty(),"navigation rebuild immediately invalidates LOS after a destroyed or built wall")
	actual._sight_query_cache_enabled=false
	for pass_index in range(4):
		for zone in ["base","dam","lab","harbor","hell","heaven"]:actual.world.generate_zone(zone,42+pass_index);actual.audio.set_scene(zone,false)
		actual.audio.set_scene("heaven",true)
		await process_frame
		memory_rows.append({"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),"music_cache":actual.audio.music_cache.size(),"resource_buckets":actual.world._resource_query_cells.size(),"cover_buckets":actual.world._cover_cells.size()})
	check(actual.audio.music_cache.size()==7 and actual.audio.voices.size()==16 and actual.audio.music_players.size()==2,"audio cache and voice counts remain bounded after24 scene changes")
	check(memory_rows[-1].resources<=memory_rows[0].resources+1 and memory_rows[-1].nodes<=memory_rows[0].nodes,"repeated world replacement does not accumulate scene nodes or resources")
	for game in [actual,reference]:
		for voice in game.audio.voices:voice.stop();voice.stream=null
		for voice in game.audio.music_players:voice.stop();voice.stream=null
		game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free()
	await create_timer(.1).timeout
	var report:Dictionary={"checks":checks,"failures":failures,"collision_comparisons":queries,"fixed_ai_frames":180,"memory_cycles":memory_rows}
	FileAccess.open("/tmp/homeward-performance31/test/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print("PERFORMANCE31_TEST: ",JSON.stringify(report));quit(1 if failures else 0)
