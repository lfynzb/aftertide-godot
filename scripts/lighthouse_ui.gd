extends RefCounted
## Shared visual language for the lighthouse shelter and its equipment screens.

const INK := Color("102323")
const PANEL := Color("203837")
const LINE := Color("486460")
const PAPER := Color("f0e9d8")
const MUTED := Color("b2c2ba")
const AMBER := Color("f4b078")
const BRASS := Color("b48765")
const REGISTER := Color("243c39")
const REGISTER_TEXT := Color("d1c9b7")
const ART := preload("res://assets/ui/menu_keyart_20.png")
const TITLE_ART := "res://assets/ui/aftertide/beacon.jpg"
const DESK_ART := "res://assets/ui/aftertide/radio-log.jpg"

# Retain the three shared plates when a transient panel or tooltip is rebuilt.
static var _harbor_plates: Dictionary = {}
static var _shade_texture: GradientTexture2D
static var _icons: Dictionary = {}
static var _heading_font: Font
static var _button_styles: Dictionary = {}

class WindowRain extends Control:
	var elapsed := 0.0
	var refresh_time := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		elapsed += delta
		refresh_time += delta
		if refresh_time >= 0.1:
			refresh_time = 0.0
			queue_redraw()

	func _draw() -> void:
		for index in range(18):
			var x := lerpf(0.34, 0.95, fposmod(index * 0.281, 1.0)) * size.x
			var y := lerpf(0.11, 0.50, fposmod(index * 0.393 + elapsed * 0.44, 1.0)) * size.y
			draw_line(Vector2(x, y), Vector2(x - 2, y + 6 + index % 4), Color(0.69, 0.79, 0.83, 0.16), 1.0)

static func heading(label: Label) -> Label:
	if _heading_font == null:
		var font_path := "res://assets/ui/harbor_atlas/HarborSerif.otf"
		if ResourceLoader.exists(font_path):
			_heading_font = load(font_path)
		else:
			var system_font := SystemFont.new()
			system_font.font_names = PackedStringArray(["Songti SC", "SimSun", "Noto Serif CJK SC"])
			system_font.font_weight = 600
			_heading_font = system_font
		_heading_font.fallbacks = [preload("res://assets/NotoSansCJKsc-Regular.otf")]
	label.add_theme_font_override("font", _heading_font)
	return label

static func backdrop_for(room: String) -> String:
	match room:
		"warehouse","shop","loadout","secure_storage":return "res://assets/ui/aftertide/outfitter.jpg"
		"workshop","gunsmith":return "res://assets/ui/harbor_gear/workbench.webp"
		"growth","awakening":return "res://assets/ui/harbor_atlas/operatives.webp"
		"collection","history","settlement","settings":return DESK_ART
	return TITLE_ART

static func _plate(source_path: String) -> Texture2D:
	if source_path.is_empty() or not ResourceLoader.exists(source_path):
		return ART
	if not source_path.begins_with("res://assets/ui/aftertide/"):
		return load(source_path)
	if not _harbor_plates.has(source_path):
		_harbor_plates[source_path] = load(source_path)
	return _harbor_plates[source_path]

static func print_strip(bar: Control, source_path: String = DESK_ART) -> void:
	if not ResourceLoader.exists(source_path):
		return
	var source := _plate(source_path)
	bar.draw.connect(func() -> void:
		var region := Rect2(Vector2(bar.size.x * 0.52, 0.0), Vector2(bar.size.x * 0.48, bar.size.y))
		var crop_width := source.get_width() * 0.55
		var crop_height := minf(source.get_height() * 0.38, crop_width * region.size.y / maxf(1.0, region.size.x))
		var crop := Rect2(Vector2(source.get_width() - crop_width, source.get_height() * 0.38), Vector2(crop_width, crop_height))
		bar.draw_texture_rect_region(source, region, crop, Color(0.54, 0.67, 0.73, 0.40))
		bar.draw_line(Vector2(0, region.size.y - 1.0), Vector2(bar.size.x, region.size.y - 1.0), Color(0.60, 0.50, 0.40, 0.42))
	)

