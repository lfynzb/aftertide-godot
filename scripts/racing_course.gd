extends RefCounted

const SIZE := Vector2(1240.0, 780.0)
const HALF_WIDTH := 54.0
const LABEL := "雾港折返环道"
const DEFAULT_ID := "fog_harbor"
const CHECKPOINTS := [0.0, 0.16, 0.32, 0.49, 0.66, 0.84]
const KNOTS := [
	Vector2(480,648), Vector2(755,650), Vector2(985,609), Vector2(1117,500),
	Vector2(1110,391), Vector2(1033,348), Vector2(1002,277), Vector2(1058,220),
	Vector2(1043,163), Vector2(925,110), Vector2(767,137), Vector2(701,234),
	Vector2(674,354), Vector2(578,411), Vector2(483,369), Vector2(428,242),
	Vector2(380,152), Vector2(280,111), Vector2(172,149), Vector2(102,255),
	Vector2(126,391), Vector2(190,536), Vector2(295,624),
]
const TRACKS := {
	"fog_harbor": {
		"name":LABEL, "size":SIZE, "half_width":HALF_WIDTH, "knots":KNOTS,
		"description":"港边长直道接折返弯，过弯前提早减速。",
	},
	"willow_park": {
		"name":"松庭公园环道", "size":Vector2(1480,960), "half_width":49.0,
		"description":"窄路肩、连续 S 弯和发卡回头，进弯节奏比直线速度更重要。",
		"knots":[
			Vector2(565,850), Vector2(890,849), Vector2(1136,841), Vector2(1275,778),
			Vector2(1331,648), Vector2(1275,551), Vector2(1150,511), Vector2(1102,425),
			Vector2(1215,327), Vector2(1259,228), Vector2(1162,142), Vector2(995,118),
			Vector2(889,153), Vector2(817,241), Vector2(810,349), Vector2(742,397),
			Vector2(612,381), Vector2(572,299), Vector2(623,215), Vector2(570,127),
			Vector2(422,108), Vector2(245,142), Vector2(138,236), Vector2(129,371),
			Vector2(213,471), Vector2(352,508), Vector2(418,584), Vector2(359,660),
			Vector2(236,680), Vector2(148,732), Vector2(170,822), Vector2(306,853),
		],
	},
	"ridge_circuit": {
		"name":"南麓竞速场", "size":Vector2(1600,960), "half_width":62.0,
		"description":"从山脚斜直道拉起速度，再接山麓一连串不同半径的弯道。",
		"knots":[
			Vector2(470,786), Vector2(755,691), Vector2(1084,579), Vector2(1365,471),
			Vector2(1469,390), Vector2(1485,282), Vector2(1410,204), Vector2(1280,210),
			Vector2(1153,285), Vector2(1000,342), Vector2(892,291), Vector2(878,191),
			Vector2(746,128), Vector2(615,164), Vector2(553,269), Vector2(468,318),
			Vector2(338,280), Vector2(207,310), Vector2(115,415), Vector2(138,546),
			Vector2(241,632), Vector2(303,752), Vector2(379,816),
		],
	},
	"tide_coast": {
		"name":"潮岸滨海公路", "size":Vector2(1680,880), "half_width":65.0,
		"description":"沿岸长直线与开阔快弯，能把速度带进长弧。",
		"knots":[
			Vector2(350,718), Vector2(700,718), Vector2(1080,716), Vector2(1391,693),
			Vector2(1510,630), Vector2(1550,520), Vector2(1538,403), Vector2(1470,320),
			Vector2(1328,280), Vector2(1185,287), Vector2(1016,230), Vector2(867,153),
			Vector2(727,137), Vector2(560,187), Vector2(419,176), Vector2(296,130),
			Vector2(172,154), Vector2(111,263), Vector2(117,403), Vector2(172,507),
			Vector2(205,607), Vector2(260,692),
		],
	},
	"saltworks_ring": {
		"name":"盐湖高速环道", "size":Vector2(1860,1060), "half_width":71.0,
		"description":"盐碱滩上的宽幅高速环道。长直道接三个长弧，适合比较极速和出弯加速。",
		"knots":[
			Vector2(390,858), Vector2(765,864), Vector2(1110,865), Vector2(1415,853),
			Vector2(1591,784), Vector2(1705,645), Vector2(1672,477), Vector2(1505,306),
			Vector2(1280,191), Vector2(1000,130), Vector2(726,146), Vector2(480,234),
			Vector2(281,381), Vector2(154,556), Vector2(154,710), Vector2(247,817),
		],
	},
	"ironworks_district": {
		"name":"铁厂街道赛", "size":Vector2(1640,1060), "half_width":51.0,
		"description":"旧铁厂的厂街保留着运煤通道。直角弯紧接短直道，早刹车比晚打方向更容易守住出弯。",
		"knots":[
			Vector2(341,910), Vector2(622,910), Vector2(833,910), Vector2(931,876),
			Vector2(976,797), Vector2(981,671), Vector2(1056,610), Vector2(1306,611),
			Vector2(1426,586), Vector2(1501,504), Vector2(1500,289), Vector2(1477,190),
			Vector2(1384,135), Vector2(1076,138), Vector2(827,138), Vector2(743,199),
			Vector2(728,343), Vector2(655,423), Vector2(481,426), Vector2(372,375),
			Vector2(349,251), Vector2(267,175), Vector2(177,204), Vector2(137,298),
			Vector2(133,539), Vector2(142,773), Vector2(199,869), Vector2(289,908),
		],
	},
	"cloudbank_pass": {
		"name":"云岭双发卡", "size":Vector2(1730,1140), "half_width":55.0,
		"description":"沿山谷斜切再掉头。两段发卡的进出弯方向相反，要分别调整刹车和转向时机。",
		"knots":[
			Vector2(320,974), Vector2(564,989), Vector2(824,974), Vector2(1084,894),
			Vector2(1302,808), Vector2(1504,734), Vector2(1575,628), Vector2(1548,532),
			Vector2(1437,482), Vector2(1303,514), Vector2(1170,610), Vector2(1004,698),
			Vector2(869,699), Vector2(814,633), Vector2(838,561), Vector2(960,490),
			Vector2(1127,415), Vector2(1278,332), Vector2(1407,231), Vector2(1412,146),
			Vector2(1297,109), Vector2(1166,151), Vector2(1052,236), Vector2(914,302),
			Vector2(745,369), Vector2(575,473), Vector2(440,526), Vector2(337,468),
			Vector2(347,372), Vector2(490,282), Vector2(601,201), Vector2(601,126),
			Vector2(493,108), Vector2(384,163), Vector2(270,251), Vector2(191,345),
			Vector2(175,482), Vector2(182,647), Vector2(218,831), Vector2(272,937),
		],
	},
	"dyke_beacon": {
		"name":"潮堤灯塔环道", "size":Vector2(1520,930), "half_width":65.0,
		"description":"沿潮堤长直道绕过灯塔，回程以两段开阔弯串起海堤。",
		"knots":[
			Vector2(355,787),Vector2(677,798),Vector2(1014,784),Vector2(1276,732),
			Vector2(1381,652),Vector2(1400,521),Vector2(1340,412),Vector2(1238,364),
			Vector2(1094,370),Vector2(962,322),Vector2(853,208),Vector2(713,147),
			Vector2(553,164),Vector2(436,243),Vector2(335,273),Vector2(238,245),
			Vector2(143,298),Vector2(118,440),Vector2(132,622),Vector2(210,739),
		],
	},
	"slate_quarry": {
		"name":"灰岩采石场环道", "size":Vector2(1660,1040), "half_width":58.0,
		"description":"矿区上坡接反向弯，内场长弧后是采石台的连续折返。",
		"knots":[
			Vector2(406,897),Vector2(740,897),Vector2(1070,861),Vector2(1380,812),
			Vector2(1516,727),Vector2(1530,605),Vector2(1450,518),Vector2(1347,503),
			Vector2(1223,561),Vector2(1077,572),Vector2(980,488),Vector2(980,369),
			Vector2(1096,283),Vector2(1305,251),Vector2(1322,154),Vector2(1166,114),
			Vector2(923,145),Vector2(718,221),Vector2(541,257),Vector2(397,206),
			Vector2(248,171),Vector2(139,255),Vector2(128,477),Vector2(169,652),
			Vector2(217,778),Vector2(292,861),
		],
	},
	"freight_night": {
		"name":"锈湾夜航街道赛", "size":Vector2(1680,1050), "half_width":57.0,
		"description":"集装箱街区把高速段隔成数段直线，晚一点回正就会错过下一段入弯。",
		"knots":[
			Vector2(322,915),Vector2(650,913),Vector2(852,904),Vector2(948,845),
			Vector2(977,722),Vector2(1072,668),Vector2(1350,670),Vector2(1493,606),
			Vector2(1555,474),Vector2(1553,242),Vector2(1480,145),Vector2(1250,132),
			Vector2(1041,139),Vector2(969,200),Vector2(956,339),Vector2(862,400),
			Vector2(680,399),Vector2(590,350),Vector2(571,225),Vector2(491,166),
			Vector2(312,161),Vector2(190,193),Vector2(134,311),Vector2(140,541),
			Vector2(149,774),Vector2(203,874),
		],
	},
}

