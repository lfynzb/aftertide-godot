extends RefCounted
## Authored field-chart expansion for surface layout 4. Coordinates are in world units.
const VERSION := 4
const SurfaceRoads = preload("res://scripts/raid_surface_roads.gd")

static var DATA := {
	"dam": {
		"name": "东汊检修港", "size": Vector2(5520, 3400),
		"gates": PackedVector2Array([Vector2(3400, 920), Vector2(3680, 2340)]), "task": "校准三座浮标",
		"sites": [
			["plan_site_1", "旁通泵站", Vector2(4334, 544), Vector2(228, 187), "tools", "olive"],
			["plan_site_2", "水位抄表室", Vector2(4897, 986), Vector2(167, 163), "instrument", "blue"],
			["plan_site_3", "旧浮标仓", Vector2(4486, 1632), Vector2(243, 207), "tools", "brown"],
			["plan_site_4", "岸电交换所", Vector2(5034, 1938), Vector2(213, 177), "tech", "olive"],
			["plan_site_5", "干坞工棚", Vector2(4638, 2482), Vector2(319, 156), "tools", "brown"],
			["plan_site_6", "潮声观测塔", Vector2(5064, 2958), Vector2(152, 221), "instrument", "blue"],
		],
		"roads": [
			PackedVector2Array([Vector2(3400, 920), Vector2(4200, 920), Vector2(4200, 2340), Vector2(3680, 2340)]),
			PackedVector2Array([Vector2(4200, 1140), Vector2(4897, 1140)]),
			PackedVector2Array([Vector2(4200, 1870), Vector2(4770, 1870), Vector2(4780, 2120), Vector2(4830, 2270), Vector2(4870, 2510), Vector2(4870, 2690), Vector2(5190, 2790), Vector2(5270, 2940), Vector2(5240, 3070), Vector2(5160, 3160), Vector2(5064, 3160)]),
			PackedVector2Array([Vector2(4200, 920), Vector2(4334, 760)]),
		],
		"access": [
			PackedVector2Array([Vector2(4334, 760), Vector2(4334, 647.5)]),
			PackedVector2Array([Vector2(4897, 1140), Vector2(4897, 1077.5)]),
			PackedVector2Array([Vector2(4200, 1774), Vector2(4486, 1774), Vector2(4486, 1745.5)]),
			PackedVector2Array([Vector2(4780, 2120), Vector2(5034, 2120), Vector2(5034, 2036.5)]),
			PackedVector2Array([Vector2(4870, 2620), Vector2(4638, 2620), Vector2(4638, 2570)]),
			PackedVector2Array([Vector2(5064, 3160), Vector2(5064, 3078.5)]),
		],
	},
	"lab": {
		"name": "玻璃温室二期", "size": Vector2(6624, 3900),
		"gates": PackedVector2Array([Vector2(4310, 1540), Vector2(3480, 2450)]), "task": "接通温室循环",
		"sites": [
			["plan_site_1", "育苗廊", Vector2(5384, 741), Vector2(401, 183), "farm", "glass"],
			["plan_site_2", "菌圃标本库", Vector2(6113, 858), Vector2(274, 214), "medical", "glass"],
			["plan_site_3", "隔离转运站", Vector2(5347, 1716), Vector2(328, 187), "medical", "olive"],
			["plan_site_4", "雨水回收台", Vector2(6150, 1833), Vector2(274, 234), "tools", "blue"],
			["plan_site_5", "冷凝测试厅", Vector2(5457, 2730), Vector2(365, 214), "tech", "glass"],
			["plan_site_6", "维护换气井", Vector2(6150, 2925), Vector2(347, 207), "tools", "olive"],
		],
		"roads": [
			PackedVector2Array([Vector2(4310, 1540), Vector2(4750, 1540), Vector2(4970, 1460), Vector2(5700, 1460), Vector2(5710, 1680), Vector2(5710, 2520), Vector2(5750, 3140)]),
			PackedVector2Array([Vector2(3480, 2450), Vector2(3530, 2390), Vector2(3810, 2390), Vector2(4040, 2450), Vector2(4046, 2436), Vector2(4251, 2436), Vector2(4780, 2450), Vector2(5150, 2520), Vector2(5710, 2520)]),
			PackedVector2Array([Vector2(5700, 1460), Vector2(5700, 1070), Vector2(6060, 1070)]),
			PackedVector2Array([Vector2(5710, 2050), Vector2(6150, 2050)]),
		],
		"access": [
			PackedVector2Array([Vector2(5700, 1070), Vector2(5540, 960), Vector2(5384, 960), Vector2(5384, 842.5)]),
			PackedVector2Array([Vector2(6060, 1070), Vector2(6113, 1070), Vector2(6113, 975)]),
			PackedVector2Array([Vector2(5710, 2050), Vector2(5490, 1950), Vector2(5347, 1950), Vector2(5347, 1819.5)]),
			PackedVector2Array([Vector2(6150, 2050), Vector2(6150, 1960)]),
			PackedVector2Array([Vector2(5750, 3140), Vector2(5500, 3010), Vector2(5457, 2960), Vector2(5457, 2847)]),
			PackedVector2Array([Vector2(5750, 3140), Vector2(6150, 3140), Vector2(6150, 3038.5)]),
		],
	},
	"harbor": {
		"name": "外港修造坞", "size": Vector2(8004, 4600),
		"gates": PackedVector2Array([Vector2(4790, 1650), Vector2(5050, 3370)]), "task": "复核三份箱单",
		"sites": [
			["plan_site_1", "拖轮调度站", Vector2(7563, 874), Vector2(463, 175), "tech", "blue"],
			["plan_site_2", "外锚登记所", Vector2(6197, 1288), Vector2(287, 230), "house", "brown"],
			["plan_site_3", "船板预制场", Vector2(7299, 2070), Vector2(705, 198), "tools", "olive"],
			["plan_site_4", "吊轨维护库", Vector2(7519, 2852), Vector2(551, 207), "tools", "red"],
			["plan_site_5", "堆场照明塔", Vector2(6153, 3312), Vector2(198, 294), "tech", "blue"],
			["plan_site_6", "空箱清点台", Vector2(7321, 3726), Vector2(661, 198), "tools", "olive"],
		],
		"roads": [
			PackedVector2Array([Vector2(4790, 1650), Vector2(5370, 1650), Vector2(5830, 1560), Vector2(6480, 1560), Vector2(6520, 1800), Vector2(6520, 3060), Vector2(6510, 3560), Vector2(6510, 3940)]),
			PackedVector2Array([Vector2(5050, 3370), Vector2(5500, 3370), Vector2(5790, 3510), Vector2(6070, 3560), Vector2(6510, 3560)]),
			PackedVector2Array([Vector2(6480, 1560), Vector2(6490, 1240), Vector2(6680, 1050), Vector2(7563, 1050)]),
			PackedVector2Array([Vector2(6520, 2270), Vector2(7299, 2270)]),
			PackedVector2Array([Vector2(6520, 3060), Vector2(7519, 3060)]),
			PackedVector2Array([Vector2(6510, 3940), Vector2(7321, 3940)]),
		],
		"access": [
			PackedVector2Array([Vector2(7563, 1050), Vector2(7563, 971.5)]),
			PackedVector2Array([Vector2(6197, 1560), Vector2(6197, 1413)]),
			PackedVector2Array([Vector2(7299, 2270), Vector2(7299, 2179)]),
			PackedVector2Array([Vector2(7519, 3060), Vector2(7519, 2965.5)]),
			PackedVector2Array([Vector2(6153, 3560), Vector2(6153, 3469)]),
			PackedVector2Array([Vector2(7321, 3940), Vector2(7321, 3835)]),
		],
	},
	"hell": {
		"name": "灰烬淬火谷", "size": Vector2(8280, 4800),
		"gates": PackedVector2Array([Vector2(4920, 2080), Vector2(5130, 3410)]), "task": "恢复冷却回路",
		"sites": [
			["plan_site_1", "玄砂料仓", Vector2(6388, 2064), Vector2(296, 302), "tools", "red"],
			["plan_site_2", "退火检验亭", Vector2(6798, 1056), Vector2(342, 240), "tech", "olive"],
			["plan_site_3", "炉渣转运台", Vector2(7505, 1152), Vector2(433, 278), "fuel", "red"],
			["plan_site_4", "风冷换热塔", Vector2(7915, 2304), Vector2(262, 418), "tools", "blue"],
			["plan_site_5", "坩埚备件库", Vector2(7436, 3504), Vector2(433, 259), "tools", "brown"],
			["plan_site_6", "落灰测量台", Vector2(6593, 3648), Vector2(319, 226), "tech", "olive"],
		],
		"roads": [
			PackedVector2Array([Vector2(4920, 2080), Vector2(5640, 2080), Vector2(5870, 2290), Vector2(6270, 2310), Vector2(6440, 2310), Vector2(6450, 2760), Vector2(6350, 3200), Vector2(6240, 3410), Vector2(5130, 3410)]),
			PackedVector2Array([Vector2(6440, 2310), Vector2(6550, 2310), Vector2(6620, 2220), Vector2(6670, 2100), Vector2(6970, 1970), Vector2(7280, 1970), Vector2(7450, 2140), Vector2(7540, 2340), Vector2(7570, 2480), Vector2(7570, 2620), Vector2(7915, 2620)]),
			PackedVector2Array([Vector2(7570, 2620), Vector2(7580, 3130), Vector2(7750, 3380), Vector2(7750, 3730), Vector2(7436, 3730)]),
			PackedVector2Array([Vector2(6670, 2100), Vector2(6680, 1850), Vector2(6630, 1550), Vector2(6770, 1300), Vector2(6990, 1300), Vector2(7110, 1450), Vector2(7650, 1450)]),
			PackedVector2Array([Vector2(6240, 3410), Vector2(6240, 3670), Vector2(6390, 3860), Vector2(6593, 3860)]),
		],
		"access": [
			PackedVector2Array([Vector2(6388, 2310), Vector2(6388, 2225)]),
			PackedVector2Array([Vector2(6798, 1300), Vector2(6798, 1186)]),
			PackedVector2Array([Vector2(7650, 1450), Vector2(7600, 1360), Vector2(7505, 1328), Vector2(7505, 1301)]),
			PackedVector2Array([Vector2(7915, 2620), Vector2(7915, 2523)]),
			PackedVector2Array([Vector2(7436, 3730), Vector2(7436, 3643.5)]),
			PackedVector2Array([Vector2(6593, 3860), Vector2(6593, 3771)]),
		],
	},
	"heaven": {
		"name": "云海廊桥群", "size": Vector2(8832, 5200),
		"gates": PackedVector2Array([Vector2(5500, 1830), Vector2(5310, 4040)]), "task": "拼合失落星图",
		"sites": [
			["plan_site_1", "星阶抄录所", Vector2(7251, 2496), Vector2(316, 442), "tech", "glass"],
			["plan_site_2", "云海测绘台", Vector2(7884, 1196), Vector2(389, 208), "tech", "olive"],
			["plan_site_3", "旧星镜库", Vector2(8516, 624), Vector2(219, 239), "tech", "blue"],
			["plan_site_4", "棱镜维修廊", Vector2(6886, 4056), Vector2(340, 208), "tools", "glass"],
			["plan_site_5", "日照钟塔", Vector2(8419, 2912), Vector2(268, 343), "tech", "olive"],
			["plan_site_6", "星历校准庭", Vector2(8005, 4316), Vector2(413, 286), "tech", "glass"],
		],
		"roads": [
			PackedVector2Array([Vector2(5500, 1830), Vector2(6150, 1830), Vector2(6420, 1770), Vector2(6700, 1790), Vector2(6780, 2040), Vector2(6800, 2430), Vector2(6870, 2670), Vector2(7000, 2850), Vector2(7251, 2850), Vector2(7590, 3000), Vector2(7940, 3200), Vector2(8419, 3200)]),
			PackedVector2Array([Vector2(6700, 1790), Vector2(6930, 1540), Vector2(7180, 1410), Vector2(7440, 1350), Vector2(7690, 1380), Vector2(7884, 1380)]),
			PackedVector2Array([Vector2(7884, 1380), Vector2(8120, 1380), Vector2(8250, 1120), Vector2(8320, 900), Vector2(8516, 850)]),
			PackedVector2Array([Vector2(5310, 4040), Vector2(5820, 4040), Vector2(6130, 4210), Vector2(6300, 4370), Vector2(6570, 4520), Vector2(6800, 4570), Vector2(7100, 4620), Vector2(7650, 4580), Vector2(8005, 4580)]),
			PackedVector2Array([Vector2(7000, 2850), Vector2(6790, 3030), Vector2(6590, 3240), Vector2(6590, 4270), Vector2(6500, 4450), Vector2(6570, 4520)]),
		],
		"access": [
			PackedVector2Array([Vector2(7251, 2850), Vector2(7251, 2727)]),
			PackedVector2Array([Vector2(7884, 1380), Vector2(7884, 1310)]),
			PackedVector2Array([Vector2(8516, 850), Vector2(8516, 753.5)]),
			PackedVector2Array([Vector2(6800, 4570), Vector2(6886, 4420), Vector2(6886, 4170)]),
			PackedVector2Array([Vector2(8419, 3200), Vector2(8419, 3093.5)]),
			PackedVector2Array([Vector2(8005, 4580), Vector2(8005, 4469)]),
		],
	},
}

