extends RefCounted
const Archive=preload("res://scripts/field_archive.gd")
const HarborUI=preload("res://scripts/lighthouse_ui.gd")
const GROUPS:=["全部","感染者","武装人员","深层变种","夜行种","战区首领"]
const Effects=preload("res://scripts/bestiary_effects.gd")
var filter:="全部"
var selected:=""
var returning:=""
var list_position:=0

func reset()->void:
	filter="全部";selected="";returning="";list_position=0

func _heading(parent: Control,hud,title:String,progress:String) -> void:
	var row: HBoxContainer=hud._hbox(parent,12)
	var heading:=HarborUI.heading(hud._label(title,29,HarborUI.PAPER))
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	row.add_child(hud._label(progress,14,HarborUI.AMBER))

func _grid(parent: Control,hud,minimum_width: int) -> GridContainer:
	var grid:=GridContainer.new()
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=clampi(floori(hud._workspace_content_size().x/(minimum_width+14)),2,7)
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	parent.add_child(grid)
	return grid

func _plate(grid: GridContainer,hud,ink:Color) -> VBoxContainer:
	var card:=PanelContainer.new()
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(ink,Color("435552"),8),7))
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_child(card)
	return hud._vbox(card,3)

func _caption(parent: Control,hud,text:String,font_size:int,ink:Color) -> void:
	var label: Label=hud._label(text,font_size,ink)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)

func render_trophies(parent:Control,hud) -> void:
	var status:=Archive.progress(hud.game.expedition)
	var earned:=0
	for trophy: Array in Archive.TROPHIES:
		if int(status[trophy[2]])>=int(trophy[3]):earned+=1
	_heading(parent,hud,"成就陈列室","已点亮  %d / %d"%[earned,Archive.TROPHIES.size()])
	var grid:=_grid(parent,hud,204)
	for trophy: Array in Archive.TROPHIES:
		var count:=mini(int(status[trophy[2]]),int(trophy[3]))
		var active:=count==int(trophy[3])
		var body:=_plate(grid,hud,Color("243633") if active else Color("1b282a"))
		var badge:=Medal.new()
		badge.shape=trophy[4];badge.active=active
		badge.name="Trophy_"+str(trophy[4])
		badge.custom_minimum_size.y=83
		body.add_child(badge)
		_caption(body,hud,trophy[0],17,HarborUI.PAPER)
		_caption(body,hud,trophy[1],12,HarborUI.MUTED)
		_caption(body,hud,"已达成" if active else "%d / %d"%[count,trophy[3]],13,HarborUI.AMBER if active else HarborUI.MUTED)

func _box(parent:Control,hud,fill:Color)->VBoxContainer:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(fill,Color("435552"),12),8))
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return hud._vbox(panel,6)

func _specimen(id:String,hud,count:int,frame:Control,large:bool=false)->void:
	var figure:=Specimen.new()
	figure.game=hud.game;figure.large=large
	figure.specimen={"pos":Vector2.ZERO,"facing":Vector2(.9,.2),"kind":"boss" if id in Archive.BOSSES else id,
		"boss_variant":id if id in Archive.BOSSES else "","health":100.0,"max_health":100.0,"alert":0.0}
	if id=="ghost":figure.specimen.ghost_preview=true
	if Archive.Encounters.FIGURES.has(id):figure.specimen.archive_preview=true
	if id=="gunner":figure.specimen.loadout=[{"id":"mp5"},{"id":"vest"}]
	elif RaidCatalog.is_elite_gunner(id):figure.specimen.loadout=[{"id":"m4a1"},{"id":"ballistic_helmet"},{"id":"vest"}]
	frame.add_child(figure)
	frame.resized.connect(figure.fit.bind(frame));figure.fit(frame)
	if count==0:figure.modulate=Color("a5b0ab")

