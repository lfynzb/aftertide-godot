class_name IslandWorld
extends Node2D
## Deterministic world geometry with cached3.0 materials and procedural details.
const TrainingYard = preload("res://scripts/training_yard.gd")
const Art30=preload("res://scripts/world_art30.gd")
const DamArt = preload("res://scripts/lighthouse_dam_art.gd")
const RaidArt = preload("res://scripts/lighthouse_raid_art.gd")
const AtlasArt = preload("res://scripts/raid_atlas_art.gd")
const SurfaceMotion = preload("res://scripts/raid_surface_motion.gd")
const EastAnnex = preload("res://scripts/raid_east_annex.gd")
const AtlasLayout = preload("res://scripts/raid_atlas_layout.gd")
const RaidContainerArt = preload("res://scripts/raid_container_art.gd")
const Facades = preload("res://scripts/world_facades.gd")

const ForgeRooms = preload("res://scripts/forge_rooms.gd")
const ForgeFixtures = preload("res://scripts/forge_ui_art.gd")
var forge_room: String = ""

const Jobs=preload("res://scripts/raid_contracts.gd")
var contract_job: Dictionary = {}

const LAND_MARGIN := 128.0

var world_size := Vector2(6144, 5120)
var zone_id := "island"
var zone_name := "雾岸岛"
var map_revision: int = 0
var spawn_position := Vector2(1340, 3640)
var camp_position := Vector2(1340, 3640)
var land_center := Vector2(2960, 2500)
var land_radii := Vector2(2460, 2080)
var dock_rect := Rect2(5200, 2050, 390, 86)
var decorations: Array = []
var _object_lookup: Dictionary = {}
var _resource_cells: Dictionary = {}
var _resource_query_cells: Dictionary = {}
var _building_cells: Dictionary = {}
var _cover_cells: Dictionary = {}
var _terrain_cache: Dictionary = {}
var raid_hazards: Array = []
var raid_water: Array = []
var raid_bridges: Array = []
var raid_cover: Array = []
var raid_deck_bounds := Rect2()
var raid_deck_outline := PackedVector2Array()
var raid_tier := "normal"
var raid_depth := 0
var annex_terrain: Dictionary = {}
var raid_layout_version: int = EastAnnex.VERSION
var _extraction_points:Array=[]
const RAID_ZONES = ["dam","lab","harbor","hell","heaven"]
const RAID_SIGNATURE_CONTAINERS := [
	"dam_control_safe", "dam_substation_safe", "dam_east_archive",
	"lab_main_safe", "lab_sample_safe", "lab_cryo_safe",
	"harbor_customs_safe", "harbor_bonded_safe", "harbor_captain_safe",
	"hell_foundry_safe", "hell_reactor_safe", "hell_command_safe",
	"heaven_spire_safe", "heaven_council_safe", "heaven_sanctum_safe"
]
var dungeon_rooms:Array=[]
var dungeon_corridors:Array=[]
var dungeon_spawn_points:Array=[]
var dungeon_boss_points:Array=[]
const PIXEL := 4
const GRASS := Color("465e42")
const SEA := Color("183d46")
var objects: Array = []
var locations: Array = []
var structures: Array = []
var buildings: Array = []
var trees: Array = []
var stones: Array = []
var shrubs: Array = []
var road_points: Array = []
var island_polygon := PackedVector2Array()
var player_position := Vector2(670, 1820)
var terrain_texture: ImageTexture
var _rng := RandomNumberGenerator.new()
var _terrain: WorldLayer
var _canopy: WorldLayer
var combat_visual_focus:Array=[]
var _spawns: Array = []
var _last_redraw_position := Vector2.ZERO
var _last_structure_count := 0
var _time := 0.0
var _font: Font
var visual_draw_usec: int = 0
var canopy_draw_usec: int = 0
var _last_camera_bounds := Rect2()
var _raid_dressing: Node2D
var _raid_rooms: Node2D
var _raid_roofs: Node2D
var _raid_roof_layers: Array[RaidBuildingLayer] = []
var _raid_canopy_had_focus := false

class RaidSceneryBatch extends Node2D:
	var host: Node2D
	var batch: Dictionary

	func _draw() -> void:
		AtlasArt.paint_batch(self,host,batch)

class RaidBuildingLayer extends Node2D:
	var host: Node2D
	var building: Dictionary
	var building_index := 0
	var is_roof := false
	var depth := Vector2.ZERO
	var visual_bounds := Rect2()
	var fade_target := 1.0
	var combat_occluded := false

	func set_projection(zone: String) -> void:
		depth = Facades.roof_offset(zone, building)
		visual_bounds = Facades.visual_bounds(building, depth)

	func _draw() -> void:
		if is_roof:
			_draw_projected_roof()
			return
		Facades.paint_shadow(self, building, Facades.roof_offset(host.zone_id, building))
		if host.zone_id == "dam":
			DamArt.room(self, host, building)
		else:
			RaidArt.room(self, host, building)
		if host.raid_layout_version >= 2:
			AtlasArt.through_threshold(self, building)

	func _draw_projected_roof() -> void:
		var zone: String = host.zone_id
		var atlas: bool = zone in RAID_ZONES and host.raid_layout_version >= 2
		if atlas and Facades.paint_chapel(self, zone, building):
			return
		Facades.paint_walls(self, zone, building, depth)
		draw_set_transform(depth)
		if atlas:
			AtlasArt.roof(self, host, building, building_index)
		elif zone == "dam":
			DamArt.roof(self, host, building)
		elif zone in RAID_ZONES:
			RaidArt.roof(self, host, building, building_index)
		else:
			host._draw_roof(self, building, 1.0)
		draw_set_transform(Vector2.ZERO)
		Facades.paint_entrance(self, zone, building, depth)

class WorldLayer extends Node2D:
	var host: Node2D
	var layer_type := 0
	func _draw() -> void:
		if not is_instance_valid(host):
			return
		if layer_type == 0:
			host.draw_terrain(self)
		elif layer_type == 2:
			host._draw_raid_fittings(self)
		else:
			host.draw_canopy(self)

func generate(seed_value: int = 42) -> void:
	generate_zone("island", seed_value)

func generate_zone(id: String, seed_value: int = 42, room: String = "") -> void:
	forge_room = room if ForgeRooms.ROOMS.has(room) and room.get_slice("_",0)==id else ""
	map_revision += 1
	annex_terrain = {}
	contract_job={}
	zone_id = id if id in ["island", "city", "hometown", "base", "training", "dungeon", "dam", "lab", "harbor", "hell", "heaven"] else "island"
	_rng.seed = seed_value + {"island": 0, "city": 1000, "hometown": 2000, "base": 3000, "training": 3500, "dam": 4000, "lab": 5000, "harbor": 6000, "hell":7000,"heaven":8000,"dungeon":9000}[zone_id]
	for list in [objects, locations, buildings, trees, stones, shrubs, _spawns, road_points, structures, decorations, raid_hazards, raid_water, raid_bridges, raid_cover,dungeon_rooms,dungeon_corridors,dungeon_spawn_points,dungeon_boss_points]:
		list.clear()
	_object_lookup.clear()
	combat_visual_focus.clear()
	_extraction_points.clear()
	_resource_cells.clear()
	_resource_query_cells.clear()
	_building_cells.clear()
	_cover_cells.clear()
	island_polygon.clear()
	raid_deck_bounds = Rect2()
	raid_deck_outline.clear()
	_font = load("res://assets/NotoSansCJKsc-Regular.otf")
	if not forge_room.is_empty():
		ForgeRooms.layout(self,forge_room)
	elif zone_id in RAID_ZONES and raid_layout_version >= 2:
		_generate_atlas_raid()
	else:
		match zone_id:
			"island": _generate_island()
			"city": _generate_city()
			"hometown": _generate_hometown()
			"base": _generate_base()
			"training": _generate_training()
			"dam": _generate_dam()
			"lab": _generate_lab()
			"harbor": _generate_harbor()
			"hell": _generate_hell()
			"heaven": _generate_heaven()
			"dungeon": _generate_dungeon()
		if zone_id in RAID_ZONES:
			_resolve_raid_overlaps()
			_expand_raid_pois()
	if zone_id in RAID_ZONES and forge_room.is_empty():
		_prepare_raid_containers()
	player_position = spawn_position
	if zone_id == "island":
		for i in range(100):
			var angle := TAU * i / 100.0
			island_polygon.append(land_center + Vector2(cos(angle) * land_radii.x, sin(angle) * land_radii.y) * _coast(angle))
	else:
		island_polygon = PackedVector2Array([Vector2(128, 128), Vector2(world_size.x - 128, 128), world_size - Vector2(128, 128), Vector2(128, world_size.y - 128)])
	_index_buildings()
	if forge_room.is_empty():
		_scatter_resources()
		_make_spawns()
	else:
		island_polygon=ForgeRooms.floor_outline(forge_room)
	if zone_id in RAID_ZONES and forge_room.is_empty():
		_make_extraction_points()
		_layout_raid_containers()
	_make_terrain()
	if not is_instance_valid(_terrain):
		_terrain = WorldLayer.new()
		_terrain.host = self
		_terrain.layer_type = 0
		_terrain.z_index = -100
		add_child(_terrain)
	_terrain.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR if not forge_room.is_empty() or (zone_id in RAID_ZONES and raid_layout_version >= 2) else CanvasItem.TEXTURE_REPEAT_PARENT_NODE
	if not is_instance_valid(_canopy):
		_canopy = WorldLayer.new()
		_canopy.host = self
		_canopy.layer_type = 1
		_canopy.z_index = 12
		add_child(_canopy)
	_rebuild_raid_building_layers()
	_last_camera_bounds = Rect2()
	_last_redraw_position = Vector2(-9999, -9999)
	_terrain.queue_redraw()
	_canopy.queue_redraw()
	queue_redraw()

func _rebuild_raid_building_layers() -> void:
	# Static structures retain drawing commands across movement and camera changes.
	for group in [_raid_dressing, _raid_rooms, _raid_roofs]:
		if is_instance_valid(group):
			group.get_parent().remove_child(group)
			group.queue_free()
	_raid_dressing = null
	_raid_rooms = null
	_raid_roofs = null
	_raid_roof_layers.clear()
	_raid_canopy_had_focus = false
	if buildings.is_empty() or zone_id == "base":
		return
	var raid := zone_id in RAID_ZONES
	if raid and (forge_room.is_empty() or raid_layout_version >= 2):
		_raid_dressing = Node2D.new()
		_raid_dressing.name = "SurveyScenery"
		_terrain.add_child(_raid_dressing)
		if forge_room.is_empty():
			var moving_surface := Node2D.new()
			moving_surface.name = "MovingSurface"
			_raid_dressing.add_child(moving_surface)
			SurfaceMotion.build(moving_surface,self)
			var shore := WorldLayer.new()
			shore.host = self
			shore.layer_type = 2
			shore.name = "BanksAndDecks"
			shore.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
			_raid_dressing.add_child(shore)
		var batches := AtlasArt.batches(self) if raid_layout_version >= 2 else {}
		for cell: Vector3i in batches:
			var cluster := RaidSceneryBatch.new()
			cluster.host = self
			cluster.batch = batches[cell]
			cluster.z_index = cell.z
			cluster.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
			_raid_dressing.add_child(cluster)
	if raid:
		_raid_rooms = Node2D.new()
		_raid_rooms.name = "RaidInteriors"
		_raid_rooms.z_index = -1
		add_child(_raid_rooms)
	_raid_roofs = Node2D.new()
	_raid_roofs.name = "RaidRoofs"
	_canopy.add_child(_raid_roofs)
	for index in range(buildings.size()):
		var building: Dictionary = buildings[index]
		if raid:
			var interior := RaidBuildingLayer.new()
			interior.host = self
			interior.building = building
			_raid_rooms.add_child(interior)
		if not building.get("open_roof", false):
			var roof := RaidBuildingLayer.new()
			roof.host = self
			roof.building = building
			roof.building_index = index
			roof.is_roof = true
			roof.set_projection(zone_id)
			_raid_roofs.add_child(roof)
			_raid_roof_layers.append(roof)
	_raid_roof_layers.sort_custom(func(a: RaidBuildingLayer, b: RaidBuildingLayer) -> bool:
		return a.visual_bounds.end.y < b.visual_bounds.end.y
	)
	for layer in _raid_roof_layers:
		_raid_roofs.move_child(layer, -1)
	_update_raid_roofs(true)

func _update_raid_roofs(immediate := false) -> void:
	var player_sprite := Facades.actor_bounds(player_position)
	for layer in _raid_roof_layers:
		var bounds: Rect2 = layer.building.rect
		var alpha := 1.0
		if bounds.grow(12.0).has_point(player_position):
			alpha = 0.0
		elif layer.visual_bounds.intersects(player_sprite):
			alpha = 0.16
		elif layer.combat_occluded:
			alpha = 0.32
		layer.fade_target = alpha
		if immediate:
			layer.modulate.a = alpha

func _refresh_combat_occlusion() -> void:
	var actors: Array[Rect2] = []
	for focus: Vector2 in combat_visual_focus:
		actors.append(Facades.actor_bounds(focus))
	for layer in _raid_roof_layers:
		layer.combat_occluded = false
		for actor in actors:
			if layer.visual_bounds.intersects(actor):
				layer.combat_occluded = true
				break
	_update_raid_roofs()

func _advance_raid_roof_fade(delta: float) -> void:
	# Only modulate existing CanvasItems. Geometry stays cached while the
	# foreground changes, and walking/projectile queries use the original walls.
	for layer in _raid_roof_layers:
		var alpha := layer.modulate.a
		if alpha != layer.fade_target:
			var rate := 8.5 if alpha > layer.fade_target else 3.8
			layer.modulate.a = move_toward(alpha, layer.fade_target, delta * rate)

func _prepare_raid_containers() -> void:
	# Keep the shared building geometry, but assign extraction supplies by furniture use.
	for object in objects:
		if object.type!="crate":continue
		if str(object.id).begins_with(zone_id+"_plan_site_"):
			object.items = GameCatalog.without_retired_food(object.items)
		var look:String=object.get("appearance","")
		var role:String=object.get("loot_kind","")
		if RAID_SIGNATURE_CONTAINERS.has(object.id):
			object.loot_kind="signature"
			object.loot_table="signature"
			object.loot="signature"
			object.appearance="signature"
		elif role=="police" and str(object.id).ends_with("_armory"):
			object.loot_kind="ammo"
		elif role=="police" and str(object.id).ends_with("_gear"):
			object.loot_kind="gear"
		elif look=="wardrobe":
			object.loot_kind="gear"
		elif look=="fridge" or (role=="relief" and str(object.id).ends_with("_produce")):
			object.loot_kind="medical";object.appearance="medical"
		elif role=="relief":
			object.loot_kind="office";object.appearance="cabinet"
		object.name=RaidContainerArt.display_name(object,zone_id)

func _layout_raid_containers() -> void:
	var reserved: Array[Rect2] = []
	for building: Dictionary in buildings:
		var room: Rect2 = building.rect
		reserved.append(Rect2(Vector2(room.get_center().x-40,room.end.y-22),Vector2(80,58)))
		if building.get("through_door", false):
			reserved.append(Rect2(Vector2(room.get_center().x-32,room.position.y-24),Vector2(64,room.size.y+48)))
		reserved.append_array(_raid_feature_footprints(building))
	for object: Dictionary in objects:
		match object.type:
			"annex_check": reserved.append(Rect2(object.pos-Vector2(19,20),Vector2(38,40)))
			"raid_relay": reserved.append(Rect2(object.pos-Vector2(34,74),Vector2(76,112)))
			"raid_extract": reserved.append(Rect2(object.pos-Vector2(70,60),Vector2(140,120)))
	for point: Dictionary in _extraction_points:
		reserved.append(Rect2(point.pos-Vector2(70,60),Vector2(140,120)))
	for object: Dictionary in objects:
		if object.type!="crate":continue
		var room := Rect2()
		var preferred: Vector2 = object.pos
		for building: Dictionary in buildings:
			if not building.rect.has_point(object.pos):continue
			room = building.rect
			if building.id=="harbor_ship":
				var ship_slots := {
					"harbor_ship_electronics":Vector2(-44,-38),
					"harbor_ship_optics":Vector2(44,-38),
					"harbor_ship_storage":Vector2(-44,26),
					"harbor_captain_safe":Vector2(42,26),
				}
				preferred = room.get_center()+ship_slots.get(object.id,object.pos-room.get_center())
			break
		var half_size := Vector2(33,32) if object.loot_kind=="signature" else Vector2(29,28)
		var point := _raid_container_position(preferred,half_size,room,reserved)
		if point==Vector2.INF:
			push_error("No accessible raid container placement for "+str(object.id))
			point = object.pos
		object.pos = point
		reserved.append(Rect2(point-half_size,half_size*2).grow(4))

func _raid_feature_footprints(building: Dictionary) -> Array[Rect2]:
	var room: Rect2 = building.rect
	var center := room.get_center()
	var reserved: Array[Rect2] = []
	match building.get("feature",""):
		"military": reserved.append(Rect2(center-Vector2(98,116),Vector2(196,175)))
		"launch": reserved.append(Rect2(center-Vector2(87,133),Vector2(174,200)))
		"research": reserved.append(Rect2(center-Vector2(132,104),Vector2(264,150)))
		"church":
			reserved.append(Rect2(center-Vector2(90,127),Vector2(180,205)))
			for side in [-1,1]:
				for row in range(3):
					reserved.append(Rect2(center+Vector2(side*145-24,-70+row*58),Vector2(48,20)))
		"graveyard":
			for x in [-105,0,105]:
				for y in [-75,52]:
					reserved.append(Rect2(center+Vector2(x-40,y-52),Vector2(80,99)))
	return reserved

func _raid_container_position(preferred: Vector2,half_size: Vector2,room: Rect2,reserved: Array[Rect2]) -> Vector2:
	if _raid_container_fits(preferred,half_size,room,reserved):
		return preferred
	if room.has_area():
		var bounds := room.grow(-14)
		var best := Vector2.INF
		var nearest := INF
		var far := (bounds.end-half_size).floor()
		var columns := range(ceili(bounds.position.x+half_size.x),int(far.x),12)
		var rows := range(ceili(bounds.position.y+half_size.y),int(far.y),12)
		columns.append(int(far.x))
		rows.append(int(far.y))
		for y in rows:
			for x in columns:
				var point := Vector2(x,y)
				var distance := point.distance_squared_to(preferred)
				if distance<nearest and _raid_container_fits(point,half_size,room,reserved):
					best=point
					nearest=distance
		if best!=Vector2.INF:
			return best
		preferred=Vector2(room.get_center().x,room.end.y+70)
	for radius in range(0,640,24):
		for direction in (1 if radius==0 else 20):
			var candidate := (preferred+Vector2.from_angle(TAU*direction/20)*radius).snapped(Vector2(2,2))
			if _raid_container_fits(candidate,half_size,Rect2(),reserved):
				return candidate
	return Vector2.INF

func _raid_container_fits(point: Vector2,half_size: Vector2,room: Rect2,reserved: Array[Rect2]) -> bool:
	var footprint := Rect2(point-half_size,half_size*2)
	if room.has_area():
		if not room.grow(-14).encloses(footprint):return false
	else:
		for building: Dictionary in buildings:
			if building.rect.grow(6).intersects(footprint):return false
	if not Rect2(Vector2(136,136),world_size-Vector2(272,272)).encloses(footprint):return false
	for water: Rect2 in raid_water:
		if not water.intersects(footprint):continue
		var overlap := water.intersection(footprint)
		if not raid_bridges.any(func(bridge: Rect2) -> bool:return bridge.encloses(overlap)):return false
	for cover: Rect2 in raid_cover:
		if cover.grow(5).intersects(footprint):return false
	for space: Rect2 in reserved:
		if space.intersects(footprint):return false
	return is_walkable(point,12)

func _site_clear20(r:Rect2,occupied:Array,strict:bool=true)->bool:
	if not Rect2(Vector2(170,170),world_size-Vector2(340,340)).encloses(r.grow(35)):return false
	for b in occupied:
		if b.rect.grow(72).intersects(r):return false
	if strict:
		for water in raid_water:
			if water.grow(50).intersects(r):return false
		for cover in raid_cover:
			if cover.grow(40).intersects(r):return false
		for o in objects:
			if o.type in ["raid_extract","raid_relay"] and r.grow(180).has_point(o.pos):return false
		if r.grow(560).has_point(spawn_position):return false
		var reserved:Dictionary={"dam":[Vector2(2350,1430)],"lab":[Vector2(2080,1280),Vector2(3890,2040)],"harbor":[Vector2(3020,1440),Vector2(2880,3320),Vector2(4720,2960)],"hell":[Vector2(1750,1450),Vector2(3700,2800),Vector2(4700,1400),Vector2(4700,3800)],"heaven":[Vector2(1550,1800),Vector2(3500,1700),Vector2(3500,4000),Vector2(5350,3100),Vector2(5500,4250)]}
		for boss in reserved.get(zone_id,[]):
			if r.grow(175).has_point(boss):return false
	return true

func _safe_site_rect20(preferred:Vector2,size:Vector2,occupied:Array)->Rect2:
	for radius in range(0,1800,96):
		for direction in range(1 if radius==0 else 24):
			var center:Vector2=(preferred+Vector2.from_angle(direction*TAU/24)*radius).snapped(Vector2(8,8))
			var candidate:=Rect2(center-size/2,size)
			if _site_clear20(candidate,occupied):return candidate
	return Rect2()

func _resolve_raid_overlaps()->void:
	var occupied:Array=[]
	var owners:Dictionary={}
	for object in objects:
		var best:Dictionary={};var score:float=INF
		for building in buildings:
			if not building.rect.has_point(object.pos):continue
			var distance:float=building.rect.get_center().distance_squared_to(object.pos)
			if str(object.id).begins_with(str(building.id)+"_"):distance=-1
			if distance<score:best=building;score=distance
		if not best.is_empty():owners[str(object.id)]=str(best.id)
	for building in buildings:
		var overlap:bool=false
		for previous in occupied:
			if previous.rect.grow(16).intersects(building.rect):overlap=true;break
		if overlap:
			var old:Rect2=building.rect
			var resolved:Rect2=_safe_site_rect20(old.get_center(),old.size,occupied)
			if resolved.size!=Vector2.ZERO:
				var offset:Vector2=resolved.position-old.position;building.rect=resolved
				for object in objects:
					if owners.get(str(object.id),"")==str(building.id):object.pos+=offset
				for poi in locations:
					if poi.name==building.label:poi.pos+=offset
				road_points.append(PackedVector2Array([Vector2(resolved.get_center().x,resolved.end.y+28),Vector2(old.get_center().x,old.end.y+70)]))
		occupied.append(building)

