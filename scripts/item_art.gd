class_name ItemArt
extends RefCounted
## Shared authored pixel silhouettes. Grid, gear cards, catalogue and drag ghosts use identical art.
const Elemental = preload("res://scripts/elemental_art.gd")
const MEDICINE_ART := preload("res://assets/ui/medical/medicine.png")
const MEDICINE_SPRITES := ["bandage","medkit","trauma_kit","adrenaline","painkiller","regeneration","regen_stim","surge_stim","guard_stim","phoenix_stim","titan_stim","focus_stim"]
const PRISM_MEDICINE_SPRITES := {"prism_guard_stim":"titan_stim","prism_power_stim":"focus_stim","prism_speed_stim":"surge_stim","prism_tempo_stim":"phoenix_stim"}
const SIGNATURE_COLLECTIBLE_ART := preload("res://assets/ui/raid_signature_collectibles.png")
const SIGNATURE_COLLECTIBLE_SPRITES := ["dam_tidal_prism","dam_abyss_rotor","lab_quantum_seed","lab_phase_lattice","harbor_signal_heart","harbor_leviathan_chart"]
const CONTAINER_RELIC_ART := preload("res://assets/ui/aftertide/container_relics.webp")
const DEPTH_TROPHY_ART := preload("res://assets/ui/aftertide/depth_trophies.webp")
const CURIO_ART := preload("res://assets/ui/aftertide/curio_relics.webp")
const COMMON_SALVAGE_ART := preload("res://assets/ui/aftertide/common_salvage.png")
const COMMON_SALVAGE_SPRITES := [
	"gold_salvage_satellite_model","gold_salvage_field_telescope","gold_salvage_gyro_rangefinder","gold_salvage_access_fob",
	"gold_salvage_coolant_impeller","gold_salvage_marine_compass","red_salvage_quantum_computer","red_salvage_mechanical_virus",
	"red_salvage_fusion_catalyst","red_salvage_flight_recorder","red_salvage_gravimeter","red_salvage_split_chronometer",
]
const CONTAINER_RELICS := ["relic_ventilator","relic_holo_therapy","relic_gyro_sight","relic_optical_bench","relic_stamp_die","relic_spectrograph","relic_wafer","relic_photon_clock","relic_route_seal","relic_light_folio"]
const FIELD_ART := preload("res://assets/ui/harbor_gear/field_kit.webp")
const MODULE_ART := preload("res://assets/ui/harbor_gear/modules.webp")
const OUTFITTER_ART := preload("res://assets/ui/harbor_gear/outfitter.webp")
const OUTFITTER_SPRITES := {
	"jacket":0, "vest":1, "helmet":2, "reinforced_pack":3, "survey_pack":4,
	"assault_rig":5, "padded_legs":7, "tactical_legs":8,
	"armored_legs":9, "stellar_heart":10, "stellar_tear":11,
}
const FIELD_SPRITES := {
	"light_pack":0, "hiking_pack":1, "military_pack":2, "expedition_pack":3, "cargo_pack":4,
	"light_rig":5, "tactical_rig":6, "cap":8, "ballistic_helmet":9,
	"heavy_helmet":10, "tactical_vest":11, "plate_carrier":12, "heavy_legs":13,
	"medkit":14, "trauma_kit":15, "bandage":16, "phoenix_stim":17, "rope":22,
	"ammo_9mm":18, "ammo_45":18, "ammo_57":18, "ammo_556":19, "ammo_762":19,
	"ammo_762n":19, "ammo_12g":20, "ammo_338":21, "ammo_50bmg":21,
}
const MODULE_SPRITES := {"protection_card":4, "common_engraved_watch":14, "common_desk_radio":15, "common_pocket_camera":16, "common_evacuation_map":18}
const TREASURE_ART := preload("res://assets/ui/harbor_gear/harbor-treasures.webp")
const VALUABLE_ART := preload("res://assets/ui/harbor_gear/harbor-valuables.png")
const VALUABLE_SPRITES := [
	"gold_ceremonial_goblet", "gold_engraved_spoon", "gold_rtx3090",
	"gold_harbor_whistle", "gold_pocket_lighter", "red_rtx5090",
	"red_dongdong_card", "red_royal_timepiece", "red_ruby_seal",
]
const MERIDIAN_ART := preload("res://assets/ui/harbor_gear/meridian-relics.webp")
const MERIDIAN_SPRITES := ["common_ticket_lamp","common_tide_plate","gold_meridian_dial","gold_tide_ruler","rainbow_riemann","rainbow_tide_knot"]
const HARDWARE_ART := preload("res://assets/ui/harbor_gear/harbor-hardware.png")
const HARDWARE_SPRITES := ["rainbow_gpu10090", "gold_blown_i7", "red_i9"]
const DAILY_ART := preload("res://assets/ui/harbor_gear/harbor-daily.webp")
const RELIC_ART := preload("res://assets/ui/harbor_gear/harbor-relics.webp")
const ARCHIVE_ART := preload("res://assets/ui/harbor_gear/harbor-archive.webp")
const ARCHIVE_SYMBOLS := {
	"coin":0, "slide":1, "vial":2, "prism":3, "lens":4, "cooler":5,
	"trophy":6, "array":7, "chest":8, "turbine":9, "crystal_case":10, "navigation":11,
	"rangefinder":12, "laser":13, "analyzer":14, "coral":15, "rack":16, "plate":17,
	"core":18, "feather":19, "astrolabe":20, "sunshard":21, "blueprint":22, "mechanical_seal":23,
}
const RELIC_SYMBOLS := {
	"cinder_core":0, "ember_hourglass":1, "zero_halo":2, "dawn_seed":3,
	"crown":4, "bell":5, "seal":6, "heart":7, "badge":8, "dish":9,
	"sprout":10, "halo":11,
}
const TREASURE_SYMBOLS := {
	"ingot":0, "diving_helmet":1, "waterwheel":2, "dna":3, "microscope":4,
	"quantum_cube":5, "gold_record":6, "ship_bottle":7, "sextant":8, "horn_idol":9,
	"furnace_key":10, "reliquary":11, "harp":12, "orrery":13, "censer":14,
	"statue":15, "clock":16, "photo":17, "compass":18,
}
const DAILY_SYMBOLS := {
	"mug":0, "soap":1, "book":2, "cable":3, "case":4,
	"pen":5, "torch":6, "chart":7, "chip":8, "gauge":9,
	"antenna":10, "archive":11, "radio":12, "keyring":13, "letters":14,
	"mask":15, "camera":16, "film_camera":16, "caliper":17, "recorder":18, "binocular":19,
}
const MOUNT_SPRITES := {"optic":5, "grip":6, "muzzle":7, "stock":8, "magazine":9, "light":10, "laser":11, "riser":12, "barrel":13}
const CHIP_SPRITES := {"armor":0, "storage":1, "melee":2, "ranged":3}
const CAR_MODEL_ART := preload("res://assets/ui/harbor_gear/harbor-car-models.png")
# Row-major order in each source atlas.
const CAR_MODEL_SPRITES := [
	"car_m4", "car_911", "car_db12", "car_mc20", "car_r8",
	"car_sf90xx", "car_spectre", "car_one77", "car_nsx", "car_revuelto",
	"car_valkyrja", "car_veneno", "car_zonda", "car_tourbillon",
]
const CAR_MODEL_GOLD_RED_ART := preload("res://assets/ui/harbor_gear/harbor-car-models-gold-red.png")
const CAR_MODEL_GOLD_RED_SPRITES := [
	"car_emira", "car_gt", "car_i8", "car_u9",
	"car_720s", "car_296gtb", "car_911gt3rs", "car_f8", "car_urus", "car_purosangue", "car_ep9",
]
const CAR_MODEL_RAINBOW_ART := preload("res://assets/ui/harbor_gear/harbor-car-models-rainbow.png")
const CAR_MODEL_RAINBOW_SPRITES := [
	"car_w1", "car_f80", "car_918", "car_evija", "car_chiron", "car_agera", "car_jesko",
]
const MeleeArt := preload("res://scripts/melee_art.gd")
const CollectibleFrames := preload("res://scripts/collectible_illustration_frames.gd")
const KEEPSAKE_ART := preload("res://assets/ui/harbor_gear/harbor-keepsakes.png")
const KEEPSAKE_SPRITES := ["global_gold_lighthouse_pin", "global_gold_harmonica", "global_gold_enamel_box",
	"global_gold_pocketwatch", "global_gold_oil_lamp", "global_gold_phonograph"]
const MEME_SPRITES := ["meme_nailong", "meme_dolphin_lulu", "meme_kunkun", "meme_blade_shield"]
const MEME_ART := preload("res://assets/ui/meme_collectibles_20.png")

static func _paint_sprite(canvas: CanvasItem, area: Rect2, index: int, atlas: Texture2D, columns: int, rows: int, rotated: bool, alpha: float) -> bool:
	if index < 0:
		return false
	var cell := Vector2(atlas.get_size()) / Vector2(columns, rows)
	var source := Rect2(Vector2(index % columns, int(index / columns)) * cell, cell).grow(-3)
	var frames: Array = CollectibleFrames.FRAMES.get(atlas.resource_path, [])
	var illustrated: bool = index < frames.size() and frames[index].has_area()
	if illustrated:
		source = frames[index]
	var proportions := source.size if illustrated else Vector2.ONE
	var bounds := Vector2(proportions.y, proportions.x) if rotated else proportions
	var padding := 0.90 if illustrated else 0.99
	var extent := proportions * minf(area.size.x / bounds.x, area.size.y / bounds.y) * padding
	var target := Rect2(-extent * 0.5, extent)
	var angle := PI * 0.5 if rotated else 0.0
	if illustrated:
		# Directional contact shadow stays in screen space when the object rotates.
		var drop := clampf(minf(area.size.x, area.size.y) * 0.022, 0.6, 2.5)
		canvas.draw_set_transform(area.get_center() + Vector2(drop * 0.6, drop), angle)
		canvas.draw_texture_rect_region(atlas, target, source, Color(0.08, 0.13, 0.14, alpha * 0.48), false, true)
	canvas.draw_set_transform(area.get_center(), angle)
	canvas.draw_texture_rect_region(atlas, target, source, Color(1.0, 1.0, 1.0, alpha), false, true)
	canvas.draw_set_transform(Vector2.ZERO)
	return true

static func rainbow_color(offset: float=0.0) -> Color:
	return Color.from_hsv(fposmod(float(Time.get_ticks_msec())/7000.0+offset,1.0),0.48,1.0)

const NIGHT_TREASURE_ATLAS := "res://assets/ui/aftertide/night_treasures.png"
const NIGHT_TREASURE_IDS := ["night_lantern","night_pumpkin","night_hat","night_candy","night_compass","night_bell"]
static var _night_treasures: Texture2D