func _habitat(id:String)->String:
	var room := id.trim_suffix("_boss")
	if Archive.Foundries.ROOMS.has(room):return "%s · 第 %s 章开启" % [Archive.Foundries.ROOMS[room][1],room.get_slice("_",2)]
	if id=="ghost":return "夜战 / 深层 3 档起"
	if id==Archive.Encounters.GUARD:return "机密及以上"
	if Archive.Encounters.DEPTHS.has(id):return "无人生还 %d 档起"%Archive.Encounters.DEPTHS[id]
	if id==Archive.DepthFoes.MAGIC:return "无人生还 %d 档起"%Archive.DepthFoes.MAGIC_DEPTH
	if Archive.DepthFoes.NAMES.has(id):return "无人生还 %d 档起"%(Archive.DepthFoes.NAMES.keys().find(id)+1)
	return Archive.group(id)

func _select(id:String,hud,viewport:ScrollContainer)->void:
	if viewport:list_position=viewport.scroll_vertical
	selected=id
	hud.rebuild_current_panel()

func _return(id:String,hud)->void:
	selected="";returning=id
	hud.rebuild_current_panel()

func render_bestiary(parent:Control,hud) -> void:
	var ledger:Dictionary=hud.game.expedition.monster_kills
	var ids:=Archive.ids()
	if selected in ids:
		_detail(parent,hud,int(ledger.get(selected,0)))
		return
	var viewport:=parent.get_parent() as ScrollContainer
	_heading(parent,hud,"怪物图鉴","已击败  %d / %d 种"%[ledger.size(),ids.size()])
	var filters:HBoxContainer=hud._hbox(parent,4)
	for group:String in GROUPS:
		var choose:=HarborUI.button(hud,group,func():filter=group;list_position=0;hud.rebuild_current_panel())
		choose.name="BestiaryGroup_"+group
		HarborUI.style_button(choose,filter==group,true)
		filters.add_child(choose)
	var grid:=_grid(parent,hud,160)
	for id:String in ids:
		if filter!="全部" and filter!=Archive.group(id):continue
		var count:=int(ledger.get(id,0))
		var card:=Button.new()
		card.name="BestiaryCard_"+id
		card.custom_minimum_size=Vector2(115,145)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		card.mouse_filter=Control.MOUSE_FILTER_PASS
		HarborUI.style_button(card,false)
		card.pressed.connect(_select.bind(id,hud,viewport))
		grid.add_child(card)
		var body:=VBoxContainer.new()
		body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(body)
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_left=3;body.offset_right=-3;body.offset_top=4
		var frame:=Control.new()
		frame.clip_contents=true;frame.custom_minimum_size.y=82;frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
		body.add_child(frame)
		_specimen(id,hud,count,frame)
		_caption(body,hud,Archive.title(id),15,HarborUI.PAPER)
		_caption(body,hud,"%s  ·  击败 %d"%[_habitat(id),count],12,HarborUI.AMBER if count>0 else HarborUI.MUTED)
		HarborUI.animate_choice(card,"visual",1.065,frame)
		if id==returning:card.grab_focus.call_deferred()
	if not returning.is_empty() and viewport:viewport.set_deferred("scroll_vertical",list_position)
	returning=""