func _expand_raid_pois()->void:
	var options:Dictionary={
		"dam":[["military","海堤军事前哨",Vector2(640,650),"police"],["launch","远程信标发射台",Vector2(3100,400),"tech"],["research","深水共振实验室",Vector2(620,3120),"tech"]],
		"lab":[["military","异常收容驻防基地",Vector2(3700,540),"police"],["launch","轨道样本发射台",Vector2(3500,3540),"tech"],["research","量子隔离实验室",Vector2(1740,450),"tech"]],
		"harbor":[["military","海防无人机基地",Vector2(690,530),"police"],["launch","赤海轨道发射台",Vector2(4900,680),"tech"],["research","深空信号实验室",Vector2(3280,3800),"tech"]],
		"hell":[["church","余烬机械教会",Vector2(900,1780),"tech"],["graveyard","黑曜休眠坟场",Vector2(1900,3650),"medical"],["military","地狱裂隙驻防基地",Vector2(4220,680),"police"]],
		"heaven":[["church","晨星量子教会",Vector2(3300,600),"tech"],["graveyard","白羽记忆坟场",Vector2(1020,1840),"medical"],["launch","天穹圣光发射台",Vector2(5750,2900),"tech"]]}
	for spec in options.get(zone_id,[]):
		var feature:String=spec[0]
		var size:=Vector2(480,320) if feature!="graveyard" else Vector2(440,340)
		var r:Rect2=_safe_site_rect20(spec[2],size,buildings)
		if r.size==Vector2.ZERO:push_error("No accessible expansion site for "+zone_id+" "+feature);continue
		_site("v20_"+feature,spec[1],r.get_center(),r.size,spec[3],"glass" if feature in ["church","research"] else "olive")
		buildings.back().feature=feature;buildings.back().open_roof=feature in ["launch","graveyard"]
		_add_raid_secure("v20_"+feature+"_safe",r.get_center()+Vector2(70,25),spec[1]+"高价值封存柜")
		_add_object("v20_"+feature+"_chips","crate",r.get_center()+Vector2(-65,25),spec[1]+"科技芯片柜","chips",[["plugin_damage",1]],"electronics")

func _generate_atlas_raid() -> void:
	var chart: Dictionary = AtlasLayout.REGIONS[zone_id]
	var definition: Dictionary = RaidCatalog.maps()[zone_id]
	world_size = definition.size
	zone_name = definition.name
	dock_rect = Rect2()
	spawn_position = chart.spawn
	camp_position = spawn_position
	road_points = chart.roads.duplicate()
	raid_water = chart.water.duplicate()
	raid_bridges = chart.bridges.duplicate()
	raid_cover = chart.cover.duplicate()
	decorations = chart.landmarks.duplicate(true)
	for landmark: Dictionary in decorations:
		if landmark.type == "freighter":
			raid_deck_bounds = Rect2(landmark.pos-landmark.size*.5,landmark.size)
			raid_deck_outline = AtlasLayout.deck_outline(raid_deck_bounds)
	var centers := {}
	for site: Array in chart.sites:
		var key: String = site[0]
		centers[key] = site[2]
		_site(key, site[1], site[2], site[3], site[4], site[5])
		var building: Dictionary = buildings.back()
		building.through_door = key in chart.passages
		if site.size() > 6:
			building.feature = site[6]
			building.open_roof = site[6] in ["launch", "graveyard"]
	for container: Array in chart.specials:
		var pos: Vector2 = centers[container[2]] + container[3]
		if container.size() > 4:
			_add_object(container[0], "crate", pos, container[1], "chips", container[4].duplicate(true), "electronics")
		else:
			_add_raid_secure(container[0], pos, container[1])
	_add_raid_landmarks(chart.relay, chart.exits[0] - Vector2(0,48))
	var acid_radii := [95.0,115.0,90.0,75.0,100.0,85.0]
	var acid_damage := [6.0,7.0,8.0,5.0,8.0,7.0]
	for i in range(chart.hazards.size()):
		if zone_id == "hell":
			raid_hazards.append({"pos":chart.hazards[i],"radius":90.0+5*i,"damage":10.0+2*i,"kind":"heat"})
		else:
			raid_hazards.append({"pos":chart.hazards[i],"radius":acid_radii[i],"damage":acid_damage[i]})

	if raid_layout_version >= EastAnnex.VERSION:
		EastAnnex.install(self, world_size)

func _generate_dam() -> void:
	world_size = Vector2(4000, 3400)
	zone_name = "潮汐水坝"
	spawn_position = Vector2(520, 2640)
	camp_position = spawn_position
	dock_rect = Rect2()
	raid_water = [Rect2(1160, 240, 1150, 880), Rect2(1690, 1260, 220, 1360)]
	raid_bridges = [Rect2(1590, 1610, 430, 130), Rect2(1590, 2320, 430, 130)]
	road_points = [
		PackedVector2Array([Vector2(520, 2640), Vector2(940, 2420), Vector2(1330, 2100), Vector2(1250, 1600), Vector2(950, 1230), Vector2(2450, 1230), Vector2(2820, 1600), Vector2(2850, 2380), Vector2(3210, 2660)]),
		PackedVector2Array([Vector2(1100, 1680), Vector2(1800, 1680), Vector2(2360, 1680), Vector2(2820, 1600)]),
		PackedVector2Array([Vector2(940, 2420), Vector2(1800, 2380), Vector2(2850, 2380)]),
		PackedVector2Array([Vector2(940, 2420), Vector2(1000, 2790), Vector2(2440, 2790), Vector2(2850, 2380)]),
		PackedVector2Array([Vector2(2450, 1230), Vector2(2810, 1100), Vector2(3160, 1220), Vector2(3160, 2360)])
	]
	_site("gatehouse", "水坝南岗哨", Vector2(610, 2230), Vector2(300, 220), "tools", "olive")
	_site("dorm", "西岸职工宿舍", Vector2(980, 2590), Vector2(360, 240), "house", "brown")
	_site("canteen", "职工物资站", Vector2(1270, 2450), Vector2(320, 220), "relief", "red")
	_site("west_pump", "一号泵房", Vector2(1040, 1770), Vector2(360, 260), "tools", "blue")
	_site("east_pump", "二号泵房", Vector2(2360, 1770), Vector2(360, 260), "fuel", "blue")
	_site("control", "潮汐调度控制中心", Vector2(2810, 880), Vector2(460, 300), "tech", "blue")
	_site("substation", "东岸变电站", Vector2(2900, 2050), Vector2(400, 280), "tech", "olive")
	_site("security", "工程安保库", Vector2(2500, 2600), Vector2(340, 240), "police", "blue")
	_site("service", "闸门维修房", Vector2(680, 1430), Vector2(300, 220), "tools", "brown")
	_site("overlook", "东坝值守室", Vector2(2960, 1370), Vector2(300, 220), "house", "olive")
	_add_raid_secure("control_safe", Vector2(2730, 870), "调度中心保险箱")
	_add_raid_secure("dispatch_safe", Vector2(2860, 870), "深水工程档案柜")
	_add_raid_secure("substation_safe", Vector2(2900, 2040), "变电站贵重设备柜")
	_add_raid_secure("security_safe", Vector2(2500, 2610), "工程安保保险箱")
	_add_raid_landmarks(Vector2(2810, 980), Vector2(3210, 2660))
	raid_cover = [Rect2(1430, 1210, 76, 40), Rect2(2020, 1210, 76, 40), Rect2(2400, 1410, 90, 50), Rect2(2660, 2280, 110, 54), Rect2(1420, 2090, 80, 48), Rect2(2210, 2180, 100, 55)]
	decorations.append({"type": "dam_wall", "pos": Vector2(1740, 1180)})
	decorations.append({"type": "turbines", "pos": Vector2(2330, 2100)})
	road_points.append(PackedVector2Array([Vector2(3160,2360),Vector2(3500,2360),Vector2(3500,3010),Vector2(2440,3010),Vector2(2440,2790)]))
	_site("spillway", "东岸溢洪检修站", Vector2(3510,2080), Vector2(340,250), "tools", "olive")
	_site("emergency", "应急医疗避险站", Vector2(3070,3000), Vector2(360,240), "medical", "blue")
	_site("dispatch_east", "东闸监测室", Vector2(3650,2800), Vector2(300,240), "tech", "blue")
	_add_raid_secure("east_archive",Vector2(3650,2800),"东闸监测档案箱")

func _generate_lab() -> void:
	world_size = Vector2(4800, 3900)
	zone_name = "灰塔研究所"
	spawn_position = Vector2(460, 2530)
	camp_position = spawn_position
	dock_rect = Rect2()
	road_points = [
		PackedVector2Array([Vector2(460, 2530), Vector2(900, 2630), Vector2(1700, 2580), Vector2(2420, 2600), Vector2(2960, 2540)]),
		PackedVector2Array([Vector2(460, 2530), Vector2(460, 1830), Vector2(900, 1780), Vector2(1150, 1260), Vector2(1730, 1180), Vector2(2250, 1170), Vector2(2930, 1120), Vector2(2980, 2200), Vector2(2960, 2540)]),
		PackedVector2Array([Vector2(900, 2630), Vector2(1440, 2090), Vector2(1700, 1520), Vector2(1730, 1180)]),
		PackedVector2Array([Vector2(1440, 2090), Vector2(2180, 2090), Vector2(2980, 2200)]),
		PackedVector2Array([Vector2(460, 1830), Vector2(460, 1180), Vector2(700, 1130), Vector2(1150, 1260)])
	]
	_site("reception", "灰塔接待楼", Vector2(680, 2140), Vector2(340, 260), "house", "blue")
	_site("greenhouse", "生物试验温室", Vector2(1150, 2300), Vector2(420, 280), "farm", "glass")
	_site("annex", "南区临床病房", Vector2(2240, 2340), Vector2(400, 280), "medical", "blue")
	_site("main", "灰塔核心实验楼", Vector2(1730, 910), Vector2(500, 340), "tech", "glass")
	_site("samples", "零号样本库", Vector2(2690, 860), Vector2(400, 300), "tech", "blue")
	_site("quarantine", "高危隔离病区", Vector2(2670, 1750), Vector2(450, 320), "medical", "olive")
	_site("server", "数据与冷却机房", Vector2(1190, 1520), Vector2(360, 280), "tech", "blue")
	_site("security", "研究所安保楼", Vector2(700, 920), Vector2(320, 240), "police", "blue")
	_site("pharmacy", "临床药剂库", Vector2(1920, 1770), Vector2(340, 240), "medical", "red")
	_site("canteen", "研究所补给站", Vector2(720, 1530), Vector2(300, 220), "relief", "olive")
	_add_raid_secure("main_safe", Vector2(1610, 870), "项目主管保险箱")
	_add_raid_secure("research_safe", Vector2(1810, 870), "灰塔研究档案柜")
	_add_raid_secure("sample_safe", Vector2(2680, 840), "零号样本密封柜")
	_add_raid_secure("quarantine_safe", Vector2(2670, 1750), "隔离病区贵重样本柜")
	_add_raid_landmarks(Vector2(1750, 1000), Vector2(2960, 2540))
	raid_hazards = [{"pos": Vector2(1700, 1400), "radius": 95.0, "damage": 6.0}, {"pos": Vector2(2190, 1640), "radius": 115.0, "damage": 7.0}, {"pos": Vector2(2630, 1180), "radius": 90.0, "damage": 8.0}, {"pos": Vector2(1220, 1120), "radius": 75.0, "damage": 5.0}]
	raid_cover = [Rect2(1500, 1520, 84, 56), Rect2(1910, 1390, 90, 56), Rect2(2160, 1260, 110, 70), Rect2(2800, 2050, 85, 55), Rect2(1590, 2240, 80, 55), Rect2(1320, 1760, 90, 55), Rect2(2380, 1190, 80, 60), Rect2(2060, 1970, 90, 55)]
	decorations.append({"type": "lab_tower", "pos": Vector2(2060, 720)})
	decorations.append({"type": "decontamination", "pos": Vector2(2810, 2320)})
	road_points.append(PackedVector2Array([Vector2(2980,2200),Vector2(3420,2200),Vector2(3890,2200),Vector2(4390,2200),Vector2(4390,3260),Vector2(3420,3260),Vector2(2420,3260),Vector2(2420,2600)]))
	road_points.append(PackedVector2Array([Vector2(3420,2200),Vector2(3420,1180),Vector2(4040,1180),Vector2(4390,2200)]))
	_site("cryo", "东区低温储存中心", Vector2(3900,1460), Vector2(470,320), "tech", "glass")
	_site("recovery", "实验体复苏病房", Vector2(3500,2580), Vector2(420,280), "medical", "blue")
	_site("containment", "二级生物封锁站", Vector2(4380,2780), Vector2(390,280), "police", "olive")
	_site("observatory", "东塔光学观测室", Vector2(4390,1740), Vector2(350,260), "tech", "glass")
	_site("cold_store", "低温药剂中转库", Vector2(2780,3450), Vector2(400,280), "medical", "blue")
	_site("staff_south", "南区研究员公寓", Vector2(1740,3260), Vector2(400,280), "house", "brown")
	road_points.append(PackedVector2Array([Vector2(1740,3480),Vector2(2420,3480),Vector2(3420,3260)]))
	_add_raid_secure("cryo_safe",Vector2(3890,1450),"冷却塔保密样本柜")
	_add_raid_secure("observation_safe",Vector2(4390,1740),"天文观测数据保险箱")
	raid_hazards.append({"pos":Vector2(3780,2620),"radius":100.0,"damage":8.0})
	raid_hazards.append({"pos":Vector2(3930,3180),"radius":85.0,"damage":7.0})
	decorations.append({"type":"lab_tower","pos":Vector2(3680,1180)})

func _generate_harbor() -> void:
	world_size = Vector2(5800, 4600)
	zone_name = "赤港货运区"
	spawn_position = Vector2(480, 2720)
	camp_position = spawn_position
	dock_rect = Rect2()
	raid_water = [Rect2(3380, 180, 692, 2800)]
	raid_bridges = [Rect2(3300, 1050, 600, 130), Rect2(3300, 1800, 580, 130), Rect2(3675, 880, 300, 680)]
	road_points = [
		PackedVector2Array([Vector2(480, 2720), Vector2(1280, 2810), Vector2(2000, 2810), Vector2(2900, 2620), Vector2(3220, 2100), Vector2(3220, 1120), Vector2(3820, 1120), Vector2(3820, 1360)]),
		PackedVector2Array([Vector2(700, 2500), Vector2(700, 1900), Vector2(1100, 1100), Vector2(2100, 1200), Vector2(2860, 1000), Vector2(3220, 1120)]),
		PackedVector2Array([Vector2(1100, 2300), Vector2(2000, 2300), Vector2(2900, 2300), Vector2(3220, 2100)]),
		PackedVector2Array([Vector2(1100, 1100), Vector2(1100, 2300), Vector2(1280, 2810)]),
		PackedVector2Array([Vector2(2900, 2300), Vector2(2960, 1560), Vector2(2860, 1000)])
	]
	_site("gate", "赤港南门岗哨", Vector2(700, 2460), Vector2(300, 220), "police", "blue")
	_site("dorm", "码头工人宿舍", Vector2(1260, 2600), Vector2(360, 240), "house", "brown")
	_site("fuel", "港区燃料库", Vector2(1880, 2600), Vector2(360, 260), "fuel", "red")
	_site("warehouse_a", "四号集散仓", Vector2(1510, 1970), Vector2(480, 320), "tools", "red")
	_site("warehouse_b", "六号保税仓", Vector2(2600, 1810), Vector2(520, 320), "fuel", "blue")
	_site("customs", "赤港海关大楼", Vector2(2880, 680), Vector2(500, 340), "police", "red")
	_site("office", "航运调度办公楼", Vector2(1150, 880), Vector2(360, 260), "house", "blue")
	_site("workshop", "港机维修厂", Vector2(680, 1690), Vector2(360, 260), "tools", "olive")
	_site("canteen", "海员补给站", Vector2(1980, 1000), Vector2(380, 260), "relief", "brown")
	_site("ship", "赤海号船长室", Vector2(3820, 970), Vector2(180, 160), "tech", "blue")
	_add_raid_secure("customs_safe", Vector2(2750, 640), "海关扣押物保险箱")
	_add_raid_secure("manifest_safe", Vector2(2960, 640), "航运密账保险箱")
	_add_raid_secure("bonded_safe", Vector2(2600, 1810), "保税仓贵重货柜")
	_add_raid_secure("captain_safe", Vector2(3820, 960), "船长室珠宝保险箱")
	_add_raid_landmarks(Vector2(2880, 760), Vector2(3820, 1360))
	for x in [1380, 1620, 1860, 2100, 2340]:
		for y in [1380, 1540]: raid_cover.append(Rect2(x, y, 170, 68))
	for x in [1680, 2150, 2470]: raid_cover.append(Rect2(x, 2330, 175, 68))
	raid_cover.append(Rect2(3130, 1450, 120, 70))
	raid_cover.append(Rect2(3060, 2080, 110, 65))
	decorations.append({"type": "harbor_crane", "pos": Vector2(3250, 1210)})
	decorations.append({"type": "harbor_crane", "pos": Vector2(3260, 2010)})
	decorations.append({"type": "freighter", "pos": Vector2(3825, 1135)})
	road_points.append(PackedVector2Array([Vector2(1280,2810),Vector2(1280,3320),Vector2(2380,3320),Vector2(3300,3320),Vector2(4260,3320),Vector2(5260,3320),Vector2(5260,2320),Vector2(4640,2320)]))
	road_points.append(PackedVector2Array([Vector2(2380,3320),Vector2(2380,4120),Vector2(4260,4120),Vector2(5260,4120),Vector2(5260,3320)]))
	road_points.append(PackedVector2Array([Vector2(4260,4120),Vector2(4260,3320),Vector2(4260,1980),Vector2(4850,1980),Vector2(5260,2320)]))
	_site("rail_depot", "南区铁路集装站", Vector2(1740,3540), Vector2(520,320), "tools", "red")
	_site("armored_yard", "装甲拖车维修库", Vector2(2890,3720), Vector2(520,340), "police", "olive")
	_site("dispatch_south", "货运铁路信号楼", Vector2(3650,4260), Vector2(400,260), "tech", "blue")
	_site("customs_east", "东岸查验中心", Vector2(4760,3520), Vector2(500,320), "police", "red")
	_site("captain_club", "赤海航运指挥所", Vector2(4870,2520), Vector2(460,300), "tech", "blue")
	_site("medical_east", "远洋船员医疗站", Vector2(5400,2920), Vector2(320,260), "medical", "blue")
	_site("bonded_east", "十二号特种保税库", Vector2(4870,1700), Vector2(480,300), "tools", "olive")
	_site("crew_south", "南港船员宿舍", Vector2(1610,4160), Vector2(400,280), "house", "brown")
	_add_raid_secure("rail_safe",Vector2(3650,4260),"铁路信号密钥保险箱")
	_add_raid_secure("east_customs_safe",Vector2(4760,3520),"东岸查扣珍藏保险箱")
	_add_raid_secure("commander_safe",Vector2(4870,2520),"舰长指挥所保险箱")
	for x in [3500,3740,3980]:
		for y in [3580,3740]:raid_cover.append(Rect2(x,y,170,68))
	decorations.append({"type":"harbor_crane","pos":Vector2(4480,3020)})
	decorations.append({"type":"rail_lines","pos":Vector2(1300,3220)})

func _generate_hell()->void:
	world_size=Vector2(6000,4800);zone_name="地狱·炼狱禁区";spawn_position=Vector2(520,4220);camp_position=spawn_position;dock_rect=Rect2()
	raid_water=[Rect2(2720,350,260,3780),Rect2(3470,2080,2020,220)]
	raid_bridges=[Rect2(2600,1330,500,180),Rect2(2600,2720,500,180),Rect2(2600,3840,500,180),Rect2(3800,1970,190,440),Rect2(5060,1970,190,440)]
	road_points=[PackedVector2Array([Vector2(520,4220),Vector2(1200,4090),Vector2(2140,3920),Vector2(2850,3930),Vector2(3900,3930),Vector2(5300,4010),Vector2(5500,3140)]),PackedVector2Array([Vector2(1000,4090),Vector2(1000,2800),Vector2(2100,2800),Vector2(2850,2800),Vector2(3900,2800),Vector2(5200,2800),Vector2(5500,3140)]),PackedVector2Array([Vector2(1000,2800),Vector2(1000,1440),Vector2(2140,1440),Vector2(2850,1420),Vector2(3900,1420),Vector2(5160,1420),Vector2(5160,2800)]),PackedVector2Array([Vector2(3900,1420),Vector2(3900,2800),Vector2(3900,3930)]),PackedVector2Array([Vector2(2140,1440),Vector2(2140,3920)])]
	var sites:Array=[
	["entry","灰烬边防营",Vector2(1050,3750),"police"],["infirmary","热伤急救中心",Vector2(1730,4190),"medical"],["smelter_west","三号焦化厂",Vector2(1000,2300),"tools"],["old_dorm","矿工避难公寓",Vector2(1680,3180),"house"],["black_archive","黑曜档案楼",Vector2(2150,2380),"tech"],["foundry","炼狱中央铸炉",Vector2(2060,1020),"fuel"],["shrine","熔岩祭仪仓",Vector2(1200,900),"tech"],["armory","火线装具库",Vector2(3360,3450),"police"],["reactor","赤热反应器大厅",Vector2(3900,1730),"tech"],["lockdown","黑铁封锁站",Vector2(4700,2650),"police"],["supply","前线药剂配给所",Vector2(5300,3630),"medical"],["observatory","禁区高温观测塔",Vector2(5220,1010),"tech"],["prison","旧矿拘押区",Vector2(4500,4000),"house"],["turbine","灰烬动力站",Vector2(3400,1030),"tools"],["coolant","热交换冷却库",Vector2(3370,2600),"medical"],["command","余烬指挥要塞",Vector2(5320,1710),"police"],["eastforge","东方铁砧厂",Vector2(4520,3200),"tools"],["dispatch","末班矿运调度室",Vector2(2360,4350),"tech"]]
	for i in range(sites.size()):
		var v:Array=sites[i];_site(v[0],v[1],v[2],Vector2(380+int(i%3)*50,260+int(i%2)*40),v[3],"red" if i%3==0 else "olive")
	for pair in [["foundry",Vector2(2060,1020)],["reactor",Vector2(3900,1730)],["command",Vector2(5320,1710)],["archive",Vector2(2150,2380)],["shrine",Vector2(1200,900)],["dispatch",Vector2(2360,4350)]]:_add_raid_secure(pair[0]+"_safe",pair[1],"炼狱封存保险箱")
	for point in [Vector2(3900,1760),Vector2(2150,2410),Vector2(5320,1740)]:_add_object("chip_%d"%int(point.x),"crate",point,"遗落的高能芯片箱","chips",[["plugin_damage",1]],"electronics")
	_add_raid_landmarks(Vector2(5320,1800),Vector2(5500,3140))
	for p in [Vector2(2140,1800),Vector2(3420,3100),Vector2(4440,1450),Vector2(4900,3820)]:decorations.append({"type":"hell_furnace","pos":p})
	for p in [Vector2(1550,2000),Vector2(3450,3710),Vector2(4650,1110),Vector2(4400,2470)]:raid_cover.append(Rect2(p,Vector2(130,70)))
	raid_hazards=[{"pos":Vector2(2350,1840),"radius":90.0,"damage":10.0,"kind":"heat"},{"pos":Vector2(4700,3040),"radius":95.0,"damage":12.0,"kind":"heat"}]

