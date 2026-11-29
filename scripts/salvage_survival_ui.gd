extends Control
## The harbor's pet roster, combat HUD and three-card upgrade screen.

signal closed

const Sim := preload("res://scripts/salvage_survival_sim.gd")
const Cards := preload("res://scripts/salvage_survival_cards.gd")
const Records := preload("res://scripts/salvage_survival_records.gd")
const FieldView := preload("res://scripts/salvage_survival_field.gd")
const Harbor := preload("res://scripts/lighthouse_ui.gd")
const Pets := preload("res://scripts/pet_catalog.gd")
const CJK := preload("res://assets/NotoSansCJKsc-Regular.otf")
const Art := preload("res://scripts/salvage_survival_ui_art.gd")
const HAVEN := preload("res://assets/ui/aftertide/tidewatch/haven.webp")
const DESIGN_SIZE := Vector2(1600, 900)
const FIELD_FRAME := Rect2(0, 44, 1600, 812)
const INK := Color("#152b3c")
const DEEP := Color("#101e2c")
const PAPER := Color("#fff1cc")
const MUTED := Color("#b0c9c2")
const TEAL := Color("#87ddcf")
const GOLD := Color("#f8ce86")
const LINE := Color("#71928e")
const CREAM := Color("#f1ddba")
const QUALITIES := {
	"white": [Color("#e6edf0"), "白 · 基础", "基础强化"],
	"blue": [Color("#82d2ff"), "蓝 · 进阶", "进阶强化"],
	"purple": [Color("#c0a5f9"), "紫 · 稀有", "稀有强化"],
	"gold": [Color("#ffca77"), "金 · 高阶", "高阶强化"],
	"red": [Color("#ff806c"), "红 · 机制", "机制牌"],
}

class LockBadge extends Control:
	func _draw() -> void:
		var at := size * 0.5
		draw_circle(at, 8.5, Color("#142635"), true, -1.0, true)
		draw_arc(at - Vector2(0, 2), 3.4, PI, TAU, 12, Color("#e6d8ab"), 1.5, true)
		draw_rect(Rect2(at - Vector2(4.5, 2), Vector2(9, 6.6)), Color("#e6d8ab"))
		draw_circle(at + Vector2(0, 1), 1.1, Color("#142635"))

class RankPips extends Control:
	var rank := 0
	var accent := TEAL

	func _draw() -> void:
		for index in Cards.MAX_SKILL_RANK:
			var fill := accent if index < rank else Color(0.68, 0.78, 0.79, 0.24)
			draw_line(Vector2(index * 12 + 2, 2), Vector2(index * 12 + 8, 2), fill, 4.0, true)

var game: Node
var run := Sim.new()
var records := Records.new()
var field: FieldView
var overlay: Control
var battle_hud: Control
var selected := "corgi"
var selected_difficulty := 0
var screen := "roster"
var paused_run := false
var _opened := false
var _logged_result := false
var _paused_screen := ""
var _surface: Control
var _battle_surface: Control
var _battle_slots: Control
var _pet_art: TextureRect
var _pet_name: Label
var _pet_style: Label
var _pet_note: Label
var _pet_stats: Label
var _record: Label
var _pet_checks: Dictionary = {}
var _difficulty_name: Label
var _difficulty_info: Label
var _difficulty_stats: Label
var _wave_label: Label
var _health_label: Label
var _hud_pet: TextureRect
var _hud_pet_name: Label
var _health_bar: ProgressBar
var _run_stats: Label
var _timer: Label
var _boss_label: Label
var _hud_level: Label

func _ready() -> void:
	name = "SalvageSurvival"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var typography := Theme.new()
	typography.default_font = CJK
	typography.default_font_size = 16
	theme = typography
	_dimmer(self, DEEP)
	field = FieldView.new()
	field.run = run
	add_child(field)
	_make_battle_hud()
	records.load_from(game.save_directory_override, game.profiles.previous_directories())
	resized.connect(_fit_layout)
	_opened = true
	_show_roster()
	_fit_layout()

func _fit_layout() -> void:
	var interface_scale := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	var origin := (size - DESIGN_SIZE * interface_scale) * 0.5
	if is_instance_valid(field):
		var arena_scale := minf(FIELD_FRAME.size.x / Sim.ARENA_SIZE.x, FIELD_FRAME.size.y / Sim.ARENA_SIZE.y)
		field.scale = Vector2.ONE * arena_scale * interface_scale
		field.position = origin + (FIELD_FRAME.get_center() - Sim.ARENA_SIZE * arena_scale * 0.5) * interface_scale
	for layout: Control in [_surface, _battle_surface]:
		if not is_instance_valid(layout):
			continue
		layout.scale = Vector2.ONE * interface_scale
		layout.position = origin

