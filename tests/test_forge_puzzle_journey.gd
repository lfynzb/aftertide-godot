extends SceneTree
## Read the same journal and use the same keypad as a player, with no answer key during the raid.
const Chapters := preload("res://scripts/forge_chapters.gd")
const Puzzles := preload("res://scripts/forge_puzzles.gd")
const Paths := preload("res://scripts/raid_footpaths.gd")

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func deduce(zone: String, chapter: int, evidence: Array) -> String:
	var key := "%s-%d"%[zone,chapter]
	var pages := {}
	for record: String in evidence:
		var lines := record.split("\n")
		pages[lines[0]] = lines.slice(1)
	var spec: Array = Puzzles.PUZZLES[zone][chapter]
	for heading in spec.slice(1,4):
		if not pages.has(heading):
			return ""
	var a: PackedStringArray = pages[spec[1]]
	var b: PackedStringArray = pages[spec[2]]
	var c: PackedStringArray = pages[spec[3]]
	match str(spec[0]):
		"match":
			var target := a[-1].get_slice(" · ",1)
			for record: String in b:
				if record.get_slice(" 对应 ",0) == target:
					var label := record.get_slice(" 对应 ",1)
					for row: String in c:
						if row.get_slice(" · ",0) == label:
							return row.split(" ")[-1]
		"rank":
			var ranked := {}
			var seal := ""
			for row in b+c:
				if row.begins_with("封章尾号 "):
					seal = row.get_slice(" ",1)
				elif row.contains(" · "):
					var measure := int(row.get_slice(" · ",0).split(" ")[-1])
					if ranked.has(measure):
						return ""
					ranked[measure] = row.get_slice(" · ",1).split(" ")[-1]
			var order := ranked.keys()
			order.sort()
			if key == "dam-3":
				order.reverse()
			var code := ""
			for mark in order:
				code += str(ranked[mark])
			return code+seal
		"reverse":
			var lookup := {}
			for row: String in b:
				lookup[row.get_slice(" → ",0).split(" ")[-1]] = row.get_slice(" → ",1)
			var symbols := a[0].get_slice(" · ",1).split("  ",false)
			symbols.reverse()
			var code := ""
			for symbol in symbols:
				code += str(lookup.get(symbol,""))
			return code
		"offset":
			if key == "heaven-3":
				var bridge := 0 if b[0].contains("东桥钟") else 1
				var time := a[0].get_slice(" · ",bridge).get_slice(" ",1)
				return "%02d%02d"%[int(time.get_slice(":",0)),int(time.get_slice(":",1))-1]
			if key == "dam-6":
				return str(int(b[0].get_slice(" ",1))-int(c[0].get_slice(" ",1))).pad_zeros(3)
			var weight := int(a[-1].get_slice(" ",1))-int(b[0].get_slice(" ",1))-int(c[0].get_slice(" ",1))
			return str(weight).pad_zeros(4 if chapter==9 else 3)
	return ""

func unique_pages(pages: Array) -> bool:
	var seen := {}
	for page: String in pages:
		for line in page.split("\n",false):
			if seen.has(line):
				return false
			seen[line] = true
	return true

func walk_to(destination: Vector2) -> bool:
	var grid: AStarGrid2D = game.navigation
	var origin: Vector2 = game.player_pos
	var route := PackedVector2Array()
	if not Paths.corridor(game.world,origin,destination,12):
		var start := Vector2i(origin/game.GRID)
		if not grid.is_in_boundsv(start) or grid.is_point_solid(start):
			start=closest_link(grid,origin)
		var end := Vector2i(destination/game.GRID)
		# Endpoints sit near desks and walls. Connect them from a nearby reachable grid cell.
		var distance := INF
		for y in range(-2,3):
			for x in range(-2,3):
				var cell := end+Vector2i(x,y)
				if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
					continue
				var center := grid.get_point_position(cell)
				var gap := center.distance_to(destination)
				if gap>=distance or not Paths.corridor(game.world,center,destination,12):
					continue
				var candidate := grid.get_point_path(start,cell)
				if not candidate.is_empty():
					route=candidate
					distance=gap
		if route.is_empty():
			route=game.raid_footpaths.route(game.world,origin,destination,12)
	route.append(destination)
	for i in range(route.size()):
		var point := route[i]
		var arrived: Vector2 = game._move(game.player_pos,point-Vector2(game.player_pos),12)
		if arrived.is_equal_approx(point):
			game.player_pos=arrived
			continue
		# The coarse enemy grid sometimes has a center on a narrow curb.
		# A player can steer around it and join the route at the next waypoint.
		var onward := route[mini(i+1,route.size()-1)]
		if not local_walk(onward):
			return false
	return Vector2(game.player_pos).distance_to(destination)<1

