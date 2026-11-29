extends Control

const HarborUI := preload("res://scripts/lighthouse_ui.gd")
const Sim := preload("res://scripts/racing_sim.gd")
const SPEED_CONVERSION := .58
const FOLLOW_REFERENCE_SIZE := Vector2(1240.0,780.0)
enum CameraMode { CHASE, OVERVIEW, HIGH_CHASE, WIDE_CHASE }
const NEXT_CAMERA_TEXT := ["全景视角 C","高位跟车 C","更高跟车 C","近距跟车 C"]
const FOLLOW_ZOOM := {CameraMode.CHASE:2.35,CameraMode.HIGH_CHASE:1.60,CameraMode.WIDE_CHASE:1.12}

class Speedometer extends Control:
	const ARC_START := PI*.75
	const ARC_LENGTH := PI*1.5
	const CRUISE_COLOR := Color("a0d2c3")
	const GREEN_DRIFT_COLOR := Color("8ce1a9")
	const RED_DRIFT_COLOR := Color("ff9386")
	const CAPTION_FONT := preload("res://assets/NotoSansCJKsc-Regular.otf")
	var speed_kmh := 0.0
	var speed_limit := 320.0
	var drift_level: int = Sim.DriftLevel.NONE
	var drift_status: Label

	func _ready() -> void:
		drift_status=Label.new()
		drift_status.name="RacingDriftStatus"
		drift_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
		drift_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		drift_status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		drift_status.add_theme_font_override("font",CAPTION_FONT)
		drift_status.add_theme_font_size_override("font_size",16)
		add_child(drift_status)
		drift_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		drift_status.offset_left=-34.0
		drift_status.offset_right=34.0
		drift_status.offset_top=-30.0
		drift_status.offset_bottom=-5.0
		drift_status.hide()

	func update_speed(value: float, level: int) -> void:
		if is_equal_approx(speed_kmh,value) and drift_level==level:return
		speed_kmh=value
		if drift_level!=level:
			drift_level=level
			_update_drift_status()
		queue_redraw()

	func _drift_color() -> Color:
		match drift_level:
			Sim.DriftLevel.GREEN:return GREEN_DRIFT_COLOR
			Sim.DriftLevel.RED:return RED_DRIFT_COLOR
		return CRUISE_COLOR

	func _update_drift_status() -> void:
		drift_status.visible=drift_level!=Sim.DriftLevel.NONE
		if not drift_status.visible:return
		drift_status.text="红漂" if drift_level==Sim.DriftLevel.RED else "绿漂"
		var accent := _drift_color()
		drift_status.add_theme_color_override("font_color",accent)
		drift_status.add_theme_stylebox_override("normal",HarborUI.round_edges(HarborUI.panel_style(Color("14232a",.93),Color(accent,.75),2),5))

	func _draw() -> void:
		var center := size*.5
		var radius := minf(size.x,size.y)*.465
		var accent := _drift_color()
		var rate := clampf(speed_kmh/speed_limit,0.0,1.0)
		draw_circle(center+Vector2(0,3),radius+2.0,Color("060a0c",.58),true,-1.0,true)
		draw_circle(center,radius,Color("14232a",.89),true,-1.0,true)
		var rim := Color("a4916e",.85) if drift_level==Sim.DriftLevel.NONE else Color(accent,.75)
		draw_arc(center,radius,0.0,TAU,96,rim,1.0,true)
		draw_arc(center,radius*.86,ARC_START,ARC_START+ARC_LENGTH,64,Color("587079"),1.0,true)
		if rate>0.0:
			draw_arc(center,radius*.86,ARC_START,ARC_START+ARC_LENGTH*rate,64,Color(accent,.71),3.0,true)
		for index in range(17):
			var ratio := float(index)/16.0
			var heading := Vector2.from_angle(ARC_START+ARC_LENGTH*ratio)
			var numbered := index%4==0
			draw_line(center+heading*radius*.82,center+heading*radius*(.72 if numbered else .77),Color("d0c4a8"),1.2,true)
			if numbered:
				_text(center+heading*radius*.61+Vector2(0,3),str(roundi(speed_limit*ratio)),10,HarborUI.MUTED)
		var needle := Vector2.from_angle(ARC_START+ARC_LENGTH*rate)
		var side := needle.orthogonal()*2.4
		draw_colored_polygon(PackedVector2Array([center-needle*6-side,center+needle*radius*.66,center-needle*6+side]),accent)
		draw_circle(center,4.5,Color("ebd8b3"),true,-1.0,true)
		_text(center+Vector2(0,radius*.45),str(roundi(speed_kmh)),22,HarborUI.PAPER)
		_text(center+Vector2(0,radius*.66),"km/h",10,HarborUI.MUTED)

	func _text(middle: Vector2, value: String, pixels: int, color: Color) -> void:
		var font := ThemeDB.fallback_font
		var text_width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		draw_string(font,middle-Vector2(text_width*.5,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)

var simulation: Sim
var camera_mode: int = CameraMode.CHASE
var follow_camera: bool:
	get: return camera_mode!=CameraMode.OVERVIEW
var paused := false
var hud
var record_result: Callable
var can_drive: Callable
var status_panel: Control
var banner: Label
var clock_label: Label
var lap_label: Label
var speedometer: Speedometer
var camera_button: Button
var _accumulator := 0.0
var _camera_angle := 0.0
var _camera_position := Vector2.ZERO
var _marks: Array[Vector2] = []
var _mark_timer := 0.0
var _brake_lights := false

func setup(owner_hud, vehicle: Dictionary, track_id: String, on_result: Callable, driver_check: Callable) -> void:
	hud = owner_hud
	record_result = on_result
	can_drive=driver_check
	simulation=Sim.new(track_id)
	simulation.reset(vehicle)
	_camera_position=simulation.position
	_camera_angle=simulation.heading

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().focus_exited.connect(_pause)
	var bar: PanelContainer=hud._panel(self)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left=18.0;bar.offset_right=-18.0;bar.offset_top=14.0;bar.offset_bottom=72.0
	bar.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(Color("152831",.94),HarborUI.BRASS,10),6))
	var row: HBoxContainer=hud._hbox(bar,14)
	var title: Label=hud._label(simulation.car.name,17,HarborUI.PAPER)
	row.add_child(title)
	lap_label=hud._label("",15,HarborUI.MUTED);lap_label.name="RacingProgress";row.add_child(lap_label)
	clock_label=hud._label("",19,HarborUI.AMBER);clock_label.name="RacingClock";row.add_child(clock_label)
	row.add_spacer(false)
	camera_button=_add_action(row,NEXT_CAMERA_TEXT[camera_mode],_toggle_camera)
	camera_button.name="RacingCamera"
	_add_action(row,"暂停 Esc",_pause)
	var controls: Label=hud._label("W 油门 · S 刹车／倒车 · A / D 转向 · 空格 手刹",14,HarborUI.PAPER)
	controls.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	add_child(controls);controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_bottom=-12;controls.offset_top=-42
	speedometer=Speedometer.new()
	speedometer.name="RacingSpeedometer"
	speedometer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	speedometer.speed_limit=maxf(160.0,ceilf(float(simulation.car.top)*SPEED_CONVERSION/80.0)*80.0)
	add_child(speedometer)
	speedometer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_layout_speedometer()
	resized.connect(_layout_speedometer)
	banner=hud._label("3",46,HarborUI.PAPER)
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_outline_color",Color("11232b"))
	banner.add_theme_constant_override("outline_size",10)
	add_child(banner);banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_update_readouts()

