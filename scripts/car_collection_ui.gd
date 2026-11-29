extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const RacingMode := preload("res://scripts/racing_mode.gd")
const RacingSpecs := preload("res://scripts/racing_car_specs.gd")
const RacingCourse := preload("res://scripts/racing_course.gd")
const RacingSim := preload("res://scripts/racing_sim.gd")
const QUALITY_FILTERS := [["全部", -1], ["金色", 4], ["红色", 5], ["彩色", 6]]
const MEDAL_TONES := {
	"SSS":Color("c0e4c8"), "SS":Color("9ed4c6"), "S":Color("ebc989"),
	"A":Color("ddad68"), "B":Color("a9c4d4"), "C":Color("ba997b"),
}

class TrackMedal extends Control:
	var tone := HarborUI.MUTED
	var track: Dictionary

	func _draw() -> void:
		var center := size * 0.5
		var rim := PackedVector2Array()
		for index in range(6):
			rim.append(center + Vector2.from_angle((index - 0.5) * TAU / 6.0) * 42)
		rim.append(rim[0])
		draw_rect(Rect2(center - Vector2(14,49),Vector2(28,14)),tone.darkened(0.58))
		draw_colored_polygon(rim.slice(0,6), Color("20343d"))
		draw_polyline(rim,tone,2.5,true)
		draw_arc(center,32,0.0,TAU,42,Color(tone,0.33),1,true)
		var outline := PackedVector2Array()
		var track_size: Vector2=track.size
		var scale := 63.0/maxf(track_size.x,track_size.y)
		for point: Vector2 in track.knots:
			outline.append(center+(point-track_size*.5)*scale)
		outline.append(outline[0])
		draw_polyline(outline,tone,2,true)
		draw_circle(outline[0],2.3,tone)

var show_achievements := false
var quality_filter := -1
var detail_car := ""

func reset() -> void:
	show_achievements = false
	quality_filter = -1
	detail_car = ""

