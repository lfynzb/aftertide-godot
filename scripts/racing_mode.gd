extends RefCounted

const ScenicSelector := preload("res://scripts/scenic_selector.gd")
const HarborUI := preload("res://scripts/lighthouse_ui.gd")
const Specs := preload("res://scripts/racing_car_specs.gd")
const Course := preload("res://scripts/racing_course.gd")
const Run := preload("res://scripts/racing_run.gd")
const Sim := preload("res://scripts/racing_sim.gd")
const ItemArt := preload("res://scripts/item_art.gd")
const VENUE_ART_ROOT := "res://assets/ui/racing_venues/"
const GARAGE_SCENE := preload("res://assets/ui/racing_venues/shipyard-garage.webp")
const HARBOR_SCENE := preload("res://assets/ui/deployment/harbor.webp")
const GARAGE_ATLAS_PATH := "res://assets/ui/harbor_gear/racing-car-renders.webp"
const GARAGE_ATLAS_CELL := Vector2(576,320)
const GARAGE_ATLAS_MODELS := ItemArt.CAR_MODEL_SPRITES+ItemArt.CAR_MODEL_GOLD_RED_SPRITES+ItemArt.CAR_MODEL_RAINBOW_SPRITES
const DRIVING_ADVICE := {
	"car_m4":"起步转向平稳，常规弯先减速，再沿线加速。",
	"car_emira":"入弯响应快，短按方向就能调整走线。",
	"car_911gt3rs":"刹车和入弯响应突出，适合先减速再切到弯心。",
	"car_918":"初段转向灵活，高速弯可小幅修正走线。",
	"car_chiron":"直线极速高，转向渐进，适合提前减速入弯。",
	"car_tourbillon":"直线速度突出，入弯响应平顺，可以提早打方向。",
	"car_evija":"起步和出弯加速突出，对准走线后再给油。",
	"car_agera":"急弯短拉手刹。松开后仍会侧滑，反打更快回正。",
}

class ScenicBackdrop extends Control:
	var scene: Texture2D

	func _paint_scene(anchor: Vector2, tint: Color) -> void:
		var source_size := Vector2(scene.get_size())
		var cover := maxf(size.x/source_size.x,size.y/source_size.y)
		var crop := size/maxf(cover,.01)
		draw_texture_rect_region(scene,Rect2(Vector2.ZERO,size),Rect2((source_size-crop)*anchor,crop),tint)

	func _paint_gradient(first: Vector2, last: Vector2, from: Color, to: Color, vertical: bool = false) -> void:
		var colors := [from,from,to,to] if vertical else [from,to,to,from]
		var corners := PackedVector2Array([first,Vector2(last.x,first.y),last,Vector2(first.x,last.y)])
		draw_polygon(corners,PackedColorArray(colors))

class CourseBackdrop extends ScenicBackdrop:
	func _draw() -> void:
		_paint_scene(Vector2(.5,.58),Color.WHITE)
		_paint_gradient(Vector2.ZERO,Vector2(size.x*.49,size.y),Color("111b20",.89),Color("111b20",.04))
		_paint_gradient(Vector2(0,size.y*.45),size,Color("111b20",0.0),Color("111b20",.60),true)

class RouteSketch extends Control:
	var course: Course
	
	func _draw() -> void:
		if course==null:return
		var scale_factor:=minf((size.x-16.0)/course.size.x,(size.y-8.0)/course.size.y)
		var offset:Vector2=(size-course.size*scale_factor)*.5
		var points:=Transform2D(0,Vector2.ONE*scale_factor,0,offset)*course.centerline
		draw_polyline(points,Color("111919"),4.5,true)
		draw_polyline(points,HarborUI.PAPER,2.2,true)
		draw_circle(points[0],3.5,HarborUI.AMBER,true,-1,true)
		var direction:=course.tangent_at(course.length*.18)
		var mark:=course.at(course.length*.18)*scale_factor+offset
		draw_colored_polygon(PackedVector2Array([mark+direction*5.0,mark-direction*3.0+direction.orthogonal()*3.5,mark-direction*3.0-direction.orthogonal()*3.5]),HarborUI.AMBER)

