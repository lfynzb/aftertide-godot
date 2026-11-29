class_name InventoryGrid
extends Control

signal item_selected(uid: String)
signal item_activated(uid: String)
signal item_toggled(uid: String)
signal item_quick_transfer(uid: String)

const HEADER_HEIGHT: float = 28.0
const KeyBindings := preload("res://scripts/key_bindings.gd")
const SECTION_HEIGHT: float = 28.0
const SECTION_GAP: float = 18.0
const GRID_FILL := Color("15252b")
const GRID_HEADER := Color("243438")
const GRID_LINE := Color("36464a")
const GRID_PAPER := Color("ede7d9")
const GRID_BRASS := Color("e8ae62")
const SECURE_TINT := Color("91cbb9")
var COLORS: Array[Color] = []
var state: SurvivalState
var game: Node
var cell_size: float = 40.0
var selected_uid: String = ""
var hovered_uid: String = ""
var pending_uid: String = ""
var dragging: bool = false
var external_press := false
var multi_select: bool=false
var checked: Dictionary={}
var drag_rotated: bool = false
var press_position := Vector2.ZERO
var pointer := Vector2.ZERO
var drag_offset := Vector2i.ZERO
var font: Font
var catalogue: Dictionary = {}
var quality_animation_clock: float=0.0
var layout_signature: Array=[]
var section_layout: String="stacked"
var _bag_dims := Vector2i.ZERO
var _rig_dims := Vector2i.ZERO
var _secure_dims := Vector2i.ZERO
var _bag_cells := Rect2()
var _rig_cells := Rect2()
var _secure_cells := Rect2()
var _grid_line_cache: Dictionary = {}
var _title_cache: Dictionary = {}
var _rainbow_visible: bool = false
var _placement_key: Array = []
var _placement_valid: bool = false
var _deferred_mod_selection: String = ""
var _dragged_module: Dictionary = {}
var _mod_preview: ModuleGhost

class ModuleGhost extends Control:
	var item: Dictionary = {}
	var data: Dictionary = {}
	var font: Font
	var valid := false

	func _draw() -> void:
		var bounds := Rect2(Vector2.ZERO, size)
		draw_rect(bounds, Color("172c37", 0.89))
		draw_rect(bounds, Color("94d1b2") if valid else Color("df7d75"), false, 1)
		ItemArt.paint(self, bounds.grow(-3), item, data, font)

func setup(survival: SurvivalState, game_node: Node, pixels: float = 40.0, layout:String="stacked") -> void:
	state = survival
	game = game_node
	cell_size = pixels
	font = load("res://assets/NotoSansCJKsc-Regular.otf")
	catalogue = GameCatalog.items()
	COLORS.clear()
	for value in GameCatalog.RARITY_COLORS:COLORS.append(Color(value))
	configure_layout(layout,pixels)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	clip_contents = false
	queue_redraw()

static func layout_size(bag: Vector2i, rig: Vector2i, pixels: float, layout: String = "stacked", secure: Vector2i = Vector2i.ZERO) -> Vector2:
	var side_gap := SECTION_GAP if rig.x > 0 and secure.x > 0 else 0.0
	if layout == "split":
		var gaps := SECTION_GAP * (int(rig.x > 0) + int(secure.x > 0))
		return Vector2((bag.x + rig.x + secure.x) * pixels + gaps, maxi(bag.y, maxi(rig.y, secure.y)) * pixels + HEADER_HEIGHT)
	var side_rows := maxi(rig.y, secure.y)
	return Vector2(maxf(bag.x * pixels, (rig.x + secure.x) * pixels + side_gap),
		(bag.y + side_rows) * pixels + HEADER_HEIGHT + (SECTION_HEIGHT if side_rows > 0 else 0.0))