const NAV_SHAPES = {
	"home":"<path d='m3 11 9-8 9 8M6 10v10h12V10M10 20v-6h4v6'/>",
	"deploy":"<circle cx='12' cy='12' r='7'/><path d='M12 2v4m0 12v4M2 12h4m12 0h4'/><circle cx='12' cy='12' r='2'/>",
	"boss_challenge":"<path d='M12 2 21 6v5c0 5-3.8 8.5-9 11-5.2-2.5-9-6-9-11V6zm0 4 4 4-4 5-4-5zM12 15v3'/>",
	"loadout":"<rect x='4' y='8' width='16' height='12' rx='3'/><path d='M8 8V6h8v2M4 13h16m-9 0v3h2v-3'/>",
	"warehouse":"<path d='M4 9 6 5h12l2 4v10H4zM4 9h16m-10 4h4'/>",
	"workshop":"<path d='M14 3a5 5 0 0 0-5 7L4 16a2.5 2.5 0 0 0 4 4l6-5a5 5 0 0 0 7-5l-4 3-4-4 3-4z'/>",
	"shop":"<path d='M3 4h2l2 10h12l2-7H6'/><circle cx='9' cy='19' r='1.4'/><circle cx='18' cy='19' r='1.4'/>",
	"collection":"<path d='M12 6C9 3 5 4 3 5v14c3-1 7-1 9 1 2-2 6-2 9-1V5c-2-1-6-2-9 1zm0 0v14'/>",
	"car_collection":"<path d='m4 11 2-5h12l2 5M3 12l1-1h16l1 1v5H3zm2 5v2m14-2v2M6 14h2m8 0h2'/>",
	"growth":"<path d='M4 20h16M6 17v-3m6 3v-6m6 6V7M5 10l7-5 3 1 5-3'/>",
	"gunsmith":"<path d='M3 9h17v5h-6l-2 5H8l2-5H3zm17 1h2m-7-1V6m-3 0h6'/>",
	"skins":"<path d='m12 2 2.8 6.2 6.7.6-5 4.6 1.4 6.8-5.9-3.5-5.9 3.5 1.4-6.8-5-4.6 6.7-.6z'/>",
	"skin_pool":"<path d='m12 3 9 5v8l-9 5-9-5V8zm0 9v9m-9-13 9 4 9-4m-13-2 9 4'/>",
	"history":"<path d='M5 3h14v18H5zm4 5h6m-6 4h6m-6 4h4'/>",
	"settings":"<path d='m10 3-1 3-3 1-3 3v4l3 3 3 1 1 3h4l1-3 3-1 3-3v-4l-3-3-3-1-1-3z'/><circle cx='12' cy='12' r='3'/>",
	"coop":"<circle cx='8' cy='8' r='3'/><circle cx='17' cy='8' r='3'/><path d='M2 20v-2a6 6 0 0 1 12 0v2zm14-5a5 5 0 0 1 6 3v2h-6'/>",
	"info":"<circle cx='12' cy='12' r='9'/><path d='M12 11v6m0-10v1'/>",
	"awakening":"<path d='m12 2 7 5 2 8-9 7-9-7 2-8 7-5zm0 0 4 6-4 14-4-14 4-6zM5 7l3 1h8l3-1'/>",
}