func _process(delta: float) -> void:
	if not can_drive.call():
		_leave()
		return
	if paused or simulation.completed:return
	var accelerating := Input.is_physical_key_pressed(KEY_W)
	var braking := Input.is_physical_key_pressed(KEY_S)
	var steer := float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var drift := Input.is_physical_key_pressed(KEY_SPACE)
	_brake_lights = braking or drift
	_accumulator += minf(delta,.125)
	while _accumulator >= Sim.STEP:
		_accumulator -= Sim.STEP
		simulation.step(Sim.STEP,accelerating,braking,steer,drift)
		_record_marks(Sim.STEP)
		if simulation.completed:
			var power_gain: int=record_result.call(simulation.elapsed,simulation.score())
			_show_result(power_gain)
			break
	_camera_position=_camera_position.lerp(simulation.position,1.0-exp(-delta*12.0))
	_camera_angle=lerp_angle(_camera_angle,simulation.heading,1.0-exp(-delta*8.5))
	_update_readouts()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:return
	if (paused or simulation.completed) and (event.is_action("ui_accept") or event.is_action("ui_focus_next") or event.is_action("ui_focus_prev")):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:return
	match event.physical_keycode:
		KEY_C: _toggle_camera()
		KEY_ESCAPE:
			if simulation.completed:_leave()
			elif paused:_resume()
			else:_pause()
		KEY_R: _retry()

