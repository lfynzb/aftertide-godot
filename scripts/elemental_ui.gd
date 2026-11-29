extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const Elements = preload("res://scripts/elemental.gd")
const Skins = preload("res://scripts/skins.gd")
const SCENE_DIRECTORY := "res://assets/ui/aftertide/attunement/"
const PANEL := Color("172a2bf5")
const PANEL_INSET := Color("101c1ddc")
const RULE := Color("45625b")
const EFFECT_NAMES := {"fire":"燃烧","frost":"减速","thunder":"电弧","gale":"击退","dark":"击杀爆炸"}

static var hero_shade: GradientTexture2D

var selected_uid := ""
var selected_element := "fire"
var preview_rank := 0
var list_scroll := 0
var weapon_scroll: ScrollContainer
var page_scroll: ScrollContainer
var page_offset := 0
var awakening: Dictionary = {}

func reset() -> void:
	selected_uid = ""
	selected_element = "fire"
	preview_rank = 0
	list_scroll = 0
	weapon_scroll = null
	page_scroll = null
	page_offset = 0
	awakening.clear()

func render(parent: Control, hud) -> void:
	var available: Vector2 = hud._workspace_content_size()
	var compact := available.x < 1120.0 or available.y < 660.0
	var narrow := available.x < 820.0 or available.y < 490.0
	var inset := 12 if compact else 22
	var stage := Control.new()
	stage.name = "ElementalStage"
	stage.clip_contents = true
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(stage)
	var path := SCENE_DIRECTORY + selected_element + ".jpg"
	var background := HarborUI.scene(stage, true, .5, path)
	background.name = "ElementalBackground"
	background.modulate = Color("bbc0bf")
	var shade := ColorRect.new()
	shade.color = Color("101a1d62")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge, inset)
	stage.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body: VBoxContainer = hud._vbox(margin, 8 if compact else 14)
	var title: HBoxContainer = hud._hbox(body, 14)
	title.add_child(HarborUI.heading(hud._label("元素觉醒", 27 if compact else 34, HarborUI.PAPER)))
	var title_rule := Control.new()
	title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(title_rule)
	var title_line := _line(title_rule, Color("967e665f"), Vector2(1, 1))
	title_line.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	var weapons := _eligible_weapons(hud)
	if not weapons.has(selected_uid):
		selected_uid = str(weapons.keys()[0]) if not weapons.is_empty() else ""
		preview_rank = 0
		list_scroll = 0
	var chosen: Dictionary = weapons.get(selected_uid, {})
	var quote: Dictionary = hud.game.elemental_quote(selected_uid, selected_element)
	var current_stage := int(quote.current_stage) if quote.current == selected_element else 0
	var shown := preview_rank if Elements.STAGES.has(preview_rank) else mini(int(quote.target_stage), Elements.STAGES.size())

	var content: BoxContainer
	if narrow:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(scroll)
		page_scroll = scroll
		scroll.set_deferred("scroll_vertical", page_offset)
		content = hud._vbox(scroll, 8)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		page_scroll = null
		content = hud._hbox(body, 9 if compact else 12)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.name = "ElementalColumns"

	_weapon_list(content, hud, weapons, available.x, compact, narrow)
	var center: VBoxContainer = hud._vbox(content, 8 if compact else 11)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cards: HBoxContainer = hud._hbox(center, 5 if compact else 7)
	for id: String in Elements.ELEMENTS:
		_core_card(cards, hud, id, compact)
	_weapon_preview(center, hud, chosen, quote, shown, path, compact)
	_timeline(center, hud, shown, current_stage, compact)
	_details(content, hud, chosen, quote, shown, available.x, compact, narrow)

func _eligible_weapons(hud) -> Dictionary:
	var weapons: Dictionary = {}
	var state: SurvivalState = hud.state
	for place in ["主武器", "副武器"]:
		var slot := "weapon" if place == "主武器" else "secondary"
		var weapon: Dictionary = state.get_equipped(slot)
		if _is_eligible(weapon, state):
			weapons[str(weapon.uid)] = {"item":weapon,"place":place}
	for place in ["随身", "仓库"]:
		var inventory: Array = state.inventory if place == "随身" else hud.game.expedition.warehouse
		for item: Dictionary in inventory:
			if _is_eligible(item, state) and not weapons.has(str(item.uid)):
				weapons[str(item.uid)] = {"item":item,"place":place}
	return weapons

