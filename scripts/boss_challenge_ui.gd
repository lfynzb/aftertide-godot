extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const Rules = preload("res://scripts/boss_challenge_rules.gd")
const Loadout = preload("res://scripts/boss_challenge_loadout.gd")
const PORTRAIT_ROOT := "res://assets/ui/boss_challenges/"
const TIER_NOTES := [
	"掩体可挡普通弹",
	"首领走位 · 全场攻击",
	"全场攻击 · 近战增援 · 重击可破坏掩体",
	"招式连携 · 近战与远程增援",
]
const ROSTER := [
	{"id":"breaker","zone":"dam","portrait":"tidebreaker","tactics":"穿过水闸与浮雷，怒潮涌来时沿缺口移动。"},
	{"id":"frost","zone":"lab","portrait":"watcher","tactics":"留意冰棱折射与慢速霜核，晶雨落下前离开标记。"},
	{"id":"captain","zone":"harbor","portrait":"captain","tactics":"舰炮锁定后横移。全舰封锁时沿空出的甲板避开鱼雷。"},
	{"id":"satan","zone":"hell","portrait":"satan","tactics":"避开炎魔与火痕。凌空后的连续俯冲会标出落点。"},
	{"id":"michael","zone":"heaven","portrait":"michael","tactics":"横向走位避开追踪圣裁，跟着光轮缺口换边。"},
]

var boss_index := 0
var difficulty_index := 1
var kit_choice := ""
var kit_account := -1
var portraits: Dictionary = {}
var scene_veil: GradientTexture2D

func render(parent: VBoxContainer, hud) -> void:
	var space: Vector2 = hud._workspace_content_size()
	var compact := space.x < 1080.0 or space.y < 720.0
	var boss: Dictionary = ROSTER[boss_index]
	var profile := RaidCatalog.boss_profile(boss.id)
	var zone: Dictionary = RaidCatalog.maps()[boss.zone]
	var stage := Control.new()
	stage.name = "BossChallengeStage"
	stage.clip_contents = true
	stage.custom_minimum_size.y = clampf(space.y - 26.0, 462.0, 880.0)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(stage)

	var art := _portrait(str(boss.portrait) + "_scene", ".jpg")
	art.name = "BossPortrait_" + str(boss.id)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stage.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := TextureRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.texture = _scene_veil()
	stage.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 14 if compact else 26)
	var sheet: VBoxContainer = hud._vbox(inset, 5 if compact else 10)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: HBoxContainer = hud._hbox(sheet, 12)
	var heading: Label = HarborUI.heading(hud._label("首领挑战", 31 if compact else 37, HarborUI.PAPER))
	title.add_child(heading)
	var rule := HSeparator.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(rule)
	title.add_child(hud._label("免费入场", 13, HarborUI.AMBER))

	var columns: HBoxContainer = hud._hbox(sheet, 15)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var open_air := Control.new()
	open_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	open_air.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open_air.custom_minimum_size.x = 48
	columns.add_child(open_air)

	var details: VBoxContainer = hud._vbox(columns, 3 if compact else 8)
	details.name = "BossChallengePreview"
	details.custom_minimum_size.x = clampf(space.x * .37, 300.0, 470.0)
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_child(hud._label(str(zone.name), 13, HarborUI.AMBER))
	details.add_child(HarborUI.heading(hud._paragraph(str(profile.name), 26 if compact else 34, HarborUI.PAPER)))
	details.add_child(hud._paragraph(str(boss.tactics), 13, HarborUI.MUTED))
	_add_difficulty_buttons(details, hud)
	_add_reward_summary(details, hud, boss)
	_add_operators(details, hud, compact)
	var choice := _add_loadouts(details, hud)
	hud._spacer(details, 5 if compact else 10)
	var start := HarborUI.button(hud, "开始挑战　→", func(): hud.game.start_boss_challenge(str(boss.id), difficulty_index, choice), true)
	start.name = "BeginBossChallenge"
	start.custom_minimum_size.y = 40 if compact else 51
	details.add_child(start)
	HarborUI.animate_choice(start, "visual", 1.045)
	var roster:=HFlowContainer.new()
	roster.add_theme_constant_override("h_separation",6)
	sheet.add_child(roster)
	for index in ROSTER.size():
		_add_roster_button(roster,hud,index,compact)


