extends RefCounted
## Per-sortie mission state. All values stored here survive a normal save.
const Chapters := preload("res://scripts/forge_chapters.gd")
const Puzzles := preload("res://scripts/forge_puzzles.gd")
const Rooms := preload("res://scripts/forge_rooms.gd")
const Encounters := preload("res://scripts/depth_encounters.gd")
const TWO_TARGETS := ["dam","lab","hell"]

static func begin(zone: String, chapter: int, seed_value: int) -> Dictionary:
	var spec := Chapters.entry(zone,chapter)
	if spec.is_empty():
		return {}
	var task := {"zone":zone,"chapter":chapter,"done":false,"clues":[],"wrong":0,"own":0.0,"damage":0.0,"marks":0,
		"elapsed":0.0,"round":0,"progress":0.0,"integrity":[100.0,100.0,100.0],"adjusted":false,"control":0,"failed":false}
	if spec.kind == "puzzle":
		task.puzzle = Puzzles.generate(zone,chapter,seed_value)
	return task

static func object_for(world, key: String) -> Dictionary:
	return world.get_object(world.zone_id+"_"+key)

static func forbidden_weapon(state: SurvivalState, permitted: String) -> String:
	for item: Dictionary in state.inventory:
		var model: Dictionary = state.catalog.get(item.id,{})
		if item.id != permitted and model.get("kind","") in ["gun","melee"]:
			return str(model.name)
	return ""

static func check_carry(game) -> void:
	var task: Dictionary = game.raid_forge
	if task.is_empty() or task.get("failed",false):
		return
	var spec := Chapters.entry(task.zone,int(task.chapter))
	if spec.get("kind","") != "gun":
		return
	var forbidden := forbidden_weapon(game.state,spec.gun)
	if forbidden.is_empty():
		return
	task.failed = true
	task.done = false
	task.failure_reason = "携带了%s，本章仅限%s。"%[forbidden,game.state.catalog[spec.gun].name]
	game._notify_forge_weapon_failure.call_deferred(task)

static func install(game) -> void:
	var zone: String = game.world.zone_id
	if zone not in Chapters.ZONES or not game.forge_live:
		return
	var task: Dictionary = game.raid_forge
	var chapter := int(task.get("chapter",0))
	if not game.world.forge_room.is_empty():
		return
	var complete: int = game.expedition.forge_completed(zone)
	for boss_chapter in [5,10]:
		if complete >= boss_chapter or chapter == boss_chapter:
			Rooms.install_entrance(game.world,boss_chapter)
	if task.is_empty():
		return
	var spec := Chapters.entry(zone,chapter)
	var anchor: Vector2 = spec.point
	if spec.kind == "puzzle":
		for index in range(3):
			var offset: Vector2 = [Vector2(-65,6),Vector2(59,6),Vector2(30,62)][index]
			game.world._add_object("forge_clue_"+str(index),"forge_clue",game._safe_point(anchor+offset),str(task.puzzle.clues[index]).get_slice("\n",0))
		game.world._add_object("forge_terminal","forge_terminal",game._safe_point(anchor+Vector2(-30,68)),"读取证据并输入口令")
	elif spec.kind == "defense":
		game.world._add_object("forge_defense","forge_defense",game._safe_point(anchor),"启动 · "+str(spec.title))
		for index in range(2):
			var offset := Vector2(-68 if index==0 else 68,54)
			var name: String = _controls(zone,chapter)[index]
			game.world._add_object("forge_defense_"+str(index),"forge_switch",game._safe_point(anchor+offset),name)
			game.world.objects.back().forge_index = index
	elif spec.kind == "gun" and not str(spec.target).is_empty() and spec.target!="michael":
		for spawn: Dictionary in game.world.get_spawn_points():
			if spawn.get("boss_variant","")!=spec.target:
				continue
			var at: Vector2 = game._safe_point(Vector2(spawn.pos)+Vector2(-106,98))
			var label: String = {"dam":"落下拦水滤栅","lab":"关闭毒雾风门","harbor":"启动限位挡块","hell":"开启旁路冷却阀","heaven":"切换信标导流"}.get(zone,"开启旁路")
			game.world._add_object("forge_weak_control","forge_weak_control",at,label)
			break

static func _controls(zone: String, chapter: int) -> Array:
	var controls := {
		"dam":[["关闭西闸","关闭东闸"],["低位排水阀","高台溢流阀"]],
		"lab":[["西病区压差阀","东病区压差阀"],["截断西侧治疗","截断东侧治疗"]],
		"harbor":[["吊运至西轨","吊运至东轨"],["西轨断路器","东轨断路器"]],
		"hell":[["冷却左砧","冷却右砧"],["调低西炉","调低东炉"]],
		"heaven":[["遮住左侧扫描束","遮住右侧扫描束"],["照亮西观察区","照亮东观察区"]]
	}
	return controls[zone][0 if chapter==4 else 1]

