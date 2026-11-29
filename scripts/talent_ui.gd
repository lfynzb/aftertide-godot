extends RefCounted
## Shared branches and operator upgrades use one view while keeping their own currencies.

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const Portrait = preload("res://scripts/operator_portrait.gd")
const OperatorArt = preload("res://scripts/operator_talent_art.gd")
const COMMON_ICONS := {"health":"medkit", "stamina":"plugin_overclock", "speed":"plugin_speed", "recovery":"plugin_shield_regen", "carry":"light_pack"}
const SHARED_POSITIONS := [Vector2(0.22,0.27), Vector2(0.50,0.16), Vector2(0.78,0.27), Vector2(0.30,0.73), Vector2(0.70,0.73)]
const OPERATOR_TREES := {
	"medic": {
		"name":"医生", "accent":Color("97cfbe"), "map":"dam",
		"skills":[Vector2(.15,.40),Vector2(.38,.30),Vector2(.62,.30),Vector2(.85,.40)],
		"stats":[Vector2(.17,.69),Vector2(.39,.73),Vector2(.61,.73),Vector2(.83,.69)]
	},
	"weichong": {
		"name":"威虫", "accent":Color("a8c8f3"), "map":"lab",
		"skills":[Vector2(.15,.42),Vector2(.38,.36),Vector2(.62,.29),Vector2(.85,.23)],
		"stats":[Vector2(.18,.70),Vector2(.40,.74),Vector2(.62,.72),Vector2(.84,.64)]
	},
	"monkey": {
		"name":"猴哥", "accent":Color("e9b27c"), "map":"harbor",
		"skills":[Vector2(.16,.63),Vector2(.38,.52),Vector2(.61,.40),Vector2(.84,.28)],
		"stats":[Vector2(.23,.29),Vector2(.46,.22),Vector2(.58,.77),Vector2(.81,.70)]
	},
	"dualgun": {
		"name":"双枪", "accent":Color("edab7b"), "map":"hell",
		"skills":[Vector2(.16,.36),Vector2(.38,.48),Vector2(.62,.48),Vector2(.84,.36)],
		"stats":[Vector2(.18,.72),Vector2(.39,.76),Vector2(.61,.76),Vector2(.82,.72)]
	},
	"xuanwu": {
		"name":"玄武", "accent":Color("9bdac7"), "map":"heaven",
		"skills":[Vector2(.17,.47),Vector2(.38,.34),Vector2(.62,.34),Vector2(.83,.47)],
		"stats":[Vector2(.17,.73),Vector2(.39,.72),Vector2(.61,.72),Vector2(.83,.73)]
	}
}

var view := "shared"
var selected_branch := "health"
var selected_kind := "skill"
var selected_talent := 0
var board: TalentBoard
var details: HBoxContainer
var awakening_operator := ""
static var portrait_feather: Shader