func _generate_heaven()->void:
	world_size=Vector2(6400,5200);zone_name="天堂·天穹圣域";spawn_position=Vector2(500,4530);camp_position=spawn_position;dock_rect=Rect2()
	raid_water=[Rect2(2450,400,300,4250),Rect2(4450,600,300,3800)]
	raid_bridges=[Rect2(2330,1220,540,180),Rect2(2330,2700,540,180),Rect2(2330,4170,540,180),Rect2(4330,1530,540,180),Rect2(4330,3060,540,180),Rect2(4330,4030,540,180)]
	road_points=[PackedVector2Array([Vector2(500,4530),Vector2(1700,4430),Vector2(2600,4260),Vector2(3600,4260),Vector2(4600,4120),Vector2(5750,4270)]),PackedVector2Array([Vector2(1000,4430),Vector2(1000,3000),Vector2(1700,2790),Vector2(2600,2790),Vector2(3500,2790),Vector2(4600,3150),Vector2(5750,3150),Vector2(5750,4270)]),PackedVector2Array([Vector2(1000,3000),Vector2(1000,1310),Vector2(2600,1310),Vector2(3500,1620),Vector2(4600,1620),Vector2(5750,1620),Vector2(5750,3150)]),PackedVector2Array([Vector2(3500,1620),Vector2(3500,2790),Vector2(3600,4260)]),PackedVector2Array([Vector2(1700,1310),Vector2(1700,2790),Vector2(1700,4430)])]
	var sites:Array=[
	["gate","朝圣者入口大厅",Vector2(1100,4090),"house"],["clinic","圣域救护站",Vector2(1730,4710),"medical"],["library","云阶典藏馆",Vector2(1300,2370),"tech"],["garden","天光实验温室",Vector2(1960,3440),"farm"],["armory","守望骑士装具库",Vector2(2000,1950),"police"],["observatory","星轨第一观测台",Vector2(1400,880),"tech"],["spire","棱镜裁决高塔",Vector2(3400,1110),"tech"],["vault","永昼密封档案库",Vector2(3970,2380),"tech"],["hospital","净化与复原中心",Vector2(3290,3300),"medical"],["residence","云端研究员寓所",Vector2(3940,3820),"house"],["westguard","西桥戒律站",Vector2(2200,3910),"police"],["eastguard","东桥戒律站",Vector2(4930,3510),"police"],["reactor","太阳能汇流大厅",Vector2(5440,2220),"tools"],["council","圣域中央议事厅",Vector2(5630,1050),"tech"],["reliquary","光羽圣物仓",Vector2(5500,3690),"tech"],["sanctum","双翼审判穹顶",Vector2(5350,4660),"police"],["weather","雷暴气象调控楼",Vector2(4900,2700),"tech"],["pharmacy","高空抗压药剂站",Vector2(3860,4710),"medical"],["relaylab","棱光通讯研究室",Vector2(3000,2220),"tools"],["barracks","守夜者营房",Vector2(780,3400),"police"]]
	for i in range(sites.size()):
		var v:Array=sites[i];_site(v[0],v[1],v[2],Vector2(370+int(i%3)*40,250+int(i%2)*40),v[3],"glass" if i%3==0 else "blue")
	for pair in [["library",Vector2(1300,2370)],["spire",Vector2(3400,1110)],["vault",Vector2(3970,2380)],["council",Vector2(5630,1050)],["reliquary",Vector2(5500,3690)],["sanctum",Vector2(5350,4660)],["weather",Vector2(4900,2700)]]:_add_raid_secure(pair[0]+"_safe",pair[1],"天穹保密圣物柜")
	for p in [Vector2(3400,1140),Vector2(3970,2410),Vector2(5500,3720),Vector2(5630,1080)]:_add_object("chip_%d"%int(p.x),"crate",p,"棱光芯片封存柜","chips",[["plugin_shield",1]],"electronics")
	_add_raid_landmarks(Vector2(5630,1140),Vector2(5750,4270))
	for p in [Vector2(1900,1600),Vector2(3500,1940),Vector2(4050,3190),Vector2(5350,3000),Vector2(5770,3920)]:decorations.append({"type":"heaven_spire","pos":p})
	for p in [Vector2(1510,2940),Vector2(3230,3970),Vector2(5200,1640),Vector2(5220,3190)]:raid_cover.append(Rect2(p,Vector2(120,60)))

func _generate_dungeon()->void:
	world_size=Vector2(2200,1600);zone_name="无尽地牢";dock_rect=Rect2()
	for i in range(6):
		var center:=Vector2(390+(i%3)*700,400+(i/3)*760)+Vector2(_rng.randi_range(-32,32),_rng.randi_range(-32,32))
		var size:=Vector2(_rng.randi_range(410,490),_rng.randi_range(410,490))
		dungeon_rooms.append(Rect2(center-size/2,size));dungeon_boss_points.append(center)
		for angle in [0.0,PI/2,PI,PI*1.5]:dungeon_spawn_points.append(center+Vector2.from_angle(angle)*140)
		locations.append({"name":"地牢房间 %d"%(i+1),"label":"ROOM","pos":center})
	for link in [[0,1],[1,2],[0,3],[1,4],[2,5],[3,4],[4,5]]:
		var a:Vector2=dungeon_rooms[link[0]].get_center();var b:Vector2=dungeon_rooms[link[1]].get_center();var elbow:=Vector2(b.x,a.y)
		dungeon_corridors.append(Rect2(Vector2(minf(a.x,elbow.x)-70,a.y-70),Vector2(absf(a.x-elbow.x)+140,140)))
		dungeon_corridors.append(Rect2(Vector2(b.x-70,minf(a.y,b.y)-70),Vector2(140,absf(a.y-b.y)+140)))
		road_points.append(PackedVector2Array([a,elbow,b]))
	spawn_position=dungeon_rooms[0].get_center();camp_position=spawn_position
	_add_object("exit","dungeon_exit",dungeon_rooms[5].get_center()+Vector2(100,100),"地牢升降门 · 由关卡控制")

func get_dungeon_data()->Dictionary:
	return {"entry":spawn_position,"exit":get_object("dungeon_exit").get("pos",spawn_position),"rooms":dungeon_rooms.duplicate(),"spawn_points":dungeon_spawn_points.duplicate(),"boss_points":dungeon_boss_points.duplicate()}

func _draw_dungeon(c:Node2D)->void:
	c.draw_rect(Rect2(Vector2.ZERO,world_size),Color("101b26"))
	for r in dungeon_corridors+dungeon_rooms:
		c.draw_rect(r.grow(9),Color("536071"));c.draw_rect(r,Color("2d3a48"))
		for y in range(int(r.position.y)+8,int(r.end.y)-8,32):
			for x in range(int(r.position.x)+8,int(r.end.x)-8,32):c.draw_rect(Rect2(x,y,29,29),Color("3d4b57") if (x+y)%3 else Color("35424e"))
	for i in range(dungeon_rooms.size()):
		var r:Rect2=dungeon_rooms[i];var p:Vector2=r.get_center()
		c.draw_arc(p,54,0,TAU,24,Color("647b88"),3)
		c.draw_string(_font,p+Vector2(-28,8),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_LEFT,100,25,Color("b0bec1"))
		for corner in [r.position+Vector2(18,18),Vector2(r.end.x-18,r.position.y+18),r.end-Vector2(18,18),Vector2(r.position.x+18,r.end.y-18)]:
			c.draw_rect(Rect2(corner-Vector2(7,7),Vector2(14,14)),Color("202f3c"));c.draw_rect(Rect2(corner-Vector2(4,4),Vector2(8,8)),Color("90cbd5"))
	var door:Vector2=get_object("dungeon_exit").get("pos",spawn_position)
	c.draw_rect(Rect2(door-Vector2(35,35),Vector2(70,70)),Color("172e3c"));c.draw_rect(Rect2(door-Vector2(30,30),Vector2(60,60)),Color("779298"),false,4)
	c.draw_string(_font,door+Vector2(-45,52),"地牢升降门",HORIZONTAL_ALIGNMENT_LEFT,140,14,Color("b5d5d3"))

func _add_raid_secure(id: String, pos: Vector2, title: String) -> void:
	_add_object(id, "crate", pos, title, "secure", [["electronics", 4], ["scrap", 8], ["medkit", 1]], "safe")
	# RaidCatalog replaces these valid base-catalogue placeholders with actual raid rolls.

func _add_raid_landmarks(relay: Vector2, extraction: Vector2) -> void:
	_add_object("relay", "raid_relay", relay, "撤离中继台 · 恢复联络")
	_add_object("extract", "raid_extract", extraction, "撤离集结区")
	locations.append({"name": "撤离中继台", "label": "RELAY", "pos": relay})
	locations.append({"name": "撤离集结区", "label": "EXTRACTION", "pos": extraction})
	locations.append({"name": "行动进入点", "label": "INSERTION", "pos": spawn_position})


func _generate_base() -> void:
	world_size = Vector2(1600, 1200)
	zone_name = "信标避难所"
	spawn_position = Vector2(800, 700)
	camp_position = spawn_position
	dock_rect = Rect2()
	buildings.append({"id": "base_bunker", "rect": Rect2(260, 200, 1080, 760), "label": "信标避难所 / AFTERTIDE SHELTER", "color": "blue", "profile": "base"})
	road_points.append(PackedVector2Array([Vector2(800, 960), Vector2(800, 1060)]))
	_add_object("stash", "base_stash", Vector2(430, 420), "基地仓库 · 整理与存放")
	_add_object("deploy", "base_deploy", Vector2(800, 830), "行动地图 · 选择搜刮区域")
	_add_object("workshops", "base_workshops", Vector2(1160, 420), "工坊区域 · 建造与升级设施")
	_add_object("market", "base_market", Vector2(1170, 710), "交易终端 · 补给与回收")
	_add_object("bed", "base_bed", Vector2(430, 710), "休息区 · 整备恢复")
	locations = [
		{"name": "基地仓库", "label": "STASH", "pos": Vector2(430, 420)},
		{"name": "工坊区", "label": "WORKSHOPS", "pos": Vector2(1160, 420)},
		{"name": "交易终端", "label": "TRADE", "pos": Vector2(1170, 710)},
		{"name": "休息区", "label": "REST", "pos": Vector2(430, 710)},
		{"name": "出击准备", "label": "DEPLOY", "pos": Vector2(800, 830)}
	]

func _generate_training() -> void:
	world_size=TrainingYard.SIZE
	zone_name="灯塔训练码头"
	spawn_position=TrainingYard.SPAWN
	camp_position=spawn_position
	dock_rect=Rect2()
	road_points=[PackedVector2Array([spawn_position, TrainingYard.STAGING,TrainingYard.FIRING_LINE,TrainingYard.EXIT])]
	_add_object("supply","crate",TrainingYard.CRATE,"训练装备箱","training",[["dam_tide_atlas",1]],"weapons")
	_add_object("satchel","crate",TrainingYard.SATCHEL,"巡逻员背包","training",[["bandage",1]],"loot_bag")
	_add_object("exit","training_exit",TrainingYard.EXIT,"码头接应点")
	locations=[{"name":"训练物资","label":"SUPPLY","pos":TrainingYard.CRATE},{"name":"射击靶场","label":"RANGE","pos":TrainingYard.TARGET},{"name":"撤离接应","label":"EXIT","pos":TrainingYard.EXIT}]

func _draw_training(c:Node2D)->void:
	TrainingYard.paint(c,_font)

func _generate_island() -> void:
	world_size = Vector2(6144, 5120)
	zone_name = "雾岸岛"
	land_center = Vector2(2960, 2500)
	land_radii = Vector2(2460, 2080)
	spawn_position = Vector2(1340, 3640)
	camp_position = spawn_position
	dock_rect = Rect2(5200, 2050, 390, 86)
	locations.append({"name": "余烬营地", "label": "EMBER CAMP", "pos": spawn_position})
	road_points = [
		PackedVector2Array([Vector2(1340, 3700), Vector2(1600, 3400), Vector2(1900, 2850), Vector2(2850, 2860), Vector2(3550, 2290), Vector2(4540, 2300), Vector2(5200, 2090)]),
		PackedVector2Array([Vector2(1900, 2850), Vector2(1450, 2380), Vector2(1700, 1780), Vector2(2480, 1480), Vector2(3300, 1480), Vector2(4040, 1520), Vector2(4420, 1670), Vector2(4540, 2300)]),
		PackedVector2Array([Vector2(2850, 2860), Vector2(3240, 3340), Vector2(3300, 4200), Vector2(4400, 3840), Vector2(4720, 2900), Vector2(4540, 2300)]),
		PackedVector2Array([Vector2(1600, 3400), Vector2(2200, 3740), Vector2(3240, 3340)]),
		PackedVector2Array([Vector2(1900, 2850), Vector2(1060, 2820)]),
		PackedVector2Array([Vector2(4040, 1520), Vector2(3800, 1950), Vector2(4180, 2020), Vector2(4540, 2300)])
	]
	_site("ranger", "旧护林站", Vector2(1900, 2650), Vector2(320, 240), "tools", "olive")
	_site("clinic", "白桦诊所", Vector2(3240, 3130), Vector2(340, 260), "medical", "red")
	_site("relay", "北山信号站", Vector2(2480, 1290), Vector2(280, 220), "tech", "blue")
	_site("fish_shop", "渔村修造站", Vector2(4040, 1330), Vector2(300, 220), "relief", "brown")
	_site("fisher_home", "渔民旧宅", Vector2(4420, 1480), Vector2(260, 220), "house", "blue")
	_site("fishing_hut_a", "西湾渔屋", Vector2(3800, 1760), Vector2(250, 210), "fishing", "olive")
	_site("fishing_hut_b", "晒网工棚", Vector2(4180, 1840), Vector2(260, 200), "tools", "brown")
	_site("depot", "港务仓库", Vector2(4720, 2690), Vector2(360, 260), "fuel", "red")
	_site("police", "岛上派出所", Vector2(3550, 2070), Vector2(400, 280), "police", "blue")
	_site("market", "南山物资站", Vector2(2850, 2630), Vector2(420, 300), "relief", "red")
	_site("workshop", "海风修理厂", Vector2(2200, 3550), Vector2(360, 260), "tools", "olive")
	_site("farm", "南坡农舍", Vector2(3300, 4000), Vector2(320, 220), "farm", "brown")
	_site("lighthouse", "东岬值守屋", Vector2(4400, 3650), Vector2(260, 220), "house", "red")
	_site("west_home", "林间旧宅", Vector2(1450, 2200), Vector2(260, 200), "house", "brown")
	_site("west_camp", "溪湾猎人小屋", Vector2(1060, 2630), Vector2(280, 210), "fishing", "olive")
	_add_object("market_fruit", "crate", Vector2(2770, 2640), "物资周转筐", "relief", [["bandage", 2]], "produce")
	_add_object("market_deli", "crate", Vector2(2910, 2640), "保温药械柜", "relief", [["bandage", 2]], "relief_shelf")
	_add_object("market_counter", "crate", Vector2(2850, 2700), "登记台抽屉", "relief", [["bandage", 2]], "relief_shelf")
	_add_object("starter", "crate", spawn_position + Vector2(63, -10), "营地应急箱", "starter", [["bandage", 3], ["wood", 8], ["cloth", 5]], "supply")
	_add_object("camp_supplies", "crate", spawn_position + Vector2(-115, 80), "露营者行囊", "house", [["knife", 1], ["cap", 1], ["light_pack", 1]], "wardrobe")
	_add_object("campfire", "campfire", spawn_position + Vector2(5, 60), "营火")
	_add_object("camp_bed", "bed", spawn_position + Vector2(-85, 30), "露营睡袋")
	_add_object("camp_bench", "workbench", spawn_position + Vector2(92, 85), "简易工作台")
	_add_object("radio", "radio", Vector2(2550, 1225), "应急短波电台 · 寻找父母线索")
	_add_object("boat", "boat", Vector2(5490, 2090), "渡船 · 前往临江市")
	locations.append({"name": "雾岸码头", "label": "HARBOUR", "pos": Vector2(5330, 2090)})
	decorations.append({"type": "tower", "pos": Vector2(2705, 1290)})
	decorations.append({"type": "fields", "pos": Vector2(3550, 4010)})

func _generate_city() -> void:
	world_size = Vector2(5600, 4600)
	zone_name = "临江市"
	spawn_position = Vector2(780, 3970)
	camp_position = spawn_position + Vector2(-60, 20)
	dock_rect = Rect2(520, 4034, 230, 76)
	for x in [900, 2100, 3300, 4500]:
		road_points.append(PackedVector2Array([Vector2(x, 400), Vector2(x, 4220)]))
	for y in [850, 1900, 2950, 3950]:
		road_points.append(PackedVector2Array([Vector2(550, y), Vector2(5100, y)]))
	road_points.append(PackedVector2Array([Vector2(4500, 850), Vector2(5020, 850), Vector2(5020, 640)]))
	_site("police", "市公安局 · 幸存者登记处", Vector2(1850, 1510), Vector2(560, 350), "police", "blue")
	_site("hospital", "临江中心医院", Vector2(3870, 1570), Vector2(620, 420), "medical", "red")
	_site("market", "新桥物资站", Vector2(1800, 2650), Vector2(600, 360), "relief", "red")
	_site("pharmacy", "百安药房", Vector2(2660, 2670), Vector2(360, 260), "medical", "blue")
	_site("warehouse", "城南物流仓", Vector2(4430, 3440), Vector2(640, 360), "fuel", "olive")
	_site("workshop", "南站汽修厂", Vector2(1270, 3440), Vector2(400, 260), "tools", "brown")
	_site("electronics", "万联电子城", Vector2(3200, 3250), Vector2(380, 260), "tech", "blue")
	_site("house_a", "槐安路 18 号", Vector2(1350, 1100), Vector2(300, 220), "house", "brown")
	_site("house_b", "槐安路 22 号", Vector2(2640, 1100), Vector2(320, 240), "house", "olive")
	_site("restaurant", "老街救护点", Vector2(1300, 2250), Vector2(350, 260), "relief", "red")
	_site("apartment_a", "南苑公寓 A 栋", Vector2(2470, 3710), Vector2(320, 250), "house", "blue")
	_site("apartment_b", "南苑公寓 B 栋", Vector2(2980, 3710), Vector2(320, 250), "house", "brown")
	_site("apartment_c", "南苑公寓 C 栋", Vector2(3610, 3710), Vector2(320, 250), "house", "olive")
	_site("school", "新桥小学避难站", Vector2(3880, 2480), Vector2(500, 320), "shelter", "olive")
	_site("fire_station", "北区消防站", Vector2(4600, 1170), Vector2(400, 260), "tools", "red")
	_site("post", "城北邮政营业所", Vector2(3090, 570), Vector2(350, 240), "house", "olive")
	_site("checkpoint", "北出口检查站", Vector2(4770, 560), Vector2(290, 220), "police", "blue")
	_site("bakery", "北街器材间", Vector2(1450, 570), Vector2(300, 220), "relief", "brown")
	_site("hardware", "北街五金店", Vector2(2520, 570), Vector2(300, 220), "tools", "olive")
	_site("north_flats", "北苑居民楼", Vector2(3850, 570), Vector2(340, 240), "house", "blue")
	_site("lane_home", "槐安里 6 号", Vector2(3000, 1100), Vector2(260, 220), "house", "brown")
	_site("east_home", "梧桐公寓", Vector2(3840, 1060), Vector2(360, 220), "house", "olive")
	_site("repair_shop", "老城锁具维修铺", Vector2(1840, 2200), Vector2(320, 220), "tools", "blue")
	_site("old_flats", "永宁居民楼", Vector2(2350, 2200), Vector2(300, 220), "house", "brown")
	_site("cafe", "街角物资商行", Vector2(3060, 2220), Vector2(340, 220), "relief", "red")
	_site("east_flats", "滨江路居民楼", Vector2(4850, 2550), Vector2(320, 240), "house", "olive")
	_site("depot_office", "货运站生活楼", Vector2(1910, 3320), Vector2(300, 240), "house", "blue")
	# Controlled stores, not residential cupboards, provide the complete weapon progression.
	_add_object("police_smg", "crate", Vector2(1740, 1460), "特勤冲锋枪柜", "police", [["mp5", 1, 2], ["ammo_9mm", 60], ["vertical_grip", 1]], "weapons")
	_add_object("police_pistol", "crate", Vector2(1860, 1460), "封存手枪柜", "police", [["m1911", 1, 1], ["ammo_45", 35], ["compensator", 1]], "weapons")
	_add_object("police_rifle", "crate", Vector2(1740, 1560), "行动队步枪柜", "police", [["akm", 1, 2], ["ammo_762", 60], ["suppressor", 1]], "weapons")
	_add_object("checkpoint_marksman", "crate", Vector2(4725, 550), "警戒哨精确射击柜", "police", [["sks", 1, 2], ["mosin", 1, 3], ["ammo_762", 50], ["precision_stock", 1]], "weapons")
	_add_object("checkpoint_command", "crate", Vector2(4810, 565), "撤离指挥官封存箱", "police", [["akm", 1, 4], ["military_pack", 1], ["plugin_grid", 1], ["plugin_overclock", 1]], "locker")
	_add_object("electronics_optic_case", "crate", Vector2(3140, 3240), "热成像与弹道设备柜", "tech", [["thermal_scope", 1], ["plugin_range", 1]], "electronics")
	_add_object("electronics_grip_case", "crate", Vector2(3260, 3240), "操控配件柜", "tech", [["vertical_grip", 1], ["angled_grip", 1], ["compensator", 1], ["plugin_speed", 1]], "electronics")
	_add_object("electronics_stock_case", "crate", Vector2(3140, 3310), "枪托与扩容模块柜", "tech", [["light_stock", 1], ["precision_stock", 1], ["plugin_capacity", 1]], "electronics")
	_add_object("electronics_mag_case", "crate", Vector2(3260, 3310), "供弹与声学设备柜", "tech", [["quick_mag", 1], ["suppressor", 1], ["plugin_quiet", 1]], "electronics")
	_add_object("archive", "archive", Vector2(2020, 1420), "幸存者登记册 · 父母去向")
	_add_object("hospital_note", "hospital_note", Vector2(4050, 1450), "转运名单 · 临川旧国道")
	_add_object("exit", "city_exit", Vector2(5020, 640), "北城检查站 · 前往临川")
	_add_object("return", "city_return", Vector2(650, 4070), "渡船 · 返回雾岸岛")
	_add_object("campfire", "campfire", Vector2(755, 4090), "码头值守营火")
	_add_object("camp_bed", "bed", Vector2(690, 4000), "码头值守床铺")
	_add_object("camp_bench", "workbench", Vector2(825, 4090), "码头维修台")
	locations.append({"name": "南港渡口", "label": "FERRY TERMINAL", "pos": spawn_position})
	locations.append({"name": "临川方向出口", "label": "NORTH EXIT", "pos": Vector2(5020, 640)})
	decorations.append({"type": "checkpoint", "pos": Vector2(5020, 590)})

