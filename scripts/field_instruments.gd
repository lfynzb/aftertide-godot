extends RefCounted

## Open-corner instrument housings sit behind the existing interactive controls.
static func plate(panel: PanelContainer, edge: Color, padding: int, opacity: float = .78, mirror: bool = false) -> void:
	var box := StyleBoxEmpty.new()
	for side in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		box.set_content_margin(side,padding)
	panel.add_theme_stylebox_override("panel",box)
	panel.draw.connect(func():
		var w := panel.size.x
		var h := panel.size.y
		if w < 36 or h < 12: return
		var bevel := minf(15,h*.24)
		var points := PackedVector2Array([Vector2(0,bevel),Vector2(bevel,0),Vector2(w,0),Vector2(w,h-bevel),Vector2(w-bevel,h),Vector2(0,h)])
		if mirror:
			for i in points.size(): points[i].x = w - points[i].x
		var dark := Color("07181c",opacity)
		var light := Color("213936",opacity)
		panel.draw_polygon(points,PackedColorArray([light,light,dark,dark,dark,light]))
		panel.draw_polyline(PackedVector2Array([points[0],points[1],points[1].lerp(points[2],.32)]),edge,1.5,true)
		panel.draw_polyline(PackedVector2Array([points[3],points[4],points[4].lerp(points[5],.66)]),Color(edge,.45),1,true)
	)
	panel.resized.connect(panel.queue_redraw)

class Meter extends ProgressBar:
	var ink: Color
	var extent := 0.0
	var loss: Tween
	func _init(tint: Color) -> void:
		ink = tint
		show_percentage = false
		for role in ["background","fill"]:
			add_theme_stylebox_override(role,StyleBoxEmpty.new())
		value_changed.connect(_track)

	func _track(_value: float) -> void:
		var to := ratio
		if loss: loss.kill()
		if not is_visible_in_tree() or extent <= to:
			extent = to
			queue_redraw()
			return
		loss = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		loss.tween_method(func(v: float): extent = v; queue_redraw(),extent,to,.36)

	func _segments(fraction: float, color: Color) -> void:
		var count := 6
		var step := size.x / float(count)
		var shear := minf(4.0,size.y*.42)
		var span := step-2.0-shear
		if span<=0: return
		for i in count:
			var fill := clampf(fraction*count-i,0,1)*span
			if fill<=.01: break
			var x := i*step
			draw_colored_polygon(PackedVector2Array([Vector2(x+shear,0),Vector2(x+shear+fill,0),Vector2(x+fill,size.y),Vector2(x,size.y)]),color)

	func _draw() -> void:
		_segments(1,Color("8bafab",.29))
		if extent > ratio: _segments(extent,Color("ffe4bc",.74))
		_segments(ratio,ink)
