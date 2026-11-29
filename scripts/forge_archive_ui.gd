extends RefCounted

const UI := preload("res://scripts/lighthouse_ui.gd")
const Chapters := preload("res://scripts/forge_chapters.gd")
const Visual := preload("res://scripts/deployment_visual.gd")
const Art := preload("res://scripts/forge_ui_art.gd")
const Rooms := preload("res://scripts/forge_rooms.gd")
const PARCHMENT := Color("e5d7b5")
const INK := Color("263a37")
const RUST := Color("8a412d")
const MEDIUM_INK := Color("545949")
const FORMAT := {"puzzle":"证物比对","gun":"指定枪械","defense":"据点防守","boss":"首领追缉"}

var zone := "dam"
var chapter := 1
var practice_zone := "dam"

func practice_rooms(parent: Control, ui) -> void:
	if not ui.game.test_sandbox_active():return
	var hud=ui.hud
	ui._section(parent,"","任务首领直达")
	var maps:HBoxContainer=hud._hbox(parent,8)
	for id:String in Rooms.ZONES:
		var selected:=id==practice_zone
		var map_button:=UI.button(hud,RaidCatalog.maps()[id].name,_choose_practice_zone.bind(ui,id),selected)
		map_button.name="PracticeMap_"+id
		map_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		maps.add_child(map_button)
		if selected:map_button.grab_focus.call_deferred()
	var rooms:HBoxContainer=hud._hbox(parent,12)
	for number:int in [5,10]:
		var id:=Rooms.room_id(practice_zone,number)
		var spec:Array=Rooms.ROOMS[id]
		var panel:=PanelContainer.new()
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel",UI.panel_style(UI.PANEL,Color(spec[4]),12))
		rooms.add_child(panel)
		var card:VBoxContainer=hud._vbox(panel,8)
		var stage:=Control.new()
		stage.custom_minimum_size.y=clampf(parent.get_viewport_rect().size.y*.32,128,295)
		stage.clip_contents=true
		card.add_child(stage)
		var backdrop:=Visual.art(stage,practice_zone)
		backdrop.modulate=Color(.36,.42,.43)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var art:=AtlasTexture.new()
		art.atlas=Rooms.FIGURES
		art.region=Rooms.guardian_frame(id)
		art.filter_clip=true
		var portrait:=TextureRect.new()
		portrait.texture=art
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stage.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_child(hud._label("无人生还 %d 档   ·   %s"%[number,spec[1]],13,UI.MUTED))
		card.add_child(UI.heading(hud._label(spec[0],23,UI.PAPER)))
		var notes:Label=hud._paragraph(Rooms.FIELD_NOTES[id][1],15,UI.PAPER)
		notes.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.add_child(notes)
		var enter:=UI.button(hud,"进入外室   →" if number==5 else "进入内室   →",_enter_practice.bind(ui,practice_zone,number),true)
		enter.name="EnterPractice_"+id
		enter.accessibility_name="进入"+str(spec[0])+"首领房"
		card.add_child(enter)
	parent.add_child(hud._paragraph("沿用当前体验服配装。从南门离开或结束练习，即可重新选择首领，弹药和物品恢复到入场时的状态。",14,UI.MUTED))

func _choose_practice_zone(ui,id:String)->void:
	if practice_zone!=id:
		practice_zone=id
		ui.hud.rebuild_current_panel()

func _enter_practice(ui,id:String,number:int)->void:
	var error:String=ui.game.start_test_forge_room(id,number)
	if not error.is_empty():ui.hud.notify(error)

func focus(ui, district: String, number := 0) -> void:
	zone = district
	var data: Dictionary = ui.game.forge_map_view(zone)
	chapter = clampi(number if number > 0 else int(data.get("completed", 0)) + 1, 1, 10)
	ui.navigate("forge_tasks")

func _choose(ui, number: int) -> void:
	chapter = number
	ui.hud.rebuild_current_panel()

func _folio(parent: Control, hud) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_style(PARCHMENT, Color("a99268"), 14))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return hud._vbox(panel, 7)