func _generate_hometown() -> void:
	world_size = Vector2(4200, 3600)
	zone_name = "临川 · 家乡"
	spawn_position = Vector2(700, 3000)
	camp_position = spawn_position
	dock_rect = Rect2()
	road_points = [
		PackedVector2Array([Vector2(560, 3170), Vector2(700, 3000), Vector2(1450, 2600), Vector2(2200, 2150), Vector2(2820, 1800), Vector2(3160, 1510)]),
		PackedVector2Array([Vector2(1450, 2600), Vector2(1000, 2180), Vector2(1350, 1700), Vector2(1950, 1410), Vector2(2500, 1220), Vector2(3160, 1510)]),
		PackedVector2Array([Vector2(1450, 2600), Vector2(1800, 3210), Vector2(2700, 2710), Vector2(3400, 2820), Vector2(3300, 2210), Vector2(2820, 1800)]),
		PackedVector2Array([Vector2(2200, 2150), Vector2(2300, 2080)])
	]
	_site("neighbor", "沈伯伯家", Vector2(1500, 2360), Vector2(340, 260), "house", "brown")
	_site("family", "青石巷 7 号 · 我的家", Vector2(3160, 1290), Vector2(420, 300), "family", "red")
	_site("house_a", "青石巷 3 号", Vector2(2300, 1900), Vector2(290, 220), "house", "blue")
	_site("house_b", "河岸老屋", Vector2(2700, 2500), Vector2(300, 220), "house", "olive")
	_site("house_c", "梧桐巷 1 号", Vector2(1350, 1500), Vector2(300, 220), "house", "brown")
	_site("house_d", "梧桐巷 9 号", Vector2(1950, 1200), Vector2(300, 220), "house", "blue")
	_site("farm", "南河农庄", Vector2(3400, 2600), Vector2(340, 260), "farm", "brown")
	_site("clinic", "镇卫生所", Vector2(2500, 1000), Vector2(330, 260), "medical", "red")
	_site("school", "临川小学", Vector2(1800, 3000), Vector2(450, 300), "shelter", "olive")
	_site("market", "老街杂货站", Vector2(1000, 2000), Vector2(320, 240), "relief", "red")
	_site("workshop", "叔叔的修车铺", Vector2(3300, 2000), Vector2(340, 240), "tools", "olive")
	_add_object("neighbor_note", "neighbor_note", Vector2(1570, 2295), "沈伯伯的留条 · 父母还在家")
	_add_object("family_door", "family_door", Vector2(3160, 1490), "敲响家门 · 与父母重逢")
	_add_object("return", "home_return", Vector2(560, 3170), "旧国道 · 返回临江市")
	_add_object("campfire", "campfire", Vector2(730, 3060), "路边营火")
	_add_object("camp_bed", "bed", Vector2(640, 3020), "路边睡袋")
	_add_object("camp_bench", "workbench", Vector2(800, 3070), "旧修补台")
	locations.append({"name": "临川旧国道", "label": "HOMEWARD ROAD", "pos": spawn_position})
	decorations.append({"type": "fields", "pos": Vector2(3700, 2600)})
	decorations.append({"type": "family_garden", "pos": Vector2(3160, 1500)})

func _site(id: String, title: String, center: Vector2, size: Vector2, profile: String, roof_color: String) -> void:
	var r := Rect2(center - size / 2, size)
	var building := {"id": zone_id + "_" + id, "rect": r, "label": title, "color": roof_color, "profile": profile}
	buildings.append(building)
	locations.append({"name": title, "label": title, "pos": center})
	# Current surface charts already include the surveyed doorway walks.
	if zone_id not in RAID_ZONES or raid_layout_version < EastAnnex.VERSION:
		# Every doorway has its own footpath into the main road network.
		var door := Vector2(center.x, r.end.y + 30)
		var nearest := door
		var distance := INF
		for line in road_points:
			for i in range(line.size() - 1):
				var point := Geometry2D.get_closest_point_to_segment(door, line[i], line[i + 1])
				if point.distance_squared_to(door) < distance:
					distance = point.distance_squared_to(door)
					nearest = point
		if distance > 16:
			road_points.append(PackedVector2Array([door, nearest]))
	_populate_building(id, r, profile)

func _populate_building(id: String, r: Rect2, profile: String) -> void:
	var spots := [r.position + Vector2(48, 50), Vector2(r.end.x - 48, r.position.y + 50), r.position + Vector2(48, r.size.y - 55), r.end - Vector2(48, 55)]
	match profile:
		"instrument":
			# The narrow survey towers have space for a meter and its spares.
			_add_object(id+"_meter", "crate", spots[0], "仪表抽屉", "tech", [["electronics",4]], "electronics")
			_add_object(id+"_spares", "crate", spots[1], "备件匣", "tools", [["scrap",6]], "tools")
		"police":
			_add_object(id + "_locker", "crate", spots[0], "警用武器柜", "police", [["glock17", 1, 1], ["ammo_9mm", 34], ["bandage", 2]], "weapons")
			var weapon := "remington870" if zone_id == "island" else "m4a1"
			var ammo := "ammo_12g" if zone_id == "island" else "ammo_556"
			_add_object(id + "_armory", "crate", spots[1], "警械保管柜", "police", [[weapon, 1, 1 if zone_id == "island" else 2], [ammo, 18 if zone_id == "island" else 60]], "weapons")
			_add_object(id + "_gear", "crate", spots[2], "防护装备架", "police", [["vest", 1], ["helmet", 1], ["red_dot", 1], ["extended_mag", 1], ["military_pack", 1]], "locker")
			_add_object(id + "_desk", "crate", spots[3], "警员办公桌", "house", [["bandage", 2]], "cabinet")
		"medical":
			_add_object(id + "_medicine", "crate", spots[0], "急救药品柜", "medical", [["medkit", 2], ["bandage", 6]], "medical")
			_add_object(id + "_cabinet", "crate", spots[1], "护理用品柜", "medical", [["cloth", 8], ["bandage", 4]], "medical")
			_add_object(id + "_staff", "crate", spots[2], "医护值班室药柜", "relief", [["bandage", 2]], "fridge")
			_add_object(id + "_bed", "bed", spots[3], "清洁病床")
		"relief", "farm", "fishing":
			_add_object(id + "_shelf", "crate", spots[0], "民用补给架", "relief", [["bandage", 2]], "relief_shelf")
			_add_object(id + "_fridge", "crate", spots[1], "冷藏药品柜", "relief", [["bandage", 2]], "fridge")
			_add_object(id + "_produce", "crate", spots[2], "随身物资筐", "relief", [["bandage", 2]], "produce")
			if profile == "fishing":
				_add_object(id + "_fishing", "crate", spots[3], "渔具储物柜", "tools", [["knife", 1], ["cloth", 5], ["scrap", 4], ["hiking_pack", 1]], "tools")
			else:
				_add_object(id + "_dry", "crate", spots[3], "备用器材柜", "relief", [["jerky", 2], ["hiking_pack", 1]], "relief_shelf")
		"tools":
			_add_object(id + "_tools", "crate", spots[0], "工具挂架", "tools", [["axe", 1], ["crowbar", 1], ["scrap", 12]], "tools")
			_add_object(id + "_parts", "crate", spots[1], "机械零件柜", "tools", [["repair_kit", 1], ["scrap", 12], ["electronics", 3], ["cloth", 4]], "tools")
			_add_object(id + "_wood", "crate", spots[2], "木料储备架", "tools", [["wood", 18], ["stone", 8], ["cloth", 5]], "supply")
			_add_object(id + "_bench", "workbench", spots[3], "车间工作台")
		"tech":
			_add_object(id + "_electronics", "crate", spots[0], "电子元件抽屉", "tech", [["electronics", 8], ["scrap", 6], ["plugin_damage", 1]], "electronics")
			_add_object(id + "_optics", "crate", spots[1], "光学维修箱", "tech", [["red_dot", 1], ["scope_4x", 1], ["plugin_reload", 1]], "electronics")
			_add_object(id + "_storage", "crate", spots[2], "维修库存", "tech", [["electronics", 5], ["scrap", 8], ["cloth", 3]], "tools")
			_add_object(id + "_bench", "workbench", spots[3], "电子维修台")
		"fuel":
			_add_object(id + "_fuel", "crate", spots[0], "燃油储备桶", "fuel", [["fuel", 4], ["scrap", 6]], "fuel")
			_add_object(id + "_engine", "crate", spots[1], "发动机维修箱", "tools", [["repair_kit", 1], ["electronics", 4], ["scrap", 10]], "tools")
			_add_object(id + "_provisions", "crate", spots[2], "港务随身物资", "relief", [["bandage", 2]], "relief_shelf")
			_add_object(id + "_bench", "workbench", spots[3], "船机工作台")
		"shelter":
			_add_object(id + "_relief", "crate", spots[0], "救济物资架", "relief", [["bandage", 2]], "relief_shelf")
			_add_object(id + "_firstaid", "crate", spots[1], "避难站药箱", "medical", [["medkit", 1], ["bandage", 5]], "medical")
			_add_object(id + "_blankets", "crate", spots[2], "被服储备柜", "house", [["cloth", 12], ["jacket", 1], ["hiking_pack", 1]], "wardrobe")
			_add_object(id + "_bed", "bed", spots[3], "避难所床铺")
		_: # Homes hold clothes, medical supplies and household tools.
			_add_object(id + "_kitchen", "crate", spots[0], "民用储物柜", "house", [["bandage", 2]], "fridge")
			_add_object(id + "_wardrobe", "crate", spots[1], "卧室衣柜", "house", [["cloth", 7], ["jacket", 1], ["cap", 1], ["light_pack", 1]], "wardrobe")
			_add_object(id + "_cupboard", "crate", spots[2], "客厅储物柜", "house", [["tea", 2], ["bandage", 2], ["scrap", 3]], "cabinet")
			_add_object(id + "_bed", "bed", spots[3], "旧木床")

func _add_object(id: String, type: String, pos: Vector2, object_name: String, loot: String = "", items: Array = [], appearance: String = "supply") -> void:
	var uid := id if id.begins_with(zone_id + "_") else zone_id + "_" + id
	var data := {"id": uid, "type": type, "pos": pos, "name": object_name, "looted": false, "loot": loot, "loot_table": loot, "loot_kind": loot, "items": items, "appearance": appearance}
	if type=="crate" and zone_id not in RAID_ZONES:
		data.name=RaidContainerArt.display_name(data,"harbor" if uid=="training_supply" else zone_id)
	objects.append(data)
	_object_lookup[uid] = data
	if type in ["tree", "rock"]:
		var cell := Vector2i(pos / 128)
		if not _resource_cells.has(cell): _resource_cells[cell] = []
		_resource_cells[cell].append(data)
		# Same nine-cell neighborhood as the original query, indexed once instead of rebuilt per LOS sample.
		for y in range(-1,2):
			for x in range(-1,2):
				var query_cell:=cell+Vector2i(x,y)
				if not _resource_query_cells.has(query_cell):_resource_query_cells[query_cell]=[]
				_resource_query_cells[query_cell].append(data)

func get_object(id: String) -> Dictionary:
	return _object_lookup.get(id, {})

func add_loot_bag(id: String,pos: Vector2,contents: Array,_legacy_title: String="") -> Dictionary:
	if _object_lookup.has(id):return _object_lookup[id]
	var bag={"id":id,"type":"crate","pos":pos,"name":RaidContainerArt.BAG_NAME,"looted":false,"loot":"enemy","loot_table":"enemy","loot_kind":"enemy","items":[],"contents":contents.duplicate(true),"appearance":"loot_bag","dynamic_loot":true,"searched":false}
	objects.append(bag);_object_lookup[id]=bag;queue_redraw()
	return bag

func _index_buildings() -> void:
	for b in buildings:
		var footprint:Rect2=b.rect
		b.collision_walls=[Rect2(footprint.position,Vector2(footprint.size.x,12)),Rect2(footprint.position,Vector2(12,footprint.size.y)),Rect2(footprint.position+Vector2(footprint.size.x-12,0),Vector2(12,footprint.size.y)),Rect2(footprint.position+Vector2(0,footprint.size.y-12),Vector2(footprint.size.x/2-40,12)),Rect2(footprint.position+Vector2(footprint.size.x/2+40,footprint.size.y-12),Vector2(footprint.size.x/2-40,12))]
		if b.get("through_door", false):
			b.collision_walls[0] = Rect2(footprint.position, Vector2(footprint.size.x / 2 - 45, 12))
			b.collision_walls.append(Rect2(footprint.position + Vector2(footprint.size.x / 2 + 45, 0), Vector2(footprint.size.x / 2 - 45, 12)))
		var r: Rect2 = b.rect.grow(40)
		for y in range(int(r.position.y / 128), int(r.end.y / 128) + 1):
			for x in range(int(r.position.x / 128), int(r.end.x / 128) + 1):
				var cell := Vector2i(x, y)
				if not _building_cells.has(cell): _building_cells[cell] = []
				_building_cells[cell].append(b)
	for cover in raid_cover:
		var bounds:Rect2=cover.grow(40)
		for y in range(int(bounds.position.y/128),int(bounds.end.y/128)+1):
			for x in range(int(bounds.position.x/128),int(bounds.end.x/128)+1):
				var cell:=Vector2i(x,y)
				if not _cover_cells.has(cell):_cover_cells[cell]=[]
				_cover_cells[cell].append(cover)

func _scatter_resources() -> void:
	if zone_id in ["base","training","dungeon"]: return
	var tree_target: int = {"island": 420, "city": 150, "hometown": 230, "dam": 160, "lab": 80, "harbor": 55,"hell":35,"heaven":65}[zone_id]
	for i in range(tree_target * 5):
		if trees.size() >= tree_target: break
		var p := Vector2(_rng.randf_range(240, world_size.x - 240), _rng.randf_range(240, world_size.y - 240)).snapped(Vector2(4, 4))
		if _land_depth(p) < 0.88 and not _near_site(p, 65) and not _near_road(p, 95 if zone_id in ["city", "lab", "harbor"] else 54):
			var uid := zone_id + "_tree_%d" % trees.size()
			trees.append({"pos": p, "variant": 1 if zone_id in ["city", "lab", "harbor"] else _rng.randi_range(0, 2), "scale": _rng.randf_range(0.8, 1.05) if zone_id in ["city", "lab", "harbor"] else _rng.randf_range(0.9, 1.35), "id": uid})
			_add_object(uid, "tree", p, "树木 · 采集木材")
	for i in range(160 if zone_id == "island" else 60):
		var p := Vector2(_rng.randf_range(240, world_size.x - 240), _rng.randf_range(240, world_size.y - 240)).snapped(Vector2(4, 4))
		if _land_depth(p) < 0.9 and not _near_site(p, 85) and not _near_road(p, 95 if zone_id in ["city", "lab", "harbor"] else 45):
			var uid := zone_id + "_rock_%d" % stones.size()
			stones.append({"pos": p, "variant": _rng.randi_range(0, 2), "id": uid})
			_add_object(uid, "rock", p, "石堆 · 采集石料")
	for i in range(1200 if zone_id == "island" else 550):
		var p := Vector2(_rng.randf_range(140, world_size.x - 140), _rng.randf_range(140, world_size.y - 140)).snapped(Vector2(4, 4))
		if _land_depth(p) < 0.93 and not _near_site(p, 30) and not _near_road(p, 90 if zone_id in ["city", "lab", "harbor"] else 28):
			shrubs.append({"pos": p, "kind": _rng.randi_range(0, 5)})

func _coast(angle: float) -> float:
	return 1.0 + sin(angle * 3.0) * 0.055 + cos(angle * 5.0) * 0.035 + sin(angle * 8.0) * 0.018

func field_camera_rect() -> Rect2:
	var map := Rect2(Vector2.ZERO, world_size)
	# Stop at the land border on rectangular maps. The training quay and
	# island include coastal water all the way to the edge of the artwork.
	if zone_id in RAID_ZONES or zone_id in ["base", "city", "hometown"]:
		return map.grow(-LAND_MARGIN)
	return map

func _land_depth(p: Vector2, over_water: bool = false) -> float:
	if zone_id=="training":return 0.8 if TrainingYard.QUAY.grow(-10).has_point(p) else 2.0
	if zone_id=="dungeon":
		for r in dungeon_rooms+dungeon_corridors:
			if r.has_point(p):return 0.8
		return 2.0
	if not over_water and zone_id in RAID_ZONES:
		if not annex_terrain.is_empty() and EastAnnex.over_gap(annex_terrain,p):
			return 2.0
		for water in raid_water:
			if water.has_point(p):
				var on_bridge := false
				for bridge in raid_bridges:
					if bridge.has_point(p):
						if bridge == raid_deck_bounds and not Geometry2D.is_point_in_polygon(p,raid_deck_outline):
							continue
						on_bridge = true
						break
				if not on_bridge and not Jobs.bridge(contract_job).has_point(p): return 2.0
	if not over_water and zone_id == "city" and Rect2(128, 4020, 490, 450).has_point(p):
		return 2.0
	if zone_id != "island":
		var edge := minf(minf(p.x, p.y), minf(world_size.x - p.x, world_size.y - p.y)) - LAND_MARGIN
		return 0.8 if edge > 0 else 2.0
	var v := (p - land_center) / land_radii
	return v.length() / _coast(v.angle())

func _near_site(p: Vector2, margin: float) -> bool:
	if raid_layout_version >= EastAnnex.VERSION and zone_id == "dam":
		# The starter route crosses the edge of a patrol road. Keep scenery from
		# pinning the player on the way to the valve, or over its retrieval step.
		var valve: Vector2 = Jobs.FILES.dam.start[1]
		var wheel: Vector2 = Jobs.FILES.dam.finish[1]
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,spawn_position,valve)) < 40.0+margin:
			return true
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,valve,wheel)) < 40.0+margin:
			return true
	for bridge in raid_bridges:
		if bridge.grow(margin + 15).has_point(p): return true
	for cover in raid_cover:
		if cover.grow(margin).has_point(p): return true
	for hazard in raid_hazards:
		if p.distance_to(hazard.pos) < float(hazard.radius) + margin: return true
	if raid_layout_version >= 2 and zone_id in RAID_ZONES:
		for landmark: Dictionary in decorations:
			if landmark.type in ["towers","star","sluice","crane"]:
				var landmark_rect := Rect2(landmark.pos - landmark.size*.5, landmark.size)
				if landmark_rect.grow(margin*.25).has_point(p):
					return true
		for exit_point: Vector2 in AtlasLayout.REGIONS[zone_id].exits:
			if p.distance_squared_to(exit_point) < (145.0 + margin) * (145.0 + margin):
				return true
	if zone_id == "hometown" and p.distance_to(Vector2(3160, 1490)) < 300.0:
		return true
	if p.distance_to(camp_position) < 190.0 + margin:
		return true
	if dock_rect.has_area() and dock_rect.grow(margin + 50).has_point(p):
		return true
	for o in objects:
		if o.type not in ["tree", "rock", "crate"] and p.distance_to(o.pos) < maxf(160.0, margin + 65):
			return true
	for b in buildings:
		if b.rect.grow(margin).has_point(p): return true
	return false

func _near_road(p: Vector2, distance: float) -> bool:
	for line in road_points:
		for i in range(line.size() - 1):
			if Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p) < distance: return true
	return false

func _make_spawns() -> void:
	if zone_id in ["base","training","dungeon"]: return
	if zone_id in RAID_ZONES:
		_make_raid_spawns()
		return
	var counter := 0
	for b in buildings:
		if b.get("profile", "") == "family": continue
		var r: Rect2 = b.rect
		var center := r.get_center()
		var count := 3 if zone_id == "island" else (5 if zone_id == "city" else 3)
		if b.profile in ["police", "medical", "relief"]: count += 1
		for i in range(count):
			var point := center + Vector2(cos(TAU * i / count) * (r.size.x * 0.5 + 90), sin(TAU * i / count) * (r.size.y * 0.5 + 90))
			if point.distance_to(spawn_position) < 380: continue
			var kind := "spitter" if counter % 7 == 3 else ("runner" if counter % 8 == 6 else "zombie")
			_spawns.append({"pos": _clear_spawn(point), "kind": kind})
			counter += 1
	if zone_id == "island":
		_spawns.append({"pos": _clear_spawn(Vector2(4560, 2300)), "kind": "boss"})

func _clear_spawn(p: Vector2) -> Vector2:
	if is_walkable(p, 16): return p
	for ring in range(1, 20):
		for direction in range(12):
			var candidate := p + Vector2.from_angle(TAU * direction / 12.0) * ring * 16.0
			if is_walkable(candidate, 16): return candidate
	return spawn_position + Vector2(350, 0)

func get_spawn_points() -> Array:
	return _spawns.duplicate(true)

func sync_boss_markers(enemies:Array)->void:
	map_revision += 1
	var unused:Array=locations.filter(func(p):return p.get("label","")=="BOSS")
	for enemy in enemies:
		if enemy.get("kind","")!="boss":continue
		var home:Vector2=enemy.get("home",enemy.pos)
		var marker:Dictionary={};var best:float=INF
		for candidate in unused:
			var distance:float=candidate.pos.distance_squared_to(home)
			if candidate.get("id","")==enemy.get("id",""):marker=candidate;break
			if distance<best:best=distance;marker=candidate
		if marker.is_empty():continue
		unused.erase(marker);marker.variant=enemy.get("boss_variant","");marker.name=RaidCatalog.boss_profile(str(marker.variant)).name;marker.pos=home

func get_map_data() -> Dictionary:
	var pois:Array=locations.duplicate(true)
	var checkpoint := EastAnnex.next_object(self)
	if not checkpoint.is_empty():
		pois.append({"id":checkpoint.id,"label":"CONTRACT","name":checkpoint.name,"pos":checkpoint.pos})
	for key:String in Jobs.available(contract_job):
		var marker:=get_object(zone_id+"_job_"+key)
		if not marker.is_empty():pois.append({"id":marker.id,"label":"CONTRACT","name":marker.name,"pos":marker.pos})
	if zone_id in RAID_ZONES:
		pois=pois.filter(func(p):return p.get("label","")!="EXTRACTION")
		for point in get_extraction_points(raid_tier):pois.append({"id":point.id,"name":point.name,"label":"EXTRACTION","pos":point.pos})
	return {"landmarks": decorations if zone_id in RAID_ZONES and raid_layout_version >= 2 else [], "pois": pois, "island": island_polygon, "polygon": island_polygon, "size": world_size, "name": zone_name, "zone": zone_id, "roads": road_points,"rooms":dungeon_rooms,"corridors":dungeon_corridors,"extractions":get_extraction_points(raid_tier)}

func get_extraction_points(tier:String)->Array:
	return _extraction_points.slice(0,3 if tier=="normal" else (2 if tier=="confidential" else 1)).duplicate(true)

func _extraction_room_clear(p:Vector2)->bool:
	if not is_walkable(p,18,false):return false
	for y in range(-72,73,24):
		for x in range(-72,73,24):
			var offset:=Vector2(x,y)
			if offset.length_squared()<=84*84 and not is_walkable(p+offset,18,false):return false
	for i in range(16):
		if not is_walkable(p+Vector2.from_angle(TAU*i/16)*96,18,false):return false
	for hazard in raid_hazards:
		if p.distance_to(hazard.pos)<float(hazard.radius)+125:return false
	return true

func _extraction_view_clear(p:Vector2)->bool:
	for tree in trees:
		if tree.pos.distance_squared_to(p)<160*160:return false
	return true