static func _night_treasure(canvas: CanvasItem, area: Rect2, id: String, rotated: bool, alpha: float) -> bool:
	var slot := NIGHT_TREASURE_IDS.find(id)
	if slot<0:return false
	if _night_treasures==null and ResourceLoader.exists(NIGHT_TREASURE_ATLAS):_night_treasures=load(NIGHT_TREASURE_ATLAS)
	return _night_treasures!=null and _paint_sprite(canvas,area,slot,_night_treasures,3,2,rotated,alpha)

static func display_color(entry: Dictionary) -> Color:
	return rainbow_color() if GameCatalog.quality_tier(entry)==6 else GameCatalog.quality_color(entry)

static func quality_frame(canvas: CanvasItem,rect: Rect2,entry: Dictionary,alpha: float=1.0) -> void:
	var element:=Elemental.element(entry)
	if not element.is_empty():
		Elemental.frame(canvas,rect,element,alpha,GameCatalog.Elemental.stage(entry))
		return
	if GameCatalog.quality_tier(entry) == 6:
		prism_border(canvas,rect,alpha)
		return
	var edge := minf(11.0, minf(rect.size.x, rect.size.y) * 0.32)
	var accent := Color(GameCatalog.quality_color(entry), alpha)
	canvas.draw_rect(rect, Color(accent, 0.25 * alpha), false, 1)
	canvas.draw_polyline(PackedVector2Array([rect.position + Vector2(0, edge), rect.position, rect.position + Vector2(edge, 0)]), accent, 2)
	canvas.draw_polyline(PackedVector2Array([rect.end - Vector2(edge, 0), rect.end, rect.end - Vector2(0, edge)]), accent, 2)

static func prism_border(canvas: CanvasItem, rect: Rect2, alpha: float = 1.0) -> void:
	if minf(rect.size.x,rect.size.y) < 6.0:
		return
	var border := rect.grow(-1.5)
	var corners := [border.position, Vector2(border.end.x,border.position.y), border.end, Vector2(border.position.x,border.end.y)]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var phase := fposmod(float(Time.get_ticks_msec()) / 11500.0, 1.0)
	for side in range(4):
		var start: Vector2 = corners[side]
		var finish: Vector2 = corners[(side + 1) % 4]
		for step in range(3):
			points.append(start.lerp(finish,float(step) / 3.0))
			var hue := fposmod(phase + float(side * 3 + step) / 12.0, 1.0)
			colors.append(Color.from_hsv(hue,0.59,1.0,alpha))
	points.append(points[0])
	colors.append(colors[0])
	var width := clampf(minf(rect.size.x,rect.size.y) * 0.13,2.0,3.2)
	canvas.draw_rect(border, Color(0.74,0.98,0.96,alpha * 0.24), false, width + 2.0)
	canvas.draw_polyline_colors(points, colors, width, true)

static func _pixel(canvas: CanvasItem, rect: Rect2, color: Color, alpha: float=1.0) -> void:
	color.a*=alpha
	canvas.draw_rect(rect,color)

static func _line(canvas: CanvasItem,a: Vector2,b: Vector2,color: Color,width: float=2,alpha:float=1.0) -> void:
	color.a*=alpha;canvas.draw_line(a,b,color,width,false)

static func _poly(canvas: CanvasItem,points: Array,color: Color,alpha:float=1.0) -> void:
	color.a*=alpha;canvas.draw_colored_polygon(PackedVector2Array(points),color)

static func _talent_material(canvas: CanvasItem, id: String, alpha: float) -> void:
	match id:
		"car_upgrade_gold","car_upgrade_red":
			_car_upgrade_chip(canvas,id=="car_upgrade_red",alpha)
		"secure_case_core":
			_poly(canvas,[Vector2(-14,-8),Vector2(-6,-14),Vector2(8,-14),Vector2(14,-8),Vector2(14,8),Vector2(7,14),Vector2(-7,14),Vector2(-14,8)],Color("18262e"),alpha)
			_poly(canvas,[Vector2(-12,-7),Vector2(-5,-12),Vector2(7,-12),Vector2(12,-7),Vector2(12,7),Vector2(6,12),Vector2(-6,12),Vector2(-12,7)],Color("64706a"),alpha)
			_poly(canvas,[Vector2(-10,-7),Vector2(-5,-10),Vector2(6,-10),Vector2(9,-7),Vector2(9,7),Vector2(5,10),Vector2(-6,10),Vector2(-10,6)],Color("2b383d"),alpha)
			_parts(canvas,[[-14,-8,4,3],[10,-8,4,3],[-14,5,4,3],[10,5,4,3],[-5,-13,11,3],[-5,10,11,3]],Color("b58c57"),alpha)
			_poly(canvas,[Vector2(-6,-4),Vector2(-2,-8),Vector2(4,-7),Vector2(7,-3),Vector2(6,5),Vector2(1,8),Vector2(-6,5)],Color("91433e"),alpha)
			_poly(canvas,[Vector2(-4,-3),Vector2(0,-6),Vector2(5,-3),Vector2(3,4),Vector2(-2,5)],Color("f5816d"),alpha)
			_pixel(canvas,Rect2(-2,-3,4,4),Color("ffe1a7"),alpha)
		"awaken_stone":
			_poly(canvas,[Vector2(-9,-12),Vector2(4,-15),Vector2(13,-8),Vector2(14,3),Vector2(6,13),Vector2(-4,15),Vector2(-14,5),Vector2(-13,-4)],Color("24354d"),alpha)
			_poly(canvas,[Vector2(-9,-10),Vector2(3,-13),Vector2(10,-8),Vector2(2,-5),Vector2(-9,-3)],Color("badff0"),alpha)
			_poly(canvas,[Vector2(-9,-10),Vector2(-9,-3),Vector2(0,3),Vector2(-7,9),Vector2(-12,4)],Color("54b59f"),alpha)
			_poly(canvas,[Vector2(-9,-3),Vector2(2,-5),Vector2(5,3),Vector2(0,3)],Color("c9eee5"),alpha)
			_poly(canvas,[Vector2(2,-5),Vector2(10,-8),Vector2(12,2),Vector2(5,3)],Color("9c8bd2"),alpha)
			_poly(canvas,[Vector2(5,3),Vector2(12,2),Vector2(5,11),Vector2(-3,13),Vector2(-7,9)],Color("c68db9"),alpha)
			_poly(canvas,[Vector2(0,3),Vector2(5,3),Vector2(-7,9)],Color("eac99a"),alpha)
			_pixel(canvas,Rect2(1,-9,2,6),Color("f4f4e7"),alpha)
			_pixel(canvas,Rect2(-1,-7,6,2),Color("f4f4e7"),alpha)
			_pixel(canvas,Rect2(9,-13,2,2),Color("b6eee3"),alpha)
			_pixel(canvas,Rect2(-13,10,2,2),Color("dbaed3"),alpha)
		"talent_medic_filter":
			_pixel(canvas,Rect2(-10,-14,20,28),Color("2b4748"),alpha)
			_pixel(canvas,Rect2(-8,-15,16,5),Color("a0b6a3"),alpha)
			_pixel(canvas,Rect2(-8,10,16,5),Color("526a65"),alpha)
			_pixel(canvas,Rect2(-7,-8,14,16),Color("6e9c84"),alpha)
			for x in [-5,0,5]:
				_pixel(canvas,Rect2(x,-8,2,16),Color("374b44"),alpha)
			_pixel(canvas,Rect2(-6,-6,12,2),Color("b4cdae"),alpha)
		"talent_blink_capacitor":
			_pixel(canvas,Rect2(-5,-15,10,4),Color("709bb2"),alpha)
			_pixel(canvas,Rect2(-11,-11,22,22),Color("526179"),alpha)
			_pixel(canvas,Rect2(-8,-8,16,16),Color("242f52"),alpha)
			_pixel(canvas,Rect2(-5,-6,10,12),Color("606ed1"),alpha)
			_pixel(canvas,Rect2(-2,-5,4,10),Color("adc0f8"),alpha)
			for x in [-7,0,7]:
				_pixel(canvas,Rect2(x-1,11,2,5),Color("aabac4"),alpha)
		"talent_monkey_seal":
			_poly(canvas,[Vector2(-10,-12),Vector2(9,-12),Vector2(13,-7),Vector2(13,8),Vector2(8,13),Vector2(-9,13),Vector2(-13,8),Vector2(-13,-8)],Color("704937"),alpha)
			_pixel(canvas,Rect2(-9,-10,18,20),Color("ad764f"),alpha)
			_pixel(canvas,Rect2(-7,-9,14,1),Color("e4bb78"),alpha)
			_pixel(canvas,Rect2(-6,-6,12,12),Color("593e34"),alpha)
			_pixel(canvas,Rect2(-4,-4,8,2),Color("b88456"),alpha)
			_pixel(canvas,Rect2(-4,2,8,2),Color("b88456"),alpha)
			_pixel(canvas,Rect2(-1,-4,2,8),Color("dfb577"),alpha)
		"talent_dualgun_supply":
			for x in [-8,3]:
				_pixel(canvas,Rect2(x,-11,6,21),Color("69504a"),alpha)
				_pixel(canvas,Rect2(x+1,-8,4,12),Color("c98c5e"),alpha)
				_pixel(canvas,Rect2(x+1,-12,4,4),Color("eea576"),alpha)
				_pixel(canvas,Rect2(x,7,6,3),Color("e1bd86"),alpha)
		"talent_xuanwu_plate":
			_poly(canvas,[Vector2(0,-14),Vector2(12,-8),Vector2(11,5),Vector2(0,14),Vector2(-11,5),Vector2(-12,-8)],Color("5e8d80"),alpha)
			_poly(canvas,[Vector2(0,-10),Vector2(8,-6),Vector2(7,4),Vector2(0,10),Vector2(-7,4),Vector2(-8,-6)],Color("2a494b"),alpha)
			_line(canvas,Vector2(-4,0),Vector2(0,4),Color("a6cfb4"),2,alpha)
			_line(canvas,Vector2(0,4),Vector2(6,-4),Color("a6cfb4"),2,alpha)
		"talent_medic_stat","talent_blink_stat","talent_monkey_stat","talent_dualgun_stat","talent_xuanwu_stat":
			var tint := Color(str({"talent_medic_stat":"98cbb3","talent_blink_stat":"a2b9ec","talent_monkey_stat":"e2ae79","talent_dualgun_stat":"e68660","talent_xuanwu_stat":"75c6b8"}[id]))
			_pixel(canvas,Rect2(-10,-11,20,22),Color("334b54"),alpha)
			_pixel(canvas,Rect2(-7,-13,14,3),tint.darkened(.4),alpha)
			_pixel(canvas,Rect2(-7,10,14,3),tint.darkened(.4),alpha)
			_pixel(canvas,Rect2(-7,-7,14,14),Color("20313c"),alpha)
			_pixel(canvas,Rect2(-5,-4,10,2),tint,alpha)
			_pixel(canvas,Rect2(-5,0,10,2),tint,alpha)
			_pixel(canvas,Rect2(-5,4,7,2),tint.darkened(.15),alpha)

