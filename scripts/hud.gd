class_name GameHUD
extends CanvasLayer

const INK := Color("0b1919")
const PANEL := Color("172b2a")
const LINE := Color("36524d")
const PAPER := Color("f0e9d8")
const MUTED := Color("b1c0b8")
const ORANGE := Color("f4b078")
const MINT := Color("94d4be")
var RARITIES: Array[Color] = []
const RARITY_NAMES = GameCatalog.RARITY_NAMES
const KeyBindings := preload("res://scripts/key_bindings.gd")

var game: Node
var state: SurvivalState
var world: IslandWorld
var canvas: Control
var item_hover
var module_drag
var time_label: Label
var raid_label: Label
var raid_boss_count_label: Label
var chart_boss_count_label: Label
var medicine_buffs: HFlowContainer
var medicine_buff_icons: Dictionary = {}
var equipment_scroll: ScrollContainer
var inventory_button: Button
var build_button: Button
var journal_button: Button
var growth_button: Button
var level_label: Label
var weight_label: Label
var weapon_label: Label
var ammo_label: Label
var interaction_label: Label
var mission_label: Label
var mission_detail: Label
var build_label: Label
var vitals: Dictionary = {}
var minimap: Control
var expanded_map: Control
var terrain_legend: Control
var modal: Control
var modal_body: VBoxContainer
var new_journey_confirmation: Control
var pending_profile_slot:int=1
var pending_profile_name:String=""
var medicine_card:PanelContainer
var medicine_label:Label
var medicine_bar:ProgressBar
var medicine_icon:ItemIcon
var panel_name: String = ""
var selected_uid: String = ""
var category: String = "all"
var build_tab: String = "build"
var journal_tab: String = "story"
var forge_code_draft := ""
var forge_code_feedback := ""
var notifications: Array = []
var toast_box: VBoxContainer
var _refresh_time: float = 0.0
var _signature: String = ""
var _dirty: bool = false
var inventory_grid: InventoryGrid
var inventory_detail: VBoxContainer
var equipment_targets: Dictionary = {}
var storage_target: Control
var zone_title: Label
var chapter_label: Label
var base_ui: BaseUI
var coop_ui: CoopUI
var workspace_viewport: Vector2 = Vector2.ZERO
var loot_sort_value: bool = false
var raid_clock_card: PanelContainer
var raid_clock: Label
var extraction_bar: ProgressBar
var interaction_card: PanelContainer
var combat_status: Label
var combat_hint: Label
var focus_notice: Label
var external_grid: ExternalItemGrid
var selected_external_key: String=""
var selected_external_source: String=""
var external_page: int=0
var external_page_label: Label
var modal_status_label: Label
var status_text: String=""
var status_time: float=0.0
var quality_controls: Array=[]
var quality_clock: float=0.0
const Instruments := preload("res://scripts/field_instruments.gd")
const OperatorSkillRing = preload("res://scripts/operator_skill_ring.gd")
var operator_button: OperatorSkillRing
var weapon_quality_frame: Node2D
var combat_weapon_icon: ItemIcon
const BossCombatGauge = preload("res://scripts/boss_combat_gauge.gd")
const ForgeRooms := preload("res://scripts/forge_rooms.gd")
const ChallengeRules = preload("res://scripts/boss_challenge_rules.gd")
var boss_card: BossCombatGauge
var boss_name_label: Label
var boss_state_label: Label
var boss_values: Label
var settings_return_panel:String="intro"
var settings_draft:Dictionary={}
var settings_page := "presentation"
var _binding_capture := ""
var _binding_feedback: Label
var _binding_buttons: Dictionary = {}
var last_mouse_event_position := Vector2.INF
var menu_profile_slot := 0
var menu_page:String="home"
var redemption_filter:String="coins"
const MenuUI=preload("res://scripts/menu_ui.gd")
const HarborInventory = preload("res://scripts/lighthouse_ui.gd")
var test_banner:PanelContainer

const IslandMap = preload("res://scripts/lighthouse_minimap.gd")
const HarborUI = preload("res://scripts/lighthouse_ui.gd")
var stowed_weapon_card: PanelContainer
var stowed_weapon_name: Label
var stowed_weapon_icon: ItemIcon
var stowed_ammo: Label
var map_mission_card: PanelContainer
var field_map_card: PanelContainer
var field_hud: Control
var low_health_feedback := preload("res://scripts/low_health_feedback.gd").new()
var field_sidebar: VBoxContainer
var raid_warning: PanelContainer
var raid_warning_text: Label
var raid_warning_seconds := 0.0

func setup(game_node: Node, survival: SurvivalState, island: IslandWorld) -> void:
	game = game_node
	RARITIES.clear()
	for value in GameCatalog.RARITY_COLORS:RARITIES.append(Color(value))
	state = survival
	world = island
	layer = 10
	canvas = Control.new()
	canvas.name = "HUD"
	var ui_font: Font = load("res://assets/NotoSansCJKsc-Regular.otf")
	var ui_theme := Theme.new()
	ui_theme.default_font = ui_font
	ui_theme.default_font_size = 16
	ui_theme.set_color("font_color","Label",PAPER)
	ui_theme.set_stylebox("normal","LineEdit",_style(PANEL,LINE,10))
	ui_theme.set_stylebox("focus","LineEdit",_style(PANEL,MINT,10))
	ui_theme.set_color("font_color","LineEdit",PAPER)
	ui_theme.set_color("font_color","CheckButton",PAPER)
	ui_theme.set_stylebox("panel", "PopupMenu", HarborUI.panel_style(HarborUI.INK, HarborUI.BRASS, 4))
	ui_theme.set_stylebox("hover", "PopupMenu", HarborUI.panel_style(HarborUI.PANEL, HarborUI.LINE, 6))
	ui_theme.set_color("font_color", "PopupMenu", HarborUI.PAPER)
	ui_theme.set_color("font_hover_color", "PopupMenu", HarborUI.AMBER)
	ui_theme.set_color("font_disabled_color", "PopupMenu", HarborUI.MUTED.darkened(0.26))
	ui_theme.set_stylebox("slider", "HSlider", HarborUI.panel_style(Color("263941"), HarborUI.LINE, 2))
	ui_theme.set_stylebox("grabber_area", "HSlider", HarborUI.panel_style(HarborUI.BRASS, HarborUI.BRASS, 2))
	ui_theme.set_stylebox("grabber_area_highlight", "HSlider", HarborUI.panel_style(HarborUI.AMBER, HarborUI.AMBER, 2))
	ui_theme.set_stylebox("scroll","VScrollBar",_style(INK,INK,0))
	ui_theme.set_stylebox("grabber","VScrollBar",_style(LINE,LINE,0))
	ui_theme.set_stylebox("grabber_highlight","VScrollBar",_style(MINT,MINT,0))
	ui_theme.set_constant("minimum_grabber_size","VScrollBar",32)
	canvas.theme = ui_theme
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	item_hover = preload("res://scripts/item_hover.gd").new()
	item_hover.setup(self)
	canvas.add_child(item_hover)
	module_drag = preload("res://scripts/module_drag.gd").new()
	module_drag.setup(self)
	canvas.add_child(module_drag)
	_build_hud()
	base_ui = BaseUI.new()
	base_ui.setup(self)
	coop_ui=CoopUI.new();coop_ui.setup(self)