class GarageBackdrop extends ScenicBackdrop:
	var vehicle_art: Texture2D
	var car: Dictionary
	var definition: Dictionary
	var accent: Color
	var left_width: float
	var right_width: float

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("231c17"))
		_paint_scene(Vector2(.5,.68),Color(.94,.86,.72,.79))
		_paint_gradient(Vector2(0,size.y*.54),size,Color("221b17",.0),Color("141310",.84),true)
		if not car.is_empty():
			var center := Vector2((left_width+size.x-right_width)*.5,size.y*.55)
			var art_width := minf(size.x*.70,size.x-left_width-right_width+151.0)
			var art_size := Vector2(art_width,size.y*.85)
			draw_set_transform(Vector2(center.x,size.y*.75),0.0,Vector2(1,.22))
			for index in range(10):
				draw_circle(Vector2.ZERO,art_width*(.38-float(index)*.018),Color("121210",.09))
			draw_set_transform(Vector2.ZERO)
			_paint_vehicle(Rect2(center-art_size*.5,art_size))
		_paint_gradient(Vector2.ZERO,Vector2(left_width+38,size.y),Color("1a1713",.94),Color("1a1713",.0))
		_paint_gradient(Vector2(size.x-right_width-48,0),size,Color("1a1713",.0),Color("1a1713",.76))
		draw_line(Vector2(0,1),Vector2(size.x,1),Color(accent,.30),1.0)

	func _paint_vehicle(area: Rect2) -> void:
		var index := GARAGE_ATLAS_MODELS.find(car.id)
		if index<0 or vehicle_art==null:
			ItemArt.paint(self,area,car,definition,ThemeDB.fallback_font)
			return
		var source := Rect2(Vector2(index%4,floori(index/4.0))*GARAGE_ATLAS_CELL,GARAGE_ATLAS_CELL)
		var extent := GARAGE_ATLAS_CELL*minf(area.size.x/GARAGE_ATLAS_CELL.x,area.size.y/GARAGE_ATLAS_CELL.y)
		draw_texture_rect_region(vehicle_art,Rect2(area.get_center()-extent*.5,extent),source,Color.WHITE,false,true)

var choosing_vehicle := false
var selected_car := ""
var quality := 4
var selected_track := Course.DEFAULT_ID
var active_run: Control

func reset() -> void:
	choosing_vehicle=false
	selected_car=""
	selected_track=Course.DEFAULT_ID

func render(parent: VBoxContainer, hud) -> void:
	var title: HBoxContainer=hud._hbox(parent,12)
	title.add_child(HarborUI.heading(hud._label("选择车辆" if choosing_vehicle else "赛车模式",28,HarborUI.PAPER)))
	title.add_spacer(false)
	if choosing_vehicle:
		title.add_child(hud._label(Course.TRACKS[selected_track].name,14,HarborUI.MUTED))
		var back := _add_button(title,hud,"‹ 返回赛道",_select_stage.bind(hud,false))
		back.name="RacingBackToTracks"
		_vehicles(parent,hud)
	else:
		_venues(parent,hud)

func _select_stage(hud, vehicle_step: bool) -> void:
	choosing_vehicle=vehicle_step
	hud.rebuild_current_panel()

func _select_venue(hud, track_id: String) -> void:
	if track_id == selected_track or not Course.TRACKS.has(track_id):return
	selected_track=track_id
	hud.rebuild_current_panel()

func _venue_texture(track_id: String) -> Texture2D:
	var path := VENUE_ART_ROOT + track_id + ".webp"
	if not ResourceLoader.exists(path): path = VENUE_ART_ROOT + track_id + ".jpg"
	return load(path) if ResourceLoader.exists(path) else HARBOR_SCENE

