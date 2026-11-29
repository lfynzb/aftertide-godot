extends RefCounted

const Pets:=preload("res://scripts/pet_catalog.gd")
const Harbor:=preload("res://scripts/lighthouse_ui.gd")
const HAVEN:=preload("res://assets/ui/aftertide/pet_haven.webp")
var selection:=""
var _buttons:Dictionary={}
var _portrait:Portrait
var _name:Label
var _state:Label
var _description:Label
var _source:Label
var _action:Button
var _hud

class LockBadge extends Control:
	func _draw()->void:
		draw_circle(Vector2(10,10),9,Color("162522",.93))
		draw_arc(Vector2(10,8.6),2.8,PI,TAU,12,Harbor.PAPER,1.5,true)
		draw_rect(Rect2(6,8.6,8,6),Harbor.PAPER)
		draw_circle(Vector2(10,11),.85,Color("273832"))

class Portrait extends Control:
	var pet:=""
	func _draw()->void:
		if size.x<1 or size.y<1:return
		var scale_factor:=maxf(size.x/HAVEN.get_width(),size.y/HAVEN.get_height())
		var portion:=size/scale_factor
		draw_texture_rect_region(HAVEN,Rect2(Vector2.ZERO,size),Rect2((HAVEN.get_size()-portion)*Vector2(.5,.62),portion))
		if pet.is_empty():return
		var height:=minf(size.y*.77,size.x*.72)
		var center:=Vector2(size.x*.50,size.y*.89)
		draw_set_transform(center,0,Vector2(1,.22))
		draw_circle(Vector2.ZERO,height*.28,Color("14201e",.48))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(Pets.texture(pet),Rect2(center-Vector2(height*.5,height*.96),Vector2.ONE*height),false)
		draw_rect(Rect2(Vector2.ZERO,size),Color("776749"),false,1)

func reset()->void:
	selection=""
	_buttons.clear()

func render(page:VBoxContainer,hud)->void:
	_hud=hud
	var expedition:ExpeditionState=hud.game.expedition
	if not Pets.PETS.has(selection):selection=expedition.equipped_pet if expedition.owns_pet(expedition.equipped_pet) else "corgi"
	_buttons.clear()
	var header:HBoxContainer=hud._hbox(page,10)
	header.add_child(Harbor.heading(hud._label("宠物图鉴",27,Harbor.PAPER)))
	header.add_spacer(false)
	var count:=0
	for id:String in Pets.PETS:
		if expedition.owns_pet(id):count+=1
	header.add_child(hud._label("已获得 %d / %d"%[count,Pets.PETS.size()],15,Harbor.AMBER))
	var body:HBoxContainer=hud._hbox(page,12)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var compact:bool=hud._workspace_content_size().x<1040
	var cols:=3 if compact else 4
	var shelf:VBoxContainer=hud._scroll(body,0)
	var scroll:=shelf.get_parent() as ScrollContainer
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio=.96
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var grid:=GridContainer.new()
	grid.columns=cols
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	shelf.add_child(grid)
	for id:String in Pets.PETS:
		var b:=Button.new()
		b.name="PetChoice_"+id
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(78,91 if compact else 102)
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		b.pressed.connect(_select.bind(id))
		grid.add_child(b)
		var art:=TextureRect.new()
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		art.texture=Pets.texture(id)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_top=3;art.offset_bottom=-24
		var lock:=LockBadge.new()
		lock.name="Lock"
		lock.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(lock)
		lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		lock.offset_left=-23;lock.offset_right=-3;lock.offset_top=3;lock.offset_bottom=23
		var title:Label=hud._label(Pets.PETS[id][0],13,Harbor.PAPER)
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		title.offset_top=-25;title.offset_bottom=-3
		_buttons[id]=b
		Harbor.animate_choice(b,"visual",1.035,art)
	var detail:VBoxContainer=hud._vbox(body,7)
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio=1.18
	_portrait=Portrait.new()
	_portrait.name="PetPortrait"
	_portrait.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_portrait.custom_minimum_size=Vector2(120,90)
	_portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	detail.add_child(_portrait)
	var labels:HBoxContainer=hud._hbox(detail,5)
	_name=Harbor.heading(hud._label("",24,Harbor.PAPER))
	labels.add_child(_name);labels.add_spacer(false)
	_state=hud._label("",14,Harbor.AMBER);labels.add_child(_state)
	_description=hud._paragraph("",15,Harbor.PAPER);detail.add_child(_description)
	_source=hud._paragraph("",14,Harbor.MUTED);_source.name="PetSource";detail.add_child(_source)
	_action=Harbor.button(hud,"",_change_equipped,true)
	_action.name="PetEquip"
	detail.add_child(_action)
	_select(selection)

func _select(id:String)->void:
	selection=id
	var expedition:ExpeditionState=_hud.game.expedition
	for key:String in _buttons:
		var b:Button=_buttons[key]
		var selected:=key==id
		b.get_node("Lock").visible=not expedition.owns_pet(key)
		var border:=Harbor.AMBER if selected else Color("405851")
		var fill:=Color("2c3c38") if selected else Color("1b2b2b")
		b.add_theme_stylebox_override("normal",Harbor.round_edges(Harbor.panel_style(fill,border,2),6))
		b.add_theme_stylebox_override("hover",Harbor.round_edges(Harbor.panel_style(fill.lightened(.07),Harbor.AMBER,2),6))
		b.tooltip_text=Pets.PETS[key][0]+(" · 跟随中" if key==expedition.equipped_pet else " · 已获得" if expedition.owns_pet(key) else " · 待解锁")
	_portrait.pet=id;_portrait.queue_redraw()
	_name.text=Pets.PETS[id][0]
	_description.text=Pets.PETS[id][1]
	_source.text=Pets.source_text(id)
	var owned:=expedition.owns_pet(id)
	var equipped:=expedition.equipped_pet==id
	_state.text="跟随中" if equipped else "已获得" if owned else "未获得"
	_action.disabled=not owned
	_action.text="收回伙伴" if equipped else "携带出战" if owned else "尚未解锁"

func _change_equipped()->void:
	var expedition:ExpeditionState=_hud.game.expedition
	var chosen:="" if expedition.equipped_pet==selection else selection
	_hud.game.select_companion(chosen)
	_select(selection)
