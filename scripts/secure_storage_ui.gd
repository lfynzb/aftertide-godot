extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const CaseAtlas = preload("res://assets/world_lighthouse/containers.png")

class CaseDiagram extends Control:
	var current := Vector2i.ZERO
	var next := Vector2i.ZERO

	func _draw() -> void:
		var maximum: Vector2i = SurvivalState.SECURE_CASE_SIZES.back()
		var cell := floorf(minf(size.x / maximum.x, size.y / maximum.y))
		var start := (size - Vector2(maximum) * cell) / 2.0
		for y in maximum.y:
			for x in maximum.x:
				var fill := Color("15232b")
				var outline := Color("293c45")
				if x < current.x and y < current.y:
					fill = Color("304d50")
					outline = Color("79a89e")
				elif x < next.x and y < next.y:
					fill = Color("44382b")
					outline = HarborUI.BRASS
				var rect := Rect2(start + Vector2(x, y) * cell + Vector2.ONE, Vector2.ONE * (cell - 2.0))
				draw_rect(rect, fill)
				draw_rect(rect, outline, false)

static func render(parent: Control, hud) -> void:
	var state: SurvivalState = hud.state
	var dimensions := state.secure_grid_size()
	var last_level := SurvivalState.SECURE_CASE_SIZES.size() - 1
	var level := state.secure_case_level
	var at_limit := level == last_level
	var next_dimensions: Vector2i = SurvivalState.SECURE_CASE_SIZES[mini(level + 1, last_level)]

	var stage := Control.new()
	stage.name = "SecureStorageStage"
	stage.clip_contents = true
	stage.custom_minimum_size.y = 430
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(stage)
	HarborUI.scene(stage, true, 0.55, HarborUI.DESK_ART)

	var inset := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + edge, 16)
	stage.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body: VBoxContainer = hud._vbox(inset, 12)
	body.add_child(HarborUI.heading(hud._label("保险箱", 28, HarborUI.PAPER)))

	var columns: HBoxContainer = hud._hbox(body, 16)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var display := PanelContainer.new()
	display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display.size_flags_stretch_ratio = 1.20
	display.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("14252d", 0.67), Color("637577", 0.64), 12))
	columns.add_child(display)
	var showcase: VBoxContainer = hud._vbox(display, 12)
	var illustration := TextureRect.new()
	var image := AtlasTexture.new()
	image.atlas = CaseAtlas
	var sprite_size := Vector2(CaseAtlas.get_size()) / Vector2(4, 3)
	image.region = Rect2(Vector2.ONE * 3.0, sprite_size - Vector2.ONE * 6.0)
	illustration.texture = image
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	illustration.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	illustration.size_flags_vertical = Control.SIZE_EXPAND_FILL
	showcase.add_child(illustration)
	var tiers := HFlowContainer.new()
	showcase.add_child(tiers)
	for index in SurvivalState.SECURE_CASE_SIZES.size():
		var tier_dimensions: Vector2i = SurvivalState.SECURE_CASE_SIZES[index]
		var badge := PanelContainer.new()
		badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tint := HarborUI.AMBER if index == level else HarborUI.LINE
		badge.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("1a2c32"), tint, 6, index == level))
		tiers.add_child(badge)
		var label: Label = hud._label("%d × %d" % [tier_dimensions.x, tier_dimensions.y], 14, HarborUI.PAPER if index <= level else HarborUI.MUTED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_child(label)

	var notes := PanelContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.custom_minimum_size.x = 255.0
	notes.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("152730", 0.92), HarborUI.BRASS, 14))
	columns.add_child(notes)
	var details: VBoxContainer = hud._vbox(notes, 10)
	var summary: HBoxContainer = hud._hbox(details, 16)
	var diagram := CaseDiagram.new()
	diagram.name = "SecureStorageDiagram"
	diagram.current = dimensions
	diagram.next = next_dimensions
	diagram.custom_minimum_size = Vector2(114, 114)
	summary.add_child(diagram)
	var measurement: VBoxContainer = hud._vbox(summary, 5)
	measurement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	measurement.alignment = BoxContainer.ALIGNMENT_CENTER
	measurement.add_child(HarborUI.heading(hud._label("保险箱 Lv.%d" % level, 24, HarborUI.PAPER)))
	var capacity: Label = hud._label("%d 列 × %d 行  ·  %d 格" % [dimensions.x, dimensions.y, dimensions.x * dimensions.y], 15, Color("91cbb9"))
	capacity.name = "SecureStorageCapacity"
	measurement.add_child(capacity)
	var forecast := "已达最大容量" if at_limit else "下一级  %d × %d  ·  %d 格" % [next_dimensions.x, next_dimensions.y, next_dimensions.x * next_dimensions.y]
	measurement.add_child(hud._label(forecast, 14, HarborUI.AMBER))
	details.add_child(hud._paragraph("撤离失败仍会保留箱内物资。自动整理优先保护售价最高且放得下的物品。", 14, HarborUI.PAPER))
	details.add_child(HSeparator.new())
	var uses_lock := dimensions.x>=5 and dimensions.y>=5
	var required_amount := (2 if dimensions==Vector2i(5,5) else 3) if uses_lock else 1
	var material_name := "深舱锁芯" if uses_lock else "保险箱扩展核心"
	var owned: int = hud.game.expedition.forge_locks if uses_lock else hud.game.expedition.material_count(state, ExpeditionState.SECURE_CASE_CORE)
	if not at_limit:
		var material: HBoxContainer = hud._hbox(details, 8)
		if not uses_lock:
			var core_id := ExpeditionState.SECURE_CASE_CORE
			var icon := GameHUD.ItemIcon.new()
			icon.setup(state, hud.game)
			icon.entry = {"id": core_id, "rarity": state.catalog[core_id].rarity, "qty": 1}
			icon.custom_minimum_size = Vector2(48, 48)
			material.add_child(icon)
		var requirements: VBoxContainer = hud._vbox(material, 2)
		requirements.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var required: Label = hud._label("%s  %d / %d" % [material_name, owned,required_amount], 16, HarborUI.PAPER if owned >= required_amount else HarborUI.MUTED)
		required.name = "SecureStorageMaterials"
		requirements.add_child(required)
		requirements.add_child(hud._paragraph("每个战区首次完成十章奖励 1 枚。5×6 消耗 2 枚，6×6 再消耗 3 枚。" if uses_lock else "战区首领掉落，随身和仓库中的核心都可使用。", 13, HarborUI.MUTED))
	if uses_lock and not at_limit:
		details.add_child(HarborUI.button(hud,"查看地区任务",hud.base_ui.navigate.bind("forge_tasks")))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(spacer)
	var upgrade := HarborUI.button(hud, "已扩容至上限" if at_limit else "消耗 %d 枚%s扩容"%[required_amount,material_name], hud.game.upgrade_secure_case, true)
	upgrade.name = "SecureStorageUpgrade"
	upgrade.disabled = at_limit or owned < required_amount
	details.add_child(upgrade)