func _make_extraction_points()->void:
	var primary:Dictionary=get_object(zone_id+"_extract")
	if primary.is_empty():return
	if raid_layout_version >= 2:
		var chart: Dictionary = AtlasLayout.REGIONS[zone_id]
		for i in range(chart.exits.size()):
			var exit_id := zone_id + "_extract" + ("" if i == 0 else "_%d" % (i + 1))
			_extraction_points.append({"id":exit_id, "name":chart.exit_names[i], "pos":chart.exits[i]})
		return
	_extraction_points.append({"id":zone_id+"_extract","name":"东线撤离集结区","pos":primary.pos+Vector2(0,48)})
	var candidates:Array={
		"dam":[Vector2(650,1050),Vector2(1050,2900)],
		"lab":[Vector2(660,650),Vector2(4100,3210)],
		"harbor":[Vector2(800,1050),Vector2(4670,3850)],
		"hell":[Vector2(950,700),Vector2(1200,3900)],
		"heaven":[Vector2(850,750),Vector2(1500,4450)]
	}.get(zone_id,[])
	for index in range(candidates.size()):
		var found:bool=false
		for radius in range(0,31):
			for direction in range(1 if radius==0 else 24):
				var p:Vector2=candidates[index]+Vector2.from_angle(TAU*direction/24)*radius*40
				if not _extraction_room_clear(p) or not _extraction_view_clear(p):continue
				var separated:bool=true
				for other in _extraction_points:
					if p.distance_to(other.pos)<800:separated=false;break
				if not separated:continue
				_extraction_points.append({"id":zone_id+"_extract_"+str(index+2),"name":"西线应急撤离区" if index==0 else "南线备用撤离区","pos":p})
				found=true;break
			if found:break

func set_player_position(p: Vector2) -> void:
	var moved := p != player_position
	player_position = p
	if moved and not _raid_roof_layers.is_empty():
		_update_raid_roofs()
	var structures_changed := structures.size() != _last_structure_count
	if p.distance_squared_to(_last_redraw_position) > 144.0 or structures_changed:
		_last_redraw_position = p
		_last_structure_count = structures.size()
		if is_instance_valid(_canopy):
			_canopy.queue_redraw()
		# Raid objects are already refreshed from camera bounds in _process.
		if zone_id not in RAID_ZONES or structures_changed:
			queue_redraw()

func _process(delta: float) -> void:
	_advance_raid_roof_fade(delta)
	_time += delta
	if _time >= 0.20:
		_time = 0.0
		queue_redraw()
		if zone_id in RAID_ZONES:
			var has_focus := not combat_visual_focus.is_empty()
			if has_focus or _raid_canopy_had_focus:
				_canopy.queue_redraw()
				_refresh_combat_occlusion()
			_raid_canopy_had_focus = has_focus
	var bounds := _view_bounds()
	if zone_id in RAID_ZONES:
		# Canopy draw bounds already have overscan for camera movement and zoom.
		# Update both world lists only after the view shifts enough to use it.
		if (_last_camera_bounds.position.distance_squared_to(bounds.position) > 24.0 * 24.0
				or _last_camera_bounds.size.distance_squared_to(bounds.size) > 24.0 * 24.0):
			_last_camera_bounds = bounds
			_canopy.queue_redraw()
			queue_redraw()
		return
	if bounds != _last_camera_bounds:
		_last_camera_bounds = bounds
		if is_instance_valid(_canopy): _canopy.queue_redraw()

func mark_looted(id: String) -> void:
	if _object_lookup.has(id): _object_lookup[id].looted = true
	queue_redraw()
	if is_instance_valid(_canopy): _canopy.queue_redraw()

func interaction_at(p: Vector2, max_dist: float = 80.0, allowed: Callable = Callable()) -> Dictionary:
	var result: Dictionary = {}
	var closest := max_dist
	for o in objects:
		if o.type=="field_job" and o.step not in Jobs.available(contract_job):continue
		if zone_id in RAID_ZONES and o.type in ["tree","rock","bed","workbench","campfire"]:continue
		if o.looted and o.type in ["tree", "rock"]:
			continue
		var d: float = p.distance_to(o.pos)
		if d <= closest and (not allowed.is_valid() or allowed.call(o)):
			closest = d
			result = o
	for i in range(structures.size()):
		var s: Dictionary = structures[i]
		if s.get("type", "") in ["workbench", "campfire", "bed", "chest", "water_collector", "raincatcher", "door"]:
			var d: float = p.distance_to(s.pos)
			if d <= closest:
				var candidate := {"id": "built_%d" % i, "type": s.type, "pos": s.pos, "name": _structure_name(s.type), "looted": false, "built": true, "index": i}
				if allowed.is_valid() and not allowed.call(candidate):continue
				closest = d
				result = candidate
	return result

func is_walkable(p: Vector2, radius: float = 12.0, include_structures: bool = true) -> bool:
	return _terrain_clear(p,radius,include_structures,false)

func is_projectile_clear(p: Vector2, radius: float = 2.0) -> bool:
	return _terrain_clear(p,radius,true,true)

func _terrain_clear(p: Vector2, radius: float, include_structures: bool, over_water: bool) -> bool:
	if not forge_room.is_empty() and not ForgeRooms.walkable(p,radius,forge_room):return false
	if zone_id=="dungeon":
		for corner in [Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(-radius,radius),Vector2(radius,radius)]:
			if _land_depth(p+corner)>0.975:return false
	var on_dock := dock_rect.has_area() and dock_rect.size.x > radius * 2 and dock_rect.size.y > radius * 2 and dock_rect.grow(-radius).has_point(p)
	if not on_dock and _land_depth(p,over_water) > 0.975:
		return false
	if not contract_job.is_empty() and zone_id=="harbor" and Jobs.cover_bounds(contract_job).grow(radius).has_point(p):return false
	var cell:=Vector2i(p/128)
	for cover in (_cover_cells.get(cell,[]) if radius<=40 else raid_cover):
		if cover.grow(radius).has_point(p): return false
	for b in _building_cells.get(cell, []):
		var r: Rect2 = b.rect
		if not r.grow(radius).has_point(p):
			continue
		for wall in b.collision_walls:
			if wall.grow(radius).has_point(p):
				return false
	for o in _resource_query_cells.get(cell,[]):
		var reach:float=radius+(10.0 if o.type=="tree" else 14.0)
		if not o.looted and p.distance_squared_to(o.pos)<reach*reach:return false
	if not include_structures:
		return true
	for s in structures:
		var st: String = s.get("type", "")
		if st in ["workbench", "chest", "raincatcher"]:
			var furniture_size := Vector2(40, 32)
			if int(s.get("rotation", 0)) % 2 == 1:
				furniture_size = Vector2(32, 40)
			if Rect2(s.pos - furniture_size / 2, furniture_size).grow(radius).has_point(p):
				return false
		if st in ["wall", "wood_wall", "stone_wall", "window", "door"]:
			if st == "door" and s.get("opened", false):
				continue
			var wall_size := Vector2(48, 12)
			var rot: float = float(s.get("rotation", 0)) * PI / 2.0
			if abs(sin(rot)) > 0.5:
				wall_size = Vector2(12, 48)
			if Rect2(s.pos - wall_size / 2, wall_size).grow(radius).has_point(p):
				return false
	return true

func _make_terrain() -> void:
	if zone_id in ["base","training","dungeon"] or zone_id in RAID_ZONES:
		terrain_texture = null
		return
	if _terrain_cache.has(zone_id):
		terrain_texture = _terrain_cache[zone_id]
		return
	var size := Vector2i(world_size / PIXEL)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 417
	noise.frequency = 0.012
	var grass_colors: Array[Color] = [Color("405849"), Color("435c49"), Color("465e4b"), Color("3e5645"), Color("49614c"), Color("435a47")]
	var sand_colors: Array[Color] = [Color("a19972"), Color("aaa17b"), Color("b2a881"), Color("99936f")]
	for y in range(size.y):
		for x in range(size.x):
			var p := Vector2(x * PIXEL, y * PIXEL)
			var depth := _land_depth(p)
			var color := SEA
			var hash_value: int = posmod(x * 127 + y * 331 + (x * y * 13), 97)
			if depth > 1.05:
				color = Color("1c4149") if hash_value > 86 else SEA
				if hash_value > 93 and y % 19 == 0:
					color = Color("2d5358")
			elif depth > 1.015:
				color = Color("285760") if hash_value < 70 else Color("315f63")
			elif depth > 0.998:
				color = Color("6d9290") if hash_value < 45 else Color("396c70")
			elif depth > 0.953:
				color = sand_colors[hash_value % sand_colors.size()]
			elif depth > 0.93:
				color = Color("818466") if hash_value < 40 else Color("6d7956")
			else:
				var n: float = noise.get_noise_2d(p.x, p.y)
				color = grass_colors[hash_value % grass_colors.size()]
				if n > 0.25:
					color = color.darkened(0.1)
				elif n < -0.28:
					color = color.lightened(0.045)
			if zone_id == "city" and depth < 1.0:
				color = Color("737c77") if hash_value < 76 else Color("6e7772")
			elif zone_id == "lab" and depth < 1.0:
				color = Color("697b7c") if hash_value < 76 else Color("637576")
			elif zone_id == "hell" and depth < 1.0:
				color=Color("514943") if hash_value<76 else Color("493e39")
			elif zone_id == "heaven" and depth < 1.0:
				color=Color("a1aaa3") if hash_value<76 else Color("98a39e")
			elif zone_id == "harbor" and depth < 1.0:
				color = Color("78796b") if hash_value < 76 else Color("727466")
			img.set_pixel(x, y, color)
	terrain_texture = ImageTexture.create_from_image(img)
	_terrain_cache[zone_id] = terrain_texture

func draw_terrain(canvas: Node2D) -> void:
	if not forge_room.is_empty():
		ForgeRooms.paint_ground(canvas,forge_room)
		return
	if zone_id=="training":_draw_training(canvas);return
	if zone_id=="dungeon":_draw_dungeon(canvas);return
	if zone_id in RAID_ZONES:
		_draw_raid_terrain(canvas)
		return
	if zone_id == "base":
		canvas.draw_rect(Rect2(Vector2.ZERO, world_size), Color("172e34"))
		Art30.ground(canvas,self)
		for i in range(120):
			canvas.draw_rect(Rect2(120 + (i * 127) % 1370, 110 + (i * 179) % 980, 7, 3), Color("1e373a"))
		canvas.draw_rect(Rect2(235, 180, 1130, 810), Color("0f252c"))
		canvas.draw_rect(Rect2(744, 950, 112, 145), Color("4c5d59"))
		for y in range(975, 1090, 12): canvas.draw_rect(Rect2(748, y, 104, 3), Color("6e7b6d"))
		return
	if terrain_texture:
		canvas.draw_texture_rect(terrain_texture, Rect2(Vector2.ZERO, world_size), false)
	if zone_id == "city":
		# Concrete slabs, pocket parks, drainage covers and cracked parking aprons.
		for x in range(160, int(world_size.x - 128), 128):
			canvas.draw_line(Vector2(x, 128), Vector2(x, world_size.y - 128), Color("6e7369"), 1)
		for y in range(160, int(world_size.y - 128), 128):
			canvas.draw_line(Vector2(128, y), Vector2(world_size.x - 128, y), Color("6e7369"), 1)
		for park in [Rect2(3420, 2010, 850, 780), Rect2(1450, 3020, 260, 600), Rect2(2230, 1250, 580, 520)]:
			canvas.draw_rect(park.grow(12), Color("939585"))
			canvas.draw_rect(park, Color("596c4d"))
		for i in range(70):
			var p := Vector2(280 + (i * 673) % 5000, 280 + (i * 467) % 3900)
			canvas.draw_line(p, p + Vector2(13, 8), Color("5c665d"), 2)
			canvas.draw_line(p + Vector2(13, 8), p + Vector2(17, 17), Color("5c665d"), 2)
	# Dense urban blocks have paved courtyards; rural zones have worn dirt entries.
	for b in buildings:
		var r: Rect2 = b.rect
		canvas.draw_rect(r.grow(28), Color("676e61") if zone_id == "city" else Color("737657"))
		if zone_id == "city":
			for x in range(int(r.position.x - 16), int(r.end.x + 16), 48):
				canvas.draw_line(Vector2(x, r.end.y + 14), Vector2(x + 22, r.end.y + 14), Color("a8a58a"), 2)
	for line in road_points:
		var short_path: bool = line.size() == 2 and line[0].distance_to(line[1]) < 650
		var wide: float = 124 if zone_id == "city" and not short_path else 54
		canvas.draw_polyline(line, Color("868d7e") if zone_id == "city" else Color("57634c"), wide + 28, false)
		canvas.draw_polyline(line, Color("454f4d") if zone_id == "city" else Color("85836a"), wide, false)
		canvas.draw_polyline(line, Color("505956") if zone_id == "city" else Color("969078"), wide - 12, false)
		for k in range(line.size() - 1):
			var distance: float = line[k].distance_to(line[k + 1])
			var dir: Vector2 = line[k].direction_to(line[k + 1])
			for j in range(int(distance / (72 if zone_id == "city" else 47))):
				var p: Vector2 = line[k].lerp(line[k + 1], j * (72.0 if zone_id == "city" else 47.0) / distance).snapped(Vector2(4, 4))
				if zone_id == "city" and not short_path:
					canvas.draw_line(p - dir * 12, p + dir * 12, Color("b5ac7d"), 3)
				else:
					canvas.draw_rect(Rect2(p + Vector2(12, 8), Vector2(8, 4)), Color("aaa088"))
					canvas.draw_rect(Rect2(p - Vector2(12, 9), Vector2(4, 4)), Color("777a63"))
	if zone_id == "city":
		for road_x in [900, 2100, 3300, 4500]:
			for y in range(520, 4200, 340):
				var p := Vector2(road_x + 82, y)
				canvas.draw_rect(Rect2(p + Vector2(-2, -25), Vector2(5, 30)), Color("48594f"))
				canvas.draw_rect(Rect2(p + Vector2(-8, -30), Vector2(20, 8)), Color("bab698"))
				canvas.draw_rect(Rect2(p + Vector2(11, 17), Vector2(18, 20)), Color("4d695f"))
				canvas.draw_rect(Rect2(p + Vector2(10, 15), Vector2(20, 5)), Color("81917b"))
				canvas.draw_rect(Rect2(p + Vector2(-6, 65), Vector2(48, 15)), Color("766c52"))
				canvas.draw_rect(Rect2(p + Vector2(-6, 60), Vector2(48, 4)), Color("a0916d"))
				canvas.draw_rect(Rect2(p + Vector2(-6, 69), Vector2(48, 3)), Color("b0a17d"))
				canvas.draw_rect(Rect2(p + Vector2(-6, 75), Vector2(48, 3)), Color("9e906c"))
				canvas.draw_rect(Rect2(p + Vector2(-20, 123), Vector2(17, 15)), Color("58655e"))
				for slit in range(4): canvas.draw_rect(Rect2(p + Vector2(-18 + slit * 4, 125), Vector2(2, 11)), Color("354b43"))
		for i in range(14):
			var p := Vector2(650 + (i % 4) * 1200, 1000 + (i / 4) * 940)
			_draw_car(canvas, p, Color("827056") if i % 2 == 0 else Color("6a7c79"), 0)
			for slot in range(3):
				canvas.draw_line(p + Vector2(-32 + slot * 42, -60), p + Vector2(-32 + slot * 42, 58), Color("b7b29b"), 2)
	for shrub in shrubs:
		_draw_ground_prop(canvas, shrub.pos, shrub.kind)
	if zone_id == "island":
		canvas.draw_set_transform(camp_position - Vector2(670, 1820))
		_draw_camp(canvas)
		canvas.draw_set_transform(Vector2.ZERO)
		_draw_jetty(canvas, dock_rect)
	elif zone_id == "city":
		canvas.draw_rect(Rect2(128, 4020, 490, 450), Color("244a50"))
		_draw_jetty(canvas, Rect2(520, 4034, 230, 76))
		for x in [900, 2100, 3300, 4500]:
			for y in [850, 1900, 2950, 3950]:
				for mark in range(7):
					canvas.draw_rect(Rect2(x - 55 + mark * 18, y - 90, 9, 30), Color("b1b3a0"))
				canvas.draw_rect(Rect2(x + 81, y - 87, 8, 44), Color("32413c"))
				canvas.draw_rect(Rect2(x + 81, y - 89, 8, 12), Color("9a594c"))
	# Small exterior props communicate each building's function before entering it.
	for i in range(buildings.size()):
		var b: Dictionary = buildings[i]
		var r: Rect2 = b.rect
		var p := Vector2(r.position.x + 22, r.end.y + 48)
		_draw_sign(canvas, p + Vector2(30, 4), b.label)
		if b.profile in ["police", "medical", "fuel", "tools"]:
			_draw_car(canvas, Vector2(r.end.x + 61, r.end.y - 30), Color("586e77") if b.profile == "police" else Color("a8aaa0"), 1 if b.profile == "medical" else 0)
		if b.profile in ["relief", "farm", "fishing"]:
			for box in range(3):
				canvas.draw_rect(Rect2(r.position.x + box * 27, r.end.y + 24, 22, 20), Color("8c7850"))
				canvas.draw_rect(Rect2(r.position.x + 3 + box * 27, r.end.y + 25, 16, 8), Color("a99760"))
		if b.profile == "family":
			for pot in [-1, 1]:
				var v := Vector2(r.get_center().x + pot * 60, r.end.y + 18)
				canvas.draw_rect(Rect2(v - Vector2(9, 6), Vector2(18, 18)), Color("a77958"))
				canvas.draw_rect(Rect2(v - Vector2(7, 13), Vector2(14, 13)), Color("748a58"))
				canvas.draw_rect(Rect2(v - Vector2(3, 18), Vector2(6, 7)), Color("d7ba88"))
	for detail in decorations:
		if detail.type == "fields":
			for row in range(9):
				canvas.draw_rect(Rect2(detail.pos + Vector2(-80, row * 20 - 90), Vector2(200, 13)), Color("71664b"))
				for plant in range(10):
					canvas.draw_rect(Rect2(detail.pos + Vector2(-75 + plant * 20, row * 20 - 93), Vector2(8, 9)), Color("7c8b53"))
		elif detail.type == "checkpoint":
			canvas.draw_rect(Rect2(detail.pos - Vector2(85, 12), Vector2(170, 24)), Color("666b59"))
			for i in range(8):
				canvas.draw_rect(Rect2(detail.pos + Vector2(-76 + i * 22, -9), Vector2(12, 18)), Color("c6b273"))

	_draw_environment_details(canvas)

func _draw_jetty(canvas: Node2D, r: Rect2) -> void:
	canvas.draw_rect(Rect2(r.position + Vector2(8, 12), r.size), Color(0.03, 0.09, 0.10, 0.4))
	canvas.draw_rect(r, Color("514b3b"))
	for x in range(int(r.position.x), int(r.end.x), 12):
		canvas.draw_rect(Rect2(x, r.position.y, 10, r.size.y), Color("978563") if x % 24 == 0 else Color("877859"))
		canvas.draw_rect(Rect2(x + 3, r.position.y + 12, 2, 2), Color("4a493d"))
	for x in range(int(r.position.x + 10), int(r.end.x), 84):
		for y in [r.position.y, r.end.y]:
			canvas.draw_rect(Rect2(x - 5, y - 4, 12, 18), Color("514739"))
			canvas.draw_rect(Rect2(x - 5, y - 8, 12, 7), Color("b09a73"))

func _draw_camp(canvas: Node2D) -> void:
	# Camp clearing and tent groundsheet.
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(548, 1750), Vector2(580, 1730), Vector2(626, 1738), Vector2(662, 1724), Vector2(742, 1740), Vector2(800, 1770), Vector2(818, 1814), Vector2(800, 1858), Vector2(818, 1912), Vector2(790, 1940), Vector2(723, 1954), Vector2(665, 1940), Vector2(609, 1952), Vector2(564, 1922), Vector2(552, 1850), Vector2(532, 1814)]), Color("6a7051"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(564, 1766), Vector2(620, 1746), Vector2(683, 1752), Vector2(748, 1768), Vector2(793, 1804), Vector2(790, 1860), Vector2(804, 1915), Vector2(760, 1934), Vector2(681, 1924), Vector2(616, 1940), Vector2(575, 1912), Vector2(568, 1841), Vector2(546, 1816)]), Color("777657"))
	for i in range(100):
		var x: float = 553 + (i * 47) % 241
		var y: float = 1755 + (i * 59) % 180
		canvas.draw_rect(Rect2(x, y, 3 + i % 4, 2), Color("8a8564") if i % 3 else Color("696f51"))
	for i in range(24):
		canvas.draw_rect(Rect2(560 + (i * 41) % 248, 1740 + (i * 57) % 192, 8, 4), Color("858063"))
	# Split logs, an enamel mug and a wind-torn wash line around the first camp.
	for i in range(4):
		canvas.draw_rect(Rect2(782 + i * 4, 1827 + i * 7, 38, 7), Color("5e523c"))
		canvas.draw_rect(Rect2(785 + i * 4, 1827 + i * 7, 30, 3), Color("92805a"))
		canvas.draw_rect(Rect2(815 + i * 4, 1827 + i * 7, 5, 6), Color("b8a273"))
	canvas.draw_rect(Rect2(711, 1895, 6, 6), Color("cad1b8"))
	canvas.draw_rect(Rect2(712, 1894, 4, 2), Color("4a645f"))
	canvas.draw_line(Vector2(548, 1729), Vector2(724, 1712), Color("a59d78"), 1)
	canvas.draw_rect(Rect2(548, 1719, 4, 33), Color("615b41"))
	canvas.draw_rect(Rect2(722, 1703, 4, 33), Color("615b41"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(666, 1718), Vector2(692, 1715), Vector2(688, 1736), Vector2(666, 1739)]), Color("9caa95"))
	canvas.draw_rect(Rect2(643, 1720, 10, 14), Color("a38e6c"))
	# Tent: warm worn canvas against the cold landscape.
	canvas.draw_rect(Rect2(565, 1750, 102, 64), Color("33483a"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(553, 1785), Vector2(609, 1724), Vector2(672, 1785), Vector2(672, 1804), Vector2(553, 1804)]), Color("b99c63"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(609, 1724), Vector2(672, 1785), Vector2(672, 1804), Vector2(609, 1792)]), Color("8d784f"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(573, 1799), Vector2(607, 1754), Vector2(636, 1799)]), Color("353c31"))
	canvas.draw_line(Vector2(609, 1724), Vector2(609, 1796), Color("d1b982"), 4)
	canvas.draw_line(Vector2(553, 1787), Vector2(538, 1818), Color("c1aa77"), 2)
	canvas.draw_line(Vector2(671, 1787), Vector2(689, 1816), Color("c1aa77"), 2)

func _draw_ground_prop(c: Node2D, p: Vector2, kind: int) -> void:
	if Art30.enabled(zone_id) and kind==4 and Art30.prop(c,2,Rect2(p-Vector2(20,22),Vector2(40,37))):return
	match kind:
		0, 1:
			c.draw_rect(Rect2(p + Vector2(-6, -3), Vector2(16, 8)), Color("3b5238"))
			c.draw_rect(Rect2(p + Vector2(-2, -7), Vector2(8, 7)), Color("718454"))
			c.draw_rect(Rect2(p + Vector2(10, -5), Vector2(4, 5)), Color("657c4d"))
		2:
			c.draw_line(p + Vector2(-8, 4), p + Vector2(10, -4), Color("88866b"), 4)
			c.draw_rect(Rect2(p + Vector2(4, -4), Vector2(8, 4)), Color("a29b7e"))
		3:
			c.draw_rect(Rect2(p, Vector2(4, 8)), Color("394f37"))
			c.draw_rect(Rect2(p + Vector2(-4, -4), Vector2(8, 4)), Color("b9b890"))
			c.draw_rect(Rect2(p + Vector2(10, 2), Vector2(4, 4)), Color("cab17c"))
		4:
			c.draw_rect(Rect2(p + Vector2(-7, -4), Vector2(18, 8)), Color("53613f"))
			c.draw_rect(Rect2(p + Vector2(-3, -8), Vector2(10, 8)), Color("627747"))
			c.draw_rect(Rect2(p + Vector2(2, -6), Vector2(4, 4)), Color("9d6253"))
		5:
			c.draw_rect(Rect2(p, Vector2(8, 4)), Color("807d67"))

