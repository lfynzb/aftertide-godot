extends Control
## Field HUD with a shared readout and hand-drawn frames for each encounter.

const SIZE := Vector2(408,94)
const CREAM := Color("f2e8ce")
const INK := Color("090f17")
const ALLOY := Color("877358")
const SHIELD := Color("86d8ec")
const ForgeRooms := preload("res://scripts/forge_rooms.gd")
const STYLES := {
	"breaker":{"metal":"79a8a8","deep":"154451","light":"6ad4d2","art":preload("res://assets/ui/boss_challenges/tidebreaker.webp"),"face":Vector2(.52,.29),"crop":215.0},
	"frost":{"metal":"9ab6d4","deep":"294a76","light":"9fdcff","art":preload("res://assets/ui/boss_challenges/watcher.webp"),"face":Vector2(.50,.276),"crop":195.0},
	"captain":{"metal":"b89866","deep":"4f2858","light":"d4a5eb","art":preload("res://assets/ui/boss_challenges/captain.webp"),"face":Vector2(.50,.27),"crop":200.0},
	"satan":{"metal":"c18266","deep":"781e27","light":"ff9b58","art":preload("res://assets/ui/boss_challenges/satan.webp"),"face":Vector2(.50,.30),"crop":205.0},
	"michael":{"metal":"dfc28a","deep":"8f632a","light":"fff0ab","art":preload("res://assets/ui/boss_challenges/michael.webp"),"face":Vector2(.50,.29),"crop":196.0},
}

var variant := ""
var life := 0.0
var life_max := 1.0
var shield := 0.0
var shield_max := 0.0
var _target_id := ""
var _accent := ALLOY
var _ghost_ratio := 1.0
var _protected := false
var _next_trial := 0.0
var _trial_fraction := -1.0

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)
	set_process(false)

func update_state(id: String, next_variant: String, accent: Color, health: float, total: float, guard: float, guard_max: float, protected: bool, next_trial: float, trial: float) -> void:
	if _target_id==id and variant==next_variant and life==health and life_max==total and shield==guard and shield_max==guard_max and _protected==protected and _next_trial==next_trial and _trial_fraction==trial:return
	if _target_id!=id or variant!=next_variant or life_max!=total:
		_ghost_ratio=clampf(health/maxf(1.0,total),0,1)
	life=health
	life_max=total
	_ghost_ratio=maxf(_ghost_ratio,_ratio())
	shield=guard
	shield_max=guard_max
	variant=next_variant
	_target_id=id
	_accent=accent
	_protected=protected
	_next_trial=next_trial
	_trial_fraction=trial
	set_process(_ghost_ratio>_ratio())
	queue_redraw()

func _process(delta: float) -> void:
	_ghost_ratio=move_toward(_ghost_ratio,_ratio(),delta*.78)
	queue_redraw()
	if is_equal_approx(_ghost_ratio,_ratio()):set_process(false)

func _ratio() -> float:
	return clampf(life/maxf(1.0,life_max),0.0,1.0)

func _draw() -> void:
	var style: Dictionary = STYLES.get(variant,{})
	if style.is_empty() and variant.ends_with("_boss"):
		var frame:=ForgeRooms.guardian_frame(variant.trim_suffix("_boss"))
		if frame.has_area():
			style={"art":ForgeRooms.FIGURES,"face":(frame.position+frame.size*Vector2(.5,.32))/ForgeRooms.FIGURES.get_size(),"crop":frame.size.y*.51}
	var metal := Color(style.get("metal",_accent))
	var deep := Color(style.get("deep",_accent.darkened(.6)))
	var light := Color(style.get("light",_accent))
	var end := size.x-72.0
	var plate := PackedVector2Array([Vector2(1,45),Vector2(17,28),Vector2(22,8),Vector2(end+19,8),
		Vector2(end+42,45),Vector2(end+23,80),Vector2(30,85),Vector2(22,78)])
	draw_set_transform(Vector2(0,2))
	draw_colored_polygon(plate,Color(0,0,0,.60))
	draw_set_transform(Vector2.ZERO)
	_face(plate,INK.lerp(deep,.12),Color(metal,.58),1.2)
	draw_polyline(PackedVector2Array([Vector2(6,45),Vector2(26,32),Vector2(end+20,32)]),Color(metal,.64),1.6,true)
	draw_polyline(PackedVector2Array([Vector2(10,52),Vector2(31,78),Vector2(end+14,78)]),Color(metal,.33),1.0,true)
	_track(Rect2(21,37,end-16,23),metal,deep,light)
	_rail_lug(Vector2(15,46),metal,deep,light)
	_portrait(Vector2(size.x-40.0,47.0),style,metal,deep,light)