func _style(bg: Color = PANEL, border: Color = LINE, padding: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding
	s.content_margin_bottom = padding
	return s

func _label(text: String, font_size: int = 15, color: Color = PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _quality_text(text:String,points:int,entry:Dictionary,wrap:bool=false) -> Label:
	var label:Label=_paragraph(text,points,ItemArt.display_color(entry)) if wrap else _label(text,points,ItemArt.display_color(entry))
	_bind_quality(label,entry)
	return label

func _bind_quality(control:Control,entry:Dictionary) -> void:
	control.set_meta("quality_entry",entry)
	control.add_theme_color_override("font_color",ItemArt.display_color(entry))
	if control == weapon_label or GameCatalog.quality_tier(entry) == 6:
		quality_controls.append(weakref(control))

func _animate_quality_controls(delta:float) -> void:
	quality_clock+=delta
	if quality_clock<0.10:return
	quality_clock=0.0
	for index in range(quality_controls.size()-1,-1,-1):
		var control=quality_controls[index].get_ref()
		if not is_instance_valid(control):quality_controls.remove_at(index);continue
		if control.is_visible_in_tree() and GameCatalog.quality_tier(control.get_meta("quality_entry",{}))==6:
			control.add_theme_color_override("font_color",ItemArt.rainbow_color())
			if control is Button:control.add_theme_color_override("font_hover_color",ItemArt.rainbow_color(0.08))

class RainbowFrame:
	extends Node2D
	var elapsed:float=0.0
	var border_padding:float=7.0
	var frame_owner:Control
	var element_id:=""
	var element_rank:=1
	func _process(delta:float):
		if not element_id.is_empty():return
		elapsed+=delta
		if elapsed>=0.10 and is_visible_in_tree():elapsed=0;queue_redraw()
	func _draw():
		var area:=Rect2(Vector2.ZERO,frame_owner.size).grow(border_padding)
		if element_id.is_empty():ItemArt.prism_border(self,area)
		else:ItemArt.Elemental.frame(self,area,element_id,1.0,element_rank)

func _rainbow_frame(parent:Control,padding:float=7.0,element_id:String="",element_rank:int=1) -> Node2D:
	var frame := RainbowFrame.new()
	frame.name = "PrismBorder"
	frame.border_padding = padding
	frame.frame_owner = parent
	frame.element_id=element_id
	frame.element_rank=element_rank
	frame.z_index = 2
	parent.add_child(frame)
	parent.resized.connect(frame.queue_redraw)
	return frame

func _paragraph(text: String, font_size: int = 16, color: Color = MUTED) -> Label:
	var l := _label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _button(text: String, callback: Callable, accent: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	var compact:bool=_inventory_workspace()
	b.custom_minimum_size.y = 30 if compact else 38
	b.add_theme_font_size_override("font_size", 13 if compact else 15)
	b.add_theme_color_override("font_color", ORANGE if accent else PAPER)
	b.add_theme_color_override("font_hover_color", PAPER)
	b.add_theme_color_override("font_pressed_color", PAPER)
	b.add_theme_color_override("font_disabled_color",Color("596a79"))
	if compact:
		HarborInventory.style_button(b, accent)
	elif panel_name != "":
		HarborUI.style_button(b, accent)
	else:
		var normal := HarborUI.round_edges(_style(Color("302a22") if accent else Color("152331"), ORANGE if accent else LINE, 10))
		if accent:
			normal.border_width_left = 3
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", HarborUI.round_edges(_style(Color("263a49"), MINT, 10)))
		b.add_theme_stylebox_override("pressed", HarborUI.round_edges(_style(Color("354854"), ORANGE, 10)))
		b.add_theme_stylebox_override("disabled", HarborUI.round_edges(_style(Color("0e1721"), Color("1d2b38"), 10)))
		b.add_theme_stylebox_override("focus", HarborUI.round_edges(_style(Color.TRANSPARENT, MINT, 10)))
	b.pressed.connect(callback)
	return b

func _section(parent:Node,number:String,title:String,detail:String="") -> void:
	if _inventory_workspace():
		carry_heading(parent, title)
		return
	var row:=_hbox(parent,10)
	var marker:=_label(number,12,ORANGE);marker.custom_minimum_size=Vector2(28,22);row.add_child(marker)
	var heading:=_label(title,16,PAPER);heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(heading)
	if detail!="":row.add_child(_label(detail,11,MUTED))
	var line:=HSeparator.new();line.add_theme_stylebox_override("separator",_style(LINE,LINE,0));parent.add_child(line)

func carry_heading(parent: Node, title: String) -> void:
	var row := _hbox(parent, 7)
	var marker := ColorRect.new()
	marker.color = HarborInventory.AMBER
	marker.custom_minimum_size = Vector2(3, 14)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(marker)
	row.add_child(_label(title, 16, HarborInventory.PAPER))

func _panel(parent: Node, minimum: Vector2 = Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = minimum
	p.add_theme_stylebox_override("panel", _style(Color(0.055,0.085,0.13,0.97),LINE,12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _vbox(parent: Node, separation: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v

func _hbox(parent: Node, separation: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h

func _spacer(parent: Node, height: float = 12) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)
	return spacer

func _build_hud() -> void:
	field_hud = Control.new()
	field_hud.name = "FieldHUD"
	field_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(field_hud)
	field_hud.hide()
	low_health_feedback.name = "LowHealthFeedback"
	low_health_feedback.play_heartbeat = game.audio.play_sfx
	field_hud.add_child(low_health_feedback)
	var brand_panel := PanelContainer.new()
	brand_panel.name="FieldIdentity"
	brand_panel.position=Vector2(22,18)
	brand_panel.custom_minimum_size.x=250
	Instruments.plate(brand_panel,HarborUI.BRASS,12,.74)
	brand_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field_hud.add_child(brand_panel)
	var brand := _vbox(brand_panel,3)
	var identity := _hbox(brand,14)
	identity.add_child(HarborUI.heading(_label("余潮信标",16,HarborUI.PAPER)))
	time_label=_label("第 01 天  08:00",12,MUTED)
	identity.add_child(time_label)
	raid_label=_label("",14,ORANGE)
	brand.add_child(raid_label)
	raid_boss_count_label = _label("",13,IslandMap.BOSS_INK)
	raid_boss_count_label.name = "RaidBossesRemaining"
	raid_boss_count_label.hide()
	brand.add_child(raid_boss_count_label)
	medicine_buffs=HFlowContainer.new()
	medicine_buffs.name="ActiveMedicine"
	medicine_buffs.add_theme_constant_override("h_separation",5)
	brand.add_child(medicine_buffs)
	medicine_buffs.hide()
	var top_buttons := HBoxContainer.new()
	top_buttons.alignment=BoxContainer.ALIGNMENT_BEGIN
	top_buttons.add_theme_constant_override("separation",6)
	brand.add_child(top_buttons)
	raid_clock_card=PanelContainer.new()
	raid_clock_card.name="FieldClock"
	raid_clock_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	raid_clock_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	raid_clock_card.offset_left=-66
	raid_clock_card.offset_right=66
	raid_clock_card.offset_top=16
	raid_clock_card.offset_bottom=52
	Instruments.plate(raid_clock_card,HarborUI.AMBER,4,.72)
	field_hud.add_child(raid_clock_card)
	raid_clock=_label("",20,HarborUI.PAPER)
	raid_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	raid_clock_card.add_child(raid_clock)
	raid_clock_card.hide()
	for entry in [["背包 TAB","inventory"],["建造 B","build"],["成长 C","skills"],["日志 J","journal"]]:
		var key: String=entry[1]
		var button:=HarborUI.button(self,entry[0],func():toggle_panel(key))
		button.custom_minimum_size.y=26
		button.add_theme_font_size_override("font_size",11)
		top_buttons.add_child(button)
		if key=="inventory":inventory_button=button
		if key=="build":build_button=button
		if key=="skills":growth_button=button
		if key=="journal":journal_button=button
	var right := VBoxContainer.new()
	field_sidebar=right
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left=-257;right.offset_right=-22;right.offset_top=20
	right.add_theme_constant_override("separation",7)
	right.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field_hud.add_child(right)
	var map_card:=_panel(right)
	field_map_card=map_card
	Instruments.plate(map_card,HarborUI.LINE.lightened(.24),9,.78,true)
	var map_col:=_vbox(map_card,5)
	var map_head:=_hbox(map_col)
	zone_title=_label("雾岸岛",14,PAPER)
	zone_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map_head.add_child(zone_title);map_head.add_child(_label("N ↑",11,HarborUI.AMBER))
	minimap=IslandMap.new();minimap.owner_hud=self
	minimap.custom_minimum_size=Vector2(204,132)
	minimap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_col.add_child(minimap)
	map_card.tooltip_text="J / M 打开战术地图"
	terrain_legend=_terrain_legend(map_col);terrain_legend.visible=false
	var mission_card:=_panel(right)
	map_mission_card=mission_card
	Instruments.plate(mission_card,HarborUI.LINE,9,.72,true)
	var mission_col:=_vbox(mission_card,4)
	chapter_label=_label("01 / 回家的第一步",11,ORANGE)
	mission_col.add_child(chapter_label)
	mission_label=_paragraph("搜集物资，找到渡口",16,PAPER)
	mission_col.add_child(mission_label)
	mission_detail=_paragraph("沿道路向东北探索。",12,MUTED)
	mission_col.add_child(mission_detail)
	var health_card:=PanelContainer.new()
	health_card.name="CombatVitals"
	health_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	health_card.offset_left=22;health_card.offset_right=308
	health_card.offset_top=-143;health_card.offset_bottom=-18
	Instruments.plate(health_card,HarborUI.MUTED,12,.66)
	health_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field_hud.add_child(health_card)
	var status:=_vbox(health_card,5)
	var status_head:=_hbox(status,12)
	level_label=_label("LV.01",13,MINT)
	status_head.add_child(level_label)
	combat_status=_label("状态稳定",12,MUTED)
	combat_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	combat_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status_head.add_child(combat_status)
	for entry in [["health","生命",Color("f1a28d")],["shield","护盾",Color("8bcbec")],["stamina","体力",Color("a9debd")]]:
		var row:=_hbox(status,8)
		var text:=_label(entry[1]+" 100",13 if entry[0]=="health" else 12,entry[2])
		text.name = "Field_" + str(entry[0])
		text.custom_minimum_size.x=100
		row.add_child(text)
		var bar:=Instruments.Meter.new(entry[2])
		bar.custom_minimum_size.y=10 if entry[0]=="health" else 6
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.show_percentage=false;bar.max_value=100
		row.add_child(bar)
		vitals[entry[0]]={"label":text,"bar":bar,"name":entry[1]}
	weight_label=_label("",11,MUTED);status.add_child(weight_label)
	operator_button=OperatorSkillRing.new()
	operator_button.pressed.connect(func():game.use_operator_skill())
	operator_button.name="OperatorSkill"
	operator_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	operator_button.offset_left=322;operator_button.offset_right=408
	operator_button.offset_top=-104;operator_button.offset_bottom=-18
	field_hud.add_child(operator_button)
	var weapons := VBoxContainer.new()
	weapons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	weapons.offset_left=-326;weapons.offset_right=-22
	weapons.offset_top=-18;weapons.offset_bottom=-18
	weapons.grow_vertical=Control.GROW_DIRECTION_BEGIN
	weapons.mouse_filter=Control.MOUSE_FILTER_IGNORE
	weapons.add_theme_constant_override("separation",4)
	field_hud.add_child(weapons)
	var weapon_card:=PanelContainer.new()
	weapon_card.name="CombatWeapon"
	Instruments.plate(weapon_card,HarborUI.BRASS,11,.72,true)
	weapon_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	weapons.add_child(weapon_card)
	weapon_quality_frame=_rainbow_frame(weapon_card,0);weapon_quality_frame.visible=false
	var weapon:=_vbox(weapon_card,4)
	weapon_label=_label("徒手",14,HarborUI.PAPER)
	weapon_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	weapon.add_child(weapon_label)
	var ammo_row:=_hbox(weapon,12)
	combat_weapon_icon=_combat_icon(ammo_row,Vector2(104,31))
	ammo_label=_label("近战",24,HarborUI.PAPER)
	ammo_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ammo_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	ammo_row.add_child(ammo_label)
	combat_hint=_label("",11,HarborUI.MUTED);weapon.add_child(combat_hint)
	stowed_weapon_card=_panel(weapons)
	stowed_weapon_card.name="CombatStowedWeapon"
	Instruments.plate(stowed_weapon_card,HarborUI.LINE,8,.63,true)
	var stowed_row:=_hbox(stowed_weapon_card,6)
	stowed_weapon_icon=_combat_icon(stowed_row,Vector2(68,23))
	stowed_weapon_name=_label("",12,HarborUI.PAPER)
	stowed_weapon_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stowed_weapon_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stowed_row.add_child(stowed_weapon_name)
	stowed_ammo=_label("",12,HarborUI.MUTED);stowed_row.add_child(stowed_ammo)
	stowed_weapon_card.hide()
	interaction_card=PanelContainer.new()
	interaction_card.name="CombatInteraction"
	interaction_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	interaction_card.offset_left=-242;interaction_card.offset_right=242
	interaction_card.offset_top=-82;interaction_card.offset_bottom=-22
	Instruments.plate(interaction_card,HarborUI.AMBER,12,.82)
	interaction_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field_hud.add_child(interaction_card)
	interaction_label=_paragraph("",15,PAPER)
	interaction_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	interaction_label.custom_minimum_size.y=36
	interaction_label.size_flags_vertical=Control.SIZE_EXPAND_FILL
	interaction_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	interaction_label.max_lines_visible=2
	interaction_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var interaction_stack:=_vbox(interaction_card,2)
	interaction_stack.add_child(interaction_label)
	extraction_bar=ProgressBar.new()
	extraction_bar.name="ExtractionProgress"
	extraction_bar.show_percentage=false
	extraction_bar.max_value=5
	extraction_bar.custom_minimum_size.y=5
	extraction_bar.add_theme_stylebox_override("background",_style(HarborUI.LINE,HarborUI.LINE,0))
	extraction_bar.add_theme_stylebox_override("fill",_style(MINT,MINT,0))
	interaction_stack.add_child(extraction_bar)
	extraction_bar.hide()
	build_label=_label("",14,ORANGE)
	build_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	build_label.offset_left=-360;build_label.offset_right=360
	build_label.offset_top=70;build_label.offset_bottom=98
	build_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	field_hud.add_child(build_label)
	focus_notice=_label("窗口已失去焦点 · 游戏暂停",17,PAPER)
	focus_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	focus_notice.offset_left=-250;focus_notice.offset_right=250
	focus_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	focus_notice.add_theme_color_override("font_shadow_color",INK)
	focus_notice.add_theme_constant_override("shadow_offset_x",2)
	focus_notice.add_theme_constant_override("shadow_offset_y",2)
	focus_notice.visible=false
	canvas.add_child(focus_notice)
	test_banner=PanelContainer.new();test_banner.name="TestSandboxBanner";test_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM);test_banner.offset_left=-235;test_banner.offset_right=235;test_banner.offset_top=-148;test_banner.offset_bottom=-104;test_banner.add_theme_stylebox_override("panel",_style(Color("352719"),ORANGE,7));canvas.add_child(test_banner)
	var test_row:=_hbox(test_banner,14);var test_text:=_label("临时测试 · 不保存",16,ORANGE);test_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;test_row.add_child(test_text);test_row.add_child(_button("退出测试",func():game.exit_test_sandbox()));test_banner.visible=false
	medicine_card=PanelContainer.new();medicine_card.name="MedicineProgress";medicine_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM);medicine_card.offset_left=-230;medicine_card.offset_right=230;medicine_card.offset_top=-238;medicine_card.offset_bottom=-162;medicine_card.add_theme_stylebox_override("panel",_style(Color("172b2a"),MINT,10));canvas.add_child(medicine_card)
	var treatment:=_vbox(medicine_card,6);var treatment_row:=_hbox(treatment,10)
	medicine_icon=ItemIcon.new()
	medicine_icon.setup(state,game)
	medicine_icon.custom_minimum_size=Vector2(36,32)
	treatment_row.add_child(medicine_icon)
	medicine_label=_label("",16,PAPER);medicine_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;treatment_row.add_child(medicine_label);var cancel_medicine:=_button("取消 / H",func():game.cancel_medicine());cancel_medicine.name="CancelMedicine";treatment_row.add_child(cancel_medicine)
	medicine_bar=ProgressBar.new();medicine_bar.max_value=1;medicine_bar.show_percentage=false;medicine_bar.custom_minimum_size.y=6;medicine_bar.add_theme_stylebox_override("background",_style(LINE,LINE,0));medicine_bar.add_theme_stylebox_override("fill",_style(MINT,MINT,0));treatment.add_child(medicine_bar);medicine_card.visible=false
	_build_boss_hud()
	raid_warning=PanelContainer.new()
	raid_warning.name="RaidTimeWarning"
	raid_warning.mouse_filter=Control.MOUSE_FILTER_IGNORE
	raid_warning.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	raid_warning.offset_left=-136;raid_warning.offset_right=136
	raid_warning.offset_top=58;raid_warning.offset_bottom=98
	raid_warning.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("172936",0.94),HarborUI.AMBER,12,true))
	field_hud.add_child(raid_warning)
	raid_warning_text=_label("",18,HarborUI.AMBER)
	raid_warning_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	raid_warning.add_child(raid_warning_text)
	raid_warning.hide()
	toast_box=VBoxContainer.new();toast_box.z_index=100
	toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	toast_box.offset_left=26;toast_box.offset_right=326
	toast_box.offset_top=-25;toast_box.offset_bottom=200
	toast_box.custom_minimum_size.x=300
	toast_box.add_theme_constant_override("separation",6)
	toast_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(toast_box)

func _combat_icon(parent: Control, dimensions: Vector2) -> ItemIcon:
	var icon := ItemIcon.new()
	icon.setup(state,game)
	icon.custom_minimum_size = dimensions
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

func _refresh_combat_icon(icon: ItemIcon, entry: Dictionary, quality: int) -> void:
	var appearance := [entry.get("id", ""), quality,entry.get("element",""), GameCatalog.Elemental.stage(entry), entry.get("attachments", {}).hash(), entry.get("weapon_skin", {}).hash(), entry.get("operator_weapon",false),entry.get("saber_mode","white")]
	icon.entry = entry
	if icon.get_meta("combat_appearance", []) != appearance:
		icon.set_meta("combat_appearance", appearance)
		icon.queue_redraw()

func _build_boss_hud() -> void:
	boss_card=BossCombatGauge.new()
	boss_card.name="CombatBoss"
	boss_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	boss_card.offset_left=-BossCombatGauge.SIZE.x-22
	boss_card.offset_right=-22
	boss_card.offset_top=18
	boss_card.offset_bottom=18+BossCombatGauge.SIZE.y
	field_hud.add_child(boss_card)
	boss_name_label=_boss_caption(Vector2(26,10),17,PAPER)
	boss_name_label.size.x=202
	boss_values=_boss_caption(Vector2(231,15),11,PAPER)
	boss_values.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	boss_state_label=_boss_caption(Vector2(32,63),13,ORANGE)
	boss_card.hide()

func _boss_caption(origin: Vector2, font_size: int, tint: Color) -> Label:
	var caption := _label("",font_size,tint)
	boss_card.add_child(caption)
	caption.position=origin
	caption.size.x=306.0-origin.x+26.0
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return caption

func _refresh_boss_hud() -> void:
	if panel_name!="":
		boss_card.hide()
		return
	var challenge: bool=game.is_boss_challenge()
	var target: Dictionary={}
	var in_foundry := not world.forge_room.is_empty()
	var distance: float=INF if challenge or in_foundry else 900.0
	for enemy in game.zombies:
		if str(enemy.get("kind",""))!="boss" or float(enemy.get("health",0))<=0:continue
		var engaged: bool=float(enemy.get("alert",0))>0 or float(enemy.get("phase",0))>0 or float(enemy.get("charge_time",0))>0 or enemy.get("leashing",false)==true
		var next_distance: float=game.player_pos.distance_to(enemy.get("pos",game.player_pos))
		if (engaged or in_foundry) and next_distance<distance:
			target=enemy
			distance=next_distance
	boss_card.visible=not target.is_empty()
	if not is_equal_approx(field_sidebar.offset_top,20.0) and target.is_empty():field_sidebar.offset_top=20.0
	if target.is_empty():return
	var top := 60.0 if field_hud.size.x<1160.0 and not challenge else 18.0
	boss_card.offset_top=top
	boss_card.offset_bottom=top+BossCombatGauge.SIZE.y
	field_sidebar.offset_top=top+BossCombatGauge.SIZE.y+7.0
	var variant := str(target.get("boss_variant",""))
	var profile := RaidCatalog.boss_profile(variant)
	var accent := Color(profile.color)
	boss_name_label.text=str(profile.name)+(" · 第二阶段" if int(target.get("boss_form",1))==2 else "")
	boss_name_label.add_theme_color_override("font_color",accent.lightened(.28))
	var life := float(target.health)
	var life_max := float(target.get("max_health",1))
	var guard := 0.0
	var guard_max := 0.0
	var time_bar := -1.0
	var protected: bool=float(target.get("boss_rebirth",0))>0.0 or target.get("dungeon_invulnerable",false)==true
	var trial_threshold := 0.0
	if challenge:
		var run = game.boss_challenge_run
		var trial_seconds: float=run.barrage.trial_remaining()
		life=run.remaining_health()
		life_max=run.total_health()
		protected=protected or run.in_trial
		trial_threshold=run.next_trial_threshold()
		time_bar=clampf(trial_seconds/(run.barrage.Trials.STEPS*run.barrage.STEP),0.0,1.0) if run.in_trial else -1.0
		boss_state_label.text = str(run.action)
		if run.in_trial:
			var total_trials := ChallengeRules.trial_thresholds(run.difficulty).size()
			boss_state_label.text = "%s · %d/%d · 无敌 %.1fs" % [run.action,run.completed_trials,total_trials,trial_seconds]
		var aggressive: bool=run.barrage.enraged and not run.recovering and not run.in_trial
		if aggressive and not run.action.begins_with("连携") and not run.action.begins_with("狂暴"):
			boss_state_label.text="狂暴 · "+str(run.action)
		boss_state_label.add_theme_color_override("font_color",ORANGE.lightened(.35) if protected or aggressive else MINT if run.recovering else PAPER)
	else:
		guard=float(target.get("shield",0))
		guard_max=float(target.get("shield_max",0))
		boss_state_label.text=_field_boss_action(target)
		boss_state_label.add_theme_color_override("font_color",PAPER)
	boss_values.text="%s / %s"%[_boss_value(life),_boss_value(life_max)]
	if guard_max>0.0:boss_state_label.text+="    ·    护盾 %s / %s"%[_boss_value(guard),_boss_value(guard_max)]
	boss_card.update_state(str(target.get("id","")),variant,accent,life,life_max,guard,guard_max,protected,trial_threshold,time_bar)

func _field_boss_action(target: Dictionary) -> String:
	if not world.forge_room.is_empty():
		var warning := float(target.get("forge_timer",0.0))
		if warning>0.0:
			if target.get("forge_disabled",false):return "机关已截断本次攻击"
			return "%s · %.1f 秒"%[ForgeRooms.cast_name(target),warning]
		if float(target.get("forge_exposure",0.0))>0.0:return "护面破绽 · %.1f 秒"%float(target.forge_exposure)
		if float(target.get("forge_flash",0.0))>0.0:return ForgeRooms.cast_name(target)
		return "准备出招"
	if float(target.get("boss_rebirth",0))>0.0:return "第二阶段觉醒"
	if target.get("leashing",false):return "正在返回领地"
	if float(target.get("phase",0))>0.0:
		var actions := {"hell_fan":"熔翼扇波","hell_pillars":"炼狱火柱","holy_cross":"圣光十字","judgment_ring":"裁决环","slam":"重击","fan":"扇形攻击","frost_ring":"冰霜环","captain_burst":"连射","mortar":"迫击","toxic_lob":"污染弹","flame_cross":"烈焰十字","prism_lance":"棱镜光束","storm_marks":"雷暴印记","dual_barrage":"双重弹幕","charge":"冲锋"}
		return "%s · 蓄力 %.1fs"%[actions.get(str(target.get("boss_action","idle")),"攻击"),float(target.phase)]
	if float(target.get("charge_time",0))>0.0:return "冲锋中"
	return "机制保护中" if target.get("dungeon_invulnerable",false) else "交战中"

func _boss_value(value: float) -> String:
	return "%.1f万"%(value/10000.0) if value>=100000.0 else str(roundi(value))

func warn_raid_timeout(remaining: float) -> void:
	var seconds := ceili(remaining)
	raid_warning_text.text = "撤离窗口  %02d:%02d  ·  请前往撤离点" % [seconds/60, seconds%60]
	raid_warning_seconds = 5.0
	raid_warning.show()

func _refresh_medicine_buffs() -> void:
	for family in medicine_buff_icons.keys():
		if state.buffs.has(family):continue
		var old: Control = medicine_buff_icons[family].card
		medicine_buffs.remove_child(old)
		old.queue_free()
		medicine_buff_icons.erase(family)
	for family in state.buffs:
		var effect: Dictionary = state.buffs[family]
		var id := str(effect.get("item_id",family))
		var data: Dictionary = state.catalog.get(id,{})
		if data.is_empty():continue
		if not medicine_buff_icons.has(family):
			var card := _panel(medicine_buffs)
			card.mouse_filter=Control.MOUSE_FILTER_PASS
			var row := _hbox(card,3)
			var icon := ItemIcon.new()
			icon.setup(state,game)
			icon.custom_minimum_size=Vector2(18,18)
			row.add_child(icon)
			var countdown := _label("",11,PAPER)
			row.add_child(countdown)
			medicine_buff_icons[family]={"card":card,"icon":icon,"countdown":countdown}
		var badge: Dictionary = medicine_buff_icons[family]
		var seconds := ceili(float(effect.remaining))
		badge.countdown.text="%d:%02d"%[seconds/60,seconds%60]
		if badge.icon.entry.get("id","")!=id:
			badge.icon.entry={"id":id,"qty":1,"rarity":int(data.get("rarity",0))}
			var tint := GameCatalog.quality_color(badge.icon.entry)
			badge.card.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("172633"),Color(tint,0.54),3))
			badge.card.tooltip_text=str(data.name)+"\n"+GameCatalog.medicine_effect_text(data)
			badge.countdown.add_theme_color_override("font_color",tint)
			badge.icon.queue_redraw()
	medicine_buffs.visible=not medicine_buff_icons.is_empty()

func refresh(delta: float) -> void:
	if state == null:
		return
	_animate_quality_controls(delta)
	if coop_ui!=null:coop_ui.poll(delta)
	_refresh_time += delta
	status_time=maxf(0.0,status_time-delta)
	if is_instance_valid(modal_status_label):modal_status_label.visible=status_time>0
	var show_field:bool=game.session_started and not game.uses_shelter_menu()
	field_hud.visible=show_field
	low_health_feedback.update_feedback(state.health / maxf(1.0, state.max_health()), show_field and not game.paused, delta)
	if not game.in_raid:raid_warning_seconds=0.0
	raid_warning_seconds=maxf(0.0,raid_warning_seconds-delta)
	raid_warning.visible=raid_warning_seconds>0.0 and panel_name==""
	toast_box.visible=panel_name=="" and not show_field
	if show_field and not notifications.is_empty():
		for entry in notifications:entry.node.queue_free()
		notifications.clear()
	for entry in notifications:
		entry.time -= delta
		entry.node.modulate.a = clampf(entry.time, 0.0, 1.0)
	for i in range(notifications.size() - 1, -1, -1):
		if notifications[i].time <= 0:
			notifications[i].node.queue_free()
			notifications.remove_at(i)
	if _refresh_time < 0.15:
		return
	_refresh_time = 0
	test_banner.visible=game.test_sandbox_active() and panel_name==""
	if show_field:
		_refresh_field_readouts()
	else:
		boss_card.hide()
		medicine_card.hide()
		focus_notice.hide()
	if panel_name!="":
		var signature := _state_signature()
		if (_dirty or signature!=_signature) and module_drag.source == null and not ((is_instance_valid(inventory_grid) and inventory_grid.pending_uid!="") or (is_instance_valid(external_grid) and external_grid.pending_uid!="") or (base_ui.tab=="warehouse" and is_instance_valid(base_ui.warehouse_grid) and base_ui.warehouse_grid.pending_uid!="")):
			_signature=signature
			_dirty=false
			if workspace_viewport!=get_viewport().get_visible_rect().size or panel_name!="base" or not base_ui.refresh_visible_state():_rebuild_panel()

func _refresh_field_readouts() -> void:
	_refresh_boss_hud()
	var challenge: bool = game.is_boss_challenge()
	var training: bool = game.tutorial_active()
	field_hud.get_node("FieldIdentity").visible=not training
	var hour := int(state.day_time) % 24
	var minute := int(fmod(state.day_time, 1.0) * 60)
	var day := 1 + int(state.day_time / 24.0)
	time_label.text = "第 %02d 天  %02d:%02d" % [day, hour, minute]
	raid_label.visible = game.game_mode != "classic"
	var in_operation: bool = game.game_mode == "extraction" and game.in_raid
	raid_boss_count_label.visible = in_operation and not training and not challenge and panel_name.is_empty() and RaidCatalog.maps().has(world.zone_id)
	time_label.visible = not in_operation
	raid_clock_card.visible=in_operation and panel_name.is_empty()
	build_button.visible = not in_operation
	journal_button.visible=not challenge
	growth_button.visible=not challenge
	inventory_button.text="背包 "+game.binding_label("inventory")
	var build_label_text := "地牢成长" if game.game_mode=="dungeon" else "强化工坊" if game.game_mode=="extraction" else "建造"
	build_button.text=build_label_text+" "+game.binding_label("workshop")
	journal_button.text=("地图 " if game.game_mode!="classic" else "日志 ")+game.binding_label("map")
	growth_button.text="成长 "+game.binding_label("growth")
	if game.game_mode == "extraction":
		if game.in_raid:
			var remaining: int = ceili(game.raid_remaining())
			var mode_label: String = game.boss_challenge_run.label() if challenge else RaidCatalog.tier_label(game.raid_tier,game.active_raid_depth())
			var arena_name:String=RaidCatalog.maps()[game.boss_challenge_run.zone()].name if challenge else world.zone_name
			raid_label.text = "%s  /  %s" % [arena_name,mode_label]
			raid_clock.text = "%02d:%02d" % [remaining / 60,remaining % 60]
			raid_clock.add_theme_color_override("font_color",Color("f09c88") if remaining<=300 else HarborUI.PAPER)
			raid_label.add_theme_color_override("font_color",Color("eb867c") if remaining<=300 else ORANGE)
		else:
			raid_label.text = "基地账户  " + _money(game.expedition.credits)
			raid_label.add_theme_color_override("font_color",MINT)
	if game.game_mode=="dungeon":raid_label.text="地牢挑战 · 成长 / 战斗 / 随机祝福";raid_label.add_theme_color_override("font_color",MINT)
	operator_button.visible=game.game_mode=="extraction" and game.in_raid and panel_name==""
	if operator_button.visible and game.get("operators")!=null:
		var skill:Dictionary=game.operators.info()
		var active:float=float(skill.get("active_remaining",0));var cooldown:float=float(skill.get("cooldown",0))
		var charges := int(skill.get("charges",0))
		var status := "生效 %.1f 秒"%active if active>0 else "技能就绪"
		if skill.id=="weichong":
			status="松开%s闪现"%game.binding_label("skill") if skill.aiming else "%d / %d 次"%[charges,int(skill.max_charges)]
			if not skill.aiming and cooldown>0:status+="  ·  充能 %.1f 秒"%cooldown
			if active>0:status+="  ·  无敌 %.1f 秒"%active
		elif cooldown>0:
			status=("生效 %.1f 秒 · "%active if active>0 else "")+"冷却 %.1f 秒"%cooldown
		if skill.id=="xuanwu" and active>0:
			status="玄甲 %d/%d  ·  剩余 %.1f 秒"%[int(skill.shield),int(skill.shield_capacity),active]
		if challenge:
			var uses_left: int = int(skill.get("challenge_uses",0))
			status="本场技能已用完" if uses_left==0 and active<=0 else status+" · 剩 %d / 3"%uses_left
		var recast := bool(skill.get("can_recast",false))
		if recast:
			var input_hint := ("松开" if bool(skill.get("aiming",false)) else "再次按")+str(game.binding_label("skill"))
			status=input_hint+" · "+str(skill.get("recast_name","觉醒技能"))
		elif skill.id=="weichong" and game.operators.blink_recall_aiming:
			status="回航锚点已消失"
		elif skill.id=="dualgun" and bool(skill.get("awakened",false)) and active>0.0:
			status="神枪 %.1f 秒 · 回响 %d / 3"%[active,int(skill.echo_streak)]
		operator_button.update_skill(skill,status,game.binding_label("skill"),game.raid_status.is_stunned())
	_refresh_medicine_buffs()
	var shield_max := state.max_shield()
	for key in vitals:
		vitals[key].label.get_parent().visible=key!="shield" or shield_max>0.0
		var value: float = state.get(key)
		vitals[key].bar.max_value=maxf(1.0,shield_max) if key=="shield" else state.max_health() if key=="health" else state.max_stamina() if key=="stamina" else 100.0
		vitals[key].bar.value = value
		vitals[key].label.text = "护盾 %d/%d" % [int(value),int(shield_max)] if key=="shield" else "%s  %d/%d" % [vitals[key].name,int(value),int(vitals[key].bar.max_value)] if key in ["health","stamina"] else "%s  %d" % [vitals[key].name,int(value)]
	level_label.text = "LV.%02d  %s" % [state.level, "+%d" % state.skill_points if state.skill_points > 0 else ""]
	var carried_weight := state.weight()
	var capacity := state.capacity()
	weight_label.text = ("急救 H · %d / 1"%int(game.boss_challenge_run.heal_available)) if challenge else "负重 %.1f / %.0f kg" % [carried_weight, capacity]
	weight_label.add_theme_color_override("font_color", ORANGE if carried_weight > capacity else HarborUI.MUTED)
	var equipped: Dictionary = game.combat_weapon()
	var divine := bool(equipped.get("operator_weapon",false))
	var quality := GameCatalog.quality_tier(equipped)
	_refresh_combat_icon(combat_weapon_icon, equipped, quality)
	var item: Dictionary = GameCatalog.items().get(equipped.get("id", ""), {})
	weapon_label.text = "神枪 · 双持" if divine else ("① " if state.active_weapon_slot == "weapon" else "② ") + str(item.get("name", "徒手")) + (" +%d" % equipped.get("upgrade",0) if int(equipped.get("upgrade",0))>0 else "")
	weapon_label.add_theme_color_override("font_color", ORANGE if divine else ItemArt.display_color(equipped))
	var element:=ItemArt.Elemental.element(equipped)
	var element_rank := GameCatalog.Elemental.stage(equipped)
	if weapon_quality_frame.element_id!=element or weapon_quality_frame.element_rank!=element_rank:
		weapon_quality_frame.element_id=element
		weapon_quality_frame.element_rank=element_rank
		weapon_quality_frame.queue_redraw()
	weapon_quality_frame.visible=quality==6 or not element.is_empty()
	var other_slot := "secondary" if state.active_weapon_slot == "weapon" else "weapon"
	var stowed := state.get_equipped(other_slot)
	stowed_weapon_card.visible = not stowed.is_empty()
	if stowed_weapon_card.visible:
		var stowed_data: Dictionary = GameCatalog.items().get(stowed.id, {})
		stowed_weapon_name.text = ("② " if other_slot == "secondary" else "① ") + str(stowed_data.get("name", ""))
		stowed_weapon_name.add_theme_color_override("font_color", ItemArt.display_color(stowed))
		stowed_ammo.text = str(stowed.get("ammo", 0)) if stowed_data.get("kind", "") == "gun" else "近战"
		_refresh_combat_icon(stowed_weapon_icon, stowed, GameCatalog.quality_tier(stowed))
	var stats: Dictionary = game.player_weapon_stats()
	if divine:
		ammo_label.text="∞"
		ammo_label.add_theme_color_override("font_color",ORANGE)
		combat_hint.text="无限弹药 · %.1f 秒后恢复原武器"%game.operators.divine_remaining
		combat_hint.add_theme_color_override("font_color",MUTED)
	elif stats.get("kind", "melee") == "gun":
		var rounds: int=int(equipped.get("ammo",0))
		var reserve: int=state.count_item(str(stats.get("ammo_type",""))) if not challenge else 0
		var self_loading:=GameCatalog.ForgeGear.uses_internal_magazine(item)
		ammo_label.text="%02d / ∞" % rounds if challenge or self_loading else "%02d / %02d" % [rounds,reserve]
		ammo_label.add_theme_color_override("font_color",Color("f18e82") if rounds==0 else PAPER)
		if challenge:
			combat_hint.text="空弹匣 · R 换弹" if rounds==0 else "统一弹药 · R 换弹"
		elif self_loading:
			if rounds==0:combat_hint.text="空弹匣 · R 装填"
			elif stats.get("forge_internal_ammo",false):combat_hint.text="内置弹药 3.3× · R 装填"
			else:combat_hint.text="强化专弹 4.5× · 备用 %d 发"%reserve
		else:
			combat_hint.text=("空弹匣 · R 换弹" if reserve>0 else "弹药耗尽 · 1 / 2 切换武器") if rounds==0 else "%s弹 · R 换弹" % RARITY_NAMES[clampi(int(equipped.get("ammo_rarity",0)),0,RARITIES.size()-1)]
		combat_hint.add_theme_color_override("font_color",ORANGE if rounds==0 else MUTED)
	else:
		ammo_label.text="近战  ·  %d" % stats.get("damage",10)
		ammo_label.add_theme_color_override("font_color",PAPER)
		combat_hint.text="左键挥击 · 1 / 2 切换武器"
		combat_hint.add_theme_color_override("font_color",MUTED)
		if float(stats.get("forge_set_ratio",0.0))>0.0:
			var set_element:String=GameCatalog.ForgeGear.ELEMENT_LABEL[stats.forge_set_element]
			combat_hint.text="五件套已激活 · 额外附加%s伤害"%set_element
			combat_hint.add_theme_color_override("font_color", stats.melee_tint.lightened(.3))
		if equipped.get("id","")==GameCatalog.LightsaberModes.WEAPON_ID:
			var mode := GameCatalog.LightsaberModes.profile(equipped)
			ammo_label.text="%s光  ·  %d"%[mode.label,stats.get("damage",10)]
			ammo_label.add_theme_color_override("font_color",mode.color)
			combat_hint.text="0 切换光色 · "+str(mode.hint)
			combat_hint.add_theme_color_override("font_color",mode.color)
	_refresh_combat_status(shield_max)
	vitals.health.label.add_theme_color_override("font_color",Color("ff9d90") if state.health<=25 else Color("f1a28d"))
	var action_hint: String = game.interaction_hint
	if action_hint.is_empty() and in_operation and not challenge and not training:
		action_hint = game.first_voyage_hint()
	interaction_label.text=action_hint
	extraction_bar.visible=game.extracting and in_operation and not challenge
	extraction_bar.value=game.extraction_progress
	if training and game.tutorial.extracting:
		extraction_bar.visible=true
		extraction_bar.value=game.tutorial.extract_time
	interaction_card.visible=(not action_hint.is_empty() or extraction_bar.visible) and panel_name==""
	focus_notice.visible=game.get("focus_paused")==true and panel_name==""
	var treatment:Dictionary=game.medicine_progress()
	medicine_card.visible=bool(treatment.get("active",false)) and panel_name==""
	if medicine_card.visible:
		medicine_label.text="%s · %.1f 秒"%[treatment.get("name","使用药品"),float(treatment.get("remaining",0))]
		medicine_bar.value=float(treatment.get("ratio",0))
		if medicine_icon.entry.get("id","")!=treatment.id or medicine_icon.entry.get("rarity",-1)!=treatment.rarity:
			medicine_icon.entry={"id":treatment.id,"rarity":treatment.rarity,"qty":1}
			var accent := GameCatalog.quality_color(medicine_icon.entry)
			medicine_label.add_theme_color_override("font_color",accent)
			medicine_bar.add_theme_stylebox_override("fill", _style(accent,accent,0))
			medicine_icon.queue_redraw()

	build_label.text = "建造模式  /  %s   ·   左键放置  ·  %s 旋转 · %s 拆除 · 右键取消" % [GameCatalog.builds().get(game.build_type, {}).get("name", ""),game.binding_label("rotate_build"),game.binding_label("demolish")] if game.build_mode else ""
	var quest: Dictionary = game.quest_info(false)
	chapter_label.text = str(quest.get("chapter", "归途"))
	mission_label.text = str(quest.get("title", "寻找回家的路"))
	mission_detail.text = str(quest.get("detail", "继续探索。"))
	chapter_label.visible = not in_operation
	field_map_card.visible=not challenge and panel_name!="journal"
	map_mission_card.visible = game.session_started and not challenge and not training and panel_name!="journal"
	mission_detail.visible=not in_operation or not world.forge_room.is_empty()
	if in_operation and not challenge and game.has_method("forge_task_view"):
		var task:Dictionary=game.forge_task_view()
		if not task.is_empty():
			if world.forge_room.is_empty() or task.done or task.failed:
				mission_label.text="%02d  %s"%[int(task.chapter),task.title]
				mission_detail.text=str(task.objective)
			elif task.kind=="gun":
				mission_detail.text=str(task.objective)
			mission_detail.visible=true
	zone_title.text = world.zone_name
	terrain_legend.visible=not in_operation and (not world.raid_water.is_empty() or not world.raid_hazards.is_empty())
	if panel_name == "" and not challenge:
		minimap.refresh_markers()
		if raid_boss_count_label.visible:
			_refresh_raid_boss_count(raid_boss_count_label,minimap)
	elif panel_name == "journal" and journal_tab == "map" and is_instance_valid(expanded_map):
		expanded_map.refresh_markers()
		if is_instance_valid(chart_boss_count_label):
			_refresh_raid_boss_count(chart_boss_count_label,expanded_map)

func _refresh_raid_boss_count(label: Label, map: Control) -> void:
	var remaining: int = map.living_boss_count()
	var caption := "剩余首领 %d" % remaining
	if game.is_test_forge_room():
		var practice:Vector2i=game.forge_boss_progress()
		caption="练习首领   %d / %d"%[practice.x,practice.y]
	elif game.get("forge_live") and game.in_raid:
		var interior:Vector2i=game.forge_boss_progress()
		if interior.y>0:
			var field:Vector2i=game.raid_boss_progress()
			caption="地表 %d / %d  ·  铸室 %d / %d"%[field.x,field.y,interior.x,interior.y]
	if label.text == caption:
		return
	label.text = caption
	label.add_theme_color_override("font_color",IslandMap.BOSS_INK if remaining > 0 else MINT)

func _refresh_combat_status(shield_max: float) -> void:
	var status = game.raid_status
	var effects := PackedStringArray()
	if status.is_stunned():effects.append("眩晕 %.1fs"%status.stun_remaining)
	if status.corrosion_stacks>0:effects.append("腐蚀×%d %.1fs"%[status.corrosion_stacks,status.corrosion_remaining])
	if status.blind_remaining>0:effects.append("致盲 %.1fs"%status.blind_remaining)
	if status.dart_remaining>0.0:effects.append("迟缓 %.1fs"%status.dart_remaining)
	if not effects.is_empty():
		combat_status.text="  ".join(effects)
		combat_status.add_theme_color_override("font_color",Color("f18e82") if status.is_stunned() else ORANGE)
		return
	combat_status.text="生命危急 · H 治疗" if state.health<=25 else "体力不足 · 停步恢复" if state.stamina<15 else "护盾恢复中" if state.shield<shield_max else ""
	combat_status.add_theme_color_override("font_color",Color("f18e82") if state.health<=25 else ORANGE if state.stamina<15 else MUTED)

func notify(text: String) -> void:
	var network=game.get("coop") if is_instance_valid(game) else null
	if is_instance_valid(network) and network.host_raid() and network.bound_peer_id!=network.local_peer_id:
		network.broadcast_event({"type":"notice","peer_id":network.bound_peer_id,"message":str(text)});return
	status_text=text;status_time=4.5
	if is_instance_valid(modal_status_label):
		modal_status_label.text=text;modal_status_label.tooltip_text=text;modal_status_label.visible=true
	if toast_box == null or not panel_name.is_empty() or (game.session_started and not game.uses_shelter_menu()):
		return
	for entry: Dictionary in notifications:
		if entry.text==text and entry.time>0:
			entry.time=4.5
			return
	var p := _panel(toast_box)
	p.add_theme_stylebox_override("panel", _style(Color(0.055, 0.10, 0.12, 0.95), Color("53736a"), 12))
	var l := _paragraph(text, 14, PAPER)
	l.custom_minimum_size.x = 286
	p.add_child(l)
	notifications.append({"node": p, "time": 4.5, "text":text})
	if notifications.size() > 4:
		notifications[0].node.queue_free()
		notifications.remove_at(0)

func is_panel_open() -> bool:
	return panel_name != ""

func toggle_panel(which: String, settings_start_page: String = "presentation") -> void:
	if game.tutorial_active() and not game.tutorial.allows_panel(which):return
	if which=="settings":
		settings_return_panel=panel_name if panel_name!="" else "pause"
		settings_draft=game.settings_snapshot().duplicate(true)
		settings_page=settings_start_page
	if which=="build" and game.game_mode=="dungeon":game.dungeon.open_status();return
	if which=="build" and game.game_mode=="extraction":
		if game.in_raid:
			notify("安全撤离后即可使用强化工坊。")
			return
		base_ui.tab="workshop"
		which="base"
	if which=="journal":journal_tab="map" if game.game_mode!="classic" else "story"
	if which == "difficulty" and base_ui != null: base_ui.difficulty_draft = game.difficulty.duplicate(true)
	if panel_name == which:
		close_panels()
		return
	if which!="base" and game.has_method("stop_auto_enhancement"):game.stop_auto_enhancement("已离开强化页面。",false)
	panel_name = which
	_rebuild_panel()

func close_panels() -> void:
	game._sync_world_visibility()
	_binding_capture = ""
	item_hover.dismiss()
	module_drag.cancel()
	_close_chip_picker()
	if game.has_method("stop_auto_enhancement"):game.stop_auto_enhancement("已离开强化页面。",false)
	game.nearby_loot_sources.clear()
	panel_name = ""
	toast_box.visible=not game.session_started or game.uses_shelter_menu()
	if is_instance_valid(modal):
		var focused := get_viewport().gui_get_focus_owner()
		if is_instance_valid(focused) and (focused == modal or modal.is_ancestor_of(focused)):
			focused.release_focus()
		modal.hide()
		modal.queue_free()
	modal = null

func back_from_shelter() -> void:
	if base_ui.tab!="home":base_ui.navigate("home")
	elif game.test_sandbox_active():game.exit_test_sandbox()
	else:game.show_mode_menu()

func _rebuild_panel() -> void:
	game._sync_world_visibility()
	item_hover.dismiss()
	module_drag.cancel()
	_close_chip_picker()
	if panel_name == "":
		return
	if is_instance_valid(modal):
		modal.hide()
		modal.queue_free()
	inventory_grid = null
	external_grid = null
	inventory_detail = null
	equipment_targets.clear()
	storage_target = null
	toast_box.visible=false
	modal_status_label=null
	modal = Control.new()
	modal.z_index = 20
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(modal)
	if _field_sheet_active():
		_build_field_sheet()
		_signature=_state_signature()
		return
	var shelter_shell:bool=panel_name=="base" or (game.uses_shelter_menu() and panel_name in ["settings","training_menu","training_offer","settlement"])
	var menu_context:bool=(panel_name=="settings" and settings_return_panel=="intro") or (panel_name=="coin_editor" and not game.test_sandbox_active()) or panel_name=="controls"
	if menu_context or shelter_shell:
		HarborUI.scene(modal, false, 0.5, HarborUI.TITLE_ART if menu_context else HarborUI.backdrop_for(base_ui.tab if panel_name=="base" else panel_name))
	var illustrated_room := shelter_shell and (panel_name in ["settlement","settings"] or (panel_name=="base" and base_ui.tab in ["warehouse","shop","history","collection"]))
	var shade := ColorRect.new()
	shade.color = Color(0.015,0.025,0.045,0.26 if illustrated_room else 0.52 if shelter_shell else 0.72 if menu_context else 0.80)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	if panel_name=="intro":
		_main_menu_overlay(modal)
		_signature=_state_signature()
		return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(center)
	var outer := PanelContainer.new()
	outer.name="ModalSheet"
	var workspace:bool=_inventory_workspace() or shelter_shell
	workspace_viewport=get_viewport().get_visible_rect().size
	var compact_view:bool=workspace_viewport.y<850
	var requested := Vector2(1296,786) if panel_name in ["inventory","storage","loot","base","settlement"] else Vector2(1040,700)
	outer.custom_minimum_size = workspace_viewport-Vector2(24,24) if workspace else requested.min(workspace_viewport-Vector2(32,32))
	outer.add_theme_stylebox_override("panel", _style(INK,LINE,12 if workspace else 16 if compact_view else 20))
	if workspace:
		var shell := HarborUI.shell_style(12)
		if panel_name=="base" and base_ui.tab in ["warehouse","shop","workshop","collection","history","growth","secure_storage"]:
			shell.bg_color = Color("10241ed1")
		if illustrated_room:
			shell.bg_color = Color("102421",.66)
		outer.add_theme_stylebox_override("panel",shell)
	center.add_child(outer)
	modal_body = _vbox(outer,8 if workspace else 8 if panel_name=="settlement" else (7 if compact_view else 10) if panel_name=="base" else 14)
	var titles := {"inventory":"战术携行","build":"把荒野变成住处","skills":"生存者成长","journal":"航行日志","pause":"行动暂停","abandon_raid":"撤离确认","storage":"物资转移","loot":"战场搜刮","dialogue":"来自远方的消息","intro":"余潮信标 · 选择你的旅程","death":"行动终止","ending":"终章 · 门里有人","victory":"终章 · 门里有人","base":"灯塔避难所","settlement":"行动结算","difficulty":"自定义生存难度","coin_editor":"临时测试访问","controls":"操作手册","training_menu":"训练中心","training_offer":"新旅程","settings":"游戏设置"}
	var header := _hbox(modal_body,12)
	if shelter_shell:
		HarborUI.print_strip(header,HarborUI.backdrop_for(base_ui.tab if panel_name=="base" else panel_name))
	var panel_title:String="行动档位说明" if panel_name=="difficulty" and game.game_mode=="extraction" else str(titles.get(panel_name,"生存手记"))
	if workspace:
		header.add_child(HarborUI.heading(_label("余潮信标" if panel_name == "base" else panel_title, 21, HarborUI.PAPER)))
		if game.test_sandbox_active():header.add_child(_label("临时测试 · 不保存",11,ORANGE))
		modal_status_label=_label(status_text,11,ORANGE)
		modal_status_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		modal_status_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		modal_status_label.clip_text=true
		header.add_child(modal_status_label)
		var space:=Control.new();space.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(space)
	else:
		var head_col := _vbox(header,5);head_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		head_col.add_child(_label("临时测试 · 不保存" if game.test_sandbox_active() else "信标行动",11,ORANGE if game.test_sandbox_active() else MUTED))
		head_col.add_child(_label(panel_title,26,PAPER))
		modal_status_label=_paragraph(status_text,12,ORANGE);modal_status_label.custom_minimum_size.y=20
		modal_status_label.max_lines_visible=1;modal_status_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		head_col.add_child(modal_status_label)
	modal_status_label.tooltip_text=status_text;modal_status_label.visible=status_time>0
	if game.test_sandbox_active():
		header.add_child(_button("退出测试",func():game.exit_test_sandbox()))
	if panel_name=="settings":
		header.add_child(_button("返回",_close_settings))
	elif panel_name=="training_menu":
		header.add_child(_button("返回  ←",func():game.close_training_menu()))
	elif panel_name in ["coin_editor","controls"]:
		header.add_child(_button("返回主界面",reset_menu))
	elif panel_name=="base" and game.uses_shelter_menu():
		header.add_child(_button("主菜单" if base_ui.tab=="home" else "返回大厅",back_from_shelter))
	elif panel_name not in ["intro", "death", "training_offer"]:
		header.add_child(_button("返回基地" if panel_name == "settlement" else "关闭  ×", game.open_base_panel if panel_name == "settlement" else close_panels))
	if not shelter_shell:
		var rule := HSeparator.new()
		rule.add_theme_stylebox_override("separator", _style(LINE, LINE, 0))
		modal_body.add_child(rule)

	if game.tutorial_active():game.tutorial.decorate_panel(modal_body)
	match panel_name:
		"inventory": _inventory_panel()
		"storage": _storage_panel()
		"loot": _loot_panel()
		"dialogue": _dialogue_panel()
		"base": base_ui.render(modal_body)
		"settlement": base_ui.render_settlement(modal_body)
		"difficulty": base_ui.render_difficulty(modal_body)
		"build": _build_panel()
		"skills": _skills_panel()
		"journal": _journal_panel()
		"pause": _pause_panel()
		"abandon_raid": _abandon_panel()
		"coin_editor": _coin_editor_panel()
		"controls": _controls_panel()
		"training_menu": _training_panel()
		"training_offer": _training_panel(true)
		"settings": _settings_panel()
		"death": _death_panel()
		"ending", "victory": _ending_panel()
	if game.tutorial_active():game.tutorial.guide_panel(modal)
	_signature = _state_signature()

func _scroll(parent: Node, height: int = 375) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var col := _vbox(scroll, 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return col

func _inventory_workspace() -> bool:
	return panel_name in ["inventory","loot","storage","settlement"] or (panel_name=="base" and base_ui!=null and base_ui.tab in ["warehouse","loadout"])

func _workspace_content_size() -> Vector2:
	# Inner work area after the slim title row, rule and outer margins.
	return get_viewport().get_visible_rect().size-Vector2(48,104+(78 if game.tutorial_active() else 0))

func _inventory_panel() -> void:
	_inventory_summary()
	var area:Vector2=_workspace_content_size()
	var body_height:float=maxf(360,area.y-42)
	var equipment_width:float=clampf(area.x * 0.17, 224, 274)
	var detail_width:float=clampf(area.x * 0.20, 234, 324)
	var bag_width:float=area.x-equipment_width-detail_width-24
	var fitted:Dictionary=_bag_layout(body_height-30,bag_width)
	var recovered:float=clampf(bag_width-float(fitted.size.x)-6,0,maxf(0.0, 370 - detail_width))
	bag_width-=recovered;detail_width+=recovered
	var columns:=_hbox(modal_body,12);columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.name="InventoryWorkspace"
	var equipment:=_vbox(columns,6);equipment.custom_minimum_size.x=equipment_width
	_section(equipment,"01","作战装备")
	_equipment_panel(equipment,true,int(body_height-30))
	var bag:=_vbox(columns,6);bag.custom_minimum_size.x=bag_width
	bag.name="CarriedWorkspace"
	_section(bag,"02","随身携行")
	_bag_grid(bag,body_height-30,bag_width,false)
	var detail_col:=_vbox(columns,6);detail_col.custom_minimum_size.x=detail_width;detail_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail_col.name="InventoryInspector"
	_section(detail_col,"03","检视 / 操作")
	inventory_detail=_scroll(detail_col,int(body_height-30))
	_populate_inventory_detail()

func _inventory_summary() -> void:
	var row := _hbox(modal_body,10);row.name="CarryToolbar"
	var bag:Dictionary=state.get_equipped("backpack")
	var bag_name:String=GameCatalog.items().get(bag.get("id",""),{}).get("name","随身口袋")
	var title:=_label("%s  ·  %d / %d 格  ·  %.1f / %.0f kg"%[bag_name,state.occupied_cells(),_available_cells(),state.weight(),state.capacity()],13,HarborInventory.PAPER)
	title.tooltip_text="当前移速 %d%%；超重降低速度，格子不足时无法放入。"%int(game.player_movement_speed()/140.0*100.0)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;title.clip_text=true
	row.add_child(title)
	if game.game_mode=="extraction":row.add_child(_label("货值 "+_money(_bag_value()),12,ORANGE))
	if game.game_mode=="extraction" and not game.in_raid:row.add_child(_button("仓库 →",func():game.open_base_panel("warehouse")))
	row.add_child(_button("整理",func():game.auto_sort_inventory();_dirty=true))
	_auto_organize_control(row)
	var rotation_key: String = game.binding_label("rotate_item")
	var help:=_label("%s 旋转 · Shift 转移"%rotation_key,10,MUTED)
	if panel_name=="loot":help.text+=" · %s 快速拾取"%game.binding_label("pickup")
	help.tooltip_text="拖动物品摆放；%s 旋转；右键取消拖动；打开仓库或容器后 Shift 点击快速转移。"%rotation_key
	row.add_child(help)

func _bag_layout(max_height:float,max_width:float)->Dictionary:
	if not state.overflow_items().is_empty():max_height=maxf(160.0,max_height-96.0)
	var available:=Vector2(maxf(100,max_width-6),maxf(120,max_height-6))
	var bag_dims:Vector2i=state.backpack_grid_size();var rig_dims:Vector2i=state.rig_grid_size()
	var secure_dims: Vector2i = state.secure_grid_size()
	var split:float=floorf(InventoryGrid.fitted_cell_size(bag_dims,rig_dims,available,"split",52,secure_dims))
	var stacked:float=floorf(InventoryGrid.fitted_cell_size(bag_dims,rig_dims,available,"stacked",52,secure_dims))
	# During transfers, a side-by-side rig keeps both destinations near the loot column.
	var split_threshold: float = 0.75 if panel_name == "loot" else 0.90
	var layout:String="split" if (rig_dims.y>0 or secure_dims.y>0) and split>=stacked*split_threshold else "stacked"
	var pixels:float=split if layout=="split" else stacked
	return {"layout":layout,"pixels":pixels,"size":InventoryGrid.layout_size(bag_dims,rig_dims,pixels,layout,secure_dims)}

func _bag_grid(parent: Node,max_height:float=400.0,max_width:float=440.0,show_hint:bool=false) -> void:
	var fitted:Dictionary=_bag_layout(max_height,max_width)
	var card:=_panel(parent);card.name="CarriedGridFrame"
	card.add_theme_stylebox_override("panel",HarborInventory.panel_style(Color.TRANSPARENT,Color.TRANSPARENT,1))
	card.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	inventory_grid=InventoryGrid.new();inventory_grid.setup(state,game,float(fitted.pixels),str(fitted.layout))
	inventory_grid.selected_uid=selected_uid
	inventory_grid.item_selected.connect(_select_grid_item)
	inventory_grid.item_activated.connect(func(uid:String):game.use_inventory_item(uid);_dirty=true)
	inventory_grid.item_quick_transfer.connect(_quick_transfer_carried)
	card.add_child(inventory_grid);_add_overflow_tray(parent)
	if show_hint:parent.add_child(_label("%s 旋转 · Shift+点击快速转移"%game.binding_label("rotate_item"),10,MUTED))

func _quick_transfer_carried(uid:String)->void:
	if panel_name=="base" and base_ui.tab=="warehouse":game.store_base_item(uid)
	elif panel_name=="loot":game.store_container_item(uid)
	elif panel_name=="storage":game.store_inventory_item(uid)
	else:notify("打开仓库或容器后，可用 Shift+点击快速转移。")
	_dirty=true

func _equipment_panel(parent: Node, compact: bool=false, scroll_height: int=420) -> void:
	equipment_targets.clear()
	var slots:=_scroll(parent,scroll_height)
	var tight:bool=compact or scroll_height<420
	if tight:slots.add_theme_constant_override("separation",4)
	equipment_scroll=slots.get_parent()
	var op_name:String=str(game.operators.info().name) if game.game_mode=="extraction" and game.get("operators")!=null else "林小舟"
	var identity:=_hbox(slots,8)
	var name_label:=_label(op_name,14 if compact else 18,HarborInventory.PAPER);name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;identity.add_child(name_label)
	identity.add_child(_label("LV.%02d"%state.level,11,HarborInventory.MUTED))
	for definition in [["weapon","1 · 主武器"],["secondary","2 · 副武器"]]:
		_gear_card(slots,definition[0],definition[1],true,tight)
	var board:=GridContainer.new();board.columns=2;board.add_theme_constant_override("h_separation",8);board.add_theme_constant_override("v_separation",4 if tight else 8);slots.add_child(board)
	if not compact:
		var portrait_panel:=_panel(board);portrait_panel.custom_minimum_size=Vector2(138,66 if tight else 90);portrait_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		portrait_panel.add_theme_stylebox_override("panel",_style(Color("101c29"),LINE,3))
		var silhouette:=BodySilhouette.new();silhouette.custom_minimum_size=Vector2(128,60 if tight else 84);silhouette.mouse_filter=Control.MOUSE_FILTER_IGNORE;portrait_panel.add_child(silhouette)
	for definition in [["helmet","头甲"],["vest","胸甲"],["rig","弹挂"],["legs","腿甲"],["backpack","背包"]]:_gear_card(board,definition[0],definition[1],false,tight)
	var readout:=_panel(board if compact else slots);var readings:=_vbox(readout,4)
	if compact:readout.add_theme_stylebox_override("panel",HarborInventory.panel_style(HarborInventory.PANEL,HarborInventory.LINE,6))
	readings.add_child(_label("生命 %d/%d"%[int(state.health),int(state.max_health())],12,PAPER))
	readings.add_child(_label("盾 %d/%d"%[int(state.shield),int(state.max_shield())],12,MINT))

func _gear_card(parent:Node,slot:String,title:String,weapon:bool,tight:bool=false) -> void:
	var item:Dictionary=state.get_equipped(slot)
	var uid:String=str(item.get("uid",""))
	var data:Dictionary=state.catalog.get(item.get("id",""),{})
	var active:bool=slot==state.active_weapon_slot
	var color:Color=GameCatalog.quality_color(item) if uid!="" else HarborInventory.LINE
	var card:=_panel(parent);card.name="GearSlot_"+slot
	card.custom_minimum_size=Vector2(108 if tight else 138,65 if tight else 80 if weapon else 90)
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var fill := HarborInventory.PANEL.lerp(Color("362a20"), 0.22) if weapon and active else HarborInventory.PANEL
	var style := HarborInventory.panel_style(fill, color.darkened(0.23), 6 if tight else 8, true)
	style.set_border_width_all(0)
	style.border_width_left=2
	style.border_width_bottom=1
	card.add_theme_stylebox_override("panel", style)
	var element:=ItemArt.Elemental.element(item)
	if GameCatalog.quality_tier(item) == 6 or not element.is_empty():
		_rainbow_frame(card,0,element,GameCatalog.Elemental.stage(item))
	equipment_targets[slot]=card
	var loadout: bool = panel_name == "base" and base_ui.tab == "loadout"
	var choose := func():
		if slot in ["weapon", "secondary"]:game.select_weapon_slot(slot)
		if loadout:base_ui.select_loadout_slot(slot)
		else:_select_grid_item(uid)
	if loadout or uid != "":
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent):
			_gear_drag_input(event, uid)
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and Rect2(Vector2.ZERO, card.size).has_point(event.position):
				choose.call()
		)
	var col:=_vbox(card,3 if tight else 4)
	var header:=_hbox(col,4)
	var caption:String=title
	if data.has("armor_rank"):caption+=" · "+str(data.armor_series_name)
	var slot_name:=_label(caption,11,HarborInventory.AMBER if active else HarborInventory.MUTED);slot_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;slot_name.clip_text=true;slot_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;header.add_child(slot_name)
	if weapon and data.get("kind", "") == "gun":
		header.add_child(_label("%d / %d" % [int(item.get("ammo", 0)), int(GameCatalog.weapon_stats(item).get("magazine", 0))], 10, HarborInventory.PAPER))
	if active:header.add_child(_label("手持",10,HarborInventory.AMBER))
	if uid!="":
		var remove:=_button("↙",func():game.unequip_slot(slot);_dirty=true)
		remove.name="Unequip_"+slot
		remove.custom_minimum_size=Vector2(22,18 if tight else 20);remove.add_theme_font_size_override("font_size",10);remove.add_theme_stylebox_override("normal",_style(Color(0,0,0,0),LINE,2));remove.tooltip_text="卸下到背包";header.add_child(remove)
	var item_name: String = str(data.get("name", "拖入装备"))
	var text: VBoxContainer = col
	if weapon:
		var display := _button("" if uid != "" else "拖入武器", choose)
		display.name = "SelectWeaponArt_" + slot
		display.custom_minimum_size.y = 52 if tight else 58
		display.add_theme_stylebox_override("normal", HarborInventory.panel_style(Color("101d28"), HarborInventory.LINE, 0))
		col.add_child(display)
		if uid != "":
			item_hover.bind(display, state.get_item.bind(uid), "可拖入兼容部件，也可拖动武器卸下。")
			var gun_icon := ItemIcon.new()
			gun_icon.setup(state, game)
			gun_icon.entry = item
			gun_icon.show_quality_frame = false
			gun_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			display.add_child(gun_icon)
			display.gui_input.connect(func(event: InputEvent): _gear_drag_input(event, uid))
	else:
		var row := _hbox(col, 5)
		var icon := ItemIcon.new()
		icon.setup(state, game)
		icon.entry = item
		icon.show_quality_frame = false
		icon.custom_minimum_size = Vector2(30, 31) if tight else Vector2(40, 38)
		row.add_child(icon)
		text = _vbox(row, 1 if tight else 3)
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var select := _button(item_name,choose)
	select.name = "SelectEquipment_" + slot
	select.custom_minimum_size=Vector2(0,18 if tight else 22);select.add_theme_font_size_override("font_size",12 if weapon else 11);select.clip_text=true
	select.add_theme_stylebox_override("normal",_style(Color.TRANSPARENT,Color.TRANSPARENT,0));select.add_theme_stylebox_override("hover",_style(Color("243645"),HarborInventory.AMBER,0))
	if not weapon or uid != "":
		text.add_child(select);_bind_quality(select,item)
		if uid != "":
			item_hover.bind(select, state.get_item.bind(uid), "拖到格子可直接卸下。")
			select.gui_input.connect(func(event: InputEvent): _gear_drag_input(event, uid))
	else:
		select.free()
	if uid != "":
		var quality:=_quality_text("%s  +%d%s"%[GameCatalog.quality_name(item),int(item.get("upgrade",0))," ◆" if bool(item.get("favorite",false)) else ""],10,item)
		quality.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;quality.clip_text=true
		if weapon:
			var socket_header := _hbox(col, 6)
			var socket_title := _label("芯片", 10, HarborInventory.MUTED)
			socket_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			socket_header.add_child(socket_title)
			socket_header.add_child(quality)
			chip_slots(col,item,true)
			if not item.get("attachments", {}).is_empty():
				attachment_slots(col,item,true)
		else:
			text.add_child(quality)