func _scene_veil() -> GradientTexture2D:
	if is_instance_valid(scene_veil):
		return scene_veil
	var shade := Color("101f29")
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .15, .33, .53, .65, .83, 1.0])
	gradient.colors = PackedColorArray([Color(shade,.83), Color(shade,.61), Color(shade,.10), Color(shade,.05), Color(shade,.38), Color(shade,.84), Color(shade,.93)])
	scene_veil = GradientTexture2D.new()
	scene_veil.width = 256
	scene_veil.height = 1
	scene_veil.gradient = gradient
	return scene_veil

func render_result(parent: VBoxContainer,hud) -> bool:
	var result: Dictionary = hud.game.boss_challenge_run.current_result()
	if result.is_empty():return false
	var success: bool = result.success
	var accent := Color("8cdbc0") if success else Color("f49b86")
	var page: VBoxContainer = hud._scroll(parent,0)
	page.name="BossChallengeResult"
	page.add_theme_constant_override("separation",0)
	var available: Vector2 = hud._workspace_content_size()
	var board_width := maxf(380.0,available.x-22)
	var wide := board_width>=730.0
	var center := CenterContainer.new()
	page.add_child(center)
	var board: VBoxContainer = hud._vbox(center,0)
	board.custom_minimum_size.x=board_width
	boss_index=maxi(0,Rules.ROSTER.keys().find(result.boss_id))
	difficulty_index=int(result.difficulty)
	kit_choice=Loadout.saved_choice(str(result.kit))
	kit_account=hud.game.expedition.skins.account_seed
	var hero := TextureRect.new()
	hero.name="ChallengeResultPortrait"
	hero.texture=preload("res://assets/ui/harbor_atlas/landfall.webp") if success else preload("res://assets/ui/harbor_atlas/nightfall.webp")
	hero.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	hero.clip_contents=true
	hero.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hero.custom_minimum_size.y=clampf(available.y*.44,135,830)
	board.add_child(hero)
	var frame: PanelContainer = hud._panel(board)
	frame.custom_minimum_size.y=clampf(available.y*.40,145,580)
	frame.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("142630"),HarborUI.BRASS,20))
	var columns: BoxContainer = hud._hbox(frame,24) if wide else hud._vbox(frame,10)
	var summary: VBoxContainer = hud._vbox(columns,10)
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var heading: Label = HarborUI.heading(hud._label("挑战成功" if success else "挑战失败",50,accent))
	heading.name="ChallengeResultTitle"
	summary.add_child(heading)
	var identity: Label = hud._paragraph("%s  ·  %s"%[result.map_name,result.tier_name],21,HarborUI.PAPER)
	identity.name="ChallengeResultIdentity"
	summary.add_child(identity)
	var action_line := HSeparator.new()
	summary.add_child(action_line)
	var metrics: HBoxContainer = hud._hbox(summary,10)
	var seconds := maxi(0,floori(float(result.duration)))
	_result_metric(metrics,hud,"用时","%02d:%02d"%[seconds/60,seconds%60],"ChallengeResultDuration")
	_result_metric(metrics,hud,"角色",str(result.operator_name),"ChallengeResultOperator")
	var kit_name := str(Loadout.PRESETS[kit_choice].name)
	_result_metric(metrics,hud,"配装",kit_name,"ChallengeResultKit")
	var checkout: VBoxContainer = hud._vbox(columns,12) if wide else summary
	checkout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if success:
		var weapon: Dictionary = result.get("weapon_reward",{})
		if int(result.reward_count)>0:
			var data: Dictionary = hud.state.catalog.get(result.reward_id,{})
			var material := {"id":str(result.reward_id),"qty":int(result.reward_count),"rarity":int(data.get("rarity",0))}
			_render_reward(checkout,hud,material,result.saved,accent)
		if not weapon.is_empty():
			_render_reward(checkout,hud,weapon,result.saved,accent,"Weapon")
		if int(result.reward_count)==0 and weapon.is_empty():
			var claimed: Label = hud._label("已领取首通奖励",20,HarborUI.MUTED)
			claimed.name="ChallengeRewardAlreadyClaimed"
			checkout.add_child(claimed)
	else:
		_render_failure(checkout,hud,result,accent)
	if not result.saved:
		var notice: Label = hud._paragraph("结算尚未写入存档。",14,HarborUI.AMBER)
		notice.name="ChallengeResultSaveNotice"
		checkout.add_child(notice)
	hud._spacer(checkout,2).size_flags_vertical=Control.SIZE_EXPAND_FILL
	var buttons: HBoxContainer = hud._hbox(checkout,8)
	var save_again := func():
		hud.game.boss_challenge_run.save_result()
		hud.rebuild_current_panel()
	var choose_challenge := func():hud.game.open_base_panel("boss_challenge")
	if not result.saved:
		_result_button(buttons,hud,"重试保存","SaveBossChallengeResult",save_again,true)
	var retry := _retry.bind(result,hud)
	if success:
		_result_button(buttons,hud,"返回挑战","BackToBossChallenges",choose_challenge,result.saved)
		if result.saved:_result_button(buttons,hud,"原配置再战","RetryBossChallenge",retry)
	else:
		if result.saved:_result_button(buttons,hud,"原配置重试","RetryBossChallenge",retry,true)
		_result_button(buttons,hud,"返回挑战","BackToBossChallenges",choose_challenge)
	return true