func closest_link(grid: AStarGrid2D, point: Vector2) -> Vector2i:
	var near:=Vector2i((point/grid.cell_size).floor())
	var closest:=Vector2i(-1,-1)
	var best:=INF
	for y in range(-3,4):
		for x in range(-3,4):
			var cell:=near+Vector2i(x,y)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				continue
			var center:=grid.get_point_position(cell)
			var dist:=point.distance_to(center)
			if dist<best and Paths.corridor(game.world,point,center,12) and Vector2(game._move(point,center-point,12)).is_equal_approx(center):
				closest=cell
				best=dist
	return closest

func local_walk(point: Vector2) -> bool:
	var origin: Vector2=game.player_pos
	for margin in [10,32]:
		var box:=Rect2i(Vector2i(origin/8),Vector2i.ONE).expand(Vector2i(point/8)).grow(margin)
		var fine:=AStarGrid2D.new()
		fine.cell_size=Vector2(8,8)
		fine.offset=Vector2(4,4)
		fine.region=box
		fine.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
		fine.update()
		for y in range(box.position.y,box.end.y):
			for x in range(box.position.x,box.end.x):
				var cell:=Vector2i(x,y)
				fine.set_point_solid(cell,not game.world.is_walkable(fine.get_point_position(cell),12))
		var start:=closest_link(fine,origin)
		var end:=closest_link(fine,point)
		if start.x<0 or end.x<0:
			continue
		var path:=fine.get_point_path(start,end)
		if path.is_empty():
			continue
		path.append(point)
		var position:=origin
		for step in path:
			position=game._move(position,step-position,12)
			if not position.is_equal_approx(step):
				break
		if position.is_equal_approx(point):
			game.player_pos=position
			return true
	print("Could not walk from ",origin," to ",point)
	return false

func visit(id: String, tag: String) -> bool:
	game.hud.close_panels()
	var obj: Dictionary=game.world.get_object(game.world.zone_id+"_"+id)
	var ok := not obj.is_empty() and walk_to(obj.pos)
	check(ok,tag+" walk to "+id)
	if ok:
		game._interact()
	return ok

