extends PanelContainer
## Shared, non-interactive dossier for item icons, inventory tiles and installed modules.
const Style = preload("res://scripts/lighthouse_ui.gd")
const TYPES := {
	"gun":"枪械", "melee":"近战武器", "equipment":"装具", "ammo":"弹药", "medicine":"医疗",
	"plugin":"科技芯片", "attachment":"武器配件", "collectible":"收集品", "valuable":"收集品",
	"talent_material":"角色成长材料", "protection":"强化材料", "quest":"任务物品",
}
const CHIP_GROUPS := {"armor":"防具", "storage":"背包 / 弹挂", "melee":"近战", "ranged":"远程"}

var owner_hud
var target: Control
var item: Dictionary = {}
var context := ""
var delay := 0.0
var pointer := Vector2.ZERO

func setup(hud) -> void:
	owner_hud = hud
	name = "ItemHoverDetails"
	z_index = 240
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_position_card)
	hide()
	set_process(false)

func bind(control: Control, read_item: Callable, note: String = "") -> void:
	control.mouse_entered.connect(func():
		var entry: Dictionary = read_item.call()
		if not entry.is_empty():
			request(control, entry, note)
	)
	control.mouse_exited.connect(_leave.bind(control))
	control.tree_exiting.connect(_leave.bind(control))

func request(source: Control, entry: Dictionary, note: String = "") -> void:
	if entry.is_empty() or not GameCatalog.items().has(str(entry.get("id",""))) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_leave(source)
		return
	if target == source and item == entry and context == note:
		return
	target = source
	item = entry
	context = note
	delay = 0.18
	hide()
	set_process(true)

func _leave(source: Control) -> void:
	if target == source:
		dismiss()