func render(parent: VBoxContainer, hud) -> void:
	var catalogue := RaidCatalog.collectibles()
	var expedition: ExpeditionState = hud.game.expedition
	if not detail_car.is_empty() and catalogue.get(detail_car, {}).get("car_model", false):
		_render_record_page(parent, hud, catalogue[detail_car], detail_car)
		return
	var visible_cars: Array[Dictionary] = []
	var total := 0
	var collected := 0
	for id: String in catalogue:
		if not catalogue[id].get("car_model", false):
			continue
		var owned := expedition.has_collected_car(id)
		total += 1
		collected += int(owned)
		var profile := RacingSpecs.profile(id, int(expedition.racing_upgrades.get(id, 0)))
		if quality_filter < 0 or int(profile.rarity) == quality_filter:
			visible_cars.append({"id":id, "rarity":int(profile.rarity), "owned":owned})

	var header: HBoxContainer = hud._hbox(parent, 12)
	header.add_child(HarborUI.heading(hud._label("汽车模型图鉴", 26, HarborUI.PAPER)))
	header.add_spacer(false)
	var progress: Label = hud._label("已入藏 %d / %d" % [collected, total], 15, HarborUI.AMBER)
	progress.name = "CarCollectionProgress"
	header.add_child(progress)
	var power: Label = hud._label("总战斗力 %d" % expedition.racing_total_power(), 17, HarborUI.AMBER)
	power.name = "CarCollectionTotalPower"
	power.tooltip_text = "所有车型在各赛道的最高得分之和"
	header.add_child(power)
	var filters: HBoxContainer = hud._hbox(parent, 8)
	for entry in QUALITY_FILTERS:
		var quality: int = entry[1]
		var button: Button = HarborUI.button(hud, entry[0], _set_filter.bind(quality, hud), quality_filter == quality)
		button.name = "CarCollectionQuality_%d" % quality
		filters.add_child(button)
		HarborUI.animate_choice(button, "visual", 1.06)
	if visible_cars.is_empty():
		parent.add_child(hud._paragraph("暂无此品质的汽车模型。", 15, HarborUI.MUTED))
		return

	var shelf: VBoxContainer = hud._scroll(parent, 0)
	var grid := GridContainer.new()
	grid.name = "CarCollectionShelf"
	grid.columns = clampi(floori(hud._workspace_content_size().x / 195.0), 1, 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	shelf.add_child(grid)
	for entry in visible_cars:
		_add_car(grid, hud, catalogue[entry.id], entry)

func _set_filter(quality: int, hud) -> void:
	quality_filter = quality
	hud.rebuild_current_panel()

func _open_car(id: String, hud) -> void:
	show_achievements=false
	detail_car = id
	hud.rebuild_current_panel()

func _add_car(grid: GridContainer, hud, definition: Dictionary, entry: Dictionary) -> void:
	var color := GameCatalog.quality_color(entry)
	var card := Button.new()
	card.name = "CarModel_" + str(entry.id)
	card.tooltip_text = str(definition.name) + " · 查看分赛道战绩"
	card.custom_minimum_size = Vector2(122, 132)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("normal", HarborUI.round_edges(HarborUI.panel_style(HarborUI.INK, color.darkened(0.45)), 6))
	card.add_theme_stylebox_override("hover", HarborUI.round_edges(HarborUI.panel_style(HarborUI.PANEL, color), 6))
	var pressed_style := HarborUI.round_edges(HarborUI.panel_style(color.lerp(HarborUI.INK, 0.87), color, 8, true), 6)
	card.add_theme_stylebox_override("pressed", pressed_style)
	card.pressed.connect(_open_car.bind(str(entry.id), hud))
	grid.add_child(card)
	HarborUI.animate_choice(card, "visual", 1.05)

	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 8)
	var contents: VBoxContainer = hud._vbox(inset, 3)
	var art: GameHUD.ItemIcon = hud.base_ui._item_art(contents, entry, Vector2(96, 62))
	art.show_quality_frame = false
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not entry.owned:
		art.modulate = Color(0.82, 0.85, 0.88)
	contents.add_child(hud._quality_text(str(definition.name), 15, entry, true))
	contents.add_child(hud._label("已入藏" if entry.owned else "未带出", 12, hud.MINT if entry.owned else HarborUI.MUTED))
	if int(entry.rarity) == 6:
		hud._rainbow_frame(card, 0)