func _draw() -> void:
	var visual_begin := Time.get_ticks_usec()
	if forge_room.is_empty() and zone_id not in RAID_ZONES:
		_draw_water_surface()
	var view := _view_bounds()
	if not contract_job.is_empty():Jobs.draw_field(self,view,contract_job,_font)
	if zone_id not in RAID_ZONES:
		for b in buildings:
			if view.intersects(b.rect):
				if b.get("profile", "") != "base":
					Facades.paint_shadow(self, b, Facades.roof_offset(zone_id, b))
				_draw_building(b)
	for s in stones:
		if not view.has_point(s.pos): continue
		if not _is_looted(s.id):
			_draw_rock(self, s.pos, s.variant)
	for t in trees:
		if not view.has_point(t.pos): continue
		if zone_id == "city":
			draw_rect(Rect2(t.pos - Vector2(24, 20), Vector2(48, 43)), Color("8d927e"))
			draw_rect(Rect2(t.pos - Vector2(20, 16), Vector2(40, 35)), Color("616b50"))
		if _is_looted(t.id):
			draw_rect(Rect2(t.pos - Vector2(8, 5), Vector2(16, 10)), Color("907b52"))
			draw_rect(Rect2(t.pos - Vector2(4, 3), Vector2(8, 6)), Color("b09b6b"))
		else:
			if Art30.enabled(zone_id) and Art30.prop_texture(0)!=null:continue
			draw_rect(Rect2(t.pos - Vector2(7, 28), Vector2(14, 34)), Color("584f3b"))
			draw_rect(Rect2(t.pos - Vector2(3, 28), Vector2(5, 30)), Color("8a7853"))
	for o in objects:
		if not view.has_point(o.pos): continue
		if o.type=="field_job":continue
		if o.type in ["tree", "rock"]:
			continue
		if zone_id in RAID_ZONES and o.type in ["bed","workbench","campfire"]:
			continue
		_draw_object(self, o)
		if o.type in ["archive", "hospital_note", "neighbor_note", "city_exit", "home_return", "family_door", "raid_relay", "raid_extract"]:
			_draw_story_object(self, o)
	for s in structures:
		if view.has_point(s.pos): _draw_structure(s)
	for detail in decorations:
		if detail.type == "tower" and view.has_point(detail.pos): _draw_tower(self, detail.pos)
	if Art30.enabled(zone_id):Art30.ambient(self,self,view,Time.get_ticks_msec()/1000.0)

	visual_draw_usec = Time.get_ticks_usec() - visual_begin

func _view_bounds(extra: float = 140.0) -> Rect2:
	var camera: Camera2D = get_viewport().get_camera_2d()
	if not camera: return Rect2(player_position - Vector2(1600, 1200), Vector2(3200, 2400))
	var half := get_viewport_rect().size / camera.zoom * 0.5
	var a := camera.global_rotation
	var extent := Vector2(absf(cos(a)) * half.x + absf(sin(a)) * half.y, absf(sin(a)) * half.x + absf(cos(a)) * half.y) + Vector2.ONE * extra
	return Rect2(camera.get_screen_center_position() - extent, extent * 2.0)

func _draw_water_surface() -> void:
	var seconds := Time.get_ticks_msec() / 1000.0
	var view := _view_bounds(80)
	if zone_id == "island":
		for i in range(96):
			var angle := TAU * i / 96.0
			var edge := land_center + Vector2(cos(angle) * land_radii.x, sin(angle) * land_radii.y) * _coast(angle)
			if not view.grow(150).has_point(edge): continue
			var phase := fmod(seconds * 0.10 + i * 0.37, 1.0)
			var band := 1.008 + phase * 0.064
			var points := PackedVector2Array()
			for j in range(5):
				var a := angle + j * 0.005
				points.append((land_center + Vector2(cos(a) * land_radii.x, sin(a) * land_radii.y) * _coast(a) * band).snapped(Vector2(2, 2)))
			draw_polyline(points, Color(0.55, 0.75, 0.73, sin(phase * PI) * 0.38), 2, false)
	if zone_id != "city":
		return
	var waters := [Rect2(128, 4020, 490, 450)]
	var crest := Color(0.58, 0.78, 0.76)
	var trough := Color(0.35, 0.62, 0.63)
	for water in waters:
		if not view.intersects(water): continue
		var visible: Rect2 = view.intersection(water.grow(-16))
		for y in range(int(visible.position.y / 78) * 78, int(visible.end.y), 78):
			for x in range(int(visible.position.x / 128) * 128, int(visible.end.x), 128):
				var phase := seconds * 0.7 + x * 0.027 + y * 0.014
				var p := Vector2(x + 32 + sin(phase * 0.4) * 9, y + 24 + sin(phase) * 4).snapped(Vector2(2, 2))
				if not water.grow(-18).has_point(p): continue
				var covered := false
				for deck in raid_bridges:
					if deck.grow(20).has_point(p): covered = true; break
				if covered: continue
				var alpha := 0.12 + (sin(phase) + 1) * 0.10
				draw_rect(Rect2(p, Vector2(18 + (int(x + y) % 3) * 8, 2)), Color(crest, alpha))
				draw_rect(Rect2(p + Vector2(-8, 5), Vector2(14, 2)), Color(trough, alpha * 0.7))

func _is_looted(id: String) -> bool:
	return _object_lookup.get(id, {}).get("looted", false)

func _draw_building(b: Dictionary) -> void:
	if b.get("profile", "") == "base":
		_draw_base_interior()
		return
	if Art30.enabled(zone_id):
		Art30.room(self,self,b)
		if b.has("feature"):_draw_feature20(self,b)
		return
	var r: Rect2 = b.rect
	draw_rect(Rect2(r.position + Vector2(9, 13), r.size), Color(0.07, 0.13, 0.12, 0.30))
	draw_rect(r, Color("736e57"))
	var clinic: bool = b.get("profile", "") == "medical"
	for y in range(int(r.position.y + 12), int(r.end.y - 12), 16):
		for x in range(int(r.position.x + 12), int(r.end.x - 12), 32):
			var tile := Color("9a9c86") if clinic else Color("948260")
			if (x + y) % 64 < 32:
				tile = tile.darkened(0.08)
			draw_rect(Rect2(x, y, 30, 14), tile)
	var top := Color("c0b598")
	var side := Color("7b806a")
	draw_rect(Rect2(r.position, Vector2(r.size.x, 12)), top)
	draw_rect(Rect2(r.position, Vector2(12, r.size.y)), side)
	draw_rect(Rect2(r.position + Vector2(r.size.x - 12, 0), Vector2(12, r.size.y)), side)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 12), Vector2(r.size.x / 2 - 40, 12)), top)
	draw_rect(Rect2(r.position + Vector2(r.size.x / 2 + 40, r.size.y - 12), Vector2(r.size.x / 2 - 40, 12)), top)
	# Open doorway and threshold align with collision gap.
	draw_rect(Rect2(r.position + Vector2(r.size.x / 2 - 40, r.size.y - 12), Vector2(80, 18)), Color("77694f"))
	draw_rect(Rect2(r.position + Vector2(r.size.x / 2 - 46, r.size.y - 16), Vector2(7, 23)), Color("c2ad7e"))
	draw_rect(Rect2(r.position + Vector2(r.size.x / 2 + 39, r.size.y - 16), Vector2(7, 23)), Color("c2ad7e"))
	# Broken windows on both sides.
	for y in [r.position.y + 54, r.position.y + 120]:
		draw_rect(Rect2(r.position.x, y, 12, 30), Color("36565c"))
		draw_rect(Rect2(r.end.x - 12, y, 12, 30), Color("547777"))
		draw_rect(Rect2(r.end.x - 12, y + 12, 12, 4), Color("a7b1a1"))
	# Table and two chairs in every building.
	var p := r.position + Vector2(r.size.x * 0.55, r.size.y * 0.49)
	draw_rect(Rect2(p + Vector2(-26, -4), Vector2(55, 30)), Color("574e3c"))
	draw_rect(Rect2(p + Vector2(-28, -10), Vector2(56, 28)), Color("ab956e"))
	draw_rect(Rect2(p + Vector2(-8, -6), Vector2(12, 8)), Color("d0cbb0"))
	draw_rect(Rect2(p + Vector2(10, 2), Vector2(6, 6)), Color("5f7a72"))
	draw_rect(Rect2(p + Vector2(-10, 27), Vector2(22, 16)), Color("736044"))
	# Wall shelves and weathered rugs.
	draw_rect(Rect2(r.position + Vector2(80, 17), Vector2(70, 12)), Color("564f3e"))
	for x in range(5):
		draw_rect(Rect2(r.position + Vector2(85 + x * 12, 15), Vector2(7, 9)), Color("b0a17a") if x % 2 else Color("627e75"))
	if clinic:
		draw_rect(Rect2(r.position + Vector2(110, 15), Vector2(32, 28)), Color("d5d0b7"))
		draw_rect(Rect2(r.position + Vector2(122, 19), Vector2(8, 20)), Color("a14d43"))
		draw_rect(Rect2(r.position + Vector2(116, 25), Vector2(20, 8)), Color("a14d43"))
	if b.has("feature"):_draw_feature20(self,b)

func _draw_feature20(c:Node2D,b:Dictionary)->void:
	var r:Rect2=b.rect;var p:Vector2=r.get_center();var type:String=b.feature
	var tint:=Color("e7b17e") if zone_id=="hell" else Color("a5d5dc")
	if not Art30.enabled(zone_id):
		c.draw_rect(r.grow(-14),Color("3b4b4f") if type!="graveyard" else Color("5c6263"))
		for y in range(int(r.position.y+20),int(r.end.y-16),24):c.draw_line(Vector2(r.position.x+16,y),Vector2(r.end.x-16,y),Color("56676a"),1)
	match type:
		"military":
			c.draw_rect(Rect2(p-Vector2(98,70),Vector2(196,125)),Color("253c41"))
			for x in [-70,0,70]:
				c.draw_rect(Rect2(p+Vector2(x-23,-52),Vector2(46,60)),Color("69837d"));c.draw_rect(Rect2(p+Vector2(x-18,-47),Vector2(36,32)),Color("223b43"));c.draw_line(p+Vector2(x-13,-22),p+Vector2(x+12,-37),tint,2)
			c.draw_arc(p+Vector2(0,25),48,PI,TAU,24,tint,4)
		"launch":
			for radius in [65,104,119]:c.draw_arc(p,radius,0,TAU,40,tint if radius!=104 else Color("778787"),3)
			for angle in [0.0,PI/2,PI,PI*1.5]:c.draw_line(p+Vector2.from_angle(angle)*65,p+Vector2.from_angle(angle)*119,Color("d1c196"),4)
			Art30.launch(c,p,Art30.palette(zone_id))
		"research":
			for x in [-90,0,90]:
				c.draw_rect(Rect2(p+Vector2(x-26,-80),Vector2(52,120)),Color("233e46"));c.draw_rect(Rect2(p+Vector2(x-20,-73),Vector2(40,100)),Color("6d9eab"));c.draw_rect(Rect2(p+Vector2(x-15,-67),Vector2(7,85)),Color("b7e1d2"))
				c.draw_rect(Rect2(p+Vector2(x-29,30),Vector2(58,12)),Color("a9bab3"));c.draw_circle(p+Vector2(x,-27),12,Color("b3bd84"))
		"church":
			c.draw_arc(p,92,0,TAU,32,tint,3);c.draw_arc(p,76,0,TAU,32,Color(tint,0.4),2)
			c.draw_rect(Rect2(p-Vector2(24,80),Vector2(48,124)),Color("738f91"));c.draw_rect(Rect2(p-Vector2(8,94),Vector2(16,124)),tint);c.draw_rect(Rect2(p-Vector2(47,61),Vector2(94,13)),tint)
			for side in [-1,1]:
				for row in range(3):c.draw_rect(Rect2(p+Vector2(side*145-24,-70+row*58),Vector2(48,20)),Color("a99d80"))
		"graveyard":
			for x in [-105,0,105]:
				for y in [-75,52]:
					var at:Vector2=p+Vector2(x,y)
					c.draw_rect(Rect2(at-Vector2(24,27),Vector2(48,69)),Color("283d42"));c.draw_rect(Rect2(at-Vector2(20,33),Vector2(40,64)),Color("849899"));c.draw_rect(Rect2(at-Vector2(17,25),Vector2(34,9)),tint);c.draw_rect(Rect2(at-Vector2(4,7),Vector2(8,20)),Color("4b6870"))
	if Art30.prop_texture(8)!=null:
		if type=="research":
			for x in [-90,0,90]:Art30.prop(c,9,Rect2(p+Vector2(x-42,-104),Vector2(84,150)))
		elif type=="military":Art30.prop(c,11,Rect2(p-Vector2(94,116),Vector2(188,175)))
		elif type=="church":Art30.prop(c,13 if zone_id=="hell" else 14,Rect2(p-Vector2(90,127),Vector2(180,205)))
		elif type=="graveyard":
			for x in [-105,0,105]:
				for y in [-75,52]:Art30.prop(c,12,Rect2(p+Vector2(x-40,y-52),Vector2(80,99)))
	if zone_id not in RAID_ZONES:
		c.draw_rect(Rect2(r.position+Vector2(17,12),Vector2(minf(r.size.x-34,310),22)),Color("182a33",0.75))
		c.draw_string(_font,r.position+Vector2(23,28),b.label,HORIZONTAL_ALIGNMENT_LEFT,r.size.x-40,15,Color("e2e4cb"))

func draw_canopy(c: Node2D) -> void:
	var visual_begin := Time.get_ticks_usec()
	var view := _view_bounds()
	for t in trees:
		if not view.has_point(t.pos):
			continue
		if _is_looted(t.id):
			continue
		var dist: float = player_position.distance_to(t.pos - Vector2(0, 25))
		var alpha:float=0.35 if dist<58 else 1.0
		for focus in combat_visual_focus:
			if (t.pos-Vector2(0,45)).distance_squared_to(focus-Vector2(0,25))<90*90:alpha=minf(alpha,0.26);break
		_draw_tree(c, t.pos, t.variant, t.scale, alpha)
	for s in structures:
		if not view.has_point(s.pos): continue
		if s.get("type", "") != "roof":
			continue
		var p: Vector2 = s.pos
		var alpha := 0.15 if player_position.distance_to(p) < 90.0 else 0.95
		c.draw_rect(Rect2(p - Vector2(24, 21), Vector2(48, 48)), Color(0.05, 0.11, 0.10, alpha * 0.4))
		c.draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), Color("53685d", alpha))
		for row in range(6):
			c.draw_rect(Rect2(p + Vector2(-24, -24 + row * 8), Vector2(48, 6)), Color("75816a", alpha) if row % 2 == 0 else Color("687962", alpha))
			for col in range(2):
				c.draw_rect(Rect2(p + Vector2(-12 + col * 24 + (row % 2) * 8, -24 + row * 8), Vector2(2, 6)), Color("455e54", alpha))
		c.draw_rect(Rect2(p + Vector2(-24, -24), Vector2(48, 2)), Color("919b7e", alpha))

	canopy_draw_usec = Time.get_ticks_usec() - visual_begin

func _draw_tree(c: Node2D, p: Vector2, variant: int, scale_value: float, alpha: float) -> void:
	if Art30.enabled(zone_id):
		var index:int=3 if zone_id=="hell" else 1 if zone_id in ["heaven","lab"] else 0
		var tint:=Color(0.82,0.96,1.0,alpha) if zone_id=="heaven" else Color(1,1,1,alpha)
		if Art30.prop(c,index,Rect2(p+Vector2(-70,-142)*scale_value,Vector2(140,156)*scale_value),tint):return
	if zone_id=="hell":
		c.draw_line(p,p+Vector2(-4,-72)*scale_value,Color("3e3831",alpha),8)
		for i in range(4):
			var center:Vector2=p+Vector2(-3,-20-i*12)*scale_value
			c.draw_line(center,center+Vector2((-1 if i%2 else 1)*(19-i*2),-19)*scale_value,Color("5a4a38",alpha),5)
		return
	var shade := Color("243c31", alpha)
	var dark := Color("2b4735", alpha)
	var mid := Color("3a563a", alpha)
	var light := Color("526b43", alpha)
	var glint := Color("718653", alpha)
	if variant == 2:
		dark = Color("3d4f32", alpha)
		mid = Color("51633b", alpha)
		light = Color("6c7948", alpha)
		glint = Color("89905a", alpha)
	var w := scale_value
	# An asymmetric stepped shadow makes the crown sit above the ground.
	c.draw_rect(Rect2(p + Vector2(-25, -11) * w, Vector2(71, 25) * w), Color(0.06, 0.13, 0.1, alpha * 0.21))
	c.draw_rect(Rect2(p + Vector2(-14, -16) * w, Vector2(50, 34) * w), Color(0.06, 0.13, 0.1, alpha * 0.12))
	if variant == 1:
		# Nine interlocking leaf masses with individual shaded facets.
		var clusters := [Vector3(16, -39, 23), Vector3(-22, -42, 24), Vector3(26, -57, 18), Vector3(-29, -58, 20), Vector3(1, -69, 28), Vector3(-13, -79, 19), Vector3(13, -75, 19), Vector3(-8, -47, 23), Vector3(14, -57, 21)]
		for i in range(clusters.size()):
			var cl: Vector3 = clusters[i]
			var cp := p + Vector2(cl.x, cl.y) * w
			var r: float = cl.z * w
			c.draw_rect(Rect2(cp + Vector2(-r, -r * 0.55), Vector2(r * 2, r * 1.1)), shade)
			c.draw_rect(Rect2(cp + Vector2(-r * 0.7, -r * 0.85), Vector2(r * 1.4, r * 1.7)), dark)
			c.draw_rect(Rect2(cp + Vector2(-r * 0.83, -r * 0.5), Vector2(r * 1.45, r * 1.0)), mid)
			c.draw_rect(Rect2(cp + Vector2(-r * 0.58, -r * 0.78), Vector2(r * 1.05, r * 0.9)), light)
			c.draw_rect(Rect2(cp + Vector2(-r * 0.5, -r * 0.7), Vector2(r * 0.45, r * 0.2)), glint)
			for j in range(5):
				var offset := Vector2((j * 13 + i * 7) % 24 - 12, (j * 7 + i * 3) % 18 - 9) * w
				c.draw_rect(Rect2((cp + offset).snapped(Vector2(2, 2)), Vector2(5, 3) * w), light if j % 3 else mid)
	else:
		# Overlapping needle boughs: stepped outlines and broken, granular highlights.
		for layer in range(5):
			var width: float = (42.0 - layer * 7.0) * w
			var height: float = (38.0 - layer * 2.0) * w
			var base: float = (-20.0 - layer * 16.0) * w
			var rows := int(height / (3 * w))
			for row in range(rows):
				var progress := float(row + 1) / rows
				var half_width: float = floor(width * progress / (2 * w)) * 2 * w
				var y: float = base - height + row * 3 * w
				var jag: float = float((row * 7 + layer * 3) % 4) * 2 * w
				var left: float = -half_width + jag * 0.5
				var right: float = half_width - float((row * 3 + layer) % 3) * 2 * w
				c.draw_rect(Rect2(p + Vector2(left, y), Vector2(maxf(4 * w, right - left), 4 * w)), shade)
				if row < rows - 2:
					c.draw_rect(Rect2(p + Vector2(left + 2 * w, y), Vector2(maxf(2 * w, right - left - 4 * w), 3 * w)), mid)
					c.draw_rect(Rect2(p + Vector2(left + 4 * w, y), Vector2(maxf(2 * w, half_width - jag * 0.5 - 2 * w), 3 * w)), light)
				if row % 3 == 0 and half_width > 8 * w:
					c.draw_rect(Rect2(p + Vector2(left + 6 * w, y - w), Vector2(5 * w, 2 * w)), glint)
				if row % 3 == 2:
					c.draw_rect(Rect2(p + Vector2(3 * w, y), Vector2(maxf(3 * w, right * 0.5), 2 * w)), dark)
			# Downward needles break the lower edge of each branch.
			for needle in range(7):
				var x: float = (-0.8 + needle * 0.25) * width
				c.draw_rect(Rect2(p + Vector2(x, base - 4 * w), Vector2(3 * w, (4 + needle % 3) * w)), dark)
				if needle < 3:
					c.draw_rect(Rect2(p + Vector2(x + 2 * w, base - 8 * w), Vector2(4 * w, 3 * w)), mid)

