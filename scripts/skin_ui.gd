class_name SkinUI
extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const SHOWCASE_MOUNTS := {
	"optic":["scope_8x","holo_sight"], "grip":["servo_grip"], "muzzle":["hybrid_suppressor"],
	"stock":["adaptive_stock"], "magazine":["drum_mag"], "light":["spectral_light"],
	"laser":["targeting_laser"], "riser":["carbon_riser","optic_riser"], "barrel":["match_barrel"],
}

var hud
var game:Node
var state:SurvivalState
var series:String="akm_vulcan"
var variant:String="red"
var skin_uid:String=""
var gun_uid:String=""
var last_rewards:Array=[]
var last_series:String=""
var pool_variants: Dictionary = {}
var reveal_started_ms := -10000
const Reveal := preload("res://scripts/skin_reveal.gd")
const Exhibit := preload("res://assets/ui/harbor_gear/salvage-exhibit.webp")
var preview:WeaponPreview
var collection_body:VBoxContainer
var selected_variant_buttons:Dictionary={}

func setup(owner_hud)->void:
	hud=owner_hud;game=hud.game;state=hud.state

func _series_tabs(parent:Node)->HFlowContainer:
	var row:=HFlowContainer.new()
	row.add_theme_constant_override("h_separation",7)
	row.add_theme_constant_override("v_separation",2)
	parent.add_child(row)
	for key in SkinCollection.series_defs():
		var id:String=key;var definition:Dictionary=SkinCollection.series_defs()[key]
		var button := HarborUI.button(hud,str(definition.name),func():series=id;variant="red";skin_uid="";gun_uid="";hud.rebuild_current_panel())
		HarborUI.style_button(button, series == id, true)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.name="SkinSeries_"+id;row.add_child(button)
	return row

func _preview_entry(skin:Dictionary)->Dictionary:
	var definition:Dictionary=SkinCollection.series_defs()[str(skin.get("series",series))]
	var entry:Dictionary={"id":definition.weapon_id,"qty":1,"rarity":0,"weapon_skin":skin.duplicate(true),"attachments":{}}
	var gun:Dictionary=game.expedition._find(state,gun_uid)
	if not gun.is_empty() and str(gun.id)==str(definition.weapon_id):entry=gun.duplicate(true);entry.weapon_skin=skin.duplicate(true)
	return entry

func _showcase_entry(skin: Dictionary) -> Dictionary:
	var definition: Dictionary = SkinCollection.series_defs()[str(skin.series)]
	var entry := {"id":definition.weapon_id,"weapon_skin":skin.duplicate(true),"attachments":{}}
	for slot: String in SHOWCASE_MOUNTS:
		for part: String in SHOWCASE_MOUNTS[slot]:
			if GameCatalog.compatible_attachment(entry,part):
				entry.attachments[slot] = part
				break
	return entry

func _matching_instances()->Array:
	var items:Array=[]
	for instance in game.expedition.skin_inventory(series):
		if str(instance.variant)==variant:items.append(instance)
	return items

func _selected_instance()->Dictionary:
	var items:Array=_matching_instances()
	for instance in items:
		if str(instance.uid)==skin_uid:return instance
	if not items.is_empty():skin_uid=str(items[0].uid);return items[0]
	skin_uid="";return {}

func _compatible_guns()->Array:
	var result:Array=[];var weapon_id:String=str(SkinCollection.series_defs()[series].weapon_id)
	for entry in state.inventory+game.expedition.warehouse:
		if str(entry.id)==weapon_id:result.append(entry)
	var equipped: Array = state.equipped.values()
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var a_worn: bool = a.uid in equipped
		var b_worn: bool = b.uid in equipped
		if a_worn!=b_worn:return a_worn
		return int(a.get("upgrade",0))>int(b.get("upgrade",0)))
	return result