func render(parent: Control, hud) -> void:
	var operator_growth_available: bool = hud.game.game_mode=="extraction" and not hud.game.in_raid
	if not operator_growth_available:
		view = "shared"
	var state: SurvivalState = hud.state
	var header: HBoxContainer = hud._hbox(parent,14)
	var title := HarborUI.heading(hud._label("角色成长",25,HarborUI.PAPER))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if view == "shared":
		header.add_child(hud._label("成长 %d / %d"%[state.growth_level(),SurvivalState.growth_limit()],15,HarborUI.MUTED))
		header.add_child(hud._label("可用技能点  %d"%state.skill_points,16,HarborUI.AMBER))
	var tabs: HBoxContainer = hud._hbox(parent,5)
	for id in ["shared"]+OPERATOR_TREES.keys():
		var label := "基础成长" if id=="shared" else str(OPERATOR_TREES[id].name)
		var tab := HarborUI.button(hud,label,_change_view.bind(id,hud))
		tab.name = "GrowthTab_" + id
		tab.custom_minimum_size = Vector2(70,44)
		if id != "shared":
			tab.icon=Portrait.texture_for(id,false)
			tab.expand_icon=true
			tab.add_theme_constant_override("icon_max_width",33)
		tab.alignment=HORIZONTAL_ALIGNMENT_LEFT
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HarborUI.style_button(tab,view==id,true)
		if id != "shared":
			for role: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
				tab.add_theme_color_override(role, Color.WHITE)
		tab.disabled = not operator_growth_available and id!="shared"
		tabs.add_child(tab)
		HarborUI.animate_choice(tab, "row", 1.10)

	var stage:=Control.new()
	stage.name="GrowthStage"
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size=Vector2(0,345)
	stage.clip_contents=true
	parent.add_child(stage)
	HarborUI.scene(stage,true,.49,HarborUI.DESK_ART)
	var shade:=ColorRect.new()
	shade.color=Color("0b1c21b8")
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame:=MarginContainer.new()
	for edge in ["left","top","right","bottom"]:frame.add_theme_constant_override("margin_"+edge,10)
	stage.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var composition:HBoxContainer=hud._hbox(frame,8)
	var figure_column:VBoxContainer=hud._vbox(composition,2)
	figure_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	figure_column.size_flags_stretch_ratio=.42
	var selected_operator:=str(hud.game.operators.selected_id) if view=="shared" else view
	var figure:=Portrait.new(selected_operator,true)
	figure.name="OperatorTalentPortrait"
	figure.size_flags_vertical=Control.SIZE_EXPAND_FILL
	figure_column.add_child(figure)
	_feather_awakening_portrait(figure)
	var figure_name:Label=hud._label(str(OPERATOR_TREES.get(selected_operator,OPERATOR_TREES.medic).name),22,HarborUI.PAPER)
	figure_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	figure_column.add_child(figure_name)
	if view!="shared":
		var ranks:Label=hud._label("技能 %d / 4   ·   属性 %d / 4"%[hud.game.operators.talent_level(view)+1,hud.game.operators.talent_stats(view).size()],13,HarborUI.MUTED)
		ranks.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		figure_column.add_child(ranks)
	var tree_column:VBoxContainer=hud._vbox(composition,3)
	tree_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	board=TalentBoard.new()
	board.name="TalentBoard"
	board.custom_minimum_size=Vector2(355,272)
	board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	tree_column.add_child(board)
	details=hud._hbox(tree_column,9)
	details.name="GrowthActionBar"
	if view=="shared":_render_shared(hud)
	else:
		_render_operator(hud,OPERATOR_TREES[view])
		_add_awakening_shortcut(header,hud)
	_render_details(hud)

func _surface(parent: Control, color: Color, padding: int = 14) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",HarborUI.panel_style(color,Color("334957"),padding))
	parent.add_child(panel)
	return panel

func _change_view(id: String, hud) -> void:
	if id == view:
		return
	view=id
	selected_kind = "skill"
	selected_talent=0
	hud.rebuild_current_panel()

func _render_shared(hud) -> void:
	var definitions: Dictionary = hud.state.skill_definitions()
	board.accent = HarborUI.AMBER
	board.hub = Vector2(0.50,0.48)
	var keys: Array = definitions.keys()
	if selected_branch not in keys:
		selected_branch=str(keys.front())
	for index in keys.size():
		var id: String = keys[index]
		var rank: int = int(hud.state.skills.get(id,0))
		var cap: int = int(definitions[id].max)
		var position := _shared_position(index,keys.size())
		board.segments.append([board.hub,position,rank>0])
		_add_node(hud,position,id,str(definitions[id].name),"%d / %d"%[rank,cap],str(COMMON_ICONS.get(id,"plugin_overclock")),float(rank)/float(cap),false,_select_branch.bind(id,hud))
	board.selected = selected_branch
	var center: Label = hud._label("%d"%hud.state.growth_level(),23,HarborUI.AMBER)
	center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	board.add_child(center)
	_place(center,board.hub,Rect2(-26,-22,52,44))