func _make_battle_hud() -> void:
	battle_hud = Control.new()
	battle_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(battle_hud)
	battle_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_surface = _design_surface(battle_hud)
	_status_header(_battle_surface, false)
	var wave := _plate(_battle_surface, Rect2(620, 31, 360, 64), INK, LINE, 17)
	_wave_label = _text(wave, Rect2(14, 10, 163, 41), "", 19, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	_fill(wave, Rect2(182, 16, 1, 32), Color(LINE, 0.72))
	_timer = _text(wave, Rect2(185, 10, 160, 41), "", 28, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	_boss_label = _text(_battle_surface, Rect2(587, 98, 426, 29), "", 18, Color("#ffaf88"), false, HORIZONTAL_ALIGNMENT_CENTER)
	_boss_label.add_theme_color_override("font_shadow_color", DEEP)
	_boss_label.add_theme_constant_override("shadow_offset_y", 3)
	_text(_battle_surface, Rect2(53, 822, 340, 36), _movement_hint() + "   移动", 16, PAPER)
	_fit_layout()

func _status_header(parent: Control, upgrade: bool) -> void:
	var header := Control.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(parent, header, Rect2(Vector2.ZERO, Vector2(DESIGN_SIZE.x, 120)))
	if upgrade:
		header.modulate = Color(0.87, 0.9, 0.89)
	var plate := _plate(header, Rect2(51, 31, 335, 86), INK, LINE, 18)
	var avatar := _plate(plate, Rect2(10, 9, 67, 67), Color("#514b39"), GOLD, 15, false)
	var face := _picture(avatar, Rect2(2, 2, 63, 63), Pets.texture(run.role_id))
	var pet_name := _text(plate, Rect2(93, 12, 125, 28), str(Sim.ROLES[run.role_id].name), 19, PAPER)
	var health := _text(plate, Rect2(220, 12, 94, 28), _health_text(), 17, PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var progress := ProgressBar.new()
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.show_percentage = false
	progress.max_value = run.max_health
	progress.value = run.health
	progress.add_theme_stylebox_override("background", _skin(DEEP, Color("#b58475"), 5, 1))
	progress.add_theme_stylebox_override("fill", _skin(Color("#e8786e"), Color("#ffac93"), 5, 1))
	_at(plate, progress, Rect2(93, 46, 221, 11))
	var level := _text(plate, Rect2(93, 59, 221, 22), "Lv.%02d" % maxi(1, run.level), 13, TEAL)
	var counter := _plate(header, Rect2(1296, 31, 119, 46), INK, LINE, 11)
	var count := _text(counter, Rect2(5, 4, 109, 37), "击败 %d" % run.kills, 16, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var pause := _fixed_button(header, Rect2(1427, 31, 123, 46), "Esc  暂停" if not upgrade else "Esc  暂停中", _show_pause)
	pause.name = "SurvivalUpgradePause" if upgrade else "SurvivalPause"
	pause.focus_mode = Control.FOCUS_NONE
	if not upgrade:
		_hud_pet = face
		_hud_pet_name = pet_name
		_health_label = health
		_health_bar = progress
		_hud_level = level
		_run_stats = count

func _show_roster() -> void:
	screen = "roster"
	paused_run = false
	run.phase = "select"
	field.hide()
	battle_hud.hide()
	var page := _new_overlay(false)
	_roster_background(page)
	_menu_header(_surface, _close, "Esc  返回模式选择")

	_pet_art = _picture(_surface, Rect2(165, 192, 493, 493), Pets.texture(selected))
	var profile := _plate(_surface, Rect2(64, 685, 616, 161), Color(0.084, 0.166, 0.220, 0.96), GOLD, 20)
	_pet_name = _text(profile, Rect2(23, 8, 270, 51), "", 39, PAPER, true)
	_pet_style = _text(profile, Rect2(275, 16, 312, 33), "", 16, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_pet_note = _text(profile, Rect2(23, 64, 570, 52), "", 16, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT, true)
	_pet_stats = _text(profile, Rect2(23, 117, 188, 27), "", 15, PAPER)
	_fill(profile, Rect2(215, 121, 1, 19), Color(LINE, 0.72))
	_record = _text(profile, Rect2(229, 113, 363, 34), "", 14, PAPER)
	_record.name = "SurvivalRecord"

	_text(_surface, Rect2(763, 133, 762, 89), "选择宠物", 62, PAPER, true)
	_text(_surface, Rect2(763, 234, 400, 39), "可出战", 20, PAPER)
	_text(_surface, Rect2(1200, 235, 337, 37), "%d / %d" % [Sim.ROLES.size(), Pets.PETS.size()], 17, MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_fill(_surface, Rect2(763, 278, 774, 1), Color(LINE, 0.86))
	_text(_surface, Rect2(763, 507, 770, 39), "尚未开放", 20, PAPER)
	_fill(_surface, Rect2(763, 548, 774, 1), Color(LINE, 0.86))
	var group := ButtonGroup.new()
	var active: Button
	var available_index := 0
	var locked_index := 0
	_pet_checks.clear()
	for id: String in Pets.PETS:
		var pet_data: Array = Pets.PETS[id]
		var available := Sim.ROLES.has(id)
		var rect: Rect2
		if available:
			rect = Rect2(763 + 261 * (available_index % 3), 296 + 100 * floori(available_index / 3.0), 245, 91)
			available_index += 1
		else:
			rect = Rect2(763 + 98 * (locked_index % 8), 567 + 71 * floori(locked_index / 8.0), 89, 61)
			locked_index += 1
		var tile := _fixed_button(_surface, rect, "", _pick_pet.bind(id))
		tile.name = "SurvivalPet_" + id
		tile.toggle_mode = available
		if available:
			tile.button_group = group
		tile.disabled = not available
		tile.tooltip_text = str(pet_data[0]) + ("" if available else " · 尚不可出战")
		_tile_styles(tile, Pets.color(id))
		if available:
			_picture(tile, Rect2(6, 2, 84, 84), Pets.texture(id))
			_text(tile, Rect2(86, 18, 133, 29), str(pet_data[0]), 17, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
			var traits := str(Sim.ROLES[id].style).split(" · ", false)
			_text(tile, Rect2(86, 49, 133, 22), traits[0], 14, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
			var check := _plate(tile, Rect2(216, 7, 22, 22), GOLD, GOLD, 7, false)
			_text(check, Rect2(0, 0, 22, 22), "✓", 14, DEEP, false, HORIZONTAL_ALIGNMENT_CENTER)
			_pet_checks[id] = check
		else:
			var portrait := _picture(tile, Rect2(15, 1, 59, 59), Pets.texture(id))
			portrait.modulate = Color(0.62, 0.67, 0.66, 0.67)
			var lock := LockBadge.new()
			lock.name = "Lock"
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_at(tile, lock, Rect2(64, 39, 18, 18))
		if selected == id:
			active = tile
			tile.button_pressed = true
	var next := _fixed_button(_surface, Rect2(1359, 723, 178, 60), "选择难度  →", _show_difficulty, true)
	next.name = "SurvivalToDifficulty"
	_update_pet_panel()
	if is_instance_valid(active):
		active.grab_focus()

func _pick_pet(id: String) -> void:
	if Sim.ROLES.has(id):
		selected = id
		_update_pet_panel()

func _update_pet_panel() -> void:
	var role: Dictionary = Sim.ROLES[selected]
	_pet_art.texture = Pets.texture(selected)
	_pet_name.text = str(role.name)
	_pet_style.text = str(role.style)
	_pet_style.add_theme_color_override("font_color", role.color)
	_pet_note.text = "%s · %s" % [role.attack, role.description]
	_pet_stats.text = "生命 %d   ·   移速 %d" % [int(role.health), int(role.speed)]
	var entry: Dictionary = records.get_pet(selected)
	_record.text = "通关记录  %02d / %02d 层" % [int(entry.get("floor", 0)), Sim.WAVE_LENGTHS.size()]
	var tier := int(entry.get("difficulty", -1))
	if bool(entry.get("cleared", false)) and tier >= 0 and tier < Sim.DIFFICULTIES.size():
		_record.text += "  ·  %s %s" % [Sim.DIFFICULTIES[tier].name, _time_text(float(entry.get("time", 0.0)))]
	for id: String in _pet_checks:
		_pet_checks[id].visible = id == selected

func _show_difficulty() -> void:
	screen = "difficulty"
	var page := _new_overlay(false)
	_roster_background(page)
	_menu_header(_surface, _show_roster, "Esc  返回宠物选择")
	var role: Dictionary = Sim.ROLES[selected]
	_picture(_surface, Rect2(165, 192, 493, 493), Pets.texture(selected))
	var profile := _plate(_surface, Rect2(64, 685, 616, 125), INK, GOLD, 20)
	_text(profile, Rect2(23, 10, 557, 51), str(role.name), 39, PAPER, true)
	_text(profile, Rect2(24, 69, 557, 34), str(role.style), 18, role.color)
	_text(_surface, Rect2(763, 133, 762, 89), "选择难度", 62, PAPER, true)
	var group := ButtonGroup.new()
	var active: Button
	for index in Sim.DIFFICULTIES.size():
		var entry: Dictionary = Sim.DIFFICULTIES[index]
		var rect := Rect2(763 + 261 * (index % 3), 257 + 91 * floori(index / 3.0), 247, 75)
		var choice := _fixed_button(_surface, rect, "%02d   %s" % [index, entry.name], _pick_difficulty.bind(index))
		choice.name = "SurvivalDifficulty_%d" % index
		choice.toggle_mode = true
		choice.button_group = group
		choice.add_theme_font_size_override("font_size", 23)
		_tile_styles(choice, entry.color)
		if selected_difficulty == index:
			active = choice
			choice.button_pressed = true
	var details := _plate(_surface, Rect2(763, 459, 769, 196), Color(0.084, 0.166, 0.220, 0.96), LINE, 18)
	_difficulty_name = _text(details, Rect2(21, 14, 721, 45), "", 31, PAPER, true)
	_difficulty_info = _text(details, Rect2(21, 73, 721, 43), "", 19, MUTED, false, HORIZONTAL_ALIGNMENT_LEFT, true)
	_difficulty_stats = _text(details, Rect2(21, 134, 721, 39), "", 17, PAPER)
	var launch := _fixed_button(_surface, Rect2(1320, 692, 212, 60), "开始第 1 层  →", _begin, true)
	launch.name = "SurvivalStartRun"
	_pick_difficulty(selected_difficulty)
	if is_instance_valid(active):
		active.grab_focus()

func _pick_difficulty(index: int) -> void:
	selected_difficulty = index
	var entry: Dictionary = Sim.DIFFICULTIES[index]
	_difficulty_name.text = "%02d  %s" % [index, entry.name]
	_difficulty_name.add_theme_color_override("font_color", entry.color)
	_difficulty_info.text = str(entry.description)
	_difficulty_stats.text = "敌人生命 ×%.2f    ·    敌人伤害 ×%.2f    ·    增援频率 ×%.2f" % [float(entry.health), float(entry.damage), float(entry.pressure)]

func _begin() -> void:
	if not run.start(selected, selected_difficulty):
		return
	_logged_result = false
	paused_run = false
	field.viewed_player = run.player
	field.clock = 0.0
	field.show()
	_fit_layout()
	field.queue_redraw()
	if run.phase == "upgrade":
		_show_upgrade()
	else:
		_show_battle()

func _show_battle() -> void:
	screen = "battle"
	paused_run = false
	_drop_overlay()
	battle_hud.show()
	if is_instance_valid(_battle_slots):
		_battle_surface.remove_child(_battle_slots)
		_battle_slots.queue_free()
	_battle_slots = _build_slots(_battle_surface, "SurvivalBattleSlot_")
	_hud_pet.texture = Pets.texture(run.role_id)
	_hud_pet_name.text = str(Sim.ROLES[run.role_id].name)
	_handle_stats()
	field.queue_redraw()

func _physics_process(delta: float) -> void:
	if not _opened or paused_run or screen != "battle" or run.phase != "wave":
		return
	var move := Vector2(
		float(game.action_held("move_right")) - float(game.action_held("move_left")),
		float(game.action_held("move_down")) - float(game.action_held("move_up"))
	).normalized()
	run.tick(delta, move)
	var played := {}
	for cue: String in run.cues:
		if played.has(cue): continue
		played[cue] = true
		match cue:
			"attack": game.audio.play_sfx("swing" if run.role_id == "corgi" else "ghost_strike", -30.0)
			"skill":
				var skill_sounds := {"corgi":"sluice_bell", "wisp":"ghost_reveal", "drake":"plasma_swing", "octopus":"shield_hit"}
				game.audio.play_sfx(skill_sounds.get(run.role_id,"ghost_reveal"), -27.0)
			"boss": game.audio.play_sfx("shield_break", -22.0)
			"hurt": game.audio.play_sfx("hurt", -23.0)
	_handle_stats()
	match run.phase:
		"upgrade": _show_upgrade()
		"victory", "defeat": _show_result()

func _process(delta: float) -> void:
	if not _opened or paused_run or screen != "battle" or run.phase != "wave":
		return
	field.clock += delta
	field.viewed_player = field.viewed_player.lerp(run.player, 1.0 - exp(-delta * 25.0))
	field.queue_redraw()

func _show_upgrade() -> void:
	screen = "upgrade"
	paused_run = false
	battle_hud.hide()
	_new_overlay(true)
	_status_header(_surface, true)
	_text(_surface, Rect2(590, 50, 420, 32), "升至 %02d 级" % (run.level + 1), 19, TEAL, false, HORIZONTAL_ALIGNMENT_CENTER)
	_fill(_surface, Rect2(688, 65, 47, 1), Color(TEAL, 0.7))
	_fill(_surface, Rect2(865, 65, 47, 1), Color(TEAL, 0.7))
	_text(_surface, Rect2(410, 76, 780, 82), "选择一张技能牌", 62, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	_text(_surface, Rect2(580, 159, 440, 29), "第 %02d / %02d 层" % [run.wave, Sim.WAVE_LENGTHS.size()], 18, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	var cards: Array[Button] = []
	var row_width := 294.0 * run.offers.size() + 38.0 * maxi(0, run.offers.size() - 1)
	var left := (DESIGN_SIZE.x - row_width) * 0.5
	for index in run.offers.size():
		cards.append(_upgrade_card(_surface, run.offers[index], index, Rect2(left + index * 332.0, 245, 294, 420)))
	_build_quality_legend()
	_build_slots(_surface, "SurvivalSlot_")
	if not cards.is_empty():
		cards[floori(cards.size() / 2.0)].grab_focus()

func _upgrade_card(parent: Control, offer: Dictionary, index: int, rect: Rect2) -> Button:
	var quality := str(offer.get("quality", "white"))
	if not QUALITIES.has(quality):
		quality = "white"
	var edge: Color = QUALITIES[quality][0]
	var branch_tint: Color = offer.color
	var skill: String = offer.skill
	var rank: int = offer.rank
	var card := _fixed_button(parent, rect, "", _choose_card.bind(str(offer.id)), false, false)
	card.name = "SurvivalCard_%d" % index
	card.set_meta("card_id", str(offer.id))
	card.set_meta("card_quality", quality)
	card.set_meta("skill_id", skill)
	card.set_meta("skill_rank", rank)
	card.tooltip_text = "%s\n%s" % [offer.name, offer.text]
	var fill := INK.lerp(edge, 0.18)
	var body_style := _skin(fill, edge, 22, 3, true)
	body_style.shadow_size = 12 if quality == "red" else 5
	body_style.shadow_color = Color(edge, 0.32) if quality == "red" else Color(DEEP, 0.95)
	for mode in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(mode, body_style)
	var focus := _skin(Color.TRANSPARENT, edge.lightened(0.27), 22, 2)
	focus.set_expand_margin_all(2)
	card.add_theme_stylebox_override("focus", focus)
	var art_rect := Rect2(10, 10, 274, 203)
	_picture(card, art_rect, Art.illustration(skill, quality, rank), true)
	var families := Cards.families(run.role_id)
	var branch_name := str(families[skill].name) if families.has(skill) else "通用强化"
	var branch_width := maxf(82.0,CJK.get_string_size(branch_name, HORIZONTAL_ALIGNMENT_LEFT,-1,15).x + 22.0)
	var branch_tag := _plate(card, Rect2((294-branch_width)*.5,45,branch_width,25),Color(DEEP,.89),Color(edge,.54),8,false)
	_text(branch_tag, Rect2(0,0,branch_width,25), branch_name, 15, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	if offer.kind == "upgrade":
		var old: int = run.skills.get(skill, maxi(1, rank - 1))
		var small := _plate(card, Rect2(192, 18, 83, 25), Color(DEEP, 0.82), Color(edge, 0.5), 6, false)
		_text(small, Rect2(0, 0, 83, 25), "阶位 %d → %d" % [old, rank], 12, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var parchment := _plate(card, Rect2(10, 211, 274, 199), CREAM, edge.darkened(0.18), 12, false)
	_fill(parchment, Rect2(1, 0, 272, 3), edge)
	var category := "激活技能" if offer.kind == "activate" else str(QUALITIES[quality][2])
	if quality == "red":
		var tag := _plate(parchment, Rect2(103, 12, 68, 23), Color("#a34034"), Color("#ba6550"), 5, false)
		_text(tag, Rect2(0, 0, 68, 23), category, 13, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(parchment, Rect2(11, 12, 250, 23), category, 13, INK.lerp(edge, 0.24), false, HORIZONTAL_ALIGNMENT_CENTER)
	_text(parchment, Rect2(8, 38, 258, 33), str(offer.name), 26, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var description := _text(parchment, Rect2(13, 72, 248, 76), str(offer.text), 16, INK, false, HORIZONTAL_ALIGNMENT_CENTER, true)
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	description.add_theme_constant_override("line_spacing", -1)
	var select_fill := edge.lightened(0.08) if quality == "red" else INK.lerp(edge, 0.13)
	var select := _plate(parchment, Rect2(12, 149, 250, 39), select_fill, INK.lerp(edge, 0.45), 8, false)
	_text(select, Rect2(0, 0, 250, 39), "%d   选择" % (index + 1), 17, DEEP if quality == "red" else PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	for x: float in [16, 271]:
		_plate(card, Rect2(x, 14, 7, 7), edge, edge.lightened(0.3), 4, false)
	var seal := _plate(card, Rect2(111, -30, 72, 72), INK.lerp(edge, 0.16), edge, 22)
	seal.pivot_offset = Vector2(36, 36)
	seal.rotation_degrees = -4.5
	_skill_glyph(seal, Rect2(7, 7, 58, 58), skill, str(offer.icon), branch_tint)
	_grow_card(card)
	return card

func _grow_card(card: Button) -> void:
	card.pivot_offset = card.size * 0.5
	var state := {"hover": false, "tween": null}
	var update := func() -> void:
		if not card.is_inside_tree():
			return
		var enlarged: bool = state.hover or card.has_focus()
		var previous: Tween = state.tween
		if is_instance_valid(previous):
			previous.kill()
		card.z_index = 1 if enlarged else 0
		var tween := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		state.tween = tween
		tween.tween_property(card, "scale", Vector2.ONE * (1.075 if enlarged else 1.0), 0.16)
	card.mouse_entered.connect(func() -> void:
		state.hover = true
		card.grab_focus()
		update.call()
	)
	card.mouse_exited.connect(func() -> void:
		state.hover = false
		update.call()
	)
	card.focus_entered.connect(update)
	card.focus_exited.connect(update)

func _build_quality_legend() -> void:
	var legend := _plate(_surface, Rect2(541, 690, 518, 34), Color(DEEP, 0.86), Color(LINE, 0.64), 17, false)
	legend.name = "SurvivalCardQualityLegend"
	var index := 0
	for quality: String in QUALITIES:
		var entry: Array = QUALITIES[quality]
		var edge: Color = entry[0]
		var x := 17.0 + index * 99.0
		var mark := _plate(legend, Rect2(x, 11, 12, 12), Color(edge, 0.18), edge, 3, false)
		mark.set_meta("card_quality", quality)
		_text(legend, Rect2(x + 17, 1, 79, 32), str(entry[1]), 14, edge if quality == "red" else PAPER)
		index += 1

func _build_slots(parent: Control, prefix: String) -> Control:
	var tray := Control.new()
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(parent, tray, Rect2(424, 773, 752, 101))
	_text(tray, Rect2(0, 0, 752, 26), "已装备技能", 15, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var families := Cards.families(run.role_id)
	var equipped: Array = run.skills.keys()
	for index in Cards.SKILL_SLOT_LIMIT:
		var skill := str(equipped[index]) if index < equipped.size() else ""
		var rank: int = run.skills.get(skill, 0)
		var family: Dictionary = families.get(skill, {})
		var accent: Color = family.get("color", LINE)
		var slot := _plate(tray, Rect2(index * 254, 31, 244, 65), INK.lerp(accent, 0.08), LINE.lerp(accent, 0.45), 15)
		slot.name = prefix + str(index)
		slot.set_meta("skill_id", skill)
		slot.set_meta("skill_rank", rank)
		var seal := _plate(slot, Rect2(12, 9, 47, 47), DEEP, Color(accent, 0.50), 10, false)
		_skill_glyph(seal, Rect2(4, 4, 39, 39), skill, str(family.get("icon", "·")), accent)
		_text(slot, Rect2(70, 8, 116, 30), str(family.get("name", "空技能槽")), 17, PAPER)
		var pips := RankPips.new()
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.rank = rank
		pips.accent = accent
		_at(slot, pips, Rect2(70, 44, 102, 5))
		_text(slot, Rect2(172, 11, 58, 42), "%d / %d" % [rank, Cards.MAX_SKILL_RANK], 18, accent, false, HORIZONTAL_ALIGNMENT_RIGHT)
	return tray

func _choose_card(id: String) -> void:
	if screen != "upgrade" or not run.select_card(id):
		return
	game.audio.play_sfx("loot", -23.0)
	if run.phase == "upgrade":
		_show_upgrade()
	elif run.phase == "victory" or run.phase == "defeat":
		_show_result()
	else:
		field.viewed_player = run.player
		_show_battle()

func _health_text() -> String:
	return "%d / %d" % [maxi(0, ceili(run.health)), ceili(run.max_health)]

func _handle_stats() -> void:
	_wave_label.text = "第 %02d / %02d 层" % [run.wave, Sim.WAVE_LENGTHS.size()]
	_health_label.text = _health_text()
	_hud_level.text = "Lv.%02d" % maxi(1, run.level)
	_health_bar.max_value = run.max_health
	_health_bar.value = run.health
	_run_stats.text = "击败 %d" % run.kills
	_timer.text = _time_text(run.wave_left) if run.wave_left > 0.0 else "击败首领" if run.boss_alive else "准备中"
	_boss_label.text = ""
	if run.boss_alive:
		for enemy: Dictionary in run.enemies:
			if not str(enemy.kind).begins_with("boss"):
				continue
			_boss_label.text = "%s  %d%%" % [str(enemy.get("name", "首领")), ceili(100.0 * float(enemy.health) / maxf(1.0, float(enemy.max_health)))]
			break

func _show_pause() -> void:
	if not _opened or (screen != "battle" and screen != "upgrade"):
		return
	_paused_screen = screen
	screen = "pause"
	paused_run = true
	battle_hud.hide()
	_new_overlay(true)
	var dialog := _plate(_surface, Rect2(528, 255, 544, 382), INK, GOLD, 22)
	_text(dialog, Rect2(24, 22, 496, 65), "行动暂停", 42, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	var resume := _fixed_button(dialog, Rect2(47, 108, 450, 52), "继续行动", _resume, true)
	resume.name = "SurvivalResume"
	var retry := _fixed_button(dialog, Rect2(47, 171, 450, 52), "重新开始本次难度", _begin)
	retry.name = "SurvivalRetry"
	_fixed_button(dialog, Rect2(47, 234, 450, 52), "放弃本局，返回宠物名单", _show_roster)
	_fixed_button(dialog, Rect2(47, 297, 450, 52), "返回模式选择", _close)
	resume.grab_focus()

func _resume() -> void:
	if _paused_screen == "upgrade":
		_show_upgrade()
	else:
		_show_battle()

func _show_result() -> void:
	if not _logged_result:
		records.record_run(run)
		_logged_result = true
	screen = "result"
	battle_hud.hide()
	_new_overlay(true)
	var won := run.phase == "victory"
	var dialog := _plate(_surface, Rect2(488, 238, 624, 419), INK, GOLD, 22)
	_text(dialog, Rect2(24, 21, 576, 65), "潮线守住了" if won else "防线失守", 48, PAPER if won else Color("#f4ac99"), true, HORIZONTAL_ALIGNMENT_CENTER)
	var role: Dictionary = Sim.ROLES[run.role_id]
	_text(dialog, Rect2(24, 100, 576, 32), "%s   ·   %s" % [role.name, Sim.DIFFICULTIES[run.difficulty].name], 20, role.color, false, HORIZONTAL_ALIGNMENT_CENTER)
	var completed := run.wave if won else maxi(run.wave - 1, 0)
	_text(dialog, Rect2(24, 143, 576, 43), "完成 %02d / %02d 层    ·    击败 %d    ·    用时 %s" % [completed, Sim.WAVE_LENGTHS.size(), run.kills, _time_text(run.elapsed)], 18, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	var retry := _fixed_button(dialog, Rect2(84, 213, 456, 54), "重新挑战", _begin, true)
	retry.name = "SurvivalRetry"
	_fixed_button(dialog, Rect2(84, 277, 456, 53), "返回宠物名单", _show_roster)
	_fixed_button(dialog, Rect2(84, 340, 456, 53), "返回模式选择", _close)
	retry.grab_focus()

func _input(event: InputEvent) -> void:
	if not _opened or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if screen == "upgrade" and key >= KEY_1 and key <= KEY_3:
		var index := key - KEY_1
		if index < run.offers.size():
			get_viewport().set_input_as_handled()
			_choose_card(str(run.offers[index].id))
		return
	if key != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	match screen:
		"roster": _close()
		"difficulty", "result": _show_roster()
		"battle", "upgrade": _show_pause()
		"pause": _resume()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _opened and screen == "battle":
		_show_pause.call_deferred()

func _close() -> void:
	_opened = false
	closed.emit()

func _new_overlay(shade: bool) -> Control:
	_drop_overlay()
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if shade:
		_dimmer(overlay, Color(0.04, 0.080, 0.133, 0.70))
	_surface = _design_surface(overlay)
	_fit_layout()
	return overlay

func _drop_overlay() -> void:
	_surface = null
	_pet_checks.clear()
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
	overlay = null

func _design_surface(parent: Control) -> Control:
	var surface := Control.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(parent, surface, Rect2(Vector2.ZERO, DESIGN_SIZE))
	return surface

func _roster_background(page: Control) -> void:
	var backdrop := TextureRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture = HAVEN
	page.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.move_child(backdrop, 0)
	var wash := TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.43, 0.61, 1.0])
	gradient.colors = PackedColorArray([Color(DEEP, 0.13), Color(DEEP, 0.16), Color(DEEP, 0.73), Color(DEEP, 0.94)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 2
	wash.texture = texture
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.move_child(wash, 1)

func _menu_header(parent: Control, back: Callable, caption: String) -> void:
	_skill_glyph(parent, Rect2(63, 38, 56, 56), "compass", "✧", GOLD)
	_text(parent, Rect2(134, 31, 290, 50), "潮线坚守", 35, PAPER, true)
	_text(parent, Rect2(138, 78, 244, 25), "余 潮 信 标", 13, MUTED)
	var button := _fixed_button(parent, Rect2(1338, 46, 199, 45), caption, back)
	button.name = "SurvivalBack"

func _skill_glyph(parent: Control, rect: Rect2, id: String, fallback: String, color: Color) -> void:
	var icon: Texture2D = Art.glyph(id) if not id.is_empty() else null
	if icon:
		_picture(parent, rect, icon)
	else:
		_text(parent, rect, fallback, roundi(rect.size.y * 0.47), color, false, HORIZONTAL_ALIGNMENT_CENTER)

func _at(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size

func _picture(parent: Control, rect: Rect2, texture: Texture2D, cover := false) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(parent, picture, rect)
	return picture

func _dimmer(parent: Control, tone: Color) -> void:
	var rect := ColorRect.new()
	rect.color = tone
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _skin(fill: Color, edge: Color, radius: int, width: int = 2, depth := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	style.anti_aliasing_size = 1.2
	if depth:
		style.shadow_color = Color(DEEP, 0.9)
		style.shadow_size = 4
		style.shadow_offset = Vector2(0, 4)
	return style

func _plate(parent: Control, rect: Rect2, fill: Color, border: Color, radius: int, depth := true) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _skin(fill, border, radius, 2, depth))
	_at(parent, panel, rect)
	return panel

func _fill(parent: Control, rect: Rect2, tone: Color) -> void:
	var color := ColorRect.new()
	color.color = tone
	color.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(parent, color, rect)

func _text(parent: Control, rect: Rect2, value: String, pixels: int, color: Color, heading := false, alignment := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	if heading:
		Harbor.heading(label)
		label.add_theme_color_override("font_shadow_color", Color(DEEP, 0.58) if color == PAPER else Color.TRANSPARENT)
		label.add_theme_constant_override("shadow_offset_y", 2)
	if wrap:
		label.clip_text = true
	_at(parent, label, rect)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _fixed_button(parent: Control, rect: Rect2, value: String, callback: Callable, primary := false, animate := true) -> Button:
	var button := Button.new()
	button.text = value
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	button.add_theme_font_size_override("font_size", 21 if primary else 17)
	for tone in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(tone, DEEP if primary else PAPER)
	var fill := GOLD.darkened(0.06) if primary else INK.lightened(0.07)
	var edge := GOLD.lightened(0.25) if primary else LINE
	button.add_theme_stylebox_override("normal", _skin(fill, edge, 11, 2, true))
	button.add_theme_stylebox_override("hover", _skin(fill.lightened(0.13), edge.lightened(0.29), 11, 2, true))
	button.add_theme_stylebox_override("pressed", _skin(fill.darkened(0.12), edge, 11, 2, true))
	button.add_theme_stylebox_override("focus", _skin(Color.TRANSPARENT, PAPER, 11, 2))
	_at(parent, button, rect)
	if animate:
		Harbor.animate_choice(button, "visual", 1.045)
	return button

func _tile_styles(tile: Button, accent: Color) -> void:
	tile.add_theme_stylebox_override("normal", _skin(INK.lerp(accent, 0.075), LINE.lerp(accent, 0.28), 15, 2, true))
	tile.add_theme_stylebox_override("hover", _skin(INK.lerp(accent, 0.17), accent, 15, 2, true))
	tile.add_theme_stylebox_override("pressed", _skin(INK.lerp(GOLD, 0.24), GOLD, 15, 2, true))
	tile.add_theme_stylebox_override("hover_pressed", _skin(INK.lerp(GOLD, 0.30), GOLD.lightened(0.16), 15, 2, true))
	tile.add_theme_stylebox_override("disabled", _skin(Color(0.104, 0.208, 0.259, 0.82), Color(LINE, 0.5), 9, 1))
	tile.add_theme_stylebox_override("focus", _skin(Color.TRANSPARENT, accent.lightened(0.30), 15, 2))

func _movement_hint() -> String:
	var keys := PackedStringArray()
	for action: String in ["move_up", "move_left", "move_down", "move_right"]:
		keys.append(game.binding_label(action))
	return " / ".join(keys)

func _time_text(seconds: float) -> String:
	var value := maxi(0, ceili(seconds))
	return "%02d:%02d" % [floori(float(value) / 60.0), value % 60]