func _is_eligible(item: Dictionary, state: SurvivalState) -> bool:
	return GameCatalog.progression_level(item) == 100 and state.catalog.get(item.get("id", ""), {}).get("kind", "") in ["gun", "melee"]

func _style(fill: Color, edge: Color, inset: int = 0, radius: int = 8) -> StyleBoxFlat:
	return HarborUI.round_edges(HarborUI.panel_style(fill, edge, inset), radius)

func _plate(parent: Control, fill: Color, edge: Color, padding: int) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", _style(fill, edge, padding))
	parent.add_child(plate)
	return plate

func _line(parent: Control, color: Color, minimum: Vector2 = Vector2(0, 1)) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = minimum
	parent.add_child(line)
	return line

func _picture(hud, item: Dictionary, minimum: Vector2) -> GameHUD.ItemIcon:
	var icon := GameHUD.ItemIcon.new()
	icon.setup(hud.state, hud.game)
	icon.entry = item
	icon.show_quality_frame = false
	icon.custom_minimum_size = minimum
	return icon

func _gem(hud, element: String, minimum: Vector2) -> GameHUD.ItemIcon:
	return _picture(hud, {"id":Elements.ELEMENTS[element].core,"rarity":Elements.CORE_RARITY,"qty":1}, minimum)

func _status(item: Dictionary) -> String:
	var id := str(item.get("element", ""))
	var rank := Elements.stage(item)
	return Elements.stage_name(rank) + str(Elements.ELEMENTS[id].name) if rank > 0 else "未觉醒"

func _skin_name(item: Dictionary) -> String:
	var skin = item.get("weapon_skin", {})
	if not skin is Dictionary or skin.is_empty():return ""
	var series: Dictionary = Skins.series_defs().get(str(skin.get("series", "")), {})
	return str(series.get("variants", {}).get(str(skin.get("variant", "")), {}).get("name", ""))

func _weapon_list(parent: Control, hud, weapons: Dictionary, width: float, compact: bool, narrow: bool) -> void:
	var pad := 9 if compact else 14
	var plate := _plate(parent, PANEL, RULE, pad)
	plate.name = "ElementalArmory"
	if not narrow:plate.custom_minimum_size.x = clampf(width * .17, 155.0, 286.0)
	var body: VBoxContainer = hud._vbox(plate, 8)
	var heading: HBoxContainer = hud._hbox(body, 5)
	var caption: Label = hud._label("可觉醒武器", 15 if compact else 18, HarborUI.PAPER)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(caption)
	heading.add_child(hud._label("+100", 12 if compact else 14, HarborUI.MUTED))
	_line(body, RULE.darkened(.20))
	var scroll := ScrollContainer.new()
	scroll.name = "ElementalWeaponList"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	weapon_scroll = scroll
	if narrow:scroll.custom_minimum_size.y = 246.0 if not weapons.is_empty() else 42.0
	var choices: VBoxContainer = hud._vbox(scroll, 7)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if weapons.is_empty():
		choices.add_child(hud._paragraph("将枪械或近战武器强化至 +100 后，可在这里进行元素觉醒。", 13, HarborUI.MUTED))
		return
	var tint: Color = Elements.ELEMENTS[selected_element].color
	for uid: String in weapons:
		var entry: Dictionary = weapons[uid]
		var item: Dictionary = entry.item
		var item_name := str(hud.state.catalog[item.id].name)
		var pick := HarborUI.button(hud, "", _select_weapon.bind(uid, hud))
		pick.name = "ElementalGun_" + uid
		pick.accessibility_name = "%s +100，%s，%s" % [item_name, entry.place, _status(item)]
		pick.custom_minimum_size.y = 80 if compact else 94
		var selected := uid == selected_uid
		var box := _style(PANEL_INSET.lerp(tint, .11 if selected else .02), tint if selected else RULE, 0, 6)
		if selected:box.border_width_left = 3
		pick.add_theme_stylebox_override("normal", box)
		pick.add_theme_stylebox_override("hover", _style(PANEL.lerp(tint, .10), tint, 0, 6))
		pick.add_theme_stylebox_override("pressed", box)
		choices.add_child(pick)
		var card := MarginContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pick.add_child(card)
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_theme_constant_override("margin_left", 9)
		card.add_theme_constant_override("margin_right", 9)
		var labels: VBoxContainer = hud._vbox(card, 1)
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := _picture(hud, item, Vector2(0, 31 if compact else 38))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		labels.add_child(icon)
		var name: Label = hud._label(item_name, 13 if compact else 15, HarborUI.PAPER)
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		labels.add_child(name)
		var subtitle: Label = hud._label("%s · %s" % [entry.place, _status(item)], 11 if compact else 12, HarborUI.MUTED)
		subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		labels.add_child(subtitle)
		HarborUI.animate_choice(pick, "visual", 1.025)
	scroll.set_deferred("scroll_vertical", list_scroll)