func _result_metric(parent: HBoxContainer,hud, caption: String, value: String, id: String) -> void:
	var cell: VBoxContainer = hud._vbox(parent,4)
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.add_child(hud._label(caption,12,HarborUI.MUTED))
	var label: Label = hud._label(value,20,HarborUI.PAPER)
	label.name=id
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.add_child(label)

func _result_button(parent: HBoxContainer,hud, caption: String, id: String, callback: Callable, primary: bool=false) -> void:
	var button := HarborUI.button(hud,caption,callback,primary)
	button.name=id
	button.custom_minimum_size.y=44
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(button)

func _render_reward(parent: VBoxContainer,hud,entry: Dictionary,saved: bool,accent: Color,suffix: String="") -> void:
	var reward: Dictionary = hud.state.catalog.get(entry.id,{})
	var reward_color := GameCatalog.quality_color(entry)
	var card: PanelContainer = hud._panel(parent)
	card.name="ChallengeResultReward"+suffix
	card.add_theme_stylebox_override("panel",HarborUI.panel_style(HarborUI.PANEL.lerp(accent,.055),reward_color.darkened(.49),12,true))
	var row: HBoxContainer = hud._hbox(card,13)
	var icon = hud._combat_icon(row,Vector2(50,50))
	icon.entry=entry
	if GameCatalog.quality_tier(entry) == 6:
		icon.show_quality_frame = false
		hud._rainbow_frame(card, 0)
	icon.queue_redraw()
	var description: VBoxContainer = hud._vbox(row,6)
	description.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	description.add_child(hud._label("首通奖励已存入仓库" if saved else "首通奖励待保存",13,HarborUI.MUTED))
	var title := str(reward.get("name","挑战奖励"))
	if entry.has("upgrade"):title+=" +%d"%int(entry.upgrade)
	var name: Label = hud._quality_text(title,19,entry)
	name.name="ChallengeResultRewardName"+suffix
	description.add_child(name)
	var count: Label = hud._label("×%d"%int(entry.qty),24,HarborUI.PAPER)
	count.name="ChallengeResultRewardCount"+suffix
	row.add_child(count)

func _render_failure(parent: VBoxContainer,hud,result: Dictionary,accent: Color) -> void:
	var block: PanelContainer = hud._panel(parent)
	block.name="ChallengeResultFailure"
	block.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("292029"),accent.darkened(.59),12,true))
	var column: VBoxContainer = hud._vbox(block,7)
	var row: HBoxContainer = hud._hbox(column,12)
	var reason: Label = hud._label(str(result.reason),19,accent)
	reason.name="ChallengeFailureReason"
	reason.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(reason)
	var note: Label = hud._label("未获得挑战奖励",13,HarborUI.MUTED)
	note.name="ChallengeNoReward"
	row.add_child(note)
	var limit := maxf(1.0,float(result.get("boss_max_hp",1)))
	var left := clampf(float(result.get("boss_hp",limit)),0.0,limit)
	var bar := ProgressBar.new()
	bar.name="ChallengeFailureProgress"
	bar.max_value=limit
	bar.value=left
	bar.show_percentage=false
	bar.custom_minimum_size.y=6
	bar.add_theme_stylebox_override("background",HarborUI.panel_style(HarborUI.INK,Color.TRANSPARENT,0))
	bar.add_theme_stylebox_override("fill",HarborUI.panel_style(accent.darkened(.25),Color.TRANSPARENT,0))
	column.add_child(bar)
	column.add_child(hud._label("首领剩余生命  %d%%"%roundi(left/limit*100.0),13,HarborUI.MUTED))
	parent.add_child(hud._paragraph("入场前的装备和消耗品已恢复。",13,HarborUI.MUTED))