func _track(track: Rect2, metal: Color, deep: Color, light: Color) -> void:
	var at := track.position
	var end := track.end.x
	var frame := PackedVector2Array([at-Vector2(9,2),Vector2(end+6,at.y-2),
		Vector2(end+1,track.end.y+2),Vector2(at.x+10,track.end.y+2)])
	_face(frame,Color("1f2831"),metal,1.55)
	draw_line(at+Vector2(5,1),Vector2(end,at.y+1),Color(metal.lightened(.45),.66),1.2,true)
	var start := at.x+8.0
	var span := end-start
	var current := start+span*_ratio()
	var faded := start+span*_ghost_ratio
	if faded>current:
		draw_rect(Rect2(current,at.y+4,faded-current,track.size.y-8),Color(light,.51))
	if current>start:
		var width := current-start
		var top := at.y+4.0
		var bottom := track.end.y-4.0
		var fill := deep.lerp(light,.42) if _protected else deep
		draw_rect(Rect2(start,top,width,bottom-top),fill)
		draw_rect(Rect2(start,top,width,4.0),Color(light,.56))
		draw_line(Vector2(start,bottom-1.0),Vector2(current,bottom-1.0),Color(light,.59),1.5)
		_inlay(start,current,top,bottom,light)
		var tip := minf(11.0,width)
		draw_colored_polygon(PackedVector2Array([Vector2(current-tip,top),Vector2(current,top),
			Vector2(current,bottom),Vector2(current-tip*.30,bottom)]),Color(light,.87))
	if _next_trial > 0.0:
		var notch := Vector2(start+span*_next_trial,at.y)
		draw_colored_polygon(PackedVector2Array([notch-Vector2(3,2),notch+Vector2(3,-2),notch+Vector2(0,4)]),CREAM)
	if shield_max>0.0:
		draw_rect(Rect2(start,track.end.y+3,span,3),Color(SHIELD,.24))
		draw_rect(Rect2(start,track.end.y+3,span*clampf(shield/shield_max,0.0,1.0),3),SHIELD)
	elif _trial_fraction>=0.0:
		draw_rect(Rect2(start,track.end.y+3,span,3),Color(light,.22))
		draw_rect(Rect2(start,track.end.y+3,span*_trial_fraction,3),light)

func _rail_lug(center: Vector2, metal: Color, deep: Color, light: Color) -> void:
	match variant:
		"breaker":
			_face(_outline(center,9.0,6,0),deep.darkened(.42),metal,1.45)
			draw_circle(center,2.5,light,true,-1,true)
			draw_line(center+Vector2(-6,5),center+Vector2(5,-5),Color(metal,.8),1.3,true)
		"frost":
			_face(PackedVector2Array([center+Vector2(-15,-4),center+Vector2(2,-13),center+Vector2(12,-4),
				center+Vector2(5,12)]),deep.lightened(.33),metal,1.3)
			draw_line(center+Vector2(-14,-4),center+Vector2(7,0),light,1.7,true)
			draw_line(center+Vector2(2,-12),center+Vector2(7,0),Color(light,.65),1.25,true)
		"captain":
			var latch := PackedVector2Array([center+Vector2(-10,-5),center+Vector2(-3,-10),center+Vector2(7,-7),
				center+Vector2(9,6),center+Vector2(-1,11),center+Vector2(-10,5)])
			_face(latch,deep.darkened(.37),metal,1.6)
			draw_circle(center-Vector2(4,2),1.8,metal.lightened(.25))
			draw_circle(center+Vector2(4,3),1.8,metal.lightened(.25))
		"satan":
			_face(PackedVector2Array([center+Vector2(-13,7),center+Vector2(-4,-7),center+Vector2(1,-11),
				center+Vector2(10,-8),center+Vector2(4,2),center+Vector2(-7,9)]),deep.darkened(.32),metal,1.35)
			draw_line(center+Vector2(-5,3),center+Vector2(3,-5),light,2.0,true)
		"michael":
			_face(_outline(center,11.0,4,0),deep.darkened(.25),metal,1.25)
			_face(_outline(center,5.0,4,0),light,CREAM,.9)

func _inlay(start: float, end: float, top: float, bottom: float, light: Color) -> void:
	var middle := (top+bottom)*.5
	var detail := Color(light,.38)
	for index in range(floori((end-start)/21.0)):
		var x := start+float(index)*21.0+3.0
		match variant:
			"breaker":
				draw_polyline(PackedVector2Array([Vector2(x,middle+2),Vector2(x+5,middle-1),
					Vector2(x+9,middle-1),Vector2(x+14,middle+2),Vector2(x+17,middle+1)]),detail,1.5,true)
			"frost":
				draw_colored_polygon(PackedVector2Array([Vector2(x,top),Vector2(x+12,top),
					Vector2(x+5,bottom),Vector2(x,bottom)]),detail)
			"captain":
				draw_line(Vector2(x,middle-3),Vector2(x+14,middle-3),detail,1.4,true)
				draw_circle(Vector2(x+2,middle+3),1.1,detail,true,-1,true)
				draw_circle(Vector2(x+12,middle+3),1.1,detail,true,-1,true)
			"satan":
				draw_polyline(PackedVector2Array([Vector2(x,bottom),Vector2(x+6,middle),
					Vector2(x+5,middle-2),Vector2(x+11,top),Vector2(x+14,top+4)]),detail,1.8,true)
			"michael":
				draw_colored_polygon(PackedVector2Array([Vector2(x,middle),Vector2(x+8,top+2),
					Vector2(x+17,middle),Vector2(x+8,bottom-2)]),detail)
			_:
				draw_line(Vector2(x+6,top),Vector2(x,bottom),detail,1.0,true)

