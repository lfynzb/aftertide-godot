class_name CoopUI
extends RefCounted
## Presentation only. CoopSession owns authority, connections and raid transactions.
var hud
var game:Node
var draft:Dictionary={"transport":"direct","address":"127.0.0.1","port":27340,"relay_url":"","room_code":"","secret":"","name":""}
var intent:String="host"
var snapshot:Dictionary={}
var rows:Array=[]
var team_rows:Array=[]
var team_card:PanelContainer
var team_title:Label
var room_status:Label
var room_address:Label
var room_reason:Label
var ready_button:Button
var start_button:Button
var gear_button:Button
var map_select:OptionButton
var tier_select:OptionButton
var _elapsed:float=0.0
var _view_key:String=""
var leave_dialog:ConfirmationDialog
var transition_card:PanelContainer
var transition_title:Label
var transition_detail:Label

func setup(owner_hud)->void:
	hud=owner_hud;game=hud.game
	team_card=PanelContainer.new();team_card.name="CoopTeamHUD";team_card.position=Vector2(22,139);team_card.custom_minimum_size.x=314
	team_card.add_theme_stylebox_override("panel",hud._style(Color(0.035,0.055,0.09,0.94),hud.LINE,9));team_card.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.canvas.add_child(team_card)
	var col=hud._vbox(team_card,5);team_title=hud._label("小队 / 4",12,hud.MINT);col.add_child(team_title)
	for i in range(4):team_rows.append(_member_row(col,true,i))
	team_card.visible=false
	transition_card=PanelContainer.new();transition_card.name="CoopTransitionHUD";transition_card.z_index=80;transition_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	transition_card.add_theme_stylebox_override("panel",hud._style(Color(0.035,0.055,0.09,0.97),hud.ORANGE,10));hud.canvas.add_child(transition_card)
	var notice=hud._vbox(transition_card,5);notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
	transition_title=hud._label("",18,hud.ORANGE);transition_title.name="CoopTransitionTitle";notice.add_child(transition_title)
	transition_detail=hud._paragraph("",13,hud.PAPER);transition_detail.name="CoopTransitionDetail";notice.add_child(transition_detail)
	transition_card.visible=false

func read_snapshot()->Dictionary:
	if game.has_method("coop_snapshot"):return game.coop_snapshot()
	return {"active":false,"phase":"offline","members":[]}

func active()->bool:return available() and bool(read_snapshot().get("active",false))
func available()->bool:return bool(game.coop_available()) if game.has_method("coop_available") else bool(ProjectSettings.get_setting("gameplay/multiplayer_enabled",false))
func _result(value)->void:
	var message:String=str(value.get("message","")) if value is Dictionary else str(value) if value is String else ""
	if not message.is_empty():hud.notify(message)
	poll(1.0)
func _call(method:String,args:Array=[])->void:
	if not game.has_method(method):hud.notify("合作功能尚未初始化。");return
	_result(game.callv(method,args))
func open(next_intent:String="host")->void:
	if not available():hud.notify("多人合作暂时维护，请使用单人行动。");return
	intent=next_intent;hud.base_ui.navigate("coop")
func deployment_bar(parent:Node)->void:
	var row=hud._hbox(parent,8)
	row.add_child(hud._label("行动方式",13,hud.MUTED))
	var solo=hud._button("单人行动",func():hud.base_ui.navigate("deploy"),true);solo.name="CoopSolo";row.add_child(solo)
	var host=hud._button("创建 2–4 人房间",func():open("host"));host.name="CoopCreateEntry";row.add_child(host)
	var join=hud._button("加入房间",func():open("join"));join.name="CoopJoinEntry";row.add_child(join)
	if not available():
		host.disabled=true;join.disabled=true;host.text="多人合作 · 暂时维护";join.text="加入房间 · 暂停"
		host.tooltip_text="本次更新暂时关闭多人，单人地图正常开放。";join.tooltip_text=host.tooltip_text

func render(parent:Node)->void:
	snapshot=read_snapshot();_view_key=_key(snapshot);rows.clear()
	if not available():
		parent.add_child(hud._label("多人合作暂时维护",24,hud.ORANGE))
		parent.add_child(hud._paragraph("本次更新先关闭创建、加入和匹配房间。单人搜打撤、配装、仓库与强化正常开放，现有旅程继续保留。",16,hud.PAPER))
		var back=hud._button("前往单人地图选择",func():hud.base_ui.navigate("deploy"),true);back.name="CoopBackSolo";parent.add_child(back)
		return
	if draft.name=="":draft.name=str(game.profile_name).left(24)
	if snapshot.get("active",false) or snapshot.get("phase","") in ["connecting","loading","disconnected"]:_room(parent)
	else:_connection_form(parent)