func _render_record_page(parent: VBoxContainer, hud, definition: Dictionary, id: String) -> void:
	var expedition: ExpeditionState = hud.game.expedition
	var vehicle := RacingSpecs.profile(id, int(expedition.racing_upgrades.get(id, 0)))
	var record: Dictionary = expedition.racing_records.get(id, {})
	var extracted: int = hud.base_ui._collection_count(id)
	var collected := expedition.has_collected_car(id)
	var visual := {"id":id, "rarity":int(vehicle.rarity), "qty":1}
	var header: HBoxContainer = hud._hbox(parent, 10)
	var back: Button = HarborUI.button(hud, "‹ 汽车模型图鉴", _open_car.bind("", hud))
	back.name = "CarCollectionBack"
	header.add_child(back)
	HarborUI.animate_choice(back, "visual", 1.05)
	header.add_child(HarborUI.heading(hud._quality_text(str(definition.name), 24, visual, true)))
	header.add_spacer(false)
	var power: Label = hud._label("战斗力 %d" % expedition.racing_car_power(id), 20, HarborUI.AMBER)
	power.name = "CarLifetimePower"
	power.tooltip_text = "各赛道最高得分之和"
	header.add_child(power)

	var page: VBoxContainer = hud._scroll(parent, 0)
	page.name = "CarTrackHistory_" + id
	var width: float = hud._workspace_content_size().x
	var compact := width < 768.0
	var layout: BoxContainer = VBoxContainer.new() if compact else HBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	page.add_child(layout)
	var profile_card: PanelContainer = hud._panel(layout)
	profile_card.name = "CarCollectionDetail"
	profile_card.add_theme_stylebox_override("panel", HarborUI.round_edges(HarborUI.panel_style(HarborUI.PANEL, HarborUI.BRASS, 14), 8))
	if not compact:
		profile_card.custom_minimum_size.x = clampf(width * 0.35, 292.0, 420.0)
	var text: VBoxContainer = hud._vbox(profile_card, 8)
	var icon: GameHUD.ItemIcon = hud.base_ui._item_art(text, visual, Vector2(160, 142))
	icon.show_quality_frame = false
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(hud._quality_text(GameCatalog.quality_name(visual) + (" · 已入藏" if collected else " · 未带出"), 14, visual))
	text.add_child(hud._paragraph(str(definition.desc), 13, HarborUI.PAPER))
	text.add_child(hud._paragraph(str(definition.hint), 12, HarborUI.MUTED))
	# The physical collectible retains its original resale tier when the racing profile is upgraded.
	var base_entry := {"id":id, "rarity":int(definition.rarity), "qty":1}
	text.add_child(hud._paragraph("带出 %d 件 · 藏品售价 %s" % [extracted, hud._money(GameCatalog.sale_value(base_entry))], 12, HarborUI.MUTED))
	text.add_child(HSeparator.new())
	var stats: VBoxContainer = hud._vbox(text, 4)
	stats.name = "CarEffectiveStats"
	RacingMode.stats_rows(stats, hud, vehicle)
	_add_upgrade(text, hud, id, collected)

	var history: VBoxContainer = hud._vbox(layout, 10)
	history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tabs:HBoxContainer=hud._hbox(history,6)
	for panel in [["单车战绩",false],["单车成就",true]]:
		var button:=HarborUI.button(hud,panel[0],_set_detail_tab.bind(panel[1],hud),panel[1]==show_achievements)
		button.name="CarAchievementsTab" if panel[1] else "CarHistoryTab"
		tabs.add_child(button)
		HarborUI.animate_choice(button,"visual",1.05)
	if show_achievements:
		_achievements(history,hud,expedition,id)
		return
	var medals := HFlowContainer.new()
	medals.name = "CarTrackMedals"
	medals.add_theme_constant_override("h_separation", 12)
	medals.add_theme_constant_override("v_separation", 12)
	history.add_child(medals)
	for track_id: String in RacingCourse.TRACKS:
		_add_track(medals, hud, track_id, record)

func _set_detail_tab(achievements: bool, hud) -> void:
	show_achievements=achievements
	hud.rebuild_current_panel()

func _achievements(parent: VBoxContainer,hud,expedition: ExpeditionState,car_id: String) -> void:
	for id: String in ExpeditionState.RACING_ACHIEVEMENTS:
		_achievement_card(parent,hud,car_id,id,expedition.racing_achievement_quote(car_id,id))

func _achievement_card(parent: VBoxContainer,hud,car_id: String,id: String,quote: Dictionary) -> void:
	var goal := int(quote.power)
	var tone := HarborUI.AMBER if quote.achieved else HarborUI.MUTED
	var card:PanelContainer=hud._panel(parent)
	card.name="CarAchievement_"+id
	card.set_meta("unlocked",quote.achieved)
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(Color("1e2c30"),tone.darkened(.3),10),8))
	var body:VBoxContainer=hud._vbox(card,5)
	var line:HBoxContainer=hud._hbox(body,8)
	var heading: Label = hud._paragraph(str(quote.name),16,tone)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(heading)
	line.add_child(hud._label("已达成" if quote.achieved else "%d 万战力"%int(goal/10000.0),14,tone))
	var gauge:=ProgressBar.new()
	gauge.max_value=goal
	gauge.value=mini(int(quote.progress),goal)
	gauge.show_percentage=false
	gauge.custom_minimum_size.y=5
	gauge.add_theme_stylebox_override("background",hud._style(Color("142024"),Color("142024"),2))
	gauge.add_theme_stylebox_override("fill",hud._style(tone,tone,2))
	body.add_child(gauge)
	if quote.has("credits") or quote.has("pet") or quote.has("item"):
		var reward:HBoxContainer=hud._hbox(body,6)
		var label: String
		if quote.has("item"):
			var item: Dictionary = {"id":quote.item,"qty":1,"upgrade":quote.upgrade,"rarity":GameCatalog.quality_for_level(int(quote.upgrade))}
			label="%s +%d"%[GameCatalog.items()[quote.item].name,int(quote.upgrade)]
			var icon = hud._combat_icon(reward,Vector2(82,28))
			icon.entry=item
		elif quote.has("pet"):
			label="宠物 · 柯基"
		else:
			label=hud._money(int(quote.credits))
		reward.add_child(hud._label(label,13,HarborUI.PAPER))
		reward.add_spacer(false)
		var action := "已领取" if quote.claimed else "领取奖励"
		var button := HarborUI.button(hud,action,hud.game.claim_racing_achievement.bind(car_id,id),bool(quote.claimable))
		button.name="ClaimCarAchievement_"+id
		button.disabled=not bool(quote.claimable)
		reward.add_child(button)