static func _car_upgrade_chip(canvas: CanvasItem, high_grade: bool, alpha: float) -> void:
	var bevel := Color("7bd9dd" if high_grade else "d99d60")
	var rim := Color("b89bd7" if high_grade else "9c5948")
	var die := Color("ba5462" if high_grade else "cca250")
	var pale := Color("ffe0bd" if high_grade else "fff0b2")
	var case_shape := [Vector2(-13,-10),Vector2(-9,-14),Vector2(10,-14),Vector2(14,-10),Vector2(14,8),Vector2(8,14),Vector2(-9,14),Vector2(-13,10)]
	for contact in [-9,-5,-1,3,7]:
		_pixel(canvas,Rect2(contact,-16,2,4),Color("a48865"),alpha)
		_pixel(canvas,Rect2(contact,12,2,4),Color("c1a47d"),alpha)
		_pixel(canvas,Rect2(-16,contact,4,2),Color("c1a47d"),alpha)
		_pixel(canvas,Rect2(12,contact,4,2),Color("a48865"),alpha)
	_poly(canvas,case_shape,Color("18262f"),alpha)
	_line(canvas,Vector2(-12,-10),Vector2(-9,-13),bevel,2,alpha)
	_line(canvas,Vector2(-9,-13),Vector2(10,-13),bevel,2,alpha)
	_line(canvas,Vector2(13,-9),Vector2(13,8),rim,2,alpha)
	_line(canvas,Vector2(8,13),Vector2(-9,13),rim,2,alpha)
	_pixel(canvas,Rect2(-10,-9,20,18),Color("354552"),alpha)
	_pixel(canvas,Rect2(-8,-7,16,14),Color("1c2b36"),alpha)
	for x in [-9,8]:
		for y in [-9,7]:_pixel(canvas,Rect2(x,y,2,2),bevel,alpha)
	_poly(canvas,[Vector2(-6,-2),Vector2(0,-8),Vector2(7,-2),Vector2(7,4),Vector2(1,8),Vector2(-6,4)],die,alpha)
	_poly(canvas,[Vector2(-4,1),Vector2(0,-4),Vector2(5,1),Vector2(3,2),Vector2(0,0),Vector2(-3,2)],pale,alpha)
	if high_grade:_line(canvas,Vector2(-3,4),Vector2(3,4),Color("a9eddf"),2,alpha)