func _connection_form(parent:Node)->void:
	parent.add_child(hud._paragraph("最多 4 人合作 · 各自使用自己的角色、仓库和配装；房主选择战场并统一出击。",15,hud.PAPER))
	var tabs=hud._hbox(parent,8)
	for pair in [["创建房间","host"],["加入房间","join"]]:
		var mode:String=pair[1];var b=hud._button(pair[0],func():intent=mode;hud.rebuild_current_panel(),intent==mode);b.name="CoopIntent_"+mode;tabs.add_child(b)
	var columns=hud._hbox(parent,24);var form=hud._vbox(columns,12);form.custom_minimum_size.x=510;form.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_field(form,"队员名称","name",false,24)
	var transport=hud._hbox(form,8)
	for pair in [["直连 / 局域网","direct"],["中继 / 房间码","relay"]]:
		var mode:String=pair[1];var b=hud._button(pair[0],func():draft.transport=mode;hud.rebuild_current_panel(),draft.transport==mode);b.name="CoopTransport_"+mode;transport.add_child(b)
	if draft.transport=="direct":
		if intent=="join":_field(form,"房主地址","address",false,253)
	else:
		_field(form,"中继服务器","relay_url",false,253)
		if intent=="join":_field(form,"房间码","room_code",false,32)
	var port_row=hud._hbox(form,12);var title=hud._label("连接端口",14,hud.MUTED);title.custom_minimum_size.x=112;port_row.add_child(title)
	var port=SpinBox.new();port.name="CoopPort";port.min_value=1024;port.max_value=65535;port.value=float(draft.port);port.custom_minimum_size=Vector2(180,36);port.value_changed.connect(func(value):draft.port=int(value));port_row.add_child(port)
	_field(form,"房间密钥","secret",true,128)
	form.add_child(hud._paragraph("留空会生成随机密钥；仅分享给队友。" if intent=="host" else "向房主索取密钥；房间码与密钥需要分别填写。",12,hud.MUTED))
	var create=hud._button("创建房间 →" if intent=="host" else "连接房间 →",_connect_room,true);create.name="CoopConnect";create.custom_minimum_size.y=44;form.add_child(create)
	var note=hud._vbox(columns,12);note.custom_minimum_size.x=350;note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	note.add_child(hud._label("共同出发，各自整备",23,hud.ORANGE))
	note.add_child(hud._paragraph("01  创建或加入房间\n02  回大厅选择自己的装备与角色\n03  每位队员就绪\n04  房主统一选择地图和档位，开始行动",16,hud.PAPER))
	note.add_child(hud._paragraph("直连需要队员能访问房主的地址和端口。中继需要先部署服务器，再填写其地址；本版本未内置在线公共中继，也尚未接入 Steam 好友或邀请。",14,hud.MUTED))
	note.add_child(hud._paragraph("进入联机行动后，打开背包、设置或组队菜单不会暂停战场。请先找安全的位置。",14,hud.ORANGE))
	var back=hud._button("返回单人地图选择",func():hud.base_ui.navigate("deploy"));back.name="CoopBackSolo";note.add_child(back)

func _field(parent:Node,title:String,key:String,secret:bool=false,limit:int=128)->void:
	var row=hud._hbox(parent,12);var label=hud._label(title,14,hud.MUTED);label.custom_minimum_size.x=112;row.add_child(label)
	var input=LineEdit.new();input.name="CoopField_"+key;input.text=str(draft.get(key,""));input.secret=secret;input.max_length=limit;input.custom_minimum_size=Vector2(280,36);input.size_flags_horizontal=Control.SIZE_EXPAND_FILL;input.text_changed.connect(func(text):draft[key]=text);row.add_child(input)
	if key=="relay_url":input.placeholder_text="中继域名或 IP，不含协议与端口"
	if key=="secret" and intent=="host":input.placeholder_text="留空自动生成"

func _connect_room()->void:
	if not available():hud.notify("多人合作暂时维护，请使用单人行动。");return
	var settings:Dictionary=draft.duplicate(true);settings.name=str(settings.name).strip_edges();settings.operator_id=str(game.operators.selected_id)
	if settings.transport=="relay":settings.address=str(settings.relay_url).strip_edges()
	if settings.name.is_empty():hud.notify("请填写队员名称。");return
	if settings.transport=="relay" and str(settings.relay_url).strip_edges().is_empty():hud.notify("请填写已部署的中继服务器地址。");return
	if intent=="join" and str(settings.secret).strip_edges().is_empty():hud.notify("请填写房主分享的房间密钥。");return
	_call("coop_host" if intent=="host" else "coop_join",[settings]);hud.rebuild_current_panel()