var chip_picker:PanelContainer
var attachment_picker:PanelContainer
var mod_drop_controls: Array[WeakRef] = []

func _close_chip_picker()->void:
	if is_instance_valid(chip_picker):chip_picker.queue_free()
	chip_picker=null
	if is_instance_valid(attachment_picker):attachment_picker.queue_free()
	attachment_picker=null

func chip_slots(parent:Node,gun:Dictionary,compact:bool=false,choose_slot:Callable=Callable())->void:
	var capacity:int=state.plugin_capacity(gun)
	var slots:Array=GameCatalog.installed_plugins(gun)
	if not compact:parent.add_child(_label("科技芯片 · %d / %d"%[slots.size(),capacity],13,MUTED))
	var row:=_hbox(parent,4);row.name="ChipSlots_"+str(gun.get("uid",""))
	if capacity==0:
		row.add_child(_label("芯片槽未解锁 · 提升装备等级解锁",10,MUTED));return
	for index in capacity:
		var instance:Dictionary=slots[index] if index<slots.size() else {}
		var uid:String=str(gun.uid);var selected_index:int=index
		var title:String=str(state.catalog.get(instance.get("id",""),{}).get("name","空槽"))
		var action := choose_slot.bind(selected_index) if choose_slot.is_valid() else _open_chip_picker.bind(uid,selected_index)
		var button:=_button(("+" if instance.is_empty() else "") if compact else "\n"+title,action)
		button.name="ChipSlot_%s_%d"%[uid,index];button.custom_minimum_size=Vector2(0,30 if compact else 60);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.clip_text=true;button.add_theme_font_size_override("font_size",9 if compact else 11)
		_register_mod_target(button, uid, "plugin", "", index)
		var note := "行动中锁定芯片" if game.in_raid else "拖到格子可拆下，或拖入兼容芯片更换。"
		if instance.is_empty():
			button.tooltip_text = "空芯片槽 · 可安装兼容芯片"
		else:
			item_hover.bind(button, mounted_module.bind(uid, "plugin", index), note)
			if not game.in_raid:
				module_drag.bind_source(button, uid, "plugin", index)
		var border: Color = HarborInventory.LINE if instance.is_empty() else GameCatalog.quality_color(instance)
		button.add_theme_stylebox_override("normal", HarborUI.round_edges(HarborInventory.panel_style(Color("111e28"), border, 2),4))
		button.add_theme_stylebox_override("disabled", HarborUI.round_edges(HarborInventory.panel_style(Color("0e1922"), border.darkened(0.20), 2),4))
		button.add_theme_color_override("font_color", HarborInventory.MUTED)
		button.disabled=game.in_raid;row.add_child(button)
		if not instance.is_empty():
			_bind_quality(button,instance)
			var icon := ItemIcon.new()
			icon.setup(state, game)
			icon.entry = instance
			icon.show_quality_frame = false
			if GameCatalog.quality_tier(instance) == 6:
				_rainbow_frame(button,0)
			button.add_child(icon)
			icon.anchor_left = 0.5
			icon.anchor_right = 0.5
			icon.offset_left = -12
			icon.offset_right = 12
			icon.offset_top = 3
			icon.offset_bottom = 26 if compact else 33