static var _terrain_cache := {}

## The deploy chart, collision world and field renderer consume the same routes.
static func surface_roads(zone: String) -> Array:
	var annex: Dictionary = DATA[zone]
	return SurfaceRoads.MAIN[zone] + annex.roads + SurfaceRoads.ACCESS[zone] + annex.access

static func is_access_road(zone: String, route: PackedVector2Array) -> bool:
	return SurfaceRoads.ACCESS[zone].has(route) or DATA[zone].access.has(route)

# Surveyed bridge abutments; width is measured perpendicular to the approach.
# Only these spans carry a road over water. A road skirting a bank creates no deck.
static var CROSSINGS := {
	"dam": [[Vector2(4500,1140),Vector2(4820,1140),100], [Vector2(4360,1870),Vector2(4680,1870),100]],
	"lab": [[Vector2(5705,1590),Vector2(5710,1735),100]],
	"harbor": [],
	"hell": [[Vector2(6955,1970),Vector2(7230,1970),94], [Vector2(6612,1582),Vector2(6700,1425),94], [Vector2(7055,1450),Vector2(7540,1450),94]],
	"heaven": [[Vector2(6590,3280),Vector2(6590,4235),108], [Vector2(6886,4390),Vector2(6886,4210),56]],
}

static func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

## The same cutouts are used by the renderer and by walking/navigation. Rivers and
## open sky do not obstruct shots. Door aprons remain dry even at a water's edge.
static func terrain(zone: String, old_size: Vector2) -> Dictionary:
	if _terrain_cache.has(zone):
		return _terrain_cache[zone]
	var annex: Dictionary = DATA[zone]
	var left := Vector2(old_size.x, 0)
	var extent: Vector2 = annex.size - left
	var boundary := _corners(Rect2(left, extent))
	var shapes: Array[PackedVector2Array] = []
	var channels: Array = []
	match zone:
		"dam":
			var river := PackedVector2Array()
			for i in range(-2, 44):
				var t := i / 40.0
				river.append(Vector2(.49 + .19*cos(t*5.6-.2) + .035*sin(t*14.1), t))
			channels = [[river, 84.0], [PackedVector2Array([Vector2(.68,.08),Vector2(.79,.13),Vector2(.845,.22),Vector2(.84,.30),Vector2(.77,.37),Vector2(.53,.46),Vector2(.38,.52)]), 42.0]]
		"lab":
			channels = [[PackedVector2Array([Vector2(.02,.455),Vector2(.19,.455),Vector2(.27,.425),Vector2(.70,.425),Vector2(.82,.467),Vector2(1.02,.467)]), 23.0]]
		"harbor":
			var quay := PackedVector2Array([Vector2(.43,0),Vector2(.43,.15),Vector2(.94,.15),Vector2(.94,.267),Vector2(.45,.267),Vector2(.45,.40),Vector2(.90,.40),Vector2(.90,.52),Vector2(.45,.52),Vector2(.45,.58),Vector2(.95,.58),Vector2(.95,.69),Vector2(.45,.69),Vector2(.45,.77),Vector2(.90,.77),Vector2(.90,.88),Vector2(.50,.88),Vector2(.50,1),Vector2(1,1),Vector2(1,0)])
			shapes.append(_project(quay, left, extent))
		"hell":
			channels = [[PackedVector2Array([Vector2(.75,-.05),Vector2(.71,.11),Vector2(.54,.165),Vector2(.64,.28),Vector2(.45,.34),Vector2(.49,.46),Vector2(.30,.53),Vector2(.41,.66),Vector2(.31,.72),Vector2(.56,.81),Vector2(.49,.94),Vector2(.63,1.03)]), 76.0],
				[PackedVector2Array([Vector2(.45,.34),Vector2(.26,.31),Vector2(.16,.235),Vector2(-.02,.22)]), 32.0]]
		"heaven":
			for r: Rect2 in [Rect2(.18,.14,.32,.11), Rect2(.67,.445,.35,.14), Rect2(.38,.75,.37,.115)]:
				var gap := PackedVector2Array()
				for i in 72:
					var a := TAU*i/72.0
					var wobble := 1.0 + .08*sin(3*a+.7) + .045*cos(7*a)
					var x := r.size.x*cos(a)*wobble
					gap.append(r.position + Vector2(x, r.size.y*sin(a)*wobble + .11*x))
				shapes.append(_project(gap, left, extent))
	var axes: Array[PackedVector2Array] = []
	for i in range(shapes.size()):
		axes.append(PackedVector2Array())
	for channel: Array in channels:
		var axis := _project(channel[0], left, extent)
		for stroke in Geometry2D.offset_polyline(axis,channel[1],Geometry2D.JOIN_ROUND,Geometry2D.END_ROUND):
			shapes.append(stroke)
			axes.append(axis)
	var result := {"left":left.x, "water":[], "flows":[], "decks":[], "aprons":[], "wet_cells":{}, "dry_cells":{}}
	for i in range(shapes.size()):
		for part in Geometry2D.intersect_polygons(shapes[i], boundary):
			var before: int = result.water.size()
			_add_shape(result.water, result.wet_cells, part)
			if result.water.size() > before:
				result.flows.append(axes[i])
	for site: Array in annex.sites:
		var yard := Rect2(site[2] - site[3]*.5, site[3]).grow(48.0)
		yard.size.y += 24.0 # Loading apron out to the doorway walk.
		_crossings(result, _corners(yard), result.aprons)
	for bridge: Array in CROSSINGS[zone]:
		var a: Vector2 = bridge[0]
		var b: Vector2 = bridge[1]
		var side := a.direction_to(b).orthogonal() * float(bridge[2]) * .5
		_add_shape(result.decks,result.dry_cells,PackedVector2Array([a+side,b+side,b-side,a-side]))
	_terrain_cache[zone] = result
	return result