func _member_row(parent:Node,compact:bool,index:int)->Dictionary:
	var box=hud._vbox(parent,3 if compact else 5);box.name=("CoopHUDMember_" if compact else "CoopMember_")+str(index)
	var line=hud._hbox(box,8);var title=hud._label("空位 / 等待队员",12 if compact else 16,hud.MUTED);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.clip_text=true;line.add_child(title)
	var info=hud._label("",11 if compact else 13,hud.MINT);line.add_child(info)
	var health=ProgressBar.new();health.show_percentage=false;health.custom_minimum_size=Vector2(0,4 if compact else 6);health.max_value=100;health.value=100;health.add_theme_stylebox_override("background",hud._style(hud.LINE,hud.LINE,0));health.add_theme_stylebox_override("fill",hud._style(hud.MINT,hud.MINT,0));box.add_child(health)
	if not compact:box.custom_minimum_size.y=58
	return {"box":box,"title":title,"info":info,"health":health}

func _room(parent:Node)->void:
	room_status=hud._label("",18,hud.ORANGE);room_status.name="CoopRoomStatus";parent.add_child(room_status)
	var columns=hud._hbox(parent,22);var roster=hud._vbox(columns,12);roster.custom_minimum_size.x=480;roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in range(4):rows.append(_member_row(roster,false,i))
	room_address=hud._paragraph("",13,hud.MUTED);room_address.name="CoopRoomAddress";roster.add_child(room_address)
	var copy=hud._button("复制邀请信息（含密钥）",_copy_invite);copy.name="CoopCopyInvite";copy.disabled=not bool(snapshot.get("active",false));roster.add_child(copy)
	var plans=hud._vbox(columns,12);plans.custom_minimum_size.x=360;plans.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	plans.add_child(hud._label("本次共同目标",22,hud.PAPER))
	map_select=OptionButton.new();map_select.name="CoopMap";map_select.custom_minimum_size.y=38;plans.add_child(map_select)
	for key in RaidCatalog.maps():map_select.add_item(str(RaidCatalog.maps()[key].name));map_select.set_item_metadata(map_select.item_count-1,key)
	var zone:String=str(snapshot.get("map_id","dam"));
	if not RaidCatalog.maps().has(zone):zone="dam"
	_select_metadata(map_select,zone)
	tier_select=OptionButton.new();tier_select.name="CoopTier";tier_select.custom_minimum_size.y=38;plans.add_child(tier_select);_fill_tiers(zone,str(snapshot.get("tier","normal")))
	map_select.item_selected.connect(func(index):
		var map:String=str(map_select.get_item_metadata(index));_call("coop_set_destination",[map,str(RaidCatalog.available_tiers(map)[0])]))
	tier_select.item_selected.connect(func(index):_call("coop_set_destination",[str(map_select.get_item_metadata(map_select.selected)),str(tier_select.get_item_metadata(index))]))
	room_reason=hud._paragraph("",13,hud.ORANGE);room_reason.name="CoopStartReason";plans.add_child(room_reason)
	gear_button=hud._button("回到我的配装",func():_call("coop_set_ready",[false]);hud.base_ui.navigate("loadout"));gear_button.name="CoopMyLoadout";plans.add_child(gear_button)
	ready_button=hud._button("准备就绪",_toggle_ready,true);ready_button.name="CoopReady";plans.add_child(ready_button)
	start_button=hud._button("房主统一开始行动",func():_call("coop_start_raid"),true);start_button.name="CoopStart";start_button.custom_minimum_size.y=44;plans.add_child(start_button)
	plans.add_child(hud._paragraph("仓库、商店与成长属于各自存档。配装变更后需重新就绪。行动中菜单不会暂停其他玩家。",12,hud.MUTED))
	var leave=hud._button("离开房间",request_leave);leave.name="CoopLeave";plans.add_child(leave)
	_update_room()

func _select_metadata(select:OptionButton,key:String)->void:
	for index in select.item_count:
		if str(select.get_item_metadata(index))==key:select.select(index);return
func _fill_tiers(zone:String,current:String)->void:
	tier_select.clear()
	if not RaidCatalog.maps().has(zone):zone="dam"
	for key in RaidCatalog.available_tiers(zone):tier_select.add_item(str(RaidCatalog.tiers()[key].name));tier_select.set_item_metadata(tier_select.item_count-1,key)
	_select_metadata(tier_select,current)