func _open_chip_picker(uid:String,index:int)->void:
	if game.in_raid:notify("行动中的芯片已锁定，请回避难所装卸。");return
	_close_chip_picker()
	var gun:Dictionary=game.expedition._find(state,uid)
	if gun.is_empty():return
	chip_picker=_panel(canvas);chip_picker.name="ChipPicker";chip_picker.z_index=200
	chip_picker.size=Vector2(560,0);chip_picker.position=Vector2((canvas.get_viewport_rect().size.x-560)/2,110)
	var col:=_vbox(chip_picker,9);var header:=_hbox(col,10)
	var title:=_label("芯片槽 %d · %s"%[index+1,state.catalog[gun.id].name],18,MINT);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title);header.add_child(_button("关闭 ×",_close_chip_picker))
	var installed:Array=GameCatalog.installed_plugins(gun)
	if index<installed.size():
		var chip:Dictionary=installed[index]
		col.add_child(_quality_text(str(state.catalog[chip.id].name),17,chip))
		if index<game.expedition.installed_equipment_chips(state,uid).size():
			col.add_child(_button("洗练此芯片",func():
				_close_chip_picker()
				base_ui.inspect_installed_chip(uid,index)
			))
		col.add_child(_button("拆下并放入仓库",func():game.remove_chip(uid,index);_close_chip_picker(),true))
	col.add_child(_paragraph("悬停查看词条，点击兼容芯片可装配到此槽。",13,MUTED))
	var list:=_scroll(col,280);var count:int=0
	for item in state.inventory+game.expedition.warehouse:
		if not preload("res://scripts/chip_service.gd").candidate_fits(state,gun,item,index):continue
		count+=1;var chip_uid:String=str(item.uid)
		var button:=_button(str(state.catalog[item.id].name)+" · "+GameCatalog.quality_name(item)+" · "+("随身" if not state.get_item(chip_uid).is_empty() else "仓库"),func():game.install_chip(uid,chip_uid,index);_close_chip_picker())
		button.name="InstallChip_"+chip_uid;button.custom_minimum_size.y=42;list.add_child(button);_bind_quality(button,item)
		item_hover.bind(button, game.expedition._find.bind(state, chip_uid))
	if count==0:list.add_child(_paragraph("没有兼容芯片。芯片来自箱子和首领，不能在商店购买。",14,MUTED))

func attachment_slots(parent:Node,gun:Dictionary,compact:bool=false,external_source:String="",source_key:String="")->void:
	var slots:Dictionary=GameCatalog.attachment_slots(gun)
	var uid := str(gun.get("uid","")) if external_source.is_empty() else source_key
	var row:=GridContainer.new();row.name="AttachmentSlots_"+uid;row.columns=5 if compact else 3
	row.add_theme_constant_override("h_separation",4);row.add_theme_constant_override("v_separation",4);parent.add_child(row)
	for key in slots:
		var slot:String=str(key)
		var id:String=str(gun.get("attachments",{}).get(slot,""))
		var entry := SurvivalState.mounted_attachment(gun,slot)
		if compact and entry.is_empty():continue
		var action := _open_attachment_picker.bind(uid,slot) if external_source.is_empty() else func():pass
		var button:=_button("" if compact else "\n"+str(slots[slot]),action)
		button.name="AttachmentSlot_%s_%s"%[uid,slot];button.custom_minimum_size=Vector2(0,26 if compact else 51);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.clip_text=true;button.add_theme_font_size_override("font_size",10)
		var border: Color = HarborInventory.LINE if id == "" else GameCatalog.quality_color(entry)
		button.add_theme_stylebox_override("normal", HarborUI.round_edges(HarborInventory.panel_style(Color("14212d"), border, 3),4))
		if external_source.is_empty():
			_register_mod_target(button, uid, "attachment", slot)
		button.tooltip_text=str(slots[slot])+" · 空槽" if entry.is_empty() else ""
		row.add_child(button)
		if id!="":
			var hint := "拖到另一把兼容枪械，可直接转移配件。"
			if external_source.is_empty():hint += " 拖到格子可拆下。"
			item_hover.bind(button, mounted_module.bind(uid, "attachment", slot, external_source), hint)
			if not state.challenge_kit:module_drag.bind_source(button, uid, "attachment", slot, external_source)
			_bind_quality(button,entry)
			var icon:=ItemIcon.new();icon.setup(state,game);icon.entry=entry;icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;icon.custom_minimum_size=Vector2.ZERO;button.add_child(icon)
			icon.show_quality_frame = false
			if GameCatalog.quality_tier(entry) == 6:
				_rainbow_frame(button,0)
			icon.anchor_left=0.5;icon.anchor_right=0.5;icon.offset_left=-14;icon.offset_right=14;icon.offset_top=2;icon.offset_bottom=25
		else:
			var empty:=_label("＋",15,MUTED);empty.mouse_filter=Control.MOUSE_FILTER_IGNORE;empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;button.add_child(empty);empty.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);empty.offset_top=1;empty.offset_bottom=23

func _open_attachment_picker(uid:String,slot:String)->void:
	_close_chip_picker()
	var gun:Dictionary=game.expedition._find(state,uid)
	if gun.is_empty() or not GameCatalog.attachment_slots(gun).has(slot):return
	attachment_picker=_panel(canvas);attachment_picker.name="AttachmentPicker";attachment_picker.z_index=200
	attachment_picker.custom_minimum_size.x=520;attachment_picker.position=Vector2((canvas.get_viewport_rect().size.x-520)/2,100)
	var col:=_vbox(attachment_picker,8);var header:=_hbox(col,8)
	var title:=_label(str(GameCatalog.attachment_slots(gun)[slot])+" · "+str(state.catalog[gun.id].name),17,MINT);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title);header.add_child(_button("关闭 ×",_close_chip_picker))
	var mounted := SurvivalState.mounted_attachment(gun, slot)
	if not mounted.is_empty():
		col.add_child(_quality_text("当前 · "+str(state.catalog[mounted.id].name),14,mounted))
		var remove:=_button("拆下当前配件",func():_remove_inspected_attachment(uid,slot));remove.name="RemoveAttachment_"+slot;col.add_child(remove)
	var list:=_scroll(col,260);var count:int=0
	var candidates:Array=state.inventory.duplicate(false)
	if game.game_mode=="extraction" and not game.in_raid:candidates.append_array(game.expedition.warehouse)
	for item in candidates:
		var data:Dictionary=state.catalog.get(item.id,{})
		if data.get("kind","")!="attachment" or str(data.get("slot",""))!=slot or not GameCatalog.compatible_attachment(gun,str(item.id)):continue
		count+=1;var part_uid:String=str(item.uid)
		var button:=_button(str(data.name)+" · "+("随身" if not state.get_item(part_uid).is_empty() else "仓库"),func():_install_inspected_attachment(uid,part_uid))
		button.name="InstallAttachment_"+part_uid;button.custom_minimum_size.y=38;list.add_child(button);_bind_quality(button,item)
		item_hover.bind(button, game.expedition._find.bind(state, part_uid))
	if count==0:list.add_child(_paragraph("没有此接口可用的配件。",14,MUTED))

func _install_inspected_attachment(uid:String,part_uid:String)->bool:
	var installed: bool = game.install_mod(uid, part_uid)
	_close_chip_picker()
	_dirty = true
	return installed

func _remove_inspected_attachment(uid:String,slot:String)->void:
	if game.game_mode=="extraction" and not game.in_raid:notify(game.remove_gunsmith_attachment(uid,slot))
	else:game.remove_mod(uid,slot)
	_close_chip_picker();_dirty=true

func _register_mod_target(control: Control, uid: String, kind: String = "", slot: String = "", index: int = -1) -> void:
	mod_drop_controls = mod_drop_controls.filter(func(entry: WeakRef): return is_instance_valid(entry.get_ref()))
	control.set_meta("mod_drop_target", {"uid": uid, "kind": kind, "slot": slot, "index": index})
	mod_drop_controls.append(weakref(control))

func _visible_mod_target(control: Control, point: Vector2) -> bool:
	if not is_instance_valid(modal) or not is_instance_valid(control) or control.is_queued_for_deletion() or not control.is_visible_in_tree() or not control.get_global_rect().has_point(point):
		return false
	var ancestor: Node = control.get_parent()
	while ancestor != null and ancestor != modal:
		if ancestor.is_queued_for_deletion():return false
		if ancestor is Control and ancestor.clip_contents and not ancestor.get_global_rect().has_point(point):
			return false
		ancestor = ancestor.get_parent()
	return ancestor == modal

func _gunsmith_visible() -> bool:
	return base_ui.tab=="gunsmith" or (base_ui.tab=="workshop" and base_ui.workshop_page=="gunsmith")

func _mod_target_at(point:Vector2)->Dictionary:
	for index in range(mod_drop_controls.size() - 1, -1, -1):
		var control: Control = mod_drop_controls[index].get_ref()
		if _visible_mod_target(control, point):
			return control.get_meta("mod_drop_target")
	var slot:String=_equipment_slot_at(point)
	if slot!="":return {"uid": str(state.equipped.get(slot,""))}
	if _visible_mod_target(inventory_grid, point):
		var item: Dictionary = state.get_item(inventory_grid._item_at(inventory_grid.local_point(point)))
		if GameCatalog.enhancement_eligible(item):return {"uid": str(item.uid)}
	if panel_name == "base" and base_ui.tab == "warehouse":
		var warehouse: ExternalItemGrid = base_ui.warehouse_grid
		if _visible_mod_target(warehouse, point):
			var record: Dictionary = warehouse.display_record_for(warehouse.key_at(warehouse.local_point(point)))
			if GameCatalog.enhancement_eligible(record.get("item",{})):
				return {"uid":str(record.key)}
	if panel_name=="base" and _gunsmith_visible() and _visible_mod_target(base_ui.gunsmith_ui.preview, point):
		return {"uid": base_ui.gunsmith_ui.gun_uid}
	return {}

func _mod_drop_allowed(entry:Dictionary,destination:Dictionary)->bool:
	var target:Dictionary=game.expedition._find(state,str(destination.get("uid", "")))
	if target.is_empty():return false
	var data:Dictionary=state.catalog.get(entry.get("id",""),{})
	var kind:String=str(data.get("kind",""))
	var target_kind: String = str(destination.get("kind", ""))
	if not target_kind.is_empty():
		if target_kind != kind:return false
		if kind=="attachment" and str(destination.get("slot", ""))!=str(data.get("slot","")):return false
	if kind == "plugin":
		return not game.in_raid and preload("res://scripts/chip_service.gd").candidate_fits(state,target,entry,int(destination.get("index",-1)))
	if kind == "attachment":
		return not state.challenge_kit and GameCatalog.compatible_attachment(target,str(entry.id))
	return false

func mounted_module(uid: String, kind: String, socket: Variant, external_source: String = "") -> Dictionary:
	var host: Dictionary = {}
	if external_source.is_empty():host=game.expedition._find(state,uid)
	elif is_instance_valid(external_grid) and external_grid.source==external_source:host=external_grid.record_for(uid).get("item",{})
	if kind == "plugin":
		var installed := GameCatalog.installed_plugins(host)
		var index := int(socket)
		return installed[index] if index >= 0 and index < installed.size() else {}
	return SurvivalState.mounted_attachment(host,str(socket))

func _module_drop_return(point: Vector2) -> Dictionary:
	if _visible_mod_target(inventory_grid,point):
		var cell := inventory_grid.cell_at_global(point)
		if cell.x >= 0:
			return {"cell":cell}
	if panel_name == "base":
		if base_ui.tab == "warehouse":
			var warehouse: ExternalItemGrid = base_ui.warehouse_grid
			if _visible_mod_target(warehouse,point) and warehouse.incoming_cell(point).x >= 0:
				return {"warehouse":true}
		if _gunsmith_visible() and _visible_mod_target(base_ui.gunsmith_ui.return_tray,point):
			return {"warehouse":true}
	return {}

func module_drag_preview(payload: Dictionary, entry: Dictionary, point: Vector2) -> bool:
	if str(payload.get("kind","")).is_empty():
		return _mod_drop_allowed(entry,_mod_target_at(point))
	if payload.kind == "attachment":
		var target := _mod_target_at(point)
		if not target.is_empty():
			return str(target.get("uid","")) != str(payload.uid) and _mod_drop_allowed(entry,target)
		if not str(payload.get("external_source","")).is_empty():
			return false
	var destination := _module_drop_return(point)
	if destination.has("cell"):
		return state.can_insert_entry_at(entry,destination.cell,bool(entry.get("rotated",false)))
	return destination.has("warehouse")

func finish_module_drag(payload: Dictionary, entry: Dictionary, point: Vector2) -> bool:
	if str(payload.kind).is_empty():
		var target := _mod_target_at(point)
		if not _mod_drop_allowed(entry,target):
			notify("请将部件拖到兼容的装备或接口。")
			return false
		return _install_dragged_module(str(payload.uid),entry,target)
	if payload.kind == "attachment":
		var target := _mod_target_at(point)
		if not target.is_empty():
			var uid := str(target.get("uid",""))
			if uid == str(payload.uid):
				return false
			if not _mod_drop_allowed(entry,target):
				notify("此配件不兼容目标枪械或槽位。")
				return false
			var source := str(payload.get("external_source",""))
			if source.is_empty():
				return game.transfer_gun_attachment(uid,str(payload.uid),str(payload.socket))
			return game.receive_external_item(source,str(payload.uid),Vector2i(-1,-1),false,"",uid,str(payload.socket))
		if not str(payload.get("external_source","")).is_empty():
			notify("请把敌人枪械的配件拖到自己的兼容枪械。")
			return false
	var destination := _module_drop_return(point)
	if destination.is_empty():
		notify("请拖入背包空格，或拖到仓库收纳区拆下。")
		return false
	return game.unmount_module(str(payload.uid),str(payload.kind),payload.socket,
		destination.get("cell",Vector2i(-1,-1)),bool(entry.get("rotated",false)))

func _install_dragged_module(uid: String, part: Dictionary, target: Dictionary) -> bool:
	if state.catalog[part.id].kind == "plugin":
		return bool(game.install_chip(str(target.uid),uid,int(target.get("index",-1))).ok)
	return _install_inspected_attachment(str(target.uid),uid)

func _gear_drag_input(event: InputEvent, uid: String) -> void:
	if uid.is_empty() or not is_instance_valid(inventory_grid) or state.challenge_kit:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		inventory_grid.begin_external_drag(uid, true)

class SurvivorPortrait:
	extends Control
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("15272d"))
		for y in range(0,int(size.y),4): draw_line(Vector2(0,y),Vector2(size.x,y),Color(0.6,0.8,0.7,0.04))
		var x: float = size.x*0.5
		draw_rect(Rect2(x-34,90,68,38),Color("283c3b"))
		draw_rect(Rect2(x-27,80,54,48),Color("6b816f"))
		draw_rect(Rect2(x-18,83,12,45),Color("384f4a"))
		draw_rect(Rect2(x+6,83,12,45),Color("384f4a"))
		draw_rect(Rect2(x-9,68,18,22),Color("b18b70"))
		draw_rect(Rect2(x-22,33,44,38),Color("c7a081"))
		draw_rect(Rect2(x-16,66,32,12),Color("aa8069"))
		draw_rect(Rect2(x-24,25,47,15),Color("2c3334"))
		draw_rect(Rect2(x-25,35,10,22),Color("2c3334"))
		draw_rect(Rect2(x+16,35,8,19),Color("2c3334"))
		draw_rect(Rect2(x-17,48,10,4),Color("3c4140"))
		draw_rect(Rect2(x+7,48,10,4),Color("3c4140"))
		draw_rect(Rect2(x-3,51,6,12),Color("b78d72"))
		draw_rect(Rect2(x-8,68,16,3),Color("6e5c52"))
		draw_rect(Rect2(x+10,60,8,3),Color("d3b599"))
		draw_rect(Rect2(x-25,100,18,12),Color("b9b396"))
		draw_rect(Rect2(x-23,103,14,3),Color("485f58"))

func _select_grid_item(uid: String) -> void:
	selected_external_key=""
	selected_uid = uid
	if panel_name == "loot" and is_instance_valid(external_grid):
		external_grid.selected_key = ""
		external_grid.queue_redraw()
	if is_instance_valid(inventory_grid):
		inventory_grid.selected_uid = uid
		inventory_grid.queue_redraw()
	if panel_name=="base" and base_ui.tab=="loadout":
		base_ui.on_loadout_item_selected(uid)
		return
	if is_instance_valid(inventory_detail):
		for node in inventory_detail.get_children():
			inventory_detail.remove_child(node)
			node.queue_free()
		_populate_inventory_detail()

func try_external_item_drop(uid: String, global_point: Vector2,rotated:bool=false) -> bool:
	var item: Dictionary = state.get_item(uid)
	if item.is_empty(): return false
	var data: Dictionary = GameCatalog.items().get(item.id, {})
	if data.get("kind","") in ["plugin","attachment"]:
		var destination := _mod_target_at(global_point)
		var target_uid: String = str(destination.get("uid", ""))
		if target_uid!="" and target_uid!=uid:
			if not _mod_drop_allowed(item,destination):notify("此部件不适合该槽位，或当前无法安装。");return true
			_install_dragged_module(uid,item,destination)
			_dirty=true;return true
	if panel_name=="base" and base_ui.tab=="warehouse" and is_instance_valid(base_ui.warehouse_grid) and base_ui.warehouse_grid.get_global_rect().has_point(global_point):
		var warehouse: ExternalItemGrid = base_ui.warehouse_grid
		var cells := Rect2(Vector2(0, InventoryGrid.HEADER_HEIGHT), Vector2(warehouse.dimensions) * warehouse.cell_size)
		if not cells.has_point(warehouse.local_point(global_point)):
			notify("请放进仓库格子。")
		else:
			game.store_base_item(uid, rotated)
		_dirty=true;return true
	for slot in equipment_targets:
		var target: Control = equipment_targets[slot]
		if _visible_mod_target(target, global_point):
			if slot in ["weapon", "secondary"] and data.get("kind", "") in ["gun", "melee"]:
				game.equip_weapon_slot(uid,slot)
				_dirty = true
			elif data.get("slot", "") == slot:
				game.use_inventory_item(uid)
				_dirty = true
			else:
				notify("这个物品不适合此装备栏。")
			return true
	if panel_name=="loot" and is_instance_valid(external_grid) and external_grid.get_global_rect().has_point(global_point):
		var cell:Vector2i=external_grid.incoming_cell(global_point)
		if cell.x<0 or cell.y<0:notify("请把物品完整放进容器格子，标题栏不能放物品。");return true
		game.store_container_item(uid,cell,rotated,external_grid.page)
		_dirty=true
		return true
	if panel_name == "storage" and is_instance_valid(storage_target) and storage_target.get_global_rect().has_point(global_point):
		game.store_inventory_item(uid)
		_dirty = true
		return true
	return false