class NavigationMenus extends Control:
	var anchor: Button
	var menu: PanelContainer
	var pinned := false
	var close_delay: Timer
	var pointer_position := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 12
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process_input(false)
		close_delay = Timer.new()
		close_delay.one_shot = true
		close_delay.wait_time = 0.18
		close_delay.timeout.connect(_close_on_leave)
		add_child(close_delay)

	func bind_group(trigger: Button, entries: PanelContainer, focus_target: Button) -> void:
		add_child(entries)
		entries.hide()
		entries.mouse_entered.connect(close_delay.stop)
		entries.mouse_exited.connect(_schedule_close)
		trigger.mouse_entered.connect(func():
			if not trigger.disabled and anchor != trigger:
				_show(trigger, entries)
		)
		trigger.mouse_exited.connect(_schedule_close)
		trigger.pressed.connect(func():
			if anchor == trigger and pinned:
				dismiss()
				trigger.grab_focus()
				return
			_show(trigger, entries)
			pinned = true
			focus_target.grab_focus()
		)

	func _show(trigger: Button, entries: PanelContainer) -> void:
		dismiss()
		anchor = trigger
		menu = entries
		# Attach to the container's layout cell, independent of the trigger's hover scale.
		var layout: Transform2D = trigger.get_parent().get_global_transform()
		var top := layout * trigger.position
		var bottom := layout * (trigger.position + trigger.size)
		pointer_position = (top + bottom) * 0.5
		var bounds := get_viewport_rect()
		var size_needed := entries.get_combined_minimum_size()
		menu.reset_size()
		var left := clampf(top.x, bounds.position.x + 8, maxf(bounds.position.x + 8, bounds.end.x - size_needed.x - 8))
		menu.global_position = Vector2(left, bottom.y + 3).round()
		menu.show()
		set_process_input(true)

	func dismiss() -> void:
		close_delay.stop()
		if is_instance_valid(menu):
			menu.hide()
		anchor = null
		menu = null
		pinned = false
		set_process_input(false)

	func _schedule_close() -> void:
		if is_instance_valid(anchor) and not pinned:
			close_delay.start()

	func _pointer_inside() -> bool:
		return anchor.get_global_rect().has_point(pointer_position) or menu.get_global_rect().has_point(pointer_position)

	func _close_on_leave() -> void:
		if is_instance_valid(anchor) and not pinned and not _pointer_inside():
			dismiss()

	func _input(event: InputEvent) -> void:
		if not is_instance_valid(anchor) or not is_visible_in_tree():
			return
		if event is InputEventMouse:
			pointer_position = event.position
		if event is InputEventMouseMotion and not pinned:
			if _pointer_inside():
				close_delay.stop()
			elif close_delay.is_stopped():
				_schedule_close()
		if event.is_action_pressed("ui_cancel"):
			var trigger := anchor
			dismiss()
			trigger.grab_focus()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and not _pointer_inside():
			dismiss()

static func icon(key: String) -> Texture2D:
	if not _icons.has(key):
		var source := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24'><g fill='none' stroke='#ffffff' stroke-width='1.65' stroke-linecap='round' stroke-linejoin='round'>%s</g></svg>" % NAV_SHAPES.get(key, NAV_SHAPES.info)
		var image := Image.new()
		if image.load_svg_from_string(source) == OK:
			_icons[key] = ImageTexture.create_from_image(image)
	return _icons.get(key)