func _self()->Dictionary:
	for member in snapshot.get("members",[]):
		if int(member.get("id",0))==int(snapshot.get("local_peer_id",-1)):return member
	return {}
func _toggle_ready()->void:_call("coop_set_ready",[not bool(_self().get("ready",false))])
func _copy_invite()->void:
	snapshot=read_snapshot()
	var text:String="中继：%s\n端口：%s\n房间码：%s"%[snapshot.get("relay_url",snapshot.get("address","")),snapshot.get("port",27340),snapshot.get("room_code","")] if snapshot.get("transport","")=="relay" else "房主地址：%s\n端口：%s"%[snapshot.get("address",""),snapshot.get("port",27340)]
	text+="\n房间密钥："+str(snapshot.get("join_secret",""));DisplayServer.clipboard_set(text);hud.notify("已复制邀请信息，仅分享给队友。")
func request_leave()->void:
	snapshot=read_snapshot()
	if not game.in_raid:_leave();return
	if is_instance_valid(leave_dialog):leave_dialog.queue_free()
	var settled:bool=bool(snapshot.get("personal_settled",false))
	leave_dialog=ConfirmationDialog.new();leave_dialog.name="CoopLeaveConfirmation";leave_dialog.title="确认离开行动";leave_dialog.dialog_text=("你的个人结算已保存。离开不会取消或重复发放已确认的带出物资。" if settled else "现在离开会失去本局随身物资，视为未撤离。基地仓库保留。")+("\n你是房主，离开还会结束整个房间的行动。" if snapshot.get("is_host",false) else "")
	leave_dialog.ok_button_text="离开房间" if settled else "离开并承担损失";leave_dialog.cancel_button_text="留下等待队友" if settled else "留下继续行动";hud.canvas.add_child(leave_dialog);leave_dialog.confirmed.connect(_leave);leave_dialog.popup_centered(Vector2i(540,220));leave_dialog.get_cancel_button().grab_focus()
func _leave()->void:
	_call("coop_leave");hud.close_panels()
	if not game.in_raid:game.open_base_panel("coop")

func _key(data:Dictionary)->String:return str([data.get("active",false),data.get("phase","offline"),data.get("is_host",false)])
func preparation_locked()->bool:
	return available() and str(read_snapshot().get("phase","offline")) in ["connecting","loading","disconnected","settlement"]

func _update_transition()->void:
	var phase:String=str(snapshot.get("phase","offline"));var title:String="";var detail:String=""
	match phase:
		"connecting":title="连接中";detail="正在验证房间与队员信息，请等待连接完成。"
		"loading":title="正在加载共同战场";detail="正在同步地图与各自配装；全员完成后统一进入行动。"
		"disconnected":
			var seconds:int=maxi(0,int(ceil(float(snapshot.get("reconnect_remaining",0)))))
			title="正在重连 · 剩余 %d 秒"%seconds if seconds>0 else "连接中断 · 正在恢复连接"
			detail="角色仍留在战场，可能受到伤害。请保持游戏运行。"
		"settlement":
			var extracted:bool=str(_self().get("status",""))=="extracted"
			title="已撤离 · 等待队友" if extracted else "本次个人行动结束 · 等待队友"
			detail="个人结算已保存；其余队员仍在行动，全员结束后一起返回结算。" if snapshot.get("personal_settled",false) else "正在确认个人结算；请保持连接，队友仍在行动。"
		"raid":
			if str(_self().get("status","")) in ["extracted","dead"]:
				title="正在保存个人结算"
				detail=str(snapshot.get("error","")) if not str(snapshot.get("error","")).is_empty() else "正在等待结算确认，请保持连接。队友仍可继续行动。"
	transition_card.visible=not title.is_empty()
	if not transition_card.visible:return
	var view:Vector2=hud.canvas.get_viewport_rect().size;var width:float=minf(560,view.x-44)
	transition_card.position=Vector2((view.x-width)*.5,12 if hud.panel_name!="" else 82)
	transition_card.custom_minimum_size=Vector2(width,0);transition_card.size.x=width
	transition_title.text=title;transition_detail.text=detail
	# This is an informational CanvasItem, never a modal or pause source.