func _venues(parent: VBoxContainer, hud) -> void:
	var track: Dictionary=Course.TRACKS[selected_track]
	var backdrop := CourseBackdrop.new()
	backdrop.name="RacingTrackBackdrop"
	backdrop.scene=_venue_texture(selected_track)
	backdrop.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.resized.connect(backdrop.queue_redraw)
	backdrop.clip_contents=true
	backdrop.custom_minimum_size.y=minf(320.0,hud._workspace_content_size().y-60.0)
	backdrop.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(backdrop)
	var margin := MarginContainer.new()
	backdrop.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_"+side,18)
	var row: HBoxContainer=hud._hbox(margin,14)
	var rail := hud._vbox(row,7) as VBoxContainer
	rail.custom_minimum_size.x = clampf(hud._workspace_content_size().x*.23,204,305)
	rail.add_child(HarborUI.heading(hud._label("选择赛道",22,HarborUI.PAPER)))
	var list: VBoxContainer = hud._scroll(rail,0)
	list.add_theme_constant_override("separation",5)
	var scroll := list.get_parent() as ScrollContainer
	scroll.name = "RacingVenueScroll"
	scroll.follow_focus = true
	var index := 0
	for track_id: String in Course.TRACKS:
		index += 1
		var active := track_id == selected_track
		var venue := ScenicSelector.new()
		venue.configure(Course.TRACKS[track_id].name,_venue_texture(track_id),index,
			"%d 圈"%Sim.TOTAL_LAPS,active,_select_venue.bind(hud,track_id))
		venue.name = "RacingVenue_"+track_id
		venue.custom_minimum_size.y = clampf(hud._workspace_content_size().y*.12,54,75)
		list.add_child(venue)
		if active: venue.reveal_selection(scroll)
	row.add_spacer(false)
	var info: VBoxContainer=hud._vbox(row,0)
	info.add_spacer(false)
	var card: PanelContainer=hud._panel(info)
	card.custom_minimum_size.x=258
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(Color("12252d",.97),HarborUI.BRASS,14),5))
	var text: VBoxContainer=hud._vbox(card,8)
	text.add_child(HarborUI.heading(hud._label(track.name,22,HarborUI.PAPER)))
	var route := RouteSketch.new()
	route.name="VenueCircuitOutline"
	route.course=Course.new(selected_track)
	route.custom_minimum_size.y=68
	route.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text.add_child(route)
	text.add_child(hud._label("单人计时  ·  %d 圈"%Sim.TOTAL_LAPS,14,HarborUI.MUTED))
	text.add_child(hud._paragraph(track.description,14,HarborUI.PAPER))
	text.add_child(hud._label("SSS 目标  %s"%Sim.time_text(Sim.sss_target_ms(selected_track)/1000.0),13,HarborUI.AMBER))
	var other_goals := PackedStringArray()
	for grade in ["SS","S","A"]:
		other_goals.append("%s\u00a0%s"%[grade,Sim.time_text(Sim.grade_time_ms(selected_track,grade)/1000.0)])
	text.add_child(hud._paragraph("  ·  ".join(other_goals),12,HarborUI.MUTED))
	text.add_child(HSeparator.new())
	_venue_records(text,hud)
	var next := _add_button(text,hud,"选择车辆  →",_select_stage.bind(hud,true),true)
	next.name="RacingSelectCar"