static func fitted_cell_size(bag: Vector2i, rig: Vector2i, available_size: Vector2, layout: String = "stacked", max_pixels: float = 52.0, secure: Vector2i = Vector2i.ZERO) -> float:
	var rows := maxi(rig.y, secure.y)
	var width := available_size.x / maxi(1, bag.x)
	var headings := HEADER_HEIGHT
	if layout == "split":
		var gaps := SECTION_GAP * (int(rig.x > 0) + int(secure.x > 0))
		width = (available_size.x - gaps) / maxi(1, bag.x + rig.x + secure.x)
		rows = maxi(bag.y, rows)
	else:
		if rows > 0:
			var side_gap := SECTION_GAP if rig.x > 0 and secure.x > 0 else 0.0
			width = minf(width, (available_size.x - side_gap) / maxi(1, rig.x + secure.x))
			headings += SECTION_HEIGHT
		rows += bag.y
	return maxf(0.0, minf(max_pixels, minf(width, (available_size.y - headings) / maxi(1, rows))))

func configure_layout(layout:String,pixels:float=-1.0) -> void:
	section_layout="split" if layout=="split" else "stacked"
	if pixels>0:cell_size=pixels
	_bag_dims = state.backpack_grid_size()
	_rig_dims = state.rig_grid_size()
	_secure_dims = state.secure_grid_size()
	var bag_origin := Vector2(0, HEADER_HEIGHT)
	_bag_cells = Rect2(bag_origin, Vector2(_bag_dims) * cell_size)
	var rig_origin := Vector2(_bag_cells.end.x + SECTION_GAP, HEADER_HEIGHT)
	if section_layout == "stacked":
		rig_origin = Vector2(0, _bag_cells.end.y + SECTION_HEIGHT)
	_rig_cells = Rect2(rig_origin, Vector2(_rig_dims) * cell_size)
	var secure_origin := rig_origin
	if _rig_cells.has_area():
		secure_origin.x += _rig_cells.size.x + SECTION_GAP
	_secure_cells = Rect2(secure_origin, Vector2(_secure_dims) * cell_size)
	_grid_line_cache.clear()
	_title_cache.clear()
	_placement_key.clear()
	custom_minimum_size=layout_size(_bag_dims,_rig_dims,cell_size,section_layout,_secure_dims)
	layout_signature=_layout_signature()
	queue_redraw()

func minimum_size_for_cell(pixels:float) -> Vector2:
	return layout_size(state.backpack_grid_size(),state.rig_grid_size(),pixels,section_layout,state.secure_grid_size())

func section_rect(section:String,include_header:bool=false) -> Rect2:
	var rect: Rect2 = {"backpack": _bag_cells, "rig": _rig_cells, "secure": _secure_cells}.get(section, Rect2())
	if not rect.has_area():
		return Rect2()
	if include_header:
		var heading := SECTION_HEIGHT if section != "backpack" and section_layout == "stacked" else HEADER_HEIGHT
		rect.position.y -= heading
		rect.size.y += heading
	return rect

func drop_preview_rect(hovered_cell:Vector2i,footprint:Vector2i,anchor:Vector2i=Vector2i.ZERO) -> Rect2:
	# Keep an invalid cross-header preview in the hovered bay, not in the other bay.
	return Rect2(_cell_position(hovered_cell)-Vector2(anchor)*cell_size,Vector2(footprint)*cell_size)

func _layout_signature() -> Array:
	var overflow:Array=[]
	for item in state.overflow_items():overflow.append(str(item.uid))
	return [section_layout,state.backpack_grid_size(),state.rig_grid_size(),state.secure_grid_size(),overflow]

func layout_matches_state() -> bool:
	return layout_signature == _layout_signature()

func local_point(global_point:Vector2) -> Vector2:
	return get_global_transform().affine_inverse()*global_point

func cell_at_global(global_point:Vector2) -> Vector2i:
	return _point_to_cell(local_point(global_point))

func contains_global_point(global_point:Vector2) -> bool:
	return Rect2(Vector2.ZERO,size).has_point(local_point(global_point))

func _get_entry(uid: String) -> Dictionary:
	for item in state.inventory:
		if item.uid == uid: return item
	return {}

func _item_rect(item: Dictionary) -> Rect2:
	return Rect2(_cell_position(Vector2i(item.get("grid_x", -1), item.get("grid_y", -1))), Vector2(state.item_size(item)) * cell_size)