var id: String
var name: String
var size: Vector2
var half_width: float
var centerline := PackedVector2Array()
var inner := PackedVector2Array()
var outer := PackedVector2Array()
var gates: Array[Dictionary] = []
var length := 0.0
var _curve := Curve2D.new()
var _rail_edges: Array[PackedVector2Array] = []
static var _surfaces: Dictionary = {}

func _init(track_id: String = DEFAULT_ID) -> void:
	id = track_id if TRACKS.has(track_id) else DEFAULT_ID
	var definition: Dictionary = TRACKS[id]
	name = definition.name
	size = definition.size
	half_width = float(definition.half_width)
	var knots: Array = definition.knots
	_curve.bake_interval = 11.0
	for index in range(knots.size() + 1):
		var key := index % knots.size()
		var previous: Vector2 = knots[posmod(key-1,knots.size())]
		var next: Vector2 = knots[(key+1)%knots.size()]
		var handle := (next-previous)*0.18
		_curve.add_point(knots[key],-handle,handle)
	length = _curve.get_baked_length()
	centerline = _curve.get_baked_points()
	var loop := centerline.slice(0,centerline.size()-1)
	for edge in Geometry2D.offset_polyline(loop,half_width,Geometry2D.JOIN_ROUND,Geometry2D.END_JOINED):
		edge.append(edge[0])
		_rail_edges.append(edge)
	for index in range(centerline.size()):
		var valid := centerline.size()-1
		var direction := (centerline[(index+1)%valid]-centerline[posmod(index-1,valid)]).normalized()
		inner.append(centerline[index]+direction.orthogonal()*half_width)
		outer.append(centerline[index]-direction.orthogonal()*half_width)
	for ratio: float in CHECKPOINTS:
		var point := _curve.sample_baked(length*ratio)
		var tangent := tangent_at(length*ratio)
		var across := tangent.orthogonal()*half_width
		gates.append({"point":point,"direction":tangent,"from":point-across,"to":point+across})