func _venue_records(parent: VBoxContainer, hud) -> void:
	var catalogue := RaidCatalog.collectibles()
	var expedition: ExpeditionState=hud.game.expedition
	var best_time := 0
	var best_score := 0
	var time_car := ""
	var score_car := ""
	for car_id: String in catalogue:
		if not catalogue[car_id].get("car_model",false):continue
		var record: Dictionary=expedition.racing_records.get(car_id,{})
		var time: int=record.get("best_times",{}).get(selected_track,0)
		var score: int=record.get("best_scores",{}).get(selected_track,0)
		if time>0 and (best_time==0 or time<best_time):
			best_time=time
			time_car=catalogue[car_id].name
		if score>best_score:
			best_score=score
			score_car=catalogue[car_id].name
	parent.add_child(hud._label("当前存档",13,HarborUI.AMBER))
	if best_time==0 and best_score==0:
		var empty: Label=hud._label("本赛道暂无成绩",14,HarborUI.MUTED)
		empty.name="RacingVenueEmptyRecord"
		parent.add_child(empty)
		return
	var time_text := Sim.time_text(best_time/1000.0) if best_time>0 else "—"
	var score_text := "%d 分 · %s"%[best_score,Sim.grade_for_score(best_score,selected_track)] if best_score>0 else "—"
	var fastest: Label=hud._paragraph("最佳用时  %s"%time_text+("\n%s"%time_car if not time_car.is_empty() else ""),14,HarborUI.PAPER)
	fastest.name="RacingVenueBestTime"
	parent.add_child(fastest)
	var highest: Label=hud._paragraph("最高得分  %s"%score_text+("\n%s"%score_car if not score_car.is_empty() else ""),14,HarborUI.PAPER)
	highest.name="RacingVenueBestScore"
	parent.add_child(highest)

func _vehicles(parent: VBoxContainer, hud) -> void:
	var expedition: ExpeditionState=hud.game.expedition
	var owned := _collected_cars(expedition)
	var space: Vector2=hud._workspace_content_size()
	var compact := space.x<1100.0 or space.y<720.0
	var stage := GarageBackdrop.new()
	stage.name="RacingGarageBackdrop"
	stage.scene=GARAGE_SCENE
	stage.accent=HarborUI.BRASS
	stage.left_width=clampf(space.x*.21,192.0,286.0)
	stage.right_width=clampf(space.x*.28,258.0,390.0)
	stage.clip_contents=true
	stage.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	stage.custom_minimum_size.y=350.0
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.resized.connect(stage.queue_redraw)
	parent.add_child(stage)
	var inset := MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","top","right","bottom"]:
		inset.add_theme_constant_override("margin_"+edge,14 if compact else 22)
	var layout: HBoxContainer=hud._hbox(inset,12)
	layout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if owned.is_empty():
		selected_car=""
		layout.add_spacer(false)
		var empty := _garage_details(layout,hud,stage.right_width,compact)
		empty.add_child(HarborUI.heading(hud._label("暂无入藏车型",24,HarborUI.PAPER)))
		empty.add_child(hud._paragraph("行动中成功带出汽车模型后，即可驾驶对应车辆。",15,HarborUI.MUTED))
		var archive := _add_button(empty,hud,"查看汽车模型图鉴",hud.base_ui.navigate.bind("car_collection"))
		archive.name="RacingEmptyCollection"
		return
	if selected_car not in owned:
		selected_car=owned[0]
	quality=_effective_rarity(expedition,selected_car)
	var catalogue := RaidCatalog.collectibles()
	var vehicle := Specs.profile(selected_car,int(expedition.racing_upgrades.get(selected_car,0)))
	var car_entry := {"id":vehicle.id,"rarity":vehicle.rarity,"qty":1}
	stage.car=car_entry
	stage.definition=catalogue[selected_car]
	if ResourceLoader.exists(GARAGE_ATLAS_PATH):stage.vehicle_art=load(GARAGE_ATLAS_PATH)
	stage.accent=GameCatalog.quality_color(car_entry)
	var picker: VBoxContainer=hud._vbox(layout,8)
	picker.custom_minimum_size.x=stage.left_width
	picker.add_child(hud._label("入藏车型",15,HarborUI.PAPER))
	var filters: HBoxContainer=hud._hbox(picker,5)
	for pair in [[4,"金色"],[5,"红色"],[6,"彩色"]]:
		var tier: int=pair[0]
		var filter:=_garage_button(hud,pair[1],_select_quality.bind(hud,tier),tier==quality)
		filter.name="RacingQuality_%d"%tier
		filter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		filter.disabled=not owned.any(func(id):return _effective_rarity(expedition,id)==tier)
		filters.add_child(filter)
		HarborUI.animate_choice(filter,"row",1.36)
	var list: VBoxContainer=hud._scroll(picker,0)
	list.add_theme_constant_override("separation",6)
	var selected: Button
	for id: String in owned:
		if _effective_rarity(expedition,id)!=quality:continue
		var entry:=_garage_button(hud,catalogue[id].name,_select_car.bind(hud,id),id==selected_car)
		entry.name="RacingCar_"+id
		entry.custom_minimum_size.y=32 if compact else 38
		entry.alignment=HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(entry)
		HarborUI.animate_choice(entry,"column",1.20)
		if id==selected_car:selected=entry
	if is_instance_valid(selected):list.get_parent().call_deferred("ensure_control_visible",selected)
	layout.add_spacer(false)
	var display := _garage_details(layout,hud,stage.right_width,compact)
	var name_label: Label=HarborUI.heading(hud._quality_text(vehicle.name,24 if compact else 32,car_entry))
	name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	display.add_child(name_label)
	var detail: Dictionary=expedition.racing_records.get(selected_car,{})
	var power: Label=hud._label("战斗力 %d"%expedition.racing_car_power(selected_car),15,HarborUI.AMBER)
	power.name="RacingSelectedCarPower"
	power.tooltip_text="各赛道最高得分之和"
	display.add_child(power)
	display.add_child(HSeparator.new())
	stats_rows(display,hud,vehicle)
	var track_best: int=detail.get("best_times",{}).get(selected_track,0)
	if track_best>0:
		display.add_child(hud._paragraph("该车本赛道最佳 %s  ·  最高 %d 分"%[Sim.time_text(track_best/1000.0),detail.get("best_scores",{}).get(selected_track,0)],14,HarborUI.PAPER))
	var guidance: String=DRIVING_ADVICE.get(selected_car,"先起步再打方向。弯前减速，短拉手刹更容易控制。")
	var advice: Label=hud._paragraph(guidance,13,HarborUI.AMBER if vehicle.specialist else HarborUI.MUTED)
	advice.name="RacingDrivingAdvice"
	display.add_child(advice)
	display.add_child(hud._paragraph("W 油门 · S 刹车／倒车 · A / D 转向\n空格 手刹 · C 四档视角 · Esc 暂停",13,HarborUI.PAPER))
	var start:=_add_button(display,hud,"开始计时  →",_start.bind(hud),true)
	start.name="RacingStart"
	start.custom_minimum_size.y=43 if compact else 52

