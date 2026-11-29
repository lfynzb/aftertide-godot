class_name ExternalItemGrid
extends InventoryGrid

signal record_selected(key: String)
signal record_toggled(key: String)
var source: String="loot"
var dimensions: Vector2i=Vector2i(8,8)
var records: Array=[]
var pages: Array=[]
var page: int=0
var selected_key: String=""
var heading: String="物资箱"
var allow_drag: bool=true
var ghost: DragGhost
var _incoming_signature: String=""
var _incoming_valid: bool=false
var _incoming_draw_key: Array = []
var _hover_key: String = ""

class DragGhost:
	extends InventoryGrid
	var entry: Dictionary={}
	var valid: bool=true
	func _draw() -> void:
		var color: Color=Color("75d7df") if valid else Color("df7d75")
		_draw_drop_shape(Rect2(Vector2.ZERO,size),entry,color)
		_draw_item_icon(Rect2(Vector2.ZERO,size),entry,0.85,true)

func configure(survival: SurvivalState,owner_game: Node,origin: String,shape: Vector2i,pixels: float) -> void:
	super.setup(survival,owner_game,pixels)
	source=origin;dimensions=shape
	custom_minimum_size=Vector2(dimensions)*cell_size+Vector2(0,HEADER_HEIGHT)
	clip_contents=false

func set_records(entries: Array,selected_page: int=0) -> void:
	records=entries
	_incoming_signature=""
	_incoming_draw_key.clear()
	_hover_key = ""
	pages.clear()
	# World containers own their persistent page/cell layout. Warehouse boxes keep auto-paging.
	if source=="loot" and not entries.is_empty() and entries[0].has("cell"):
		for record in entries:
			var number:int=maxi(0,int(record.get("page",0)))
			while pages.size()<=number:pages.append([])
			var display:Dictionary=record.duplicate(false);display.cell=Vector2i(record.cell);display.footprint=state.item_size(record.item);pages[number].append(display)
		if not pages.is_empty() and not pages.back().is_empty():pages.append([])
		page=clampi(selected_page,0,maxi(0,pages.size()-1));queue_redraw();return
	var current: Array=[]
	var occupied: Array[int]=[]
	occupied.resize(dimensions.y);occupied.fill(0)
	for record in entries:
		var entry: Dictionary=record.item
		var footprint: Vector2i=state.item_size(entry)
		var shape := state.item_grid_rows(entry,bool(entry.get("rotated",false)))
		var spot: Vector2i=_find_space(footprint,shape,occupied)
		if spot.x<0:
			pages.append(current);current=[]
			occupied.fill(0)
			spot=_find_space(footprint,shape,occupied)
		if spot.x<0:continue
		var display: Dictionary=record.duplicate(false)
		display.cell=spot;display.footprint=footprint
		current.append(display)
		SurvivalState.Footprint.stamp(shape,spot,occupied)
	if not current.is_empty() or pages.is_empty():pages.append(current)
	page=clampi(selected_page,0,pages.size()-1)
	queue_redraw()

func _find_space(footprint: Vector2i,shape: Array,occupied: Array[int]) -> Vector2i:
	for y in range(dimensions.y-footprint.y+1):
		for x in range(dimensions.x-footprint.x+1):
			var cell := Vector2i(x,y)
			if SurvivalState.Footprint.clear_at(shape,cell,occupied):return cell
	return Vector2i(-1,-1)

func current_records() -> Array:
	return pages[page] if page<pages.size() else []

func record_for(key: String) -> Dictionary:
	for record in records:
		if str(record.key)==key:return record
	return {}

func record_rect(record: Dictionary) -> Rect2:
	return Rect2(Vector2(record.cell)*cell_size+Vector2(0,HEADER_HEIGHT),Vector2(record.footprint)*cell_size)

func display_record_for(key:String) -> Dictionary:
	for record in current_records():
		if str(record.key)==key:return record
	return {}

func key_at(point: Vector2) -> String:
	for record in current_records():
		var rect := record_rect(record)
		if rect.has_point(point) and state.item_contains_cell(record.item,Vector2i((point-rect.position)/cell_size)):
			return str(record.key)
	return ""