func _detail(parent:Control,hud,count:int)->void:
	var row:HBoxContainer=hud._hbox(parent,10)
	var back:=HarborUI.button(hud,"‹  怪物图鉴",_return.bind(selected,hud))
	back.name="BestiaryBack"
	row.add_child(back);row.add_spacer(false)
	row.add_child(hud._label("击败 %d 次"%count if count>0 else "尚未击败",14,HarborUI.AMBER if count>0 else HarborUI.MUTED))
	var body:HBoxContainer=hud._hbox(parent,12)
	var visual:=_box(body,hud,Color("20302e"))
	visual.add_child(hud._label(_habitat(selected),13,HarborUI.AMBER))
	visual.add_child(HarborUI.heading(hud._label(Archive.title(selected),27,HarborUI.PAPER)))
	var portrait:=Control.new()
	portrait.name="BestiarySpecimen"
	portrait.custom_minimum_size=Vector2(128,210 if hud._workspace_content_size().x>=1130 else 158)
	portrait.clip_contents=true;portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	visual.add_child(portrait)
	_specimen(selected,hud,count,portrait,true)
	var room:=selected.trim_suffix("_boss")
	if Archive.Foundries.FIELD_NOTES.has(room):
		visual.add_child(hud._paragraph(Archive.Foundries.FIELD_NOTES[room][1],13,HarborUI.MUTED))
		if Archive.Foundries.heavy_armor(selected,"no_return",0.0):
			visual.add_child(hud._paragraph("无人生还下，血盾总量降至三分之二时护面闭锁。观察肩侧的金色装甲灯，在机关打开时集中输出。",13,HarborUI.MUTED))
	if selected=="depth_wolf":
		visual.add_child(hud._paragraph("扑击按目标生命与护盾上限之和的 30% 计算，再由护甲减伤。",13,HarborUI.MUTED))
	if selected==Archive.DepthFoes.MAGIC:
		visual.add_child(hud._paragraph("以魔音让附近感染者的移动和攻击速度提升 20%。多只魔音的增益不会叠加。",13,HarborUI.MUTED))
	if Archive.Encounters.HINTS.has(selected):
		visual.add_child(hud._paragraph(Archive.Encounters.HINTS[selected],13,HarborUI.MUTED))
	var feature:=Effects.feature(selected)
	if not feature.is_empty():
		visual.add_child(hud._label("技能演示  ·  "+feature,14,HarborUI.AMBER))
		var board:=Control.new()
		board.name="BestiaryEffect"
		board.custom_minimum_size=Vector2(100,135)
		board.clip_contents=true;board.mouse_filter=Control.MOUSE_FILTER_IGNORE
		visual.add_child(board)
		var preview:=Effects.new();preview.species=selected
		board.add_child(preview)
		board.resized.connect(preview.fit.bind(board));preview.fit(board)
	var data:=_box(body,hud,Color("1b292a"))
	data.add_child(HarborUI.heading(hud._label("战斗数值",22,HarborUI.PAPER)))
	data.add_child(hud._paragraph("潮汐水坝 · 普通档折算 · 日间初始形态 · 不含随机装备",13,HarborUI.MUTED))
	var chart:=preload("res://scripts/bestiary_radar.gd").new()
	chart.name="BestiaryRadar";chart.typeface=load("res://assets/NotoSansCJKsc-Regular.otf")
	chart.values=Archive.ratings(selected)
	chart.custom_minimum_size=Vector2(185,195)
	data.add_child(chart)
	for i in Archive.AXES.size():
		var metric:HBoxContainer=hud._hbox(data,6)
		metric.add_child(hud._label(Archive.AXES[i],14,HarborUI.PAPER))
		metric.add_spacer(false)
		var number:=String.num(float(chart.values[i]),3).trim_suffix(".0")
		var value:Label=hud._label(("×"+number) if i==1 else number+Archive.UNITS[i],15,HarborUI.AMBER)
		value.name="BestiaryValue_"+str(i)
		metric.add_child(value)

	var groups:=Archive.special_drop_groups(selected)
	if not groups.is_empty():
		_drops(body if hud._workspace_content_size().x>=1130 else parent,hud,groups)

func _drops(parent:Control,hud,groups:Array[Dictionary])->void:
	var panel:=PanelContainer.new()
	panel.name="BestiaryDrops"
	panel.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var paper:=HarborUI.panel_style(Color("d3c4a4"),Color("9e895f"),12)
	paper.border_width_top=3
	panel.add_theme_stylebox_override("panel",HarborUI.round_edges(paper,5))
	parent.add_child(panel)
	var sheet:VBoxContainer=hud._vbox(panel,8)
	var heading:HBoxContainer=hud._hbox(sheet,7)
	var title:=HarborUI.heading(hud._label("特殊掉落",22,Color("322e26")))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var hint:Label=hud._paragraph("",13,Color("4b4437"))
	sheet.add_child(hint)
	var tiles:=HFlowContainer.new()
	tiles.add_theme_constant_override("h_separation",6)
	tiles.add_theme_constant_override("v_separation",8)
	sheet.add_child(tiles)
	if groups.size()>1:
		var picker:=OptionButton.new()
		picker.name="BestiaryDropSource"
		picker.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		HarborUI.style_button(picker,false)
		picker.add_theme_font_size_override("font_size",14)
		for group:Dictionary in groups:picker.add_item(group.name)
		heading.add_child(picker)
		picker.item_selected.connect(func(index:int):_fill_drops(tiles,hint,hud,groups[index]))
	else:
		heading.add_child(hud._label(groups[0].name,13,Color("66523c")))
	_fill_drops(tiles,hint,hud,groups[0])