func _retry(result: Dictionary,hud) -> void:
	if hud.game.operators.selected_id!=str(result.operator_id):
		if not hud.game.select_operator(str(result.operator_id)):return
	hud.game.start_boss_challenge(str(result.boss_id), int(result.difficulty), Loadout.saved_choice(str(result.kit)))

func _add_loadouts(parent: VBoxContainer,hud) -> String:
	var account: int = hud.game.expedition.skins.account_seed
	if kit_account != account:
		kit_account = account
		kit_choice = Loadout.DEFAULT
	var choice := Loadout.saved_choice(kit_choice)
	parent.add_child(hud._label("免费预设", 13, HarborUI.PAPER))
	var row: HBoxContainer = hud._hbox(parent, 4)
	var names := {"standard":"M4A1 / G17", "close":"R870 / 撬棍", "precision":"M24 / MP5"}
	for key: String in names:
		var tab: Button = hud._button(names[key], _select_kit.bind(key,hud))
		tab.name = "ChallengeKit_" + key
		HarborUI.style_button(tab, key == choice, true)
		tab.custom_minimum_size.y = 31
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 12)
		tab.tooltip_text = str(Loadout.PRESETS[key].name) + " · 角色成长生效 · 无限备弹"
		row.add_child(tab)
		HarborUI.animate_choice(tab, "row", 1.24)
	return choice

func _add_operators(parent: VBoxContainer,hud,compact: bool) -> void:
	parent.add_child(hud._label("行动角色",14,HarborUI.MUTED))
	var row: HBoxContainer = hud._hbox(parent,4)
	row.name="BossChallengeOperator"
	var current: String = hud.game.operators.selected_id
	for id in hud.game.operators.DEFINITIONS:
		var operator_id: String = id
		var tab: Button = hud._button(hud.game.operators.DEFINITIONS[id].name,func():hud.game.select_operator(operator_id))
		tab.name = "ChallengeRole_" + operator_id
		HarborUI.style_button(tab,id==current,true)
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y=38 if compact else 52
		tab.add_theme_font_size_override("font_size",13)
		row.add_child(tab)
		tab.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		tab.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tab.expand_icon=true
		tab.icon=preload("res://scripts/operator_portrait.gd").texture_for(operator_id, false)
		tab.add_theme_constant_override("icon_max_width",48)
		for state: String in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			tab.add_theme_color_override(state,Color.WHITE)
		HarborUI.animate_choice(tab, "row", 1.28)

func _add_roster_button(parent: Container,hud,index: int,compact: bool) -> void:
	var boss: Dictionary = ROSTER[index]
	var profile := RaidCatalog.boss_profile(boss.id)
	var short_name := str(profile.name).get_slice("·",0)
	var option: Button = hud._button(short_name,_select_boss.bind(index,hud))
	option.name="SelectBoss_"+str(boss.id)
	HarborUI.style_button(option,index==boss_index,true)
	option.alignment=HORIZONTAL_ALIGNMENT_LEFT
	option.custom_minimum_size=Vector2(112 if compact else 136,44 if compact else 53)
	option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for role in ["normal","hover","pressed","focus"]:
		var style := option.get_theme_stylebox(role).duplicate() as StyleBoxFlat
		style.content_margin_left=51
		if role=="normal":
			style.bg_color = Color("cabb9b", .91) if index == boss_index else Color("243741", .91)
		elif role in ["hover","pressed"]:
			style.bg_color = Color("dcc39b", .98) if index == boss_index else Color("344b55", .98)
			style.set_border_width_all(1)
			style.border_color = HarborUI.AMBER
		option.add_theme_stylebox_override(role,HarborUI.round_edges(style,6))
	if index==boss_index:
		for role: String in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
			option.add_theme_color_override(role,HarborUI.INK)
	option.tooltip_text=str(RaidCatalog.maps()[boss.zone].name)
	parent.add_child(option)
	var image := _portrait(str(boss.portrait))
	option.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	image.offset_left = 4
	image.offset_right = 46
	image.offset_top = 4
	image.offset_bottom = -4
	HarborUI.animate_choice(option,"visual",1.04)

func _portrait(file: String, extension: String=".webp") -> TextureRect:
	var image := TextureRect.new()
	image.texture = _portrait_texture(file, extension)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.clip_contents=true
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return image

