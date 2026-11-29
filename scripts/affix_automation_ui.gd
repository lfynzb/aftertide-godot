extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")

var hud
var game
var plan: Dictionary = {}
var drafts: Dictionary = {}

func setup(owner_hud) -> void:
	hud = owner_hud
	game = hud.game

func reset() -> void:
	drafts.clear()
	plan.clear()

static func busy(status: Dictionary) -> bool:
	return str(status.get("status", "")) in ["running", "confirm"]

static func next_fee(status: Dictionary) -> int:
	var cost = status.get("next_cost", 0)
	return int(cost.get("credits", 0)) if cost is Dictionary else int(cost)

func summary(status: Dictionary) -> String:
	var title: String = {"running": "自动洗练中", "confirm": "等待确认", "complete": "目标全部达成", "stopped": "自动洗练已停止"}.get(str(status.get("status", "")), "")
	if title.is_empty():
		return ""
	return "%s · 命中 %d/%d · 已洗 %d 次 · 花费 %s" % [
		title, status.get("matched", []).size(), int(status.get("total", 0)),
		int(status.get("attempts", 0)), hud._money(int(status.get("spent", 0))),
	]

func open(sheet: Dictionary, uid: String, chip_index: int, entry: Dictionary, status: Dictionary, quote: Dictionary) -> void:
	var is_chip := chip_index >= 0
	var affixes: Array = entry.get("plugin_affixes" if is_chip else "affixes", [])
	var pool: Array = GameCatalog.plugin_affix_pool(entry) if is_chip else GameCatalog.affix_pool(entry)
	var identity := [uid, chip_index, str(entry.get("uid", ""))]
	var targets: Dictionary = status.get("targets", {}) if busy(status) else drafts.get(identity, status.get("targets", {}))
	targets = targets.duplicate(true)
	drafts[identity] = targets
	var body: VBoxContainer = sheet.content
	var data: Dictionary = hud.state.catalog.get(entry.get("id", ""), {})
	body.add_child(hud._quality_text(str(data.get("name", "")), 17, entry))
	body.add_child(hud._paragraph("为指定槽位选择词条与品质。命中立即保留，全部命中后结束。", 13, HarborUI.MUTED))

	var table: HBoxContainer = hud._hbox(body, 9)
	var slot_heading: Label = hud._label("槽位／当前词条", 12, HarborUI.MUTED)
	slot_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_child(slot_heading)
	_column_heading(table, "目标词条", 145)
	_column_heading(table, "目标品质", 110)
	var height := clampi(roundi(hud.get_viewport().get_visible_rect().size.y * 0.31), 126, 252)
	var rows: VBoxContainer = hud._scroll(body, height)
	var controls: Array = []
	var choices := {}
	var definitions := GameCatalog.affixes()
	for raw_id: String in pool:
		var id := GameCatalog.canonical_affix_id(raw_id)
		if definitions.has(id):choices[str(definitions[id].name)]=id
	for index in range(affixes.size()):
		var line: HBoxContainer = hud._hbox(rows, 9)
		var caption: Label = hud._paragraph("", 13, HarborUI.MUTED)
		line.add_child(caption)
		var affix_picker := _picker(line, "AutoAffixTarget_%d" % index, 145)
		_add_choice(affix_picker, "不设目标", "")
		for caption_text: String in choices:
			_add_choice(affix_picker,caption_text,choices[caption_text])
		var previous: Dictionary = targets.get(index, {})
		_select_choice(affix_picker, GameCatalog.canonical_affix_id(str(previous.get("id", ""))))
		var quality_picker := _picker(line, "AutoAffixQuality_%d" % index, 110)
		_add_choice(quality_picker, "任意品质", -1)
		for rarity in range(GameCatalog.RARITY_NAMES.size()):
			_add_choice(quality_picker, GameCatalog.RARITY_NAMES[rarity], rarity)
		_select_choice(quality_picker, int(previous.get("rarity", -1)))
		controls.append({"label": caption, "affix": affix_picker, "quality": quality_picker})
		affix_picker.item_selected.connect(_select_target.bind(index))
		quality_picker.item_selected.connect(_select_target.bind(index))

	var reminders: HBoxContainer = hud._hbox(body, 12)
	reminders.add_child(hud._label("覆盖前提醒", 13, HarborUI.PAPER))
	var preferences: Dictionary = {}
	for rarity in [5, 6]:
		var toggle := CheckBox.new()
		toggle.name = "AffixConfirmRed" if rarity == 5 else "AffixConfirmRainbow"
		toggle.text = "红色" if rarity == 5 else "彩色"
		toggle.tooltip_text = "应用于手动和自动洗练。"
		toggle.add_theme_font_size_override("font_size", 13)
		toggle.add_theme_color_override("font_color", GameCatalog.affix_quality_color({"rarity": rarity}))
		toggle.add_theme_color_override("font_hover_color", HarborUI.PAPER)
		toggle.toggled.connect(_set_preference.bind(rarity))
		reminders.add_child(toggle)
		preferences[rarity] = toggle

	var progress: Label = hud._paragraph("", 14, HarborUI.AMBER)
	progress.name = "AutoAffixStatus"
	body.add_child(progress)
	var risk: Label = hud._paragraph("", 13, HarborUI.PAPER)
	risk.name = "AutoAffixRisk"
	body.add_child(risk)
	var actions: HBoxContainer = hud._hbox(body, 9)
	var stop := HarborUI.button(hud, "停止自动洗练", func(): game.stop_auto_affix())
	stop.name = "AutoAffixStop"
	actions.add_child(stop)
	var primary := HarborUI.button(hud, "开始自动洗练", _run, true)
	primary.name = "AutoAffixStart"
	primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(primary)
	plan = {
		"body": body, "identity": identity, "rows": controls, "targets": targets, "preferences": preferences,
		"progress": progress, "risk": risk, "primary": primary, "stop": stop, "phase": "",
	}
	refresh(uid, chip_index, entry, status, quote)

