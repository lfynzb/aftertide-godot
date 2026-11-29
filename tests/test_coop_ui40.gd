extends SceneTree
## Isolated presentation/interaction contract test; network authority is tested separately.
class FixtureUI:
	extends CoopUI
	var data:Dictionary={"active":false,"phase":"offline","members":[]}
	var calls:Array=[]
	func read_snapshot()->Dictionary:return data.duplicate(true)
	func _call(method:String,args:Array=[])->void:
		calls.append({"method":method,"args":args.duplicate(true)})
		if method=="coop_set_ready":
			for member in data.get("members",[]):
				if int(member.id)==int(data.local_peer_id):member.ready=bool(args[0])
		elif method=="coop_set_destination":data.map_id=args[0];data.tier=args[1]
		elif method=="coop_leave":data={"active":false,"phase":"offline","members":[]};game.in_raid=false
		poll(1)
var game
var ui:FixtureUI
var checks:int=0
var failures:Array=[]
var captures:Array=[]
var native:bool
var output_dir:String="/tmp/homeward-coop-ui40"
func _initialize():
	var args=OS.get_cmdline_user_args()
	for i in args.size():
		if args[i]=="--output-dir" and i+1<args.size():output_dir=args[i+1]
		elif args[i].begins_with("--output-dir="):output_dir=args[i].trim_prefix("--output-dir=")
	native=DisplayServer.get_name()!="headless";call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures.append(label);push_error("COOP_UI40 "+label)
func frame():
	game.hud.refresh(.25)
	for i in range(4):await process_frame
func node(name:String):return game.hud.modal.find_child(name,true,false)
func click(name:String)->bool:
	var button=node(name)
	if not button is BaseButton or button.disabled:return false
	button.pressed.emit();return true
func page(tab:String="coop"):
	game.hud.base_ui.tab=tab
	if game.hud.panel_name!="base":game.hud.toggle_panel("base")
	else:game.hud.rebuild_current_panel()
	await frame()
func capture(name:String):
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	await frame()
	if game.hud.panel_name!="":
		var sheet=node("ModalSheet")
		if is_instance_valid(sheet):check(root.get_visible_rect().grow(1).encloses(sheet.get_global_rect()),name+" modal bounds "+str(root.size))
	if not native:return
	root.warp_mouse(Vector2(5,5));await create_timer(.08).timeout;await RenderingServer.frame_post_draw
	var path=output_dir+"/40_"+name+"_%dx%d.png"%[root.size.x,root.size.y];check(root.get_texture().get_image().save_png(path)==OK,"screenshot "+name);captures.append(path)
func assert_visible(control:Control,label:String):
	check(control.is_visible_in_tree(),label+" visible")
	check(root.get_visible_rect().grow(1).encloses(control.get_global_rect()),label+" fits viewport")
func room(host:bool=true)->Dictionary:
	return {"active":true,"phase":"lobby","is_host":host,"local_peer_id":1 if host else 2,"host_id":1,"transport":"direct","address":"192.168.1.20","port":27340,"room_code":"","join_secret":"fixture-secret-not-live","map_id":"dam","tier":"normal","can_start":host,"reason":"全员已就绪，可由房主开始。","members":[{"id":1,"name":"小舟","operator_id":"medic","ready":true,"health":92,"max_health":130,"ping_ms":0,"connected":true,"alive":true},{"id":2,"name":"回声","operator_id":"weichong","ready":true,"health":54,"max_health":110,"ping_ms":36,"connected":true,"alive":true},{"id":3,"name":"北岸","operator_id":"medic","ready":true,"health":100,"max_health":100,"ping_ms":72,"connected":true,"alive":true},{"id":4,"name":"守望","operator_id":"weichong","ready":true,"health":0,"max_health":150,"ping_ms":123,"connected":true,"alive":false}]}