func _select_weapon(uid: String, hud) -> void:
	var weapon: Dictionary = hud.game.expedition._find(hud.state, uid)
	if Elements.stage(weapon) > 0:selected_element = str(weapon.element)
	selected_uid = uid
	_preview(0, hud)

func _select_element(id: String, hud) -> void:
	selected_element = id
	_preview(0, hud)

func _core_card(parent: HBoxContainer, hud, id: String, compact: bool) -> void:
	var definition: Dictionary = Elements.ELEMENTS[id]
	var tint: Color = definition.color
	var selected := id == selected_element
	var pick := HarborUI.button(hud, "", _select_element.bind(id, hud))
	pick.name = "ElementChoice_" + id
	pick.custom_minimum_size = Vector2(40, 44 if compact else 58)
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.accessibility_name = str(definition.name) + "元素"
	pick.tooltip_text = str(definition.description)
	var normal := _style(PANEL.lerp(tint, .17 if selected else .025), tint if selected else RULE, 0, 6)
	if selected:normal.border_width_bottom = 3
	pick.add_theme_stylebox_override("normal", normal)
	pick.add_theme_stylebox_override("hover", _style(PANEL.lerp(tint, .13), tint, 0, 6))
	pick.add_theme_stylebox_override("pressed", normal)
	parent.add_child(pick)
	var body: HBoxContainer = hud._hbox(pick, 2 if compact else 5)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_gem(hud, id, Vector2(18,28) if compact else Vector2(27,37)))
	body.add_child(hud._label(str(definition.name), 12 if compact else 15, tint if selected else HarborUI.PAPER))
	HarborUI.animate_choice(pick, "visual", 1.035)