func _item_at(point: Vector2) -> String:
	for item in state.inventory:
		if int(item.get("grid_x", -1)) < 0: continue
		var rect := _item_rect(item)
		if rect.has_point(point) and state.item_contains_cell(item,Vector2i((point-rect.position)/cell_size)):
			return str(item.uid)
	return ""

func _target_cell() -> Vector2i:
	return _point_to_cell(pointer) - drag_offset

func cancel_drag() -> void:
	pending_uid = ""
	dragging = false
	external_press = false
	_deferred_mod_selection = ""
	_dragged_module = {}
	if is_instance_valid(_mod_preview):_mod_preview.hide()
	_placement_key.clear()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var previous_hover:String=hovered_uid
		var clicked_cell := _point_to_cell(event.position)
		if clicked_cell != _point_to_cell(pointer) or hovered_uid.is_empty():
			hovered_uid = _item_at(event.position)
		if hovered_uid != previous_hover:
			queue_redraw()
		_update_tooltip()
		set_drag_pointer(event.position)
		if pending_uid != "" and not dragging and press_position.distance_to(pointer) > 5.0:
			dragging = true
			queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer = event.position
		if event.pressed:
			grab_focus()
			_deferred_mod_selection = ""
			_dragged_module = {}
			pending_uid = _item_at(pointer)
			if pending_uid != "":
				if event.shift_pressed:
					item_quick_transfer.emit(pending_uid);cancel_drag();accept_event();return
				selected_uid = pending_uid
				var item := _get_entry(pending_uid)
				_dragged_module = item if _is_mod(item) else {}
				drag_rotated = bool(item.get("rotated", false))
				drag_offset = _point_to_cell(pointer) - Vector2i(int(item.grid_x),int(item.grid_y))
				press_position = pointer
				# Keep the inspected weapon's drop targets alive while dragging a module.
				if not _dragged_module.is_empty() and not (multi_select or event.ctrl_pressed or event.meta_pressed or event.double_click):
					_deferred_mod_selection = pending_uid
				else:
					item_selected.emit(pending_uid)
				if multi_select or event.ctrl_pressed or event.meta_pressed:item_toggled.emit(pending_uid)
				if event.double_click and not multi_select:
					item_activated.emit(pending_uid)
					cancel_drag()
			queue_redraw()
		else:
			_finish_drag()
		accept_event()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		cancel_drag()
		accept_event()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if dragging and ((event is InputEventKey and event.pressed and KeyBindings.event_key(event) == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)):
		cancel_drag()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and game.key_matches(event,"rotate_item") and has_focus():
		if pending_uid != "":
			dragging = true
			_rotate_drag_anchor(_get_entry(pending_uid))
			pointer = get_local_mouse_position()
			queue_redraw()
		elif selected_uid != "":
			game.rotate_inventory_item(selected_uid)
			queue_redraw()
		get_viewport().set_input_as_handled()
	if dragging and event is InputEventMouseMotion:
		set_drag_pointer(get_local_mouse_position())
	if external_press and not dragging and event is InputEventMouseMotion:
		var local := get_local_mouse_position()
		if press_position.distance_to(local) > 5.0:
			dragging = true
			set_drag_pointer(local)
			grab_focus()
			queue_redraw()
	if dragging and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		pointer = get_local_mouse_position()
		_finish_drag()
		get_viewport().set_input_as_handled()
	elif external_press and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		cancel_drag()

func _finish_drag() -> void:
	if not dragging and not _deferred_mod_selection.is_empty():
		item_selected.emit(_deferred_mod_selection)
	if dragging and pending_uid != "":
		if game.get("hud") != null and game.hud.try_external_item_drop(pending_uid, get_global_mouse_position(),drag_rotated):
			cancel_drag()
			return
		if get_parent() is ScrollContainer and not get_parent().get_global_rect().has_point(get_global_mouse_position()):
			cancel_drag();return
		var cell := _target_cell()
		if _can_place_dragged(cell):
			game.move_inventory_item(pending_uid, cell, drag_rotated)
		elif game.get("hud") != null:
			game.hud.notify("这里放不下：物品不能重叠或跨越分区。")
	cancel_drag()