func _portrait(center: Vector2, style: Dictionary, metal: Color, deep: Color, light: Color) -> void:
	var rim := _badge_outline(center)
	draw_circle(center+Vector2(0,2),38.0,Color(0,0,0,.38),true,-1,true)
	_face(rim,Color("16212a").lerp(deep,.38),metal,2.0)
	var lens := _outline(center,28.0,8 if variant=="captain" or variant=="breaker" else 20,-PI*.125)
	var portrait: Texture2D = style.get("art")
	if portrait:
		var uv := PackedVector2Array()
		var crop: Vector2 = Vector2.ONE*float(style.crop)/portrait.get_size()
		for point in lens:
			uv.append(Vector2(style.face)+(point-center)/56.0*crop)
		draw_polygon(lens,PackedColorArray([Color.WHITE]),uv,portrait)
	else:
		draw_circle(center,26.0,deep,true,-1,true)
		_face(_outline(center,18.0,4,0.0),deep.lightened(.18),light,1.7)
		draw_circle(center,7.0,light,true,-1,true)
	_outline_stroke(lens,Color(metal.lightened(.20),.84),1.25)
	_badge_trim(center,metal,light)

func _badge_outline(center: Vector2) -> PackedVector2Array:
	match variant:
		"breaker":
			return _outline(center,36.0,8,PI*.125)
		"frost":
			return PackedVector2Array([center+Vector2(0,-41),center+Vector2(28,-28),center+Vector2(37,-3),
				center+Vector2(26,25),center+Vector2(0,39),center+Vector2(-26,25),center+Vector2(-37,-3),center+Vector2(-28,-28)])
		"captain":
			return _outline(center,36.0,12,0.0)
		"satan":
			return PackedVector2Array([center+Vector2(-30,-34),center+Vector2(-19,-28),center+Vector2(19,-28),center+Vector2(30,-34),
				center+Vector2(37,-16),center+Vector2(35,19),center+Vector2(20,32),center+Vector2(0,40),
				center+Vector2(-20,32),center+Vector2(-35,19),center+Vector2(-37,-16)])
	return _outline(center,36.0,28,0.0)

func _badge_trim(center: Vector2, metal: Color, light: Color) -> void:
	match variant:
		"breaker":
			for side in [-1.0,1.0]:
				for rung in range(3):
					var start := center+Vector2(side*32.0,-11.0+rung*10.0)
					draw_line(start,start+Vector2(side*7.0,-3.0),light,2.2,true)
		"frost":
			for direction in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
				var side: Vector2 = direction.orthogonal()*4.0
				var root: Vector2 = center+direction*30.0
				_face(PackedVector2Array([root-side,root+direction*11.0,root+side]),metal.lightened(.22),light,1.0)
		"captain":
			for tick in range(12):
				var direction := Vector2.from_angle(tick*TAU/12.0)
				draw_line(center+direction*30.0,center+direction*(36.0 if tick%3==0 else 33.0),metal.lightened(.34),2.0,true)
		"satan":
			for side in [-1.0,1.0]:
				_face(PackedVector2Array([center+Vector2(side*23,-28),center+Vector2(side*30,-42),
					center+Vector2(side*38,-33),center+Vector2(side*35,-11)]),Color("5d2930"),metal,1.15)
				draw_line(center+Vector2(side*29,20),center+Vector2(side*14,33),light,2.0,true)
		"michael":
			draw_arc(center,39.0,PI*1.10,PI*1.90,20,light,1.6,true)
			for side in [-1.0,1.0]:
				for plume in range(3):
					var root := center+Vector2(side*(34-plume*3),3+plume*8)
					draw_line(root,root+Vector2(side*6,-6),light,1.6,true)
			_face(_outline(center+Vector2(0,-37),5.0,4,0),light,CREAM,.8)

func _outline(center: Vector2, radius: float, points: int, angle: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for index in range(points):
		polygon.append(center+Vector2.from_angle(angle+float(index)*TAU/float(points))*radius)
	return polygon

func _face(points: PackedVector2Array, fill: Color, stroke: Color, width: float) -> void:
	draw_colored_polygon(points,fill)
	_outline_stroke(points,stroke,width)

func _outline_stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	var stroke := points.duplicate()
	stroke.append(points[0])
	draw_polyline(stroke,color,width,true)