static func paint(canvas: CanvasItem, area: Rect2, item: Dictionary, data: Dictionary, font: Font, alpha: float=1.0, grid_cell: float=0.0) -> void:
	if item.get("operator_weapon",false):
		preload("res://scripts/operator_weapon_art.gd").paint_icon(canvas,area,alpha)
		return
	var kind: String = data.get("kind", "material")
	var id: String = item.id
	var rotated: bool = item.get("rotated",false)
	if data.has("forge_region") and kind!="gun":
		preload("res://scripts/forge_gear_art.gd").paint_icon(canvas,area,data,rotated,alpha,grid_cell)
		return
	if data.has("curio_sprite"):
		_paint_sprite(canvas,area,int(data.curio_sprite),CURIO_ART,4,8,rotated,alpha)
		return
	if data.has("trophy_sprite"):
		_paint_sprite(canvas,area,int(data.trophy_sprite),DEPTH_TROPHY_ART,4,5,rotated,alpha)
		return
	if id in CONTAINER_RELICS:
		_paint_sprite(canvas,area,CONTAINER_RELICS.find(id),CONTAINER_RELIC_ART,2,5,rotated,alpha)
		return
	if id in Elemental.CORES:
		_paint_sprite(canvas,area,Elemental.CORES.find(id),Elemental.CORE_ATLAS,5,1,rotated,alpha)
		return
	if _night_treasure(canvas,area,id,rotated,alpha):return
	if OUTFITTER_SPRITES.has(id):
		_paint_sprite(canvas, area, OUTFITTER_SPRITES[id], OUTFITTER_ART, 4, 3, rotated, alpha)
		return
	if FIELD_SPRITES.has(id):
		_paint_sprite(canvas, area, FIELD_SPRITES[id], FIELD_ART, 6, 4, rotated, alpha)
		if kind == "ammo":
			canvas.draw_rect(Rect2(area.position + Vector2(1, area.size.y-2), Vector2(minf(14, area.size.x*.52), 2)), Color(display_color(item),alpha))
		return
	var module: int = MODULE_SPRITES.get(id, -1)
	if kind == "attachment":
		module = MOUNT_SPRITES.get(data.get("slot", ""), -1)
	elif kind == "plugin":
		module = CHIP_SPRITES.get(GameCatalog.plugin_group(item), -1)
	if module >= 0:
		_paint_sprite(canvas, area, module, MODULE_ART, 5, 4, rotated, alpha)
		if kind == "attachment" and GameCatalog.attachment_tier(id) == GameCatalog.PRISM_ATTACHMENT_TIER:
			var emblem_size := minf(area.size.x,area.size.y)*0.15
			var center := area.get_center()+Vector2.ONE*emblem_size*1.8
			var points := PackedVector2Array([center-Vector2(0,emblem_size),center+Vector2(emblem_size,0),center+Vector2(0,emblem_size),center-Vector2(emblem_size,0)])
			canvas.draw_polygon(points,PackedColorArray([Color("fff3c2",alpha),Color("b685ec",alpha),Color("4e83a6",alpha),Color("91f1d0",alpha)]))
		if kind == "plugin":
			var side := minf(area.size.x,area.size.y)*0.40
			var center := area.get_center()+Vector2.ONE*side*.60
			canvas.draw_circle(center,side*.55,Color("14252d",alpha))
			canvas.draw_set_transform(center,0,Vector2.ONE*side/22)
			preload("res://scripts/item_models41.gd").chip_mark(canvas,id,display_color(item),alpha)
			canvas.draw_set_transform(Vector2.ZERO)
		return
	if kind=="medicine":
		var syringe_sprite := MEDICINE_SPRITES.find(PRISM_MEDICINE_SPRITES.get(id,id))
		if data.get("buff","")=="assault" and not PRISM_MEDICINE_SPRITES.has(id):
			syringe_sprite=MEDICINE_SPRITES.find("focus_stim" if id=="ember_stim" else "surge_stim")
		if _paint_sprite(canvas,area,syringe_sprite,MEDICINE_ART,4,3,rotated,alpha):return
	if id == "awaken_stone":
		_paint_sprite(canvas, area, 19, TREASURE_ART, 5, 4, rotated, alpha)
		return
	if kind == "collectible" or data.get("contract_cargo",false):
		if _paint_sprite(canvas,area,MEME_SPRITES.find(id),MEME_ART,2,2,rotated,alpha):return
		if _paint_sprite(canvas,area,KEEPSAKE_SPRITES.find(id),KEEPSAKE_ART,3,2,rotated,alpha):return
		if _paint_sprite(canvas,area,COMMON_SALVAGE_SPRITES.find(id),COMMON_SALVAGE_ART,4,3,rotated,alpha):return
		if data.get("car_model", false):
			if _paint_sprite(canvas, area, CAR_MODEL_SPRITES.find(id), CAR_MODEL_ART, 4, 4, rotated, alpha):
				return
			if _paint_sprite(canvas, area, CAR_MODEL_GOLD_RED_SPRITES.find(id), CAR_MODEL_GOLD_RED_ART, 4, 3, rotated, alpha):
				return
			if _paint_sprite(canvas, area, CAR_MODEL_RAINBOW_SPRITES.find(id), CAR_MODEL_RAINBOW_ART, 4, 2, rotated, alpha):
				return
		if _paint_sprite(canvas, area, MERIDIAN_SPRITES.find(id), MERIDIAN_ART, 3, 2, rotated, alpha):return
		if _paint_sprite(canvas, area, VALUABLE_SPRITES.find(id), VALUABLE_ART, 3, 3, rotated, alpha):
			return
		if _paint_sprite(canvas, area, HARDWARE_SPRITES.find(id), HARDWARE_ART, 3, 1, rotated, alpha):
			return
		if _paint_sprite(canvas, area, SIGNATURE_COLLECTIBLE_SPRITES.find(id), SIGNATURE_COLLECTIBLE_ART, 3, 2, rotated, alpha):
			return
		var symbol := _symbol(id, data)
		if _paint_sprite(canvas, area, RELIC_SYMBOLS.get(symbol, -1), RELIC_ART, 4, 3, rotated, alpha):
			return
		if _paint_sprite(canvas, area, TREASURE_SYMBOLS.get(symbol, -1), TREASURE_ART, 5, 4, rotated, alpha):
			return
		if _paint_sprite(canvas, area, DAILY_SYMBOLS.get(symbol, -1), DAILY_ART, 5, 4, rotated, alpha):
			return
		if _paint_sprite(canvas, area, ARCHIVE_SYMBOLS.get(symbol, -1), ARCHIVE_ART, 6, 4, rotated, alpha):
			return
	if kind=="gun":
		preload("res://scripts/skin_art.gd").paint(canvas,area,item,alpha)
		return
	if kind=="melee":
		MeleeArt.paint_icon(canvas,area,id,rotated,alpha,grid_cell,GameCatalog.LightsaberModes.mode(item))
		return
	var native_size := Vector2(32, 32)
	if kind=="gun":
		match str(data.get("gun_class","ar")):
			"pistol":native_size=Vector2(42,34)
			"smg":native_size=Vector2(60,34)
			"dmr","sniper":native_size=Vector2(78,30)
			"machinegun":native_size=Vector2(80,38)
			"shotgun":native_size=Vector2(74,28)
			_:native_size=Vector2(68,32)
	if id=="compound_bow":native_size=Vector2(38,74)
	if kind=="equipment" and data.get("slot","")=="backpack":native_size=Vector2(44,60)
	if kind=="equipment" and data.get("slot","")=="rig":native_size=Vector2(50,40)
	# Include the full authored silhouette around the drawing origin, including
	# heavy shoulder plates and the lower abdominal plate (y=25). Shared bounds
	# within each body slot keep model sizes comparable in grids and drag ghosts.
	if kind=="equipment" and data.has("armor_rank"):
		native_size={"helmet":Vector2(36,40),"vest":Vector2(44,50),"legs":Vector2(32,40)}.get(str(data.slot),Vector2(44,50))
	if id in ["survey_pack","cargo_pack"]:native_size=Vector2(60,72)
	if kind=="collectible":native_size=_collectible_size(id,data)
	if kind=="plugin":native_size=Vector2(36,38)
	if id=="fuel": native_size = Vector2(22, 38)
	var rotated_size := Vector2(native_size.y, native_size.x) if rotated else native_size
	var factor: float = minf(area.size.x / rotated_size.x, area.size.y / rotated_size.y) * 0.85
	canvas.draw_set_transform(area.get_center(), PI / 2.0 if rotated else 0.0, Vector2.ONE * factor)
	var metal := Color("a6b9b5")
	var dark := Color("34474b")
	var wood := Color("b18a61")
	var cloth := Color("8e9c72")
	match kind:
		"gun":
			var profile: String="bow" if id=="compound_bow" else str(data.get("gun_class","ar"))
			var furniture: Color=wood if id in ["akm","sks","mosin","remington870"] else Color("647b75")
			match profile:
				"bow":
					_bow(canvas,alpha)
				"pistol":
					_pixel(canvas,Rect2(-19,-12,36,9),metal,alpha)
					_pixel(canvas,Rect2(16,-10,5,5),dark,alpha)
					_pixel(canvas,Rect2(-17,-3,31,5),dark,alpha)
					_pixel(canvas,Rect2(-15,0,10,17),Color("455953"),alpha)
					_pixel(canvas,Rect2(-5,2,11,8),metal,alpha)
					_pixel(canvas,Rect2(-3,2,7,5),dark,alpha)
					_pixel(canvas,Rect2(10,-14,3,3),dark,alpha)
				"smg":
					_pixel(canvas,Rect2(-28,-5,14,5),furniture,alpha)
					_pixel(canvas,Rect2(-16,-10,35,13),dark,alpha)
					_pixel(canvas,Rect2(-13,-9,29,3),metal,alpha)
					_pixel(canvas,Rect2(18,-7,12,4),metal,alpha)
					_pixel(canvas,Rect2(-13,2,6,12),furniture,alpha)
					if id=="p90":
						_pixel(canvas,Rect2(-23,-6,12,17),furniture,alpha)
						_pixel(canvas,Rect2(-10,-14,26,4),wood,alpha)
					else:_pixel(canvas,Rect2(0,3,6,14),dark,alpha)
				"dmr","sniper":
					_pixel(canvas,Rect2(-37,-4,23,11),furniture,alpha)
					_pixel(canvas,Rect2(-16,-7,31,11),dark,alpha)
					_pixel(canvas,Rect2(-14,-7,29,3),metal,alpha)
					_pixel(canvas,Rect2(14,-5,25,3),metal,alpha)
					_pixel(canvas,Rect2(-13,4,7,10),furniture,alpha)
					_pixel(canvas,Rect2(1,3,7,8 if profile=="dmr" else 4),dark,alpha)
					_pixel(canvas,Rect2(-9,-15,23,6),dark,alpha)
					_pixel(canvas,Rect2(-12,-16,5,8),metal,alpha)
					_pixel(canvas,Rect2(12,-16,5,8),metal,alpha)
					_pixel(canvas,Rect2(-7,-10,3,4),dark,alpha)
				"machinegun":
					_pixel(canvas,Rect2(-38,-5,19,12),furniture,alpha)
					_pixel(canvas,Rect2(-21,-10,39,15),dark,alpha)
					_pixel(canvas,Rect2(-18,-10,33,4),metal,alpha)
					_pixel(canvas,Rect2(17,-6,23,4),metal,alpha)
					_pixel(canvas,Rect2(-7,4,19,15),Color("8d9866"),alpha)
					_pixel(canvas,Rect2(-16,4,6,12),furniture,alpha)
					_pixel(canvas,Rect2(-7,-15,19,3),metal,alpha)
					_pixel(canvas,Rect2(26,-2,3,17),dark,alpha)
					_pixel(canvas,Rect2(30,10,7,3),dark,alpha)
				"shotgun":
					_pixel(canvas,Rect2(-36,-3,23,12),furniture,alpha)
					_pixel(canvas,Rect2(-15,-7,24,10),dark,alpha)
					_pixel(canvas,Rect2(8,-7,29,3),metal,alpha)
					_pixel(canvas,Rect2(7,-2,26,3),dark,alpha)
					_pixel(canvas,Rect2(6,-4,15,8),furniture,alpha)
					_pixel(canvas,Rect2(-12,2,7,11),furniture,alpha)
					_pixel(canvas,Rect2(-11,-7,19,2),metal,alpha)
				_:
					_pixel(canvas,Rect2(-33,-6,18,11),furniture,alpha)
					_pixel(canvas,Rect2(-16,-8,33,11),dark,alpha)
					_pixel(canvas,Rect2(-13,-7,28,3),metal,alpha)
					_pixel(canvas,Rect2(16,-5,18,4),metal,alpha)
					_pixel(canvas,Rect2(-11,2,6,12),furniture,alpha)
					_pixel(canvas,Rect2(2,3,9,13),dark,alpha)
					_pixel(canvas,Rect2(-2,-13,10,5),dark,alpha)

		"talent_material":
			_talent_material(canvas,id,alpha)
		"medicine":
			_pixel(canvas,Rect2(-13,-11,26,23), Color("d9d8bc"), alpha)
			_pixel(canvas,Rect2(-13,-7,26,3), metal, alpha)
			_pixel(canvas,Rect2(-3,-7,6,15), Color("bd6358"), alpha)
			_pixel(canvas,Rect2(-8,-2,16,5), Color("bd6358"), alpha)
		"ammo":
			for x in [-10,0,10]:
				_pixel(canvas,Rect2(x-3,-12,6,25), Color("c6a85e"), alpha)
				_pixel(canvas,Rect2(x-2,-16,4,5), Color("c4805d"), alpha)
			_pixel(canvas,Rect2(-14,12,28,4),GameCatalog.quality_color(item),alpha)
		"collectible":
			_collectible(canvas,item,data,font,alpha)
		"equipment":
			if data.get("slot", "") == "backpack":
				_backpack(canvas,id,alpha)
			elif data.has("armor_rank"):
				_armor(canvas,data,alpha)
			elif data.get("slot","")=="legs":
				_pixel(canvas,Rect2(-12,-14,10,28),cloth,alpha);_pixel(canvas,Rect2(2,-14,10,28),cloth,alpha);_pixel(canvas,Rect2(-13,1,12,7),metal,alpha);_pixel(canvas,Rect2(1,1,12,7),metal,alpha)
			elif data.get("slot","")=="rig":
				_rig(canvas,id,alpha)
			elif data.get("slot", "") == "helmet":
				_pixel(canvas,Rect2(-10,-11,20,7), cloth, alpha)
				_pixel(canvas,Rect2(-14,-4,28,13), cloth, alpha)
				_pixel(canvas,Rect2(-16,7,32,4), dark, alpha)
			else:
				_pixel(canvas,Rect2(-12,-12,9,27), cloth, alpha)
				_pixel(canvas,Rect2(3,-12,9,27), cloth, alpha)
				_pixel(canvas,Rect2(-8,-3,16,18), cloth, alpha)
				_pixel(canvas,Rect2(-7,0,5,9), dark, alpha)
				_pixel(canvas,Rect2(3,0,5,9), dark, alpha)
		"attachment":
			# Nine interfaces keep distinct silhouettes even inside a small slot.
			match str(data.get("slot","")):
				"optic":
					_pixel(canvas,Rect2(-11,-6,24,10),dark,alpha)
					_parts(canvas,[[-14,-9,6,15],[9,-7,5,11],[-2,-11,5,5],[-6,4,4,6],[5,4,4,6],[-9,9,20,3]],metal,alpha)
					_parts(canvas,[[-13,-6,3,9],[-7,-5,14,2]],Color("7ed5dc"),alpha)
				"grip":
					_pixel(canvas,Rect2(-11,-13,22,6),metal,alpha)
					_poly(canvas,[Vector2(-7,-7),Vector2(6,-7),Vector2(8,7),Vector2(4,14),Vector2(-5,12)],dark,alpha)
					_parts(canvas,[[-4,-5,3,14],[-4,-3,10,2],[-3,2,10,2],[-2,7,8,2]],metal,alpha)
				"muzzle":
					_pixel(canvas,Rect2(-14,-6,28,12),dark,alpha)
					_parts(canvas,[[-14,-7,4,14],[10,-7,4,14],[-9,-5,18,2],[-7,-4,2,9],[-1,-4,2,9],[5,-4,2,9]],metal,alpha)
					_pixel(canvas,Rect2(11,-3,3,6),Color("15282e"),alpha)
				"stock":
					_poly(canvas,[Vector2(-13,-12),Vector2(-7,-12),Vector2(5,-5),Vector2(14,-5),Vector2(14,1),Vector2(4,1),Vector2(-6,11),Vector2(-13,11)],metal,alpha)
					_poly(canvas,[Vector2(-7,-7),Vector2(3,-2),Vector2(-7,6)],dark,alpha)
					_pixel(canvas,Rect2(-15,-13,4,26),dark,alpha)
					_pixel(canvas,Rect2(6,-3,8,2),Color("d5dfdb"),alpha)
				"magazine":
					_poly(canvas,[Vector2(-8,-13),Vector2(6,-13),Vector2(6,-4),Vector2(10,8),Vector2(7,14),Vector2(-4,14),Vector2(-8,3)],metal,alpha)
					_parts(canvas,[[-8,-13,14,4],[-5,-5,8,2],[-4,1,8,2],[-2,7,8,2],[-4,12,11,3]],dark,alpha)
					_pixel(canvas,Rect2(-5,-8,2,16),Color("d7ddd3"),alpha)
				"light":
					_pixel(canvas,Rect2(-13,-5,19,11),dark,alpha)
					_parts(canvas,[[-13,-6,4,13],[3,-9,11,19],[-7,6,7,5]],metal,alpha)
					_pixel(canvas,Rect2(9,-6,5,13),Color("d9e7bd"),alpha)
					_pixel(canvas,Rect2(-8,-3,10,2),Color("91c5c6"),alpha)
				"laser":
					_pixel(canvas,Rect2(-14,-7,20,15),dark,alpha)
					_parts(canvas,[[-12,-11,14,4],[-12,-7,16,3],[-12,5,16,3],[-11,-2,5,4]],metal,alpha)
					_pixel(canvas,Rect2(3,-4,5,8),Color("d97b6a"),alpha)
					_parts(canvas,[[8,-1,4,2],[13,-1,2,2]],Color("ffba92"),alpha)
				"riser":
					_parts(canvas,[[-14,-10,28,6],[-11,-4,5,13],[6,-4,5,13],[-13,9,26,4]],metal,alpha)
					_parts(canvas,[[-11,-12,3,3],[-5,-12,3,3],[1,-12,3,3],[7,-12,3,3]],dark,alpha)
					_pixel(canvas,Rect2(-6,-3,12,2),Color("7ac2c5"),alpha)
				"barrel":
					_parts(canvas,[[-15,-3,30,6],[-12,-6,7,12],[9,-5,6,10]],metal,alpha)
					_parts(canvas,[[-11,-6,2,12],[-6,-6,2,12],[12,-5,3,10]],dark,alpha)
					_pixel(canvas,Rect2(-3,-2,12,2),Color("e0e6d9"),alpha)
				_:
					_pixel(canvas,Rect2(-12,-7,24,14),metal,alpha)
					_pixel(canvas,Rect2(-8,-3,16,6),dark,alpha)
		"plugin", "upgrade":
			if id=="protection_card":
				_pixel(canvas,Rect2(-13,-17,26,34),Color("c8d4bd"),alpha)
				_poly(canvas,[Vector2(-9,-10),Vector2(9,-10),Vector2(8,4),Vector2(0,12),Vector2(-8,4)],Color("588876"),alpha)
				_parts(canvas,[[-1,-5,3,11],[-5,-1,11,3]],Color("e3dec5"),alpha)
				canvas.draw_set_transform(Vector2.ZERO);return
			preload("res://scripts/item_models41.gd").chip(canvas,item,alpha)
		_:
			if id == "wood":
				for y in [-9,0,9]:
					_pixel(canvas,Rect2(-15,y-3,30,7), wood, alpha)
					_pixel(canvas,Rect2(-12,y-2,22,2), Color("d0af79"), alpha)
			elif id in ["electronics", "tech_core"]:
				_pixel(canvas,Rect2(-14,-11,28,23), Color("638b74"), alpha)
				_pixel(canvas,Rect2(-6,-5,12,10), dark, alpha)
				_pixel(canvas,Rect2(-12,6,24,2), Color("d9bf7a"), alpha)
			elif id == "fuel":
				_pixel(canvas,Rect2(-5,-17,12,5), wood, alpha)
				_pixel(canvas,Rect2(-11,-12,22,29), Color("a77d52"), alpha)
				_pixel(canvas,Rect2(-8,-5,16,16), Color("c5a269"), alpha)
			else:
				_pixel(canvas,Rect2(-14,-8,27,19), metal, alpha)
				_pixel(canvas,Rect2(-8,-14,13,30), dark, alpha)
				_pixel(canvas,Rect2(-4,-7,6,9), metal, alpha)
	canvas.draw_set_transform(Vector2.ZERO)

