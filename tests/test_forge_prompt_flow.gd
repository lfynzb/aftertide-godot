extends SceneTree

const Chapters := preload("res://scripts/forge_chapters.gd")
const Rooms := preload("res://scripts/forge_rooms.gd")

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func dossier_labels(page: Node) -> Array[String]:
	var texts: Array[String] = []
	for label: Label in page.find_children("*","Label",true,false):
		var line := label.text.strip_edges()
		if not line.is_empty():texts.append(line)
	return texts

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-mission-prompts-%d"%OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.start_profile(1,false,"0.6 任务提示验收").is_empty(),"temporary profile")
	var hud=game.hud
	var ui=hud.base_ui
	hud.close_panels()
	hud.refresh(5)
	hud.notify("领取待入库奖励")
	hud.notify("查看下一章")
	hud.notify("领取待入库奖励")
	var repeats: Array=hud.notifications.filter(func(entry):return entry.text=="领取待入库奖励")
	check(repeats.size()==1,"one visible copy even after a different toast intervenes")
	hud.refresh(5)
	hud.notify("领取待入库奖励")
	check(hud.notifications.size()==1,"later action can show feedback again after expiry")
	for region: String in Chapters.ZONES:
		game.expedition.no_return_map_ranks[region]=10
		for number in range(1,11):
			ui.forge_ui.zone=region
			ui.forge_ui.chapter=number
			var page:=VBoxContainer.new()
			root.add_child(page)
			ui.forge_ui.archive(page,ui)
			var labels:=dossier_labels(page)
			var seen:={}
			for item in labels:seen[item]=true
			check(labels.size()==seen.size(),"%s chapter %d shows each dossier line once"%[region,number])
			page.free()
	game.expedition.credits=20000000
	check(game.select_forge_chapter("dam",1),"select puzzle")
	game.deploy_raid("dam","no_return",1)
	var first: Dictionary=game.world.get_object("dam_forge_clue_0")
	check(game.quest_target().pos==first.pos,"raid map points to the unread evidence before extraction")
	for index in range(3):
		var clue: Dictionary=game.world.get_object("dam_forge_clue_"+str(index))
		game.player_pos=clue.pos
		game._update_interaction()
		check(str(clue.name) in game.interaction_hint,"interaction hint names the object E will open")
		game._interact()
		hud.close_panels()
		game._update_interaction()
		check("重读" in game.interaction_hint,"read evidence has a separate interaction caption")
		game._interact()
		check(game.forge_task_view().clues.size()==index+1,"rereading evidence leaves one entry per note")
		hud.close_panels()
	var terminal: Dictionary=game.world.get_object("dam_forge_terminal")
	check(game.quest_target().pos==terminal.pos,"complete evidence points to the keypad")
	game.player_pos=terminal.pos
	game._interact()
	var field:=hud.modal.find_child("ForgeCode",true,false) as LineEdit
	check(is_instance_valid(field),"keypad available")
	if is_instance_valid(field):
		var previous_sheet: Control=hud.modal
		field.text_submitted.emit(game.raid_forge.puzzle.answer)
		field.text_submitted.emit(game.raid_forge.puzzle.answer)
		hud.refresh(.25)
		check(game.raid_forge.done and not game.forge_task_view().can_submit,"double submit ends the task once")
		check(not previous_sheet.visible,"old and new journal presentations never overlap")
		var completed:=str(game.forge_task_view().objective)
		var messages:=dossier_labels(hud.modal)
		check(messages.count(completed)==1 and not str(hud.status_text).contains("口令正确"),"one completion directive in the journal")
		check(hud.modal.find_child("ForgeCode",true,false)==null,"completed keypad removed")
		hud.close_panels()
		check(game.save_game(false) and game.load_game(),"resume saved after puzzle")
		game.hud.open_forge_evidence()
		check(dossier_labels(hud.modal).count(completed)==1 and hud.modal.find_child("ForgeCode",true,false)==null,"read-only result on reopen after load")
		check(game.quest_target().pos!=terminal.pos,"completed terminal no longer a map objective")
	hud.close_panels()
	game.raid_relay_active=true
	game.player_pos=game.extraction_point
	game._interact()
	game._tick_raid(5.1)
	game.expedition.forge_progress.dam=4
	check(game.select_forge_chapter("dam",5),"select boss chapter")
	game.deploy_raid("dam","no_return",5)
	var room:=Rooms.room_id("dam",5)
	var entrance: Dictionary=game.world.get_object(room+"_entrance")
	if entrance.is_empty():
		push_error("missing mission room entrance")
		quit(1)
		return
	game.player_pos=entrance.pos
	game._interact()
	var boss: Dictionary=game._forge_room_boss(room)
	if boss.is_empty():
		push_error("missing mission room boss")
		quit(1)
		return
	check(game.quest_target().pos==boss.pos,"live room target")
	for phase in range(2):
		if boss.health>0:
			boss.boss_rebirth=0.0
			game._hit_enemy(boss,boss.max_health*10000,6)
	hud.refresh(.3)
	check(game.raid_forge.done and hud.mission_detail.text.contains("南门") and not hud.mission_label.text.contains("返回"),"room HUD displays one return instruction")
	check(game.quest_target().get("type","")=="forge_return","defeated guardian points to the return door")
	game.audio.set_process(false)
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.25,true,false,true).timeout
	print("FORGE_PROMPTS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
