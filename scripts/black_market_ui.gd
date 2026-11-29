extends RefCounted

const Desk := preload("res://scripts/harbor_stationery.gd")
const UI := preload("res://scripts/lighthouse_ui.gd")
const Chapters := preload("res://scripts/forge_chapters.gd")
const Barter := preload("res://scripts/harbor_barter.gd")

var common := false
var product := "forge_dam_ammo"
var selected_material := ""

func open_region(ui, zone:String) -> void:
	common=false
	product=Chapters.item_id(zone,"ammo")
	selected_material=""
	ui.navigate("black_market")

func choose(ui, id:String) -> void:
	product=id
	selected_material=""
	ui.hud.rebuild_current_panel()

func choose_family(ui, use_common:bool) -> void:
	common=use_common
	choose(ui,"ammo_556" if common else Chapters.item_id("dam","ammo"))

func render(parent:Control, ui) -> void:
	var hud=ui.hud
	var catalog: Dictionary=ui.state.catalog
	var title:HBoxContainer=hud._hbox(parent,14)
	title.add_child(UI.heading(hud._label("港口黑市",24,UI.PAPER)))
	var tabs:=HFlowContainer.new()
	title.add_child(tabs)
	tabs.add_child(UI.button(hud,"地区限定弹",choose_family.bind(ui,false),not common))
	tabs.add_child(UI.button(hud,"常规彩弹",choose_family.bind(ui,true),common))
	var models:Array=Barter.CALIBERS.keys() if common else Chapters.ZONES.map(func(zone):return Chapters.item_id(zone,"ammo"))
	var narrow:bool=hud._workspace_content_size().x<760
	var sheet:BoxContainer=hud._vbox(parent,10) if narrow else hud._hbox(parent,14)
	sheet.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if narrow:
		var dropdown:=OptionButton.new()
		sheet.add_child(dropdown)
		for i in models.size():
			dropdown.add_item(_title(models[i],catalog))
			if models[i]==product:dropdown.select(i)
		dropdown.item_selected.connect(func(index:int):choose(ui,models[index]))
	else:
		var rail:PanelContainer=ui._card(sheet)
		rail.custom_minimum_size.x=200
		var shelf:VBoxContainer=hud._scroll(rail,0)
		for id:String in models:
			var option:=UI.button(hud,_title(id,catalog),choose.bind(ui,id),id==product)
			option.name="MarketProduct_"+id
			option.alignment=HORIZONTAL_ALIGNMENT_LEFT
			shelf.add_child(option)
	var counter:PanelContainer=ui._card(sheet,UI.BRASS)
	var wide:bool=hud._workspace_content_size().x>=1050
	counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	counter.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var counter_view:VBoxContainer=hud._scroll(counter,0)
	var exchange_view:BoxContainer=hud._hbox(counter_view,12) if wide else hud._vbox(counter_view,8)
	var specimen:VBoxContainer=hud._vbox(exchange_view,8)
	specimen.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	specimen.size_flags_stretch_ratio=1.35
	var preview:=_display_product(specimen,ui)
	var terms:=Desk.inset(exchange_view,hud,10)
	terms.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
	terms.get_parent().size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	terms.add_child(UI.heading(hud._label("兑换收据",23,Desk.INK)))
	var batch:=Barter.batch_size(product,catalog)
	var origin:String=catalog[product].get("forge_region","")
	specimen.add_child(UI.heading(hud._label("黑市收购" if common else str(RaidCatalog.maps()[origin].name)+" · 地区收购",18,UI.PAPER)))
	_show_accepted_treasures(specimen,ui,catalog)
	var red_amount:=batch * Barter.batches_per_treasure(product,5)
	var prism_amount:=batch * Barter.batches_per_treasure(product,6)
	terms.add_child(hud._paragraph("红藏 1 件换 %d 发　／　彩藏 1 件换 %d 发"%[red_amount,prism_amount],15,Desk.INK))
	var payments:=Barter.payments(ui.game.expedition,product,catalog)
	var selector:=OptionButton.new()
	selector.name="MarketPayment"
	selector.custom_minimum_size.y=36
	selector.clip_text=true
	terms.add_child(selector)
	for payment:Dictionary in payments:
		var quality := "彩藏" if payment.quality == 6 else "红藏"
		selector.add_item("%s · %s（可用 %d 件）　→　%d 发"%[payment.name,quality,payment.available,payment.qty])
		selector.set_item_metadata(selector.item_count-1,payment.key)
	if payments.is_empty():
		selector.add_item("仓库中没有符合条件的未锁定藏品")
		selector.disabled=true
	elif not selected_material.is_empty():
		selector.select(-1)
		for i in payments.size():
			if payments[i].key == selected_material:
				selector.select(i)
				break
		if selector.selected == -1:
			selector.text="请选择要交付的藏品"
	var receipt:Label=hud._paragraph("",15,Desk.PENCIL)
	terms.add_child(receipt)
	var trade:=UI.button(hud,"确认兑换并入库",func():
		var index:=selector.selected
		if index<0 or index>=payments.size():return
		selected_material=payments[index].key
		for current: Dictionary in Barter.payments(ui.game.expedition,product,catalog):
			if current.key == selected_material:
				var result:String=ui.game.exchange_black_market(product,str(current.uid))
				ui.forge_ui.outcome(ui,result,"%d 发%s已入库。"%[current.qty,_title(product,catalog)])
				return
		ui.forge_ui.outcome(ui,"选中的藏品已用完或已锁定，请重新选择。","")
	,true)
	trade.name="BlackMarketExchange"
	terms.add_child(trade)
	var update:=func(index:int):
		trade.disabled=index<0 or index>=payments.size()
		if trade.disabled:
			preview.material_icon.visible=false
			preview.material_name.text="待交付"
			preview.ammo_name.text=_title(product,catalog)
			receipt.text="请从仓库选择一件可交付藏品。" if not payments.is_empty() else "仓库中缺少此单接受的未锁定藏品。"
		else:
			var payment:Dictionary=payments[index]
			selected_material=payment.key
			preview.material_icon.entry={"id":payment.id,"qty":1,"rarity":payment.quality}
			preview.material_icon.show()
			preview.material_icon.queue_redraw()
			preview.material_name.text=str(payment.name)+" ×1"
			preview.ammo_name.text=_title(product,catalog)+" ×"+str(payment.qty)
			receipt.text="交付 1 件%s，领取 %d 发%s。"%[payment.name,payment.qty,_title(product,catalog)]
	update.call(selector.selected)
	selector.item_selected.connect(update)