func render_collection(parent:Node)->void:
	_series_tabs(parent)
	var cols=hud._hbox(parent,16)
	var browser=hud._vbox(cols,8);browser.custom_minimum_size.x=254
	browser.add_child(hud._label("外观档案 / 7 常规 + 1 隐藏",14,hud.MINT))
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",7);grid.add_theme_constant_override("v_separation",7);browser.add_child(grid)
	var definition:Dictionary=SkinCollection.series_defs()[series]
	selected_variant_buttons.clear()
	for key in definition.variants:
		var variant_id:String=key;var data:Dictionary=definition.variants[key]
		var card:=VBoxContainer.new();card.add_theme_constant_override("separation",3);card.custom_minimum_size.x=122;grid.add_child(card)
		var image:=WeaponPreview.new();image.configure(hud,{"id":definition.weapon_id,"weapon_skin":SkinCollection.preview_skin(series,key),"attachments":{}});image.custom_minimum_size=Vector2(122,62);image.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(image)
		var count:int=0
		for instance in game.expedition.skin_inventory(series):
			if str(instance.variant)==key:count+=1
		var button:Button=hud._button(("★ " if data.hidden else "")+str(data.name)+(" · %d"%count if count>0 else ""),func():variant=variant_id;skin_uid="";hud.rebuild_current_panel(),variant==key)
		button.name="SkinVariant_"+key;button.custom_minimum_size.y=30;button.add_theme_font_size_override("font_size",12);button.tooltip_text="隐藏款" if data.hidden else "常规款";card.add_child(button);selected_variant_buttons[key]=button
	var detail=hud._vbox(cols,10);detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var title=hud._hbox(detail,12)
	var variant_data:Dictionary=definition.variants.get(variant,definition.variants.red)
	var heading=HarborUI.heading(hud._label(str(definition.name)+" / "+str(variant_data.name),26,hud.PAPER));heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.add_child(heading)
	var inventory:Array=_matching_instances();var selected:Dictionary=_selected_instance()
	var instances:=OptionButton.new();instances.name="SkinInstanceSelector";instances.custom_minimum_size=Vector2(220,36);title.add_child(instances)
	if inventory.is_empty():instances.add_item("尚未收藏此款");instances.disabled=true
	else:
		for index in range(inventory.size()):
			var item:Dictionary=inventory[index];instances.add_item("#%06d · %.3f"%[int(item.serial),float(item.wear)]);instances.set_item_metadata(index,str(item.uid))
			if item.uid==skin_uid:instances.select(index)
		instances.item_selected.connect(func(index:int):skin_uid=str(instances.get_item_metadata(index));hud.rebuild_current_panel())
	var display:Dictionary=selected if not selected.is_empty() else SkinCollection.preview_skin(series,variant)
	preview=WeaponPreview.new();preview.name="SkinLargePreview";preview.configure(hud,_preview_entry(display),false,true);preview.custom_minimum_size=Vector2(430,260);detail.add_child(preview)
	var properties=hud._hbox(detail,20)
	for record in [["收藏编号","#%06d"%int(selected.serial) if not selected.is_empty() else "预览 / 未获得"],["磨损状态",SkinCollection.wear_label(float(selected.wear)) if not selected.is_empty() else "外观预览"],["款式类别","隐藏款" if variant_data.hidden else "常规款"],["伤害增幅","+20%" if variant_data.hidden else "+10%"]]:
		var field=hud._vbox(properties,3);field.size_flags_horizontal=Control.SIZE_EXPAND_FILL;field.add_child(hud._label(record[0],11,hud.MUTED));field.add_child(hud._label(record[1],15,hud.ORANGE))
	detail.add_child(hud._paragraph(str(definition.description),14,hud.MUTED))
	var guns:Array=_compatible_guns()
	var row=hud._hbox(detail,9);row.add_child(hud._label("应用到",13,hud.MINT))
	var selector:=OptionButton.new();selector.name="SkinGunSelector";selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL;selector.custom_minimum_size.y=36;row.add_child(selector)
	if guns.is_empty():gun_uid="";selector.add_item("未持有兼容枪械 · 可在商店购入");selector.disabled=true
	else:
		var found:bool=false
		for gun in guns:
			if str(gun.uid)==gun_uid:found=true
		if not found:gun_uid=str(guns[0].uid)
		for index in range(guns.size()):
			var gun:Dictionary=guns[index];var location:String="随身" if not state.get_item(str(gun.uid)).is_empty() else "仓库"
			selector.add_item("%s +%d · %s · %s"%[state.catalog[gun.id].name,int(gun.get("upgrade",0)),location,str(gun.uid).right(5)]);selector.set_item_metadata(index,str(gun.uid))
			if str(gun.uid)==gun_uid:selector.select(index)
		selector.item_selected.connect(func(index:int):gun_uid=str(selector.get_item_metadata(index));hud.rebuild_current_panel())
	var gun:Dictionary=game.expedition._find(state,gun_uid);var applied:Dictionary=GameCatalog.weapon_skin(gun)
	var equipped:bool=not selected.is_empty() and str(applied.get("uid",""))==skin_uid
	var actions=hud._hbox(detail,8)
	var equip:Button=hud._button("✓ 此实例已装配" if equipped else "应用当前皮肤",func():_apply(),true);equip.name="ApplySelectedSkin";equip.disabled=selected.is_empty() or gun.is_empty() or equipped;actions.add_child(equip)
	var remove:Button=hud._button("恢复枪械原貌",func():_remove());remove.name="RemoveSelectedSkin";remove.disabled=gun.is_empty() or applied.is_empty();actions.add_child(remove)
	actions.add_child(hud._button("前往枪械皮肤卡池",func():hud.base_ui.navigate("skin_pool")))
	instances.tooltip_text = "装配后生效。首领挑战采用统一武器属性。"
	# Re-evaluate with the newly selected compatible gun so mounted parts are visible immediately.
	preview.update_entry(_preview_entry(display))