func _draw_roof(c: Node2D, b: Dictionary, alpha: float) -> void:
	if Art30.enabled(zone_id):Art30.roof(c,self,b,alpha);return
	var r: Rect2 = b.rect.grow(8)
	r.position.y -= 10
	var base := Color("5c6f67", alpha)
	match b.color:
		"red": base = Color("945e4d", alpha)
		"blue": base = Color("4f7078", alpha)
		"brown": base = Color("80674c", alpha)
		"olive": base = Color("6c7452", alpha)
		"glass": base = Color("5c8e8b", alpha)
	if zone_id=="heaven":base=Color("a5b4ae",alpha) if b.color!="glass" else Color("88aeba",alpha)
	elif zone_id=="hell":base=base.darkened(0.25)
	c.draw_rect(Rect2(r.position + Vector2(5, 14), r.size), Color(0.02, 0.08, 0.07, 0.36 * alpha))
	c.draw_rect(r.grow(2), Color("203e3c", alpha))
	c.draw_rect(r, base.darkened(0.23))
	c.draw_rect(Rect2(r.position + Vector2(4, 4), r.size - Vector2(8, 8)), base)
	c.draw_rect(Rect2(r.position + Vector2(4, r.size.y / 2), Vector2(r.size.x - 8, r.size.y / 2 - 4)), base.darkened(0.13))
	for y in range(int(r.position.y + 9), int(r.end.y - 4), 12):
		c.draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), base.lightened(0.08), 2)
		for x in range(int(r.position.x + 7), int(r.end.x - 6), 32):
			c.draw_rect(Rect2(x + (int(y) % 24 / 12) * 12, y, 2, 10), base.darkened(0.18))
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y / 2 - 3), Vector2(r.size.x, 7)), base.lightened(0.19))
	c.draw_rect(Rect2(r.position + Vector2(42, 24), Vector2(24, 30)), Color("5d5f53", alpha))
	c.draw_rect(Rect2(r.position + Vector2(39, 19), Vector2(30, 12)), Color("a0a18d", alpha))
	c.draw_rect(Rect2(r.position + Vector2(44, 22), Vector2(20, 5)), Color("303b36", alpha))
	if b.color == "glass":
		# Glazed research roofs and greenhouse panels distinguish the laboratory campus.
		for x in range(int(r.position.x + 24), int(r.end.x - 50), 57):
			for y in range(int(r.position.y + 22), int(r.end.y - 55), 52):
				c.draw_rect(Rect2(x, y, 48, 42), Color("355b65", alpha))
				c.draw_rect(Rect2(x + 3, y + 3, 42, 36), Color("85b6b3", alpha))
				c.draw_rect(Rect2(x + 6, y + 6, 16, 3), Color("c0d5c1", alpha))
				c.draw_line(Vector2(x + 24, y + 3), Vector2(x + 24, y + 39), Color("648b8c", alpha), 2)
	elif zone_id in RAID_ZONES and b.rect.size.x >= 350:
		# Roof plant: vent fans, service hatches and exhaust ducts on industrial buildings.
		for i in range(2):
			var vent := r.position + Vector2(r.size.x - 84 - i * 58, 48)
			c.draw_rect(Rect2(vent - Vector2(22, 21), Vector2(46, 45)), Color("3d5757", alpha))
			c.draw_rect(Rect2(vent - Vector2(19, 20), Vector2(38, 35)), Color("9cae9e", alpha))
			c.draw_circle(vent - Vector2(0, 3), 13, Color("5e7673", alpha))
			for j in range(4): c.draw_line(vent - Vector2(0, 3), vent - Vector2(0, 3) + Vector2.from_angle(j * PI * 0.5 + 0.3) * 11, Color("becab6", alpha), 3)
	# Raised fascia, metal gutter and weathered edge pixels.
	c.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 3)), base.lightened(0.26))
	c.draw_rect(Rect2(r.position + Vector2(2, 3), Vector2(3, r.size.y - 6)), base.lightened(0.14))
	c.draw_rect(Rect2(r.position + Vector2(4, r.size.y - 7), Vector2(r.size.x - 8, 5)), base.darkened(0.36))
	for drip in range(int(r.size.x / 47)):
		var at := r.position + Vector2(18 + drip * 47, r.size.y - 17)
		c.draw_rect(Rect2(at, Vector2(3, 9)), base.darkened(0.19))
	# Sun-bleached building identifier plate.
	var badge := r.position + Vector2(r.size.x - 34, r.size.y - 49)
	var profile: String = str(b.get("profile", ""))
	if profile in ["medical", "police", "tech", "tools", "fuel"]:
		c.draw_rect(Rect2(badge - Vector2(13, 13), Vector2(26, 26)), Color("2c4544", alpha * 0.95))
		c.draw_rect(Rect2(badge - Vector2(12, 12), Vector2(24, 24)), Color("b8b99a", alpha), false, 1)
		match profile:
			"medical":
				c.draw_rect(Rect2(badge - Vector2(3, 9), Vector2(6, 18)), Color("d8c8a9", alpha))
				c.draw_rect(Rect2(badge - Vector2(9, 3), Vector2(18, 6)), Color("d8c8a9", alpha))
			"police":
				c.draw_colored_polygon(PackedVector2Array([badge + Vector2(-8, -8), badge + Vector2(8, -8), badge + Vector2(7, 3), badge + Vector2(0, 10), badge + Vector2(-7, 3)]), Color("a3bdb1", alpha))
				c.draw_rect(Rect2(badge - Vector2(2, 5), Vector2(4, 10)), Color("395554", alpha))
			"tech":
				c.draw_rect(Rect2(badge - Vector2(6, 6), Vector2(12, 12)), Color("a3cbc1", alpha), false, 2)
				for i in [-1, 0, 1]:
					c.draw_line(badge + Vector2(i * 5, -10), badge + Vector2(i * 5, 10), Color("83aba2", alpha), 1)
			"tools":
				c.draw_arc(badge, 7, 0, TAU, 8, Color("c4bb91", alpha), 3)
				for i in range(4):
					var spoke := Vector2.from_angle(i * PI / 2) * 10
					c.draw_line(badge + spoke * 0.65, badge + spoke, Color("c4bb91", alpha), 3)
			"fuel":
				c.draw_rect(Rect2(badge - Vector2(6, 8), Vector2(12, 17)), Color("c7ab7a", alpha))
				c.draw_line(badge + Vector2(-7, -3), badge + Vector2(7, -3), Color("38514b", alpha), 2)
				c.draw_line(badge + Vector2(-7, 4), badge + Vector2(7, 4), Color("38514b", alpha), 2)
	c.draw_rect(Rect2(r.position + Vector2(16, r.size.y - 28), Vector2(r.size.x - 32, 22)), Color("283d3a", alpha))
	c.draw_string(_font, r.position + Vector2(24, r.size.y - 12), b.label, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 44, 11, Color("ded8bc", alpha))
	if b.has("feature"):
		var center:Vector2=r.get_center()
		var accent:=Color("e4b17c",alpha) if zone_id=="hell" else Color("b5e1e0",alpha)
		c.draw_rect(Rect2(center-Vector2(65,50),Vector2(130,92)),Color("29494d",alpha))
		if b.feature=="church":c.draw_line(center+Vector2(0,-41),center+Vector2(0,36),accent,10);c.draw_line(center+Vector2(-30,-14),center+Vector2(30,-14),accent,9)
		elif b.feature=="military":
			c.draw_arc(center,32,0,TAU,24,accent,3);c.draw_line(center,center+Vector2(22,-22),accent,4)
		else:
			for x in [-32,0,32]:c.draw_rect(Rect2(center+Vector2(x-8,-28),Vector2(16,56)),accent)

func _draw_rock(c: Node2D, p: Vector2, variant: int) -> void:
	if zone_id in RAID_ZONES and raid_layout_version >= 2:
		var extent := Vector2(54+variant*2,43+variant*2)
		AtlasArt._motif(c,"basalt_stones" if zone_id == "hell" else "shore_stones",p-Vector2(0,8),extent)
		return
	c.draw_rect(Rect2(p + Vector2(-20, -8), Vector2(44, 24)), Color(0.1, 0.17, 0.14, 0.4))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 0), p + Vector2(-16, -19), p + Vector2(8, -23), p + Vector2(23, -10), p + Vector2(25, 8), p + Vector2(-14, 10)]), Color("626c61"))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-20, -2), p + Vector2(-14, -17), p + Vector2(8, -20), p + Vector2(17, -8), p + Vector2(2, -1)]), Color("929886"))
	c.draw_rect(Rect2(p + Vector2(-9, -16), Vector2(12, 4)), Color("b2b39b"))
	if variant == 2:
		c.draw_rect(Rect2(p + Vector2(13, -5), Vector2(8, 4)), Color("b08b60"))

func _draw_object(c: Node2D, o: Dictionary) -> void:
	var p: Vector2 = o.pos
	if o.type == "annex_check":
		ForgeFixtures.draw_fixture(c,p,zone_id,"terminal",not bool(o.looted))
		return
	if o.type in ["forge_door","forge_return","forge_control","forge_clue","forge_terminal","forge_defense","forge_switch","forge_weak_control"]:
		ForgeFixtures.draw_fixture(c,p,zone_id,str(o.type).trim_prefix("forge_"),not bool(o.get("looted",false)))
		return
	if zone_id=="training" and o.type=="training_exit":return
	if zone_id=="training" and o.id=="training_supply":
		if RaidContainerArt.paint(c,o,"harbor"):return
	if String(o.type).begins_with("base_"):
		_draw_base_object(c, o)
		return
	match o.type:
		"crate":
			if o.get("dynamic_loot",false):
				var tint=Color("8f9f77") if not o.looted else Color("465a50")
				c.draw_rect(Rect2(p+Vector2(-18,-10),Vector2(36,30)),Color("172c2d"))
				c.draw_rect(Rect2(p+Vector2(-16,-16),Vector2(32,32)),tint)
				c.draw_rect(Rect2(p+Vector2(-10,-22),Vector2(20,8)),tint.darkened(0.25))
				c.draw_rect(Rect2(p+Vector2(-10,-4),Vector2(20,14)),tint.lightened(0.12))
				c.draw_rect(Rect2(p+Vector2(-12,-15),Vector2(4,29)),Color("314d47"))
				c.draw_rect(Rect2(p+Vector2(8,-15),Vector2(4,29)),Color("314d47"))
				if not o.looted:
					c.draw_rect(Rect2(p+Vector2(-3,-7),Vector2(6,6)),Color("eac583"))
					c.draw_string(_font,p+Vector2(-36,-30),o.name,HORIZONTAL_ALIGNMENT_LEFT,100,12,Color("e7d7a9"))
				return
			if zone_id in RAID_ZONES or o.get("appearance", "supply") != "supply":
				_draw_container(c, o)
				return
			c.draw_rect(Rect2(p + Vector2(-20, -10), Vector2(40, 28)), Color("3d4034"))
			c.draw_rect(Rect2(p + Vector2(-20, -18), Vector2(40, 27)), Color("81765a") if not o.looted else Color("5d5b47"))
			c.draw_rect(Rect2(p + Vector2(-16, -14), Vector2(32, 18)), Color("a39168") if not o.looted else Color("303b31"))
			c.draw_rect(Rect2(p + Vector2(-12, -18), Vector2(4, 28)), Color("4a584d"))
			c.draw_rect(Rect2(p + Vector2(8, -18), Vector2(4, 28)), Color("4a584d"))
			c.draw_rect(Rect2(p + Vector2(-5, -4), Vector2(10, 6)), Color("c5b37a"))
			if not o.looted:
				c.draw_rect(Rect2(p + Vector2(15, -21), Vector2(5, 5)), Color("dab46c"))
		"campfire":
			for i in range(8):
				var offset := Vector2(cos(i * TAU / 8), sin(i * TAU / 8)) * 21
				c.draw_rect(Rect2((p + offset).snapped(Vector2(4, 4)) - Vector2(5, 4), Vector2(11, 9)), Color("8b8b74"))
			c.draw_rect(Rect2(p - Vector2(16, 5), Vector2(33, 10)), Color("796347"))
			c.draw_rect(Rect2(p - Vector2(6, 14), Vector2(12, 28)), Color("786046"))
			var flicker := int(Time.get_ticks_msec() / 160) % 3
			c.draw_rect(Rect2(p - Vector2(9, 15 + flicker * 3), Vector2(18, 23)), Color("d6763e"))
			c.draw_rect(Rect2(p - Vector2(5, 21 - flicker * 2), Vector2(11, 26)), Color("eda95a"))
			c.draw_rect(Rect2(p - Vector2(3, 10), Vector2(6, 12)), Color("ffe6a2"))
		"bed":
			c.draw_rect(Rect2(p - Vector2(18, 27), Vector2(36, 58)), Color("3b4337"))
			c.draw_rect(Rect2(p - Vector2(15, 27), Vector2(30, 51)), Color("536f65"))
			c.draw_rect(Rect2(p - Vector2(13, 24), Vector2(26, 13)), Color("c6c3a3"))
			c.draw_rect(Rect2(p - Vector2(13, 6), Vector2(26, 7)), Color("739083"))
		"workbench":
			c.draw_rect(Rect2(p - Vector2(30, 12), Vector2(60, 33)), Color("4f4b3b"))
			c.draw_rect(Rect2(p - Vector2(33, 20), Vector2(66, 31)), Color("9a865e"))
			c.draw_rect(Rect2(p - Vector2(20, 15), Vector2(18, 12)), Color("61726e"))
			c.draw_rect(Rect2(p + Vector2(6, -9), Vector2(19, 4)), Color("bac2ab"))
			c.draw_rect(Rect2(p + Vector2(17, -10), Vector2(4, 15)), Color("585c51"))
		"radio":
			c.draw_rect(Rect2(p - Vector2(24, 16), Vector2(48, 33)), Color("344845"))
			c.draw_rect(Rect2(p - Vector2(22, 20), Vector2(44, 28)), Color("7e8c79"))
			c.draw_rect(Rect2(p - Vector2(16, 15), Vector2(18, 11)), Color("304d4b"))
			c.draw_rect(Rect2(p - Vector2(13, 12), Vector2(12, 3)), Color("c3d98f"))
			c.draw_rect(Rect2(p + Vector2(9, -14), Vector2(8, 8)), Color("c5c1a0"))
			c.draw_line(p + Vector2(17, -17), p + Vector2(25, -44), Color("aeb4a1"), 2)
		"boat", "city_return":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-46, -21), p + Vector2(37, -21), p + Vector2(63, 0), p + Vector2(37, 21), p + Vector2(-46, 21)]), Color("d0cab0"))
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-39, -15), p + Vector2(34, -15), p + Vector2(51, 0), p + Vector2(34, 15), p + Vector2(-39, 15)]), Color("536e70"))
			c.draw_rect(Rect2(p + Vector2(-21, -11), Vector2(40, 22)), Color("b4ab87"))
			c.draw_rect(Rect2(p + Vector2(-8, -10), Vector2(17, 20)), Color("637f83"))
			c.draw_rect(Rect2(p + Vector2(-52, -9), Vector2(14, 18)), Color("343e3c"))

func _draw_container(c: Node2D, o: Dictionary) -> void:
	if RaidContainerArt.paint(c,o,zone_id):return
	var p: Vector2 = o.pos
	var look: String = o.get("appearance", "supply")
	var faded: bool = o.get("looted", false)
	if Art30.enabled(zone_id) and look in ["weapons","locker","medical","fridge","electronics"]:
		var sprite:int=10 if look in ["medical","fridge"] else 8 if look=="electronics" else 7
		if Art30.prop(c,sprite,Rect2(p-Vector2(24,29),Vector2(48,48)),Color(0.57,0.63,0.64) if faded else Color.WHITE):
			if o.get("loot_kind","")=="secure":c.draw_arc(p,24,0,TAU,20,Color("e5c47b",0.7),2)
			return
	if look == "loot_bag":
		var canvas_color := Color("697969").darkened(0.25 if faded else 0.0)
		c.draw_rect(Rect2(p + Vector2(-19, -7), Vector2(41, 25)), Color(0.03, 0.10, 0.09, 0.34))
		c.draw_rect(Rect2(p + Vector2(-18, -14), Vector2(36, 26)), Color("2e4740"))
		c.draw_rect(Rect2(p + Vector2(-16, -13), Vector2(32, 21)), canvas_color)
		c.draw_rect(Rect2(p + Vector2(-12, -17), Vector2(24, 6)), canvas_color.lightened(0.16))
		c.draw_rect(Rect2(p + Vector2(-7, -20), Vector2(14, 3)), Color("354d43"))
		for strap in [-10, 7]:
			c.draw_rect(Rect2(p + Vector2(strap, -14), Vector2(4, 25)), Color("b0ab85"))
			c.draw_rect(Rect2(p + Vector2(strap, -3), Vector2(4, 4)), Color("d5c894"))
		c.draw_rect(Rect2(p + Vector2(-3, -6), Vector2(6, 4)), Color("d6d6ad") if not faded else Color("88927b"))
		return
	var body := Color("7d8b80")
	var inside := Color("a8b4a4")
	match look:
		"weapons", "locker": body = Color("435d60"); inside = Color("72857a")
		"medical", "fridge": body = Color("a9b5a3"); inside = Color("d1d6bd")
		"wardrobe", "cabinet": body = Color("7c684e"); inside = Color("aa8d63")
		"relief_shelf", "produce": body = Color("75654c"); inside = Color("a18b62")
		"electronics": body = Color("5a726d"); inside = Color("859b87")
		"tools": body = Color("7b775a"); inside = Color("9f9b72")
		"fuel": body = Color("826348"); inside = Color("b48b55")
		"safe", "signature": body = Color("384c53"); inside = Color("687d7f")
	if faded: body = body.darkened(0.25); inside = inside.darkened(0.3)
	var size := Vector2(42, 42) if look in ["wardrobe", "weapons", "locker", "fridge", "medical", "safe", "signature"] else Vector2(55, 32)
	c.draw_rect(Rect2(p - size / 2 + Vector2(3, 7), size), Color(0.05, 0.11, 0.09, 0.3))
	c.draw_rect(Rect2(p - size / 2, size), body)
	c.draw_rect(Rect2(p - size / 2 + Vector2(3, 3), size - Vector2(6, 9)), inside)
	match look:
		"safe", "signature":
			c.draw_rect(Rect2(p - Vector2(15, 16), Vector2(30, 29)), Color("293e46"))
			c.draw_arc(p + Vector2(-2, -3), 9, 0, TAU, 12, Color("d7ba75"), 3)
			c.draw_line(p + Vector2(-10, -3), p + Vector2(6, -3), Color("b0c3b9"), 2)
			c.draw_rect(Rect2(p + Vector2(11, -9), Vector2(3, 14)), Color("d7ba75"))
			c.draw_rect(Rect2(p + Vector2(-6, -26), Vector2(12, 4)), Color("e0b873"))
		"medical":
			c.draw_rect(Rect2(p + Vector2(-3, -12), Vector2(6, 19)), Color("a15149"))
			c.draw_rect(Rect2(p + Vector2(-10, -5), Vector2(20, 6)), Color("a15149"))
		"fridge":
			c.draw_line(p + Vector2(-17, -6), p + Vector2(17, -6), body, 3)
			c.draw_rect(Rect2(p + Vector2(11, -15), Vector2(3, 6)), Color("465d57"))
			c.draw_rect(Rect2(p + Vector2(11, -1), Vector2(3, 10)), Color("465d57"))
		"weapons":
			for gun in range(2):
				var x := -9 + gun * 17
				c.draw_rect(Rect2(p + Vector2(x, -16), Vector2(4, 26)), Color("263d3e"))
				c.draw_rect(Rect2(p + Vector2(x - 4, 4), Vector2(7, 8)), Color("5c4c38"))
		"wardrobe", "locker":
			c.draw_line(p + Vector2(0, -18), p + Vector2(0, 13), body, 2)
			c.draw_rect(Rect2(p + Vector2(-6, -3), Vector2(3, 6)), Color("c6bd91"))
			c.draw_rect(Rect2(p + Vector2(4, -3), Vector2(3, 6)), Color("c6bd91"))
		"relief_shelf", "produce":
			for row in range(2):
				for col in range(5):
					var colors := [Color("b98853"), Color("789067"), Color("a56553"), Color("d5c797"), Color("7c9991")]
					if not faded:
						c.draw_rect(Rect2(p + Vector2(-22 + col * 10, -12 + row * 12), Vector2(6, 8)), colors[(col + row) % 5])
				c.draw_rect(Rect2(p + Vector2(-24, -2 + row * 12), Vector2(48, 3)), body)
		"tools":
			c.draw_line(p + Vector2(-17, -9), p + Vector2(-9, 9), Color("d1cdb2"), 3)
			c.draw_rect(Rect2(p + Vector2(-19, -11), Vector2(10, 4)), Color("586a60"))
			c.draw_line(p + Vector2(6, -8), p + Vector2(17, 8), Color("536a64"), 4)
		"electronics":
			c.draw_rect(Rect2(p + Vector2(-18, -10), Vector2(19, 17)), Color("344e48"))
			for i in range(3): c.draw_rect(Rect2(p + Vector2(-15 + i * 5, -7), Vector2(2, 11)), Color("9caf7d"))
			c.draw_rect(Rect2(p + Vector2(8, -6), Vector2(12, 9)), Color("c0ba8b"))
		"fuel":
			c.draw_rect(Rect2(p + Vector2(-22, -12), Vector2(20, 24)), Color("9b7d4b"))
			c.draw_rect(Rect2(p + Vector2(4, -12), Vector2(20, 24)), Color("7a7752"))
			c.draw_rect(Rect2(p + Vector2(-18, -16), Vector2(10, 5)), Color("4c5847"))
			c.draw_rect(Rect2(p + Vector2(8, -16), Vector2(10, 5)), Color("4c5847"))
		_:
			c.draw_rect(Rect2(p + Vector2(-20, -3), Vector2(40, 3)), body)
	if not faded:
		c.draw_rect(Rect2(p + Vector2(size.x / 2 - 3, -size.y / 2 - 4), Vector2(4, 4)), Color("d9ba78"))

func _draw_story_object(c: Node2D, o: Dictionary) -> void:
	var p: Vector2 = o.pos
	match o.type:
		"raid_relay":
			c.draw_rect(Rect2(p - Vector2(24, 19), Vector2(48, 42)), Color("344f54"))
			c.draw_rect(Rect2(p - Vector2(21, 23), Vector2(42, 32)), Color("829e91"))
			c.draw_rect(Rect2(p - Vector2(16, 18), Vector2(23, 15)), Color("2e4c53"))
			c.draw_rect(Rect2(p - Vector2(12, 14), Vector2(15, 4)), Color("b4dba0"))
			c.draw_rect(Rect2(p + Vector2(11, -16), Vector2(6, 6)), Color("e1bf73"))
			c.draw_line(p + Vector2(19, -19), p + Vector2(19, -67), Color("bbc9ae"), 3)
			c.draw_line(p + Vector2(4, -53), p + Vector2(34, -53), Color("a2b9ab"), 3)
			c.draw_arc(p + Vector2(19, -66), 11, -2.8, -0.3, 8, Color("b6d6ba"), 2)
			c.draw_string(_font, p + Vector2(-45, 43), "撤离中继台", HORIZONTAL_ALIGNMENT_LEFT, 150, 14, Color("d4dfbb"))
		"raid_extract":
			c.draw_rect(Rect2(p - Vector2(67, 55), Vector2(134, 110)), Color("5e766b"))
			for i in range(5):
				c.draw_rect(Rect2(p + Vector2(-61 + i * 27, -53), Vector2(17, 5)), Color("bdd5b6"))
				c.draw_rect(Rect2(p + Vector2(-61 + i * 27, 48), Vector2(17, 5)), Color("bdd5b6"))
			c.draw_arc(p, 37, 0, TAU, 24, Color("a8c7b5"), 3)
			c.draw_rect(Rect2(p + Vector2(-20, -4), Vector2(40, 8)), Color("d3e0bb"))
			c.draw_rect(Rect2(p + Vector2(-4, -20), Vector2(8, 40)), Color("d3e0bb"))
		"archive", "hospital_note", "neighbor_note":
			c.draw_rect(Rect2(p - Vector2(17, 12), Vector2(34, 27)), Color("5d6555"))
			c.draw_rect(Rect2(p - Vector2(15, 16), Vector2(30, 25)), Color("b5a480"))
			c.draw_rect(Rect2(p - Vector2(9, 13), Vector2(18, 19)), Color("e0d3ac"))
			for i in range(3): c.draw_rect(Rect2(p + Vector2(-5, -8 + i * 4), Vector2(10, 1)), Color("777c64"))
			c.draw_rect(Rect2(p + Vector2(12, -24), Vector2(5, 5)), Color("e3c284"))
		"city_exit":
			c.draw_rect(Rect2(p - Vector2(47, 25), Vector2(94, 54)), Color("414c43"))
			c.draw_rect(Rect2(p - Vector2(45, 31), Vector2(90, 53)), Color("b19a60"))
			for i in range(5): c.draw_rect(Rect2(p + Vector2(-37 + i * 15, -24), Vector2(11, 17)), Color("44666a"))
			c.draw_rect(Rect2(p + Vector2(-42, 13), Vector2(84, 5)), Color("d0bc84"))
			c.draw_rect(Rect2(p + Vector2(-36, 22), Vector2(17, 8)), Color("263c39"))
			c.draw_rect(Rect2(p + Vector2(23, 22), Vector2(17, 8)), Color("263c39"))
		"home_return": _draw_sign(c, p, "临江市 ← 旧国道")
		"family_door":
			c.draw_rect(Rect2(p - Vector2(24, 9), Vector2(48, 18)), Color("ba9f70"))
			c.draw_rect(Rect2(p - Vector2(20, 6), Vector2(40, 12)), Color("798261"))
			c.draw_string(_font, p + Vector2(-17, 3), "回家", HORIZONTAL_ALIGNMENT_LEFT, 36, 11, Color("e3d5b0"))