func _title(id:String,catalog:Dictionary) -> String:
	var data:Dictionary=catalog[id]
	return str(data.name) if common else str(Chapters.REGIONS[data.forge_region].station)+" · "+str(data.name)

func _display_product(parent:Control,ui) -> Dictionary:
	var exhibit:=Control.new()
	exhibit.name="BlackMarketSpecimen"
	exhibit.clip_contents=true
	exhibit.custom_minimum_size.y=clampf(ui.hud._workspace_content_size().y*.43,198,345)
	parent.add_child(exhibit)
	var photo:=UI.scene(exhibit,false,.60,"res://assets/ui/aftertide/outfitter.jpg")
	photo.modulate=Color(.59,.61,.58)
	var balance:=Desk.Balance.new()
	exhibit.add_child(balance)
	balance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var labels:Array[Label]=[]
	var icons:Array[Control]=[]
	for i in 2:
		var sample:GameHUD.ItemIcon=ui._item_art(exhibit,{"id":product,"qty":1,"rarity":6},Vector2.ZERO)
		sample.show_quality_frame=false
		sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sample.anchor_left=.06+.50*i
		sample.anchor_right=.44+.50*i
		sample.anchor_top=.23
		sample.anchor_bottom=.70
		icons.append(sample)
		var tag:Label=ui.hud._label("",13,UI.PAPER)
		tag.clip_text=true
		tag.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_stylebox_override("normal",UI.panel_style(Color("152429ed"),UI.BRASS,3))
		exhibit.add_child(tag)
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tag.anchor_left=.01+i*.50
		tag.anchor_right=.49+i*.50
		tag.anchor_top=.86
		tag.anchor_bottom=.99
		labels.append(tag)
	var title:=UI.heading(ui.hud._label("黑市换弹窗口",21,UI.PAPER))
	exhibit.add_child(title)
	title.position=Vector2(12,9)
	var stats:=GameCatalog.ammo_stats(6,product)
	exhibit.tooltip_text="伤害 ×%.2f　穿甲 %d 点"%[stats.damage_mult,int(stats.penetration)]
	return {"material_icon":icons[0],"material_name":labels[0],"ammo_name":labels[1]}

func _show_accepted_treasures(parent:Control,ui,catalog:Dictionary) -> void:
	var ids:Array=Barter.COMMON_TREASURES if common else []
	if not common:
		var origin:String=catalog[product].forge_region
		for id:String in catalog:
			var data:Dictionary=catalog[id]
			if data.get("zone","")==origin and Barter.batches_for(product,{"id":id,"rarity":data.get("rarity",0)},catalog)>0:
				ids.append(id)
	var strip:=HFlowContainer.new()
	parent.add_child(strip)
	for id:String in ids:
		var data:Dictionary=catalog[id]
		var tile:=PanelContainer.new()
		tile.tooltip_text=str(data.name)
		tile.add_theme_stylebox_override("panel",UI.panel_style(Color("182c2c"),UI.LINE,4))
		strip.add_child(tile)
		var stack:=VBoxContainer.new()
		tile.add_child(stack)
		var sample:GameHUD.ItemIcon=ui._item_art(stack,{"id":id,"rarity":data.rarity,"qty":1},Vector2(77,48))
		sample.show_quality_frame=false
		var label:Label=ui.hud._label(data.name,12,UI.PAPER)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(label)