func _record_marks(delta: float) -> void:
	_mark_timer += delta
	if _mark_timer<.045:return
	_mark_timer=0.0
	if not simulation.drift or simulation.velocity.length()<65.0:return
	var side := Vector2.from_angle(simulation.heading).orthogonal()*7.3
	_marks.append(simulation.position-side)
	_marks.append(simulation.position+side)
	if _marks.size()>144:
		_marks.pop_front()
		_marks.pop_front()

func _update_readouts() -> void:
	var total: int = simulation.course.gates.size()
	var passed: int = total-1 if simulation.next_gate==0 else simulation.next_gate-1
	lap_label.text="第 %d / %d 圈   ·   检查点 %d / %d"%[mini(simulation.laps.size()+1,Sim.TOTAL_LAPS),Sim.TOTAL_LAPS,passed,total-1]
	clock_label.text=Sim.time_text(simulation.elapsed)
	speedometer.update_speed(simulation.velocity.length()*SPEED_CONVERSION,simulation.drift_level)
	banner.visible=simulation.countdown>0.0 and not paused
	banner.text=str(maxi(1,ceili(simulation.countdown)))

func _toggle_camera() -> void:
	camera_mode=(camera_mode+1)%NEXT_CAMERA_TEXT.size()
	camera_button.text=NEXT_CAMERA_TEXT[camera_mode]
	queue_redraw()

func _layout_speedometer() -> void:
	var gauge_size := clampf(size.y*.23,122.0,170.0)
	speedometer.offset_right=-22.0
	speedometer.offset_left=-22.0-gauge_size
	speedometer.offset_bottom=-16.0
	speedometer.offset_top=-16.0-gauge_size
	speedometer.queue_redraw()

func _pause() -> void:
	if paused or simulation.completed or not is_visible_in_tree():return
	paused=true
	banner.hide()
	var body:=_open_status()
	body.add_child(HarborUI.heading(hud._label("计时暂停",25,HarborUI.PAPER)))
	var actions: HBoxContainer=hud._hbox(body,8)
	_add_action(actions,"继续",_resume,true)
	_add_action(actions,"重跑 R",_retry)
	_add_action(actions,"退出赛道",_leave)
	_focus_actions(actions)

func _resume() -> void:
	_close_status()
	paused=false
	_update_readouts()

func _retry() -> void:
	if not can_drive.call():
		_leave()
		return
	simulation.reset(simulation.car)
	_accumulator=0.0
	_marks.clear()
	_mark_timer=0.0
	_camera_position=simulation.position
	_camera_angle=simulation.heading
	_resume()
	queue_redraw()