func _populate_inventory_detail() -> void:
	var detail := inventory_detail
	if panel_name=="settlement":base_ui.render_settlement_detail(detail);return
	if selected_external_key!="" and panel_name in ["loot","storage"]:
		_populate_external_detail(detail)
		return
	var selected: Dictionary = state.get_item(selected_uid)
	if panel_name == "loot":
		if not selected.is_empty():
			var data: Dictionary = state.catalog[selected.id]
			_loot_action_title(detail, selected, data)
			_item_inspector_actions(detail, selected, data, str(data.kind), selected.uid in state.equipped.values(), false)
		return
	var in_warehouse: bool=false
	if selected.is_empty() and panel_name=="base" and base_ui.tab=="warehouse":
		selected=base_ui.warehouse_item(selected_uid)
		in_warehouse=not selected.is_empty()
	if selected.is_empty():
		detail.add_child(_paragraph("选择装备或物资查看详情。", 14, HarborInventory.MUTED))
		return
	var data: Dictionary = GameCatalog.items().get(selected.id, {})
	var kind:String=str(data.get("kind","material"))
	var worn:bool=str(selected.uid) in state.equipped.values()
	var item_name: String = game.test_lab.sample_item_name(selected, str(data.get("name", selected.id)))
	detail.add_child(_quality_text(item_name + (" +%d" % selected.get("upgrade",0) if int(selected.get("upgrade",0))>0 else ""),17,selected,true))
	var at_warehouse := panel_name == "base" and base_ui.tab == "warehouse"
	var preview_card := _panel(detail)
	preview_card.add_theme_stylebox_override("panel",HarborInventory.panel_style(Color("111d27"),GameCatalog.quality_color(selected),2 if at_warehouse else 5))
	if GameCatalog.enhancement_eligible(selected):_register_mod_target(preview_card, str(selected.uid))
	var preview: ItemIcon = WarehouseItemPreview.new() if at_warehouse else ItemIcon.new()
	preview.setup(state,game)
	preview.entry = selected
	preview.custom_minimum_size = Vector2(110,91 if at_warehouse else 76 if kind=="medicine" else 52)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_card.add_child(preview)
	item_hover.bind(preview_card, func(): return selected)
	var footprint := state.item_footprint_label(selected)
	var value: int=game.expedition.sale_value(selected) if game.game_mode=="extraction" and not game.in_raid else GameCatalog.item_value(selected)
	if not worn:
		detail.add_child(_paragraph("%s · %s · ×%d · %.2f kg" % [GameCatalog.quality_name(selected),footprint,selected.qty,float(data.get("weight",0))*int(selected.qty)],12,HarborInventory.MUTED))
		detail.add_child(_paragraph("售价 %s · 每格 %s" % [_money(value),_money(value/maxi(1,state.item_cell_count(selected)))],12,HarborInventory.AMBER))
	var stats: Dictionary = _preview_weapon_stats(selected, data) if kind in ["gun", "melee"] else data
	if kind == "gun":
		detail.add_child(_paragraph("伤害 %.1f · 射程 %.0f · 弹匣 %d" % [stats.damage,stats.range,stats.magazine],12,MINT))
	elif kind == "melee":
		detail.add_child(_paragraph("%s · 伤害 %.1f · 触及 %.0f" % [GameCatalog.melee_subtype_name(data),stats.damage,stats.range],12,MINT))
		detail.add_child(_paragraph(WeaponSummary.melee_motion(stats),12,MUTED))
	elif kind=="medicine":
		_medicine_summary(detail,selected,data)
	elif data.has("armor_rank"):
		detail.add_child(_paragraph(_armor_summary(selected),12,MINT))
	elif data.get("slot","") in ["backpack","rig"]:
		var storage:Dictionary=GameCatalog.storage_summary(selected)
		detail.add_child(_paragraph("容量 %d 格 · %d × %d"%[int(storage.cells),int(storage.actual.x),int(storage.actual.y)],12,MINT))
		var armor_points := GameCatalog.armor_points(selected)
		if armor_points>0.0:detail.add_child(_paragraph("护甲 +%.1f 点"%armor_points,12,MINT))
	var set_note:=gear_bonus_summary(selected,data)
	if not set_note.is_empty():detail.add_child(_paragraph(set_note,12,HarborUI.AMBER))
	if GameCatalog.enhancement_eligible(selected):
		var heading:=_hbox(detail,5);heading.add_child(_label("芯片 %d / %d"%[GameCatalog.installed_plugins(selected).size(),state.plugin_capacity(selected)],13,HarborInventory.PAPER))
		if game.in_raid:heading.add_child(_label("行动中锁定",10,MUTED))
		chip_slots(detail,selected,true)
	if kind=="gun":
		detail.add_child(_label("配件",13,HarborInventory.PAPER));attachment_slots(detail,selected)
		if worn and panel_name == "base" and base_ui.tab == "loadout":
			var slot: String = str(state.equipped.find_key(str(selected.uid)))
			base_ui._ammo_gun_card(detail,slot,selected,true)
			var resupply := _button("查看补弹药", func(): base_ui.show_ammo_for(slot))
			resupply.name = "BuyAmmoForSelectedWeapon"
			detail.add_child(resupply)
	if kind=="ammo" and not in_warehouse:
		for weapon_slot in ["weapon","secondary"]:
			var equipped_gun:Dictionary=state.get_equipped(weapon_slot)
			if state.catalog.get(equipped_gun.get("id",""),{}).get("ammo_type","")!=str(selected.id):continue
			var target_slot:String=weapon_slot;var ammo_uid:String=selected.uid
			var load_button:=_button("装入"+("主武器" if target_slot=="weapon" else "副武器")+" · "+GameCatalog.quality_name(selected),func():
				var result:Dictionary=game.load_carried_ammo(ammo_uid,target_slot)
				if not result.ok:notify(str(result.message))
			,true)
			load_button.name="LoadCarriedAmmo_"+target_slot;detail.add_child(load_button);_bind_quality(load_button,selected)
		if game.in_raid:detail.add_child(_paragraph("装填会关闭背包，按正常换弹时间进行；不会瞬间装满。",12,MUTED))
	_item_inspector_actions(detail,selected,data,kind,worn,in_warehouse)
	var open_info := HarborUI.info_button(self,item_name,func(body:VBoxContainer):
		body.add_child(_paragraph("%s · %s · %.2f kg"%[GameCatalog.quality_name(selected),footprint,float(data.get("weight",0))*int(selected.qty)],13,HarborUI.MUTED))
		_render_expanded_item_stats(body,selected,data,stats,kind)
	,"查看详细信息")
	open_info.name="MoreItemDetails"
	detail.add_child(open_info)

func _render_expanded_item_stats(info: VBoxContainer, selected: Dictionary, data: Dictionary, stats: Dictionary, kind: String) -> void:
	if kind=="medicine":
		_medicine_summary(info,selected,data)
		if data.has("buff"):info.add_child(_paragraph("同类针剂一次只生效一种。同一支可刷新时间，高阶可覆盖低阶。",13,HarborUI.MUTED))
		if data.get("medicine_loot_only",false):info.add_child(_paragraph("来源：医疗容器、高价值保险柜。",13,HarborUI.MUTED))
		return
	info.add_child(_paragraph(item_description(selected,data), 13, HarborInventory.MUTED))
	var set_note:=gear_bonus_summary(selected,data)
	if not set_note.is_empty():info.add_child(_paragraph(set_note,13,HarborUI.AMBER))
	var stat_text := ""
	var distance_label := "近战距离" if kind=="melee" else "射程"
	for entry in [["damage", "伤害"], ["range",distance_label], ["magazine", "弹匣"], ["cooldown", "间隔(s)"], ["reload", "换弹(s)"], ["capacity", "基础负重容量"], ["health", "治疗"]]:
		if stats.has(entry[0]) and stats[entry[0]] != 0:
			stat_text+="%s %s  " % [entry[1],str(snappedf(float(stats[entry[0]]),0.01))]
	if stat_text != "": info.add_child(_paragraph(stat_text,13,MINT))
	if data.get("slot","") in ["backpack","rig"]:info.add_child(_paragraph(_storage_summary_text(selected),14,MINT))
	if kind in ["gun","melee"]:
		info.add_child(_paragraph("%s · 攻速 %.2f 次/秒" % [WeaponSummary.critical_summary(stats),1.0/maxf(0.01,float(stats.get("cooldown",1)))],13,ORANGE))
	if kind=="gun":info.add_child(_paragraph("视野 ×%.2f · 精度 ×%.2f · 枪声传播 %.0f"%[float(stats.get("view_range",1)),float(stats.get("accuracy",1)),float(stats.get("noise",0))],13,MINT))
	if kind=="melee":info.add_child(_paragraph("挥击声音半径 %.0f · 视野 ×%.2f"%[stats.noise,stats.view_range],13,MINT))
	if kind=="melee":info.add_child(_paragraph("近战穿甲 · 忽略 %.0f%% 护甲点数，攻击穿过护盾。"%(float(stats.armor_bypass)*100.0),13,HarborUI.AMBER))
	if kind=="gun":info.add_child(_paragraph("穿甲 %.1f 点 · 武器与改装 %.1f / 弹药 %.1f"%[stats.penetration,stats.penetration_bonus,float(stats.penetration)-float(stats.penetration_bonus)],13,HarborUI.AMBER))
	if kind=="plugin":_plugin_lines(info,selected)
	if kind=="gun":
		var profile:Dictionary=GameCatalog.weapon_profile(selected)
		info.add_child(_paragraph("%s型号 / %s\n持续 %.1f DPS（含换弹）\n白色 +0 型号购价 %s"%[profile.category_name,profile.role,profile.sustain_dps,_money(int(profile.price))],14,ORANGE))
		if stats.gun_class=="shotgun":info.add_child(_paragraph(WeaponSummary.pellet_spread_summary(stats),13,MINT))
		info.add_child(_paragraph("型号档次独立于品质和强化；DPS含当前弹药、词条与期望暴击，持续值计入换弹。",11,MUTED))
	if kind == "gun":
		_ammo_selector(info, selected, data)
	if GameCatalog.enhancement_eligible(selected):
		info.add_child(_paragraph("强化 +%d / 100" % int(selected.get("upgrade", 0)), 13, ORANGE))
		var effect_scale := GameCatalog.affix_effect_scale(selected)
		for affix in selected.get("affixes", []):
			var label := _paragraph(_affix_text(affix,effect_scale),13,GameCatalog.affix_quality_color(affix))
			info.add_child(label)
			_highlight_rainbow_affix(label,affix)
func _medicine_summary(parent: Node, entry: Dictionary, data: Dictionary) -> void:
	var accent := GameCatalog.quality_color(entry)
	var card := _panel(parent)
	card.name="MedicineDetails"
	card.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("182833"),Color(accent,0.62),8,true))
	var content := _vbox(card,5)
	content.add_child(_label(GameCatalog.medicine_title(data),13,accent))
	content.add_child(_paragraph(GameCatalog.medicine_effect_text(data),14,PAPER))
	var time := "使用 %.1f 秒"%GameCatalog.medicine_use_seconds(entry)
	if data.has("duration"):time+="  ·  持续 "+GameCatalog.medicine_duration_text(float(data.duration))
	content.add_child(_label(time,12,HarborUI.MUTED))

func _item_inspector_actions(detail: VBoxContainer, selected: Dictionary, data: Dictionary, kind: String, worn: bool, in_warehouse: bool) -> void:
	var uid: String = selected.uid
	var locked: bool=bool(selected.get("favorite",false))
	var favorite=_button("已收藏锁定 · 点击解锁" if locked else "收藏锁定 · 防止误卖",func():game.toggle_item_favorite(uid),locked)
	favorite.name="Favorite_"+uid
	favorite.add_theme_font_size_override("font_size",12)
	detail.add_child(favorite)
	if in_warehouse:
		if kind in ["ammo","medicine"]:
			base_ui.warehouse_stack_actions(detail,selected,kind)
		else:
			detail.add_child(_button("取出到背包 →",func():game.receive_external_item("warehouse",uid),true))
		_add_sale_action(detail,selected)
		return
	var actions:=HFlowContainer.new();actions.add_theme_constant_override("h_separation",5);actions.add_theme_constant_override("v_separation",5);detail.add_child(actions)
	if worn:
		var current_slot:String=str(state.equipped.find_key(str(selected.uid)))
		actions.add_child(_button("卸下到背包",func():game.unequip_slot(current_slot);_dirty=true))
		if kind in ["gun","melee"]:
			var other_slot:String="secondary" if current_slot=="weapon" else "weapon"
			actions.add_child(_button("移至副手" if other_slot=="secondary" else "移至主手",func():game.equip_weapon_slot(uid,other_slot);_dirty=true))
	elif kind in ["medicine", "equipment", "upgrade", "quest"]:
		actions.add_child(_button("使用" if kind in ["medicine", "upgrade", "quest"] else "装备", func(): game.use_inventory_item(uid); _dirty = true, true))
	if kind in ["gun", "melee"] and not worn:
		actions.add_child(_button("装主手", func(): game.equip_weapon_slot(uid,"weapon"); _dirty = true, true))
		actions.add_child(_button("装副手", func(): game.equip_weapon_slot(uid,"secondary"); _dirty = true))
	if selected.uid not in state.equipped.values():
		actions.add_child(_button("旋转 R", func(): game.rotate_inventory_item(uid); _dirty = true))
		var drop=_button("已锁定" if locked else "丢弃",func():game.drop_inventory_item(uid);_dirty=true)
		drop.disabled=locked
		drop.name="Drop_"+uid
		drop.tooltip_text="先解除收藏锁定才能丢弃。" if locked else "把整组物品放到地面"
		actions.add_child(drop)
	if panel_name == "loot":
		var deposit := _button("放入当前容器 →", func(): game.store_container_item(uid, Vector2i(-1, -1), bool(selected.get("rotated", false))), true)
		deposit.name = "DepositContainer_" + uid
		deposit.disabled = not game.can_store_container_item(uid)
		detail.add_child(deposit)
		return
	if game.game_mode=="extraction" and not game.in_raid:
		if not worn:_add_sale_action(detail,selected)
		var store := _button("卸下并存入仓库" if worn else "存入基地仓库 →", func():game.store_base_item(uid), true)
		store.name = "StoreInWarehouse_" + uid
		detail.add_child(store)
	if panel_name == "storage": detail.add_child(_button("存入储物箱 →", func(): game.store_inventory_item(uid); _dirty = true, true))
	if data.get("slot", "") == "backpack":
		var expansions:int=int(selected.get("bag_expansions",0))
		if expansions < 2:
			if game.game_mode == "classic":
				detail.add_child(_paragraph("扩容材料："+_cost_text(state.bag_expansion_cost(uid)),12,MUTED))
				detail.add_child(_button("工作台扩容 +1 行",func(): game.expand_backpack(uid)))
			elif game.game_mode=="extraction" and not game.in_raid:
				detail.add_child(_button("前往强化工坊扩容",func(): _open_workshop(uid)))
			else: detail.add_child(_paragraph("回到强化工坊可继续扩容。",12,MUTED))
class BodySilhouette:
	extends Control
	func _draw() -> void:
		var scale_factor:float=size.y/104.0;draw_set_transform(Vector2(size.x*(1-scale_factor)*0.5,0),0,Vector2.ONE*scale_factor)
		var c:=Vector2(size.x*0.5,7)
		var steel:=Color("668297");var dark:=Color("23384b");var edge:=Color("94d4be")
		for y in range(4,int(size.y),12):draw_line(Vector2(4,y),Vector2(size.x-4,y),Color(0.35,0.55,0.7,0.08))
		draw_rect(Rect2(c+Vector2(-11,0),Vector2(22,19)),steel);draw_rect(Rect2(c+Vector2(-9,5),Vector2(18,7)),dark)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-17,23),c+Vector2(17,23),c+Vector2(25,52),c+Vector2(20,60),c+Vector2(13,39),c+Vector2(12,67),c+Vector2(9,96),c+Vector2(1,96),c+Vector2(0,66),c+Vector2(-4,96),c+Vector2(-12,96),c+Vector2(-13,64),c+Vector2(-13,39),c+Vector2(-21,61),c+Vector2(-26,55)]),steel)
		draw_rect(Rect2(c+Vector2(-12,26),Vector2(24,30)),dark)
		for x in [-10,-2,6]:draw_rect(Rect2(c+Vector2(x,35),Vector2(6,15)),Color("91a3ae"))
		draw_rect(Rect2(c+Vector2(-10,26),Vector2(20,4)),edge)
		for offset in [Vector2(-34,16),Vector2(31,46),Vector2(-35,82)]:
			draw_line(c+offset,c+offset+Vector2(12,0),edge,1);draw_circle(c+offset,2,edge)

func _in_category(kind: String) -> bool:
	match category:
		"medicine": return kind == "medicine"
		"weapon": return kind in ["gun", "melee"]
		"gear": return kind in ["helmet", "vest", "backpack", "armor", "equipment"]
		"mod": return kind in ["attachment", "plugin", "tech", "upgrade"]
		"material": return kind in ["material", "ammo", "resource", "quest"]
	return true

func _storage_summary_text(entry:Dictionary)->String:
	var summary:Dictionary=GameCatalog.storage_summary(entry)
	var actual:Vector2i=summary.actual
	return "格子容量 %d 列 × %d 行 = %d 格\n扩格增益 +%d 列 / +%d 行 · 负重增益 +%.1f kg"%[actual.x,actual.y,int(summary.cells),int(summary.added_columns),int(summary.added_rows),float(summary.capacity_kg)]

func _affix_text(affix:Dictionary, effect_scale:float=1.0) -> String:
	return GameCatalog.affix_label(affix,effect_scale)

func _highlight_rainbow_affix(label: Label,affix: Dictionary) -> void:
	if is_instance_valid(label) and GameCatalog.affix_quality(affix)==6:
		_bind_quality(label,{"rarity":6})

func _plugin_lines(parent:Node,entry:Dictionary,points:int=13) -> void:
	parent.add_child(_label(base_ui._chip_group_name(GameCatalog.plugin_group(entry)),points,MINT))
	parent.add_child(_paragraph("基础效果 · "+GameCatalog.plugin_core_description(entry),points,MUTED))
	if GameCatalog.plugin_group(entry)=="storage":
		var ability:Dictionary=GameCatalog.plugin_stats(entry)
		parent.add_child(_paragraph("扩容贡献 +%.1f 列／+%.1f 行。行列合计后取整，负重独立计算。"%[float(ability.get("grid_columns_add",0)),float(ability.get("grid_rows_add",0))],points,MINT))
	var effects:Array=entry.get("plugin_affixes",[])
	var effect_scale := GameCatalog.affix_effect_scale(entry)
	for index in range(effects.size()):
		var label := _paragraph("%02d  %s%s"%[index+1,_affix_text(effects[index],effect_scale)," · 已锁" if index in entry.get("plugin_locks",[]) else ""],points,GameCatalog.affix_quality_color(effects[index]))
		parent.add_child(label)
		_highlight_rainbow_affix(label,effects[index])

func _cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in cost:
		parts.append("%s %d/%d" % [GameCatalog.items().get(id, {}).get("name", id), state.count_item(id), cost[id]])
	return "  ·  ".join(parts)

func _build_panel() -> void:
	var tabs := _hbox(modal_body)
	tabs.add_child(_button("建筑与设施", func(): build_tab = "build"; _dirty = true, build_tab == "build"))
	tabs.add_child(_button("制作与加工", func(): build_tab = "craft"; _dirty = true, build_tab == "craft"))
	tabs.add_child(_label("先搜集材料，再选择配方。", 14, MUTED))
	var list := _scroll(modal_body, 430)
	var blueprints:=GridContainer.new();blueprints.columns=2;blueprints.add_theme_constant_override("h_separation",14);blueprints.add_theme_constant_override("v_separation",14);list.add_child(blueprints)
	var entries: Dictionary = GameCatalog.builds() if build_tab == "build" else GameCatalog.recipes()
	for id in entries:
		var data: Dictionary = entries[id]
		var card := _panel(blueprints);card.custom_minimum_size.x=460;card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var row := _vbox(card,10)
		var info := _vbox(row, 6)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name: String = data.get("name", GameCatalog.items().get(id, {}).get("name", id))
		info.add_child(_label(name, 17, PAPER))
		var cost: Dictionary = data.get("cost", data.get("ingredients", {}))
		info.add_child(_paragraph(_cost_text(cost), 13, MUTED))
		if data.has("desc"):
			info.add_child(_paragraph(data.desc, 12, MUTED))
		var build_id: String = id
		if build_tab == "build":
			row.add_child(_button("选择建造 →", func(): close_panels(); game.select_build(build_id), true))
		else:
			row.add_child(_button("制作", func(): game.craft_item(build_id); _dirty = true, true))
	modal_body.add_child(_paragraph("建筑放置在脚边可到达的位置。规划好入口，给自己留一条退路。", 13, MUTED))

var talent_ui := preload("res://scripts/talent_ui.gd").new()

func _skills_panel() -> void:
	if game.game_mode=="dungeon":close_panels();game.dungeon.open_status();return
	if game.game_mode=="extraction":
		talent_ui.render(modal_body,self)
		return
	var summary:=_panel(modal_body);var line:=_hbox(summary,20)
	line.add_child(_label("LV.%02d"%state.level,28,ORANGE));var description:=_vbox(line,4);description.size_flags_horizontal=Control.SIZE_EXPAND_FILL;description.add_child(_label("生存经验 %d"%state.xp,16,PAPER));description.add_child(_label("投入技能点，建立你的长期优势。",13,MUTED));line.add_child(_label("可用技能点  %d"%state.skill_points,20,MINT))
	var list:=_scroll(modal_body,390)
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",14);grid.add_theme_constant_override("v_separation",14);list.add_child(grid)
	var definitions:Dictionary=state.skill_definitions();var index:int=0
	for id in definitions:
		index+=1;var definition:Dictionary=definitions[id];var level:int=int(state.skills.get(id,0));var cap:int=int(definition.get("max",5))
		var card:=_panel(grid);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.custom_minimum_size=Vector2(462,172);var col:=_vbox(card,10)
		var title:=_hbox(col);title.add_child(_label("0%d"%index,21,ORANGE));var name_label:=_label(str(definition.name),23,PAPER);name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.add_child(name_label);title.add_child(_label("%d / %d"%[level,cap],20,MINT))
		var pips:=ProgressBar.new();pips.value=level;pips.max_value=cap;pips.show_percentage=false;pips.custom_minimum_size.y=5;pips.add_theme_stylebox_override("background",_style(LINE,LINE,0));pips.add_theme_stylebox_override("fill",_style(MINT,MINT,0));col.add_child(pips)
		col.add_child(_paragraph(str(definition.desc),14,MUTED))
		var key:String=id;var base_only:bool=game.game_mode=="extraction" and game.in_raid
		var button:=_button("回基地升级" if base_only else "已满级" if level>=cap else "提升 +1  /  消耗 1 技能点",func():game.upgrade_skill(key);_dirty=true,state.skill_points>0)
		button.name="Growth_"+key;button.disabled=base_only or state.skill_points<=0 or level>=cap;col.add_child(button)

func _field_sheet_active() -> bool:
	if game.game_mode!="extraction" or not game.in_raid or game.tutorial_active():return false
	return panel_name in ["pause","abandon_raid"] or (panel_name=="journal" and journal_tab in ["map","forge"] and not game.is_boss_challenge())

func _build_field_sheet() -> void:
	workspace_viewport=get_viewport().get_visible_rect().size
	var chart := panel_name=="journal"
	var backdrop:=ColorRect.new()
	backdrop.color=Color(0.035,0.066,0.08,0.16 if chart else 0.53)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(backdrop)
	var sheet:=PanelContainer.new()
	sheet.name="TacticalMapSheet" if chart else "FieldPauseSheet"
	Instruments.plate(sheet,HarborUI.BRASS,16,.95,chart)
	if chart:
		modal.add_child(sheet)
		sheet.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		sheet.offset_left=-clampf(workspace_viewport.x*0.40,330,610)
		sheet.offset_right=-12
		sheet.offset_top=12
		sheet.offset_bottom=-12
	else:
		var center:=CenterContainer.new()
		modal.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sheet.custom_minimum_size.x=minf(430,workspace_viewport.x-40)
		center.add_child(sheet)
	modal_body=_vbox(sheet,12)
	var header:=_hbox(modal_body,12)
	var title:="随身案卷" if chart and journal_tab=="forge" else "战术地图" if chart else "放弃挑战" if panel_name=="abandon_raid" and game.is_boss_challenge() else "放弃行动" if panel_name=="abandon_raid" else "行动菜单" if coop_ui!=null and coop_ui.active() else "行动暂停"
	if panel_name=="abandon_raid" and game.is_test_forge_room():title="结束首领练习"
	var heading:=HarborUI.heading(_label(title,26,HarborUI.PAPER))
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	if chart:header.add_child(HarborUI.button(self,"收起  J",close_panels))
	modal_body.add_child(HSeparator.new())
	if panel_name=="pause":
		_pause_panel()
	elif panel_name=="abandon_raid":
		_abandon_panel()
	elif journal_tab=="forge":
		_forge_field_archive()
	else:
		_field_chart_page()

func open_forge_evidence() -> void:
	if not game.in_raid or game.forge_task_view().is_empty():return
	forge_code_draft=""
	forge_code_feedback=""
	panel_name="journal"
	journal_tab="forge"
	_rebuild_panel()

