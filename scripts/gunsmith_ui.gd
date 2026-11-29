class_name GunsmithUI
extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const Chips = preload("res://scripts/chip_service.gd")

var hud
var game:Node
var state:SurvivalState
var gun_uid:String=""
var slot:String="optic"
var chip_slot := -1
var candidate_uid:String=""
var part_page:int=0
var preview:WeaponPreview
var candidates_host:VBoxContainer
var comparison_host:VBoxContainer
var action_host:HBoxContainer
var return_tray: PanelContainer

func setup(owner_hud)->void:
	hud=owner_hud;game=hud.game;state=hud.state

func _guns()->Array:
	var result:Array=[]
	for entry in state.inventory+game.expedition.warehouse:
		if state.catalog.get(entry.id,{}).get("kind","")=="gun":result.append(entry)
	return result

func render(parent:Node)->void:
	var guns:Array=_guns()
	if guns.is_empty():
		parent.add_child(hud._paragraph("尚未持有枪械。先在商店购入型号，或从行动中带回枪械，再为它挑选配件。",22,hud.PAPER));parent.add_child(hud._button("前往补给/出售",func():hud.base_ui.navigate("shop"),true));return
	var gun:Dictionary=game.expedition._find(state,gun_uid)
	if gun.is_empty() or state.catalog.get(gun.get("id",""),{}).get("kind","")!="gun":gun_uid=str(guns[0].uid);gun=guns[0]
	var top=hud._hbox(parent,12);top.add_child(hud._label("武器",16,HarborUI.PAPER))
	var selector:=OptionButton.new();selector.name="GunsmithWeaponSelector";selector.custom_minimum_size=Vector2(270,36);selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(selector)
	for index in range(guns.size()):
		var entry:Dictionary=guns[index];var position:String="随身" if not state.get_item(str(entry.uid)).is_empty() else "仓库"
		selector.add_item("%s +%d / %s / %s"%[state.catalog[entry.id].name,int(entry.get("upgrade",0)),position,str(entry.uid).right(6)]);selector.set_item_metadata(index,str(entry.uid))
		if str(entry.uid)==gun_uid:selector.select(index)
	selector.item_selected.connect(func(index:int):
		gun_uid = str(selector.get_item_metadata(index))
		candidate_uid = ""
		chip_slot = -1
		part_page = 0
		hud.rebuild_current_panel()
	)
	var skin_button:Button=hud._button("皮肤外观",func():
		hud.base_ui.skin_ui.series=SkinCollection.series_for_weapon(str(gun.id))
		hud.base_ui.skin_ui.gun_uid=gun_uid;hud.base_ui.skin_ui.variant="red";hud.base_ui.skin_ui.skin_uid="";hud.base_ui.navigate("skins"))
	skin_button.disabled=SkinCollection.series_for_weapon(str(gun.id)).is_empty();skin_button.tooltip_text="此型号暂未开放皮肤系列。" if skin_button.disabled else "查看此型号的皮肤收藏。";top.add_child(skin_button)
	top.add_child(HarborUI.info_button(hud, "配件与枪声", _show_help))
	var row=hud._hbox(parent,16)
	var center=hud._vbox(row,8);center.size_flags_horizontal=Control.SIZE_EXPAND_FILL;center.size_flags_stretch_ratio=2.45;center.custom_minimum_size.x=410
	if not GameCatalog.attachment_slots(gun).has(slot):slot=str(GameCatalog.attachment_slots(gun).keys()[0])
	preview=WeaponPreview.new();preview.configure(hud,gun,true,true);preview.name="GunsmithLargePreview";preview.selected_slot=slot;preview.slot_selected.connect(_select_slot);center.add_child(preview)
	preview.custom_minimum_size.y=clampf(hud._workspace_content_size().y*.48,275,470)
	hud.item_hover.bind(preview,game.expedition._find.bind(state,gun_uid))
	if chip_slot >= state.plugin_capacity(gun):
		chip_slot = -1
	hud.chip_slots(center,gun,false,_select_chip_slot)
	comparison_host=hud._vbox(center,6)
	var side_panel: PanelContainer = hud.base_ui._card(row)
	side_panel.custom_minimum_size.x = 246
	side_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side=hud._vbox(side_panel,8)
	candidates_host=hud._vbox(side,8);action_host=hud._hbox(side,8)
	candidates_host.name = "GunsmithCandidates"
	return_tray = PanelContainer.new()
	return_tray.name = "GunsmithModuleReturn"
	return_tray.mouse_filter = Control.MOUSE_FILTER_PASS
	return_tray.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("162a30"),HarborUI.BRASS.darkened(0.35),6))
	side.add_child(return_tray)
	var tray_text: Label = hud._label("拖入已装部件  →  分类仓库",12,HarborUI.PAPER)
	tray_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tray_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return_tray.add_child(tray_text)
	_refresh_parts()