static func interact(game, object: Dictionary) -> String:
	var task: Dictionary = game.raid_forge
	if task.is_empty():
		return ""
	match str(object.type):
		"forge_weak_control":
			if float(task.get("control_lock_until",0.0))>float(game.raid_elapsed):
				return "装置冷却中。"
			for enemy: Dictionary in game.zombies:
				if not target_matches(game,enemy) or float(enemy.health)<=0.0:
					continue
				enemy.forge_exposed_until=float(game.raid_elapsed)+8.0
				enemy.forge_shield_open=float(game.raid_elapsed)+4.0
				task.control_lock_until=float(game.raid_elapsed)+18.0
				if game.world.zone_id in ["dam","lab","hell"]:
					enemy.cooldown=maxf(float(enemy.cooldown),2.5)
				game._effect("text",enemy.pos+Vector2(0,-35),Color("a9decf"),.8,"旁路开启 · 装甲暴露")
				return "旁路开启，观察首领旁的装置。"
		"forge_clue":
			var index := int(str(object.id).get_slice("_",3))
			if index not in task.clues:
				task.clues.append(index)
				game.save_game(false)
			game.hud.open_forge_evidence()
		"forge_terminal":
			game.hud.open_forge_evidence()
		"forge_defense":
			if task.done or task.failed:
				return "本轮已经结束。"
			if int(task.round) == 0:
				_begin_wave(game,1)
				return "第一轮已开始。操作台两侧可改变进攻方向。"
		"forge_switch":
			if int(task.round) < 1 or task.done or task.failed:
				return "请先启动中央控制台。"
			var index := int(object.forge_index)
			var triage: bool = task.zone=="lab" and int(task.chapter)==8 and int(task.marks)<2 and int(task.get("last_cut_round",0))!=int(task.round)
			var interrupted := triage and _interrupt_treatment(game,int(task.round))
			if float(task.get("switch_wait",0))<=0:
				task.control = index
				task.switch_wait = 1.0
				task.adjusted = true
				task.integrity[index] = minf(100.0,float(task.integrity[index])+12.0)
				task.switch_round = int(task.round)
				game.world.queue_redraw()
			elif not interrupted:
				return "设备正在切换，等刻度稳定后再拨动。"
			if interrupted:
				task.marks += 1
				task.last_cut_round = int(task.round)
				return "治疗已切断 · %d / 2"%int(task.marks)
			if triage:
				return "没有正在进行的治疗。花医蓄力或治疗圈亮起时可再拨动。"
			return "%s · 已切换。"%[object.name]
	return ""

static func _interrupt_treatment(game, round_number: int) -> bool:
	var prefix := "forge_wave_%d_"%round_number
	var interrupted := false
	for i in range(game.projectiles.size()-1,-1,-1):
		var field: Dictionary = game.projectiles[i]
		if field.get("kind","")==Encounters.FIELD and float(field.life)>0.0 and str(field.get("source_id","")).begins_with(prefix):
			game.projectiles.remove_at(i)
			interrupted = true
	for medic: Dictionary in game.zombies:
		if medic.kind!=Encounters.MEDIC or not str(medic.id).begins_with(prefix) or medic.health<=0 or medic.get("windup",0.0)<=0:
			continue
		medic.windup=0.0
		medic.cooldown=10.0
		medic.stun=maxf(float(medic.get("stun",0.0)),4.0)
		interrupted = true
	return interrupted

static func resolve_code(game, code: String) -> String:
	var task: Dictionary = game.raid_forge
	if task.is_empty() or not task.has("puzzle"):
		return "当前行动没有口令盘。"
	if task.done:
		return "口令已经核验。"
	var terminal: Dictionary = object_for(game.world,"forge_terminal")
	if terminal.is_empty() or game.player_pos.distance_to(terminal.pos)>100 or not game._line_clear(game.player_pos,terminal.pos):
		return "到现场口令盘旁提交。"
	if task.clues.size() < 3:
		return "先查看现场的三份证据。"
	if not code.is_valid_int() or code.begins_with("+") or code.begins_with("-") or code.length() != str(task.puzzle.answer).length():
		return "按口令盘上的位数输入数字。"
	if code == str(task.puzzle.answer):
		task.done = true
		game.save_game(false)
		return "口令正确。安全撤离即可结案。"
	task.wrong = int(task.wrong)+1
	if int(task.wrong) == 3:
		task.alarm = 2.0
		game.audio.play_sfx("sluice_bell",-18)
		game.save_game(false)
		return "口令不符。两秒后响起局部警报，仍可重新试。"
	game.save_game(false)
	return "口令不符。可重新核对证据。"