func _weapon_preview(parent: Control, hud, chosen: Dictionary, quote: Dictionary, shown: int, path: String, compact: bool) -> void:
	var tint: Color = Elements.ELEMENTS[selected_element].color
	var frame := Panel.new()
	frame.name = "ElementalPreview"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size.y = 270 if compact else 334
	frame.clip_contents = true
	parent.add_child(frame)
	HarborUI.scene(frame, false, .5, path)
	if hero_shade == null:
		hero_shade = GradientTexture2D.new()
		hero_shade.width = 16
		hero_shade.height = 256
		hero_shade.fill_to = Vector2.DOWN
		hero_shade.gradient = Gradient.new()
		hero_shade.gradient.offsets = PackedFloat32Array([0.0, .34, .65, 1.0])
		hero_shade.gradient.colors = PackedColorArray([Color("0c161be8"), Color("111a1f8a"), Color("171c1d27"), Color("111b1ce2")])
	var falloff := TextureRect.new()
	falloff.texture = hero_shade
	falloff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	falloff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(falloff)
	falloff.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scene := RitualEtching.new()
	scene.accent = tint
	scene.has_weapon = not chosen.is_empty()
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var equipped := not chosen.is_empty()
	var gemstone := _gem(hud, selected_element, Vector2.ZERO)
	gemstone.name = "ElementalGemHero"
	frame.add_child(gemstone)
	var normal_gem := Vector2(38, 68) if compact else Vector2(48, 83)
	var large_gem := Vector2(54, 84) if compact else Vector2(70, 112)
	_place_art(gemstone, Vector2(.5, .80 if equipped else .62), normal_gem if equipped else large_gem)
	if equipped:
		var weapon := _picture(hud, chosen.item.merged({"element":selected_element,"element_stage":shown}, true), Vector2.ZERO)
		weapon.name = "ElementalWeaponIcon"
		weapon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		frame.add_child(weapon)
		_place_art(weapon, Vector2(.5, .48), Vector2.ZERO, .86)
		weapon.rotation_degrees = -7.0
		if awakening.get("uid") == selected_uid and awakening.get("element") == quote.current and int(awakening.get("rank", 0)) == int(quote.current_stage):
			awakening.clear()
			var pulse := AwakeningPulse.new()
			pulse.name = "ElementalAwakeningPulse"
			pulse.accent = tint
			pulse.rank = int(quote.current_stage)
			frame.add_child(pulse)
			pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var trim := Panel.new()
	var border := _style(Color.TRANSPARENT, tint.darkened(.42))
	trim.add_theme_stylebox_override("panel", border)
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(trim)
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top"]:
		margin.add_theme_constant_override("margin_" + edge, 13 if compact else 21)
	frame.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var head: HBoxContainer = hud._hbox(margin, 7)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy: VBoxContainer = hud._vbox(head, 3)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label: Label = HarborUI.heading(hud._label("待选择武器" if chosen.is_empty() else str(hud.state.catalog[chosen.item.id].name) + " +100", 21 if compact else 30, HarborUI.PAPER))
	label.name = "ElementalWeaponTitle"
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(label)
	var subtext := "选择元素和阶位可查看效果"
	if not chosen.is_empty():
		var skin := _skin_name(chosen.item)
		subtext = ("当前 " + _status(chosen.item)) if skin.is_empty() else skin + " · 当前 " + _status(chosen.item)
	var status: Label = hud._label(subtext, 12 if compact else 14, HarborUI.MUTED)
	status.name = "ElementalCurrent"
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(status)
	if not chosen.is_empty():
		var mark := _plate(head, PANEL_INSET, tint.darkened(.30), 4 if compact else 6)
		mark.custom_minimum_size.x = 43 if compact else 55
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rank: VBoxContainer = hud._vbox(mark, 0)
		rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rune: Label = HarborUI.heading(hud._label(Elements.STAGES[shown].mark, 21 if compact else 27, tint))
		rune.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank.add_child(rune)
		var caption: Label = hud._label("当前" if quote.current == selected_element and shown == int(quote.current_stage) else "预览", 10 if compact else 11, HarborUI.PAPER)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank.add_child(caption)

func _place_art(art: Control, center: Vector2, dimensions: Vector2, relative_width: float = 0.0) -> void:
	var frame: Control = art.get_parent()
	var place := func():
		var extent := dimensions
		if relative_width > 0.0:
			extent = Vector2(frame.size.x * relative_width, frame.size.y * .48)
		else:
			extent *= clampf(frame.size.y / 350.0, .76, 1.12)
		art.size = extent
		art.position = frame.size * center - extent * .5
		art.pivot_offset = extent * .5
	frame.resized.connect(place)
	place.call()

func _timeline(parent: Control, hud, shown: int, installed: int, compact: bool) -> void:
	var tint: Color = Elements.ELEMENTS[selected_element].color
	var plate := _plate(parent, PANEL, RULE, 8 if compact else 11)
	var body: VBoxContainer = hud._vbox(plate, 4)
	body.add_child(hud._label("觉醒阶位", 12 if compact else 14, HarborUI.MUTED))
	var track := Control.new()
	track.name = "ElementalStageProgress"
	var badge_size := 26 if compact else 34
	track.custom_minimum_size.y = badge_size + (20 if compact else 23)
	body.add_child(track)
	var rule := _line(track, RULE)
	rule.anchor_left = .10
	rule.anchor_right = .90
	rule.offset_top = badge_size * .5
	rule.offset_bottom = rule.offset_top + 1.0
	var steps: HBoxContainer = hud._hbox(track, 0)
	steps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for rank: int in Elements.STAGES:
		var definition: Dictionary = Elements.STAGES[rank]
		var caption := "当前" if rank == installed else "已达成" if rank < installed else "%d 枚" % int(definition.cores)
		var step := HarborUI.button(hud, "", _preview.bind(rank, hud))
		step.name = "ElementalStage_%d" % rank
		step.flat = true
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		step.accessibility_name = "预览%s，%s" % [definition.name, caption]
		step.tooltip_text = Elements.description(selected_element, rank) + "\n元素伤害不暴击，近战元素伤害按 60% 结算。"
		steps.add_child(step)
		var contents: VBoxContainer = hud._vbox(step, 3 if compact else 4)
		contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var badge := _plate(contents, tint if rank == shown else PANEL, tint if rank <= installed or rank == shown else RULE, 1)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		badge.custom_minimum_size = Vector2(badge_size,badge_size)
		var glyph: Label = HarborUI.heading(hud._label(str(definition.mark), 16 if compact else 20, HarborUI.INK if rank == shown else tint if rank < installed else HarborUI.PAPER))
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(glyph)
		var detail: Label = hud._label(caption, 10 if compact else 11, tint if rank == shown else HarborUI.MUTED)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		contents.add_child(detail)
		HarborUI.animate_choice(step, "visual", 1.04)