func _fill_drops(tiles:Control,hint:Label,hud,group:Dictionary)->void:
	for old in tiles.get_children():tiles.remove_child(old);old.queue_free()
	hint.text=group.hint
	for item:Dictionary in group["items"]:
		var def:Dictionary=hud.state.catalog[item.id]
		var entry:Dictionary={"id":item.id,"rarity":def.get("rarity",0)}
		var caption:String=def.name
		if item.has("upgrade"):
			entry.upgrade=item.upgrade
			entry.rarity=GameCatalog.quality_for_level(item.upgrade)
			caption+=" +%d"%int(item.upgrade)
		var tile:=VBoxContainer.new()
		tile.name="BestiaryLoot_"+str(item.id)
		tile.custom_minimum_size.x=110
		tile.add_theme_constant_override("separation",2)
		tile.tooltip_text="%s · %s\n%s"%[caption,GameCatalog.quality_name(entry),def.get("desc","")]
		tiles.add_child(tile)
		var frame:=PanelContainer.new()
		frame.mouse_filter=Control.MOUSE_FILTER_PASS
		frame.tooltip_text=tile.tooltip_text
		var border:=GameCatalog.quality_color(entry)
		var style:=HarborUI.panel_style(Color("20312e"),border.darkened(.15),3)
		style.border_width_bottom=3
		frame.add_theme_stylebox_override("panel",HarborUI.round_edges(style,3))
		tile.add_child(frame)
		hud.base_ui._item_art(frame,entry,Vector2(96,62))
		var name_label:Label=hud._paragraph(caption,14,Color("282822"))
		name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(name_label)
		if item.has("note"):
			var note:Label=hud._paragraph(item.note,12,Color("55452d"))
			note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			tile.add_child(note)

class Specimen extends "res://scripts/actors.gd":
	var specimen:Dictionary
	var large:=false
	func fit(frame:Control)->void:
		if specimen.get("kind","")!="boss":
			scale=Vector2.ONE*(minf(frame.size.x/100,frame.size.y/69) if large else .89 if specimen.get("archive_preview",false) else 1.3)
			position=Vector2(frame.size.x*.5,frame.size.y*.80)
			return
		var bounds:=BossModel.archive_bounds(str(specimen.boss_variant))
		var room:=frame.size-Vector2(14,8)
		var factor:=maxf(.01,minf(room.x/bounds.size.x,room.y/bounds.size.y))
		scale=Vector2.ONE*factor
		position=frame.size*.5-bounds.get_center()*factor
	func _ready() -> void:
		set_process(false)
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		font=ThemeDB.fallback_font
	func _draw() -> void:
		_draw_character(specimen)