static func _parts(canvas: CanvasItem,rects: Array,color: Color,alpha:float=1.0) -> void:
	for r in rects:_pixel(canvas,Rect2(r[0],r[1],r[2],r[3]),color,alpha)

static func _armor(canvas:CanvasItem,data:Dictionary,alpha:float)->void:
	var rank:int=int(data.armor_rank)
	var base:Color=[Color("a49672"),Color("718d77"),Color("526b7b"),Color("495965")][rank-1]
	var edge:Color=[Color("d0c39b"),Color("b1bfa8"),Color("8ba6b9"),Color("c3d2d8")][rank-1]
	var dark:Color=Color("29393f")
	match str(data.slot):
		"helmet":
			_parts(canvas,[[-10,-14,20,5],[-15,-9,30,19],[-17,9,34,4]],base,alpha)
			_parts(canvas,[[-10,-14,20,3],[-15,-9,4,14]],edge,alpha)
			if rank==1:_parts(canvas,[[-18,6,36,5]],dark,alpha)
			if rank>=2:_parts(canvas,[[-17,-3,5,14],[12,-3,5,14],[-5,-12,10,4]],dark,alpha)
			if rank>=3:_parts(canvas,[[-10,1,20,6]],Color("426a77"),alpha)
			if rank==4:
				_parts(canvas,[[-13,9,26,8],[-8,17,16,3]],base,alpha)
				_parts(canvas,[[-8,10,16,3],[-2,-11,4,11]],edge,alpha)
		"vest":
			_parts(canvas,[[-14,-16,9,9],[5,-16,9,9],[-17,-7,34,27]],base,alpha)
			_parts(canvas,[[-12,-14,4,10],[8,-14,4,10],[-15,16,30,4]],dark,alpha)
			if rank==1:_parts(canvas,[[-1,-7,2,27],[-13,6,8,8],[5,6,8,8]],edge,alpha)
			if rank>=2:_parts(canvas,[[-13,-4,26,4],[-13,3,7,10],[-3,3,7,10],[7,3,7,10]],dark,alpha)
			if rank>=3:
				_parts(canvas,[[-11,-5,22,15]],edge,alpha)
				_parts(canvas,[[-8,-2,16,10]],base,alpha)
			if rank==4:
				_parts(canvas,[[-22,-13,9,12],[13,-13,9,12],[-9,18,18,7]],edge,alpha)
				_parts(canvas,[[-20,-11,5,7],[15,-11,5,7],[-6,20,12,3]],dark,alpha)
		"legs":
			_parts(canvas,[[-12,-18,10,36],[2,-18,10,36],[-12,-18,24,6]],base,alpha)
			_parts(canvas,[[-12,-18,24,3],[-12,16,10,4],[2,16,10,4]],dark,alpha)
			if rank>=2:_parts(canvas,[[-14,-1,13,9],[1,-1,13,9]],edge,alpha)
			if rank>=3:_parts(canvas,[[-12,-12,10,8],[2,-12,10,8],[-10,10,7,7],[3,10,7,7]],edge,alpha)
			if rank==4:_parts(canvas,[[-16,-15,5,14],[11,-15,5,14],[-11,0,7,6],[4,0,7,6]],dark,alpha)

static func _bow(canvas: CanvasItem,alpha:float) -> void:
	var frame=Color("7e9784");var rim=Color("b9c6b4");var wire=Color("b8c3c6")
	_parts(canvas,[[-10,-31,7,10],[-6,-23,5,13],[-2,-12,7,24],[-6,10,5,13],[-10,21,7,10]],frame,alpha)
	_parts(canvas,[[-13,-35,12,7],[-13,28,12,7],[-15,-33,3,3],[-15,30,3,3]],rim,alpha)
	_parts(canvas,[[-10,-33,6,3],[-10,30,6,3],[-1,-5,8,10]],Color("25373d"),alpha)
	_line(canvas,Vector2(-6,-31),Vector2(15,0),wire,1,alpha);_line(canvas,Vector2(15,0),Vector2(-6,31),wire,1,alpha)
	_line(canvas,Vector2(-6,-31),Vector2(-6,31),Color("596f6f"),1,alpha)
	_pixel(canvas,Rect2(-1,-1,20,2),rim,alpha);_poly(canvas,[Vector2(19,-4),Vector2(23,0),Vector2(19,4)],rim,alpha)

static func _backpack(canvas: CanvasItem,id:String,alpha:float) -> void:
	var dark=Color("263d3d");var metal=Color("bbc8bb");var cloth=Color("8d9d76")
	match id:
		"light_pack":
			_parts(canvas,[[-9,-16,4,6],[5,-16,4,6],[-11,-11,22,31]],Color("b7a37c"),alpha)
			_parts(canvas,[[-7,-19,14,3],[-11,-11,22,7],[-6,5,12,12]],Color("7b7359"),alpha)
			_parts(canvas,[[-8,-9,3,5],[5,-9,3,5],[-4,7,8,2]],metal,alpha)
		"hiking_pack":
			_parts(canvas,[[-12,-20,24,44],[-18,-5,6,24],[12,-5,6,24]],cloth,alpha)
			_parts(canvas,[[-15,-25,30,9],[-8,-11,16,20],[-12,19,24,8]],Color("596f5a"),alpha)
			_parts(canvas,[[-8,-25,3,9],[5,-25,3,9],[-8,19,3,8],[5,19,3,8]],metal,alpha)
			_line(canvas,Vector2(-9,0),Vector2(9,8),dark,2,alpha);_line(canvas,Vector2(9,0),Vector2(-9,8),dark,2,alpha)
		"military_pack":
			_parts(canvas,[[-16,-24,32,50],[-22,-6,6,25],[16,-6,6,25]],Color("78876b"),alpha)
			_parts(canvas,[[-17,-24,34,10],[-13,-8,11,17],[2,-8,11,17],[-13,13,26,11]],Color("485d49"),alpha)
			for y in [-19,-3,2,17]:_parts(canvas,[[-10,y,8,2],[3,y,8,2]],Color("a1ac80"),alpha)
			_parts(canvas,[[-9,-23,3,8],[6,-23,3,8]],metal,alpha)
		"reinforced_pack":
			_parts(canvas,[[-14,-24,28,49],[-20,-7,6,22],[14,-7,6,22]],Color("6f8d8d"),alpha)
			_parts(canvas,[[-15,-24,30,8],[-9,-8,18,25]],dark,alpha)
			_parts(canvas,[[-14,-23,4,48],[10,-23,4,48],[-10,20,20,4],[-8,-4,16,3],[-8,13,16,3]],metal,alpha)
			_parts(canvas,[[-5,1,10,8]],Color("a8b8a0"),alpha)
		"survey_pack":
			_parts(canvas,[[-18,-29,36,60],[-28,-13,10,37],[18,-13,10,37]],Color("6c94a5"),alpha)
			_parts(canvas,[[-20,-34,40,8],[-13,-18,26,21],[-14,9,28,19]],Color("335e72"),alpha)
			_parts(canvas,[[-21,-32,4,64],[17,-32,4,64],[-14,3,28,4],[-4,-14,8,14]],metal,alpha)
			_parts(canvas,[[-27,-8,8,4],[19,-8,8,4],[-8,15,16,5]],Color("d5b66f"),alpha)
		"cargo_pack":
			_parts(canvas,[[-20,-28,40,59],[-29,-21,9,46],[20,-21,9,46]],Color("ad8c63"),alpha)
			_parts(canvas,[[-25,-34,50,9],[-25,29,50,7],[-16,-20,32,18],[-16,7,32,17]],Color("605b49"),alpha)
			for x in [-17,13]:_pixel(canvas,Rect2(x,-32,4,65),metal,alpha)
			for y in [-17,11]:_pixel(canvas,Rect2(-13,y,26,4),Color("d0b781"),alpha)
		"expedition_pack":
			_parts(canvas,[[-14,-23,28,46],[-21,-8,7,25],[14,-8,7,25]],Color("558d9b"),alpha)
			_parts(canvas,[[-18,-29,36,9],[-18,21,36,9]],Color("ca9866"),alpha)
			_parts(canvas,[[-9,-29,3,9],[6,-29,3,9],[-9,21,3,9],[6,21,3,9]],dark,alpha)
			_parts(canvas,[[-8,-12,16,25],[-12,14,24,5]],Color("315e6a"),alpha)
			_parts(canvas,[[-2,-6,4,14],[-7,-1,14,4]],Color("c6d7bd"),alpha)
		_:
			_parts(canvas,[[-14,-21,28,45],[-18,-4,5,20],[13,-4,5,20]],cloth,alpha)
			_parts(canvas,[[-9,-25,18,5],[-10,5,20,16]],dark,alpha)