func _shared_position(index: int, count: int) -> Vector2:
	if count == SHARED_POSITIONS.size():
		return SHARED_POSITIONS[index]
	var angle := TAU*float(index)/float(count)-PI*0.5
	return Vector2(0.5,0.47)+Vector2.from_angle(angle)*Vector2(0.34,0.34)

func _render_operator(hud, tree: Dictionary) -> void:
	var operators: Node = hud.game.operators
	var definitions: Dictionary = operators.talent_catalog(view)
	var unlocked_level: int = operators.talent_level(view)
	var unlocked_stats: Array = operators.talent_stats(view)
	board.accent = tree.accent
	board.operator_id = view
	_add_board_legend(hud)
	for kind in ["skill","stat"]:
		var entries: Array = definitions[kind+"s"]
		var positions: Array = tree[kind+"s"]
		for index in entries.size():
			var skill: bool = kind=="skill"
			var unlocked: bool = index<=unlocked_level if skill else index in unlocked_stats
			var entry: Dictionary = entries[index]
			var node_id := _talent_id(kind,index)
			if skill and index>0:
				board.segments.append([positions[index-1],positions[index],unlocked])
			_add_node(hud,positions[index],node_id,str(entry.name),"",str(entry.icon),0.0,not unlocked,_select_talent.bind(kind,index,hud),kind)
	board.selected = _talent_id(selected_kind, selected_talent)

func _add_awakening_shortcut(parent: BoxContainer, hud) -> void:
	var shortcut := HarborUI.button(hud, "角色觉醒  →", func():
		awakening_operator = view
		hud.base_ui.navigate("awakening")
	)
	shortcut.name = "OperatorAwakeningEntry"
	shortcut.icon = HarborUI.icon("awakening")
	shortcut.size_flags_horizontal = Control.SIZE_SHRINK_END
	HarborUI.style_button(shortcut, false, true)
	parent.add_child(shortcut)
	HarborUI.animate_choice(shortcut, "visual", 1.065)