func _show_result(power_gain: int) -> void:
	var body := _open_status()
	body.add_child(hud._label(simulation.course.name,14,HarborUI.MUTED))
	var grade := simulation.grade()
	body.add_child(HarborUI.heading(hud._label("%s  ·  %s 分"%[grade,simulation.score()],34,HarborUI.AMBER)))
	body.add_child(hud._label("总用时  %s"%Sim.time_text(simulation.elapsed),20,HarborUI.PAPER))
	for index in range(simulation.laps.size()):
		body.add_child(hud._label("第 %d 圈  %s"%[index+1,Sim.time_text(simulation.laps[index])],15,HarborUI.MUTED))
	if grade!="SSS":
		var next: String=Sim.GRADES[Sim.GRADES.find(grade)+1]
		body.add_child(hud._label("%s 目标  %s"%[next,Sim.time_text(Sim.grade_time_ms(simulation.course.id,next)/1000.0)],14,HarborUI.AMBER))
	var summary := "本次战斗力 +0"
	if power_gain>0:summary="刷新赛道最高分 · 战斗力 +%d"%power_gain
	elif power_gain<0:summary="存档写入失败，本次成绩未保存。"
	var outcome: Label=hud._paragraph(summary,14,HarborUI.AMBER if power_gain>0 else HarborUI.MUTED)
	outcome.name="RacingPowerOutcome"
	body.add_child(outcome)
	var actions: HBoxContainer=hud._hbox(body,8)
	_add_action(actions,"再跑一次 R",_retry,true)
	_add_action(actions,"返回选车",_leave)
	_focus_actions(actions)

func _add_action(parent: HBoxContainer, label: String, callback: Callable, primary: bool = false) -> Button:
	var button := HarborUI.button(hud,label,callback,primary)
	parent.add_child(button)
	HarborUI.animate_choice(button,"visual",1.08)
	return button

func _focus_actions(actions: HBoxContainer) -> void:
	var buttons := actions.get_children()
	for index in range(buttons.size()):
		var button: Button = buttons[index]
		button.focus_next=button.get_path_to(buttons[(index+1)%buttons.size()])
		button.focus_previous=button.get_path_to(buttons[posmod(index-1,buttons.size())])
	buttons[0].grab_focus()

func _open_status() -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color=Color("09141a",.76)
	add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status_panel=shade
	var center:=CenterContainer.new()
	shade.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card: PanelContainer=hud._panel(center)
	card.custom_minimum_size.x=350
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(HarborUI.INK,HarborUI.BRASS,22),8))
	return hud._vbox(card,10)

func _close_status() -> void:
	if is_instance_valid(status_panel):
		status_panel.hide()
		status_panel.queue_free()
	status_panel=null