static func _begin_wave(game, round_number: int) -> void:
	var task: Dictionary = game.raid_forge
	var spec := Chapters.entry(task.zone,int(task.chapter))
	var position: Vector2 = game._safe_point(spec.point)
	task.round = round_number
	task.progress = 0.0
	task.adjusted = false
	task.cooling = 0.0
	task.wave_started = float(task.elapsed)
	var classes: Dictionary = {"dam":["crawler","runner","volatile"],"lab":["spitter","bloom_mender","runner"],
		"harbor":["gunner","brute","shield_guard"],"hell":["flamer","volatile","brute"],"heaven":["stalker","ghost","demon"]}
	var units: Array = classes[task.zone]
	for index in range(2 + round_number):
		var angle := TAU*index/(2 + round_number)+float(task.control)*PI
		var spawn: Vector2 = game._safe_actor_point(position+Vector2.from_angle(angle)*132.0,20.0)
		game.forge_spawn_attacker("forge_wave_%d_%d"%[round_number,index],str(units[index%units.size()]),spawn,position)
	game.world.queue_redraw()

static func advance(game, delta: float) -> void:
	var task: Dictionary = game.raid_forge
	if task.is_empty() or not game.world.forge_room.is_empty():
		return
	if float(task.get("alarm",0.0))>0.0:
		task.alarm = maxf(0.0,float(task.alarm)-delta)
		if float(task.alarm) == 0.0:
			var terminal: Dictionary = object_for(game.world,"forge_terminal")
			game._emit_noise(terminal.get("pos",game.player_pos),720.0,"player")
			game.hud.notify("口令盘警报已引起附近敌人的注意。")
			game.save_game(false)
	if task.done or task.failed or int(task.round) < 1:
		return
	var center: Vector2 = game._safe_point(Chapters.entry(task.zone,int(task.chapter)).point)
	var wave: Array = game.zombies.filter(func(enemy):return str(enemy.id).begins_with("forge_wave_%d_"%[task.round]) and float(enemy.health)>0.0)
	var local: bool = game.player_pos.distance_to(center)<210
	task.elapsed = float(task.elapsed)+delta
	task.switch_wait = maxf(0.0,float(task.get("switch_wait",0.0))-delta)
	var defending: bool = int(task.chapter)==4 or task.zone in ["dam","lab","harbor","heaven"]
	if defending:
		for enemy in wave:
			if enemy.pos.distance_to(center)<145:
				var target := (int(enemy.id.get_slice("_",3))+int(task.round)+int(task.control))%3
				task.integrity[target] = maxf(0,float(task.integrity[target])-delta*(6.0 if target!=int(task.control) else 2.0))
	if task.integrity.filter(func(value):return value>0.0).size() < (2 if int(task.chapter)==4 else 1):
		task.failed = true
		game.hud.notify("设备失守，本章可在下次出击重试。")
		return
	if task.zone=="lab" and int(task.chapter)==8 and float(task.elapsed)>90.0:
		task.failed = true
		game.hud.notify("处置时间已到，本章可在下次出击重试。")
		return
	if not local:
		return
	if bool(task.adjusted):
		task.progress += delta
	if task.zone=="dam" and int(task.chapter)==8:
		_hazard(game,delta,center,35.0+float(task.round)*25.0,false)
	elif task.zone=="harbor" and int(task.chapter)==8:
		_hazard(game,delta,center+Vector2(74.0*(int(task.round)-2),0),22.0,true)
	var duration := 15.0 if task.zone=="hell" and int(task.chapter)==8 else 3.0
	if task.progress<duration or not wave.is_empty():
		return
	if int(task.round)==3:
		if task.zone=="lab" and int(task.chapter)==8 and int(task.marks)<2:
			task.failed = true
			game.hud.notify("只有处置两次正在疗伤的花医才算完成。")
			return
		task.done = true
		game.hud.notify("目标已完成，安全撤离即可结案。")
		game.save_game(false)
	else:
		_begin_wave(game,int(task.round)+1)

static func _hazard(game, delta: float, center: Vector2, radius: float, stripe: bool) -> void:
	var task: Dictionary = game.raid_forge
	task.cooling = float(task.cooling)-delta
	var danger: bool = absf(game.player_pos.x-center.x)<radius if stripe else game.player_pos.distance_to(center)<radius
	if float(task.cooling)>0.0 or not danger:
		return
	task.cooling = 1.6
	game._hurt_player(20.0,-1,"vest",0.0,center)