static func _project(points: PackedVector2Array, origin: Vector2, extent: Vector2) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point: Vector2 in points:
		projected.append(origin + point*extent)
	return projected

static func _crossings(result: Dictionary, footprint: PackedVector2Array, destination: Array) -> void:
	for water: PackedVector2Array in result.water:
		for part in Geometry2D.intersect_polygons(water, footprint):
			_add_shape(destination, result.dry_cells, part)

static func _add_shape(target: Array, cells: Dictionary, shape: PackedVector2Array) -> void:
	if shape.size() < 3 or Geometry2D.triangulate_polygon(shape).is_empty():
		return
	target.append(shape)
	var bounds := Rect2(shape[0],Vector2.ZERO)
	for p: Vector2 in shape:
		bounds = bounds.expand(p)
	for y in range(floori(bounds.position.y/256), floori(bounds.end.y/256)+1):
		for x in range(floori(bounds.position.x/256), floori(bounds.end.x/256)+1):
			var entries: Array = cells.get_or_add(Vector2i(x,y),[])
			entries.append(shape)

static func over_gap(chart: Dictionary, point: Vector2) -> bool:
	if point.x < chart.left:
		return false
	var cell := Vector2i((point/256.0).floor())
	for water: PackedVector2Array in chart.wet_cells.get(cell,[]):
		if Geometry2D.is_point_in_polygon(point,water):
			for dry: PackedVector2Array in chart.dry_cells.get(cell,[]):
				if Geometry2D.is_point_in_polygon(point,dry):
					return false
			return true
	return false