func _leave() -> void:
	set_process(false)
	set_process_input(false)
	hide()
	get_parent().queue_free()
	hud.rebuild_current_panel()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("101b22"))
	var field_size: Vector2=simulation.course.size
	var scale:=maxf(.05,minf((size.x-30.0)/field_size.x,(size.y-132.0)/field_size.y))
	var angle:=0.0
	var offset:=Vector2(size.x*.5,size.y*.5+16.0)-field_size*scale*.5
	if follow_camera:
		var zoom: float=FOLLOW_ZOOM[camera_mode]
		scale=maxf(.05,minf((size.x-30.0)/FOLLOW_REFERENCE_SIZE.x,(size.y-132.0)/FOLLOW_REFERENCE_SIZE.y))*zoom
		angle=-_camera_angle-PI/2.0
		offset=Vector2(size.x*.5,size.y*.60)-_camera_position.rotated(angle)*scale
	var transform := Transform2D(angle,Vector2.ONE*scale,0.0,offset)
	draw_set_transform_matrix(transform)
	simulation.course.paint(self,simulation.next_gate)
	for index in range(_marks.size()):
		draw_circle(_marks[index],1.6,Color("111d23",float(index+1)/float(_marks.size())*.68))
	draw_set_transform_matrix(transform*Transform2D(simulation.heading,simulation.position))
	_paint_car()
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _paint_car() -> void:
	var id: String = simulation.car.id
	var paint: Color = simulation.car.color
	var touring := id in ["car_spectre", "car_urus", "car_purosangue"]
	var wedge := id in ["car_revuelto", "car_veneno", "car_ep9", "car_valkyrja", "car_u9"]
	var wide := 10.0 if touring else 8.4
	var nose := wide - (3.4 if wedge else 1.5)
	var cockpit_back := -10.0 if touring else -6.8
	var cockpit_front := 5.5 if wedge else 3.2
	var hull := PackedVector2Array([
		Vector2(-17,-wide+1), Vector2(-13,-wide), Vector2(8,-wide), Vector2(16,-nose),
		Vector2(17,0), Vector2(16,nose), Vector2(8,wide), Vector2(-13,wide), Vector2(-17,wide-1),
	])
	draw_rect(Rect2(-16,-wide+1,35,wide*2+1),Color("101820",.60))
	for side: float in [-1.0,1.0]:
		for axle: float in [-11.0,8.0]:
			draw_rect(Rect2(axle,side*(wide-.2)-1.7,5.5,3.4),Color("080e12"))
	draw_colored_polygon(hull,paint.darkened(.42))
	draw_colored_polygon(Transform2D(0.0,Vector2(.96,.83),0.0,Vector2.ZERO)*hull,paint)
	for side: float in [-1.0,1.0]:
		draw_line(Vector2(-12,side*(wide-1.6)),Vector2(8,side*(wide-1.6)),paint.lightened(.32),1.0,true)
		draw_line(Vector2(13.4,side*(nose-.7)),Vector2(15.6,side*(nose-2.1)),Color("fff2ce"),1.8,true)
		var tail_from := Vector2(-16,side*(wide-1.8))
		var tail_to := Vector2(-16,side*(wide-4.2))
		if _brake_lights:
			draw_line(tail_from-Vector2(1,0),tail_to-Vector2(1,0),Color("ff3827",.38),4.4,true)
		draw_line(tail_from,tail_to,Color("ffc89b") if _brake_lights else Color("be4c3c"),1.6,true)
		var crease := PackedVector2Array([Vector2(14,side*(nose-1.9)),Vector2(10,side*(wide-3.1)),Vector2(5,side*(wide-2.4))])
		draw_polyline(crease,paint.lightened(.42),.8,true)
		# Flared mirror and body-colored shell sit outside the cockpit.
		draw_line(Vector2(3,side*(wide-1.5)),Vector2(4,side*(wide+1.5)),Color("252d2e"),1.15,true)
		draw_line(Vector2(4,side*(wide+1.5)),Vector2(1.6,side*(wide+1.4)),paint.lightened(.33),1.6,true)
		if wedge:
			draw_colored_polygon(PackedVector2Array([Vector2(-3,side*(wide-1.5)),Vector2(-10,side*(wide-1.1)),Vector2(-8,side*(wide-3.4))]),Color("182227"))
	for rib in range(3 if touring else 5):
		var x := -15.0+float(rib)*(1.1 if touring else 1.45)
		draw_line(Vector2(x,-3.0),Vector2(x,3.0),paint.darkened(.52),.65,true)
	# Windshield ahead of two exposed seats, leaving the center of the car open.
	draw_rect(Rect2(cockpit_back,-5.4,cockpit_front-cockpit_back,10.8),Color("131c21"))
	for y: float in [-4.6,1.0]:
		draw_rect(Rect2(cockpit_back+1.1,y,4.2,3.5),Color("b39572"))
		draw_rect(Rect2(cockpit_back+1.1,y+.4,1.4,2.7),Color("e0bd93"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cockpit_front-1,-5.4),Vector2(cockpit_front+2,-4.0),
		Vector2(cockpit_front+2,4.0),Vector2(cockpit_front-1,5.4),
	]),Color("5a7980"))
	draw_line(Vector2(cockpit_front+1.7,-3.9),Vector2(cockpit_front+1.7,3.9),Color("a3b5b1"),1.0,true)
	if id in ["car_sf90xx","car_911gt3rs","car_ep9","car_veneno","car_zonda","car_w1","car_f80","car_agera","car_jesko"]:
		draw_line(Vector2(-16.8,-wide),Vector2(-16.8,wide),Color("191e21"),2.7,true)
		draw_line(Vector2(-17.6,-wide),Vector2(-17.6,wide),paint.lightened(.29),1.0,true)
	if id in ["car_chiron","car_tourbillon"]:
		draw_colored_polygon(PackedVector2Array([Vector2(15,-3),Vector2(18,0),Vector2(15,3)]),Color("191e21"))
