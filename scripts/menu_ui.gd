extends RefCounted
## Desktop entry flow styled to match the Lighthouse Harbor shelter.

const HarborUI = preload("res://scripts/lighthouse_ui.gd")

const EVENING := "res://assets/ui/harbor_atlas/lighthouse-evening.webp"
const PUMP := "res://assets/ui/harbor_atlas/pump-walkway.webp"
const GOLD := Color("e4bd7d")
const FORM := Color("f0e7d2")
const TYPE := Color("233936")

static func render(parent: Control, hud) -> void:
	var backdrop := Control.new()
	backdrop.name = "MainMenuHarbor"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.clip_contents = true
	parent.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := HarborUI.scene(backdrop, true, 0.5, EVENING if hud.menu_page == "home" else PUMP if hud.menu_page == "modes" else HarborUI.DESK_ART)
	# Brief fade on entry uses the texture's modulation. No recurring canvas redraws.
	if hud.menu_page == "home":
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.modulate = Color(0.72, 0.79, 0.86, 1.0)
		art.create_tween().tween_property(art, "modulate", Color.WHITE, 0.35)

	var margin := MarginContainer.new()
	for edge in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 44)
	for edge in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 28)
	parent.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body: VBoxContainer = hud._vbox(margin, 16)
	body.name = "MainMenuSheet"
	if hud.game.test_sandbox_active():
		body.add_child(hud._label("临时测试 · 不保存", 13, HarborUI.AMBER))
	match hud.menu_page:
		"home": _home(body, hud)
		"modes": _modes(body, hud, art)
		_: _profiles(body, hud)

static func _home(body: VBoxContainer, hud) -> void:
	var top: Control = hud._spacer(body, 18)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.size_flags_stretch_ratio = 0.75
	var hero: VBoxContainer = hud._vbox(body, 10)
	var room: Vector2 = hud.get_viewport().get_visible_rect().size
	hero.add_child(hud._label("A F T E R T I D E", 17, GOLD))
	var wordmark: Label = HarborUI.heading(hud._label("余潮信标", int(clampf(room.x * 0.076, 60, 102)), HarborUI.PAPER))
	wordmark.add_theme_color_override("font_shadow_color", Color(0.03, 0.07, 0.10, 0.8))
	wordmark.add_theme_constant_override("shadow_offset_y", 3)
	hero.add_child(wordmark)

	hud._spacer(hero, 16)
	var start := _menu_button(hero, hud, "开始游戏", "StartGame", func(): hud.open_menu_page("modes"), true)
	_menu_button(hero, hud, "设置", "UserSettings", func(): hud.toggle_panel("settings"))
	_menu_button(hero, hud, "退出", "ExitGame", func(): hud.game.request_exit())
	var bottom: Control = hud._spacer(body, 18)
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var foot: HBoxContainer = hud._hbox(body, 10)
	foot.add_child(hud._label("↑  ↓   选择菜单      Enter   确认", 13, HarborUI.MUTED))
	foot.add_spacer(false)
	foot.add_child(hud._label(str(ProjectSettings.get_setting("application/config/version", "")), 12, HarborUI.MUTED))
	start.call_deferred("grab_focus")

static func _menu_button(parent: Node, hud, title: String, node_name: String, action: Callable, primary: bool = false) -> Button:
	var button := HarborUI.button(hud, title, action, primary)
	HarborUI.style_button(button, primary, not primary)
	button.name = node_name
	button.custom_minimum_size = Vector2(215 if primary else 140, 48 if primary else 35)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 21 if primary else 16)
	parent.add_child(button)
	HarborUI.animate_choice(button, "visual", 1.11)
	return button

static func _modes(body: VBoxContainer, hud, art: TextureRect) -> void:
	var header: HBoxContainer = hud._hbox(body, 12)
	header.add_child(hud._label("灯塔港务总台", 15, HarborUI.PAPER))
	header.add_spacer(false)
	header.add_child(HarborUI.heading(hud._label("选择模式", 34, HarborUI.PAPER)))
	body.add_spacer(false)
	var row: HBoxContainer = hud._hbox(body, 30)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var index: VBoxContainer = hud._vbox(row, 8)
	index.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	index.custom_minimum_size.x = 242
	var brief: VBoxContainer = hud._vbox(row, 8)
	brief.size_flags_vertical = Control.SIZE_SHRINK_END
	brief.custom_minimum_size.x = 310
	var name_label := HarborUI.heading(hud._label("", 46, HarborUI.PAPER))
	brief.add_child(name_label)
	var note: Label = hud._paragraph("", 16, HarborUI.PAPER)
	brief.add_child(note)
	var selected := {"id":"extraction"}
	var launch := func():
		if selected.id == "rogue": hud.game.open_salvage_survival()
		else: hud.open_menu_page("profiles")
	var confirm := _menu_button(brief, hud, "选择旅程  →", "ModeConfirm", launch, true)
	var modes := [
		["extraction", "搜打撤", "前往战区，搜集物资，再从接应点带回灯塔。", PUMP, "选择旅程  →"],
		["rogue", "潮线坚守", "踏云迎战二十层感染者，选择宠物与三套技能。", "res://assets/ui/aftertide/tidewatch/haven.webp", "选择宠物  →"],
		["dungeon", "地牢探索", "", "res://assets/ui/deployment/hell.webp", ""],
	]
	var buttons := {}
	for mode: Array in modes:
		var id := str(mode[0])
		var select := func():
			selected.id = id
			name_label.text = mode[1]
			note.text = mode[2]
			confirm.text = mode[4]
			art.texture = HarborUI._plate(mode[3])
			for key: String in buttons:
				_set_index_style(buttons[key], key == id)
		var button := HarborUI.button(hud, str(mode[1]), func(): select.call(); launch.call())
		button.name = "Mode_" + id
		button.custom_minimum_size.y = 52
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		index.add_child(button)
		buttons[id] = button
		button.disabled = id == "dungeon"
		if button.disabled:
			button.text += "　·　未开放"
		else:
			button.focus_entered.connect(select)
			button.mouse_entered.connect(select)
		if id == "extraction":
			select.call()
			button.call_deferred("grab_focus")
	body.add_spacer(false)
	_menu_button(body, hud, "← 返回主界面", "MenuBack", func(): hud.menu_back())

static func _set_index_style(button: Button, selected: bool) -> void:
	var style := HarborUI.panel_style(Color("183338e8") if selected else Color("14242990"), GOLD if selected else Color("41615d77"), 10)
	style.set_border_width_all(0)
	style.border_width_left = 3 if selected else 1
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_color_override("font_color", GOLD if selected else FORM)

static func style_choice_card(card: PanelContainer, selected: bool) -> void:
	var plate := HarborUI.panel_style(Color(0.068, 0.123, 0.147, 0.91), HarborUI.AMBER if selected else HarborUI.LINE, 20)
	plate.border_width_top = 3 if selected else 1
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(plate,7))

static func _profiles(body: VBoxContainer, hud) -> void:
	var header: HBoxContainer = hud._hbox(body, 10)
	header.add_child(hud._label("信标港务处　／　旅程登记", 14, HarborUI.PAPER))
	header.add_spacer(false)
	header.add_child(HarborUI.heading(hud._label("选择旅程", 36, HarborUI.PAPER)))
	body.add_spacer(false)
	hud._profile_cards(body)
	body.add_spacer(false)
	_menu_button(body, hud, "← 返回模式选择", "MenuBack", func(): hud.menu_back())