func at(distance: float) -> Vector2:
	return _curve.sample_baked(fposmod(distance,length))

func tangent_at(distance: float) -> Vector2:
	return (at(distance+5.0)-at(distance-5.0)).normalized()

func nearest(at_position: Vector2, near_segment: int = -1) -> Dictionary:
	var best := Vector2.ZERO
	var minimum := INF
	var segment := 0
	var segment_count := centerline.size()-1
	var first := 0 if near_segment<0 else near_segment-12
	var searches := segment_count if near_segment<0 else 25
	for offset in range(searches):
		var index := posmod(first+offset,segment_count)
		var point := Geometry2D.get_closest_point_to_segment(at_position,centerline[index],centerline[index+1])
		var distance := at_position.distance_squared_to(point)
		if distance < minimum:
			minimum = distance
			best = point
			segment = index
	if near_segment>=0 and minimum>pow(half_width+24.0,2):
		return nearest(at_position)
	return {"point":best,"segment":segment,"distance_squared":minimum}

func crossed_gate(index: int, previous: Vector2, current: Vector2) -> bool:
	var gate := gates[index]
	if (current-previous).dot(gate.direction)<=0.0:return false
	return Geometry2D.segment_intersects_segment(previous,current,gate.from,gate.to)!=null

func paint(canvas: CanvasItem, active_gate: int = -1, full: bool = true) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO,size),Color("101b22"))
	if not full:
		canvas.draw_polyline(centerline,Color("b0c5c8",0.8),3.0,true)
		canvas.draw_circle(centerline[0],8.0,Color("f6ca7b"))
		return
	var loaded := _surface()
	if loaded != null:
		canvas.draw_texture_rect(loaded,Rect2(Vector2.ZERO,size),false)
	else:
		canvas.draw_polyline(centerline,Color("929496"),2.0*half_width+6.0,true)
		canvas.draw_polyline(centerline,Color("3c4248"),2.0*half_width-1.0,true)
		for edge in _rail_edges:
			canvas.draw_polyline(edge,Color("d5d2c4"),2.0,true)
	if active_gate>0 and active_gate<gates.size():
		var gate := gates[active_gate]
		var tint := Color("f8d491",0.9)
		canvas.draw_dashed_line(gate.from,gate.to,tint,2.0,8.0)
		canvas.draw_circle(gate.from,3.6,tint)
		canvas.draw_circle(gate.to,3.6,tint)
	_paint_finish(canvas,active_gate==0)

func _surface() -> Texture2D:
	if not _surfaces.has(id):
		var path := "res://assets/ui/racing_surfaces/%s.png" % id
		if not ResourceLoader.exists(path,"Texture2D"):
			return null
		_surfaces[id] = load(path)
	return _surfaces[id]

func _paint_finish(canvas: CanvasItem, active: bool) -> void:
	var start := gates[0]
	var direction: Vector2 = start.direction
	var across := direction.orthogonal()
	var width: float = float(start.from.distance_to(start.to)) / 12.0
	for row in range(2):
		for column in range(12):
			var corner: Vector2 = start.from+across*(float(column)*width)+direction*(float(row)*5.0-5.0)
			canvas.draw_colored_polygon(PackedVector2Array([corner,corner+across*width,corner+across*width+direction*5.0,corner+direction*5.0]),Color("ede0af") if (row+column)%2==0 else Color("142028"))
	if active:
		canvas.draw_line(start.from-direction*7.0,start.to-direction*7.0,Color("edc57e"),2.0,true)