static func _rig(canvas:CanvasItem,id:String,alpha:float) -> void:
	var body=Color("738a6b");var shadow=Color("354d47");var trim=Color("bec2a2")
	match id:
		"light_rig":
			_parts(canvas,[[-16,-16,5,20],[11,-16,5,20],[-20,1,40,6]],shadow,alpha)
			for x in [-17,-5,7]:
				_pixel(canvas,Rect2(x,-4,10,20),body,alpha);_pixel(canvas,Rect2(x+1,-5,8,4),trim,alpha)
		"tactical_rig":
			_parts(canvas,[[-17,-18,7,11],[10,-18,7,11],[-21,-9,42,24]],shadow,alpha)
			for x in [-18,-8,2,12]:
				_pixel(canvas,Rect2(x,-5,8,22),body,alpha);_pixel(canvas,Rect2(x+2,-5,3,4),trim,alpha)
			_pixel(canvas,Rect2(-7,-13,14,6),Color("98a88c"),alpha)
		"assault_rig":
			_parts(canvas,[[-18,-20,8,12],[10,-20,8,12],[-24,-10,48,28]],Color("526963"),alpha)
			_parts(canvas,[[-13,-14,26,11],[-7,-11,14,3]],Color("aab4a2"),alpha)
			for x in [-22,-14,8,16]:
				_pixel(canvas,Rect2(x,-2,6,20),body,alpha);_pixel(canvas,Rect2(x+1,-2,4,3),trim,alpha)
			_pixel(canvas,Rect2(-6,0,12,17),Color("ad8a67"),alpha)
			_parts(canvas,[[-1,3,3,10],[-4,7,9,3]],trim,alpha)
		_:
			_parts(canvas,[[-16,-16,7,12],[9,-16,7,12],[-20,-5,40,22]],body,alpha)

static func _symbol(id:String,data:Dictionary) -> String:
	match id:
		"lab_glass_slide":return "slide"
		"lab_zero_dish":return "dish"
		"stellar_heart":return "star"
		"stellar_tear":return "tear"
		"heaven_angelring":return "halo"
		"heaven_sunshard":return "sunshard"
		"heaven_celestialchart":return "astrolabe"
		"hell_rustplate":return "plate"
	if "_valuable_" in id:
		var index:int=int(id.get_slice("_",3));var zone:String=str(data.get("zone","dam"))
		var shapes:Dictionary={"dam":["chip","rangefinder","gauge","camera","archive","turbine","trophy","rack"],"lab":["chip","lens","laser","camera","cooler","analyzer","crystal_case","array"],"harbor":["chip","binocular","chart","film_camera","chest","radio","coral","navigation"]}
		if shapes.has(zone):return shapes[zone][clampi(index,0,7)]
	return str(data.get("icon","gem"))

static func _collectible_size(id:String,data:Dictionary) -> Vector2:
	if data.get("gold_collection41",false):
		if data.icon=="ship_bottle":return Vector2(68,32)
		if data.icon in ["dna","furnace_key"]:return Vector2(34,64)
		return Vector2(64,64)
	match _symbol(id,data):
		"cinder_core":return Vector2(56,60)
		"ember_hourglass":return Vector2(42,48)
		"zero_halo":return Vector2(64,44)
		"dawn_seed":return Vector2(42,64)
		"mug","soap","letters","mask","cable":return Vector2(48,40)
		"pen","torch","recorder":return Vector2(32,48)
		"antenna","caliper","blueprint":return Vector2(60,30)
		"laser","chart","rangefinder","binocular":return Vector2(58,28)
		"rack","statue","trophy","server","vial","sprout","crystal_case":return Vector2(34,48)
		"array","radio","analyzer","navigation","case","cooler","chest","archive":return Vector2(54,38)
	return Vector2(38,38)