func _add_track(parent: HFlowContainer, hud, key: String, record: Dictionary) -> void:
	var track: Dictionary=RacingCourse.TRACKS[key]
	var best_time := int(record.get("best_times", {}).get(key, 0))
	var best_score := int(record.get("best_scores", {}).get(key, 0))
	var grade := RacingSim.grade_for_score(best_score,key) if best_score > 0 else "未评级"
	var tone: Color = MEDAL_TONES.get(grade, HarborUI.MUTED)
	var card: PanelContainer = hud._panel(parent, Vector2(166, 256))
	card.name = "CarTrackRecord_" + key
	card.add_theme_stylebox_override("panel", HarborUI.round_edges(HarborUI.panel_style(Color("142832"), tone.darkened(0.25), 12), 7))
	var body: VBoxContainer = hud._vbox(card, 7)
	var badge := TrackMedal.new()
	badge.custom_minimum_size.y = 103
	badge.tone = tone
	badge.track = track
	badge.resized.connect(badge.queue_redraw)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(badge)
	var title: Label = hud._paragraph(track.name, 15, HarborUI.PAPER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var rating: Label = hud._label(grade, 23 if best_score > 0 else 16, tone)
	rating.name = "TrackGrade"
	rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(rating)
	body.add_child(HSeparator.new())
	var time: Label = hud._label("最佳用时  " + (RacingSim.time_text(best_time / 1000.0) if best_time > 0 else "—"), 13, HarborUI.PAPER)
	time.name = "TrackBestTime"
	body.add_child(time)
	var score: Label = hud._label("最高得分  " + (str(best_score) if best_score > 0 else "—"), 13, tone)
	score.name = "TrackBestScore"
	body.add_child(score)
	body.add_child(hud._label("SSS 目标  "+RacingSim.time_text(RacingSim.sss_target_ms(key)/1000.0),12,HarborUI.MUTED))

func _add_upgrade(parent: VBoxContainer, hud, id: String, collected: bool) -> void:
	var quote: Dictionary = hud.game.expedition.racing_car_upgrade_quote(hud.state, id)
	if quote.is_empty():
		return
	parent.add_child(HSeparator.new())
	if quote.max:
		parent.add_child(hud._label("已达彩色品质", 14, hud.MINT))
		return
	var material: Dictionary = GameCatalog.items().get(str(quote.material_id), {})
	var ready: bool = collected and int(quote.owned) > 0
	var action := "升至红色" if int(quote.rarity) == 4 else "升至彩色"
	var label := "%s ×1 · 已有 %d" % [str(material.get("name", "车辆强化芯片")), int(quote.owned)]
	parent.add_child(hud._paragraph(label, 13, HarborUI.MUTED))
	var upgrade: Button = HarborUI.button(hud, action if collected else "入藏后可强化", _upgrade.bind(hud, id), ready)
	upgrade.name = "UpgradeCar_" + id
	upgrade.disabled = not ready
	parent.add_child(upgrade)
	HarborUI.animate_choice(upgrade, "visual", 1.035)

func _upgrade(hud, id: String) -> void:
	hud.game.upgrade_racing_car(id)
	hud.rebuild_current_panel()
