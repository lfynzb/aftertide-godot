extends RefCounted
## Materials used on the harbour's printed forms and specimen stands.
const PAPER := Color("#eee3cb")
const INK := Color("#243536")
const PENCIL := Color("#526057")
const RULE := Color("#b4a582")
const SEAL := Color("#8a4c39")
const APPROVED := Color("#345e50")

static func sheet(panel: PanelContainer, padding := 14) -> void:
	var surface := StyleBoxFlat.new()
	surface.bg_color = PAPER
	surface.border_color = RULE
	surface.set_border_width_all(1)
	surface.shadow_color = Color("130f0b55")
	surface.shadow_size = 3
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		surface.set_content_margin(edge, padding)
	panel.add_theme_stylebox_override("panel", surface)

static func inset(parent: Control, hud, spacing := 8) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	sheet(panel)
	return hud._vbox(panel, spacing)

static func stamp(parent: Control, hud, title: String, ink: Color) -> void:
	var frame := PanelContainer.new()
	var border := StyleBoxFlat.new()
	border.bg_color = Color(ink, .05)
	border.border_color = ink
	border.set_border_width_all(1)
	border.content_margin_left = 8
	border.content_margin_right = 8
	border.content_margin_top = 2
	border.content_margin_bottom = 2
	frame.add_theme_stylebox_override("panel", border)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(frame)
	frame.add_child(hud._label(title, 13, ink))

class Balance extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var metal := Color("b79a61")
		var edge := Color("645341")
		var base := size.y * .85
		var center := Vector2(size.x * .5, base)
		var beam_height := minf(19.0, size.y * .09)
		var hub := center - Vector2(0, beam_height)
		var left := Vector2(size.x * .25, hub.y)
		var right := Vector2(size.x * .75, hub.y)
		draw_line(left, right, edge, 5, true)
		draw_line(left, right, metal, 2, true)
		draw_colored_polygon(PackedVector2Array([hub, center + Vector2(9,0), center - Vector2(9,0)]), metal)
		draw_circle(hub, 3, edge, true, -1, true)
		for pan in [left, right]:
			var half := minf(size.x * .14, 77)
			draw_line(pan-Vector2(half,4), pan+Vector2(half,-4), edge, 5, true)
			draw_line(pan-Vector2(half,6), pan+Vector2(half,-6), metal, 2, true)