func archive(parent: Control, ui) -> void:
	var hud = ui.hud
	var data: Dictionary = ui.game.forge_map_view(zone)
	if data.is_empty(): return
	var wide: bool = hud._workspace_content_size().x >= 920
	var body:BoxContainer=hud._hbox(parent,14) if wide else hud._vbox(parent,8)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var index_panel:PanelContainer=ui._card(body)
	var index_col:VBoxContainer=hud._vbox(index_panel,6)
	var zone_tabs:BoxContainer=hud._vbox(index_col,5) if wide else hud._hbox(index_col,4)
	if wide:
		index_panel.custom_minimum_size.x=196
		index_col.add_child(hud._paragraph("结案 %d / 10"%int(data.completed),14,UI.MUTED))
	for id:String in Chapters.ZONES:
		var b:=UI.button(hud,str(RaidCatalog.maps()[id].name),focus.bind(ui,id),id==zone)
		b.name="ForgeFolio_"+id
		b.tooltip_text=str(RaidCatalog.maps()[id].name)
		if not wide:
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.clip_text=true
		zone_tabs.add_child(b)
	var book: VBoxContainer=_folio(body,hud)
	var chapter_bar:=HFlowContainer.new()
	chapter_bar.add_theme_constant_override("h_separation",4)
	book.add_child(chapter_bar)
	for item: Dictionary in data.chapters:
		var b:=UI.button(hud,str(item.chapter),_choose.bind(ui,int(item.chapter)),chapter==item.chapter)
		b.name="ForgeChapter_%d"%int(item.chapter)
		b.custom_minimum_size=Vector2(32,29)
		b.tooltip_text=_chapter_title(item)
		chapter_bar.add_child(b)
	var content: VBoxContainer = hud._scroll(book,0)
	var row: Dictionary = data.chapters[clampi(chapter-1,0,data.chapters.size()-1)]
	var scene:=Control.new()
	scene.custom_minimum_size.y = clampf(hud._workspace_content_size().y*.34,135,284)
	scene.clip_contents=true
	content.add_child(scene)
	var photo:=Visual.art(scene,zone)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate:=PanelContainer.new()
	plate.add_theme_stylebox_override("panel",UI.panel_style(Color("172a2be8"),Art.PALETTE[zone],5))
	scene.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	plate.grow_vertical=Control.GROW_DIRECTION_BEGIN
	plate.add_child(hud._label(" %s站  ·  %s "%[data.station,row.location],15,UI.PAPER))
	var spread:HBoxContainer=hud._hbox(content,15)
	var notes:VBoxContainer=hud._vbox(spread,7)
	notes.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if wide:
		var inset:=Art.SurveyInset.new()
		inset.district=zone
		inset.chapter_info=row
		inset.custom_minimum_size=Vector2(235,192)
		inset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		inset.size_flags_stretch_ratio=.72
		inset.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		spread.add_child(inset)
	notes.add_child(UI.heading(hud._paragraph("%02d  %s"%[chapter,row.title],26,INK)))
	notes.add_child(hud._paragraph(str(data.story),15,MEDIUM_INK))
	notes.add_child(HSeparator.new())
	var tier: String = RaidCatalog.tier_label("no_return",chapter)
	var period := "黑夜" if row.night else "昼夜皆可"
	notes.add_child(hud._paragraph("%s    %s    %s"%[tier,period,FORMAT.get(row.kind,"调查")],15,RUST))
	notes.add_child(hud._paragraph(str(row.description),18,INK))
	if not str(row.gun).is_empty():
		notes.add_child(hud._paragraph("指定枪须造成目标至少 80% 的伤害并完成最后一击。全程仅限此型号，装备栏、背包、弹挂或保险箱中出现其他武器即失败。",15,INK))
	notes.add_child(hud._paragraph("完成目标后，从本图安全撤离并领取奖励。",14,MEDIUM_INK))
	notes.add_child(HSeparator.new())
	notes.add_child(UI.heading(hud._label("首通交付",18,INK)))
	var prizes:=HFlowContainer.new()
	prizes.add_theme_constant_override("h_separation",7)
	notes.add_child(prizes)
	for item:Dictionary in Chapters.reward_items(zone,chapter):
		var image:=ui._item_art(prizes,item,Vector2(40,36)) as Control
		image.tooltip_text=str(ui.state.catalog.get(item.id,{}).get("name",item.id))
	for reward in row.rewards:
		notes.add_child(hud._paragraph("·  "+str(reward),15,INK))
	var footer := HFlowContainer.new()
	book.add_child(footer)
	if chapter==10 and data.completed==10:
		book.add_child(hud._paragraph(str(data.get("signal","")),15,RUST))
	var hint: String = _state_hint(data,row)
	book.add_child(hud._paragraph(hint,14,RUST))
	if (row.status=="current" or data.get("test",false)) and chapter<=int(data.rank):
		var select := UI.button(hud,"整备并执行  →",_prepare.bind(ui,zone,row),true)
		select.name="ForgePrepare"
		footer.add_child(select)
	if int(data.selected)>0:
		footer.add_child(UI.button(hud,"取消追踪，普通出击",_clear.bind(ui,zone)))
	if int(data.pending)>0:
		footer.add_child(UI.button(hud,"领取待入库奖励",_claim.bind(ui),true))
	footer.add_child(UI.button(hud,"查看本区黑市弹药",ui.black_market.open_region.bind(ui,zone)))