func _garage_details(layout: HBoxContainer, hud, width: float, compact: bool) -> VBoxContainer:
	var card: PanelContainer=hud._panel(layout)
	card.custom_minimum_size.x=width
	card.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(Color("241f18",.87),Color("8b7351",.77),12 if compact else 20),8))
	return hud._vbox(card,6 if compact else 10)

func _garage_button(hud, title: String, callback: Callable, selected: bool) -> Button:
	var button := HarborUI.button(hud,title,callback,selected)
	if not selected:
		var fills := {"normal":Color("352b22",.90),"hover":Color("5a4833",.97),"pressed":Color("6b502f",.97),"disabled":Color("211f1a",.78)}
		for state in fills:
			var style: StyleBoxFlat=button.get_theme_stylebox(state).duplicate()
			style.bg_color=fills[state]
			style.border_color=Color("8c7554",.66) if state=="normal" else Color("ae9267",.83)
			button.add_theme_stylebox_override(state,HarborUI.round_edges(style,6))
	return button

func _add_button(parent: Control, hud, title: String, callback: Callable, primary: bool = false) -> Button:
	var button := HarborUI.button(hud,title,callback,primary)
	parent.add_child(button)
	HarborUI.animate_choice(button,"visual",1.06)
	return button

func _select_quality(hud, tier: int) -> void:
	var expedition: ExpeditionState=hud.game.expedition
	for id: String in _collected_cars(expedition):
		if _effective_rarity(expedition,id)==tier:
			_select_car(hud,id)
			return