func _forge_field_archive() -> void:
	var task:Dictionary=game.forge_task_view()
	modal_body.add_child(HarborUI.button(self,"← 战术地图",func():journal_tab="map";_dirty=true))
	if task.is_empty():return
	var page:=_scroll(modal_body,0)
	page.add_child(HarborUI.heading(_paragraph("%02d  %s"%[int(task.chapter),task.title],22,PAPER)))
	page.add_child(_paragraph(str(task.objective),16,ORANGE))
	if not str(task.get("room","")).is_empty():page.add_child(_paragraph("所在区域  ·  "+str(world.zone_name),14,MUTED))
	var lines:Array=task.get("clues",[])
	if not lines.is_empty():
		page.add_child(HSeparator.new())
		page.add_child(HarborUI.heading(_label("已取得证据",17,MINT)))
		for evidence in lines:page.add_child(_paragraph(str(evidence),15,PAPER))
	if not bool(task.get("can_submit",false)):
		if task.kind=="puzzle" and not task.done and not task.failed:
			var hint := "靠近地图标出的下一份证据并阅读。" if lines.size()<3 else "证据已齐。到口令盘旁输入数字。"
			page.add_child(_paragraph(hint,14,MUTED))
		return
	page.add_child(HSeparator.new())
	var field:=LineEdit.new()
	field.name="ForgeCode"
	field.placeholder_text="输入数字口令"
	field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	field.text=forge_code_draft
	field.max_length=12
	field.text_changed.connect(func(value:String):forge_code_draft=value)
	page.add_child(field)
	var feedback:=_paragraph(forge_code_feedback,14,ORANGE)
	page.add_child(feedback)
	var submit:=func(value:String):
		if not field.editable:return
		var response:String=game.submit_forge_code(value.strip_edges())
		if bool(game.forge_task_view().get("done",false)):
			field.editable=false
			forge_code_feedback=""
			forge_code_draft=""
			_dirty=true
		else:
			forge_code_feedback=response
			feedback.text=forge_code_feedback
	field.text_submitted.connect(submit)
	var go:=HarborUI.button(self,"核验口令",func():submit.call(field.text),true)
	go.name="ForgeCodeSubmit"
	page.add_child(go)

func _field_chart_page() -> void:
	if game.has_method("forge_task_view") and not game.forge_task_view().is_empty():
		var archive:=HarborUI.button(self,"展开本章线索  →",open_forge_evidence)
		archive.name="ForgeEvidence"
		modal_body.add_child(archive)
	var header:=_hbox(modal_body,8)
	var identity := _vbox(header,2)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var zone:=HarborUI.heading(_label(world.zone_name,22,HarborUI.PAPER))
	identity.add_child(zone)
	chart_boss_count_label = _label("",13,IslandMap.BOSS_INK)
	chart_boss_count_label.name = "ChartBossesRemaining"
	chart_boss_count_label.visible = RaidCatalog.maps().has(world.zone_id)
	identity.add_child(chart_boss_count_label)
	header.add_child(_label("N ↑",14,HarborUI.AMBER))
	var aspect:=AspectRatioContainer.new()
	aspect.ratio=world.world_size.x/world.world_size.y
	aspect.size_flags_vertical=Control.SIZE_EXPAND_FILL
	modal_body.add_child(aspect)
	var map:=IslandMap.new()
	map.name="ExpandedTacticalChart"
	expanded_map=map
	map.owner_hud=self
	map.large=true
	map.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map.size_flags_vertical=Control.SIZE_EXPAND_FILL
	aspect.add_child(map)
	if chart_boss_count_label.visible:
		_refresh_raid_boss_count(chart_boss_count_label,map)
	var legend:=_hbox(modal_body,16)
	for key in [["▲  你",HarborUI.PAPER],["◎  目标",HarborUI.AMBER],["□  撤离",MINT],["◆  首领",IslandMap.BOSS_INK]]:
		legend.add_child(_label(key[0],13,key[1]))
	var target:Dictionary=game.quest_target()
	if not target.is_empty() and not game.extraction_points.any(func(point):return point.pos==target.get("pos")):
		modal_body.add_child(_paragraph(str(target.get("name","当前目标")),16,HarborUI.AMBER))
	for point:Dictionary in game.extraction_points:
		var bearing:Vector2=Vector2(point.pos)-game.player_pos
		var compass:=["东","东南","南","西南","西","西北","北","东北"]
		var exit_row:=_hbox(modal_body,8)
		var exit_name:=_label("□  "+str(point.name),14,MINT)
		exit_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		exit_row.add_child(exit_name)
		exit_row.add_child(_label(compass[posmod(roundi(bearing.angle()/(PI/4.0)),8)] if bearing.length()>95.0 else "已抵达",12,HarborUI.MUTED))
	modal_body.add_child(HarborUI.button(self,"行动规则与操作",func():journal_tab="story";_dirty=true))

func _journal_panel() -> void:
	var tabs := _hbox(modal_body)
	tabs.add_child(_button("行动规则与操作" if game.game_mode!="classic" else "故事与操作", func(): journal_tab = "story"; _dirty = true, journal_tab == "story"))
	tabs.add_child(_button("行动地图" if game.game_mode!="classic" else "区域路线图", func(): journal_tab = "map"; _dirty = true, journal_tab == "map"))
	if journal_tab == "map":
		_journal_map()
		return
	if game.game_mode=="dungeon":
		modal_body.add_child(_paragraph("逐层探索随机地牢，击败敌人后寻找符柱或出口。每次出现选择时挑选一种祝福；本局祝福影响实际战斗。J查看当前地牢，B查看本局效果与局外成长，营地可购买永久成长。",20,PAPER))
		modal_body.add_child(_button("查看地牢成长",func():close_panels();game.dungeon.open_status(),true))
		return
	if game.game_mode=="extraction":
		_raid_guide_panel()
		return
	var cols := _hbox(modal_body, 32)
	var story := _vbox(cols, 13)
	story.custom_minimum_size.x = 440
	story.add_child(_label("雾岸 → 临江 → 临川", 21, ORANGE))
	story.add_child(_paragraph("最后一条消息来自父亲：\n“小舟，先来临江市。我们会等你。”\n\n那之后，信号消失了。你在一艘搁浅的小船边醒来，背包里只剩少量医疗品，一根撬棍，以及一张回家的旧照片。", 17, PAPER))
	story.add_child(_paragraph("雾岸岛的无线电指向临江市。医院、档案馆与通往故乡的公路还藏着更多线索。找到父母之前，不要停下。", 15))
	story.add_child(_label("旅程路线", 14, MINT))
	story.add_child(_paragraph("雾岸岛  →  临江市  →  临川故乡\n三个区域均可探索。沿着父母留下的线索前进。", 14))
	var guide := _vbox(cols, 12)
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide.add_child(_label("活下去的办法", 21, MINT))
	for text in ["WASD 移动 · SHIFT 冲刺 · 右键瞄准", "左键攻击 · R 换弹 · 1 / 2 主副武器", "E 搜刮 / 采集 / 互动 · H 包扎", "固定俯视 · 瞄具与词条可扩大视野", "TAB 背包改装 · B 建造制作 · C 成长", "J 日志 · ESC 暂停与手动存档"]:
		guide.add_child(_paragraph(text, 14, PAPER))
	guide.add_child(_paragraph("避免过载，留体力撤退。枪声会招来感染者；近战适合开局。守关者的重击有明显蓄力，向侧面绕开后再出手。", 14, MUTED))

func _pause_panel() -> void:
	var multiplayer:bool=coop_ui!=null and coop_ui.active()
	var challenge: bool=game.is_boss_challenge()
	var field_menu:=_field_sheet_active()
	var actions:VBoxContainer
	if field_menu:
		var help:="暂停期间计时停止。结束挑战后恢复入场配装。" if challenge else "暂停期间计时停止，继续即可返回战场。"
		if multiplayer:help="合作行动仍在进行。"
		modal_body.add_child(_paragraph(help,14,HarborUI.MUTED))
		actions=_vbox(modal_body,7)
	else:
		var columns:=_hbox(modal_body,28)
		var info:=_vbox(columns,16)
		info.custom_minimum_size.x=380
		info.add_child(HarborUI.heading(_label("行动菜单" if multiplayer else "暂停行动",30,PAPER)))
		info.add_child(_paragraph(str(game.quest_info().get("title","继续探索")),19,ORANGE))
		info.add_child(_paragraph("进度保存在本机。读取存档会替换尚未保存的进度。",14,MUTED))
		actions=_vbox(columns,10)
		actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var entries:Array=[["继续行动  →","resume"],["保存进度","save"],["读取存档","load"],["游戏设置","settings"],["查看行动地图","journal"],["返回主界面","modes"]]
	if game.game_mode=="extraction" and game.in_raid and not game.tutorial_active():
		entries=[["继续行动  →","resume"],["查看行动地图","journal"],["游戏设置","settings"],["保存并返回主菜单","modes"],["放弃本局","abandon"]]
	if game.is_test_forge_room():
		entries=[["继续练习  →","resume"],["查看房间地图","journal"],["游戏设置","settings"],["返回首领选择","abandon"]]
	if challenge:
		entries=[["继续挑战  →","resume"],["重新挑战","retry_challenge"],["游戏设置","settings"],["放弃挑战","abandon"]]
	if multiplayer:entries=[["继续探索  →","resume"],["合作房间 / 队员状态","coop"],["游戏设置","settings"],["查看行动地图","journal"],["离开合作房间","coop_leave"]]
	for entry in entries:
		var action:String=entry[1];var button:=_button(entry[0],func():_pause_action(action),action=="resume");button.custom_minimum_size.y=40 if field_menu else 49;actions.add_child(button)
		if action=="abandon":button.name="AbandonRaid";button.add_theme_color_override("font_color",Color("f3a097"))
		if action=="retry_challenge":button.name="RestartCurrentBossChallenge";button.disabled=game.boss_challenge_run.pending_victory

func _abandon_panel() -> void:
	if not _field_sheet_active():modal_body.add_child(HarborUI.heading(_label("放弃本局？",32,HarborUI.PAPER)))
	var consequence := "结束挑战并恢复开战前的装备与消耗品。" if game.is_boss_challenge() else "按撤离失败结算。随身装备和战利品会丢失，入场费不退。"
	var practice:bool=game.is_test_forge_room()
	if practice:consequence="返回首领选择，并恢复入场前的装备和弹药。"
	modal_body.add_child(_paragraph(consequence,16,HarborUI.MUTED))
	var row := _hbox(modal_body,10)
	row.add_child(_button("继续行动",close_panels,true))
	var confirm := _button("结束练习" if practice else "确认放弃",game.abandon_raid)
	confirm.name="ConfirmAbandonRaid"
	confirm.add_theme_color_override("font_color",Color("f3a097"))
	row.add_child(confirm)

func _pause_action(action: String) -> void:
	match action:
		"resume": close_panels()
		"retry_challenge": game.boss_challenge_run.restart()
		"abandon": toggle_panel("abandon_raid")
		"coop":base_ui.tab="coop";toggle_panel("base")
		"coop_leave":coop_ui.request_leave()
		"settings":toggle_panel("settings")
		"difficulty":
			if game.game_mode=="dungeon":close_panels();game.dungeon.open_status()
			else:toggle_panel("difficulty")
		"modes": game.show_mode_menu()
		"save": game.save_game()
		"load": game.load_game()
		"journal": toggle_panel("journal")
		"restart": close_panels(); game.restart_game()

class NarrativeMark:
	extends Control
	var subject:String="signal"
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,size),Color("111f2d"))
		for x in range(0,int(size.x),20):draw_line(Vector2(x,0),Vector2(x,size.y),Color(0.3,0.5,0.65,0.1))
		for y in range(0,int(size.y),20):draw_line(Vector2(0,y),Vector2(size.x,y),Color(0.3,0.5,0.65,0.1))
		var c:=size*0.5
		if subject=="home":
			draw_colored_polygon(PackedVector2Array([c+Vector2(-103,-18),c+Vector2(0,-100),c+Vector2(103,-18)]),Color("557082"))
			draw_rect(Rect2(c+Vector2(-80,-18),Vector2(160,132)),Color("344b5c"));draw_rect(Rect2(c+Vector2(12,18),Vector2(42,96)),Color("f4b078"));draw_rect(Rect2(c+Vector2(-56,18),Vector2(42,42)),Color("94d4be"));draw_line(c+Vector2(-56,39),c+Vector2(-14,39),Color("344b5c"),4);draw_line(c+Vector2(-35,18),c+Vector2(-35,60),Color("344b5c"),4)
		elif subject=="loss":
			draw_arc(c,88,0,TAU,64,Color("704c43"),3);draw_arc(c,106,0.2,PI*1.7,40,Color("3c4c5c"),2)
			draw_line(c+Vector2(-34,-34),c+Vector2(34,34),Color("e39b7c"),10);draw_line(c+Vector2(34,-34),c+Vector2(-34,34),Color("e39b7c"),10)
		else:
			for radius in [40,68,96]:draw_arc(c,radius,-PI*0.8,PI*0.8,40,Color("94d4be"),2)
			draw_rect(Rect2(c+Vector2(-65,-27),Vector2(102,69)),Color("354c60"));draw_rect(Rect2(c+Vector2(-53,-16),Vector2(64,24)),Color("f4b078"));draw_rect(Rect2(c+Vector2(-64,49),Vector2(106,8)),Color("b1c0b8"));draw_line(c+Vector2(-36,-26),c+Vector2(-57,-88),Color("b1c0b8"),4)

func _narrative_columns(subject:String,code:String) -> VBoxContainer:
	var row:=_hbox(modal_body,28)
	var side:=_vbox(row,12);side.custom_minimum_size.x=330
	var art:=NarrativeMark.new();art.subject=subject;art.custom_minimum_size=Vector2(330,340);art.mouse_filter=Control.MOUSE_FILTER_IGNORE;side.add_child(art)
	side.add_child(_label(code,12,ORANGE))
	var reading:=_vbox(row,16);reading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return reading

func _death_panel() -> void:
	var reading:=_narrative_columns("loss","SIGNAL LOST  /  行动记录已封存")
	reading.add_child(_label("暂时失去联络",32,PAPER))
	reading.add_child(_paragraph("这段路停在了这里。\n下一次，为逃离留一条路线。",20,MUTED))
	var stats:=_panel(reading);var info:=_hbox(stats,20);info.add_child(_label("LV.%02d"%state.level,24,ORANGE));info.add_child(_label("击败 %d 名敌人"%game.kills,17,PAPER))
	if game.game_mode=="extraction":
		reading.add_child(_paragraph("随身物品与装备已经遗失。基地仓库、账户和成长进度已保留。",16,PAPER))
		reading.add_child(_button("返回避难所  →",func():game.return_after_death(),true))
	else:
		reading.add_child(_paragraph("可从上次保存的节点继续，也可以重新开始雾岸岛的旅程。",16,PAPER))
		reading.add_child(_button("读取上次存档",game.load_game,true))
		reading.add_child(_button("重新开始雾岸岛",func():close_panels();game.restart_game()))

func _ending_panel() -> void:
	var reading:=_narrative_columns("home","JOURNEY COMPLETE  /  雾岸 → 临江 → 临川")
	reading.add_child(_label("“小舟，你终于回来了。”",27,PAPER))
	reading.add_child(_paragraph("父亲把门闩放下，母亲的手还在发抖。炉子上有一锅温热的粥，窗边放着你出门前穿过的旧拖鞋。\n\n外面的世界没有恢复平静。但这一刻，你终于找到了回家的路。",20,PAPER))
	reading.add_child(_paragraph("三章旅程完成。继续搜集、建造，守住这份团圆。",15,ORANGE))
	reading.add_child(_button("留在故乡，继续生存",close_panels,true))
	reading.add_child(_button("保存这段旅程",func():game.save_game()))

func rebuild_current_panel() -> void:
	var network=game.get("coop") if is_instance_valid(game) else null
	if is_instance_valid(network) and network.host_raid() and network.bound_peer_id!=network.local_peer_id:return
	_dirty = true

func _auto_organize_control(parent: Node) -> void:
	var toggle:=CheckButton.new()
	toggle.name="AutoOrganize"
	toggle.text="自动整理"
	toggle.tooltip_text="默认开启。保险箱按可出售金额排序；其余弹药和药品优先放入弹挂。"
	toggle.add_theme_font_size_override("font_size",11)
	toggle.button_pressed=state.auto_organize
	toggle.toggled.connect(func(value:bool):game.set_auto_organize(value))
	parent.add_child(toggle)

func _add_sale_action(parent: Node,entry: Dictionary) -> void:
	var allowed: bool=base_ui._sale_allowed(entry)
	var uid: String=str(entry.uid)
	var sale=_button("出售此物 · "+_money(game.expedition.sale_value(entry)) if allowed else "不可出售 · 收藏/穿戴",func():game.sell_selected_items([uid]))
	sale.name="SellSingle_"+uid;sale.disabled=not allowed
	parent.add_child(sale)
	if panel_name=="base" and base_ui.tab=="warehouse" and allowed:
		parent.add_child(_button("加入 / 移出出售勾选",func():base_ui._toggle_warehouse_sale(uid)))

func _storage_panel() -> void:_external_panel("storage")

func _loot_panel() -> void:_external_panel("loot")

func _external_panel(source: String) -> void:
	_inventory_summary()
	var area:Vector2=_workspace_content_size();var height:float=maxf(400,area.y-42)
	var gear_width:float=clampf(area.x*.162,200,266)
	var container_width:float=clampf(area.x*.29,246,444) if source=="loot" else clampf(area.x*.25,250,334)
	var bag_width:float=area.x-gear_width-container_width-24
	var columns:=_hbox(modal_body,12);columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var gear:=_vbox(columns,6);gear.custom_minimum_size.x=gear_width
	_section(gear,"01","穿戴装备");_equipment_panel(gear,true,int(height-30))
	var bag:=_vbox(columns,6);bag.custom_minimum_size.x=bag_width;bag.name="CarriedWorkspace"
	_section(bag,"02","自己携行");_bag_grid(bag,height-30,bag_width,false)
	var container:=_vbox(columns,6);container.custom_minimum_size.x=container_width
	container.name="ContainerInspector"
	var grouped: bool = source=="loot" and game.nearby_loot_sources.size()>1
	if grouped:
		var count: int = game.nearby_loot_sources.size()
		var index: int = game.nearby_loot_sources.find(game.active_container)
		var switcher := _hbox(container,5)
		switcher.name="NearbyLootPages"
		var previous := _button("‹",game.page_nearby_loot.bind(-1))
		previous.disabled=index<=0
		switcher.add_child(previous)
		var position := _label("附近物资  %d / %d"%[index+1,count],12,MUTED)
		position.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		position.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		switcher.add_child(position)
		var next := _button("›",game.page_nearby_loot.bind(1))
		next.disabled=index>=count-1
		switcher.add_child(next)
	var heading:=_label(game.container_name() if source=="loot" else "储物箱",15,ORANGE);heading.clip_text=true;heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;container.add_child(heading)
	if source=="storage":storage_target=container
	var records:Array=game.external_items(source)
	var persistent_layout:bool=source=="loot" and (records.is_empty() or records[0].has("cell"))
	var controls:=_hbox(container,5)
	if source=="loot":controls.add_child(_button("全部拿取",func():game.take_all_loot();_dirty=true))
	var sort_button:Button
	if persistent_layout:
		sort_button=_button("按价值定位",_focus_external_value);sort_button.name="LocateBestValue";sort_button.disabled=records.is_empty()
		sort_button.tooltip_text="按每格价值由高到低定位；保留已有格子位置。"
	else:sort_button=_button("每格价值 ↓" if loot_sort_value else "容器顺序",func():loot_sort_value=not loot_sort_value;external_page=0;_dirty=true,loot_sort_value)
	controls.add_child(sort_button)
	var pixels: float = floorf(minf((container_width-4)/8,(height-246-(34 if grouped else 0))/10)) if source=="loot" else minf(27,minf((container_width-4)/8,(height-330)/10))
	external_grid=ExternalItemGrid.new();external_grid.configure(state,game,source,Vector2i(8,10),pixels)
	if source=="loot":external_grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	external_grid.heading="物资格舱";external_grid.selected_key=selected_external_key
	if loot_sort_value and not persistent_layout:records.sort_custom(func(a:Dictionary,b:Dictionary):return _value_per_cell(a.item)>_value_per_cell(b.item))
	external_grid.set_records(records,external_page);external_page=external_grid.page
	external_grid.record_selected.connect(func(key:String):_select_external_record(source,key))
	container.add_child(external_grid)
	var pages:=_hbox(container,5);pages.add_child(_button("‹",func():_change_external_page(-1)))
	external_page_label=_label("",11,MUTED);external_page_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;external_page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;pages.add_child(external_page_label)
	pages.add_child(_button("›",func():_change_external_page(1)));_change_external_page(0)
	inventory_detail=_scroll(container,0 if source=="loot" else int(maxf(120,height-(pixels*10+28)-104)))
	if source=="loot":
		inventory_detail.name="LootSelectionActions"
		inventory_detail.add_theme_constant_override("separation",5)
	_populate_inventory_detail()

func _value_per_cell(entry: Dictionary) -> float:
	return float(GameCatalog.item_value(entry))/maxi(1,state.item_cell_count(entry))

func _focus_external_value()->void:
	var ranked:Array=external_grid.records.duplicate(false)
	if ranked.is_empty():return
	ranked.sort_custom(func(a:Dictionary,b:Dictionary):return _value_per_cell(a.item)>_value_per_cell(b.item))
	var next:int=0
	for index in ranked.size():
		if str(ranked[index].key)==selected_external_key:next=(index+1)%ranked.size();break
	var record:Dictionary=ranked[next]
	external_grid.page=int(record.get("page",0));_change_external_page(0)
	_select_external_record(external_grid.source,str(record.key))

func _change_external_page(delta: int) -> void:
	external_grid.page=clampi(external_grid.page+delta,0,external_grid.pages.size()-1)
	external_page=external_grid.page
	external_grid.queue_redraw()
	external_page_label.text="%d / %d 页"%[external_page+1,external_grid.pages.size()]

func _select_external_record(source: String,key: String) -> void:
	selected_uid="";selected_external_source=source;selected_external_key=key
	if is_instance_valid(inventory_grid):inventory_grid.selected_uid="";inventory_grid.queue_redraw()
	if is_instance_valid(external_grid):external_grid.selected_key=key;external_grid.queue_redraw()
	if not is_instance_valid(inventory_detail):return
	for child in inventory_detail.get_children():inventory_detail.remove_child(child);child.queue_free()
	_populate_inventory_detail()