func _column_heading(parent: Control, caption: String, width: int) -> void:
	var label: Label = hud._label(caption, 12, HarborUI.MUTED)
	label.custom_minimum_size.x = width
	parent.add_child(label)

func _picker(parent: Node, id: String, width: int) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = id
	picker.fit_to_longest_item = false
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.custom_minimum_size = Vector2(width, 32)
	picker.add_theme_font_size_override("font_size", 13)
	HarborUI.style_button(picker)
	parent.add_child(picker)
	return picker

func _add_choice(picker: OptionButton, caption: String, metadata: Variant) -> void:
	picker.add_item(caption)
	picker.set_item_metadata(picker.item_count - 1, metadata)

func _select_choice(picker: OptionButton, metadata: Variant) -> void:
	for index in range(picker.item_count):
		if picker.get_item_metadata(index) == metadata:
			picker.select(index)
			return
	picker.select(0)

func _owns_visible_plan() -> bool:
	var body = plan.get("body")
	return is_instance_valid(body) and body.is_visible_in_tree() and is_instance_valid(hud.modal) and hud.modal.is_ancestor_of(body)

func _select_target(_selected: int, index: int) -> void:
	if not _owns_visible_plan():
		return
	var row: Dictionary = plan.rows[index]
	var id: String = row.affix.get_selected_metadata()
	if id.is_empty():
		plan.targets.erase(index)
	else:
		plan.targets[index] = {"id": id, "rarity": int(row.quality.get_selected_metadata())}
	plan.primary.disabled = plan.targets.is_empty()
	row.quality.disabled = id.is_empty()

func _set_preference(enabled: bool, rarity: int) -> void:
	if not _owns_visible_plan():
		return
	var qualities: Array = game.affix_confirm_qualities().duplicate()
	if enabled and rarity not in qualities:
		qualities.append(rarity)
	elif not enabled:
		qualities.erase(rarity)
	var error: String = game.set_affix_confirm_qualities(qualities)
	if not error.is_empty():
		hud.notify(error)
		_sync_preferences()