func _apply()->void:
	var result:Dictionary=game.apply_skin(gun_uid,skin_uid);hud.notify(str(result.get("message","")));hud.rebuild_current_panel()
func _remove()->void:
	var result:Dictionary=game.remove_skin(gun_uid);hud.notify(str(result.get("message","")));hud.rebuild_current_panel()

func render_pool(parent:Node)->void:
	var title:HBoxContainer=hud._hbox(parent,10)
	title.add_child(HarborUI.heading(hud._label("枪械皮肤卡池",24,HarborUI.PAPER)))
	title.add_spacer(false)
	title.add_child(HarborUI.info_button(hud,"卡池概率",_pool_help,"概率"))
	var wide:bool=hud._workspace_content_size().x>=990
	var layout:BoxContainer=hud._hbox(parent,10) if wide else hud._vbox(parent,8)
	var series_rail:Container
	if wide:
		series_rail=hud._vbox(layout,4)
		series_rail.custom_minimum_size.x=145
	else:
		series_rail=HFlowContainer.new()
		layout.add_child(series_rail)
	for id:String in SkinCollection.series_defs():
		var model:Dictionary=SkinCollection.series_defs()[id]
		var button:=HarborUI.button(hud,str(model.name),func():
			series=id
			variant="red"
			skin_uid=""
			gun_uid=""
			hud.rebuild_current_panel()
		,id==series)
		button.name="SkinSeries_"+id
		series_rail.add_child(button)
	var exhibit_col:VBoxContainer=hud._vbox(layout,8)
	exhibit_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var definition:Dictionary=SkinCollection.series_defs()[series]
	var quote:Dictionary=game.expedition.skin_draw_quote(series,1)
	var selected: String = pool_variants.get(series, definition.hidden_variant)
	var finish: Dictionary = definition.variants[selected]
	var header: HBoxContainer = hud._hbox(exhibit_col, 10)
	header.add_child(HarborUI.heading(hud._label(str(definition.name), 32, HarborUI.PAPER)))
	var caption: Label = hud._label(str(finish.name) + ("  ·  隐藏款  ·  伤害 +20%" if finish.hidden else "  ·  常规款  ·  伤害 +10%"),15,Color(str(finish.color)))
	header.add_child(caption)
	var frame := Control.new()
	frame.name = "SkinPoolBackdrop"
	frame.clip_contents = true
	frame.custom_minimum_size.y = clampf(hud._workspace_content_size().y*(.5 if last_rewards.is_empty() else .30),204,428)
	exhibit_col.add_child(frame)
	var scene := TextureRect.new()
	scene.texture=Exhibit
	scene.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var display: VBoxContainer = hud._vbox(frame,3)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.offset_left=12
	display.offset_right=-12
	var showcase := WeaponPreview.new()
	showcase.name="SkinPoolExhibit"
	showcase.configure(hud,_showcase_entry(SkinCollection.preview_skin(series,selected)),false,true)
	showcase.custom_minimum_size=Vector2(220,100)
	showcase.size_flags_vertical=Control.SIZE_EXPAND_FILL
	showcase.transparent_stage=true
	display.add_child(showcase)
	var rail: HBoxContainer = hud._hbox(display, 6)
	rail.alignment=BoxContainer.ALIGNMENT_CENTER
	var slim: bool = hud._workspace_content_size().y < 700 or not last_rewards.is_empty()
	for id: String in definition.variants:
		var variant_data: Dictionary = definition.variants[id]
		var tone := Color(str(variant_data.color))
		var swatch: Button = hud._button("",_select_pool_variant.bind(id))
		swatch.name="PoolSwatch_"+id
		swatch.text = "◆" if variant_data.hidden else ""
		swatch.add_theme_font_size_override("font_size",12)
		swatch.add_theme_color_override("font_color", Color("24343a"))
		swatch.custom_minimum_size=Vector2(28,20 if slim else 26)
		for role in ["normal","hover","pressed","focus"]:
			var outline := HarborUI.PAPER if id==selected or role in ["focus","hover"] else HarborUI.INK
			var style := HarborUI.round_edges(HarborUI.panel_style(tone.darkened(.18),outline,0),10)
			style.set_border_width_all(2 if id==selected else 1)
			swatch.add_theme_stylebox_override(role,style)
		swatch.tooltip_text=str(variant_data.name)+(" · 隐藏款" if variant_data.hidden else " · 常规款")
		rail.add_child(swatch)
	_show_reveal(frame)
	var order:PanelContainer=hud._panel(layout)
	order.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("172a31"),HarborUI.BRASS,12))
	order.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if wide:order.custom_minimum_size.x=210
	var footer:VBoxContainer=hud._vbox(order,10)
	footer.add_child(HarborUI.heading(hud._label("系列工单",22,HarborUI.PAPER)))
	var balance: VBoxContainer = hud._vbox(footer,5)
	balance.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	balance.add_child(hud._paragraph("本池保底　%d / 80\n最多再 %d 抽必得皮肤" % [int(quote.get("pity",0)),int(quote.get("guarantee_in",80))],14,HarborUI.PAPER))
	var progress:=ProgressBar.new()
	progress.max_value=80
	progress.value=int(quote.get("pity",0))
	progress.show_percentage=false
	progress.custom_minimum_size.y=5
	progress.add_theme_stylebox_override("background",hud._style(hud.LINE,hud.LINE,0))
	progress.add_theme_stylebox_override("fill",hud._style(hud.ORANGE,hud.ORANGE,0))
	balance.add_child(progress)
	for count in [1,10]:
		var offer: Dictionary=game.expedition.skin_draw_quote(series,count)
		var price:int=offer.get("credits",0)
		var draw:Button=HarborUI.button(hud,("抽取一次  " if count==1 else "抽取十次  ")+hud._money(price),_draw.bind(count),count==10)
		draw.name="SkinDraw_%d"%count
		draw.disabled=not bool(offer.get("affordable",game.expedition.credits>=price))
		draw.tooltip_text="金币不足" if draw.disabled else "消耗本存档金币抽取"
		footer.add_child(draw)
	var recent:String="最近一次结果"+(" / "+str(SkinCollection.series_defs()[last_series].name) if SkinCollection.series_defs().has(last_series) else "")
	var head=hud._hbox(parent,12);head.add_child(hud._label(recent,15,hud.MINT));head.add_child(hud._button("查看皮肤收藏",func():hud.base_ui.navigate("skins")))
	if last_rewards.is_empty():return
	var grid:=GridContainer.new()
	grid.columns = clampi(floori((hud._workspace_content_size().x + 7) / 183.0), 1, 5)
	grid.add_theme_constant_override("h_separation",7);grid.add_theme_constant_override("v_separation",7);parent.add_child(grid)
	for reward in last_rewards:
		var card=hud._panel(grid);card.custom_minimum_size.x=176;var col=hud._vbox(card,3)
		if str(reward.get("kind",""))=="skin":
			var skin:Dictionary=reward.instance;var def:Dictionary=SkinCollection.series_defs()[str(skin.series)];var art:=WeaponPreview.new();art.configure(hud,_showcase_entry(skin));art.custom_minimum_size=Vector2(150,40);col.add_child(art)
			col.add_child(hud._label(str(def.variants[skin.variant].name)+( " · 保底" if reward.get("pity",false) else ""),12,hud.ORANGE));col.add_child(hud._label("#%06d · %.3f"%[skin.serial,skin.wear],11,hud.MUTED))
		else:
			var item:Dictionary=reward.get("item",{});var icon:=GameHUD.ItemIcon.new();icon.setup(state,game);icon.entry=item;icon.custom_minimum_size=Vector2(150,40);col.add_child(icon)
			col.add_child(hud._label(str(state.catalog.get(item.get("id",""),{}).get("name","弹药"))+" ×30",12,GameCatalog.quality_color(item)))
			col.add_child(hud._label(GameCatalog.quality_name(item)+" · 已入仓",11,hud.MUTED))