func _draw() -> void:
	if state==null:return
	var cells := Rect2(Vector2(0, HEADER_HEIGHT), Vector2(dimensions) * cell_size)
	_draw_grid_section(cells, dimensions, "%s   %d / %d 页" % [heading, page+1, maxi(1, pages.size())], true)
	_rainbow_visible = false
	for record in current_records():
		var entry: Dictionary=record.item
		var box: Rect2=record_rect(record).grow(-minf(2.0,cell_size*0.08))
		var key: String = str(record.key)
		_draw_entry(box, entry, 0.35 if dragging and key == pending_uid else 1.0, key == selected_key, key == _hover_key, bool(checked.get(key, false)))

	_draw_incoming()

func incoming_cell(global_point:Vector2)->Vector2i:
	var point:Vector2=local_point(global_point)-Vector2(0,HEADER_HEIGHT)
	var hovered:=Vector2i(floori(point.x/cell_size),floori(point.y/cell_size))
	if hovered.x<0 or hovered.y<0 or hovered.x>=dimensions.x or hovered.y>=dimensions.y:return Vector2i(-1,-1)
	var offset:Vector2i=Vector2i.ZERO
	if is_instance_valid(game.hud.inventory_grid):offset=game.hud.inventory_grid.drag_offset
	return hovered-offset