func _is_mod(item: Dictionary) -> bool:
	return catalogue.get(item.get("id", ""), {}).get("kind", "") in ["attachment", "plugin"]

func _rotate_drag_anchor(item:Dictionary) -> void:
	var previous:Vector2i=state._size_for(item,drag_rotated)
	drag_offset=Vector2i(previous.y-1-drag_offset.y,drag_offset.x) if not drag_rotated else Vector2i(drag_offset.y,previous.x-1-drag_offset.x)
	drag_rotated=not drag_rotated

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: cancel_drag()
	if what == NOTIFICATION_MOUSE_EXIT:
		if is_instance_valid(game) and game.get("hud") != null:game.hud.item_hover._leave(self)
		if hovered_uid != "":
			hovered_uid = ""
			queue_redraw()
		if not dragging:
			pointer = Vector2.ZERO

func _update_tooltip() -> void:
	if game.get("hud") != null:
		game.hud.item_hover.request(self, _get_entry(hovered_uid))

func _draw() -> void:
	if state == null: return
	_draw_grid_section(_bag_cells, _bag_dims, "背包   %d × %d" % [_bag_dims.x, _bag_dims.y])
	if _rig_cells.has_area():
		_draw_grid_section(_rig_cells, _rig_dims, "弹挂   %d × %d" % [_rig_dims.x, _rig_dims.y], true)
	if _secure_cells.has_area():
		_draw_grid_section(_secure_cells, _secure_dims, "保险箱", false, SECURE_TINT)
	_rainbow_visible = false
	for item in state.inventory:
		if int(item.get("grid_x", -1)) < 0: continue
		var rect := _item_rect(item).grow(-minf(2.0,cell_size*0.08))
		var alpha: float = 0.25 if dragging and item.uid == pending_uid else 1.0
		var chosen: bool = item.uid == selected_uid
		_draw_entry(rect, item, alpha, chosen, item.uid == hovered_uid, bool(checked.get(str(item.uid), false)))
	if dragging:
		# Destination grids draw their own snapped preview; never paint a second ghost over them.
		var hovered := _point_to_cell(pointer)
		if hovered.x < 0: return
		var item := _get_entry(pending_uid)
		if item.is_empty(): return
		var preview := item.duplicate(false)
		preview.rotated = drag_rotated
		var cell := hovered - drag_offset
		var key: Array = [pending_uid, cell, drag_rotated]
		if key != _placement_key:
			_placement_key = key
			_placement_valid = _can_place_dragged(cell)
		var rect := drop_preview_rect(hovered,state.item_size(preview),drag_offset).grow(-2)
		var highlight := Color("8dceb0") if _placement_valid else Color("df7d75")
		_draw_drop_shape(rect,preview,highlight)
		_draw_item_icon(rect, preview, 0.9, true)

func _draw_grid_section(cells: Rect2, dimensions: Vector2i, title: String, brass: bool = false, protected_tint: Color = Color.TRANSPARENT) -> void:
	var header := Rect2(cells.position - Vector2(0, HEADER_HEIGHT), Vector2(cells.size.x, HEADER_HEIGHT))
	var tint := protected_tint if protected_tint.a > 0.0 else (GRID_BRASS if brass else GRID_PAPER)
	draw_rect(header, GRID_HEADER)
	draw_rect(Rect2(header.position, Vector2(3, HEADER_HEIGHT)), Color(tint, 0.85 if brass or protected_tint.a > 0.0 else 0.45))
	draw_line(header.position, header.position + Vector2(header.size.x, 0), Color("556672"), 1)
	_draw_section_heading(title, header, tint)
	draw_rect(cells, GRID_FILL)
	var key := Vector4(cells.position.x, cells.position.y, dimensions.x, dimensions.y)
	if not _grid_line_cache.has(key):
		var lines := PackedVector2Array()
		for x in range(dimensions.x + 1):
			var start := cells.position + Vector2(x * cell_size, 0)
			lines.append(start)
			lines.append(start + Vector2(0, cells.size.y))
		for y in range(dimensions.y + 1):
			var start := cells.position + Vector2(0, y * cell_size)
			lines.append(start)
			lines.append(start + Vector2(cells.size.x, 0))
		_grid_line_cache[key] = lines
	# Fractional column anchors can otherwise drop the one-pixel vertical lines.
	draw_multiline(_grid_line_cache[key], GRID_LINE, 1.0, true)