func _chapter_title(row: Dictionary) -> String:
	var mark := "✓" if row.status=="done" else "▶" if row.status=="current" else "◇"
	return "%s  %02d  %s"%[mark,int(row.chapter),row.title]

func _state_hint(data:Dictionary,row:Dictionary) -> String:
	if int(data.rank)<1:return "解锁条件   在该地图的无人生还标准难度击败全部地表首领并撤离。"
	if row.status=="done":return "已结案 · 首通记录已写入旅程。"
	if int(row.chapter) > int(data.rank):return "需要先开放本图无人生还 %d 档。"%int(row.chapter)
	if row.status=="closed":return "前置案件   先完成第 %d 章。"%maxi(1,int(row.chapter)-1)
	return "已追踪此章" if int(data.selected)==int(row.chapter) else "可执行"

func _prepare(ui,id:String,row:Dictionary)->void:
	if not ui.game.select_forge_chapter(id,int(row.chapter)):return
	ui.set_route("deploy")
	ui.preview_zone=id
	ui.deploy_zone=id
	ui.selected_tiers[id]="no_return"
	ui.selected_no_return_depth=int(row.chapter)
	ui.deployment_night=bool(row.night)
	ui._go_deploy_step(2)

func _clear(ui,id:String)->void:
	if ui.game.select_forge_chapter(id,0): ui.hud.rebuild_current_panel()

func _claim(ui)->void:
	outcome(ui,ui.game.claim_forge_rewards(),"奖励已入库。")

func outcome(ui,result:String,success:String)->void:
	ui.hud.rebuild_current_panel()
	ui.hud.notify(result if not result.is_empty() else success)

func card(parent:Control,ui,id:String,final_check:bool)->void:
	var info:Dictionary=ui.game.forge_map_view(id)
	if info.is_empty():return
	var hud=ui.hud
	var n:int=info.selected
	var status_text: String = "普通行动" if n==0 else "%02d  %s"%[n,info.chapters[n-1].title]
	parent.add_child(hud._paragraph("地区任务案卷  ·  "+status_text,15,UI.PAPER))
	if n>0:
		var row:Dictionary=info.chapters[n-1]
		parent.add_child(hud._paragraph(str(row.location),13,UI.AMBER))
		if final_check:
			parent.add_child(hud._paragraph(str(row.description),13,UI.PAPER))
		if row.kind=="gun":
			var extra := preload("res://scripts/forge_tasks.gd").forbidden_weapon(ui.state,row.gun)
			var text := "全程仅可携带%s，拾取其他武器即告失败。"%row.gun_name
			if not extra.is_empty():
				text = "当前携带%s。按此配装出击，限枪任务将立即失败。请将其他枪械和近战武器存入仓库。"%extra
			parent.add_child(hud._paragraph(text,14,UI.AMBER))
	if info.rank==0:
		parent.add_child(hud._paragraph("本图无人生还标准档全首领撤离后开启。",13,UI.MUTED))
	var open:=UI.button(hud,"查看任务案卷",focus.bind(ui,id,n))
	open.name="ForgeDistrictFile"
	parent.add_child(open)
	if n>0:
		parent.add_child(UI.button(hud,"改为普通行动",_clear.bind(ui,id)))

func receipt(parent:Control,ui,report:Dictionary)->void:
	var record:Dictionary=report.get("forge",{})
	if record.is_empty():return
	var zone_id:=str(report.get("map","dam"))
	var hud=ui.hud
	var num:=int(record.get("chapter",0))
	var title:=hud._paragraph("第 %02d 章  %s"%[num,record.get("title","")],22,UI.PAPER) as Label
	title.name="ForgeSettlement"
	parent.add_child(UI.heading(title))
	if not record.get("done",false):
		parent.add_child(hud._paragraph(str(record.get("reason","未能完成目标并安全撤离。")),15,UI.AMBER))
		parent.add_child(hud._paragraph("已结案的前章仍然保留，可重新出发。",14,UI.MUTED))
		return
	parent.add_child(hud._paragraph("已结案 · 首通奖励",15,UI.AMBER))
	for reward in record.get("rewards",[]):
		parent.add_child(hud._paragraph(str(reward),14,UI.PAPER))
	var region:Dictionary=ui.game.forge_map_view(zone_id)
	if int(region.get("pending",0))>0:
		parent.add_child(UI.button(hud,"签收奖励入库",_claim.bind(ui),true))
	else:
		parent.add_child(hud._label("奖励已签收",14,UI.MUTED))
	if num==10:
		parent.add_child(hud._paragraph(str(Chapters.REGIONS[zone_id].signal),15,UI.AMBER))
	else:
		parent.add_child(UI.button(hud,"翻到下一章",func():
			ui.game.open_base_panel("forge_tasks")
			focus(ui,zone_id,num+1)))