func _show_help(parent: Node) -> void:
	parent.add_child(hud._paragraph("点击槽位可选兼容部件，也可将候选直接拖到对应槽。把已装部件拖到右下收纳区即可拆下入库。芯片词条可在强化工坊洗练。", 14, HarborUI.PAPER))
	parent.add_child(hud._paragraph("枪声半径以地图距离计量，受枪械、配件、芯片和词条影响。建筑遮挡将声音传播半径降至 55%。", 14, HarborUI.MUTED))

func _select_slot(next:String)->void:
	slot = next
	chip_slot = -1
	candidate_uid = ""
	part_page = 0
	_refresh_parts()

func _select_chip_slot(index: int) -> void:
	chip_slot = index
	candidate_uid = ""
	part_page = 0
	_refresh_parts()

func _accepts(gun: Dictionary, part: Dictionary) -> bool:
	if part.is_empty():
		return false
	if chip_slot >= 0:
		return Chips.candidate_fits(state, gun, part, chip_slot)
	var data: Dictionary = state.catalog.get(part.id, {})
	return data.get("kind", "") == "attachment" and str(data.get("slot", "")) == slot and GameCatalog.compatible_attachment(gun, str(part.id))

func _parts()->Array:
	var gun:Dictionary=game.expedition._find(state,gun_uid);var result:Array=[]
	for entry in state.inventory+game.expedition.warehouse:
		if _accepts(gun, entry):
			result.append(entry)
	result.sort_custom(func(a,b):
		var ta: int = GameCatalog.quality_tier(a)
		var tb: int = GameCatalog.quality_tier(b)
		return ta>tb if ta!=tb else str(a.uid)<str(b.uid)
	)
	return result

func _clear(host:Node)->void:
	for child in host.get_children():host.remove_child(child);child.queue_free()

func _refresh_parts()->void:
	_clear(candidates_host);_clear(action_host)
	var gun:Dictionary=game.expedition._find(state,gun_uid)
	if gun.is_empty():return
	var editing_chip := chip_slot >= 0
	var label: String = "芯片槽 %d" % [chip_slot + 1] if editing_chip else str(GameCatalog.attachment_slots(gun).get(slot,slot))
	var parts: Array = _parts()
	candidates_host.add_child(HarborUI.heading(hud._label(label,21,HarborUI.PAPER)))
	var installed := GameCatalog.installed_plugins(gun)
	var current: Dictionary = {}
	if editing_chip:
		if chip_slot < installed.size():
			current = installed[chip_slot]
	else:
		current = SurvivalState.mounted_attachment(gun, slot)
	var name := str(state.catalog.get(current.get("id", ""), {}).get("name", ""))
	if name.is_empty():
		candidates_host.add_child(hud._label("空槽", 13, HarborUI.MUTED))
	else:
		candidates_host.add_child(hud._quality_text("已装 · " + name, 13, current, true))
	var list=hud._scroll(candidates_host,235)
	var pages:int=maxi(1,ceili(float(parts.size())/5));part_page=clampi(part_page,0,pages-1)
	for entry in parts.slice(part_page*5,(part_page+1)*5):
		var uid:String=str(entry.uid);var data:Dictionary=state.catalog[entry.id]
		var selected := candidate_uid == uid
		var button := HarborUI.button(hud, "", func(): candidate_uid = uid; _refresh_parts())
		button.name = ("GunsmithChip_" if editing_chip else "GunsmithPart_")+uid
		button.custom_minimum_size.y = 51
		hud.item_hover.bind(button,game.expedition._find.bind(state,uid),"拖到对应接口即可装配。")
		hud.module_drag.bind_source(button,uid)
		button.add_theme_stylebox_override("normal", HarborUI.panel_style(Color("273a49") if selected else HarborUI.INK, GameCatalog.quality_color(entry) if selected else HarborUI.LINE, 7, selected))
		list.add_child(button)
		var row: HBoxContainer = hud._hbox(button, 8)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 7
		row.offset_right = -7
		row.offset_top = 4
		row.offset_bottom = -4
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.base_ui._item_art(row, entry, Vector2(44, 42))
		var copy: VBoxContainer = hud._vbox(row, 1)
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_child(hud._quality_text(str(data.name), 13, entry))
		copy.add_child(hud._label("随身" if not state.get_item(uid).is_empty() else "仓库", 11, HarborUI.MUTED))
	if parts.is_empty():list.add_child(hud._paragraph("暂无可装配的兼容芯片" if editing_chip else "暂无兼容配件",14,HarborUI.MUTED))
	if pages > 1:
		var pager=hud._hbox(candidates_host,7);pager.add_child(hud._button("‹",func():part_page=maxi(0,part_page-1);_refresh_parts()));pager.add_child(hud._label("%d / %d 页 · %d 件"%[part_page+1,pages,parts.size()],12,hud.MUTED));pager.add_child(hud._button("›",func():part_page=mini(pages-1,part_page+1);_refresh_parts()))
	var candidate:Dictionary=game.expedition._find(state,candidate_uid)
	if not _accepts(gun, candidate):
		candidate_uid = ""
		candidate = {}
	var install:Button=HarborUI.button(hud,"装配所选" if current.is_empty() else "更换所选",_install,true);install.name="GunsmithInstall";install.disabled=candidate.is_empty();action_host.add_child(install)
	install.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var remove:Button=hud._button("卸下当前",_remove);remove.name="GunsmithRemove";remove.disabled=current.is_empty();action_host.add_child(remove)
	var proposed:Dictionary=gun.duplicate(true)
	if not candidate.is_empty():
		if editing_chip:
			proposed.plugins = proposed.get("plugins", [])
			proposed.plugin_instances = GameCatalog.installed_plugins(proposed)
			var index := mini(chip_slot, proposed.plugin_instances.size())
			if index < proposed.plugins.size():
				proposed.plugins[index] = candidate.id
				proposed.plugin_instances[index] = candidate.duplicate(true)
			else:
				proposed.plugins.append(candidate.id)
				proposed.plugin_instances.append(candidate.duplicate(true))
		else:
			proposed.attachments[slot]=str(candidate.id)
			if not proposed.has("attachment_rarities"):proposed.attachment_rarities={}
			proposed.attachment_rarities[slot]=GameCatalog.quality_tier(candidate)
	preview.selected_slot = "" if editing_chip else slot
	preview.update_entry(proposed)
	_render_comparison(gun,proposed,not candidate.is_empty())