func render_awakening(parent: Control, hud) -> void:
	if not OPERATOR_TREES.has(awakening_operator):
		awakening_operator = str(hud.game.operators.selected_id)
	var selected: String = awakening_operator
	var tree: Dictionary = OPERATOR_TREES[selected]
	var preview: Dictionary = hud.game.operators.awakening_preview(selected)
	var stage := Control.new()
	stage.name = "AwakeningStage"
	stage.clip_contents = true
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = 516
	parent.add_child(stage)
	HarborUI.scene(stage, true, 0.54, HarborUI.DESK_ART)
	var well := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		well.add_theme_constant_override("margin_" + edge, 16)
	stage.add_child(well)
	well.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body: VBoxContainer = hud._vbox(well, 6)
	body.add_child(HarborUI.heading(hud._label("角色觉醒", 26, HarborUI.PAPER)))
	var columns: HBoxContainer = hud._hbox(body, 10)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var roster: VBoxContainer = hud._vbox(columns, 5)
	roster.custom_minimum_size.x = 125
	for id: String in OPERATOR_TREES:
		var pick := HarborUI.button(hud, str(OPERATOR_TREES[id].name), _choose_awakening_operator.bind(id, hud))
		pick.name = "AwakeningRoster_" + id
		pick.icon = Portrait.texture_for(id, false)
		pick.expand_icon = true
		pick.add_theme_constant_override("icon_max_width", 38)
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.custom_minimum_size.y = 48
		HarborUI.style_button(pick, id == selected)
		for role: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			pick.add_theme_color_override(role, Color.WHITE)
		roster.add_child(pick)
		HarborUI.animate_choice(pick, "column", 1.20)
	var figure := Portrait.new(selected, true)
	figure.name = "AwakeningPortrait"
	figure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	figure.size_flags_stretch_ratio = 1.15
	columns.add_child(figure)
	_feather_awakening_portrait(figure)
	var right := _surface(columns, Color("14262f", 0.91), 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 288
	var information: VBoxContainer = hud._vbox(right, 5)
	_render_awakening_summary(hud, information, tree, preview, selected)

func _choose_awakening_operator(id: String, hud) -> void:
	if id == awakening_operator:
		return
	awakening_operator = id
	hud.rebuild_current_panel()

func _feather_awakening_portrait(figure: TextureRect) -> void:
	if portrait_feather == null:
		portrait_feather = Shader.new()
		portrait_feather.code = """
shader_type canvas_item;
uniform vec4 portrait_rect;
varying vec2 portrait_position;
void vertex() {
	portrait_position = (VERTEX - portrait_rect.xy) / max(portrait_rect.zw, vec2(1.0));
}
void fragment() {
	float sides = smoothstep(0.0, 0.13, portrait_position.x) * smoothstep(0.0, 0.13, 1.0 - portrait_position.x);
	float top = smoothstep(0.0, 0.09, portrait_position.y);
	float floor_fade = smoothstep(0.0, 0.12, 1.0 - portrait_position.y);
	COLOR.a *= sides * top * floor_fade;
}
"""
	var material := ShaderMaterial.new()
	material.shader = portrait_feather
	figure.material = material
	var update_bounds := func() -> void:
		var native: Vector2 = figure.texture.get_size()
		var aspect := minf(figure.size.x / native.x, figure.size.y / native.y)
		var drawn := native * aspect
		var start := (figure.size - drawn) * 0.5
		material.set_shader_parameter("portrait_rect", Vector4(start.x, start.y, drawn.x, drawn.y))
	figure.resized.connect(update_bounds)
	update_bounds.call()

func _talent_id(kind: String, index: int) -> String:
	return kind+"_"+str(index)

func _add_board_legend(hud) -> void:
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation",20)
	board.add_child(legend)
	legend.position=Vector2(14,12)
	legend.add_child(hud._label("●  技能进阶",14,board.accent))
	legend.add_child(hud._label("◇  属性强化",14,HarborUI.MUTED))

func _add_node(hud, point: Vector2, id: String, title: String, subtitle: String, item_id: String, progress: float, locked: bool, select: Callable, kind: String = "shared") -> void:
	var node:=HarborUI.info_button(hud,title,_node_details.bind(hud,id,kind))
	node.icon=null
	node.name="GrowthNode_"+id
	node.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if select.is_valid() else Control.CURSOR_ARROW
	node.focus_mode=Control.FOCUS_ALL if select.is_valid() else Control.FOCUS_NONE
	node.accessibility_name=title+(" · 未解锁" if locked else "")
	for style in ["normal","hover","pressed","focus"]:
		node.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	if select.is_valid():
		node.pressed.connect(select)
	else:
		node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	board.add_child(node)
	_place(node,point,Rect2(-31,-31,62,62))

	var icon := TalentIcon.new()
	icon.item_id=item_id
	icon.ink=board.accent if not locked else HarborUI.MUTED
	icon.modulate.a=.82 if locked else 1.0
	node.add_child(icon)
	icon.position=Vector2(13,13)
	icon.size=Vector2(36,36)

	var label: Label = hud._label(title,14,HarborUI.PAPER if not locked else HarborUI.MUTED)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	board.add_child(label)
	_place(label,point,Rect2(-51,32,102,23))
	if not subtitle.is_empty():
		var sub: Label = hud._label(subtitle,12,HarborUI.MUTED)
		sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		board.add_child(sub)
		_place(sub,point,Rect2(-42,53,84,20))
	board.nodes.append({"id":id,"point":point,"progress":progress,"locked":locked,"button":node,"kind":kind})
	node.mouse_entered.connect(board.queue_redraw)
	node.mouse_exited.connect(board.queue_redraw)
	node.focus_entered.connect(board.queue_redraw)
	node.focus_exited.connect(board.queue_redraw)

func _place(control: Control, point: Vector2, box: Rect2) -> void:
	control.anchor_left=point.x
	control.anchor_right=point.x
	control.anchor_top=point.y
	control.anchor_bottom=point.y
	control.offset_left=box.position.x
	control.offset_top=box.position.y
	control.offset_right=box.end.x
	control.offset_bottom=box.end.y

func _select_branch(id: String, hud) -> void:
	selected_branch=id
	board.selected=id
	board.queue_redraw()
	_render_details(hud)

func _select_talent(kind: String, index: int, hud) -> void:
	selected_kind=kind
	selected_talent=index
	board.selected=_talent_id(kind,index)
	board.queue_redraw()
	_render_details(hud)

func _node_details(body: VBoxContainer,hud,id: String,kind: String) -> void:
	if kind=="shared":
		var spec: Dictionary=hud.state.skill_definitions()[id]
		_note_line(body,hud,str(spec.desc),15,HarborUI.PAPER)
		_note_line(body,hud,"分支等级 %d / %d   ·   每次 1 技能点"%[hud.state.skills.get(id,0),spec.max],14,HarborUI.AMBER)
		return
	var idx:=int(id.get_slice("_",1))
	var operators: Node=hud.game.operators
	var entry:Dictionary=operators.talent_catalog(view)[kind+"s"][idx]
	_note_line(body,hud,entry.description,15,HarborUI.PAPER)
	var owned:bool=idx<=operators.talent_level(view) if kind=="skill" else idx in operators.talent_stats(view)
	if owned:
		body.add_child(hud._label("已习得",14,HarborUI.AMBER))
	else:
		var material_id:String=operators.talent_material(view,kind)
		var name:String=GameCatalog.items()[material_id].name
		body.add_child(hud._label("%s   %d / %d"%[name,operators.talent_currency(view,kind),operators.talent_cost(kind,idx)],15,HarborUI.AMBER))
		var source: String="对应首领挑战" if kind=="skill" else str(RaidCatalog.maps()[OPERATOR_TREES[view].map].name)+" · 战区首领与限定物资箱"
		_note_line(body,hud,source,13,HarborUI.MUTED)

func _note_line(body: VBoxContainer,hud,text: String,points: int,ink: Color) -> void:
	var line: Label=hud._paragraph(text,points,ink)
	# Supply the final width before the hover card measures wrapping.
	line.size.x=body.custom_minimum_size.x
	body.add_child(line)

func _render_details(hud) -> void:
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	var caption: String
	var title: String
	var callback: Callable
	var available: bool
	var key: String
	if view=="shared":
		var spec: Dictionary=hud.state.skill_definitions()[selected_branch]
		var rank:=int(hud.state.skills.get(selected_branch,0))
		title="%s   %d / %d"%[spec.name,rank,spec.max]
		available=not hud.game.in_raid and rank<int(spec.max) and hud.state.skill_points>0
		caption="提升  ·  1 技能点" if available else "已满级" if rank>=int(spec.max) else "返回大厅升级" if hud.game.in_raid else "技能点不足"
		key="Growth_"+selected_branch
		callback=hud.game.upgrade_skill.bind(selected_branch)
	else:
		var ops:Node=hud.game.operators
		title=ops.talent_catalog(view)[selected_kind+"s"][selected_talent].name
		var skill:=selected_kind=="skill"
		var owned:bool=selected_talent<=ops.talent_level(view) if skill else selected_talent in ops.talent_stats(view)
		var gated:bool=skill and selected_talent>ops.talent_level(view)+1
		var enough:bool=ops.talent_currency(view,selected_kind)>=ops.talent_cost(selected_kind,selected_talent)
		available=not owned and not gated and enough and not hud.game.in_raid
		caption="已习得" if owned else "先解锁上一级" if gated else "材料不足" if not enough else "确认解锁"
		callback=hud.game.unlock_operator_talent.bind(view,selected_kind,selected_talent)
		key="OperatorTalentUnlock"
	var label:Label=hud._label(title,16,HarborUI.PAPER)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.add_child(label)
	var action:=HarborUI.button(hud,caption,callback,available)
	action.name=key
	action.disabled=not available
	details.add_child(action)

func _render_awakening_summary(hud, content: VBoxContainer, tree: Dictionary, preview: Dictionary, selected: String) -> void:
	var active := bool(preview.get("owned", false))
	var available: bool = bool(preview.get("available", false)) and not hud.game.in_raid
	content.add_child(HarborUI.heading(hud._label(str(tree.name), 27, HarborUI.PAPER)))
	var title: Label = hud._paragraph(str(preview.get("name", "觉醒")), 19, HarborUI.AMBER)
	title.name = "OperatorAwakeningTitle"
	content.add_child(title)
	var stone := TalentIcon.new()
	stone.name = "AwakeningStoneDisplay"
	stone.item_id = "awaken_stone"
	stone.custom_minimum_size = Vector2(100, 114)
	stone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(stone)
	var description: Label = hud._paragraph(str(preview.get("description", "")), 14, HarborUI.PAPER)
	description.name = "OperatorAwakeningDescription"
	content.add_child(description)
	var explanation := HarborUI.info_button(hud, "首领挑战效果", func(body: VBoxContainer):
		body.add_child(hud._paragraph(str(preview.get("challenge_description", "")), 15, HarborUI.PAPER))
	, "首领挑战效果")
	explanation.name = "OperatorAwakeningChallengeInfo"
	content.add_child(explanation)
	var costs: Array = preview.get("costs", [])
	var panel := _surface(content, HarborUI.REGISTER, 6)
	var rows: VBoxContainer = hud._vbox(panel, 4)
	for material: Dictionary in costs:
		_add_awakening_cost(rows, hud, material, active)
	var status: Label = hud._paragraph("觉醒已激活" if active else str(preview.get("requirements", "")), 12, HarborUI.MUTED)
	status.name = "OperatorAwakeningStatus"
	content.add_child(status)
	var caption := "已觉醒" if active else "确认觉醒" if available else "觉醒石不足"
	var unlock := HarborUI.button(hud, caption, hud.game.unlock_operator_awakening.bind(selected), available and not active)
	unlock.name = "OperatorAwakeningUnlock"
	unlock.disabled = not available or active
	unlock.custom_minimum_size.y = 40
	content.add_child(unlock)

func _add_awakening_cost(parent: VBoxContainer,hud,material: Dictionary,active: bool) -> void:
	var row: HBoxContainer = hud._hbox(parent,7)
	row.name="AwakeningCost_"+str(material.id)
	var icon := TalentIcon.new()
	icon.item_id=str(material.id)
	icon.custom_minimum_size=Vector2(30,32)
	row.add_child(icon)
	var text: VBoxContainer = hud._vbox(row,1)
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.add_child(hud._paragraph(str(material.get("name","材料")),13,HarborUI.PAPER))
	var source := "极难首领挑战"
	text.add_child(hud._paragraph(source,11,HarborUI.MUTED))
	var count := "×%d"%int(material.required) if active else "%d / %d"%[int(material.owned),int(material.required)]
	var owned: Label = hud._label(count,13,HarborUI.MUTED if active else HarborUI.AMBER if int(material.owned)>=int(material.required) else Color("e4947c"))
	owned.name="AwakeningOwned_"+str(material.id)
	row.add_child(owned)
	row.tooltip_text="持有 %d · 需要 %d"%[int(material.owned),int(material.required)]

class TalentIcon:
	extends Control
	var item_id := ""
	var ink := HarborUI.PAPER

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var bounds := Rect2(Vector2.ZERO,size)
		if not OperatorArt.glyph(self,bounds,item_id,ink):
			ItemArt.paint(self,bounds,{"id":item_id},GameCatalog.items().get(item_id,{}),get_theme_default_font())

class TalentBoard:
	extends Control
	var nodes: Array[Dictionary] = []
	var segments: Array[Array] = []
	var hub := Vector2.ZERO
	var selected := ""
	var accent := HarborUI.AMBER
	var operator_id := ""

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("14282a",.66))
		for x in range(0,int(size.x),28):
			draw_line(Vector2(x,0),Vector2(x,size.y),Color("213444",0.42))
		for y in range(0,int(size.y),28):
			draw_line(Vector2(0,y),Vector2(size.x,y),Color("213444",0.42))
		var center := (hub if hub!=Vector2.ZERO else Vector2(0.5,0.48))*size
		if operator_id.is_empty():
			for radius in [54.0,110.0,172.0]:
				draw_arc(center,radius,0,TAU,72,Color("344d5a",0.37),1.0,true)
		else:
			OperatorArt.backdrop(self,size,operator_id,accent)
		for edge in segments:
			var start: Vector2 = edge[0]*size
			var finish: Vector2 = edge[1]*size
			if edge[2]:
				draw_line(start,finish,Color(accent,.72),2.0,true)
			else:
				draw_dashed_line(start,finish,Color(accent,.38),1.7,6.0,true,true)
		if hub!=Vector2.ZERO:
			draw_circle(center,37.0,HarborUI.INK,true,-1.0,true)
			draw_arc(center,37.5,0,TAU,48,accent,2.0,true)
		for node in nodes:
			var point: Vector2 = node.point*size
			var button: Button = node.button
			var highlight: bool = node.id==selected or button.is_hovered() or button.has_focus()
			var learned: bool = node.kind!="shared" and not node.locked
			var line := accent if highlight or learned else Color("526874")
			var fill := HarborUI.PANEL.lerp(accent,.16) if learned else HarborUI.PANEL
			if node.kind=="stat":
				_draw_diamond(point,30.0,fill,line)
				if highlight:
					draw_polyline(_diamond(point,34.0),Color(accent,.46),1.0,true)
			else:
				draw_circle(point,30.0,fill,true,-1.0,true)
				draw_arc(point,29.5,0,TAU,48,line,1.8,true)
				if highlight:
					draw_arc(point,33.5,0,TAU,48,Color(accent,0.46),1.0,true)
			if node.progress>0.0:
				draw_arc(point,26.0,-PI/2.0,-PI/2.0+TAU*float(node.progress),32,accent,2.8,true)
			if node.locked:
				_draw_lock(point+Vector2(19,-21),line)
			elif learned:
				_draw_check(point+Vector2(19,-21))

	func _diamond(at: Vector2, radius: float) -> PackedVector2Array:
		return PackedVector2Array([at+Vector2(0,-radius),at+Vector2(radius,0),at+Vector2(0,radius),at+Vector2(-radius,0),at+Vector2(0,-radius)])

	func _draw_diamond(at: Vector2, radius: float, fill: Color, ink: Color) -> void:
		var points := _diamond(at,radius)
		points.remove_at(4)
		draw_colored_polygon(points,fill)
		draw_polyline(_diamond(at,radius),ink,1.8,true)

	func _draw_check(at: Vector2) -> void:
		draw_circle(at,8.5,HarborUI.INK,true,-1.0,true)
		draw_polyline(PackedVector2Array([at+Vector2(-4,0),at+Vector2(-1,3),at+Vector2(4,-3)]),accent,1.4,true)

	func _draw_lock(point: Vector2, ink: Color) -> void:
		draw_circle(point,9.0,HarborUI.INK,true,-1.0,true)
		draw_arc(point,4.0,PI,TAU,14,ink,1.3,true)
		draw_rect(Rect2(point+Vector2(-4.7,0),Vector2(9.4,6.0)),ink,false,1.3)