func _draw_structure(s: Dictionary) -> void:
	var p: Vector2 = s.pos
	var t: String = s.get("type", "floor")
	match t:
		"floor", "wood_floor", "foundation":
			draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), Color("715c40"))
			for y in range(6):
				draw_rect(Rect2(p + Vector2(-23, -23 + y * 8), Vector2(46, 6)), Color("aa9065") if y % 2 == 0 else Color("98805b"))
		"wall", "wood_wall", "stone_wall", "window", "door":
			var size := Vector2(48, 13)
			if abs(sin(float(s.get("rotation", 0)) * PI / 2.0)) > 0.5:
				size = Vector2(13, 48)
			if t == "door" and s.get("opened", false):
				size = Vector2(8, 42)
			draw_rect(Rect2(p - size / 2 + Vector2(3, 5), size), Color(0, 0, 0, 0.25))
			draw_rect(Rect2(p - size / 2, size), Color("8c7753") if t != "stone_wall" else Color("929788"))
			draw_rect(Rect2(p - size / 2, Vector2(size.x, 4)), Color("b4a073"))
			if t == "window":
				draw_rect(Rect2(p - size / 2 + Vector2(4, 4), size - Vector2(8, 8)), Color("50777b"))
		"roof":
			pass # Drawn above actors by the canopy layer, with proximity fading.
		"water_collector", "rain_collector", "raincatcher":
			draw_rect(Rect2(p - Vector2(14, 16), Vector2(28, 32)), Color("715f44"))
			draw_rect(Rect2(p - Vector2(12, 18), Vector2(24, 15)), Color("55929b"))
			draw_rect(Rect2(p - Vector2(15, 5), Vector2(30, 4)), Color("b2a57c"))
		"chest", "storage":
			_draw_object(self, {"type": "crate", "pos": p, "looted": false})
		_:
			_draw_object(self, {"type": t, "pos": p, "looted": false})

func _draw_tower(c: Node2D, p: Vector2) -> void:
	var color := Color("a2aba0")
	c.draw_line(p + Vector2(-21, 20), p + Vector2(-6, -86), color, 4)
	c.draw_line(p + Vector2(21, 20), p + Vector2(6, -86), color, 4)
	for y in range(5):
		var top := p + Vector2(0, -y * 20)
		var width: float = 18 - y * 2.5
		c.draw_line(top + Vector2(-width, 0), top + Vector2(width, -20), Color("6e817c"), 2)
		c.draw_line(top + Vector2(width, 0), top + Vector2(-width, -20), Color("6e817c"), 2)
	c.draw_line(p + Vector2(0, -86), p + Vector2(0, -126), color, 3)
	c.draw_line(p + Vector2(-23, -107), p + Vector2(23, -107), color, 3)
	c.draw_line(p + Vector2(-15, -119), p + Vector2(15, -119), color, 3)
	c.draw_rect(Rect2(p + Vector2(-3, -129), Vector2(6, 6)), Color("d58969"))

func _draw_car(c: Node2D, p: Vector2, color: Color, variant: int) -> void:
	if Art30.enabled(zone_id) and variant==0 and Art30.prop(c,4,Rect2(p-Vector2(33,61),Vector2(66,122))):return
	c.draw_rect(Rect2(p + Vector2(-29, -42), Vector2(62, 98)), Color(0.04, 0.1, 0.08, 0.3))
	for x in [-27, 21]:
		for y in [-28, 25]:
			c.draw_rect(Rect2(p + Vector2(x, y), Vector2(9, 16)), Color("28312c"))
	c.draw_rect(Rect2(p - Vector2(24, 46), Vector2(48, 96)), color.darkened(0.2))
	c.draw_rect(Rect2(p - Vector2(21, 43), Vector2(42, 88)), color)
	c.draw_rect(Rect2(p - Vector2(18, 19), Vector2(36, 18)), Color("304e52"))
	c.draw_rect(Rect2(p + Vector2(-18, 4), Vector2(36, 25)), color.lightened(0.1))
	c.draw_rect(Rect2(p + Vector2(-17, 31), Vector2(34, 9)), Color("405f61"))
	c.draw_rect(Rect2(p + Vector2(-20, -44), Vector2(10, 5)), Color("c7bd92"))
	c.draw_rect(Rect2(p + Vector2(10, -44), Vector2(10, 5)), Color("c7bd92"))
	c.draw_rect(Rect2(p + Vector2(-20, 44), Vector2(40, 4)), Color("888d7c"))
	if variant == 1:
		c.draw_rect(Rect2(p + Vector2(-3, 8), Vector2(7, 18)), Color("af6053"))
		c.draw_rect(Rect2(p + Vector2(-9, 14), Vector2(19, 7)), Color("af6053"))

func _draw_sign(c: Node2D, p: Vector2, label: String) -> void:
	c.draw_rect(Rect2(p + Vector2(-3, -5), Vector2(6, 32)), Color("6e614b"))
	c.draw_rect(Rect2(p + Vector2(-52, -19), Vector2(104, 25)), Color("343f37"))
	c.draw_rect(Rect2(p + Vector2(-50, -17), Vector2(100, 21)), Color("7d8463"))
	c.draw_string(_font, p + Vector2(-45, -2), label, HORIZONTAL_ALIGNMENT_LEFT, 90, 10, Color("e1d6a8"))

func _structure_name(type: String) -> String:
	return {"workbench": "工作台", "campfire": "营火", "bed": "床铺", "chest": "储物箱", "water_collector": "集雨桶", "raincatcher": "集雨桶", "door": "木门"}.get(type, type)

func get_base_station_positions() -> Dictionary:
	return {"weapon_bench": Vector2(1070, 350), "armor_bench": Vector2(1160, 350), "recycler": Vector2(1250, 350), "med_bench": Vector2(1105, 450), "construction_bench": Vector2(1215, 450)}

func _draw_base_interior() -> void:
	Art30.base(self,self)

func _draw_base_object(c: Node2D, o: Dictionary) -> void:
	var p: Vector2 = o.pos
	if o.type in ["base_stash","base_market","base_deploy"] and Art30.prop_texture(7)!=null:
		if o.type=="base_stash":
			for row in range(2):
				for col in range(3):Art30.prop(c,7,Rect2(p+Vector2(-98+col*67,-65+row*59),Vector2(64,54)))
		elif o.type=="base_market":Art30.prop(c,8,Rect2(p-Vector2(80,70),Vector2(160,130)))
		else:Art30.prop(c,11,Rect2(p-Vector2(83,72),Vector2(166,133)))
		c.draw_string(_font,p+Vector2(-65,80),{"base_stash":"仓库 · 永久存储","base_market":"交易终端 · 补给","base_deploy":"行动地图 · 出击"}[o.type],HORIZONTAL_ALIGNMENT_LEFT,190,14,Color("e1cd9d"))
		return
	match o.type:
		"base_stash":
			for row in range(2):
				for col in range(3):
					var at := p + Vector2(-93 + col * 67, -60 + row * 59)
					c.draw_rect(Rect2(at + Vector2(4, 7), Vector2(60, 46)), Color("2a423f"))
					c.draw_rect(Rect2(at, Vector2(60, 44)), Color("738b76"))
					c.draw_rect(Rect2(at + Vector2(4, 4), Vector2(52, 27)), Color("8ca18a"))
					c.draw_rect(Rect2(at + Vector2(10, 0), Vector2(5, 43)), Color("435c52"))
					c.draw_rect(Rect2(at + Vector2(45, 0), Vector2(5, 43)), Color("435c52"))
					c.draw_rect(Rect2(at + Vector2(24, 23), Vector2(12, 9)), Color("d3c893"))
			c.draw_string(_font, p + Vector2(-57, 73), "仓库 · 永久存储", HORIZONTAL_ALIGNMENT_LEFT, 150, 14, Color("cdd8b9"))
		"base_workshops":
			var labels := {"weapon_bench": "武器台", "armor_bench": "装具台", "recycler": "重铸台", "med_bench": "医疗台", "construction_bench": "科技台"}
			var positions := get_base_station_positions()
			for key in positions:
				var at: Vector2 = positions[key]
				c.draw_rect(Rect2(at - Vector2(38, 26), Vector2(76, 52)), Color("314f50"))
				for offset in [Vector2(-38, -26), Vector2(26, -26), Vector2(-38, 23), Vector2(26, 23)]:
					c.draw_rect(Rect2(at + offset, Vector2(12, 3)), Color("6ba3a4"))
				c.draw_rect(Rect2(at - Vector2(12, 1), Vector2(24, 2)), Color("577a78"))
				c.draw_rect(Rect2(at - Vector2(1, 12), Vector2(2, 24)), Color("577a78"))
				c.draw_string(_font, at + Vector2(-26, 43), labels[key], HORIZONTAL_ALIGNMENT_LEFT, 72, 12, Color("9ebbad"))
			c.draw_string(_font, p + Vector2(-62, 111), "工坊 · 建造 / 升级", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color("cdd8b9"))
		"base_market":
			c.draw_rect(Rect2(p - Vector2(72, 32), Vector2(144, 80)), Color("2d4641"))
			c.draw_rect(Rect2(p - Vector2(72, 39), Vector2(144, 68)), Color("829074"))
			c.draw_rect(Rect2(p - Vector2(32, 56), Vector2(64, 44)), Color("263f3d"))
			c.draw_rect(Rect2(p - Vector2(27, 51), Vector2(54, 33)), Color("45766a"))
			for i in range(3): c.draw_rect(Rect2(p + Vector2(-21, -44 + i * 9), Vector2(39 - i * 7, 3)), Color("9dc995"))
			c.draw_rect(Rect2(p + Vector2(-24, -7), Vector2(49, 17)), Color("465e52"))
			c.draw_rect(Rect2(p + Vector2(49, -12), Vector2(13, 26)), Color("baa576"))
			c.draw_string(_font, p + Vector2(-52, 77), "交易终端 · 补给", HORIZONTAL_ALIGNMENT_LEFT, 180, 14, Color("cdd8b9"))
		"base_bed":
			for side in [-1, 1]:
				var at := p + Vector2(side * 47, 0)
				c.draw_rect(Rect2(at - Vector2(31, 58), Vector2(62, 119)), Color("293f3b"))
				c.draw_rect(Rect2(at - Vector2(27, 58), Vector2(54, 109)), Color("7c987e"))
				c.draw_rect(Rect2(at - Vector2(25, 54), Vector2(50, 26)), Color("d4d1ad"))
				c.draw_rect(Rect2(at - Vector2(26, 17), Vector2(52, 13)), Color("98b398"))
				c.draw_rect(Rect2(at + Vector2(-26, 34), Vector2(52, 4)), Color("a9b99a"))
			c.draw_string(_font, p + Vector2(-57, 84), "床铺 · 休息整备", HORIZONTAL_ALIGNMENT_LEFT, 190, 14, Color("cdd8b9"))
		"base_upgrade":
			c.draw_rect(Rect2(p-Vector2(38,25),Vector2(76,46)),Color("2c4140"))
			c.draw_rect(Rect2(p-Vector2(35,29),Vector2(70,40)),Color("8b976d"))
			c.draw_rect(Rect2(p-Vector2(12,43),Vector2(24,26)),Color("485c55"))
			c.draw_line(p+Vector2(-16,-3),p+Vector2(0,-16),Color("e4c676"),4)
			c.draw_line(p+Vector2(0,-16),p+Vector2(16,-3),Color("e4c676"),4)
			c.draw_string(_font,p+Vector2(-40,46),"训练强化台",HORIZONTAL_ALIGNMENT_LEFT,130,13,Color("ddd2a3"))
		"base_deploy":
			c.draw_rect(Rect2(p - Vector2(95, 43), Vector2(190, 89)), Color("2c403b"))
			c.draw_rect(Rect2(p - Vector2(98, 50), Vector2(196, 80)), Color("9b9472"))
			c.draw_rect(Rect2(p - Vector2(90, 44), Vector2(180, 65)), Color("738779"))
			for i in range(7): c.draw_rect(Rect2(p + Vector2(-85 + i * 27, -40), Vector2(1, 55)), Color("8b9c86"))
			for i in range(3): c.draw_rect(Rect2(p + Vector2(-85, -34 + i * 22), Vector2(165, 1)), Color("8b9c86"))
			c.draw_polyline(PackedVector2Array([p + Vector2(-60, 2), p + Vector2(-15, -20), p + Vector2(45, -9), p + Vector2(67, -32)]), Color("d4c48c"), 3)
			for at in [p + Vector2(-60, 2), p + Vector2(-15, -20), p + Vector2(45, -9)]:
				c.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Color("e1cf8b"))
			c.draw_string(_font, p + Vector2(-67, 62), "行动地图 · 出击", HORIZONTAL_ALIGNMENT_LEFT, 190, 16, Color("e1d5a4"))

func _make_raid_spawns()->void:
	var counter:int=0
	var special:bool=zone_id in ["hell","heaven"]
	for building in buildings:
		var r:Rect2=building.rect
		var count:int=8 if special else (5 if zone_id=="dam" else 6)
		for i in range(count):
			# Stable per seed, but some patrol posts are vacant on every new deployment.
			if _rng.randf()<0.23:continue
			var angle:float=TAU*i/count+_rng.randf_range(-0.28,0.28)
			var radius:float=_rng.randf_range(75,150)
			var point:Vector2=_clear_spawn(r.get_center()+Vector2(cos(angle)*(r.size.x/2+radius),sin(angle)*(r.size.y/2+radius)))
			if point.distance_to(spawn_position)<720:continue
			var kind:String=["zombie","stalker","runner","crawler","volatile","screamer","brute","spitter","binder","bombardier","herald","brute"][counter%12]
			if counter%7==2:kind="gunner"
			if special and kind not in ["gunner","spitter"] and counter%3==0:kind="demon" if zone_id=="hell" else "angel"
			_spawns.append({"pos":point,"kind":kind,"spawn_id":str(building.id)+"_patrol_%d"%i})
			counter+=1
	for object in objects:
		if object.get("loot_kind","") in ["secure","signature"] and _rng.randf()>0.12:
			var point:Vector2=_clear_spawn(object.pos+Vector2(_rng.randf_range(-42,42),85))
			if point.distance_to(spawn_position)>=720:_spawns.append({"pos":point,"kind":"elite","spawn_id":str(object.id)+"_guard"})
	var guardians:Array={
		"dam":[[Vector2(2350,1430),"breaker"]],
		"lab":[[Vector2(2080,1280),"toxic"],[Vector2(3890,2040),"frost"]],
		"harbor":[[Vector2(3020,1440),"artillery"],[Vector2(2880,3320),"charger"],[Vector2(4720,2960),"captain"]],
		"hell":[[Vector2(1750,1450),"satan"],[Vector2(3700,2800),"charger"],[Vector2(4700,1400),"artillery"],[Vector2(4700,3800),"inferno"]],
		"heaven":[[Vector2(1550,1800),"michael"],[Vector2(3500,1700),"storm"],[Vector2(3500,4000),"frost"],[Vector2(5350,3100),"seraph"],[Vector2(5500,4250),"sentinel"]]
	}[zone_id]
	if raid_layout_version >= 2:
		guardians = AtlasLayout.REGIONS[zone_id].guardians
	for i in range(guardians.size()):
		var guardian:Array=guardians[i]
		var point:Vector2=_clear_spawn(guardian[0]+Vector2.from_angle(_rng.randf()*TAU)*_rng.randf_range(15,90))
		var variant:String=guardian[1]
		_spawns.append({"pos":point,"kind":"boss","boss_variant":variant,"spawn_id":"boss_"+zone_id+"_%d"%i})
		locations.append({"id":"boss_"+zone_id+"_%d"%i,"name":RaidCatalog.boss_profile(variant).name,"label":"BOSS","pos":point,"variant":variant})

func _draw_raid_terrain(canvas: Node2D) -> void:
	if raid_layout_version >= 2:
		AtlasArt.ground(canvas, self)
		return
	if zone_id == "dam":
		DamArt.ground(canvas, self)
	else:
		RaidArt.ground(canvas, self)

func _draw_raid_fittings(canvas: Node2D) -> void:
	if raid_layout_version >= 2:
		AtlasArt.banks_and_decks(canvas,self)
		return
	if zone_id == "dam":
		DamArt.fittings(canvas,self)
		for bounds: Rect2 in raid_cover:
			DamArt.cover(canvas,bounds)
	else:
		RaidArt.fittings(canvas,self)
	for hazard: Dictionary in raid_hazards:
		AtlasArt._hazard(canvas,hazard)
		var is_hot: bool = hazard.get("kind","") == "heat"
		canvas.draw_string(_font,hazard.pos+Vector2(-28,hazard.radius+20),
				"灼热区" if is_hot else "污染区",HORIZONTAL_ALIGNMENT_LEFT,100,14,
				Color("edc48c") if is_hot else Color("d5e9a3"))

func _draw_environment_details(c: Node2D) -> void:
	# Purely visual, deterministic marks. Never consumes the world's gameplay RNG.
	var urban := zone_id in ["city", "lab", "harbor", "dam","hell","heaven"]
	for line in road_points:
		var short_path: bool = line.size() == 2 and line[0].distance_to(line[1]) < 650
		var width: float = (82 if line.size() > 2 else 50) if zone_id in RAID_ZONES else (124 if zone_id == "city" and not short_path else 54)
		var cracks := PackedVector2Array()
		var highlights := PackedVector2Array()
		for k in range(line.size() - 1):
			var delta: Vector2 = line[k + 1] - line[k]
			var direction := delta.normalized()
			var side := Vector2(-direction.y, direction.x)
			for i in range(1, int(delta.length() / 54.0)):
				var center: Vector2 = line[k] + direction * i * 54.0
				var sign_value: float = 1 if i % 2 else -1
				var edge := (center + side * sign_value * (width * 0.5 - 3)).snapped(Vector2(2, 2))
				cracks.append(edge - direction * 7); cracks.append(edge + direction * (4 + i % 7))
				highlights.append(edge + side * sign_value * 5); highlights.append(edge + side * sign_value * 5 + direction * 10)
				if i % 5 == 1:
					var at := center + side * float((i * 7) % 22 - 11)
					cracks.append(at); cracks.append(at + direction * 11 + side * 4)
					cracks.append(at + direction * 11 + side * 4); cracks.append(at + direction * 16 - side * 3)
		if not cracks.is_empty():
			c.draw_multiline(cracks, Color("394e4c") if urban else Color("777b5f"), 2)
			c.draw_multiline(highlights, Color("a8af98") if urban else Color("a59b7c"), 2)
	for index in range(buildings.size()):
		var b: Dictionary = buildings[index]
		var r: Rect2 = b.rect
		# Architectural shadow falls consistently toward the lower right.
		c.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x, r.position.y), Vector2(r.end.x + 22, r.position.y + 18), r.end + Vector2(28, 28), Vector2(r.position.x + 22, r.end.y + 28), Vector2(r.position.x, r.end.y)]), Color(0.04, 0.11, 0.12, 0.25))
		c.draw_rect(Rect2(r.position - Vector2(5, 4), r.size + Vector2(10, 8)), Color(0.10, 0.18, 0.16, 0.18), false, 5)
		var p := Vector2(r.end.x - 25, r.end.y + 32)
		# Drain grille, fallen paper and a short utility lamp beside the facade.
		c.draw_rect(Rect2(p + Vector2(-23, 10), Vector2(36, 15)), Color("465b56"))
		for bar in range(6): c.draw_rect(Rect2(p + Vector2(-20 + bar * 5, 12), Vector2(2, 10)), Color("8b9a86"))
		c.draw_rect(Rect2(p + Vector2(-50, 19), Vector2(11, 7)), Color("b8b6a0"))
		c.draw_rect(Rect2(p + Vector2(-48, 20), Vector2(6, 1)), Color("788477"))
		if index % 2 == 0:
			c.draw_line(p + Vector2(22, -8), p + Vector2(43, 12), Color(0.05, 0.12, 0.12, 0.28), 5)
			c.draw_rect(Rect2(p + Vector2(20, -35), Vector2(5, 38)), Color("3a514f"))
			c.draw_rect(Rect2(p + Vector2(15, -39), Vector2(22, 7)), Color("cad1b3") if zone_id == "lab" else Color("c7b27d"))
			c.draw_rect(Rect2(p + Vector2(18, -37), Vector2(16, 3)), Color("f1dc9b"))
			c.draw_rect(Rect2(p + Vector2(19, 1), Vector2(10, 4)), Color("6c8072"))
		if urban:
			var edge := Vector2(r.position.x + 12, r.end.y + 12)
			for stripe in range(5):
				c.draw_line(edge + Vector2(stripe * 13, 0), edge + Vector2(stripe * 13 + 7, 9), Color("c6b884") if zone_id != "lab" else Color("b7ccbd"), 4)
			if index % 3 == 0:
				c.draw_rect(Rect2(p + Vector2(-14, -2), Vector2(10, 8)), Color("86664f"))
				c.draw_rect(Rect2(p + Vector2(-13, -9), Vector2(8, 8)), Color("c48b59"))
				c.draw_rect(Rect2(p + Vector2(-13, -6), Vector2(8, 2)), Color("e5cf99"))
	if zone_id == "dam":
		for x in [1080, 1320, 2240, 2460]:
			c.draw_rect(Rect2(x, 1137, 24, 5), Color("3b514e"))
			c.draw_rect(Rect2(x + 8, 1110, 4, 28), Color("526a62"))
			c.draw_rect(Rect2(x + 3, 1106, 16, 6), Color("d6d4ac"))
		for x in [1255, 1485, 1715, 1945, 2175]:
			c.draw_rect(Rect2(x, 1080, 3, 40), Color("344f4e"))
			for mark in range(4): c.draw_rect(Rect2(x + 4, 1085 + mark * 8, 7, 2), Color("c4d2bc"))
	elif zone_id == "harbor":
		for p in [Vector2(3215, 1350), Vector2(3210, 1940), Vector2(2840, 2210)]:
			c.draw_rect(Rect2(p - Vector2(15, 10), Vector2(40, 28)), Color("3e5350"))
			c.draw_arc(p, 13, 0, TAU, 12, Color("b19c6d"), 3)
			c.draw_arc(p + Vector2(6, 3), 8, 0, TAU, 10, Color("c8b783"), 2)
			c.draw_rect(Rect2(p + Vector2(18, -18), Vector2(6, 30)), Color("8d7255"))
	elif zone_id == "lab":
		for p in [Vector2(1530, 1180), Vector2(2270, 1820), Vector2(2820, 1190)]:
			c.draw_rect(Rect2(p + Vector2(-18, -4), Vector2(36, 8)), Color("3d5658"))
			c.draw_rect(Rect2(p + Vector2(-15, -19), Vector2(30, 15)), Color("aebf9d"))
			c.draw_rect(Rect2(p + Vector2(-12, -17), Vector2(24, 11)), Color("526e69"))
			c.draw_line(p + Vector2(-8, -15), p + Vector2(8, -8), Color("d6cf84"), 3)