func _draw_entry(rect: Rect2, item: Dictionary, alpha: float, chosen: bool, hovered: bool, checked_item: bool) -> void:
	var element:=ItemArt.Elemental.element(item)
	var color:Color=ItemArt.Elemental.color(element) if not element.is_empty() else GameCatalog.quality_color(item)
	var irregular: bool = catalogue.get(item.id,{}).has("grid_shape")
	if irregular:
		var selected_color := GRID_BRASS if chosen else GRID_PAPER
		var edge := selected_color if chosen or hovered else color
		_draw_irregular_shape(rect,item,Color(GRID_FILL.lerp(color,.14),alpha),Color(edge,alpha),GameCatalog.quality_tier(item)==6 and not (chosen or hovered))
	else:
		draw_rect(rect, Color(GRID_FILL.lerp(color, 0.14), alpha))
		_draw_quality_frame(rect, item, alpha)
	if not irregular and (chosen or hovered):
		var selection_inset := 4.0 if not element.is_empty() or GameCatalog.quality_tier(item) == 6 else 1.0
		draw_rect(rect.grow(-selection_inset), GRID_BRASS if chosen else GRID_PAPER, false, 2)
	_draw_item_icon(rect, item, alpha, true)
	if int(item.get("qty", 1)) > 1 or checked_item or bool(item.get("favorite", false)):
		_draw_item_badges(rect, item, checked_item)
	if not irregular and (chosen or hovered) and rect.size.x >= cell_size * 2 - 5 and rect.size.y >= 16:
		var title: String = catalogue.get(item.id, {}).get("name", item.id)
		var key := [title, floori(rect.size.x), 10]
		if not _title_cache.has(key):
			while font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > rect.size.x - 8 and title.length() > 1:
				title = title.left(title.length() - 1)
			_title_cache[key] = title
		draw_rect(Rect2(rect.position + Vector2(2,2), Vector2(rect.size.x-4,12)), Color("0e1a20",.88))
		draw_string(font, rect.position + Vector2(4, 12), _title_cache[key], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 8, 10, ItemArt.display_color(item))

func _draw_drop_shape(rect: Rect2,item: Dictionary,color: Color) -> void:
	if catalogue.get(item.id,{}).has("grid_shape"):
		_draw_irregular_shape(rect,item,Color(color,.25),color)
	else:
		draw_rect(rect,Color(color,.25))
		draw_rect(rect,color,false,2)

func _draw_irregular_shape(rect: Rect2,item: Dictionary,fill: Color,edge: Color,rainbow: bool=false) -> void:
	const Sides := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
	const Corners := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	var footprint: Vector2i = state.item_size(item)
	var shape: Array = state.item_grid_rows(item,bool(item.get("rotated",false)))
	var pixels := rect.size/Vector2(footprint)
	var occupied: Array[Vector2i] = []
	for y in range(footprint.y):
		for x in range(footprint.x):
			var cell := Vector2i(x,y)
			if SurvivalState.Footprint.contains(shape,cell):
				occupied.append(cell)
				draw_rect(Rect2(rect.position+Vector2(cell)*pixels,pixels),fill)
	if rainbow:_rainbow_visible=true
	for cell in occupied:
		var origin := rect.position+Vector2(cell)*pixels
		for index in range(4):
			if SurvivalState.Footprint.contains(shape,cell+Sides[index]):continue
			var hue := fposmod(float(cell.x+cell.y*2+index)*.113+float(Time.get_ticks_msec())*.00018,1.0)
			var color := Color.from_hsv(hue,.66,1.0,edge.a) if rainbow else edge
			draw_line(origin+Corners[index]*pixels,origin+Corners[(index+1)%4]*pixels,color,2,true)