func _select_car(hud, id: String) -> void:
	if not hud.game.expedition.has_collected_car(id):return
	selected_car=id
	hud.rebuild_current_panel()

func _start(hud) -> void:
	if is_instance_valid(active_run) or not hud.game.uses_shelter_menu():return
	var expedition: ExpeditionState=hud.game.expedition
	if not expedition.has_collected_car(selected_car):
		hud.notify("请先选择已经入藏的汽车模型。")
		return
	var vehicle:=Specs.profile(selected_car,int(expedition.racing_upgrades.get(selected_car,0)))
	var game: Node=hud.game
	var can_drive := _current_driver.bind(game,expedition,game.active_profile_slot,expedition.skins.account_seed,selected_car)
	var race:=Run.new()
	active_run=race
	race.name="RacingSession"
	race.theme=hud.canvas.theme
	race.setup(hud,vehicle,selected_track,_record.bind(game,expedition,selected_car,selected_track,can_drive),can_drive)
	var layer:=CanvasLayer.new()
	layer.name="RacingOverlay"
	layer.layer=80
	hud.add_child(layer)
	layer.add_child(race)

func _record(elapsed: float, score: int, game: Node, expedition: ExpeditionState, id: String, track_id: String, can_drive: Callable) -> int:
	if not can_drive.call():return -1
	var previous: Dictionary=expedition.racing_records.get(id,{})
	var next: Dictionary=previous.duplicate(true)
	if not next.has("best_times"):next.best_times={}
	if not next.has("best_scores"):next.best_scores={}
	var milliseconds:=roundi(elapsed*1000.0)
	next.best_times[track_id]=mini(int(next.best_times.get(track_id,milliseconds)),milliseconds)
	next.best_scores[track_id]=maxi(int(next.best_scores.get(track_id,0)),score)
	next.points=ExpeditionState.racing_power_for_record(next)
	if next==previous:return 0
	expedition.racing_records[id]=next
	if game.save_game(false):return int(next.points)-ExpeditionState.racing_power_for_record(previous)
	if previous.is_empty():expedition.racing_records.erase(id)
	else:expedition.racing_records[id]=previous
	return -1

static func _collected_cars(expedition: ExpeditionState) -> Array[String]:
	var owned: Array[String]=[]
	for record: Array in Specs.Cars.MODEL_ROWS:
		if expedition.has_collected_car(record[0]):owned.append(record[0])
	return owned

static func _effective_rarity(expedition: ExpeditionState, id: String) -> int:
	return int(Specs.profile(id,int(expedition.racing_upgrades.get(id,0))).rarity)

static func _current_driver(game: Node, expedition: ExpeditionState, slot: int, seed: int, id: String) -> bool:
	return game.expedition==expedition and game.uses_shelter_menu() and game.active_profile_slot==slot and expedition.skins.account_seed==seed and expedition.has_collected_car(id)

static func stats_rows(parent: VBoxContainer, hud, vehicle: Dictionary) -> void:
	for index in range(Specs.STAT_LABELS.size()):
		var row: HBoxContainer=hud._hbox(parent,6)
		var label: Label=hud._label(Specs.STAT_LABELS[index],13,HarborUI.PAPER)
		label.custom_minimum_size.x=32
		row.add_child(label)
		var meter:=ProgressBar.new()
		meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
		meter.show_percentage=false
		meter.value=int(vehicle.stats[index])
		meter.custom_minimum_size.y=6
		meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		meter.add_theme_stylebox_override("background",HarborUI.round_edges(HarborUI.panel_style(Color("253943"),Color("253943"),0),3))
		var tone := HarborUI.AMBER if index==4 else Color("9acdc1")
		meter.add_theme_stylebox_override("fill",HarborUI.round_edges(HarborUI.panel_style(tone,tone,0),3))
		row.add_child(meter)
		var number: Label=hud._label(str(vehicle.stats[index]),13,tone)
		number.custom_minimum_size.x=29
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(number)