func run() -> void:
	var leading_zero := 0
	for zone: String in Chapters.ZONES:
		for chapter: int in [1,3,6,9]:
			for seed_value in range(100):
				var printed := Puzzles.generate(zone,chapter,seed_value)
				check(unique_pages(printed.clues),"%s-%d repeated evidence seed %d"%[zone,chapter,seed_value])
				var answer := deduce(zone,chapter,printed.clues)
				check(answer==printed.answer,"%s-%d evidence did not produce the code at seed %d"%[zone,chapter,seed_value])
				if answer.begins_with("0"):
					leading_zero+=1
	check(leading_zero>100,"leading zero codes exercised")
	var old_rank := {"zone":"dam","chapter":3,"clues":[2.0,2,0.0,1.0],"puzzle":{"answer":"032","clues":["退水规程\n由高到低","石墙刻线\n高度 22 · 字 2\n高度 30 · 字 0\n高度 26 · 字 3","水尺\n由高到低\n本页共三条有效刻记。"]}}
	Puzzles.restore(old_rank)
	check(old_rank.clues==[2,0,1],"existing duplicate evidence normalized in acquisition order")
	check(unique_pages(old_rank.puzzle.clues) and deduce("dam",3,old_rank.puzzle.clues)==old_rank.puzzle.answer,"resumed legacy dossier retains leading-zero solution")
	var folder := OS.get_temp_dir().path_join("aftertide-puzzle-journey-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.start_profile(1,false,"实地解谜验收").is_empty(),"new isolated profile")
	for zone: String in Chapters.ZONES:
		game.expedition.no_return_map_ranks[zone]=10
		for chapter: int in [1,3,6,9]:
			var tag := "%s-%d"%[zone,chapter]
			# Only the prerequisites for each independent case are staged.
			game.expedition.forge_progress[zone]=chapter-1
			game.expedition.credits=1000000000
			check(game.select_forge_chapter(zone,chapter),tag+" select")
			game.deploy_raid(zone,"no_return",chapter)
			check(game.in_raid and game.raid_forge.get("chapter",0)==chapter,tag+" deploy")
			if not game.in_raid:
				continue
			var solved := field_puzzle(tag)
			check(solved,tag+" completed from evidence")
			if solved:
				game.hud.close_panels()
				if not game._relay_ready():
					var relay: Dictionary = game._object_by_type("raid_relay")
					check(not relay.is_empty() and walk_to(relay.pos),tag+" walk to relay")
					game._interact()
					check(game._relay_ready(),tag+" operate relay")
				check(walk_to(game.extraction_point),tag+" walk to extraction")
				game._interact()
				game._tick_raid(5.1)
				check(not game.in_raid and game.expedition.forge_completed(zone)==chapter,tag+" settle chapter")
			if game.in_raid:
				game.return_after_death()
	for node in game.audio.voices+game.audio.music_players:
		node.stop()
		node.stream=null
	print("Forge puzzle journeys · 20 chapters, 2,000 independently decoded dossiers (%d leading-zero codes) · %d checks · %d failures"%[leading_zero,checks,failures])
	quit(1 if failures else 0)

func field_puzzle(tag: String) -> bool:
	# Out-of-order reading, including reopening the first clue, must survive a load.
	if not visit("forge_clue_2",tag):
		return false
	check(game.forge_task_view().clues.size()==1,tag+" first clue")
	check(game.load_game() and game.forge_task_view().clues.size()==1,tag+" clue persisted")
	for index in [2,0,1]:
		if not visit("forge_clue_"+str(index),tag):
			return false
	var journal: Dictionary=game.forge_task_view()
	check(journal.clues.size()==3,tag+" journal shows each clue once: "+str(game.raid_forge.clues))
	var answer:=deduce(game.world.zone_id,int(game.raid_forge.chapter),journal.clues)
	if not visit("forge_terminal",tag):
		return false
	var field := game.hud.modal_body.find_child("ForgeCode",true,false) as LineEdit
	if field==null:
		check(false,tag+" no usable keypad")
		return false
	var wrong := ("1" if answer.begins_with("0") else "0")+answer.substr(1)
	field.text_submitted.emit(wrong)
	check(game.load_game() and int(game.raid_forge.wrong)==1,tag+" first wrong answer saved")
	if not visit("forge_terminal",tag):
		return false
	field=game.hud.modal_body.find_child("ForgeCode",true,false) as LineEdit
	if field==null:
		return false
	for attempt in range(2):
		field.text_submitted.emit(wrong)
	check(int(game.raid_forge.wrong)==3 and float(game.raid_forge.get("alarm",0))>0,tag+" third error warns")
	field.text_submitted.emit(answer)
	game.hud.close_panels()
	game._tick_raid(2.1)
	check(is_zero_approx(float(game.raid_forge.alarm)),tag+" queued alarm fires even after a correct retry")
	check(game.load_game() and is_zero_approx(float(game.raid_forge.alarm)),tag+" fired alarm does not repeat on reload")
	return bool(game.forge_task_view().done)
