extends Button

const HarborUI := preload("res://scripts/lighthouse_ui.gd")
const TRACK := Color("8ba3aa", .27)
const READY := Color("a1e5d9")
const CHARGING := Color("f2bd78")

var skill_name := ""
var readout := ""
var remaining_fraction := 0.0
var accent := READY
var charge_count := 1
var charge_limit := 1

func _ready() -> void:
	custom_minimum_size = Vector2(86, 86)
	flat = true
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	for style in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(color, Color.TRANSPARENT)

func update_skill(info: Dictionary, status: String, skill_key: String = "空格", stunned: bool = false) -> void:
	skill_name = str(info.get("skill_name", "技能"))
	charge_count = int(info.get("charges", 0))
	charge_limit = int(info.get("max_charges", 1))
	var cooldown := float(info.get("cooldown", 0.0))
	var active := float(info.get("active_remaining", 0.0))
	var recast := bool(info.get("can_recast", false))
	var aiming := bool(info.get("aiming", false))
	var spent := int(info.get("challenge_uses", 1)) == 0 and not recast
	remaining_fraction = clampf(cooldown / maxf(1.0, float(info.get("cooldown_total", 1.0))), 0.0, 1.0)
	accent = TRACK if spent else CHARGING if cooldown > 0.0 and charge_count == 0 and active <= 0.0 else READY
	readout = "松开" if aiming else str(info.get("recast_name", "")) if recast else str(ceili(active))+" 秒" if active > 0.0 else "用尽" if spent else str(ceili(cooldown))+" 秒" if cooldown > 0.0 else skill_key
	if spent and active <= 0.0:remaining_fraction = 1.0
	if stunned:
		accent = Color("f18e82")
		readout = "眩晕"
		status = "眩晕期间无法施放"
	text = "%s · %s\n%s" % [info.get("name", ""), skill_name, status]
	tooltip_text = "%s\n%s" % [text, info.get("description", "")]
	disabled = stunned or (charge_count <= 0 and not recast)
	queue_redraw()

func _draw() -> void:
	var center := size * .5
	var radius := minf(center.x, center.y) - 5.0
	draw_circle(center, radius + 3.0, Color("080e15", .66), true, -1, true)
	draw_circle(center, radius - 3.0, Color("182932", .54), true, -1, true)
	draw_arc(center, radius, 0.0, TAU, 60, TRACK, 4.2, true)
	var span := TAU * (1.0 - remaining_fraction)
	if span > .001:
		draw_arc(center, radius, -PI * .5, -PI * .5 + span, 64, accent, 4.2, true)
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, center.y + 2.0), skill_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, HarborUI.PAPER)
	draw_string(font, Vector2(0, center.y + 19.0), readout, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, accent.lightened(.22))
	if charge_limit > 1:
		for index in range(charge_limit):
			var point := center + Vector2((index - (charge_limit - 1.0) * .5) * 7.0, -16.0)
			draw_circle(point, 2.0, READY if index < charge_count else TRACK, true, -1, true)
