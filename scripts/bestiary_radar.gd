extends Control
const Archive=preload("res://scripts/field_archive.gd")
const Harbor=preload("res://scripts/lighthouse_ui.gd")
var values:PackedFloat32Array
var typeface:Font

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw()->void:
	if values.size()!=Archive.AXES.size():return
	var center:=size*.5+Vector2(0,1)
	var radius:=minf(size.x*.34,size.y*.36)
	if radius<10:return
	var axes:=PackedVector2Array()
	var points:=PackedVector2Array()
	var maxima:=Archive.axis_maxima()
	for i in values.size():
		axes.append(Vector2.from_angle(i*TAU/values.size()-PI*.5))
		points.append(center+axes[i]*radius*clampf(values[i]/maxf(.001,maxima[i]),0,1))
	for fraction in [.25,.5,.75,1.0]:
		var ring:=PackedVector2Array()
		for a:Vector2 in axes:ring.append(center+a*radius*fraction)
		ring.append(ring[0]);draw_polyline(ring,Color("4b6360",.84 if fraction==1 else .49),1,true)
	for direction:Vector2 in axes:draw_line(center,center+direction*radius,Color("526460",.57),1,true)
	draw_colored_polygon(points,Color("9abbaa",.24))
	var outline:=points.duplicate();outline.append(points[0])
	draw_polyline(outline,Harbor.AMBER,2,true)
	for p:Vector2 in points:draw_circle(p,3.4,Harbor.PAPER,true,-1,true)
	for i in axes.size():
		var loc:=center+axes[i]*(radius+16.0)
		draw_string(typeface,loc+Vector2(-40,5),Archive.AXES[i],HORIZONTAL_ALIGNMENT_CENTER,80,13,Harbor.PAPER)