func _populate_external_detail(parent: Node) -> void:
	var selected: Dictionary = external_grid.record_for(selected_external_key).get("item", {})
	if selected.is_empty():
		if panel_name != "loot":parent.add_child(_paragraph("点击物品检视，或拖入自己的格子／装备槽。",14,MUTED))
		return
	var data: Dictionary=state.catalog.get(selected.id,{})
	if panel_name == "loot":
		_loot_action_title(parent, selected, data)
		if data.get("kind","")=="gun" and not selected.get("attachments",{}).is_empty():
			attachment_slots(parent,selected,true,selected_external_source,selected_external_key)
		_external_transfer_actions(parent, data)
		return
	parent.add_child(_quality_text(str(data.get("name",selected.id)),16,selected,true))
	var picture:=ItemIcon.new();picture.setup(state,game);picture.entry=selected;picture.custom_minimum_size=Vector2(120,45);picture.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(picture)
	var level_text: String=" · +%d"%int(selected.get("upgrade",0)) if GameCatalog.enhancement_eligible(selected) else ""
	parent.add_child(_paragraph("%s%s · %s"%[GameCatalog.quality_name(selected),level_text,state.item_footprint_label(selected)],13,GameCatalog.quality_color(selected)))
	parent.add_child(_paragraph("售价 %s
每格 %s"%[_money(GameCatalog.item_value(selected)),_money(int(_value_per_cell(selected)))],14,ORANGE))
	if data.get("kind","")=="plugin":_plugin_lines(parent,selected)
	else:parent.add_child(_paragraph(item_description(selected,data),13,MUTED))
	var set_note:=gear_bonus_summary(selected,data)
	if not set_note.is_empty():parent.add_child(_paragraph(set_note,13,HarborUI.AMBER))
	if data.get("kind","")=="gun":
		var profile:Dictionary=GameCatalog.weapon_profile(selected)
		parent.add_child(_paragraph("%s型号 · %s\n持续 %.1f DPS（含换弹）"%[profile.category_name,profile.role,profile.sustain_dps],13,ORANGE))
	_external_transfer_actions(parent, data)

func _loot_action_title(parent: Node, entry: Dictionary, data: Dictionary) -> void:
	var label := _quality_text(str(data.get("name", entry.id)),13,entry)
	label.name = "LootSelectionName"
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	item_hover.bind(label, func(): return entry)
	parent.add_child(label)

func _external_transfer_actions(parent: Node, data: Dictionary) -> void:
	var key: String=selected_external_key
	var source: String=selected_external_source
	var take := _button("拿取到背包 →",func():game.receive_external_item(source,key),true)
	take.name = "TakeExternalItem"
	parent.add_child(take)
	if data.get("kind","") in ["gun","melee"]:
		var controls: Node = _hbox(parent,5) if source=="loot" else parent
		for target in ["weapon","secondary"]:
			var slot: String = target
			var equip := _button("直接装备主手" if slot=="weapon" else "直接装备副手",func():game.receive_external_item(source,key,Vector2i(-1,-1),false,slot))
			equip.name = "EquipExternal_" + slot
			equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			controls.add_child(equip)
	elif data.get("kind","")=="equipment":
		var slot: String=str(data.get("slot",""))
		parent.add_child(_button("直接穿戴",func():game.receive_external_item(source,key,Vector2i(-1,-1),false,slot)))


func _equipment_slot_at(point: Vector2) -> String:
	for slot in equipment_targets:
		var target: Control=equipment_targets[slot]
		if _visible_mod_target(target, point):return slot
	return ""

func external_drop_preview(entry: Dictionary,point: Vector2,rotated: bool,anchor:Vector2i=Vector2i.ZERO) -> bool:
	if state.catalog.get(entry.id,{}).get("kind","") in ["plugin","attachment"]:
		var destination := _mod_target_at(point)
		if not destination.is_empty():return _mod_drop_allowed(entry,destination)
	var slot: String=_equipment_slot_at(point)
	if slot!="":
		var data: Dictionary=state.catalog.get(entry.id,{})
		return data.get("kind","") in ["gun","melee"] if slot in ["weapon","secondary"] else str(data.get("slot",""))==slot
	if is_instance_valid(inventory_grid) and inventory_grid.contains_global_point(point):
		var hovered:Vector2i=inventory_grid.cell_at_global(point)
		if hovered.x<0:return false
		var cell:Vector2i=hovered-anchor
		if cell.x<0 or cell.y<0:return false
		var candidate: Dictionary=entry.duplicate(true)
		var maximum: int=int(state.catalog.get(candidate.id,{}).get("stack_max",1))
		candidate.qty=mini(int(candidate.get("qty",1)),maximum)
		if maximum>1:candidate.erase("uid")
		return state.can_insert_entry_at(candidate,cell,rotated)
	return false

func try_external_source_drop(source: String,key: String,point: Vector2,rotated: bool,anchor:Vector2i=Vector2i.ZERO) -> bool:
	var incoming: Dictionary = {}
	if source == "warehouse":
		incoming = game.expedition._find(state, key)
	elif is_instance_valid(external_grid) and external_grid.source == source:
		incoming = external_grid.record_for(key).get("item", {})
	var kind: String = str(state.catalog.get(incoming.get("id", ""), {}).get("kind", ""))
	if kind in ["plugin", "attachment"]:
		var destination := _mod_target_at(point)
		var target_uid: String = str(destination.get("uid", ""))
		if not target_uid.is_empty():
			if not _mod_drop_allowed(incoming, destination):
				notify("此部件不适合该槽位，或当前无法安装。")
				return false
			if kind == "plugin":
				if source == "warehouse":return _install_dragged_module(key,incoming,destination)
				notify("请先把芯片带回避难所，再安装到对应装备。")
				return false
			if source == "warehouse":return _install_inspected_attachment(target_uid, key)
			return game.receive_external_item(source, key, Vector2i(-1, -1), rotated, "", target_uid)
	var slot: String=_equipment_slot_at(point)
	if slot!="":return game.receive_external_item(source,key,Vector2i(-1,-1),rotated,slot)
	if is_instance_valid(inventory_grid) and inventory_grid.contains_global_point(point):
		var hovered:Vector2i=inventory_grid.cell_at_global(point)
		if hovered.x<0:notify("请放到背包或弹挂的格子内，标题和分隔栏不能放物品。");return false
		var cell:Vector2i=hovered-anchor
		if cell.x<0 or cell.y<0:notify("物品超出分舱边界，请往格子内移动。");return false
		return game.receive_external_item(source,key,cell,rotated)
	notify("请拖到自己的背包格子或对应装备槽。")
	return false

func _sorted_loot(found: Array) -> Array:
	var rows: Array=[]
	for index in range(found.size()):
		var entry: Dictionary=found[index].get("saved_item",found[index])
		var dims: Array=GameCatalog.items().get(entry.get("id",""),{}).get("size",[1,1])
		rows.append({"index":index,"item":found[index],"per_cell":float(GameCatalog.item_value(entry))/maxi(1,int(dims[0])*int(dims[1]))})
	if loot_sort_value:rows.sort_custom(func(a: Dictionary,b: Dictionary):return a.per_cell>b.per_cell if a.per_cell!=b.per_cell else a.index<b.index)
	return rows

func _container_item_row(parent: Node, item: Dictionary, action: Callable, action_label: String, selection: Callable=Callable(), selected: bool=false) -> void:
	var entry: Dictionary = item.get("saved_item", item)
	var data: Dictionary = GameCatalog.items().get(entry.get("id", ""), {})
	var rarity: int=clampi(int(entry.get("rarity",data.get("rarity",0))),0,RARITIES.size()-1)
	var row_panel := _panel(parent)
	row_panel.name="ContainerItem_"+str(entry.get("uid",str(parent.get_child_count())))
	row_panel.add_theme_stylebox_override("panel",_style(Color("223c3b") if selected else Color("1c3034"),MINT if selected else LINE,7))
	item_hover.bind(row_panel,func(): return entry)
	if selection.is_valid():
		row_panel.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		row_panel.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:selection.call()
		)
	var row := _hbox(row_panel, 8)
	var icon := ItemIcon.new()
	icon.setup(state,game)
	icon.entry=entry
	icon.custom_minimum_size = Vector2(46, 52)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var col := _vbox(row, 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_quality_text("%s%s ×%d" % ["◆ " if bool(entry.get("favorite",false)) else "",data.get("name",entry.get("id","物品")),entry.get("qty",1)],13,entry,true))
	var dims: Array=data.get("size",[1,1])
	var value: int=GameCatalog.item_value(entry)
	col.add_child(_paragraph("%s · %d×%d格\n售价 %s · 每格 %s" % [GameCatalog.quality_name(entry),dims[0],dims[1],_money(value),_money(value/maxi(1,int(dims[0])*int(dims[1])))],11,GameCatalog.quality_color(entry)))
	var take := _button(action_label, action)
	take.add_theme_font_size_override("font_size", 12)
	row.add_child(take)

class ItemIcon:
	extends InventoryGrid
	var entry: Dictionary = {}
	var show_quality_frame: bool = true
	func setup(survival: SurvivalState, game_node: Node, pixels: float = 40.0, _layout: String = "stacked") -> void:
		# An icon paints one entry. It has no independent grid or pointer handling.
		state = survival
		game = game_node
		cell_size = pixels
		font = preload("res://assets/NotoSansCJKsc-Regular.otf")
		catalogue = state.catalog
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		set_process_input(false)

	func _has_rainbow() -> bool:return show_quality_frame and GameCatalog.quality_tier(entry)==6 and ItemArt.Elemental.element(entry).is_empty()
	func _draw() -> void:
		if not entry.is_empty():
			# Packing rotation belongs to grid cells; gear cards and inspection pictures stay upright.
			var display:Dictionary=entry.duplicate(false);display.rotated=false
			_draw_item_icon(Rect2(Vector2.ZERO,size),display)
			if show_quality_frame and (GameCatalog.quality_tier(entry)==6 or not ItemArt.Elemental.element(entry).is_empty()):
				_draw_quality_frame(Rect2(Vector2.ONE,size-Vector2.ONE*2),entry)

class WarehouseItemPreview extends ItemIcon:
	func _draw() -> void:
		WeaponPreview.draw_workbench(self, Rect2(Vector2.ZERO, size))
		if entry.is_empty():
			return
		super._draw()
		# Show the actual packed shape, including the gaps in irregular melee weapons.
		var dimensions := state.item_size(entry)
		var pitch := clampf(floorf(30.0 / maxi(1, maxi(dimensions.x, dimensions.y))), 2.0, 5.0)
		var origin := (size - Vector2(dimensions) * pitch - Vector2(6, 6)).floor()
		var rows := state.item_grid_rows(entry, bool(entry.get("rotated",false)))
		draw_rect(Rect2(origin-Vector2(2,2), Vector2(dimensions)*pitch+Vector2(3,3)), Color("152424e8"))
		for y in dimensions.y:
			for x in dimensions.x:
				var occupied := SurvivalState.Footprint.contains(rows, Vector2i(x,y))
				draw_rect(Rect2(origin + Vector2(x, y) * pitch, Vector2.ONE * (pitch - 1)), Color("d5bf92") if occupied else Color("425451"))

func _dialogue_panel() -> void:
	var reading:=_narrative_columns("signal","INCOMING MESSAGE  /  接收到一条线索")
	reading.add_child(_label(game.dialogue_title,26,MINT))
	var text_box:=_scroll(reading,300)
	text_box.add_child(_paragraph(game.dialogue_text,20,PAPER))
	reading.add_child(_button("记住这条线索，继续上路  →",close_panels,true))

func _preview_weapon_stats(instance: Dictionary,data: Dictionary) -> Dictionary:
	var result: Dictionary=state.configured_weapon_stats(instance)
	result.damage=float(result.damage)*(1.0+state.operator_bonus("damage"))
	if game.game_mode=="dungeon" and is_instance_valid(game.dungeon):return game.dungeon.weapon_stats(result)
	return result

func _journal_map() -> void:
	var row := _hbox(modal_body, 24)
	var map_card := _panel(row)
	var map_col:=_vbox(map_card,8)
	_section(map_col,"01","区域测绘","N ↑ / LIVE POSITION")
	var map_view := IslandMap.new()
	expanded_map = map_view
	map_view.owner_hud = self
	map_view.large = true
	map_view.custom_minimum_size = Vector2(560, 420)
	map_col.add_child(map_view)
	var notes_col := _vbox(row, 10)
	notes_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var notes := _scroll(notes_col, 396)
	var map_data: Dictionary = world.get_map_data()
	notes.add_child(_label(str(map_data.get("name", "区域地图")), 20, MINT))
	if not world.raid_water.is_empty() or not world.raid_hazards.is_empty():_terrain_legend(notes)
	var target: Dictionary = game.quest_target()
	if not target.is_empty(): notes.add_child(_paragraph("◉ 当前目标：" + str(target.get("name", "")), 15, ORANGE))
	var poi_index: int = 0
	for poi in map_data.get("pois", []):
		poi_index += 1
		if poi.get("label","")=="BOSS":continue
		notes.add_child(_paragraph("%02d  %s" % [poi_index, str(poi.get("name", "未知地点"))], 14, PAPER))
	notes.add_child(_paragraph("浅色箭头表示你，琥珀圆圈表示目标，珊瑚色菱形表示存活首领。地图朝北。", 13, MUTED))
	var quest: Dictionary = game.quest_info()
	notes.add_child(_paragraph(str(quest.get("detail", "沿着线索前进。")), 14, ORANGE))

func _add_overflow_tray(parent: Node) -> void:
	var overflow: Array = state.overflow_items()
	if overflow.is_empty(): return
	parent.add_child(_label("待整理物品 %d 件 · 物品已保留" % overflow.size(), 14, ORANGE))
	var list := _scroll(parent, 70)
	list.get_parent().size_flags_vertical = Control.SIZE_FILL
	for item in overflow:
		var uid: String = item.uid
		var name: String = GameCatalog.items().get(item.id, {}).get("name", item.id)
		var row := _hbox(list, 6)
		var select := _button("%s ×%d" % [name, item.qty], func(): _select_grid_item(uid))
		select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(select)
		var drag := _button("拖入网格", func(): pass)
		drag.button_down.connect(func(): inventory_grid.begin_external_drag(uid); _select_grid_item(uid))
		row.add_child(drag)

func _state_signature() -> String:
	# Mutations call rebuild_current_panel(); polling only watches small headers and selection.
	# Never serialize the inventory or unlimited warehouse just to decide whether UI changed.
	var parts: Array=[panel_name,get_viewport().get_visible_rect().size,state.inventory.size(),state.equipped.hash(),state.skill_points,state.skills.hash(),state.active_weapon_slot]
	if selected_uid!="":parts.append(state.get_item(selected_uid).hash())
	if game.get("expedition")!=null and panel_name in ["base","settlement"]:
		parts.append(game.expedition.credits)
		parts.append(game.expedition.warehouse.size())
		parts.append(game.expedition.get("revision"))
		parts.append(game.expedition.collection_log.size())
	return str(parts)

func _open_workshop(uid: String) -> void:
	base_ui.tab = "workshop"
	base_ui.workshop_page = "equipment"
	base_ui.workshop_uid = uid
	if panel_name == "base": rebuild_current_panel()
	else: game.open_base_panel("workshop")

func _raid_guide_panel() -> void:
	var cols := _hbox(modal_body,26)
	var rules := _vbox(cols,12)
	rules.custom_minimum_size.x=450
	rules.add_child(_label("把收获带回灯塔",22,MINT))
	for text in ["战利品按实际尺寸占格。弹挂可收纳任意放得下的物品，自动整理时优先放弹药和药品。", "成功撤离可带回物资，藏品点亮图鉴。阵亡或超时会失去普通随身物资，随身保险箱、基地账户与仓库保留。", "普通档有3个撤离点，机密档2个，绝密及以上1个。要求中继的档位需先联络；在任一可用点停留5秒，受伤或离开会中断。", "战区高价值保险箱独立抽取稀有藏品，没有每局保底。行动计时在查看面板时暂停。"]:
		rules.add_child(_paragraph(text,15,PAPER))
	var guide := _vbox(cols,12)
	guide.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	guide.add_child(_label("行动操作",22,ORANGE))
	for text in ["WASD 移动 · SHIFT 冲刺", "左键攻击 · 右键瞄准 · R 换弹", "1 主武器 · 2 副武器", "空格 角色技能 · C 查看局外成长", "TAB 背包与附近物资 · E 互动", "J / M 行动地图 · B 强化工坊", "固定俯视 · 瞄具与词条可扩大视野", "H 快速治疗 · ESC 暂停 / 存档"]:
		guide.add_child(_paragraph(text,14,PAPER))

func _terrain_legend(parent: Node) -> HBoxContainer:
	var legend := _hbox(parent,8)
	for entry in [["■ 水域",Color("659dc4")],["■ 通路",Color("b1bdb6")],["■ 污染区",Color("91ad6a")]]:
		legend.add_child(_label(entry[0],11,entry[1]))
	return legend

func _money(amount: int) -> String:
	if amount<0:return "−"+_money(-amount)
	if amount>=10000:
		return ("%.2f" % (float(amount)/10000.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".")+"万金币"
	return "%d金币" % amount

func _available_cells() -> int:
	var bag: Vector2i=state.backpack_grid_size()
	var rig: Vector2i=state.rig_grid_size()
	var secure := state.secure_grid_size()
	return bag.x*bag.y+rig.x*rig.y+secure.x*secure.y

func _ammo_selector(parent: Node,gun: Dictionary,data: Dictionary) -> void:
	var tier:=clampi(int(gun.get("ammo_rarity",0)),0,GameCatalog.RAINBOW_AMMO_TIER)
	if GameCatalog.ForgeGear.uses_internal_magazine(data):
		parent.add_child(_paragraph("内置弹药不限量（3.3×） · %s为可选强化弹（4.5×）"%state.catalog[data.ammo_type].name,12,MUTED))
		return
	parent.add_child(_paragraph("%s　·　%s × %d　·　自动优先最高品质"%[str(state.catalog[str(data.ammo_type)].name),RARITY_NAMES[tier],int(gun.get("ammo",0))],12,MUTED))

func _bag_value() -> int:
	var result: int=0
	for item in state.inventory:
		if item.uid not in state.equipped.values():result+=GameCatalog.item_value(item)
	return result

func _main_menu_overlay(parent:Control)->void:
	MenuUI.render(parent,self)

func open_menu_page(page:String)->void:
	menu_page=page if page in ["home","modes","profiles"] else "home"
	if panel_name!="intro":close_panels();panel_name="intro"
	_rebuild_panel()

func reset_menu()->void:
	open_menu_page("home")

func menu_back()->bool:
	if panel_name!="intro":return false
	if menu_page=="profiles":open_menu_page("modes");return true
	if menu_page=="modes":open_menu_page("home");return true
	return true

func _profile_cards(parent:Node)->void:
	var book := _panel(parent)
	book.name = "JourneyCards"
	book.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	book.custom_minimum_size.x = clampf(_workspace_content_size().x * .40, 400, 574)
	book.add_theme_stylebox_override("panel", HarborUI.panel_style(MenuUI.FORM, Color("b8a580"), 20))
	var leaves := _vbox(book, 5)
	var book_title := _hbox(leaves, 12)
	book_title.add_child(HarborUI.heading(_label("旅程航册", 23, MenuUI.TYPE)))
	book_title.add_spacer(false)
	var folio := _label("", 14, MenuUI.TYPE)
	book_title.add_child(folio)
	var slots := _vbox(leaves, 4)
	var pages := _vbox(leaves, 0)
	var sections := {}
	var entries := {}
	var turn := func(slot_id: int):
		folio.text = "港 · %02d" % slot_id
		menu_profile_slot = slot_id
		for key: int in sections:
			sections[key].visible = key == slot_id
			entries[key].button_pressed = key == slot_id
	for profile in game.profile_slots():
		var slot := int(profile.slot)
		var exists := bool(profile.exists)
		var valid := bool(profile.get("valid", exists))
		var title := str(profile.get("name", "")) if exists else ""
		if title.is_empty():
			title = "无名旅程" if valid else "待修复的航册" if exists else "空白航册"
		var tab := _button("%02d　%s" % [slot, title], turn.bind(slot))
		tab.name = "JourneySlot_%d" % slot
		tab.toggle_mode = true
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.custom_minimum_size.y = 36
		tab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var paper_tab := HarborUI.panel_style(Color("e0d4bb"), Color("af9d7d"), 6)
		for role in ["normal","hover","pressed"]:
			var style: StyleBoxFlat = paper_tab.duplicate()
			style.bg_color = Color("fff8e9") if role == "pressed" else Color("eee2c9") if role == "hover" else paper_tab.bg_color
			style.border_width_left = 4 if role == "pressed" else 1
			tab.add_theme_stylebox_override(role, style)
		for role in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
			tab.add_theme_color_override(role, MenuUI.TYPE)
		slots.add_child(tab)
		entries[slot] = tab
		var card := _panel(pages)
		sections[slot] = card
		card.name = "ProfileCard_%d" % slot
		card.custom_minimum_size.y = 0
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", HarborUI.panel_style(Color.TRANSPARENT, Color.TRANSPARENT, 3))
		var content := _vbox(card, 8)
		var heading := _hbox(content, 9)
		heading.add_child(HarborUI.heading(_label("%02d" % slot, 18, MenuUI.TYPE)))
		if valid:
			var role: Dictionary = game.operators.info(str(profile.get("operator_id","medic")))
			heading.add_child(_label("LV.%02d  %s" % [int(profile.level),role.get("name","")], 15, MenuUI.TYPE))
		else:
			heading.add_child(_label("空闲存档" if not exists else "存档暂时无法读取", 15, MenuUI.TYPE))
		var name := LineEdit.new()
		name.name = "ProfileName_%d" % slot
		name.text = str(profile.get("name", "")) if exists else ""
		name.placeholder_text = "旅程名称（可选）"
		name.max_length = 24
		name.custom_minimum_size.y = 42
		content.add_child(name)
		if valid:
			content.add_child(_label(_money(int(profile.coins)), 16, MenuUI.TYPE))
			var modified := int(profile.modified)
			if modified>0:
				var local_time := modified+int(Time.get_time_zone_from_system().get("bias",0))*60
				var stamp := Time.get_datetime_string_from_unix_time(local_time, true).left(16)
				var last_played := _label("最近游玩  "+stamp, 13, MenuUI.TYPE)
				last_played.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				last_played.tooltip_text = stamp
				content.add_child(last_played)
		elif not str(profile.get("migration_error", "")).is_empty():
			content.add_child(_paragraph(str(profile.migration_error), 13, MenuUI.TYPE))
		var breathing := _spacer(content,6)
		breathing.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if exists:
			var resume := _button("继续旅程 →",func():_start_profile(slot,true),true)
			resume.name="ProfileContinue_%d"%slot
			resume.disabled=not valid or game.test_sandbox_active()
			content.add_child(resume)
			var actions := _hbox(content, 6)
			var rename:=_button("保存名称",func():notify(game.rename_profile(slot,name.text));_dirty=true);rename.name="ProfileRename_%d"%slot;rename.disabled=not valid or game.test_sandbox_active();actions.add_child(rename)
			var replace:=_button("替换此旅程…",func():_request_new_profile(slot,name.text));replace.name="ProfileNew_%d"%slot;replace.disabled=game.test_sandbox_active();replace.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(replace)
		else:
			var fresh:=_button("开始新旅程 →",func():_request_new_profile(slot,name.text),true);fresh.name="ProfileNew_%d"%slot;fresh.disabled=game.test_sandbox_active();fresh.custom_minimum_size.y=43;content.add_child(fresh)
	if entries.is_empty(): return
	var initial: int = menu_profile_slot if sections.has(menu_profile_slot) else game.active_profile_slot
	if not sections.has(initial): initial = int(sections.keys()[0])
	turn.call(initial)
	entries[initial].call_deferred("grab_focus")

func _start_profile(slot:int,continue_save:bool,display_name:String="") -> void:
	var result:String=game.start_profile(slot,continue_save,display_name)
	if not result.is_empty():
		notify(result)
	elif not continue_save:
		toggle_panel("training_offer")

func answer_training_offer(join_training:bool) -> void:
	if panel_name!="training_offer":return
	game.open_base_panel("home")
	if join_training:
		game.start_tutorial()

func _request_new_profile(slot:int,display_name:String="") -> void:
	if game.test_sandbox_active():return
	pending_profile_slot=slot;pending_profile_name=display_name
	var exists:bool=false
	for profile in game.profile_slots():
		if int(profile.slot)==slot:exists=bool(profile.exists);break
	if not exists:_start_profile(slot,false,display_name);return
	_show_new_journey_confirmation()

func _request_new_extraction() -> void:
	_request_new_profile(game.active_profile_slot)

func _show_new_journey_confirmation() -> void:
	if is_instance_valid(new_journey_confirmation):return
	var guard:=NewJourneyGuard.new();guard.name="NewJourneyConfirmation";guard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);guard.mouse_filter=Control.MOUSE_FILTER_STOP;guard.z_index=30;modal.add_child(guard);new_journey_confirmation=guard
	guard.canceled.connect(_dismiss_new_extraction)
	var shade:=ColorRect.new();shade.color=Color(0.015,0.025,0.04,0.78);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;guard.add_child(shade)
	var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);center.mouse_filter=Control.MOUSE_FILTER_IGNORE;guard.add_child(center)
	var card:=_panel(center);card.name="NewJourneyConfirmationCard";card.custom_minimum_size.x=680;card.add_theme_stylebox_override("panel",_style(INK,ORANGE,26))
	var content:=_vbox(card,18);content.add_child(_label("新旅程 / 搜打撤",13,ORANGE));content.add_child(_label("替换第 %d 份搜打撤旅程？"%pending_profile_slot,28,PAPER))
	content.add_child(_paragraph("确认后将重置此旅程的金币、装备、仓库、成长、藏品与皮肤收藏、卡池保底及战绩。",19,PAPER))
	content.add_child(_paragraph("只替换选中的第 %d 份存档，其它旅程、故事和地牢存档保留。取消可继续原来的旅程。"%pending_profile_slot,16,MUTED))
	var actions:=_hbox(content,12)
	var cancel:=_button("取消 · 保留当前旅程",_dismiss_new_extraction,true);cancel.name="CancelNewExtraction";cancel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;cancel.custom_minimum_size.y=48;actions.add_child(cancel)
	var confirm:=_button("确认重置并开始",func():
		if game.test_sandbox_active():_dismiss_new_extraction();return
		_dismiss_new_extraction(false);_start_profile(pending_profile_slot,false,pending_profile_name)
	);confirm.name="ConfirmNewExtraction";confirm.custom_minimum_size.y=48;actions.add_child(confirm)
	for button in [cancel,confirm]:
		var other:Button=confirm if button==cancel else cancel
		button.focus_next=button.get_path_to(other);button.focus_previous=button.get_path_to(other)
		for direction in ["left","right","top","bottom"]:button.set("focus_neighbor_"+direction,button.get_path_to(other))
	cancel.call_deferred("grab_focus")