static func install(world: Node, old_size: Vector2) -> void:
	var annex: Dictionary = DATA[world.zone_id]
	world.world_size = annex.size
	world.road_points = surface_roads(world.zone_id)
	world.annex_terrain = terrain(world.zone_id, old_size)
	var index := 0
	for site: Array in annex.sites:
		world._site(site[0], site[1], site[2], site[3], site[4], site[5])
		var room: Rect2 = world.buildings.back().rect
		# Physical cover sits beside the loading wall, leaving the door and roads clear.
		var pallet := Rect2(room.position-Vector2(78,-26), Vector2(64,36))
		if not over_gap(world.annex_terrain,pallet.get_center()) and not world._near_road(pallet.get_center(),76.0):
			world.raid_cover.append(pallet)
		index += 1
		if index in [1,3,6]:
			var step: int = [1,3,6].find(index)
			world._add_object("plan_check_%d"%step, "annex_check", site[2], "%s · %s"%[annex.task,site[1]])
			world.objects.back().step = step
	# Return the three readings at the dispatch post in the original district.
	# Keep its post away from the road centre and the three extraction radii.
	world._add_object("plan_check_3", "annex_check", annex.gates[0]+Vector2(0,-65), "%s · 回传巡检记录"%annex.name)
	world.objects.back().step = 3

static func next_step(world: Node) -> int:
	for step in 4:
		var prop: Dictionary = world.get_object("%s_plan_check_%d"%[world.zone_id,step])
		if prop.is_empty() or not prop.looted:
			return step
	return 4

static func next_object(world: Node) -> Dictionary:
	if world.annex_terrain.is_empty():
		return {}
	return world.get_object("%s_plan_check_%d"%[world.zone_id,next_step(world)])

static func inspect(world: Node, prop: Dictionary) -> String:
	var next := next_object(world)
	var title: String = DATA[world.zone_id].task
	if next.is_empty():
		return "「%s」现场记录已回传。"%title
	if prop.id != next.id:
		return "下一处：%s"%next.name
	world.mark_looted(prop.id)
	world.map_revision += 1
	var following := next_object(world)
	if following.is_empty():
		return "「%s」完成。三份现场记录已回传主区。"%title
	return "%s已记录。下一处：%s"%[title,following.name]