func _select_pool_variant(id: String) -> void:
	pool_variants[series]=id
	hud.rebuild_current_panel()

func _pool_help(parent: Node) -> void:
	parent.add_child(hud._paragraph("单抽皮肤概率为 1%。连续 79 抽未获得皮肤时，第 80 抽必得任意皮肤。获得皮肤后，本卡池的保底重新累计。", 14, HarborUI.PAPER))
	parent.add_child(hud._paragraph("抽到皮肤时，八款等概率。隐藏款占皮肤的 12.5%，在非保底抽取中的综合概率为 0.125%。", 14, HarborUI.MUTED))
	parent.add_child(hud._paragraph("弹药奖励为 30 发本枪口径弹药。弹药池内白 / 绿 / 蓝 / 紫 / 金 / 红 / 彩依次为 59.95% / 23% / 10% / 5% / 1.8% / 0.2% / 0.05%。", 14, HarborUI.MUTED))

func _show_reveal(frame: Control) -> void:
	var seconds := (Time.get_ticks_msec()-reveal_started_ms)/1000.0
	if seconds >= Reveal.DURATION or last_rewards.is_empty() or last_series!=series:return
	var winner: Dictionary = last_rewards.front()
	var rank := -1
	for candidate: Dictionary in last_rewards:
		var priority := (9 if candidate.instance.hidden else 8) if candidate.kind=="skin" else int(candidate.item.rarity)
		if priority>rank:
			rank=priority
			winner=candidate
	var art := Reveal.new()
	var weapon: Dictionary={}
	var label: String
	var tone: Color
	if winner.kind=="skin":
		var instance: Dictionary=winner.instance
		var finish: Dictionary=SkinCollection.series_defs()[series].variants[instance.variant]
		weapon=_showcase_entry(instance)
		label=("隐藏外观  ·  " if instance.hidden else "新获外观  ·  ")+str(finish.name)
		tone=Color(str(finish.color))
	else:
		label=GameCatalog.quality_name(winner.item)+"  ·  "+str(GameCatalog.items()[winner.item.id].name)+" ×"+str(winner.item.qty)
		tone=GameCatalog.quality_color(winner.item)
	art.name="SkinRewardReveal"
	art.configure(winner,weapon,label,tone,seconds,frame.get_theme_default_font())
	frame.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw(count:int)->void:
	var result:Dictionary=game.draw_skins(series,count)
	if bool(result.get("ok",false)):
		last_rewards=result.get("rewards",[]).duplicate(true)
		last_series=series
		reveal_started_ms=Time.get_ticks_msec()
	hud.notify(str(result.get("message","")));hud.rebuild_current_panel()