func _details(parent: Control, hud, chosen: Dictionary, quote: Dictionary, shown: int, width: float, compact: bool, narrow: bool) -> void:
	var definition: Dictionary = Elements.ELEMENTS[selected_element]
	var tint: Color = definition.color
	var plate := _plate(parent, PANEL, RULE, 10 if compact else 16)
	plate.name = "ElementalDetails"
	if not narrow:plate.custom_minimum_size.x = clampf(width * .224, 205, 365)
	var body: VBoxContainer = hud._vbox(plate, 7 if compact else 11)
	body.add_child(hud._label("觉醒详情", 16 if compact else 18, HarborUI.PAPER))
	var current := int(quote.current_stage)
	var before := _status(chosen.get("item", {}))
	if chosen.is_empty():before = "—"
	var compare := _plate(body, Color("243731"), RULE, 6 if compact else 8)
	var pair: HBoxContainer = hud._hbox(compare, 3 if compact else 5)
	var old: Label = hud._label(before, 12 if compact else 14, HarborUI.PAPER)
	old.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	old.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pair.add_child(old)
	pair.add_child(hud._label("→", 15, HarborUI.MUTED))
	var target: Label = hud._label(Elements.stage_name(shown) + str(definition.name), 12 if compact else 14, tint)
	target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pair.add_child(target)
	var replacing: bool = current > 0 and quote.current != selected_element
	_metric(body, hud, "ElementalConversion", "伤害转化比例" if replacing else "转为%s伤害" % definition.name, Elements.conversion(current), Elements.conversion(shown), "", tint, compact)
	_metric(body, hud, "ElementalBonus", "附加元素伤害" if replacing else "附加%s伤害" % definition.name, Elements.bonus(current), Elements.bonus(shown), "+", tint, compact)
	body.add_child(hud._label(str(EFFECT_NAMES[selected_element]), 12 if compact else 14, HarborUI.PAPER))
	var effect: Label = hud._paragraph(str(definition.description), 12 if compact else 14, HarborUI.MUTED)
	effect.name = "ElementalEffect"
	effect.tooltip_text = Elements.description(selected_element, shown) + "\n元素伤害不暴击，近战元素伤害按 60% 结算。"
	effect.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(effect)
	if not narrow:
		var spring := Control.new()
		spring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(spring)
	var owned := int(quote.owned)
	var at_max := int(quote.target_stage) > Elements.STAGES.size()
	var cost := int(Elements.STAGES[shown].cores)
	var wallet := _plate(body, PANEL_INSET, RULE, 5 if compact else 7)
	var materials: HBoxContainer = hud._hbox(wallet, 4)
	materials.add_child(_gem(hud, selected_element, Vector2(18, 22) if compact else Vector2(21, 29)))
	var core_label: Label = hud._label(str(definition.name) + "核心", 12 if compact else 14, HarborUI.PAPER)
	core_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	materials.add_child(core_label)
	var stock: Label = HarborUI.heading(hud._label("%d 枚" % owned if at_max else "%d / %d" % [owned, cost], 16 if compact else 20, HarborUI.PAPER if at_max or owned >= cost else Color("e8ac98")))
	stock.name = "ElementCoreCount_" + selected_element
	materials.add_child(stock)
	if not at_max:
		var source:=HarborUI.button(hud,"钉选核心来源 →",hud.base_ui.trace_workshop_source.bind(selected_element))
		source.name="TraceCoreSource"
		body.add_child(source)
	var action := "一阶觉醒"
	var text := "将消耗 %d 枚核心" % cost
	var is_current: bool = quote.current == selected_element and current > 0
	if is_current:action = "升至" + Elements.stage_name(int(quote.target_stage))
	elif current > 0:
		action = "更换元素"
		text = "更换后从一阶开始"
	if owned < cost:text = "还差 %d 枚核心" % (cost - owned)
	if chosen.is_empty():
		action = "选择武器后觉醒"
		text = "需要一把 +100 武器"
	elif at_max:
		action = "当前已满阶"
		text = ""
	elif shown != int(quote.target_stage):
		action = "已达成" if is_current and shown <= current else "逐阶觉醒"
		text = "下一步可升至" + Elements.stage_name(int(quote.target_stage))
	var submit := HarborUI.button(hud, action, _open_confirmation.bind(hud), true)
	submit.name = "ElementalSubmit"
	submit.disabled = chosen.is_empty() or not bool(quote.ok) or shown != int(quote.target_stage)
	submit.custom_minimum_size.y = 36 if compact else 42
	submit.add_theme_stylebox_override("normal", _style(tint, tint.lightened(.23), 4, 6))
	submit.add_theme_stylebox_override("hover", _style(tint.lightened(.13), tint.lightened(.32), 4, 6))
	submit.add_theme_stylebox_override("pressed", _style(tint.darkened(.13), tint, 4, 6))
	body.add_child(submit)
	var note: Label = hud._paragraph(text, 11 if compact else 12, HarborUI.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(note)

func _metric(parent: Control, hud, key: String, caption: String, before: float, after: float, prefix: String, tint: Color, compact: bool) -> void:
	var section: VBoxContainer = hud._vbox(parent, 1 if compact else 3)
	section.add_child(hud._label(caption, 11 if compact else 13, HarborUI.MUTED))
	var values: HBoxContainer = hud._hbox(section, 4)
	if not is_equal_approx(before, after):
		var previous: Label = HarborUI.heading(hud._label("%s%d%% →" % [prefix, roundi(before * 100.0)], 13 if compact else 15, HarborUI.MUTED))
		previous.name = key + "Before"
		values.add_child(previous)
	var next: Label = HarborUI.heading(hud._label("%s%d%%" % [prefix, roundi(after * 100.0)], 22 if compact else 26, tint))
	next.name = key + "After"
	values.add_child(next)
	_line(section, RULE.darkened(.25))

func _preview(rank: int, hud) -> void:
	if is_instance_valid(weapon_scroll):list_scroll = weapon_scroll.scroll_vertical
	if is_instance_valid(page_scroll):page_offset = page_scroll.scroll_vertical
	preview_rank = rank
	hud.rebuild_current_panel()

func _open_confirmation(hud)->void:
	var uid:=selected_uid
	var id:=selected_element
	var quote:Dictionary=hud.game.elemental_quote(uid,id)
	if not bool(quote.ok):
		hud.notify(str(quote.message))
		hud.rebuild_current_panel()
		return
	if preview_rank > 0 and preview_rank != int(quote.target_stage):return
	var item:Dictionary=hud.game.expedition._find(hud.state,uid)
	if item.is_empty():return
	var definition:Dictionary=Elements.ELEMENTS[id]
	var sheet:Dictionary=hud.base_ui._order_sheet("ElementalConfirmation","确认元素觉醒",390,false)
	if sheet.is_empty():return
	var content:VBoxContainer=sheet.content
	var close:Callable=sheet.close
	var name:=str(hud.state.catalog[item.id].name)
	content.add_child(hud._label(name+"  +100",19,HarborUI.PAPER))
	content.add_child(hud._paragraph("消耗 %d 枚%s核心，赋予%s%s。"%[int(quote.cost),definition.name,Elements.stage_name(quote.target_stage),definition.name],15,Color(definition.color)))
	var current:=str(quote.get("current",""))
	if Elements.ELEMENTS.has(current) and current!=id:
		content.add_child(hud._paragraph("现有的%s%s效果将被替换。"%[Elements.stage_name(quote.current_stage),Elements.ELEMENTS[current].name],14,HarborUI.MUTED))
	var row:HBoxContainer=hud._hbox(content,8)
	var cancel:Button=HarborUI.button(hud,"取消",close)
	cancel.name="ElementalCancel"
	row.add_child(cancel)
	var confirm:Button=HarborUI.button(hud,"确认消耗",func():
		close.call()
		var latest: Dictionary = hud.game.elemental_quote(uid, id)
		if not bool(latest.ok) or latest.target_stage != quote.target_stage or latest.current != quote.current:
			hud.notify("觉醒条件已变化，请重新确认。")
			hud.rebuild_current_panel()
			return
		preview_rank=0
		awakening={"uid":uid,"element":id,"rank":quote.target_stage}
		if not hud.game.empower_weapon(uid,id):
			awakening.clear()
			hud.rebuild_current_panel(),true)
	confirm.name="ElementalConfirm"
	confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(confirm)
	cancel.grab_focus()

class RitualEtching extends Control:
	var accent: Color
	var has_weapon := false

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var center := size * Vector2(.5, .54)
		var radius := minf(size.x * .29, size.y * .34)
		if radius <= 0.0:return
		for layer in range(5, 0, -1):
			var halo := radius * (.48 + float(layer) * .14)
			draw_circle(center, halo, Color(accent, .018), true, -1.0, true)
		var trace := Color(accent, .42)
		draw_arc(center, radius, 0.0, TAU, 90, trace, 1.2, true)
		draw_arc(center, radius * .84, 0.0, TAU, 76, Color(accent, .22), 1.0, true)
		for index in 48:
			var angle := float(index) * TAU / 48.0
			var axis := Vector2.from_angle(angle)
			var length := 5.0 if index % 6 == 0 else 2.0
			draw_line(center + axis * (radius * .84 - length), center + axis * (radius * .84 + length), Color(accent, .31), 1.0, true)
			draw_arc(center, radius * .68, angle, angle + .075, 2, Color(accent, .30), 1.0, true)
		for index in 22:
			var point := size * Vector2(.14 + fposmod(float(index) * .371, .70), .24 + fposmod(float(index) * .133, .57))
			var brightness := .18 + float(index % 5) * .09
			draw_circle(point, 1.20 if index % 6 == 0 else .65, Color(accent, brightness), true, -1.0, true)
		var base := size * Vector2(.5, .89 if has_weapon else .76)
		draw_set_transform(base, 0.0, Vector2(1.0, .23))
		var footprint := minf(size.x * .12, radius * .46)
		for layer in range(5, 0, -1):
			draw_circle(Vector2.ZERO, footprint * float(layer) / 5.0, Color(accent, .047), true, -1.0, true)
		draw_arc(Vector2.ZERO, footprint, 0.0, TAU, 50, Color(accent, .55), 1.45, true)
		draw_set_transform(Vector2.ZERO)

class AwakeningPulse extends Control:
	var accent:Color
	var rank:=1
	var elapsed:=0.0
	const DURATION := .82

	func _ready()->void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		z_index=3

	func _process(delta:float)->void:
		elapsed+=delta
		if elapsed>=DURATION:queue_free()
		else:queue_redraw()

	func _draw()->void:
		var progress:=clampf(elapsed/DURATION,0.0,1.0)
		var center:=size*.5
		var glow:=Color(accent, (1.0-progress)*.77)
		var radius:=maxf(4.0,minf(size.y*.65,size.x*.35)*ease(progress,.46))
		draw_circle(center,radius,Color(glow,glow.a*.13),true,-1.0,true)
		draw_arc(center,radius,-PI/4,TAU-PI/4,44,glow,1.8+float(rank)*.28,true)
		draw_arc(center,radius*.77,progress*PI,progress*PI+PI*1.30,29,Color(glow,glow.a*.58),1.2,true)
		for index in 4+rank*2:
			var axis:=Vector2.from_angle(float(index)*TAU/(4+rank*2)+rank*.19)
			var tip:=center+axis*radius*(1.05+.17*sin(float(index)*2.1))
			draw_line(tip-axis*(4.0+rank*.8),tip,glow,1.3,true)