class Medal extends Control:
	var active:=false
	var shape:=""
	func _ready()->void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func stroke(points:Array,ink:Color,width:=2.5)->void:
		draw_polyline(PackedVector2Array(points),ink,width,true)
	func _draw()->void:
		var center:=Vector2(size.x*.5,size.y*.45)
		draw_set_transform(center,0,Vector2.ONE)
		var metal:=Color("debd79") if active else Color("93a099")
		var light:=Color("ffe4a0") if active else Color("acb8ac")
		var dark:=Color("695438") if active else Color("455154")
		var ribbon:=Color("476f68") if active else Color("364448")
		for d in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(d*6,11),Vector2(d*20,12),Vector2(d*25,39),Vector2(d*16,34),Vector2(d*9,38)]),ribbon)
		var rim:=PackedVector2Array()
		for i in 12:rim.append(Vector2.from_angle(TAU*i/12-PI*.5)*29)
		draw_colored_polygon(rim,dark)
		draw_circle(Vector2.ZERO,25,metal,true,-1,true)
		draw_circle(Vector2.ZERO,22,Color("293736"),true,-1,true)
		draw_arc(Vector2.ZERO,19,0,TAU,48,Color(metal,.62),1,true)
		for side in [-1,1]:
			for i in 4:
				var p:=Vector2(side*(27-i*.9),2+i*3)
				draw_line(p,p+Vector2(side*(5-i*.4),-4),metal,1.6,true)
		match shape:
			"beacon":
				stroke([Vector2(-6,11),Vector2(-3,-9),Vector2(3,-9),Vector2(6,11),Vector2(-6,11)],light)
				stroke([Vector2(-7,-10),Vector2(0,-15),Vector2(7,-10)],metal)
				draw_line(Vector2(-9,-6),Vector2(-15,-4),light,2,true);draw_line(Vector2(8,-6),Vector2(15,-4),light,2,true)
			"crescent","dawn":
				if shape=="crescent":
					draw_circle(Vector2(-1,0),12,light);draw_circle(Vector2(5,-4),11,Color("293736"))
					draw_circle(Vector2(9,6),2,light)
				else:
					draw_arc(Vector2(0,4),9,PI,TAU,24,light,3,true)
					for a in [-2.7,-2.3,-1.57,-.85,-.45]:draw_line(Vector2(0,4)+Vector2.from_angle(a)*12,Vector2(0,4)+Vector2.from_angle(a)*16,metal,2,true)
					draw_line(Vector2(-15,6),Vector2(15,6),light,2,true)
			"anchor":
				draw_circle(Vector2(0,-10),3,light,false,2,true)
				draw_line(Vector2(0,-7),Vector2(0,11),light,3,true);draw_line(Vector2(-7,-4),Vector2(7,-4),light,2,true)
				stroke([Vector2(-12,1),Vector2(-9,7),Vector2(0,12),Vector2(9,7),Vector2(12,1)],metal)
			"book","gallery":
				if shape=="book":
					for side in [-1,1]:stroke([Vector2(0,8),Vector2(side*13,5),Vector2(side*13,-9),Vector2(0,-6),Vector2(0,8)],light)
				else:
					draw_rect(Rect2(-13,-10,26,20),metal,false,2)
					stroke([Vector2(-10,7),Vector2(-2,-2),Vector2(3,2),Vector2(7,-4),Vector2(11,6)],light)
					draw_circle(Vector2(-6,-5),2,light)
			"camera":
				draw_rect(Rect2(-13,-7,26,17),light,false,2);draw_circle(Vector2(2,1),5,metal,false,2,true)
				draw_rect(Rect2(-7,-11,10,4),metal)
			"helm","wheel":
				var radius:=10 if shape=="helm" else 13
				draw_circle(Vector2.ZERO,radius,light,false,2.5,true)
				for i in (8 if shape=="helm" else 3):
					var ray:=Vector2.from_angle(-PI*.5+TAU*i/(8 if shape=="helm" else 3))
					draw_line(ray*3,ray*(15 if shape=="helm" else 11),metal,2.5,true)
				draw_circle(Vector2.ZERO,3,light)
			"star","prism":
				var points: Array=[]
				if shape=="star":
					for i in 10:points.append(Vector2.from_angle(-PI*.5+TAU*i/10)*(14 if i%2==0 else 6))
					points.append(points[0]);stroke(points,light)
				else:
					stroke([Vector2(0,-14),Vector2(11,-1),Vector2(0,13),Vector2(-11,-1),Vector2(0,-14),Vector2(-2,0),Vector2(0,13)],light)
			"piston":
				draw_set_transform(center,-.45,Vector2.ONE)
				draw_rect(Rect2(-8,-12,16,10),metal);draw_line(Vector2(-8,-9),Vector2(8,-9),dark,2,true)
				draw_line(Vector2(0,-2),Vector2(0,8),light,4,true);draw_circle(Vector2(0,10),4,light,false,2,true)