static func panel_style(fill: Color, border: Color, padding: int = 12, accent: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.border_width_left = 2 if accent else 1
	for edge in ["left", "top", "right", "bottom"]:
		style.set("content_margin_" + edge, padding)
	return style

static func round_edges(style: StyleBoxFlat, radius: int = 5) -> StyleBoxFlat:
	style.set_corner_radius_all(radius)
	style.corner_detail = 5
	return style

static func animate_choice(control: Control, axis: String = "visual", amount: float = 1.08, portrait: Control = null) -> void:
	var minimum := control.custom_minimum_size.y
	var stretch := control.size_flags_stretch_ratio
	var depth := control.z_index
	var state := {"tween": null, "pointer": false, "keyboard": false, "active": false}
	var recenter := func():
		control.pivot_offset = control.size * 0.5
		if is_instance_valid(portrait):
			portrait.pivot_offset = portrait.size * 0.5
	control.resized.connect(recenter)
	recenter.call()
	var interpolate := func():
		var active: bool = (state.pointer or state.keyboard) and not (control is BaseButton and control.disabled)
		if state.active == active:
			return
		state.active = active
		var previous: Tween = state.tween
		if previous != null and previous.is_valid():
			previous.kill()
		var tween := control.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		state.tween = tween
		var factor := amount if active else 1.0
		match axis:
			"row":
				tween.tween_property(control, "size_flags_stretch_ratio", stretch * factor, 0.18)
			"column":
				var rest_height := maxf(minimum,control.get_minimum_size().y)
				tween.tween_property(control, "custom_minimum_size:y", rest_height * factor if active else minimum, 0.17)
			_:
				if active:
					control.z_index = depth + 1
				tween.tween_property(control, "scale", Vector2.ONE * factor, 0.16)
				if not active:
					tween.finished.connect(func(): control.z_index = depth)
		if is_instance_valid(portrait):
			tween.tween_property(portrait, "scale", Vector2.ONE * (1.055 if active else 1.0), 0.18)
	control.mouse_entered.connect(func():
		state.pointer = true
		interpolate.call()
	)
	control.mouse_exited.connect(func():
		state.pointer = false
		interpolate.call()
	)
	control.focus_entered.connect(func():
		# Default/programmatic focus and mouse focus keep the outline without scaling.
		for action in ["ui_focus_next","ui_focus_prev","ui_up","ui_down","ui_left","ui_right"]:
			if Input.is_action_pressed(action):
				state.keyboard = true
				interpolate.call()
				break
	)
	control.focus_exited.connect(func():
		state.keyboard = false
		interpolate.call()
	)

static func shell_style(padding: int = 18) -> StyleBoxFlat:
	return panel_style(Color(0.055, 0.115, 0.109, 0.955), LINE, padding)

static func button(hud, title: String, callback: Callable, primary: bool = false) -> Button:
	var control: Button = hud._button(title, callback, primary)
	style_button(control, primary)
	return control

static func style_button(control: Button, primary: bool = false, tab: bool = false, left_inset: int = 10) -> void:
	var key := Vector3i(int(primary), int(tab), left_inset)
	if not _button_styles.has(key):
		var active_fill := AMBER if primary and not tab else PANEL
		var normal := panel_style(active_fill, AMBER if primary else LINE, 4, primary)
		var hover := panel_style(Color("ffd3a4") if primary and not tab else Color("314b43"), AMBER, 4, primary)
		var pressed := panel_style(Color("c98e47") if primary and not tab else Color("37584e"), AMBER, 4, primary)
		if tab:
			normal = panel_style(Color.TRANSPARENT, AMBER, 4)
			hover = panel_style(Color(0.37, 0.49, 0.50, 0.22), PAPER, 4)
			pressed = panel_style(Color(0.65, 0.49, 0.29, 0.20), AMBER, 4)
			for style in [normal, hover, pressed]:
				style.set_border_width_all(0)
			normal.border_width_bottom = 2 if primary else 0
			hover.border_width_bottom = 1
			pressed.border_width_bottom = 2
		var disabled := panel_style(INK.darkened(0.15), LINE.darkened(0.55), 4)
		for style in [normal, hover, pressed, disabled]:
			round_edges(style, 4 if tab else 5)
			if not tab:
				style.corner_radius_top_right = 12
				style.corner_radius_bottom_left = 9
			style.content_margin_left = left_inset
			style.content_margin_right = 10
		_button_styles[key] = {
			"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled,
			"hover_pressed": pressed,
			"focus": round_edges(panel_style(Color.TRANSPARENT, AMBER.lightened(0.35), 0), 4 if tab else 5),
		}
	var styles: Dictionary = _button_styles[key]
	for role: String in styles:
		control.add_theme_stylebox_override(role, styles[role])
	var active_text := INK if primary and not tab else AMBER if primary else PAPER
	for role in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(role, active_text)
	for role in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		control.add_theme_color_override(role, active_text)
	control.add_theme_color_override("font_disabled_color", MUTED.darkened(0.28))

class FieldNote extends Button:
	var hud
	var note_title: String
	var populate: Callable
	var note: PanelContainer
	var close_delay: Timer

	func _ready() -> void:
		close_delay = Timer.new()
		close_delay.one_shot = true
		close_delay.wait_time = 0.16
		add_child(close_delay)
		close_delay.timeout.connect(_leave)
		mouse_entered.connect(_open)
		mouse_exited.connect(_schedule)
		focus_entered.connect(_open)
		focus_exited.connect(_schedule)
		pressed.connect(_open)

	func _open() -> void:
		if not is_visible_in_tree() or not is_instance_valid(hud.modal):
			return
		close_delay.stop()
		if is_instance_valid(note):
			return
		var other: Node = hud.modal.get_node_or_null("HarborInformation")
		if is_instance_valid(other):
			hud.modal.remove_child(other)
			other.queue_free()
		note = PanelContainer.new()
		note.name = "HarborInformation"
		note.z_index = 18
		var style: StyleBoxFlat = hud.HarborUI.shell_style(12)
		style.bg_color = Color("132722f5")
		style.border_color = BRASS
		note.add_theme_stylebox_override("panel", hud.HarborUI.round_edges(style,8))
		hud.modal.add_child(note)
		var area: Vector2 = hud.modal.size
		var width := minf(454, area.x - 24)
		note.size.x = width
		var body: VBoxContainer = hud._vbox(note, 6)
		body.add_child(hud.HarborUI.heading(hud._label(note_title,18,PAPER)))
		var content: VBoxContainer = hud._scroll(body,0)
		var scroll: ScrollContainer = content.get_parent()
		content.custom_minimum_size.x = maxf(80.0,width-52)
		populate.call(content)
		scroll.custom_minimum_size.y = clampf(content.get_combined_minimum_size().y+8,54,minf(340,area.y*.5))
		note.size = Vector2(width,note.get_combined_minimum_size().y)
		var bounds := get_global_rect()
		var point: Vector2 = hud.modal.get_global_transform().affine_inverse() * bounds.position
		var y: float = point.y+bounds.size.y+3
		if y+note.size.y > area.y-8:
			y = point.y-note.size.y-3
		note.position = Vector2(clampf(point.x,8,maxf(8,area.x-note.size.x-8)),clampf(y,8,maxf(8,area.y-note.size.y-8)))
		note.mouse_entered.connect(close_delay.stop)
		note.mouse_exited.connect(_schedule)

	func _schedule() -> void:
		if is_instance_valid(note):
			close_delay.start()

	func _leave() -> void:
		if is_instance_valid(note) and (get_global_rect().has_point(get_global_mouse_position()) or note.get_global_rect().has_point(get_global_mouse_position())):
			return
		_dismiss()

	func _dismiss() -> void:
		if is_instance_valid(note):
			note.hide()
			note.queue_free()
		note = null

	func _exit_tree() -> void:
		_dismiss()

static func info_button(hud, title: String, populate: Callable, caption: String = "") -> Button:
	var control := FieldNote.new()
	control.hud = hud
	control.note_title = title
	control.populate = populate
	control.text = caption
	control.accessibility_name = title
	style_button(control, false, true)
	control.name = "InfoButton"
	control.icon = icon("info")
	control.add_theme_constant_override("icon_max_width",16)
	control.custom_minimum_size.y = 30
	return control

static func scene(parent: Control, left_shade: bool = true, vertical_anchor: float = 0.5, source_path: String = "") -> TextureRect:
	var art := TextureRect.new()
	art.name = "HarborKeyArt"
	art.texture = _plate(source_path)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not is_equal_approx(vertical_anchor, 0.5):
		# Wide lobby cards keep the lighthouse lamp in the crop.
		var crop := AtlasTexture.new()
		crop.atlas = art.texture
		art.texture = crop
		art.resized.connect(_crop_scene.bind(art, crop, vertical_anchor))
		_crop_scene(art, crop, vertical_anchor)
	if left_shade:
		var shade := TextureRect.new()
		shade.texture = _scene_shade()
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return art

static func _crop_scene(art: TextureRect, crop: AtlasTexture, vertical_anchor: float) -> void:
	var source := crop.atlas.get_size()
	var height := minf(source.y, source.x * art.size.y / maxf(art.size.x, 1.0))
	if height > 0.0:
		crop.region = Rect2(0.0, (source.y - height) * vertical_anchor, source.x, height)

static func _scene_shade() -> GradientTexture2D:
	if _shade_texture == null:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array([0.0, 0.22, 0.57, 1.0])
		stops.colors = PackedColorArray([Color(0.032, 0.06, 0.09, 0.93), Color(0.032, 0.06, 0.09, 0.77), Color(0.032, 0.06, 0.09, 0.05), Color(0.032, 0.06, 0.09, 0.0)])
		_shade_texture = GradientTexture2D.new()
		_shade_texture.gradient = stops
		_shade_texture.width = 256
		_shade_texture.height = 1
		_shade_texture.fill_to = Vector2(1.0, 0.0)
	return _shade_texture
