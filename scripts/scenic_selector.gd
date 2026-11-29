extends Button
## An illustrated route tab. Its hit area stays still while the picture moves.
const UI := preload("res://scripts/lighthouse_ui.gd")
static var restore_keyboard_focus := false
var picture: Texture2D
var ordinal: int
var detail: String
var selected: bool
var lift := 0.0
var motion: Tween

func configure(title: String, image: Texture2D, index: int, description: String, active: bool, callback: Callable) -> void:
	text = title
	accessibility_name = title + "，" + description
	picture = image
	ordinal = index
	detail = description
	selected = active
	flat = true
	clip_text = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for role in ["normal","hover","pressed","focus","hover_pressed"]:
		add_theme_stylebox_override(role, StyleBoxEmpty.new())
	for role in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		add_theme_color_override(role, Color.TRANSPARENT)
	pressed.connect(callback)
	for signal_value: Signal in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		signal_value.connect(_highlight, CONNECT_DEFERRED)

func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_released("ui_accept"):
		restore_keyboard_focus = true
	elif event is InputEventMouseButton:
		restore_keyboard_focus = false

func reveal_selection(scroll: ScrollContainer) -> void:
	# Parent containers determine the list height and scrollbar range on the next layout pass.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_visible_in_tree():
		scroll.ensure_control_visible(self)
		if restore_keyboard_focus:
			restore_keyboard_focus = false
			grab_focus()

func _highlight() -> void:
	if motion: motion.kill()
	var target := 1.0 if is_hovered() or has_focus() else 0.0
	motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_method(func(v: float): lift = v; queue_redraw(), lift, target, .18)

func _draw() -> void:
	if not picture or size.x < 48.0 or size.y < 24.0: return
	var w := size.x - 10.0 + lift * 7.0 + (2.0 if selected else 0.0)
	var h := size.y - 2.0
	var outline := PackedVector2Array([Vector2(2,1),Vector2(w,1),Vector2(w,h-12),Vector2(w-12,h),Vector2(2,h)])
	var pixels := picture.get_size()
	var scale_factor := maxf(w/pixels.x,h/pixels.y) * (1.0 + .045*lift)
	var uv := PackedVector2Array()
	for p in outline:
		uv.append(Vector2(.5,.48) + (p - Vector2(w,h)*.5) / scale_factor / pixels)
	draw_polygon(outline, PackedColorArray([Color.WHITE]), uv, picture)
	var bottom := Color("091619",.96)
	var top := Color("142628",.12)
	draw_polygon(outline,PackedColorArray([top,top,bottom,bottom,bottom]))
	var edge := UI.AMBER if selected else UI.LINE.lerp(UI.PAPER, lift*.8)
	var border := outline.duplicate()
	border.append(outline[0])
	draw_polyline(border,edge,1.6 if selected else 1.0,true)
	draw_colored_polygon(PackedVector2Array([Vector2(2,1),Vector2(43,1),Vector2(34,21),Vector2(2,21)]),Color("0b1c20",.92))
	var font := get_theme_default_font()
	draw_string(font,Vector2(8,16),"%02d"%ordinal,HORIZONTAL_ALIGNMENT_LEFT,-1,13,edge.lightened(.23))
	draw_string(font,Vector2(13+lift*3,h-8),text,HORIZONTAL_ALIGNMENT_LEFT,w-86,17,UI.PAPER)
	draw_string(font,Vector2(w-75,h-9),detail,HORIZONTAL_ALIGNMENT_RIGHT,60,11,UI.AMBER if selected else UI.PAPER)
