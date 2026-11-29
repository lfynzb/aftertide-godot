extends SceneTree
## Actual main + local ENet room via real UI buttons. No raid launch, no remote server.
var game
var checks:int=0
var failures:Array=[]
var output_dir:String="/tmp/homeward-coop-main-ui40"
func _initialize():
	var args=OS.get_cmdline_user_args()
	for i in args.size():
		if args[i]=="--output-dir" and i+1<args.size():output_dir=args[i+1]
	call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("MAIN_UI40 "+label)
func frame():
	for i in range(5):
		game.coop.tick(.02);game.hud.refresh(.25);await process_frame
func node(name:String):return game.hud.modal.find_child(name,true,false)
func click(name:String)->bool:
	var button=node(name)
	if not button is BaseButton or button.disabled:return false
	button.pressed.emit();return true
func capture(name:String):
	if DisplayServer.get_name()=="headless":return
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	root.warp_mouse(Vector2(5,5));await create_timer(.12).timeout;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output_dir+"/40_actual_"+name+".png")
func run():
	DirAccess.make_dir_recursive_absolute(output_dir)
	var save_dir:String=output_dir+"/save_"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(save_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=save_dir;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"本机房主验收")=="","new isolated profile")
	check(game.save_path==game.profiles.path(1),"actual new career uses current fresh-generation path")
	var before:Dictionary=game.state.serialize();var credits:int=game.expedition.credits
	game.open_base_panel("deploy");await frame();check(click("CoopCreateEntry"),"map opens actual coop create");await frame()
	var form=game.hud.coop_ui;form.draft.transport="direct";form.draft.port=28000+OS.get_process_id()%10000;form.draft.secret="ui40-local-test-secret";game.hud.rebuild_current_panel();await frame()
	check(click("CoopConnect"),"real host connect clicked");await frame()
	var room:Dictionary=game.coop_snapshot();check(room.active and room.phase=="lobby" and room.is_host,"actual ENet room host reaches lobby")
	check(room.members.size()==1 and room.members[0].name=="本机房主验收","actual local member name")
	check(not room.can_start and not room.members[0].ready,"not ready by default")
	check(click("CoopReady"),"real ready control");await frame();check(game.coop_snapshot().members[0].ready and game.coop_snapshot().can_start,"root ready state changes")
	check(game.start_profile(2,false,"blocked").contains("合作") and game.rename_profile(1,"blocked").contains("合作"),"root profile guards while connected")
	root.size=Vector2i(1280,800);await frame();await capture("host_ready")
	check(click("CoopMyLoadout"),"actual loadout button");await frame();check(game.hud.base_ui.tab=="loadout" and not game.coop_snapshot().members[0].ready,"actual loadout cancels ready")
	game.open_base_panel("coop");await frame();check(click("CoopLeave"),"actual leave button");await frame();check(not game.coop_snapshot().active,"actual transport closed")
	check(game.expedition.credits==credits and game.state.serialize()==before,"room only flow does not charge or replace gear")
	check(game.profile_slots().size()==3,"all three career slots still available")
	check(game.start_profile(2,false,"二号独立旅程")=="","second slot available after leave");check(game.save_path==game.profiles.path(2),"second slot stays isolated")
	check(game.start_profile(1,true)=="" and game.profile_name=="本机房主验收","first slot resumes after leave")
	var previous_state=game.state;var replacement=SurvivalState.new();replacement.deserialize(game.state.serialize(),"extraction");game.state=replacement;game._bind_state_ui()
	check(game.hud.state==replacement and game.hud.base_ui.state==replacement and game.hud.base_ui.skin_ui.state==replacement and game.hud.base_ui.gunsmith_ui.state==replacement,"all UI state references rebound")
	game.state=previous_state;game._bind_state_ui()
	var result={"checks":checks,"failures":failures,"scope":"actual main UI + one local ENet host; no raid, remote client or public relay claimed","native":DisplayServer.get_name()!="headless","formal_saves_touched":false,"directory":save_dir}
	var f=FileAccess.open(output_dir+"/coop-main-ui40-results.json",FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close();print("COOP_MAIN_UI40 ",checks," checks / ",failures.size()," failures")
	game.coop.leave()
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures.size()>0 else 0)