static func target_matches(game, enemy: Dictionary) -> bool:
	var task: Dictionary = game.raid_forge
	var spec := Chapters.entry(str(task.get("zone","")),int(task.get("chapter",0)))
	if task.get("failed",false) or spec.get("kind","") != "gun" or enemy.get("kind","") != "boss":
		return false
	var variant: String = spec.target
	if variant.is_empty():
		variant = Rooms.boss_id(task.zone,5)
	return str(enemy.get("boss_variant","")) == variant

static func note_mechanism(game, enemy: Dictionary, weapon_id: String) -> void:
	if not target_matches(game,enemy):
		return
	var task: Dictionary = game.raid_forge
	var spec := Chapters.entry(task.zone,int(task.chapter))
	if weapon_id != str(spec.gun) or float(task.get("next_mark",0.0))>float(game.raid_elapsed) or int(task.marks)>=int(spec.marks):
		return
	task.marks += 1
	task.next_mark = float(game.raid_elapsed)+3.0
	game.hud.notify("有效机关命中 %d / %d"%[task.marks,spec.marks])

static func damage(game, enemy: Dictionary, actual: float, sources: Dictionary, last_impact: bool, killed: bool) -> void:
	if actual<=0.0 or not target_matches(game,enemy):
		return
	var task: Dictionary = game.raid_forge
	var spec := Chapters.entry(task.zone,int(task.chapter))
	task.damage = float(task.damage)+actual
	var share := float(sources.get(spec.gun,0.0))
	task.own = float(task.own)+actual*share
	if killed and last_impact:
		task.done = share>=.5 and float(task.own)>=float(task.damage)*.8 and int(task.marks)>=int(spec.marks)
		task.failed = not task.done
		game.hud.notify("限枪挑战达成，安全撤离即可结案。" if task.done else "限枪挑战未达成：检查伤害占比、最后一击与机关命中。")

static func paint_defense(layer: Node2D, game) -> void:
	var task: Dictionary = game.raid_forge
	if task.is_empty() or not game.world.forge_room.is_empty() or int(task.round)==0 or task.done or task.failed:
		return
	var center: Vector2 = object_for(game.world,"forge_defense").get("pos",Vector2.ZERO)
	var round_number := int(task.round)
	var sign_value := -1.0 if int(task.control)==0 else 1.0
	var delta := Vector2(sign_value*72,42)
	match str(task.zone):
		"dam":
			var color := Color("8eb7b4")
			var extent := 35.0+float(round_number)*25.0 if int(task.chapter)==8 else 70.0
			for line in range(4):
				var line_y := center.y+extent*.15-line*11.0
				var width := sqrt(maxf(0.0,extent*extent-pow(line_y-center.y,2)))
				var ends := PackedVector2Array()
				for tick in range(9):
					var ratio := float(tick)/8.0
					ends.append(Vector2(center.x+lerpf(-width,width,ratio),line_y+sin(ratio*TAU*3.0+game.clock+line)*2.0))
				layer.draw_polyline(ends,Color(color,.40-float(line)*.05),2,true)
		"lab":
			for direction in [-1.0,1.0]:
				var anchor := center+Vector2(direction*104,50)
				for lane in range(3):
					var y := float(lane)*16
					var shift: float = fposmod(float(game.clock)*25.0+lane*7,28)
					var left := anchor+Vector2(direction*shift,y)
					layer.draw_line(left,left+Vector2(direction*24,-8),Color("94bcae",.35),2,true)
		"harbor":
			var x: float = center.x+74.0*(round_number-2) if int(task.chapter)==8 else (center+delta).x
			for lane in [-1.0,1.0]:
				var left := Vector2(x+lane*16,center.y-145)
				layer.draw_line(left,left+Vector2(0,290),Color("d0a36b",.45),2,true)
				for step in range(9):
					var spark := left+Vector2(lane*6,step*32+4)
					var ink := Color("f5d39a",.33+.30*sin(float(game.clock)*7.0+step))
					layer.draw_line(spark,spark+Vector2(-lane*8,8),ink,2,true)
		"hell":
			for lane in [-1.0,1.0]:
				var hue := Color("d69068",.46) if lane!=sign_value else Color("a3b8b1",.48)
				for segment in range(6):
					var at := center+Vector2(lane*(52+segment*10),72-segment*16)
					layer.draw_line(at,at+Vector2(lane*10,-16),hue,3,true)
		"heaven":
			var projector := center+Vector2(0,-146)
			var marker := center+delta*1.6
			var beam := PackedVector2Array([projector,marker-Vector2(32,0),marker+Vector2(32,0)])
			layer.draw_colored_polygon(beam,Color("beb0d5",.15))
			layer.draw_line(projector,marker,Color("f2dbab",.52),1.5,true)
