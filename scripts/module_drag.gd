extends Control
## Drag sources without grids: installed sockets and rows on the gunsmith bench.

const KeyBindings := preload("res://scripts/key_bindings.gd")
var hud
var source: WeakRef
var payload: Dictionary = {}
var part: Dictionary = {}
var press := Vector2.ZERO
var compatible := false

func setup(owner_hud) -> void:
	hud = owner_hud
	name = "MountedModuleDrag"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 245
	size = Vector2(58, 58)
	cancel()

func bind_source(button: Control, uid: String, kind: String = "", socket: Variant = "", external_source: String = "") -> void:
	button.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var entry: Dictionary = hud.game.expedition._find(hud.state, uid) if kind.is_empty() else hud.mounted_module(uid, kind, socket, external_source)
			if entry.is_empty():
				return
			source = weakref(button)
			payload = {"uid":uid, "kind":kind, "socket":socket, "external_source":external_source}
			part = entry.duplicate(true)
			press = button.get_global_transform() * event.position
			set_process_input(true)
	)

func cancel() -> void:
	source = null
	part = {}
	payload = {}
	hide()
	set_process_input(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel()

func _input(event: InputEvent) -> void:
	if source == null:
		return
	var button: Control = source.get_ref()
	if not is_instance_valid(button) or button.is_queued_for_deletion() or not button.is_visible_in_tree():
		cancel()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if KeyBindings.event_key(event) == KEY_ESCAPE and visible:
			cancel()
			get_viewport().set_input_as_handled()
			return
		if hud.game.key_matches(event,"rotate_item") and visible:
			part.rotated = not bool(part.get("rotated",false))
			_refresh_position(get_global_mouse_position())
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and (visible or press.distance_to(event.position) >= 6.0):
		# Relinquish the button press once it is a drag, so it can't also choose a slot.
		if not visible and button is BaseButton:
			button.set_pressed_no_signal(false)
		hud.item_hover.dismiss()
		show()
		_refresh_position(event.position)
		get_viewport().set_input_as_handled()
	if not event is InputEventMouseButton:
		return
	if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var was_visible := visible
		cancel()
		if was_visible:
			get_viewport().set_input_as_handled()
	elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not visible:
			cancel()
			return
		var dropped := payload
		var entry := part
		cancel()
		get_viewport().set_input_as_handled()
		hud.finish_module_drag(dropped, entry, event.position)

func _refresh_position(point: Vector2) -> void:
	global_position = point + Vector2(13, 14)
	compatible = hud.module_drag_preview(payload, part, point)
	queue_redraw()

func _draw() -> void:
	if part.is_empty():
		return
	var border := Color("77bcb9") if compatible else Color("dc8877")
	var area := Rect2(Vector2.ZERO,size)
	draw_rect(area, Color("152831", 0.86))
	draw_rect(area, border, false, 2)
	ItemArt.paint(self,area.grow(-4),part,GameCatalog.items().get(part.id,{}),get_theme_default_font(),0.92)