func dismiss() -> void:
	target = null
	item = {}
	context = ""
	hide()
	set_process(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		dismiss()

func _input(event: InputEvent) -> void:
	if target == null:
		return
	if event is InputEventMouseButton and event.pressed:
		dismiss()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		dismiss()

func _process(delta: float) -> void:
	delay -= delta
	if delay > 0:
		return
	set_process(false)
	if not is_instance_valid(target) or not target.is_visible_in_tree() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dismiss()
		return
	_build_card()
	pointer = get_global_mouse_position()
	reset_size()
	_position_card()
	show()

func _position_card() -> void:
	var bounds := get_viewport_rect()
	var next := pointer + Vector2(18, 23)
	if next.x + size.x > bounds.end.x - 8:
		next.x = pointer.x - size.x - 16
	if next.y + size.y > bounds.end.y - 8:
		next.y = pointer.y - size.y - 15
	global_position = next.clamp(bounds.position + Vector2(8, 8), (bounds.end - size - Vector2(8, 8)).max(bounds.position + Vector2(8, 8)))

func _line(parent: Control, text: String, points: int, tint: Color, id: String = "") -> Label:
	if text.is_empty():
		return null
	var label := Label.new()
	if not id.is_empty():
		label.name = id
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", points)
	label.custom_minimum_size.x = parent.custom_minimum_size.x
	parent.add_child(label)
	return label
	label.size.x = parent.custom_minimum_size.x

func _build_card() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var data: Dictionary = GameCatalog.items()[item.id]
	var kind := str(data.kind)
	var tint := GameCatalog.quality_color(item)
	var style := Style.panel_style(Color(0.056, 0.10, 0.13, 0.91), Color(tint, 0.72), 12)
	style.border_width_left = 3
	style.shadow_color = Color(0.01,0.02,0.03,0.55)
	style.shadow_size = 11
	add_theme_stylebox_override("panel", style)
	var element:=ItemArt.Elemental.element(item)
	if GameCatalog.quality_tier(item) == 6 or not element.is_empty():
		owner_hud._rainbow_frame(self,0,element,GameCatalog.Elemental.stage(item))
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 4)
	body.custom_minimum_size.x = minf(335, get_viewport_rect().size.x - 50)
	add_child(body)
	var level := GameCatalog.progression_level(item) if GameCatalog.enhancement_eligible(item) else 0
	var item_name: String = owner_hud.game.test_lab.sample_item_name(item, str(data.name))
	_line(body, item_name + ("  +%d" % level if level > 0 else ""), 17, tint, "ItemHoverName")
	var type := str(TYPES.get(kind, "物资"))
	if item.id==ExpeditionState.SECURE_CASE_CORE:
		type="扩容材料"
	if kind == "plugin":
		type += " / " + str(CHIP_GROUPS.get(GameCatalog.plugin_group(item), ""))
	if kind == "medicine":
		type = GameCatalog.medicine_title(data)
	var qty := int(item.get("qty",1))
	_line(body, "%s  ·  %s  ·  %s%s" % [type,GameCatalog.quality_name(item),owner_hud.state.item_footprint_label(item),"  ·  ×%d" % qty if qty > 1 else ""], 12, Style.MUTED)
	_line(body, "售价  " + owner_hud._money(GameCatalog.item_value(item)), 13, Style.AMBER)
	if bool(item.get("favorite",false)):
		_line(body, "已收藏锁定", 11, Style.MUTED)
	match kind:
		"medicine":
			_line(body, GameCatalog.medicine_effect_text(data), 14, Style.PAPER, "ItemHoverEffect")
			var duration := "使用 %.1f 秒" % GameCatalog.medicine_use_seconds(item)
			if data.has("duration"):
				duration += "  ·  持续 %d 秒" % roundi(float(data.duration))
			_line(body, duration, 12, Style.MUTED)
		"plugin":
			_line(body, "基础效果  " + GameCatalog.plugin_core_description(item), 13, Style.PAPER, "ItemHoverEffect")
			var chip := item.duplicate(true)
			GameCatalog.normalize_plugin(chip)
			var scale := GameCatalog.affix_effect_scale(chip)
			var affixes: Array = chip.get("plugin_affixes",[])
			for index in affixes.size():
				var affix: Dictionary = affixes[index]
				var locked: bool = index in chip.get("plugin_locks", [])
				var affix_line := _line(body,GameCatalog.affix_label(affix,scale)+("  ·  已锁定" if locked else ""),13,GameCatalog.affix_quality_color(affix))
				owner_hud._highlight_rainbow_affix(affix_line,affix)
			if affixes.is_empty():
				_line(body, "基础芯片 · 可在强化工坊洗练", 12, Style.MUTED)
		"gun", "melee":
			var state: SurvivalState=owner_hud.game.state
			var carried:bool=item.get("uid","") in state.equipped.values() and not str(item.get("uid","")).is_empty()
			var configured:=state.configured_weapon_stats(item) if carried else {}
			var summary := WeaponSummary.tooltip(item,configured).split("\n",false)
			var stat_lines := PackedStringArray()
			for line in summary.slice(2):
				if line.begins_with("芯片"):
					break
				stat_lines.append(line)
			_line(body, "\n".join(stat_lines), 13, Style.PAPER, "ItemHoverEffect")
			if not str(item.get("uid","")).is_empty() and item.get("uid")==state.get_active_weapon().get("uid",""):
				var running:=state.weapon_stats()
				var effects:=PackedStringArray()
				if float(running.get("forge_shot_flat",0))>0:
					effects.append("每发伤害 +%d（整发）"%int(running.forge_shot_flat))
				var base_mag:=int(GameCatalog.weapon_stats(item).magazine)
				if int(running.magazine)>base_mag:
					effects.append("弹匣 %d → %d 发"%[base_mag,int(running.magazine)])
				if float(running.get("forge_element_flat",0))>0:
					var flat:=float(running.forge_element_flat)*(GameCatalog.Elemental.MELEE_DAMAGE_MULTIPLIER if kind=="melee" else 1.0)
					effects.append("对应元素伤害 +%d 点"%roundi(flat))
				if not effects.is_empty():
					_line(body,"穿戴生效  ·  "+"  /  ".join(effects),12,Style.AMBER)
		"ammo":
			var stats := GameCatalog.ammo_stats(GameCatalog.quality_tier(item),str(item.id))
			_line(body, "威力 ×%.2f  ·  穿甲 %.0f 点\n%s" % [stats.damage_mult,float(stats.penetration),str(data.get("desc",""))], 13, Style.PAPER, "ItemHoverEffect")
		"equipment":
			var effect: String = owner_hud.item_description(item,data)
			if data.get("slot","") in ["backpack","rig"]:
				var storage := GameCatalog.storage_summary(item)
				effect += "\n携行容量 %d 格  ·  %d×%d" % [storage.cells, storage.actual.x, storage.actual.y]
				var armor_points := GameCatalog.armor_points(item)
				if armor_points>0.0:effect += "\n护甲 +%.1f 点"%armor_points
			_line(body, effect, 13, Style.PAPER, "ItemHoverEffect")
		"collectible", "valuable":
			_line(body, "成功带出后可出售或入库。\n" + str(data.get("desc","")), 13, Style.PAPER, "ItemHoverEffect")
		_:
			_line(body, str(data.get("desc","")), 13, Style.PAPER, "ItemHoverEffect")
	var set_note:String=owner_hud.forge_set_summary(data)
	if not set_note.is_empty():
		_line(body,set_note,12,GameCatalog.ForgeGear.REGIONS[data.forge_region].tint,"ItemHoverSet")
	elif data.has("forge_region"):
		var family:Dictionary=GameCatalog.ForgeGear.REGIONS[data.forge_region]
		_line(body,"地区铭刻  ·  "+str(family.name),12,family.tint)
	var resonance: String = owner_hud.elemental_affix_summary(item)
	if not resonance.is_empty():_line(body,resonance,12,Style.AMBER,"ItemHoverResonance")
	if kind != "plugin":
		for affix in item.get("affixes", []):
			var affix_line := _line(body,GameCatalog.affix_label(affix,GameCatalog.affix_effect_scale(item)),12,GameCatalog.affix_quality_color(affix))
			owner_hud._highlight_rainbow_affix(affix_line,affix)
	_line(body, context, 11, Style.MUTED)