func _portrait_texture(file: String, extension: String) -> Texture2D:
	if portraits.has(file):return portraits[file]
	var path := PORTRAIT_ROOT + file + extension
	if ResourceLoader.exists(path):
		portraits[file]=load(path)
		return portraits[file]
	return HarborUI.ART

func _add_difficulty_buttons(parent: VBoxContainer,hud) -> void:
	parent.add_child(hud._label("挑战难度",14,HarborUI.MUTED))
	var row: HBoxContainer = hud._hbox(parent,4)
	for index in range(Rules.DIFFICULTIES.size()):
		var button: Button = hud._button(Rules.DIFFICULTIES[index],_select_difficulty.bind(index,hud))
		button.name="BossDifficulty_%d"%index
		button.custom_minimum_size.y=36
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		HarborUI.style_button(button,index==difficulty_index,true)
		row.add_child(button)
		HarborUI.animate_choice(button, "row", 1.25)

func _add_reward_summary(parent: VBoxContainer, hud, boss: Dictionary) -> void:
	var material_id := Rules.reward_item(boss.id, difficulty_index)
	var material: Dictionary = hud.state.catalog.get(material_id, {})
	var entry := {"id": material_id, "rarity": int(material.get("rarity", 0)), "qty": Rules.reward_count(difficulty_index)}
	var panel: PanelContainer = hud._panel(parent)
	panel.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("24343b", .88), Color("8b7759"), 7))
	var banner: HBoxContainer = hud._hbox(panel, 7)
	var icon: Control = hud._combat_icon(banner, Vector2(40, 40))
	icon.set("entry", entry)
	if GameCatalog.quality_tier(entry) == 6:
		icon.set("show_quality_frame",false)
		hud._rainbow_frame(panel, 0)
	icon.queue_redraw()
	var text: VBoxContainer = hud._vbox(banner, 3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var claimed: bool = hud.game.expedition.has_boss_reward(boss.id,difficulty_index)
	var reward_label := "已领取首通奖励" if claimed else "首通 · %s ×%d" % [material.get("name", "奖励"), entry.qty]
	var caption: Label = hud._label(reward_label, 15, HarborUI.MUTED if claimed else HarborUI.PAPER)
	caption.name = "BossRewardHeading"
	text.add_child(caption)
	var weapon_id := Rules.weapon_reward_item(boss.id,difficulty_index)
	if not weapon_id.is_empty():
		var level := Rules.WEAPON_REWARD_LEVEL
		var weapon := {"id":weapon_id,"rarity":GameCatalog.quality_for_level(level),"upgrade":level}
		var weapon_row: HBoxContainer = hud._hbox(text,6)
		var weapon_icon = hud._combat_icon(weapon_row,Vector2(30,26))
		weapon_icon.entry=weapon
		weapon_icon.queue_redraw()
		var weapon_claimed: bool = hud.game.expedition.has_boss_weapon_reward(boss.id)
		var weapon_name := "%s +%d"%[hud.state.catalog[weapon_id].name,level]
		var weapon_caption: Label = hud._label("已领取 · "+weapon_name if weapon_claimed else "首通 · "+weapon_name,13,HarborUI.MUTED if weapon_claimed else GameCatalog.quality_color(weapon))
		weapon_caption.name="BossWeaponRewardHeading"
		weapon_row.add_child(weapon_caption)
	var note: Label = hud._label("生命 %d  ·  限时 %d 分钟" % [int(Rules.HEALTH[difficulty_index]), int(Rules.DURATION[difficulty_index] / 60.0)], 12, HarborUI.MUTED)
	text.add_child(note)
	var thresholds := PackedStringArray()
	for fraction: float in Rules.trial_thresholds(difficulty_index):
		thresholds.append("%d%%" % roundi(fraction * 100.0))
	if not thresholds.is_empty():
		var special: Label = hud._label("生命 %s 触发特殊机制" % " / ".join(thresholds), 12, HarborUI.AMBER)
		special.name = "BossTrialThresholds"
		text.add_child(special)
	panel.tooltip_text = TIER_NOTES[difficulty_index] + " · 招式随机"

func _select_boss(index: int,hud) -> void:
	boss_index=index
	hud.rebuild_current_panel()

func _select_difficulty(index: int,hud) -> void:
	difficulty_index=index
	hud.rebuild_current_panel()

func _select_kit(key: String,hud) -> void:
	kit_choice=key
	hud.rebuild_current_panel()