func _sync_preferences() -> void:
	var qualities: Array = game.affix_confirm_qualities()
	for rarity: int in plan.preferences:
		plan.preferences[rarity].set_pressed_no_signal(rarity in qualities)

func _run() -> void:
	if not _owns_visible_plan() or plan.primary.disabled:
		return
	var uid: String = plan.identity[0]
	var chip_index: int = plan.identity[1]
	var status: Dictionary = game.auto_affix_status(uid, chip_index)
	var error: String
	if status.get("status", "") == "confirm":
		error = game.resume_auto_affix(uid, chip_index)
	elif not busy(status):
		error = game.start_auto_affix(uid, chip_index, plan.targets.duplicate(true))
	if not error.is_empty():
		hud.notify(error)

func refresh(uid: String, chip_index: int, entry: Dictionary, status: Dictionary, quote: Dictionary) -> void:
	if not _owns_visible_plan() or plan.identity != [uid, chip_index, str(entry.get("uid", ""))]:
		return
	var is_chip := chip_index >= 0
	var affixes: Array = entry.get("plugin_affixes" if is_chip else "affixes", [])
	var locks := GameCatalog.valid_lock_indices(entry.get("plugin_locks" if is_chip else "affix_locks", []), affixes.size())
	var matched: Array = status.get("matched", [])
	var active := busy(status)
	for index in range(mini(affixes.size(), plan.rows.size())):
		var row: Dictionary = plan.rows[index]
		var affix: Dictionary = affixes[index]
		var caption := "槽位 %d · %s" % [index + 1, GameCatalog.affix_label(affix, GameCatalog.affix_effect_scale(entry))]
		if index in locks:
			var target: Dictionary = plan.targets.get(index, {})
			var exact := int(target.get("rarity", -1))
			var conflict: bool = not target.is_empty() and (GameCatalog.canonical_affix_id(str(target.get("id", ""))) != GameCatalog.canonical_affix_id(str(affix.get("id", ""))) or (exact >= 0 and exact != GameCatalog.affix_quality(affix)))
			if conflict and not active:
				plan.targets.erase(index)
				row.affix.select(0)
			if index in matched:
				caption += " · 命中已保留"
			elif conflict and active:
				caption += " · 保留与目标冲突"
			else:
				caption += " · 已保留"
		row.label.text = caption
		row.label.add_theme_color_override("font_color", GameCatalog.affix_quality_color(affix))
		row.affix.disabled = active or index in locks
		row.quality.disabled = row.affix.disabled or row.affix.selected <= 0
	_sync_preferences()
	var phase: String = str(status.get("status", ""))
	var fee := next_fee(status) if active else int(quote.get("credits", 0))
	var details := summary(status)
	if fee > 0 and phase in ["", "running", "confirm"]:
		var price: String = "下一次 " + hud._money(fee)
		details = price if details.is_empty() else details + " · " + price
	if details.is_empty():
		details = "至少选择一个目标槽位。"
	plan.progress.text = details
	var risk: String = str(status.get("message", "")) if phase == "stopped" else ""
	if phase == "confirm":
		var pending := PackedStringArray()
		for record: Dictionary in status.get("protected", []):
			var item: Dictionary = record.get("affix", {})
			pending.append("%d 号槽 · %s" % [int(record.get("index", 0)) + 1, GameCatalog.affix_label(item, GameCatalog.affix_effect_scale(entry))])
		risk = "下一次将覆盖\n" + "； ".join(pending) + "\n可关闭此面板，先保留想留下的词条。"
	plan.risk.text = risk
	plan.risk.visible = not risk.is_empty()
	plan.stop.visible = active
	plan.primary.text = "确认继续洗练" if phase == "confirm" else "洗练中" if active else "开始自动洗练"
	plan.primary.disabled = phase == "running" or (not active and plan.targets.is_empty())
	if phase == "confirm" and plan.phase != phase:
		plan.stop.grab_focus()
	plan.phase = phase
