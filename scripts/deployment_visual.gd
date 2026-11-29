extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const ART_DIRECTORY := "res://assets/ui/deployment/"
const INK := Color("101f28")

static var art_cache: Dictionary = {}
static var scene_shade: GradientTexture2D
static var equipment_shade: GradientTexture2D

static func workspace(parent: VBoxContainer, hud, zone: String, equipment: bool, night: bool = false) -> VBoxContainer:
	var stage := Control.new()
	stage.name = "DeploymentStage"
	stage.clip_contents = true
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage)

	var backdrop := art(stage, zone)
	backdrop.name = "DeploymentBackdrop"
	backdrop.set_meta("zone", zone)
	if night:
		backdrop.modulate=Color(.48,.56,.81)
		backdrop.set_meta("night",true)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := TextureRect.new()
	shade.texture = _shade(equipment)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", HarborUI.panel_style(Color.TRANSPARENT, Color(HarborUI.LINE, .84), 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 9 if equipment else 16)
	return hud._vbox(inset, 8)

static func texture_for(zone: String) -> Texture2D:
	if not art_cache.has(zone):
		var path := ART_DIRECTORY + zone + ".webp"
		art_cache[zone] = load(path) if ResourceLoader.exists(path) else HarborUI.ART
	return art_cache[zone]

static func art(parent: Control, zone: String) -> TextureRect:
	var texture := TextureRect.new()
	texture.texture = texture_for(zone)
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture.clip_contents = true
	parent.add_child(texture)
	return texture

static func _shade(equipment: bool) -> GradientTexture2D:
	if equipment and equipment_shade != null:
		return equipment_shade
	if not equipment and scene_shade != null:
		return scene_shade
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.19, 0.44, 0.60, 0.80, 1.0])
	var opacity := PackedFloat32Array([.71, .42, .11, .19, .63, .86])
	if equipment:
		opacity = PackedFloat32Array([.91, .87, .79, .76, .84, .92])
	var colors := PackedColorArray()
	for alpha: float in opacity:
		colors.append(Color(INK, alpha))
	gradient.colors = colors
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 256
	shade.height = 1
	if equipment:
		equipment_shade = shade
	else:
		scene_shade = shade
	return shade

static func choice_style(button: Button, selected: bool, top: float = 5.0, left: float = 12.0) -> void:
	var regular := HarborUI.round_edges(HarborUI.panel_style(Color(INK, .9), Color(HarborUI.LINE, .92), 6),6)
	var highlighted := HarborUI.round_edges(HarborUI.panel_style(Color("2b414b", .94), HarborUI.AMBER if selected else HarborUI.PAPER, 6),6)
	if selected:
		regular.border_color = HarborUI.AMBER
		regular.bg_color = Color("344647", .92)
	for style: StyleBoxFlat in [regular, highlighted]:
		style.content_margin_top = top
		style.content_margin_left = left
	for style_name: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(style_name, regular if style_name == "normal" else highlighted)
	button.add_theme_stylebox_override("focus", HarborUI.round_edges(HarborUI.panel_style(Color.TRANSPARENT, HarborUI.AMBER, 0),6))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, HarborUI.AMBER if selected else HarborUI.PAPER)