func _dismiss_new_extraction(restore_focus:bool=true) -> void:
	if is_instance_valid(new_journey_confirmation):new_journey_confirmation.queue_free()
	new_journey_confirmation=null
	if restore_focus and is_instance_valid(modal):
		var button:=modal.find_child("ProfileNew_%d"%pending_profile_slot,true,false)
		if is_instance_valid(button):button.call_deferred("grab_focus")

class NewJourneyGuard:
	extends Control
	signal canceled
	func _input(event:InputEvent) -> void:
		if not event is InputEventKey:return
		var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if key==KEY_ESCAPE and event.pressed and not event.echo:canceled.emit();get_viewport().set_input_as_handled()
		elif key not in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_TAB,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SHIFT]:get_viewport().set_input_as_handled()

class MenuBackdrop:
	extends Control
	func _draw() -> void:
		for i in range(36):
			var alpha:float=0.76*clampf(1.0-float(i)/35.0,0,1)
			draw_rect(Rect2(i*size.x/58,0,size.x/58+1,size.y),Color(0.02,0.035,0.06,alpha))
		draw_rect(Rect2(0,0,size.x,65),Color(0.02,0.035,0.06,0.45))
		draw_rect(Rect2(0,size.y-85,size.x,85),Color(0.02,0.035,0.06,0.62))

func _training_panel(first_visit:bool=false) -> void:
	var scene_root:=Control.new()
	scene_root.clip_contents=true
	scene_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	scene_root.size_flags_vertical=Control.SIZE_EXPAND_FILL
	modal_body.add_child(scene_root)
	HarborUI.scene(scene_root,true,.47,"res://assets/ui/deployment/harbor.webp")
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset:=int(clampf(_workspace_content_size().x*.045,18,60))
	for side in ["margin_left","margin_right"]:margin.add_theme_constant_override(side,inset)
	scene_root.add_child(margin)
	var row:=_hbox(margin,24)
	var plate:=_panel(row)
	plate.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("152a30f0"),HarborUI.BRASS,12))
	plate.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	plate.custom_minimum_size.x=clampf(_workspace_content_size().x*.23,160,280)
	var art:=_vbox(plate,6)
	art.add_child(_label("训练码头",18,HarborUI.PAPER))
	var plan:=preload("res://scripts/training_yard.gd").Plan.new()
	plan.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plan.custom_minimum_size.y=clampf(plate.custom_minimum_size.x*.72,100,200)
	art.add_child(plan)
	art.add_child(_label("物资区　／　靶道　／　接应点",12,HarborUI.MUTED))
	var brief:=_panel(row)
	brief.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	brief.custom_minimum_size.x=clampf(_workspace_content_size().x*.34,260,440)
	brief.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("12292deb"),HarborUI.BRASS,17,true))
	var lessons:=_vbox(brief,9)
	lessons.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lessons.alignment=BoxContainer.ALIGNMENT_CENTER
	lessons.add_child(HarborUI.heading(_label("第一次行动" if first_visit else "新手训练",32,HarborUI.PAPER)))
	lessons.add_child(_paragraph("在独立码头练习，训练装备和金币由教官提供。退出后返回原存档。",15,HarborUI.MUTED))
	for entry in [["整备与射击","买枪、装备、装弹和命中标靶"],["搜集与撤离","切换附近的包，拖拽物品，呼叫接应"],["工坊与成长","安装配件和芯片、强化枪械、提升角色"]]:
		var line:=_vbox(lessons,2)
		line.add_child(_label(entry[0],17,HarborUI.AMBER))
		line.add_child(_paragraph(entry[1],14,HarborUI.MUTED))
	var actions := _hbox(lessons,10)
	var start_action:Callable=answer_training_offer.bind(true) if first_visit else game.start_tutorial
	var start:=_button("参加训练  →",start_action,true)
	start.name="StartTraining";start.custom_minimum_size.y=46
	start.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(start)
	if first_visit:
		var skip := _button("跳过，进入大厅",answer_training_offer.bind(false))
		skip.name="SkipTrainingOffer"
		skip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		actions.add_child(skip)

func _coin_editor_panel() -> void:
	if not game.test_access_granted():
		modal_body.add_child(_label("测试功能验证",27,PAPER))
		modal_body.add_child(_paragraph("输入访问密码。验证通过后才能开启独立的临时测试场，正式进度不会被修改。",18,MUTED))
		var password:=LineEdit.new();password.name="TestPassword";password.secret=true;password.placeholder_text="访问密码";password.custom_minimum_size=Vector2(400,52);password.max_length=24;modal_body.add_child(password)
		var submit:=_button("验证访问",func():_test_authenticate(password.text),true);submit.name="AuthenticateTest";modal_body.add_child(submit);password.text_submitted.connect(_test_authenticate)
		return
	if not game.test_sandbox_active():
		modal_body.add_child(_label("验证成功",27,MINT))
		modal_body.add_child(_paragraph("临时测试场使用独立人物、装备与金币。测试中的购买、强化、死亡和撤离均不保存，退出后恢复正式进度。",20,PAPER))
		var begin:=_button("开启满级临时测试",func():notify(game.open_test_sandbox()),true);begin.name="OpenTestSandbox";begin.custom_minimum_size.y=54;modal_body.add_child(begin)
		return
	modal_body.add_child(_label("临时测试 · 不保存",28,ORANGE))
	modal_body.add_child(_paragraph("以下金币只属于临时测试角色，不影响正式账户。",18,MUTED))
	modal_body.add_child(_label("测试账户  "+_money(game.coin_editor_balance()),22,PAPER))
	var amount:=SpinBox.new();amount.name="CoinAmount";amount.min_value=0;amount.max_value=2000000000;amount.step=1;amount.value=game.coin_editor_balance();amount.custom_minimum_size=Vector2(400,52);amount.update_on_text_changed=true;modal_body.add_child(amount)
	modal_body.add_child(_button("更新测试金币",func():notify(game.apply_coin_edit(int(amount.value)));_dirty=true,true))
	modal_body.add_child(_button("退出测试并恢复正式进度",func():game.exit_test_sandbox()))

func _redeem_skin(code:String,feedback: Label) -> void:
	var result:Dictionary=game.redeem_code(code)
	var message := str(result.get("message",""))
	feedback.text=message
	feedback.visible=not message.is_empty()
	feedback.add_theme_color_override("font_color",MINT if result.get("ok",false) else ORANGE)
	notify(message)

func _test_authenticate(password:String) -> void:
	if game.authenticate_test_access(password):_dirty=true
	else:notify("密码不正确。")

func _close_settings() -> void:
	var destination:String=settings_return_panel
	close_panels()
	if destination!="":toggle_panel(destination)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		last_mouse_event_position = event.position
	if panel_name != "settings" or _binding_capture.is_empty() or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var key := KeyBindings.event_key(event)
	if key == KEY_ESCAPE:
		_end_binding_capture()
		return
	if not KeyBindings.assignable(key) or event.ctrl_pressed or event.meta_pressed or event.alt_pressed or (event.shift_pressed and key != KEY_SHIFT):
		_key_binding_status("请按一个可用的键。Esc 可取消本次改键。", true)
		return
	var owner := KeyBindings.owner_of(settings_draft.bindings, _binding_capture, key)
	if not owner.is_empty():
		_key_binding_status("「%s」已用于%s，请选另一个键。"%[KeyBindings.key_label(key), KeyBindings.ACTIONS[owner][0]], true)
		return
	settings_draft.bindings[_binding_capture] = [key]
	_end_binding_capture()
	_key_binding_status("已修改。点击「应用设置」保存。")

func _key_binding_status(message: String, warning: bool = false) -> void:
	if is_instance_valid(_binding_feedback):
		_binding_feedback.text = message
		_binding_feedback.add_theme_color_override("font_color", ORANGE if warning else MUTED)

func _end_binding_capture() -> void:
	if _binding_capture.is_empty():
		return
	var button: Button = _binding_buttons.get(_binding_capture)
	if is_instance_valid(button):
		button.text = KeyBindings.label(settings_draft.bindings, _binding_capture)
	_binding_capture = ""
	_key_binding_status("点击一个按键开始修改。")

func _begin_binding_capture(action: String) -> void:
	_end_binding_capture()
	_binding_capture = action
	var button: Button = _binding_buttons[action]
	button.text = "等待按键…"
	_key_binding_status("正在设置「%s」。按下新键，或按 Esc 取消。"%KeyBindings.ACTIONS[action][0])

func _settings_keys(body: VBoxContainer) -> void:
	_binding_buttons.clear()
	var content := _scroll(body, 250)
	var grid := GridContainer.new()
	grid.columns = 2 if _workspace_content_size().x >= 850 else 1
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	content.add_child(grid)
	for group: String in KeyBindings.GROUPS:
		var card := _panel(grid)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rows := _vbox(card, 6)
		rows.add_child(HarborUI.heading(_label(group, 19, HarborUI.PAPER)))
		for action: String in KeyBindings.GROUPS[group]:
			var row := _hbox(rows, 10)
			var title := _label(KeyBindings.ACTIONS[action][0], 14, PAPER)
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(title)
			var button := _button("等待按键…" if _binding_capture == action else KeyBindings.label(settings_draft.bindings,action), _begin_binding_capture.bind(action))
			button.name = "Bind_"+action
			button.custom_minimum_size = Vector2(106, 32)
			row.add_child(button)
			_binding_buttons[action] = button
	_binding_feedback = _label("", 14, MUTED)
	_binding_feedback.name = "BindingFeedback"
	body.add_child(_binding_feedback)
	_key_binding_status("点击一个按键开始修改。左键攻击、右键瞄准、Esc 返回。")
	var row := _hbox(body)
	var apply := _button("应用设置", _apply_settings_draft, true)
	apply.name = "ApplyUserSettings"
	row.add_child(apply)
	var reset := _button("恢复默认按键", func():
		_end_binding_capture()
		settings_draft.bindings = KeyBindings.defaults()
		_rebuild_panel()
		_key_binding_status("已恢复默认按键。点击「应用设置」保存。")
	)
	reset.name = "ResetKeyBindings"
	row.add_child(reset)

func _apply_settings_draft() -> void:
	_end_binding_capture()
	game.apply_user_settings(settings_draft.duplicate(true))
	settings_draft = game.settings_snapshot().duplicate(true)

func _settings_panel() -> void:
	if settings_draft.is_empty():settings_draft=game.settings_snapshot().duplicate(true)
	if not settings_draft.has("bindings"):settings_draft.bindings=KeyBindings.defaults()
	var tab_rows := [["显示与声音","presentation"],["按键","bindings"]]
	if settings_page not in ["presentation","bindings"]:settings_page="presentation"
	var stage:=Control.new()
	stage.name="HarborRadioConsole"
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.clip_contents=true
	modal_body.add_child(stage)
	HarborUI.scene(stage,false,.57,HarborUI.DESK_ART)
	var inset:=MarginContainer.new()
	stage.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wide:=_workspace_content_size().x>=1080
	for edge in ["left","right","top","bottom"]:
		inset.add_theme_constant_override("margin_"+edge,15 if wide else 6)
	var arrangement:=_vbox(inset,8)
	var tabs:=_hbox(arrangement,8)
	var heading:=HarborUI.heading(_label("港务控制台",24,HarborUI.PAPER))
	heading.add_theme_constant_override("outline_size",3)
	heading.add_theme_color_override("font_outline_color",HarborUI.INK)
	tabs.add_child(heading)
	tabs.add_spacer(false)
	var desk:=_hbox(arrangement,0)
	desk.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if wide and settings_page!="bindings":
		var window:=Control.new()
		window.custom_minimum_size.x=clampf(_workspace_content_size().x*.22,140,360)
		window.mouse_filter=Control.MOUSE_FILTER_IGNORE
		desk.add_child(window)
	var console:=_panel(desk)
	console.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	console.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("152c30ef"),Color("788778"),12))
	var body:=_scroll(console,0)
	for tab in tab_rows:
		var key: String = tab[1]
		var button := _button(tab[0], func():_end_binding_capture();settings_page=key;_rebuild_panel(), settings_page==key)
		button.name = "SettingsTab_"+key
		tabs.add_child(button)
		HarborUI.style_button(button,settings_page==key)
		HarborUI.animate_choice(button,"visual",1.035)
	if settings_page=="bindings":
		_settings_keys(body)
		return
	var layout: BoxContainer
	if _workspace_content_size().x >= 1250:
		layout = _hbox(body, 12)
	else:
		layout = _vbox(body, 10)
	var display_card := _panel(layout)
	display_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display_card.size_flags_stretch_ratio = 1.55
	var audio_card := _panel(layout)
	audio_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var display := _vbox(display_card, 9)
	display.add_child(HarborUI.heading(_label("画面", 22, HarborUI.PAPER)))
	var audio_rows := _vbox(audio_card, 9)
	audio_rows.add_child(HarborUI.heading(_label("声音", 22, HarborUI.PAPER)))
	for row_data in [["brightness","画面亮度",0.65,1.4,0.05],["ui_scale","界面大小",0.85,1.1,0.05],["master_volume","主音量",0.0,1.0,0.05],["music_volume","背景音乐",0.0,1.0,0.05],["sfx_volume","音效音量",0.0,1.0,0.05]]:
		var key:String=row_data[0]
		var row:=_hbox(audio_rows if key.ends_with("_volume") else display,16)
		var label:=_label(row_data[1],15,PAPER);label.custom_minimum_size.x=104;row.add_child(label)
		var slider:=HSlider.new();slider.name="Setting_"+key;slider.min_value=row_data[2];slider.max_value=row_data[3];slider.step=row_data[4];slider.value=float(settings_draft.get(key,1.0));slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(slider)
		var value:=_label("%d%%"%roundi(slider.value*100),16,ORANGE);value.custom_minimum_size.x=72;row.add_child(value)
		slider.value_changed.connect(func(number:float):settings_draft[key]=number;value.text="%d%%"%roundi(number*100))
	var line := _hbox(display, 8)
	line.add_child(_label("屏幕", 15, PAPER))
	var aspect:=OptionButton.new();aspect.name="Setting_aspect";aspect.custom_minimum_size=Vector2(110,40);line.add_child(aspect)
	var display_rules=preload("res://scripts/user_settings.gd")
	var current_size:Vector2i=Vector2i(settings_draft.get("window_size",Vector2i(1280,800)))
	for name in display_rules.RESOLUTIONS:
		aspect.add_item(str(name));if name==display_rules.aspect_for(current_size):aspect.select(aspect.item_count-1)
	var resolutions:=OptionButton.new();resolutions.name="Setting_resolution";resolutions.custom_minimum_size=Vector2(158,38);line.add_child(resolutions)
	var fill_resolutions:Callable=func(ratio:String,keep:Vector2i):
		resolutions.clear()
		var sizes:Array=display_rules.RESOLUTIONS[ratio].duplicate()
		if keep!=Vector2i.ZERO and not keep in sizes:sizes.append(keep)
		for index in range(sizes.size()):
			var dimensions:Vector2i=sizes[index]
			resolutions.add_item("%d × %d%s"%[dimensions.x,dimensions.y," · 4K" if dimensions==Vector2i(3840,2160) else ""]);resolutions.set_item_metadata(index,dimensions)
			if dimensions==keep:resolutions.select(index)
	fill_resolutions.call(aspect.get_item_text(aspect.selected),current_size)
	aspect.item_selected.connect(func(index:int):
		fill_resolutions.call(aspect.get_item_text(index),Vector2i.ZERO)
		settings_draft.window_size=resolutions.get_item_metadata(resolutions.selected))
	resolutions.item_selected.connect(func(index:int):settings_draft.window_size=resolutions.get_item_metadata(index))
	var full:=CheckBox.new();full.name="Setting_fullscreen";full.text="全屏显示";full.button_pressed=bool(settings_draft.get("fullscreen",false));full.toggled.connect(func(enabled:bool):settings_draft.fullscreen=enabled);display.add_child(full)
	if settings_return_panel!="intro" and game._skin_base_allowed() and not game.test_sandbox_active():_formal_reward_entry(body)
	var actions:=_hbox(body,12)
	var training:=_button("新手教程",func():game.open_training_menu())
	training.name="TrainingInSettings"
	training.disabled=not game.uses_shelter_menu() or game.test_sandbox_active()
	if training.disabled:training.tooltip_text="请回到正式旅程的大厅后进入训练。"
	actions.add_child(training)
	var apply:=_button("应用设置",_apply_settings_draft,true);apply.name="ApplyUserSettings";actions.add_child(apply)
	actions.add_child(_button("恢复默认",func():game.reset_user_settings();settings_draft=game.settings_snapshot().duplicate(true);_dirty=true))

func _formal_reward_entry(parent: VBoxContainer) -> void:
	var frame := _panel(parent)
	var body := _vbox(frame,5)
	body.add_child(_label("兑换中心 · "+str(game.profile_name),16,MINT))
	var line := _hbox(body,10)
	var code := LineEdit.new()
	code.name="SkinRedeemCode"
	code.placeholder_text="粘贴奖励兑换码"
	code.max_length=1024
	code.custom_minimum_size.y=36
	code.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(code)
	var feedback := _paragraph("",14,MINT)
	feedback.name="FormalRewardStatus"
	feedback.hide()
	body.add_child(feedback)
	var submit := _button("领取奖励",func():_redeem_skin(code.text,feedback),true)
	submit.name="RedeemSkinCode"
	line.add_child(submit)
	code.text_submitted.connect(func(value:String):_redeem_skin(value,feedback))

func _controls_panel() -> void:
	modal_body.add_child(_paragraph("搜打撤：在大厅整备，选择战场，搜刮实物并安全撤离。新手教程可从游戏设置进入。",16,MUTED))
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",16);grid.add_theme_constant_override("v_separation",14);modal_body.add_child(grid)
	var groups:Array=[
		["01","移动",[[" ".join([game.binding_label("move_up"),game.binding_label("move_left"),game.binding_label("move_down"),game.binding_label("move_right")]),"移动"],[game.binding_label("sprint"),"冲刺"]]],
		["02","战斗 / 技能",[["左键 / 右键","攻击 / 瞄准"],[" / ".join([game.binding_label("weapon_main"),game.binding_label("weapon_secondary"),game.binding_label("reload")]),"主副武器 / 换弹"],[game.binding_label("skill"),"搜打撤角色技能"],[game.binding_label("heal"),"快速治疗"]]],
		["03","搜刮 / 携行",[[game.binding_label("interact"),"查看物资 / 互动"],[game.binding_label("inventory"),"背包与附近物品"],[game.binding_label("rotate_item"),"旋转物品"],[game.binding_label("pickup"),"拾取鼠标指向的物品"],["双击","使用或装备物品"]]],
		["04","规划 / 记录",[[game.binding_label("workshop"),"强化工坊"],[game.binding_label("growth")+" / "+game.binding_label("map"),"成长 / 日志地图"],["Esc","暂停与手动存档"],[game.binding_label("quick_save")+" / "+game.binding_label("quick_load"),"快速保存 / 读取"]]]
	]
	for group in groups:
		var card:=_panel(grid);card.custom_minimum_size.x=468;card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;var col:=_vbox(card,8);_section(col,group[0],group[1])
		for entry in group[2]:
			var row:=_hbox(col,12);var key:=_label(entry[0],13,ORANGE);key.custom_minimum_size.x=120;row.add_child(key);row.add_child(_label(entry[1],14,PAPER))
	modal_body.add_child(_paragraph("弹挂可放入任意尺寸合适的物品，自动整理时优先收纳弹药和医疗品。",13,MUTED))

func _armor_summary(entry: Dictionary) -> String:
	var notes:=PackedStringArray(["当前护甲 %.1f 点"%GameCatalog.armor_points(entry)])
	var bonus: Dictionary=GameCatalog.enhancement_stats(entry)
	if float(bonus.get("shield_add",0))>0.0:notes.append("护盾 +%.0f"%float(bonus.shield_add))
	if float(bonus.get("shield_regen_add",0))>0.0:notes.append("护盾恢复 +%.1f/秒"%float(bonus.shield_regen_add))
	var data:Dictionary=GameCatalog.items().get(entry.get("id",""),{})
	if data.has("forge_region"):notes.append(data.desc)
	var workshop=preload("res://scripts/raid_workshop_gear.gd")
	var fitting:String=workshop.active(entry)
	if not fitting.is_empty():notes.append(str(workshop.DEFS[fitting].description))
	return "\n".join(notes)

func item_description(entry:Dictionary,data:Dictionary)->String:
	if data.get("slot","") in ["helmet","vest","legs"]:return _armor_summary(entry)
	return str(data.get("desc",""))

func elemental_affix_summary(item: Dictionary) -> String:
	var elements := {}
	for roll: Dictionary in item.get("affixes",[]):
		var element: String = GameCatalog.Elemental.RESONANCE_AFFIXES.get(roll.get("id",""),"")
		if not element.is_empty():elements[element]=true
	var awakened: String = item.get("element","")
	if GameCatalog.Elemental.ELEMENTS.has(awakened):elements[awakened]=true
	if elements.is_empty():return ""
	var counts := state.elemental_affix_counts()
	var lines := PackedStringArray()
	for element: String in elements:
		var count: int = counts[element]
		var title: String = GameCatalog.Elemental.ELEMENTS[element].name
		lines.append("%s共鸣 · 当前穿戴 %d 层 · %s伤害 +%d%%"%[title,count,title,roundi(GameCatalog.Elemental.resonance_bonus(count)*100)])
	var three := roundi(GameCatalog.Elemental.resonance_bonus(3)*100)
	var five := roundi(GameCatalog.Elemental.resonance_bonus(5)*100)
	lines.append("同系词条按穿戴合计：3 层 +%d%%，5 层再 +%d%%。"%[three,five-three])
	return "\n".join(lines)

func gear_bonus_summary(item: Dictionary, model: Dictionary) -> String:
	var text := forge_set_summary(model)
	var resonance := elemental_affix_summary(item)
	if resonance.is_empty():return text
	return resonance if text.is_empty() else text+"\n"+resonance

func forge_set_summary(data:Dictionary)->String:
	if not data.get("forge_part","") in ["helmet","vest","legs","gun","melee"]:return ""
	var region:String=data.forge_region
	var definition:Dictionary=GameCatalog.ForgeGear.REGIONS[region]
	var count:=int(state.forge_set_counts().get(region,0))
	var element:String=GameCatalog.ForgeGear.ELEMENT_LABEL[definition.element]
	return ("%s套装  %d/5\n三件%s · 护盾上限 +%d\n五件%s · 仅强化本系近战"
		+"\n伤害 +%d 点 · 攻速 ×%.2f · 距离 +%d 点（最高 %d）"
		+"\n视野 +%.2f 倍 · 额外附加相当于基础伤害 %.0f%% 的%s伤害")%[
		definition.name,count,"已生效" if count>=3 else "待激活",GameCatalog.ForgeGear.SET_SHIELD,
		"已生效" if count>=5 else "待激活",GameCatalog.ForgeGear.SET_MELEE_DAMAGE,float(definition.get("melee_tempo",GameCatalog.ForgeGear.SET_MELEE_TEMPO)),
		GameCatalog.ForgeGear.SET_MELEE_REACH,GameCatalog.ForgeGear.SET_MELEE_REACH_LIMIT,GameCatalog.ForgeGear.SET_MELEE_VIEW,
		GameCatalog.ForgeGear.SET_ELEMENT_RATIO*100.0,element]

func scroll_equipment_drag(point: Vector2,delta: float) -> void:
	if is_instance_valid(inventory_grid) and inventory_grid.get_parent() is ScrollContainer:
		var scroll:ScrollContainer=inventory_grid.get_parent();var viewport_rect:Rect2=scroll.get_global_rect()
		if viewport_rect.grow(12).has_point(point):
			if point.y>viewport_rect.end.y-28:scroll.scroll_vertical+=ceili(delta*360)
			elif point.y<viewport_rect.position.y+28:scroll.scroll_vertical-=ceili(delta*360)
			if point.x>viewport_rect.end.x-28:scroll.scroll_horizontal+=ceili(delta*360)
			elif point.x<viewport_rect.position.x+28:scroll.scroll_horizontal-=ceili(delta*360)
	if not is_instance_valid(equipment_scroll):return
	var rect: Rect2=equipment_scroll.get_global_rect()
	if point.x<rect.position.x or point.x>rect.end.x:return
	if point.y>=rect.end.y-35 and point.y<=rect.end.y+12:equipment_scroll.scroll_vertical+=ceili(delta*380)
	elif point.y<=rect.position.y+35 and point.y>=rect.position.y-12:equipment_scroll.scroll_vertical-=ceili(delta*380)