func _icon_rect(rect:Rect2) -> Rect2:
	return rect.grow(-minf(5.0,minf(rect.size.x,rect.size.y)*0.12))

func _draw_section_heading(title:String,rect:Rect2,tint:Color) -> void:
	var points:int=12
	while points>8 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>rect.size.x-18:points-=1
	while title.length()>1 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>rect.size.x-18:title=title.left(title.length()-1)
	draw_string(font,rect.position+Vector2(8,19),title,HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-16,points,tint)

func _quantity_rect(rect:Rect2) -> Rect2:
	var bounds:Vector2=Vector2(minf(30.0,rect.size.x),minf(17.0,rect.size.y))
	return Rect2(rect.end-bounds,bounds)

func _draw_item_badges(rect:Rect2,item:Dictionary,is_checked:bool) -> void:
	if catalogue.get(item.id,{}).has("grid_shape"):
		var first_row := int(state.item_grid_rows(item,bool(item.get("rotated",false)))[0])
		var dimensions := state.item_size(item)
		var pixels := rect.size/Vector2(dimensions)
		var first := 0
		while (first_row & (1 << first))==0:first+=1
		var last := dimensions.x-1
		while (first_row & (1 << last))==0:last-=1
		rect=Rect2(rect.position+Vector2(float(first)*pixels.x,0),Vector2(float(last-first+1)*pixels.x,pixels.y))
	var side:float=minf(15.0,minf(rect.size.x,rect.size.y)*0.6)
	if is_checked:
		draw_rect(Rect2(rect.position,Vector2.ONE*side),Color("75d7df"))
		draw_line(rect.position+Vector2(side*.2,side*.55),rect.position+Vector2(side*.45,side*.8),Color("090e17"),1)
		draw_line(rect.position+Vector2(side*.45,side*.8),rect.position+Vector2(side*.85,side*.2),Color("090e17"),1)
	if bool(item.get("favorite",false)):
		var origin:Vector2=rect.position+Vector2(rect.size.x-side,0)
		draw_rect(Rect2(origin,Vector2.ONE*side),Color("090e17"))
		draw_rect(Rect2(origin+Vector2(side*.27,side*.1),Vector2(side*.46,side*.5)),Color("75d7df"),false,1)
		draw_rect(Rect2(origin+Vector2(side*.12,side*.45),Vector2(side*.76,side*.5)),Color("75d7df"))
	if int(item.get("qty",1))<=1 or minf(rect.size.x,rect.size.y)<10:return
	var box:Rect2=_quantity_rect(rect)
	var text:String=str(item.qty)
	var points:int=mini(12,floori(box.size.y-2))
	while points>6 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>box.size.x-2:points-=1
	draw_rect(box,Color(0.02,0.05,0.06,0.85))
	draw_string(font,box.position+Vector2(1,box.size.y-2),text,HORIZONTAL_ALIGNMENT_RIGHT,box.size.x-2,points,Color("e9eff3"))

func _pixel(rect: Rect2, color: Color, alpha: float) -> void:
	color.a *= alpha
	draw_rect(rect, color)

func _draw_item_icon(rect: Rect2,item: Dictionary,alpha: float=1.0,fit_grid: bool=false) -> void:
	var data: Dictionary = catalogue.get(item.get("id",""),{})
	var irregular: bool = fit_grid and data.has("grid_shape") and data.get("kind","") == "melee"
	var area := _icon_rect(rect) if fit_grid and not irregular else rect
	ItemArt.paint(self,area,item,data,font,alpha,cell_size if irregular else 0.0)