func poll(delta:float)->void:
	if not available():
		team_card.visible=false;transition_card.visible=false
		return
	_elapsed+=delta
	if _elapsed<.2:return
	_elapsed=0;snapshot=read_snapshot()
	_update_transition()
	team_card.visible=bool(snapshot.get("active",false)) and game.in_raid and hud.panel_name==""
	if team_card.visible:
		team_title.text="小队 %d / 4 · %s"%[snapshot.get("members",[]).size(),{"raid":"合作行动","settlement":"等待队友","disconnected":"重连中","loading":"加载中"}.get(str(snapshot.get("phase","")),"连接中")]
		_update_members(team_rows,true)
	if hud.panel_name=="base" and preparation_locked() and hud.base_ui.tab!="coop":
		hud.base_ui.tab="coop";hud.rebuild_current_panel()
	if hud.panel_name=="base" and hud.base_ui.tab in ["coop","deploy","launch"]:
		if _key(snapshot)!=_view_key:hud.rebuild_current_panel();_view_key=_key(snapshot)
		else:_update_room()
func _update_members(controls:Array,compact:bool)->void:
	var members:Array=snapshot.get("members",[])
	for index in controls.size():
		var row:Dictionary=controls[index];var occupied:bool=index<members.size();row.box.visible=occupied or not compact
		if not occupied:row.title.text="%02d  空位 / 等待队员"%[index+1];row.info.text="";row.health.visible=false;continue
		var member:Dictionary=members[index];var connected:bool=bool(member.get("connected",true));var ping:int=int(member.get("ping_ms",-1))
		var role:String="医生" if member.get("operator_id","medic")=="medic" else "威虫"
		var badge:String=" · 我" if int(member.get("id",0))==int(snapshot.get("local_peer_id",-1)) else ""
		if int(member.get("id",0))==int(snapshot.get("host_id",1)):badge+=" · 房主"
		row.title.text=str(member.get("name","队员"))+badge+" / "+role
		var status:String=str(member.get("status",""))
		row.info.text=("已撤离" if status=="extracted" else "阵亡" if status=="dead" else "断线" if not connected else "阵亡" if not member.get("alive",true) else "就绪" if member.get("ready",false) and not game.in_raid else "整备" if not game.in_raid else "%d/%d"%[int(member.get("health",100)),int(member.get("max_health",100))])+" · "+("— ms" if ping<0 else "%d ms"%ping)
		row.info.modulate=Color("df8b7e") if not connected else Color.WHITE
		row.health.visible=game.in_raid;row.health.max_value=maxf(1,float(member.get("max_health",100)));row.health.value=float(member.get("health",100))
func _update_room()->void:
	if not is_instance_valid(room_status) or hud.base_ui.tab not in ["coop","deploy","launch"]:return
	var phase:String=str(snapshot.get("phase","offline"));var host:bool=bool(snapshot.get("is_host",false));var lobby:bool=phase=="lobby"
	room_status.text={"connecting":"正在连接房间…","lobby":"合作房间 · 等待全员就绪","loading":"全员正在加载战场…","raid":"行动进行中 · 菜单不会暂停战场","settlement":"个人行动结束 · 等待队友","disconnected":"连接中断 · 正在重连"}.get(phase,"合作组队")
	_update_members(rows,false)
	room_address.text=("中继 %s:%s  /  房间 %s"%[snapshot.get("relay_url",snapshot.get("address","")),snapshot.get("port",27340),snapshot.get("room_code","…")] if snapshot.get("transport","")=="relay" else "直连 %s:%s"%[snapshot.get("address",""),snapshot.get("port",27340)])+"\n密钥仅通过‘复制邀请信息’分享。"
	room_reason.text=str(snapshot.get("error","")) if not str(snapshot.get("error","")).is_empty() else str({"connecting":"正在验证连接，请稍候。","loading":"正在同步共同战场，配装暂时锁定。","settlement":"等待其余队员结束行动后统一返回。","disconnected":"正在恢复连接；角色仍留在战场。"}.get(phase,snapshot.get("reason","等待队员就绪。")))
	map_select.disabled=not host or not lobby;tier_select.disabled=not host or not lobby
	var zone:String=str(snapshot.get("map_id","dam"));
	if not RaidCatalog.maps().has(zone):zone="dam"
	_select_metadata(map_select,zone)
	if tier_select.item_count==0 or str(tier_select.get_item_metadata(0))!=str(RaidCatalog.available_tiers(zone)[0]):_fill_tiers(zone,str(snapshot.get("tier","normal")))
	_select_metadata(tier_select,str(snapshot.get("tier","normal")))
	gear_button.disabled=not lobby
	ready_button.disabled=not lobby;ready_button.text="取消就绪" if _self().get("ready",false) else "准备就绪"
	start_button.visible=host;start_button.disabled=not bool(snapshot.get("can_start",false)) or not lobby