func _draw_incoming()->void:
	if source!="loot" or game==null or game.hud==null:return
	var bag=game.hud.inventory_grid
	if not is_instance_valid(bag) or not bag.dragging or bag.pending_uid=="":return
	var point:Vector2=get_global_mouse_position()
	if not get_global_rect().has_point(point):return
	var item:Dictionary=state.get_item(bag.pending_uid).duplicate(false)
	if item.is_empty():return
	item.rotated=bag.drag_rotated
	var cell:Vector2i=incoming_cell(point)
	var signature:String="%s:%d:%d:%d:%s"%[bag.pending_uid,page,cell.x,cell.y,bag.drag_rotated]
	if signature!=_incoming_signature:
		_incoming_signature=signature
		_incoming_valid=cell.x>=0 and cell.y>=0 and game.can_store_container_item(bag.pending_uid,cell,bag.drag_rotated,page)
	var rect:=Rect2(Vector2(cell)*cell_size+Vector2(0,HEADER_HEIGHT),Vector2(state.item_size(item))*cell_size)
	var tint:Color=Color("75d7df") if _incoming_valid else Color("df7d75")
	_draw_drop_shape(rect,item,tint)
	_draw_item_icon(rect,item,.72,true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer=event.position
		var key := key_at(pointer)
		if key != _hover_key:
			_hover_key = key
			queue_redraw()
		_refresh_record_tooltip()
		if pending_uid!="" and not dragging and press_position.distance_to(pointer)>5:_begin_external_drag()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			grab_focus();pointer=event.position
			pending_uid=key_at(pointer)
			if pending_uid!="":
				if event.shift_pressed and allow_drag:
					_take_record(pending_uid);accept_event();return
				selected_key=pending_uid
				var entry: Dictionary=record_for(pending_uid).item
				drag_rotated=bool(entry.get("rotated",false))
				var clicked:Dictionary=display_record_for(pending_uid)
				drag_offset=Vector2i((pointer-record_rect(clicked).position)/cell_size)
				press_position=pointer
				if _is_mod(entry) and not (multi_select or event.ctrl_pressed or event.meta_pressed or event.double_click):
					_deferred_mod_selection = pending_uid
				else:
					record_selected.emit(pending_uid)
				if multi_select or event.ctrl_pressed or event.meta_pressed:record_toggled.emit(pending_uid)
				if event.double_click and not multi_select and allow_drag:
					_take_record(pending_uid)
			queue_redraw()
		elif dragging:_finish_external_drag(get_global_mouse_position())
		else:
			if not _deferred_mod_selection.is_empty():record_selected.emit(_deferred_mod_selection)
			cancel_drag()
		accept_event()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:cancel_drag();accept_event()

func _refresh_record_tooltip() -> void:
	if game.get("hud") != null:
		game.hud.item_hover.request(self, display_record_for(_hover_key).get("item", {}))

func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_MOUSE_EXIT and not _hover_key.is_empty():
		_hover_key = ""
		queue_redraw()

func _begin_external_drag() -> void:
	if not allow_drag:return
	if record_for(pending_uid).is_empty():return
	dragging=true
	ghost=DragGhost.new()
	ghost.setup(state,game,cell_size)
	ghost.custom_minimum_size=Vector2.ZERO
	ghost.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ghost.z_index=200
	game.hud.canvas.add_child(ghost)
	_update_ghost(get_global_mouse_position())
	queue_redraw()

func _update_ghost(global_point: Vector2) -> void:
	if not is_instance_valid(ghost):return
	var record := record_for(pending_uid)
	if record.is_empty():
		cancel_drag()
		return
	var previous_size := ghost.size
	var previous_valid := ghost.valid
	var previous_rotation := bool(ghost.entry.get("rotated",false))
	var first_update := ghost.entry.is_empty()
	ghost.entry=record.item.duplicate(false)
	ghost.entry.rotated=drag_rotated
	ghost.cell_size=cell_size
	ghost.size=Vector2(state.item_size(ghost.entry))*cell_size
	ghost.scale=get_global_transform().get_scale()
	ghost.global_position=global_point-(Vector2(drag_offset)+Vector2.ONE*0.5)*cell_size*ghost.scale
	var bag:InventoryGrid=game.hud.inventory_grid
	if is_instance_valid(bag) and bag.contains_global_point(global_point):
		var hovered:Vector2i=bag.cell_at_global(global_point)
		if hovered.x>=0:
			ghost.cell_size=bag.cell_size
			ghost.size=Vector2(state.item_size(ghost.entry))*bag.cell_size
			ghost.scale=bag.get_global_transform().get_scale()
			ghost.global_position=bag.get_global_transform()*(bag._cell_position(hovered)-Vector2(drag_offset)*bag.cell_size)
	ghost.valid=game.hud.external_drop_preview(ghost.entry,global_point,drag_rotated,drag_offset)
	if first_update or previous_size != ghost.size or previous_valid != ghost.valid or previous_rotation != drag_rotated:
		ghost.queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if event is InputEventKey and event.pressed and not event.echo and game.key_matches(event,"pickup"):
		if get_viewport().gui_get_hovered_control() == self:
			var event_point: Vector2 = game.hud.last_mouse_event_position
			var local := get_global_transform_with_canvas().affine_inverse()*event_point if event_point.is_finite() else get_local_mouse_position()
			if quick_pickup_at(local):
				get_viewport().set_input_as_handled()
				return
	if not dragging:return
	if event is InputEventKey and event.pressed and not event.echo:
		if game.key_matches(event,"rotate_item"):
			var record := record_for(pending_uid)
			if record.is_empty():cancel_drag()
			else:
				_rotate_drag_anchor(record.item)
				_update_ghost(get_global_mouse_position())
			get_viewport().set_input_as_handled()
		elif KeyBindings.event_key(event)==KEY_ESCAPE:cancel_drag();get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:_update_ghost(get_global_mouse_position())
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:cancel_drag();get_viewport().set_input_as_handled()
		elif event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			_finish_external_drag(get_global_mouse_position());get_viewport().set_input_as_handled()

func quick_pickup_at(point: Vector2) -> bool:
	if source != "loot" or not allow_drag or multi_select or dragging or not pending_uid.is_empty() or game.focus_paused:
		return false
	if is_instance_valid(game.hud.inventory_grid) and game.hud.inventory_grid.dragging:
		return false
	if game.hud.module_drag.source != null:
		return false
	var key := key_at(point)
	if key.is_empty():
		return false
	selected_key = key
	record_selected.emit(key)
	_take_record(key)
	return true

func _take_record(key: String) -> void:
	cancel_drag()
	game.receive_external_item(source,key)

func _finish_external_drag(global_point: Vector2) -> void:
	if dragging and pending_uid!="":game.hud.try_external_source_drop(source,pending_uid,global_point,drag_rotated,drag_offset)
	cancel_drag()

func cancel_drag() -> void:
	if is_instance_valid(ghost):ghost.queue_free()
	ghost=null
	super.cancel_drag()

func _exit_tree() -> void:
	if is_instance_valid(ghost):ghost.queue_free()

func _process(delta: float) -> void:
	_animate_quality(delta)
	if source == "loot" and game != null and game.hud != null:
		var bag: InventoryGrid = game.hud.inventory_grid
		var key: Array = []
		var point := get_global_mouse_position()
		if is_instance_valid(bag) and bag.dragging and get_global_rect().has_point(point):
			key = [bag.pending_uid, incoming_cell(point), bag.drag_rotated, page]
		if key != _incoming_draw_key:
			_incoming_draw_key = key
			queue_redraw()
	if dragging and game!=null and game.hud!=null:game.hud.scroll_equipment_drag(get_global_mouse_position(),delta)
