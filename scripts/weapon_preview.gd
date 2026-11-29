class_name WeaponPreview
extends Control

signal slot_selected(slot:String)
var entry:Dictionary={}
var show_slots:bool=false
var selected_slot:String="optic"
var owner_hud
var slot_buttons:Dictionary={}
var art_script:Script
var _last_size:Vector2=Vector2.ZERO
var workbench := false
var transparent_stage := false
var animated:bool=false
var animation_time:float=-1.0
var _animation_elapsed:float=0.0
const BENCH := preload("res://assets/ui/harbor_gear/workbench.webp")
const TOP_SLOTS=["muzzle","barrel","optic","riser","stock"]
const BOTTOM_SLOTS=["light","laser","grip","magazine"]
const POINTS={"muzzle":Vector2(.09,.49),"barrel":Vector2(.27,.49),"optic":Vector2(.59,.33),"riser":Vector2(.58,.43),"stock":Vector2(.88,.50),"light":Vector2(.32,.53),"laser":Vector2(.40,.52),"grip":Vector2(.40,.66),"magazine":Vector2(.61,.71)}

func configure(hud,weapon:Dictionary,slots:bool=false,animate:bool=false)->void:
	owner_hud=hud;entry=weapon.duplicate(true);entry.rotated=false;show_slots=slots;animated=animate;entry["_preview_thumbnail"]=not animate and not slots;entry["_preview_slots"]=slots
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size=Vector2(360,356 if slots else 270)
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_PASS

func _ready()->void:
	if ResourceLoader.exists("res://scripts/skin_art.gd"):art_script=load("res://scripts/skin_art.gd")
	if art_script!=null:art_script.prepare(entry,"thumb" if entry.get("_preview_thumbnail",false) else "side")
	set_process(animated)
	if show_slots:_create_slots()
	resized.connect(_layout_slots);_layout_slots();queue_redraw()

func update_entry(weapon:Dictionary)->void:
	entry=weapon.duplicate(true);entry.rotated=false;entry["_preview_thumbnail"]=not animated and not show_slots;entry["_preview_slots"]=show_slots
	if art_script!=null:art_script.prepare(entry,"thumb" if entry.get("_preview_thumbnail",false) else "side")
	for slot in slot_buttons:
		var mounted := SurvivalState.mounted_attachment(entry,str(slot))
		var data:Dictionary=GameCatalog.items().get(str(mounted.get("id","")),{})
		var label:String=str(GameCatalog.attachment_slots(entry).get(slot,slot))
		var button:Button=slot_buttons[slot]
		button.text=label+"\n"+str(data.get("name","空槽"))
		button.tooltip_text = label + " · 点击选择兼容配件" if owner_hud.mounted_module(str(entry.uid),"attachment",slot).is_empty() else ""
		var quality:Color=owner_hud.MUTED if mounted.is_empty() else GameCatalog.quality_color(mounted)
		for state_name in ["font_color","font_hover_color","font_pressed_color"]:button.add_theme_color_override(state_name,quality)
		button.add_theme_stylebox_override("normal",owner_hud._style(Color("2b2b26") if slot==selected_slot else Color("101b29"),owner_hud.ORANGE if slot==selected_slot else owner_hud.LINE,5))
	queue_redraw()

func _process(delta:float)->void:
	if not animated or not is_visible_in_tree():return
	_animation_elapsed+=delta
	if _animation_elapsed>=0.05:_animation_elapsed=0.0;queue_redraw()

func _create_slots()->void:
	for slot in TOP_SLOTS+BOTTOM_SLOTS:
		if not GameCatalog.attachment_slots(entry).has(slot):continue
		var key:String=slot
		var button:Button=owner_hud._button("",func():selected_slot=key;update_entry(entry);slot_selected.emit(key))
		button.name="GunsmithSlot_"+key;button.add_theme_font_size_override("font_size",11);button.clip_text=true;button.custom_minimum_size=Vector2(0,46)
		owner_hud._register_mod_target(button,str(entry.uid),"attachment",key)
		owner_hud.item_hover.bind(button,owner_hud.mounted_module.bind(str(entry.uid),"attachment",key),"拖到收纳区即可拆下。")
		owner_hud.module_drag.bind_source(button,str(entry.uid),"attachment",key)
		add_child(button);slot_buttons[key]=button
	update_entry(entry)

func _layout_slots()->void:
	if not show_slots:return
	for group in [TOP_SLOTS,BOTTOM_SLOTS]:
		var visible_slots:Array=[]
		for slot in group:
			if slot_buttons.has(slot):visible_slots.append(slot)
		var width:float=(size.x-24.0-maxi(0,visible_slots.size()-1)*7.0)/maxi(1,visible_slots.size())
		for i in range(visible_slots.size()):
			var button:Button=slot_buttons[visible_slots[i]]
			button.position=Vector2(12+i*(width+7),12 if group==TOP_SLOTS else size.y-58)
			button.size=Vector2(width,46)
	queue_redraw()

func _draw()->void:
	if transparent_stage:
		pass
	elif show_slots or animated or workbench:
		draw_workbench(self, Rect2(Vector2.ZERO,size))
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color("112027"))
	var art_rect:=Rect2(20,74 if show_slots else 14,size.x-40,size.y-148 if show_slots else size.y-28)
	if show_slots:
		var anchors:Dictionary=art_script.attachment_anchors(art_rect,entry,animated) if art_script!=null else {}
		for slot in slot_buttons:
			var button:Button=slot_buttons[slot]
			var from:Vector2=button.position+Vector2(button.size.x*.5,button.size.y if slot in TOP_SLOTS else 0)
			var endpoint:Vector2=anchors.get(slot,art_rect.position+art_rect.size*POINTS.get(slot,Vector2(.5,.5)))
			draw_polyline(PackedVector2Array([from,Vector2(from.x,(from.y+endpoint.y)*.5),endpoint]),Color("bd965e") if slot==selected_slot else Color("39505e"),1.0)
	if not entry.is_empty():
		if art_script!=null:
			if animated:art_script.paint_animated(self,art_rect,entry,animation_time if animation_time>=0 else Time.get_ticks_msec()/1000.0)
			else:art_script.paint(self,art_rect,entry)
		else:
			var data:Dictionary=GameCatalog.items().get(entry.get("id",""),{})
			ItemArt.paint(self,art_rect,entry,data,get_theme_default_font())
	if not transparent_stage:draw_rect(Rect2(Vector2.ZERO,size),Color("2b414f"),false,1)


static func draw_workbench(canvas: CanvasItem, bounds: Rect2) -> void:
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return
	var ratio := maxf(bounds.size.x/BENCH.get_width(),bounds.size.y/BENCH.get_height())
	var crop := bounds.size/ratio
	canvas.draw_texture_rect_region(BENCH,bounds,Rect2((BENCH.get_size()-crop)*0.5,crop))
	canvas.draw_rect(bounds,Color("10232c",0.20))
