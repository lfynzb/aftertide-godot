extends RefCounted
## The harbour's field charts and cargo receipts.
const UI := preload("res://scripts/lighthouse_ui.gd")
const Elements := preload("res://scripts/elemental.gd")
const RacingCourse := preload("res://scripts/racing_course.gd")
const Atlas := preload("res://scripts/raid_atlas_layout.gd")
const EastAnnex := preload("res://scripts/raid_east_annex.gd")
const PAPER := Color("f0e7d2")
const INK := Color("283d36")
const RUBRIC := Color("924530")
const RULE := Color("a39574")

class Chart extends Control:
	var zone := "dam"
	var offer: Dictionary
	var pinned := false

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var region: Dictionary=Atlas.REGIONS.get(zone,{})
		if region.is_empty() or size.x<95 or size.y<140:return
		var annex: Dictionary = EastAnnex.DATA[zone]
		var extent: Vector2=annex.size
		var factor := minf((size.x-22)/extent.x,(size.y-72)/extent.y)
		var frame := Rect2((size-extent*factor)*.5,extent*factor)
		var ink := Color("25483f")
		var typeface:=get_theme_default_font()
		var paper:=frame.grow(10).grow_side(SIDE_TOP,27).grow_side(SIDE_BOTTOM,22)
		draw_rect(Rect2(paper.position+Vector2(4,5),paper.size),Color("0b191c88"))
		draw_rect(paper,Color("ded2b2f5"))
		for side in [-1,1]:
			var x:=frame.position.x+frame.size.x*(.5+float(side)*.25)
			draw_line(Vector2(x,paper.position.y+3),Vector2(x,paper.end.y-3),Color("8b77582d"),1)
			draw_line(Vector2(x+2,paper.position.y+3),Vector2(x+2,paper.end.y-3),Color("fbf3d66c"),1)
		draw_rect(frame,Color("a69e83"),false,1)
		for i in range(1,8):
			var x:=frame.position.x+frame.size.x*i/8
			var y:=frame.position.y+frame.size.y*i/8
			draw_line(Vector2(x,frame.position.y),Vector2(x,frame.end.y),Color("80806b55"))
			draw_line(Vector2(frame.position.x,y),Vector2(frame.end.x,y),Color("80806b55"))
		var old_size:Vector2=RaidCatalog.maps()[zone].size
		var annex_start:=frame.position + Vector2(old_size.x*factor,0)
		draw_rect(Rect2(annex_start,Vector2(frame.end.x-annex_start.x,frame.size.y)), Color("b3a07344"))
		var terrain:Dictionary=EastAnnex.terrain(zone,old_size)
		for kind: String in ["water","aprons","decks"]:
			var pigment:Color=Color("80998f") if kind=="water" else Color("cfbea0")
			for shape: PackedVector2Array in terrain[kind]:
				var projected:=PackedVector2Array()
				for vertex: Vector2 in shape: projected.append(frame.position+vertex*factor)
				if not Geometry2D.triangulate_polygon(projected).is_empty():draw_colored_polygon(projected,pigment)
		for water: Rect2 in region.water:
			draw_rect(Rect2(frame.position+water.position*factor,water.size*factor),Color("80998f"))
		for bridge: Rect2 in region.bridges:
			draw_rect(Rect2(frame.position+bridge.position*factor,bridge.size*factor),Color("f3e4c0"))
		for road: PackedVector2Array in EastAnnex.surface_roads(zone):
			var path:=PackedVector2Array()
			for point: Vector2 in road:path.append(frame.position+point*factor)
			var access := EastAnnex.is_access_road(zone, road)
			draw_polyline(path,Color("9e9076") if access else Color("846e51"),1.0 if access else 2.0,true)
		for site: Array in region.sites + annex.sites:
			var footprint: Vector2=site[3]*factor
			var rect:=Rect2(frame.position+site[2]*factor-footprint*.5,footprint)
			var eastern:=str(site[0]).begins_with("plan_site_")
			_site_mark(rect, str(site[4]), eastern, ink)
		for gate: Vector2 in annex.gates:
			var center:=frame.position+gate*factor
			draw_arc(center,4.2,-PI*.8,PI*.8,15,RUBRIC,1.5,true)
			draw_line(center+Vector2(-3,0),center+Vector2(5,0),RUBRIC,1.5)
		if frame.size.x>400:
			draw_string(typeface,Vector2(annex_start.x+2,frame.position.y+15),str(annex.name),HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
		var origin: Vector2=frame.position+region.spawn*factor
		draw_circle(origin,4.5,Color("223b33"),true,-1,true)
		for exit: Vector2 in region.exits:
			var center:=frame.position+exit*factor
			draw_rect(Rect2(center-Vector2(3,3),Vector2(6,6)),ink,false,1.5)
		for i in offer.get("points",[]).size():
			var center:Vector2=frame.position+offer.points[i]*factor
			if pinned:draw_arc(center,9,0,TAU,28,RUBRIC,1,true)
			draw_circle(center,4.0,RUBRIC,true,-1,true)
		if size.x>210 and not offer.get("points",[]).is_empty():
			var tip:Vector2=frame.position+offer.points[0]*factor
			var name_width:=80
			var pin_x:=clampf(tip.x+16,frame.position.x+3,frame.end.x-name_width)
			var pin_y:=clampf(tip.y-24,frame.position.y+16,frame.end.y-8)
			draw_line(tip,Vector2(pin_x+4,pin_y-2),RUBRIC,1.5,true)
			draw_rect(Rect2(Vector2(pin_x,pin_y-15),Vector2(name_width,19)),Color("f7e5bdec"))
			draw_string(typeface,Vector2(pin_x+4,pin_y),str(offer.get("title","委托")),HORIZONTAL_ALIGNMENT_LEFT,-1,12,RUBRIC)
		var compass:=Vector2(frame.end.x-15,frame.position.y-12)
		draw_colored_polygon(PackedVector2Array([compass+Vector2(0,-8),compass+Vector2(-3,5),compass+Vector2(3,5)]),ink)
		draw_string(typeface, frame.position+Vector2(0,-9), str(RaidCatalog.maps()[zone].name)+" · 测绘图",HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)
		draw_string(typeface,Vector2(frame.position.x,frame.end.y+17),"● 登陆   □ 撤离",HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
		draw_string(typeface,Vector2(frame.position.x+88,frame.end.y+17),"● 任务地标",HORIZONTAL_ALIGNMENT_LEFT,-1,12,RUBRIC)

	func _site_mark(rect: Rect2, profile: String, eastern: bool, ink: Color) -> void:
		var fill:=Color("be955e") if eastern else Color("969b7f")
		var center:=rect.get_center()
		var radius:=minf(rect.size.x,rect.size.y)*.34
		if profile in ["fuel","tools"]:
			draw_rect(rect,fill)
			draw_rect(rect,ink,false,1)
			draw_circle(center,radius,ink,false,1,true)
		elif profile=="medical":
			draw_rect(rect,fill)
			draw_line(center-Vector2(radius,0),center+Vector2(radius,0),ink,2)
			draw_line(center-Vector2(0,radius),center+Vector2(0,radius),ink,2)
		elif profile=="tech":
			draw_rect(rect,fill)
			draw_rect(rect,ink,false,1)
			draw_rect(rect.grow(-minf(2,radius*.5)),ink,false,1)
		else:
			draw_rect(rect,fill)
			draw_rect(rect,ink,false,1)
			draw_line(Vector2(rect.position.x+2,center.y),Vector2(rect.end.x-2,center.y),ink,1)

static func _paper(parent: Control,hud) -> VBoxContainer:
	var sheet:=PanelContainer.new()
	sheet.add_theme_stylebox_override("panel",UI.panel_style(PAPER,RULE,12))
	parent.add_child(sheet)
	return hud._vbox(sheet,5)

static func garage(parent: Control,ui) -> void:
	var hud=ui.hud
	const Race = preload("res://scripts/racing_mode.gd")
	var cars:Array=ui.racing._collected_cars(ui.game.expedition)
	var selected:String=ui.racing.selected_car
	if selected not in cars:
		selected=cars[0] if not cars.is_empty() else ""
	var stage:=Race.GarageBackdrop.new()
	stage.name="PortGarage"
	stage.scene=Race.GARAGE_SCENE
	stage.accent=UI.BRASS
	stage.left_width=64
	stage.right_width=12
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if not selected.is_empty():
		stage.definition=RaidCatalog.collectibles()[selected]
		stage.car={"id":selected,"rarity":stage.definition.rarity,"qty":1}
		stage.vehicle_art=load(Race.GARAGE_ATLAS_PATH)
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.resized.connect(stage.queue_redraw)
	parent.add_child(stage)
	var inset:=MarginContainer.new()
	stage.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:inset.add_theme_constant_override("margin_"+side,30)
	var body:VBoxContainer=hud._vbox(inset,12)
	body.add_child(UI.heading(hud._label("港口车库" if selected.is_empty() else str(stage.definition.name),40,UI.PAPER)))
	body.add_spacer(false)
	body.add_child(hud._label("已入藏 %d 辆   ·   %d 条赛道"%[cars.size(),RacingCourse.TRACKS.size()],16,UI.MUTED))
	var links:HBoxContainer=hud._hbox(body,10)
	for route in [["选择赛道","racing"],["车模与单车成就","car_collection"]]:
		var button:=UI.button(hud,route[0],ui._activate_route.bind(route[1]),route[1]=="racing")
		button.name="Garage_"+str(route[1])
		links.add_child(button)

static func settlement(parent: Control,ui,report: Dictionary) -> void:
	var hud=ui.hud
	var compact:bool=hud._workspace_content_size().x<1050
	var form := _paper(parent,hud)
	form.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var heading: HBoxContainer = hud._hbox(form, 10)
	var region := str(RaidCatalog.maps().get(report.get("map","dam"),{}).get("name","行动区域"))
	heading.add_child(hud._label("%s　／　%s　／　第 %d 次行动" % [region, RaidCatalog.tier_label(str(report.get("tier","normal")),int(report.get("depth",0))), int(report.get("raid",0))], 13, INK))
	heading.add_spacer(false)
	var stamp:=PanelContainer.new()
	stamp.add_theme_stylebox_override("panel",UI.panel_style(Color.TRANSPARENT,RUBRIC,5))
	heading.add_child(stamp)
	stamp.add_child(hud._label("已靠港",17,RUBRIC))
	form.add_child(UI.heading(hud._label("港务交接单",36,INK)))
	var voyage := "击败 %d　·　%02d:%02d" % [int(report.get("kills",0)),int(report.get("duration",0))/60,int(report.get("duration",0))%60]
	if report.get("tier","")=="no_return" and int(report.get("bosses_total",0))>0:
		voyage += "　·　首领 %d / %d" % [int(report.get("bosses_defeated",0)),int(report.bosses_total)]
	if report.has("no_return_unlocked_rank"):
		voyage += "　·　无人生还 %d 档已解锁" % int(report.no_return_unlocked_rank)
	form.add_child(hud._label(voyage,14,INK))
	form.add_child(HSeparator.new())
	var body: HBoxContainer = hud._hbox(form,18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var manifest: VBoxContainer = hud._vbox(body,6)
	manifest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manifest.size_flags_stretch_ratio = 1.15
	var featured:Dictionary=report.get("featured_item",{})
	if featured.is_empty() and int(report.get("raid",0))>0:
		var best:=-1
		var first:=false
		for entry:Dictionary in ui.state.inventory:
			if int(entry.get("raid_found",0))!=int(report.raid):continue
			var debut:bool=entry.id in report.get("new_collections",[])
			var value:=GameCatalog.sale_value(entry)
			if (debut and not first) or (debut==first and value>best):
				best=value
				first=debut
				featured=entry
	var item_def:Dictionary=ui.state.catalog.get(featured.get("id",""),{})
	if not item_def.is_empty():
		var stage:=Control.new()
		stage.custom_minimum_size.y=110 if compact else 145
		stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
		manifest.add_child(stage)
		UI.scene(stage,false,.60,"res://assets/ui/harbor_gear/salvage-exhibit.webp")
		var icon=ui._item_art(stage,featured,Vector2.ZERO)
		icon.name="ManifestSpecimen"
		icon.show_quality_frame=false
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.anchor_left=.18;icon.anchor_right=.82;icon.anchor_top=.12;icon.anchor_bottom=.82
		manifest.add_child(UI.heading(hud._paragraph(str(item_def.name),24,INK)))
		var debut:bool=featured.id in report.get("new_collections",[])
		manifest.add_child(hud._paragraph(("首次入藏   ·   " if debut else "带回实物   ·   ")+hud._money(GameCatalog.sale_value(featured)),15,RUBRIC))
	else:
		manifest.add_child(hud._label("本次未带回新物资",18,INK))
	var ledger: VBoxContainer = hud._vbox(body,5)
	ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var known := bool(report.get("entry_value_known",report.has("entry_value")))
	var carried := int(report.get("carried_value",0))
	var brought := int(report.get("entry_value",0))
	var fee := int(report.get("entry_fee",0))
	var insurance := int(report.get("insurance_premium",0))
	var payout := int(report.get("insurance_payout",0))
	var net := int(report.get("net_value",carried+payout-brought-fee-insurance))
	for line: Array in [
		["带入估值", hud._money(brought) if known else "旧局未记录"],
		["带出估值", hud._money(carried)],
		["门票 / 保费 / 赔付", "%s / %s / %s" % [hud._money(fee), hud._money(insurance), hud._money(payout)]],
		["本次净收益", ("+" if net>0 else "")+hud._money(net) if known else "旧局未记录"]]:
		var receipt_line: HBoxContainer = hud._hbox(ledger,10)
		receipt_line.add_child(hud._label(line[0],14,INK))
		receipt_line.add_spacer(false)
		var value: Label = hud._label(line[1],16,INK)
		if line[0]=="本次净收益":
			value.name="SettlementNetProfit"
			value.add_theme_color_override("font_color", RUBRIC if known and net<0 else Color("305e50"))
		receipt_line.add_child(value)
		ledger.add_child(HSeparator.new())
	var uid := str(featured.get("uid",""))
	if not uid.is_empty():
		if not ui.state.get_item(uid).is_empty():
			var store := UI.button(hud,"保留此件并入库",ui.game.store_base_item.bind(uid),true)
			store.name = "ManifestStoreSpecimen"
			ledger.add_child(store)
		else:
			var stored: bool = ui.game.expedition.warehouse.any(func(entry):return str(entry.get("uid",""))==uid)
			ledger.add_child(hud._label("此件已入库" if stored else "此件已交接",14,INK))
	var memo: VBoxContainer = hud._vbox(parent,4)
	var job:Dictionary=report.get("contract",{})
	if not report.get("forge",{}).is_empty():
		var file: VBoxContainer=hud._scroll(memo,105 if compact else 128)
		ui.forge_ui.receipt(file,ui,report)
	elif not job.is_empty():
		memo.add_child(UI.heading(hud._paragraph(str(job.get("title","战区委托")),23,UI.PAPER)))
		memo.add_child(hud._paragraph(str(job.cargo)+" · "+("已交付" if job.get("delivered",false) else "未交付"),15,UI.AMBER))
		if job.get("delivered",false):
			var id:=str(job.get("element",""))
			if Elements.ELEMENTS.has(id) and int(job.get("cores",0))>0:
				memo.add_child(hud._label(str(Elements.ELEMENTS[id].name)+"核心 +"+str(job.cores),17,UI.PAPER))
				memo.add_child(hud._paragraph(_next_awakening(ui,id),13,UI.MUTED))
	else:
		memo.hide()
	var actions:=HFlowContainer.new()
	parent.add_child(actions)
	for button in [
		UI.button(hud,"再次出发 →",ui.game.open_base_panel.bind("deploy")),
		UI.button(hud,"物资明细",ui.show_settlement_details.bind(true)),
		UI.button(hud,"批量出售…",ui._open_bulk_sale.bind(false)),
		UI.button(hud,"存入仓库",ui.game.store_all_base),
		UI.button(hud,"返回大厅　→",ui.game.open_base_panel.bind("home"),true)]:
		actions.add_child(button)
	actions.get_child(1).name="SettlementShowDetails"
	actions.get_child(2).name="SettlementSaleScope"

static func _next_awakening(ui,element:String) -> String:
	var next:=1
	var target:=""
	var mastered:=false
	var gear:Array=ui.state.inventory+ui.game.expedition.warehouse
	for item:Dictionary in gear:
		if int(item.get("upgrade",0))<100 or str(ui.state.catalog.get(item.id,{}).get("kind","")) not in ["melee","gun"]:continue
		if item.get("element","") not in ["",element]:continue
		var stage:=Elements.stage(item)
		if stage==5:
			mastered=true
			continue
		if stage>=next-1 or item.get("uid","")==ui.elemental_ui.selected_uid:
			next=stage+1
			target=str(ui.state.catalog[item.id].name)+" · "
			if item.get("uid","")==ui.elemental_ui.selected_uid:break
	if target.is_empty() and mastered:return str(Elements.ELEMENTS[element].name)+"武器已完成五阶觉醒"
	var cost:int=Elements.STAGES[next].cores
	var need:=maxi(0,cost-int(ui._owned_material(Elements.ELEMENTS[element].core)))
	if target.is_empty():target="准备 +100 武器 · "
	return "%s%s%s还差 %d 枚"%[target,Elements.ELEMENTS[element].name,Elements.STAGES[next].name,need] if need>0 else "%s%s%s核心已集齐"%[target,Elements.ELEMENTS[element].name,Elements.STAGES[next].name]