static func _collectible(canvas:CanvasItem,item:Dictionary,data:Dictionary,font:Font,alpha:float) -> void:
	var id:String=str(item.id);var symbol:String=_symbol(id,data)
	if data.get("gold_collection41",false):
		preload("res://scripts/item_models41.gd").treasure(canvas,symbol,alpha);return
	var tint:Color=GameCatalog.quality_color(item)
	var hash_value:int=abs(id.hash())
	var zone:String=str(data.get("zone","all"))
	var body:Color={"dam":Color("a8a07b"),"lab":Color("83b2b4"),"harbor":Color("b58b6d"),"hell":Color("c16b57"),"heaven":Color("b3b8da")}.get(zone,Color("af9bd1"))
	body=body.lightened(float(hash_value%7)*0.025)
	var dark:Color=body.darkened(0.57);var light:Color=body.lightened(0.35);var glass=Color("80c8cc");var gold=Color("e0bd72")
	match symbol:
		"mug":
			_parts(canvas,[[-18,-13,28,29],[-15,15,22,3],[10,-10,12,4],[18,-7,4,17],[10,9,12,4]],Color("425864"),alpha)
			_parts(canvas,[[-15,-11,22,24],[-17,-14,26,3]],Color("dfddd0"),alpha)
			_parts(canvas,[[-12,-8,3,18],[-10,3,13,5]],Color("90b8bc"),alpha)
			_parts(canvas,[[-16,-12,24,3],[11,-5,6,12]],dark,alpha)
		"soap":
			_parts(canvas,[[-21,-12,42,25],[-18,-16,36,4],[-18,13,36,3]],Color("627b82"),alpha)
			_parts(canvas,[[-18,-11,36,21],[-16,-14,32,3]],Color("c6b99a"),alpha)
			_line(canvas,Vector2(-14,5),Vector2(-5,-4),light,2,alpha);_line(canvas,Vector2(-5,-4),Vector2(3,4),light,2,alpha);_line(canvas,Vector2(3,4),Vector2(13,-5),light,2,alpha)
			_pixel(canvas,Rect2(-17,11,34,2),dark,alpha)
		"cable":
			var cable_color:Color=Color("566a73");cable_color.a=alpha
			for offset in [-3,2,7]:
				var points=PackedVector2Array([Vector2(-16,-12+offset),Vector2(9,-12+offset),Vector2(15,-6+offset),Vector2(15,5+offset),Vector2(9,10+offset),Vector2(-12,10+offset),Vector2(-18,5+offset),Vector2(-18,-5+offset),Vector2(-12,-10+offset)])
				canvas.draw_polyline(points,cable_color,3,false)
			_parts(canvas,[[-4,-17,5,34],[15,-10,7,12],[-23,4,9,8]],Color("bc8d5f"),alpha)
			_parts(canvas,[[17,-8,4,2],[17,-4,4,2],[-23,6,3,4]],Color("d4d1bf"),alpha)
		"pen":
			_poly(canvas,[Vector2(-4,-22),Vector2(4,-22),Vector2(4,14),Vector2(0,23),Vector2(-4,14)],Color("ca9e58"),alpha)
			_parts(canvas,[[-4,-22,8,5],[-3,-15,2,28]],Color("e6c67b"),alpha)
			_poly(canvas,[Vector2(-3,14),Vector2(3,14),Vector2(0,23)],Color("d6ccb1"),alpha);_pixel(canvas,Rect2(-1,19,2,4),dark,alpha)
		"torch":
			_parts(canvas,[[-7,-7,14,26],[-5,19,10,3],[-12,-18,24,11],[-9,-22,18,4]],Color("566671"),alpha)
			_parts(canvas,[[-9,-17,18,6],[-6,-21,12,3]],Color("d9ddc2"),alpha)
			_parts(canvas,[[-5,-5,3,22],[2,-3,3,6]],Color("a2b4bb"),alpha)
			for y in [7,11,15]:_pixel(canvas,Rect2(-4,y,9,2),dark,alpha)
		"antenna":
			_parts(canvas,[[-27,7,17,7],[-22,3,8,4]],Color("506671"),alpha)
			_line(canvas,Vector2(-15,3),Vector2(23,-10),Color("7f979e"),4,alpha);_line(canvas,Vector2(-14,1),Vector2(27,-13),Color("d3dcd7"),2,alpha)
			_parts(canvas,[[-5,-4,3,6],[12,-10,3,6],[25,-14,3,3]],Color("9aafb3"),alpha)
		"keyring":
			_parts(canvas,[[-12,-16,16,3],[-15,-13,3,12],[4,-13,3,12],[-12,-1,16,3]],Color("b8bdb1"),alpha)
			for x in [-8,5]:
				_parts(canvas,[[x,-3,9,7],[x+3,4,3,13],[x+3,12,8,3]],gold,alpha)
			_pixel(canvas,Rect2(9,-9,10,11),Color("be8862"),alpha);_pixel(canvas,Rect2(12,-6,4,2),dark,alpha)
		"letters":
			_parts(canvas,[[-20,-12,37,28],[-17,-16,39,27]],Color("d7ccb0"),alpha)
			_line(canvas,Vector2(-16,-14),Vector2(2,0),Color("a4967f"),2,alpha);_line(canvas,Vector2(2,0),Vector2(20,-14),Color("a4967f"),2,alpha)
			_parts(canvas,[[-2,-17,3,34],[-21,3,44,3]],Color("9e7156"),alpha);_parts(canvas,[[11,-12,6,6],[-13,-8,9,2]],Color("9aa7a4"),alpha)
		"mask":
			_poly(canvas,[Vector2(-13,-12),Vector2(13,-12),Vector2(19,0),Vector2(11,15),Vector2(-11,15),Vector2(-19,0)],Color("7e9482"),alpha)
			_parts(canvas,[[-23,-9,5,17],[18,-9,5,17],[-7,-4,14,14]],dark,alpha)
			_parts(canvas,[[-11,-10,22,5],[-4,-1,8,8]],Color("bed0bc"),alpha)
			for y in [0,3,6]:_pixel(canvas,Rect2(-3,y,6,1),Color("4a6462"),alpha)
		"caliper":
			_parts(canvas,[[-28,-2,55,4],[-24,-11,4,16],[-24,5,11,5],[2,-9,5,16],[2,7,12,4]],Color("acbcc1"),alpha)
			_parts(canvas,[[0,-5,12,10],[3,-3,7,5]],Color("5d747f"),alpha)
			for x in range(-15,27,4):_pixel(canvas,Rect2(x,-2,1,2 if x%2==0 else 3),dark,alpha)
		"recorder":
			_parts(canvas,[[-14,-21,28,42],[-10,-23,7,2]],Color("4b616d"),alpha)
			_parts(canvas,[[-11,-17,22,18],[-8,-14,16,11]],Color("a2b4af"),alpha)
			_parts(canvas,[[-7,-12,4,7],[3,-12,4,7],[-10,7,20,2],[-10,11,20,2],[-10,15,20,2]],dark,alpha)
			_parts(canvas,[[-10,3,5,3],[-3,3,5,3],[4,3,6,3]],Color("d5976b"),alpha)
		"blueprint":
			_parts(canvas,[[-26,-8,52,16],[-29,-10,6,20],[23,-10,6,20]],Color("596c77"),alpha)
			_parts(canvas,[[-22,-6,44,11],[-27,-8,2,16],[25,-8,2,16]],Color("9cadb1"),alpha)
			_parts(canvas,[[-15,-8,3,16],[11,-8,3,16],[-6,-4,12,9]],Color("397482"),alpha)
			_line(canvas,Vector2(-5,-2),Vector2(4,3),Color("d7e6dd"),1,alpha)
		"mechanical_seal":
			_parts(canvas,[[-11,-17,22,34],[-17,-11,34,22]],Color("b9c1bd"),alpha)
			_parts(canvas,[[-10,-12,20,24],[-12,-10,24,20]],Color("667a80"),alpha)
			_parts(canvas,[[-7,-9,14,18],[-9,-7,18,14]],Color("b2a27b"),alpha)
			_pixel(canvas,Rect2(-5,-5,10,10),dark,alpha)
			for point in [Vector2(-13,-12),Vector2(10,-12),Vector2(-13,10),Vector2(10,10)]:_pixel(canvas,Rect2(point,Vector2(3,3)),dark,alpha)
		"cinder_core":
			_parts(canvas,[[-19,-23,38,46],[-14,22,28,5]],Color("252d35"),alpha)
			_parts(canvas,[[-15,-19,30,36],[-10,17,20,4]],Color("534642"),alpha)
			for y in [-18,-8,2,12]:_parts(canvas,[[-27,y,8,5],[19,y,8,5]],Color("8c7964"),alpha)
			var star:Array=[];var heart:Array=[]
			for i in range(12):
				var direction:Vector2=Vector2.from_angle(-PI/2+float(i)*PI/6)
				star.append((direction*(14 if i%2==0 else 6.5)+Vector2(0,-2)).round())
				heart.append((direction*(8 if i%2==0 else 4)+Vector2(0,-2)).round())
			_poly(canvas,star,Color("ed9d51"),alpha);_poly(canvas,heart,Color("fff0c7"),alpha)
			_parts(canvas,[[-17,-21,4,4],[13,-21,4,4],[-17,17,4,4],[13,17,4,4]],Color("aab3ad"),alpha)
		"ember_hourglass":
			_parts(canvas,[[-18,-22,36,5],[-16,18,32,5],[-15,-17,4,8],[11,-17,4,8],[-13,10,4,8],[9,11,4,7]],Color("30353e"),alpha)
			_line(canvas,Vector2(-12,-9),Vector2(-3,-1),Color("51515b"),3,alpha)
			_line(canvas,Vector2(12,-8),Vector2(4,-2),Color("51515b"),3,alpha)
			_line(canvas,Vector2(-4,4),Vector2(-10,10),Color("51515b"),3,alpha)
			_line(canvas,Vector2(4,5),Vector2(11,11),Color("51515b"),3,alpha)
			_poly(canvas,[Vector2(-10,-16),Vector2(11,-16),Vector2(7,-10),Vector2(3,-13),Vector2(-2,-3),Vector2(-5,-11)],Color("db7750"),alpha)
			_poly(canvas,[Vector2(-9,17),Vector2(-5,7),Vector2(0,11),Vector2(4,1),Vector2(6,11),Vector2(12,17)],Color("efb864"),alpha)
			_poly(canvas,[Vector2(-5,17),Vector2(-1,10),Vector2(2,14),Vector2(5,9),Vector2(8,17)],Color("fff0b5"),alpha)
			_parts(canvas,[[-15,-21,11,2],[5,-21,10,2],[-12,19,24,2],[-2,0,3,3]],Color("b69765"),alpha)
		"zero_halo":
			for leg in [[Vector2(-15,5),Vector2(-23,17)],[Vector2(0,9),Vector2(0,21)],[Vector2(16,4),Vector2(23,17)]]:_line(canvas,leg[0],leg[1],Color("778e9b"),3,alpha)
			_parts(canvas,[[-27,17,8,4],[-4,20,8,4],[19,17,8,4]],Color("c5cbbf"),alpha)
			for ring in range(2):
				var points=PackedVector2Array()
				for step in range(33):
					var angle:float=float(step)*TAU/32
					points.append((Vector2(cos(angle)*27,sin(angle)*10).rotated(-0.43 if ring==0 else 0.43)+Vector2(0,-2)).round())
				var ring_color:Color=Color("e7c981") if ring==0 else Color("edf1da");ring_color.a=alpha
				canvas.draw_polyline(points,ring_color,3,false)
			_pixel(canvas,Rect2(-3,-5,6,6),Color("89d7e4"),alpha)
		"dawn_seed":
			var points:Array=[Vector2(-10,-27),Vector2(10,-27),Vector2(17,-17),Vector2(17,17),Vector2(10,25),Vector2(-10,25),Vector2(-17,17),Vector2(-17,-17)]
			_poly(canvas,points,Color("33515a"),alpha)
			for index in range(points.size()):_line(canvas,points[index],points[(index+1)%points.size()],Color("98c8cd"),2,alpha)
			_parts(canvas,[[-2,-9,4,29],[-8,18,16,3]],Color("ddce8e"),alpha)
			_poly(canvas,[Vector2(0,-4),Vector2(5,-15),Vector2(13,-18),Vector2(11,-8),Vector2(5,-3)],Color("f0ecd0"),alpha)
			_poly(canvas,[Vector2(-1,5),Vector2(-11,-5),Vector2(-13,3),Vector2(-7,10),Vector2(-1,11)],Color("d9c57f"),alpha)
			_parts(canvas,[[-14,-15,2,28],[11,-18,2,31],[-19,24,38,4],[-13,28,26,3]],Color("6eafb9"),alpha)
			_parts(canvas,[[-9,-25,18,2],[-13,-13,2,7]],Color("dcecea"),alpha)
		"core":
			_parts(canvas,[[-12,-17,24,34],[-17,-12,34,24]],dark,alpha)
			_parts(canvas,[[-11,-14,22,28],[-14,-11,28,22]],body,alpha)
			_parts(canvas,[[-7,-10,14,20],[-10,-7,20,14]],Color("dc8b51"),alpha)
			_parts(canvas,[[-4,-5,8,10],[-7,-2,14,4]],Color("f1d98e"),alpha)
			for x in [-15,12]:_parts(canvas,[[x,-17,3,8],[x,9,3,8]],gold,alpha)
		"feather":
			_poly(canvas,[Vector2(-16,12),Vector2(-9,-4),Vector2(5,-16),Vector2(15,-17),Vector2(14,-6),Vector2(4,7)],light,alpha)
			_line(canvas,Vector2(-17,16),Vector2(12,-14),gold,2,alpha)
			for i in range(4):_line(canvas,Vector2(-10+i*5,7-i*5),Vector2(-3+i*5,9-i*5),body,2,alpha)
		"halo","astrolabe","sunshard":
			_parts(canvas,[[-10,-17,20,4],[-10,13,20,4],[-17,-10,4,20],[13,-10,4,20],[-14,-14,5,5],[9,-14,5,5],[-14,9,5,5],[9,9,5,5]],gold,alpha)
			if symbol=="halo":
				_parts(canvas,[[-21,-3,5,7],[17,-3,5,7],[-25,-7,5,7],[21,-7,5,7]],light,alpha)
			elif symbol=="astrolabe":
				_line(canvas,Vector2(-13,9),Vector2(13,-9),light,2,alpha);_line(canvas,Vector2(-9,-13),Vector2(9,13),body,2,alpha)
				_parts(canvas,[[-2,-8,4,16],[-8,-2,16,4]],glass,alpha)
			else:
				_pixel(canvas,Rect2(5,-17,15,17),Color("101f26"),alpha)
				_poly(canvas,[Vector2(-10,-6),Vector2(0,-11),Vector2(7,8),Vector2(-9,11)],Color("e0a778"),alpha)
		"plate":
			_pixel(canvas,Rect2(-18,-12,36,24),body,alpha)
			for x in [-15,12]:
				for y in [-9,6]:_pixel(canvas,Rect2(x,y,3,3),dark,alpha)
			_parts(canvas,[[-8,-6,16,3],[-8,1,12,3]],light,alpha)
		"badge":
			_parts(canvas,[[-6,-17,12,5],[-13,-11,26,27]],body,alpha)
			_parts(canvas,[[-10,-6,8,10],[2,-5,8,2],[2,0,7,2],[-9,9,18,3]],light,alpha)
			_pixel(canvas,Rect2(-3,-14,6,2),dark,alpha)
		"coin":
			_parts(canvas,[[-10,-16,20,32],[-15,-11,30,22],[-17,-5,34,10]],Color("c0c8be"),alpha)
			_parts(canvas,[[-8,-10,16,20],[-11,-6,22,12]],body,alpha)
			_parts(canvas,[[-2,-9,4,17],[-7,-3,14,4]],light,alpha)
		"bell":
			_parts(canvas,[[-4,-16,8,4],[-9,-11,18,17],[-13,5,26,5],[-16,10,32,4],[-3,14,6,4]],body,alpha)
			_parts(canvas,[[-7,-8,3,13],[-10,7,21,2]],gold,alpha)
		"book","chart":
			if symbol=="chart":
				_pixel(canvas,Rect2(-23,-8,46,18),Color("ded3a2"),alpha)
				_parts(canvas,[[-27,-11,7,24],[20,-11,7,24]],body,alpha)
				_line(canvas,Vector2(-16,5),Vector2(-4,-4),dark,2,alpha);_line(canvas,Vector2(-4,-4),Vector2(14,4),dark,2,alpha)
			else:
				_parts(canvas,[[-14,-17,28,34],[-15,-17,5,34]],body,alpha)
				_parts(canvas,[[-9,-13,20,26]],dark,alpha)
				for y in [-8,-2,5,11]:_pixel(canvas,Rect2(-5,y,12+(hash_value+y)%4,2),gold,alpha)
				_pixel(canvas,Rect2(-10,15,24,3),light,alpha)
		"seal":
			_parts(canvas,[[-5,-17,10,16],[-10,-3,20,10],[-15,7,30,9]],body,alpha)
			_parts(canvas,[[-4,-14,3,11],[-12,8,24,3]],gold,alpha)
			if "pearl" in id:_parts(canvas,[[-6,-17,12,7],[-4,-20,8,12]],Color("e5ddcd"),alpha)
		"compass","clock":
			_parts(canvas,[[-11,-17,22,34],[-17,-11,34,22]],body,alpha)
			_parts(canvas,[[-10,-12,20,24],[-12,-10,24,20]],dark,alpha)
			for r in [[-1,-13,2,4],[-1,9,2,4],[-13,-1,4,2],[9,-1,4,2]]:_pixel(canvas,Rect2(r[0],r[1],r[2],r[3]),light,alpha)
			if symbol=="compass":
				_poly(canvas,[Vector2(0,-10),Vector2(4,0),Vector2(0,11),Vector2(-4,0)],Color("d58170"),alpha)
			else:_line(canvas,Vector2(0,-9),Vector2(0,0),light,2,alpha);_line(canvas,Vector2(0,0),Vector2(7,4),light,2,alpha)
			if "lost" in id:_parts(canvas,[[-9,-20,18,3],[-12,17,24,3]],gold,alpha)
		"crown":
			_poly(canvas,[Vector2(-17,-9),Vector2(-9,-3),Vector2(-5,-15),Vector2(0,-5),Vector2(7,-16),Vector2(11,-3),Vector2(17,-9),Vector2(13,13),Vector2(-13,13)],gold,alpha)
			_parts(canvas,[[-13,9,26,5],[-3,0,6,7]],tint,alpha)
		"slide":
			_pixel(canvas,Rect2(-17,-8,34,16),glass,alpha);_pixel(canvas,Rect2(-15,-6,12,12),light,alpha)
			_pixel(canvas,Rect2(4,-4,8,8),Color("d58a91"),alpha);_pixel(canvas,Rect2(-14,-5,9,2),dark,alpha)
		"dish":
			_parts(canvas,[[-11,-13,22,26],[-16,-8,32,16]],glass,alpha)
			_parts(canvas,[[-10,-9,20,18],[-13,-5,26,10]],Color("4e7f75"),alpha)
			for r in [[-8,-5,5,4],[3,-2,6,5],[-4,5,4,3]]:_pixel(canvas,Rect2(r[0],r[1],r[2],r[3]),Color("9cc57d"),alpha)
		"vial","sprout":
			_parts(canvas,[[-7,-22,14,5],[-6,-17,12,6],[-12,-11,24,31]],glass.darkened(0.25),alpha)
			_pixel(canvas,Rect2(-9,-8,18,25),dark,alpha);_pixel(canvas,Rect2(-9,-8,3,23),light,alpha)
			if symbol=="sprout":
				_parts(canvas,[[-1,-4,3,18],[-7,-5,6,5],[2,-8,6,5],[-8,13,16,3]],Color("a2c77f"),alpha)
			else:_poly(canvas,[Vector2(-5,10),Vector2(0,-7),Vector2(7,4),Vector2(4,14)],tint,alpha)
		"chip":
			_pixel(canvas,Rect2(-14,-13,28,26),body,alpha);_pixel(canvas,Rect2(-7,-6,14,12),dark,alpha)
			for x in [-12,-5,2,9]:_parts(canvas,[[x,-17,3,4],[x,13,3,4]],gold,alpha)
			_parts(canvas,[[-12,-9,3,2],[8,8,4,2]],glass,alpha)
		"rangefinder","binocular","lens":
			if symbol=="binocular":
				_parts(canvas,[[-23,-8,18,20],[5,-8,18,20],[-7,-3,14,7]],dark,alpha)
				_parts(canvas,[[-26,5,24,6],[2,5,24,6]],body,alpha)
				_parts(canvas,[[-21,7,14,3],[7,7,14,3]],glass,alpha)
			elif symbol=="rangefinder":
				_pixel(canvas,Rect2(-23,-10,46,20),body,alpha);_parts(canvas,[[-26,-7,8,15],[17,-7,8,15]],dark,alpha)
				_parts(canvas,[[-25,-5,4,11],[20,-5,4,11]],glass,alpha);_pixel(canvas,Rect2(-7,-6,14,8),dark,alpha)
			else:
				_parts(canvas,[[-14,-14,28,28],[-18,-9,36,18]],body,alpha);_parts(canvas,[[-10,-10,20,20],[-13,-6,26,12]],dark,alpha)
				_pixel(canvas,Rect2(-7,-7,14,14),glass,alpha);_pixel(canvas,Rect2(-5,-6,4,5),light,alpha)
		"laser","instrument","gauge":
			if symbol=="laser":
				_parts(canvas,[[-27,-5,54,10],[-24,-8,12,16],[18,-8,8,16]],body,alpha);_pixel(canvas,Rect2(-7,-5,20,2),Color("dd747b"),alpha)
			else:
				_parts(canvas,[[-11,-16,22,28],[-15,-12,30,20],[-5,11,10,8]],body,alpha)
				_pixel(canvas,Rect2(-10,-11,20,17),light,alpha);_line(canvas,Vector2(0,1),Vector2(7,-8),Color("ae6e5a"),2,alpha)
		"camera","film_camera":
			_parts(canvas,[[-17,-8,34,23],[-11,-13,11,5]],body,alpha);_pixel(canvas,Rect2(0,-6,15,16),dark,alpha)
			_parts(canvas,[[3,-3,9,10],[5,-1,5,5]],glass,alpha);_pixel(canvas,Rect2(-13,-5,9,4),light,alpha)
			if symbol=="film_camera":_parts(canvas,[[-14,-18,12,10],[1,-18,12,10]],dark,alpha)
			elif zone=="lab":_pixel(canvas,Rect2(-15,6,10,5),Color("d6d6bf"),alpha)
		"case","archive","cooler","chest":
			_parts(canvas,[[-24,-11,48,28],[-11,-17,22,6]],body,alpha)
			_pixel(canvas,Rect2(-21,-8,42,9),light,alpha);_pixel(canvas,Rect2(-24,-1,48,3),dark,alpha)
			_parts(canvas,[[-16,-3,4,9],[12,-3,4,9]],gold,alpha)
			if symbol=="cooler":_parts(canvas,[[-3,4,6,10],[-6,7,12,4]],Color("b45e5b"),alpha)
			elif symbol=="chest":_parts(canvas,[[-19,-11,4,28],[15,-11,4,28]],dark,alpha)
			else:_parts(canvas,[[-8,6,16,7]],dark,alpha)
		"turbine":
			_parts(canvas,[[-23,-11,13,26],[9,-11,13,26],[-12,-7,24,18]],body,alpha)
			for x in [-8,-3,2,7]:_pixel(canvas,Rect2(x,-13,3,30),dark,alpha)
			_parts(canvas,[[-27,-3,8,8],[20,-3,8,8]],light,alpha)
		"analyzer","radio","navigation":
			_parts(canvas,[[-25,-14,50,30],[-21,14,5,4],[16,14,5,4]],body,alpha)
			_pixel(canvas,Rect2(-20,-9,26,17),dark,alpha)
			if symbol=="radio":
				for y in [-5,0,5]:_pixel(canvas,Rect2(-18,y,22,2),light,alpha)
				_line(canvas,Vector2(16,-14),Vector2(21,-22),dark,2,alpha)
			else:
				_pixel(canvas,Rect2(-18,-7,22,13),Color("42696a"),alpha)
				_line(canvas,Vector2(-16,2),Vector2(-9,-4),glass,2,alpha);_line(canvas,Vector2(-9,-4),Vector2(2,2),glass,2,alpha)
			_parts(canvas,[[12,-8,7,7],[12,3,7,7]],dark,alpha)
		"statue","trophy","coral","crystal_case":
			_parts(canvas,[[-15,16,30,5],[-12,12,24,5]],body,alpha)
			if symbol=="coral":
				_parts(canvas,[[-2,-16,4,30],[-11,-10,4,18],[7,-13,4,21],[-8,-4,8,4],[2,-7,9,4],[-14,-14,5,5],[10,-18,4,7]],Color("dc8a7b"),alpha)
			elif symbol=="crystal_case":
				_parts(canvas,[[-15,-22,3,37],[12,-22,3,37],[-15,-22,30,3]],glass,alpha)
				_poly(canvas,[Vector2(-10,7),Vector2(-4,-14),Vector2(2,-5),Vector2(7,-18),Vector2(11,8)],tint,alpha)
			else:
				_parts(canvas,[[-6,-22,12,12],[-9,-10,18,17],[-5,7,10,7]],body,alpha)
				_parts(canvas,[[-5,-19,4,5],[-6,-6,4,12]],gold,alpha)
		"server","rack","array":
			var tall:bool=symbol in ["server","rack"]
			_pixel(canvas,Rect2(-15,-22,30,44) if tall else Rect2(-25,-15,50,32),dark,alpha)
			for index in range(4):
				var r=Rect2(-12,-19+index*10,24,7) if tall else Rect2(-22+index*12,-12,9,26)
				_pixel(canvas,r,body,alpha);_pixel(canvas,Rect2(r.position+Vector2(2,2),Vector2(3,3)),glass if index%2 else gold,alpha)
		"heart","star","tear","prism","gem":
			var points:Array=[Vector2(-12,-12),Vector2(8,-15),Vector2(17,-3),Vector2(7,15),Vector2(-7,17),Vector2(-17,0)]
			if symbol=="tear":points=[Vector2(0,-18),Vector2(14,2),Vector2(11,13),Vector2(0,18),Vector2(-12,13),Vector2(-15,2)]
			elif symbol=="heart":points=[Vector2(-15,-10),Vector2(-6,-14),Vector2(0,-7),Vector2(7,-14),Vector2(16,-8),Vector2(16,2),Vector2(0,18),Vector2(-16,2)]
			elif symbol=="prism":points=[Vector2(0,-18),Vector2(16,12),Vector2(-16,12)]
			_poly(canvas,points,tint,alpha);_poly(canvas,[points[0],Vector2(0,-2),points[-1]],light,alpha)
			_line(canvas,Vector2(0,-2),points[3 if points.size()>3 else 1],dark,2,alpha)
			if symbol=="star":_parts(canvas,[[-1,-12,3,23],[-10,-3,21,3],[-6,-8,3,3],[5,5,3,3]],Color("f0e8ba"),alpha)
		_:
			# Future relics keep an authored object body and a stable engraved identity.
			_parts(canvas,[[-12,-15,24,30],[-16,-7,32,14]],body,alpha);_pixel(canvas,Rect2(-7,-8,14,16),tint,alpha)
	# Tiny engraved marks vary with the physical object's identity, including same-family models.
	if symbol not in ["star","tear","cinder_core","ember_hourglass","zero_halo","dawn_seed"]:
		for i in range(5):
			if (hash_value & (1<<i))!=0:_pixel(canvas,Rect2(-7+i*3,10+(hash_value%3),2,2),light,alpha)