func _can_place_dragged(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0:
		return false
	if pending_uid in state.equipped.values():
		return bool(state.unequip_plan(str(state.equipped.find_key(pending_uid)), cell, drag_rotated).ok)
	return state.can_place(pending_uid, cell, drag_rotated)

func begin_external_drag(uid: String, armed: bool = false) -> void:
	var item := _get_entry(uid)
	if item.is_empty(): return
	pending_uid = uid
	selected_uid = uid
	dragging = not armed
	external_press = armed
	_dragged_module = item if _is_mod(item) else {}
	drag_rotated = bool(item.get("rotated", false))
	drag_offset = Vector2i.ZERO
	pointer = get_local_mouse_position()
	press_position = pointer
	if not armed:
		grab_focus()
	queue_redraw()

func _cell_position(cell: Vector2i) -> Vector2:
	if _secure_cells.has_area() and cell.y >= SurvivalState.SECURE_FIRST_ROW:
		return _secure_cells.position + Vector2(cell.x, cell.y - SurvivalState.SECURE_FIRST_ROW) * cell_size
	if _rig_cells.has_area() and cell.y >= _bag_dims.y:
		return _rig_cells.position + Vector2(cell.x, cell.y - _bag_dims.y) * cell_size
	return _bag_cells.position + Vector2(cell) * cell_size

func _point_to_cell(point: Vector2) -> Vector2i:
	if _bag_cells.has_point(point):
		var offset: Vector2 = (point - _bag_cells.position) / cell_size
		return Vector2i(floori(offset.x), floori(offset.y))
	if _rig_cells.has_area() and _rig_cells.has_point(point):
		var offset: Vector2 = (point - _rig_cells.position) / cell_size
		return Vector2i(floori(offset.x), floori(offset.y) + _bag_dims.y)
	if _secure_cells.has_area() and _secure_cells.has_point(point):
		var offset := (point - _secure_cells.position) / cell_size
		return Vector2i(floori(offset.x), floori(offset.y) + SurvivalState.SECURE_FIRST_ROW)
	return Vector2i(-1,-1)

func _has_rainbow() -> bool:
	return _rainbow_visible

func _animate_quality(delta: float) -> void:
	quality_animation_clock+=delta
	if quality_animation_clock<0.10 or not is_visible_in_tree():return
	quality_animation_clock=0.0
	if _has_rainbow():queue_redraw()

func _process(delta: float) -> void:
	_animate_quality(delta)
	if dragging and game!=null and game.hud!=null:
		game.hud.scroll_equipment_drag(get_global_mouse_position(),delta)
		set_drag_pointer(get_local_mouse_position())
		if not _dragged_module.is_empty():_update_mod_preview(_dragged_module)

func _update_mod_preview(item: Dictionary) -> void:
	var point := get_global_mouse_position()
	var destination: Dictionary = game.hud._mod_target_at(point)
	if destination.is_empty():
		if is_instance_valid(_mod_preview):_mod_preview.hide()
		return
	var valid: bool = game.hud._mod_drop_allowed(item, destination)
	if not is_instance_valid(_mod_preview):
		_mod_preview = ModuleGhost.new()
		_mod_preview.name = "CarriedModuleGhost"
		_mod_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mod_preview.z_index = 200
		_mod_preview.font = font
		_mod_preview.size = Vector2(35, 35)
		add_child(_mod_preview)
	if _mod_preview.item != item or _mod_preview.valid != valid:
		_mod_preview.item = item
		_mod_preview.data = catalogue[item.id]
		_mod_preview.valid = valid
		_mod_preview.queue_redraw()
	_mod_preview.position = get_local_mouse_position() + Vector2(11, 11)
	_mod_preview.show()

func set_drag_pointer(point: Vector2) -> void:
	var previous := _point_to_cell(pointer) if dragging else Vector2i(-1, -1)
	pointer = point
	if dragging and _point_to_cell(pointer) != previous:
		queue_redraw()

func _draw_quality_frame(rect: Rect2,entry: Dictionary,alpha: float=1.0) -> void:
	if GameCatalog.quality_tier(entry) == 6 and ItemArt.Elemental.element(entry).is_empty():
		_rainbow_visible = true
	ItemArt.quality_frame(self,rect,entry,alpha)