func run():
	DirAccess.make_dir_recursive_absolute(output_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=output_dir+"/save_"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(game.save_directory_override);root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"合作UI隔离测试")=="","isolated profile created")
	game.hud.coop_ui.team_card.queue_free();game.hud.coop_ui.transition_card.queue_free();ui=FixtureUI.new();ui.setup(game.hud);game.hud.coop_ui=ui
	for dimensions in [Vector2i(1440,900),Vector2i(1280,800),Vector2i(1024,768)]:
		root.size=dimensions;ui.data={"active":false,"phase":"offline","members":[]};game.in_raid=false
		game.hud.base_ui.deploy_zone="";await page("deploy");check(node("CoopSolo")!=null and node("CoopCreateEntry")!=null and node("CoopJoinEntry")!=null,"map entry three actions");await capture("map_coop_entry")
		check(click("CoopCreateEntry"),"create room entry clickable");await frame();ui.intent="host";ui.draft.transport="direct";await page()
		check(node("CoopField_secret").secret,"secret input masked");await capture("create_direct")
		check(click("CoopConnect"),"host connect action");check(ui.calls.back().method=="coop_host" and ui.calls.back().args[0].transport=="direct","host contract forwarded")
		ui.intent="join";ui.draft.transport="relay";ui.draft.relay_url="relay.example.invalid";ui.draft.room_code="ABCD12";ui.draft.secret="fixture-secret";await page();await capture("join_relay")
		check(click("CoopConnect"),"relay join clickable");check(ui.calls.back().method=="coop_join" and ui.calls.back().args[0].room_code=="ABCD12","join settings retained")
		ui.data=room();await page();assert_visible(ui.rows[3].box,"fourth member");check(not ui.map_select.disabled and not ui.start_button.disabled,"host controls active");await capture("room_host")
		var map_index:int=RaidCatalog.maps().keys().find("hell");ui.map_select.select(map_index);ui.map_select.item_selected.emit(map_index);check(ui.calls.back().method=="coop_set_destination" and ui.data.map_id=="hell","host map contract");await frame()
		var identity:int=ui.rows[0].title.get_instance_id();ui.data.members[1].ping_ms=65;ui.poll(1);check(ui.rows[0].title.get_instance_id()==identity and "65 ms" in ui.rows[1].info.text,"ping refresh does not rebuild page")
		check(click("CoopMyLoadout"),"own loadout action");await frame();check(game.hud.base_ui.tab=="loadout" and not ui.data.members[0].ready,"loadout cancels ready");await page()
		check(click("CoopReady"),"ready button");check(ui.data.members[0].ready,"ready forwards own state")
		ui.data=room(false);await page();check(ui.map_select.disabled and ui.tier_select.disabled and not ui.start_button.visible,"guest cannot choose map or launch");await capture("room_guest")
		ui.data.phase="connecting";await page();check(ui.transition_card.visible and "连接中" in ui.transition_title.text,"connecting banner visible")
		ui.data.phase="loading";game.hud.base_ui.tab="shop";ui.poll(1);await frame()
		check(game.hud.base_ui.tab=="coop" and node("BaseNav_shop").disabled and node("BaseNav_loadout").disabled,"loading reroutes old shop and prevents preparation navigation")
		check(ui.ready_button.disabled and ui.gear_button.disabled and "加载" in ui.transition_title.text and "配装暂时锁定" in ui.room_reason.text,"loading controls disabled with clear status")
		assert_visible(ui.transition_card,"loading notice");await capture("loading")
		game.in_raid=true;ui.data.phase="raid";ui.data.members[2].connected=false;await page();check(ui.gear_button.disabled and ui.ready_button.disabled,"raid cannot change prep");check(node("BaseNav_shop").disabled and node("BaseNav_warehouse").disabled,"raid has no base trade navigation");await capture("room_in_raid")
		game.hud.close_panels();ui.poll(1);assert_visible(ui.team_card,"live teammate HUD");check(ui.team_rows[0].health.value==92 and "断线" in ui.team_rows[2].info.text,"HUD uses actual HP connection");await capture("team_hud")
		ui.data.phase="disconnected";ui.data.reconnect_remaining=42.6;ui.poll(1)
		check("43 秒" in ui.transition_title.text and "角色仍留在战场" in ui.transition_detail.text,"reconnection countdown and vulnerable body explained")
		var banner_id:int=ui.transition_card.get_instance_id();ui.data.reconnect_remaining=41.5;ui.poll(1);check(banner_id==ui.transition_card.get_instance_id() and "42 秒" in ui.transition_title.text,"countdown updates without rebuilding")
		assert_visible(ui.transition_card,"reconnect notice");await capture("reconnecting")
		ui.data.phase="settlement";ui.data.personal_settled=true;ui.data.members[1].status="extracted";ui.data.members[1].alive=false;ui.poll(1)
		check("已撤离" in ui.transition_title.text and "已保存" in ui.transition_detail.text,"personal extraction waiting status")
		check("已撤离" in ui.team_rows[1].info.text and not "阵亡" in ui.team_rows[1].info.text,"extracted member is not labelled dead")
		check(game.hud.panel_name=="" and ui.transition_card.mouse_filter==Control.MOUSE_FILTER_IGNORE,"transition notice is nonmodal and ignores input")
		assert_visible(ui.transition_card,"waiting notice");await capture("waiting_teammates")
		ui.request_leave();await frame();check("个人结算已保存" in ui.leave_dialog.dialog_text and ui.leave_dialog.get_cancel_button().has_focus(),"settled exit preserves receipt and defaults to waiting");ui.leave_dialog.hide()
		ui.data.personal_settled=false;ui.data.phase="raid";ui.data.error="结算写入失败，请重试。";ui.poll(1);check("保存个人结算" in ui.transition_title.text and "写入失败" in ui.transition_detail.text,"uncommitted receipt shows write status")
		ui.data.error="";ui.data.members[1].status="alive";ui.data.members[1].alive=true;ui.poll(1);check(not ui.transition_card.visible,"normal raid clears transition notice")
		game.hud.toggle_panel("pause");await frame();check(not ui.team_card.visible,"modal hides teammate HUD");check(game.hud.modal.find_children("*","Label",true,false).any(func(l):return "战场仍在继续" in l.text),"online pause warning");await capture("online_menu")
		var before:int=ui.calls.size();ui.request_leave();await frame();check(ui.leave_dialog.visible and ui.leave_dialog.get_cancel_button().has_focus(),"leave defaults cancel");check("随身物资" in ui.leave_dialog.dialog_text,"raid loss explained");ui.leave_dialog.get_cancel_button().pressed.emit();ui.leave_dialog.hide();check(ui.calls.size()==before,"cancel leave no transaction")
		ui.request_leave();await frame();ui.leave_dialog.confirmed.emit();ui.leave_dialog.hide();await frame();check(not ui.data.get("active",false) and not game.in_raid,"confirmed leave invoked");
	var result={"checks":checks,"failures":failures,"native":native,"scope":"real UI controls with isolated session-contract fixture; not a transport or live network validation","screenshots":captures,"formal_saves_touched":false,"output_dir":output_dir,"sizes":[[1440,900],[1280,800],[1024,768]]}
	var file=FileAccess.open(output_dir+"/coop-ui40-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
	print("COOP_UI40 ",checks," checks / ",failures.size()," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();ui=null;await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures.size()>0 else 0)