func _render_comparison(actual:Dictionary,proposed:Dictionary,previewing:bool)->void:
	_clear(comparison_host)
	comparison_host.add_child(hud._label("待装配预览 · 尚未改变物品" if previewing else "当前实装属性",13,hud.ORANGE if previewing else hud.MINT))
	var before:Dictionary=GameCatalog.weapon_stats(actual);var after:Dictionary=GameCatalog.weapon_stats(proposed)
	var grid:=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",18);grid.add_theme_constant_override("v_separation",7);comparison_host.add_child(grid)
	for entry in [["damage","伤害",1.0],["magazine","弹匣",1.0],["range","射程",1.0],["reload","装弹时间（秒）",-1.0],["accuracy","精度",1.0],["noise","枪声半径",-1.0]]:
		var key:String=entry[0];var current:float=float(before.get(key,0));var future:float=float(after.get(key,0));var delta:float=future-current
		var text:String="%s  %.2f"%[entry[1],future] if key in ["reload","accuracy"] else "%s  %.0f"%[entry[1],future]
		if previewing and absf(delta)>0.001:text+="  %+.2f"%delta
		var color:Color=hud.MINT if delta*float(entry[2])>0.001 else Color("e98c79") if delta*float(entry[2])< -0.001 else hud.PAPER
		grid.add_child(hud._label(text,12,color))
	var base:float=float(after.get("noise_base",after.noise));var difference:float=base-float(after.noise)
	var sound_text:String="引怪范围 %.0f · 本体 %.0f · %s %.0f%%"%[float(after.noise),base,"消音" if difference>=0 else "增响",absf(difference)/maxf(1,base)*100]
	var sound_label:Label=hud._label(sound_text,12,hud.MINT if difference>0 else hud.MUTED)
	sound_label.name="GunsmithSoundSummary";sound_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	sound_label.tooltip_text="单位为地图距离。配件、芯片和词条共同影响实际传播半径；建筑遮挡将半径降至55%。烟雾遮视线，不消声。敌人只会调查最后听到的位置。"
	comparison_host.add_child(sound_label)

func _install()->void:
	var result = game.install_chip(gun_uid,candidate_uid,chip_slot) if chip_slot>=0 else game.install_gunsmith_attachment(gun_uid,candidate_uid)
	hud.notify(str(result.get("message","")) if result is Dictionary else str(result));candidate_uid="";hud.rebuild_current_panel()
func _remove()->void:
	var result = game.remove_chip(gun_uid,chip_slot) if chip_slot>=0 else game.remove_gunsmith_attachment(gun_uid,slot)
	hud.notify(str(result.get("message","")) if result is Dictionary else str(result));candidate_uid="";hud.rebuild_current_panel()
