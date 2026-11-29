class_name GameCatalog
extends RefCounted

const Economy=preload("res://scripts/economy.gd")
const ForgeGear=preload("res://scripts/forge_gear.gd")
const FixedAffixes=preload("res://scripts/fixed_affixes.gd")
const LightsaberModes=preload("res://scripts/lightsaber_modes.gd")
const SALE_VALUE_VERSION: int=1
const SALE_VALUE_DIVISOR: int=3

# Fictional game balance. Real weapon names are references, not simulation data.
const RARITY_NAMES = ["白色普通", "绿色优良", "蓝色精良", "紫色稀有", "金色史诗", "红色传说", "虹彩至臻"]
const RARITY_COLORS = ["c4c9c4", "79c487", "78b4d7", "b898dc", "e2bb6d", "e57d72", "c2fff2"]
const LATE_ARMOR_DAMAGE_FACTOR = 0.8909
const ARMOR_PROTECTION_CAP = 0.985
const SNIPER_ARMOR_BYPASS := 0.0
const ARMOR_RATING_BASE := 100.0
# Area attacks use the full kit's defense, with a separate curve suited to raid penetration.
const AREA_ARMOR_RATING_BASE := 1850.0
const WEAPON_PENETRATION_POINTS := 36.0
const MOD_PENETRATION_POINTS := 70.0
const SNIPER_PENETRATION_POINTS := 10.0
const MELEE_ARMOR_BYPASS := 0.50
const SNIPER_DAMAGE_MULTIPLIER := 1.30
const WEAPON_LEVEL_BONUS_SCALE := 2.0 / 3.0
const AFFIX_REBALANCE_SCALE := 0.5
const MELEE_REACH_LIMIT := 120.0
const MELEE_REACH_BONUS_LIMIT := 1.30
const RELIC_MELEE_REACH_LIMIT := 185.0
const LIGHTSABER_REACH_LIMIT := RELIC_MELEE_REACH_LIMIT * 1.50
const NON_SNIPER_RANGE_SCALE := 0.80
const AFFIX_QUALITY_SCALES = [0.55,0.75,1.0,1.25,1.55,1.90,2.35]
const AFFIX_QUALITY_WEIGHTS := [48.75,24.0,13.0,7.0,4.5,2.5,0.25]
const RAINBOW_AMMO_TIER := 6
const SHOP_AMMO_MAX_QUALITY := 5
const AMMO_CALIBER_VALUE := {"ammo_762":1.25,"ammo_762n":1.5,"ammo_338":2.0,"ammo_50bmg":3.0}
const RETIRED_COLLECTIBLES = ["red_packet_88","rainbow_packet_648"]
const COMMON_RED_COLLECTIBLES := {
	"red_rtx5090":["5090 显卡",[3,1],2.4,"双风扇散热罩几乎没有磨损，背板上留着首发编号。"],
	"red_dongdong_card":["东东红卡",[1,1],4.5,"红色金属卡的左下角有一枚很浅的签名，背面的限量编号仍可辨认。"],
	"red_royal_timepiece":["王室珐琅怀表",[1,1],2.7,"深红珐琅包着金丝表盘，打开后盖还能看见制表师的签名。"],
	"red_ruby_seal":["鸽血红宝印",[1,1],3.6,"方印中心镶着一颗深红宝石，底部的反字仍能压出清晰花纹。"],
	"red_i9":["i9",[1,1],3.6,"银灰色顶盖还没有导热膏留下的痕迹，精密触点被深红保护框固定着。"],
	"red_salvage_quantum_computer":["量子计算机",[2,3],3.0,"几层冷却环锁在狭长机柜内。紧急停机时的光纤接线还留在底部。"],
	"red_salvage_mechanical_virus":["机械病毒",[1,2],4.4,"展柜里的微型检修机因仿生机械脚得名，腹部的红色提示灯仍会亮起。"],
	"red_salvage_fusion_catalyst":["聚变催化样品",[2,2],2.9,"红光在密封筒里忽明忽暗，三角支架上还有反复固定的划痕。"],
	"red_salvage_flight_recorder":["深红飞行记录仪",[2,1],3.2,"加固的手提外壳留下深浅不同的磕痕。维修员在扣锁内侧刻下了最后一趟航程的日期。"],
	"red_salvage_gravimeter":["悬摆重力仪",[2,2],2.4,"一枚黄铜摆锤悬在红色铸架下，旋钮至今还能调节它的平衡点。"],
	"red_salvage_split_chronometer":["红珐琅双盘计时仪",[2,1],2.8,"两座独立表盘由同一发条驱动，分别记下开闸和闭闸的时间。"],
}
const ATTACHMENT_SLOTS = {"optic":"瞄具", "grip":"握把", "muzzle":"枪口", "stock":"枪托", "magazine":"弹匣", "light":"战术灯", "laser":"激光", "riser":"增高架", "barrel":"枪管"}
const ATTACHMENT_RARITIES := [0,3,5,6]
const PRISM_ATTACHMENT_TIER := 3
const PRISM_ATTACHMENTS := {
	"optic":"prism_optic", "grip":"prism_grip", "muzzle":"prism_muzzle",
	"stock":"prism_stock", "magazine":"prism_magazine", "light":"prism_light",
	"laser":"prism_laser", "riser":"prism_riser", "barrel":"prism_barrel"
}
const BEST_RIFLE_ID = "scar_h"
const BEST_SNIPER_ID = "barrett_m82"
const MACHINEGUN_MIN_INTERVAL := 0.050
const SHOTGUN_SPREAD_RETAINED := 0.60
const WEAPON_CATEGORY_NAMES = {"entry":"入门", "advanced":"进阶", "elite":"高阶"}
const MELEE_SUBTYPES = {"blade":"刀剑", "blunt":"钝器", "heavy":"斧锤", "polearm":"长柄"}
const MELEE_AFFIX_POOL := ["melee_impact","melee_tempo","crit_chance","crit_damage","melee_reach","melee_coverage","melee_efficiency","melee_quiet"]
const MELEE_LEGACY_AFFIXES := {
	"damage":"melee_impact","power":"melee_impact","fire_rate":"melee_tempo","tempo":"melee_tempo",
	"range":"melee_reach","reach":"melee_reach","suppression":"melee_quiet","silent":"melee_quiet",
	"vision":"melee_vision","reload":"melee_efficiency","loader":"melee_efficiency",
	"precision":"melee_coverage","magazine":"melee_reach","penetration":"melee_impact",
}
const ARMOR_SERIES = ["ordinary","tactical","ballistic","heavy"]
const ARMOR_SERIES_NAMES = ["普通","战术","防弹","重型"]
const ARMOR_PROTECTION_CAPS = [0.94,0.96,0.975,0.985]
const ARMOR_ENHANCEMENT_MULTIPLIERS = [0.65,0.85,1.0,1.3]
const ARMOR_VALUE_QUALITY_MULTIPLIERS = [1.0,1.35,1.8,2.5,3.5,5.0,12.0]
const ARMOR_SLOT_MODELS = {"helmet":["cap","helmet","ballistic_helmet","heavy_helmet"],"vest":["jacket","tactical_vest","vest","plate_carrier"],"legs":["padded_legs","tactical_legs","armored_legs","heavy_legs"]}

static func armor_models() -> Dictionary:
	# Model series is independent of enhancement color. Old IDs intentionally stay
	# stable so existing UID, chips, rolls and upgrade levels survive this rebalance.
	return {
		"cap":_armor_model("防护帽","helmet",1,0.06,300,0.3,[2,1]),
		"jacket":_armor_model("厚实外套","vest",1,0.09,500,0.7,[2,2]),
		"padded_legs":_armor_model("加衬护腿","legs",1,0.08,400,0.6,[2,2]),
		"helmet":_armor_model("战术头盔","helmet",2,0.14,900,1.1,[2,2]),
		"tactical_vest":_armor_model("战术护甲","vest",2,0.18,1500,1.4,[3,3]),
		"tactical_legs":_armor_model("战术护腿","legs",2,0.16,1200,1.2,[2,3]),
		"ballistic_helmet":_armor_model("防弹头盔","helmet",3,0.22,2400,1.5,[2,2]),
		"vest":_armor_model("防弹背心","vest",3,0.25,4000,2.2,[3,3]),
		"armored_legs":_armor_model("防弹护腿","legs",3,0.23,3200,2.0,[2,3]),
		"heavy_helmet":_armor_model("重型头盔","helmet",4,0.29,6000,2.3,[2,2]),
		"plate_carrier":_armor_model("重型插板护甲","vest",4,0.32,10000,3.2,[3,3]),
		"heavy_legs":_armor_model("重型装甲护腿","legs",4,0.30,8000,2.8,[2,3])
	}

static func _armor_model(title:String,slot:String,rank:int,armor:float,price:int,weight:float,size:Array)->Dictionary:
	var purchase_price := roundi(float(price)*.70) if rank==4 else price
	return {"name":title,"kind":"equipment","slot":slot,"armor_rank":rank,"armor_series":ARMOR_SERIES[rank-1],"armor_series_name":ARMOR_SERIES_NAMES[rank-1],"armor":armor,"base_shop_price":purchase_price,"nominal_shop_price":price*Economy.DIVISOR,"weight":weight,"size":size,"protection_cap":ARMOR_PROTECTION_CAPS[rank-1],"enhancement_cost_multiplier":ARMOR_ENHANCEMENT_MULTIPLIERS[rank-1],"desc":"%s系列 · 型号 %s · 基础护甲 %.1f 点。型号决定基础护甲与价格，强化等级决定物品品质。"%[ARMOR_SERIES_NAMES[rank-1],["I","II","III","IV"][rank-1],armor_rating(armor)]}

static func armor_protection_cap(entry:Dictionary)->float:
	return float(items().get(str(entry.get("id","")),{}).get("protection_cap",ARMOR_PROTECTION_CAP))

static func armor_summary(entry:Dictionary)->Dictionary:
	var data:Dictionary=items().get(str(entry.get("id","")),{})
	if not data.has("armor_rank"):return {}
	return {"series":data.armor_series,"series_name":data.armor_series_name,"rank":data.armor_rank,"base_points":armor_rating(float(data.armor)),"points":armor_points(entry)}

const RetiredNightChips = preload("res://scripts/retired_night_chips.gd")
const RETIRED_RIGS := ["modular_rig","siege_rig"]
const GOLD_COLLECTIBLE_VALUE_MULTIPLIER := 1.5

static func storage_model_prices()->Dictionary:
	return {"light_pack":650,"hiking_pack":1500,"reinforced_pack":2200,"military_pack":3500,"expedition_pack":4800,"survey_pack":7000,"cargo_pack":10000,"light_rig":400,"tactical_rig":900,"assault_rig":2200}

const Elemental = preload("res://scripts/elemental.gd")
const NightRaid = preload("res://scripts/night_raid.gd")

static var _items_cache: Dictionary = {}
static var _affixes_cache: Dictionary = {}
static var _collectibles_cache: Dictionary = {}
static var _weapon_models_cache: Dictionary = {}

# Equipment is mutable (upgrade, reroll, ammo quality, chips). Cache by its actual
# stat inputs, never by UID alone, and retain a snapshot to verify hash collisions.
# Values are flat dictionaries; callers receive a copy they can safely modify.
const DERIVED_STATS_CACHE_LIMIT: int = 1536
static var derived_cache_enabled: bool = true
static var _derived_stats_cache: Dictionary = {}
static var _derived_stats_order: Array[String] = []
static var _derived_stats_cursor: int = 0
static var _derived_stats_hits: int = 0
static var _derived_stats_misses: int = 0

static func clear_derived_stats_cache() -> void:
	_derived_stats_cache.clear();_derived_stats_order.clear();_derived_stats_cursor=0
	_derived_stats_hits=0;_derived_stats_misses=0

static func derived_stats_cache_info() -> Dictionary:
	return {"size":_derived_stats_cache.size(),"limit":DERIVED_STATS_CACHE_LIMIT,"hits":_derived_stats_hits,"misses":_derived_stats_misses}

static func _derived_stats_read(kind: String,signature: Array) -> Dictionary:
	var key: String=kind+":"+str(signature.hash())
	var cached: Dictionary=_derived_stats_cache.get(key,{})
	if not cached.is_empty() and cached.signature==signature:
		_derived_stats_hits+=1
		return cached.value.duplicate()
	_derived_stats_misses+=1
	return {}

static func _derived_stats_store(kind: String,signature: Array,value: Dictionary) -> Dictionary:
	var key: String=kind+":"+str(signature.hash())
	if not _derived_stats_cache.has(key):
		if _derived_stats_order.size()<DERIVED_STATS_CACHE_LIMIT:_derived_stats_order.append(key)
		else:
			_derived_stats_cache.erase(_derived_stats_order[_derived_stats_cursor])
			_derived_stats_order[_derived_stats_cursor]=key
			_derived_stats_cursor=(_derived_stats_cursor+1)%DERIVED_STATS_CACHE_LIMIT
	_derived_stats_cache[key]={"signature":signature.duplicate(true),"value":value.duplicate()}
	return value

static func _enhancement_signature(entry: Dictionary,data: Dictionary) -> Array:
	return [entry.get("id",""),progression_level(entry),data.get("kind",""),data.get("slot",""),entry.get("affixes",[]),entry.get("plugins",[]),entry.get("plugin_instances",[]),entry.get("plugin_rarities",{})]

static func weapon_models() -> Dictionary:
	if not _weapon_models_cache.is_empty():return _weapon_models_cache
	# Model attributes include the unmodified sight extent relative to the fixed field camera.
	_weapon_models_cache={
		"glock17":_weapon_model("entry","轻型备枪 / 快速装填",12000,25,0.23,430,1.15,0.92,330,0.0),
		"m1911":_weapon_model("entry","近距重击 / 小弹匣",16000,38,0.30,410,1.35,0.88,400,0.025),
		"p226":_weapon_model("entry","精确手枪 / 远距点射",24000,30,0.26,510,1.40,1.15,355,0.02,1.02),
		"usp45":_weapon_model("entry","战术手枪 / 护甲压制",32000,40,0.32,460,1.60,1.02,410,0.05,1.01),
		"compound_bow":_weapon_model("entry","潜行单发 / 低声搜索",40000,86,0.95,680,0.72,1.20,45,0.02,1.30),
		"mp5":_weapon_model("entry","近距连射 / 快速换匣",48000,22,0.095,470,1.60,0.86,430,0.0,1.06),
		"remington870":_weapon_model("entry","贴身单发 / 泵动散射",52000,112,0.85,305,2.50,0.90,580,0.02,1.0,0.18),
		"ump45":_weapon_model("entry","重弹冲锋 / 低速稳定",60000,32,0.14,490,1.85,0.98,450,0.04,1.07),
		"sks":_weapon_model("entry","半自动点射 / 中距穿甲",65000,54,0.42,790,2.20,1.15,520,0.075,1.21),
		"mosin":_weapon_model("entry","远距单发 / 栓动伏击",78000,128,1.20,1030,3.0,1.30,610,0.10,1.25),
		"ksg":_weapon_model("advanced","双管仓霰弹 / 大容量防守",160000,152,0.72,335,4.15,0.92,630,0.04,1.02,0.16),
		"akm":_weapon_model("advanced","重弹突击 / 护甲压制",180000,42,0.16,700,2.20,0.96,570,0.08,1.13),
		"m4a1":_weapon_model("advanced","通用突击 / 均衡模块平台",240000,40,0.12,735,1.85,1.10,500,0.045,1.14),
		"g36c":_weapon_model("advanced","短距突击 / 快速爆发",300000,38,0.095,640,1.80,0.99,520,0.04,1.12),
		"svd":_weapon_model("advanced","精确射手 / 连续远距穿甲",320000,98,0.48,1050,2.45,1.40,600,0.14,1.23),
		"aug":_weapon_model("advanced","远距突击 / 精度与观察",360000,46,0.14,860,2.15,1.36,480,0.07,1.18),
		"m24":_weapon_model("advanced","栓动狙击 / 高精度重击",420000,205,1.45,1270,3.05,1.55,630,0.18,1.28),
		"p90":_weapon_model("elite","长弹匣冲锋 / 持续机动火力",900000,35,0.075,580,2.25,1.05,470,0.10,1.09),
		"vector":_weapon_model("elite","极近距爆发 / 高速清场",1100000,50,0.055,480,2.60,0.78,550,0.06,1.06),
		"saiga12":_weapon_model("elite","弹匣霰弹 / 高频近距压制",1300000,158,0.23,360,2.75,0.88,710,0.065,1.01,0.19),
		"benelli_m4":_weapon_model("elite","精确霰弹 / 近距重击",1500000,218,0.37,410,2.90,1.08,680,0.10,1.03,0.13),
		"scar_h":_weapon_model("elite","重型战斗步枪 / 高伤穿甲",1800000,72,0.12,900,2.80,1.22,660,0.18,1.17),
		"m249":_weapon_model("elite","弹链机枪 / 最高持续压制",2200000,48,0.075,820,5.40,0.82,800,0.11,1.15,0.045),
		"awm":_weapon_model("elite","超远距狙击 / 极致精确观察",2800000,272,1.55,1540,3.40,1.85,690,0.24,1.32),
		"barrett_m82":_weapon_model("elite","反器材狙击 / 最强单发穿甲",4800000,340,1.35,1430,4.80,1.60,960,0.32,1.30)
	}
	# 3.2 model identity: damage, cycle, reload and accuracy differ by role, not quality.
	var tuning:Dictionary={
		"ksg":{"damage":1.10},"akm":{"damage":1.11},"m4a1":{"damage":1.06,"reload":0.90},
		"g36c":{"damage":1.04,"cooldown":0.91},"svd":{"damage":1.10,"accuracy":1.05},
		"aug":{"damage":1.08,"accuracy":1.08},"m24":{"damage":1.12},
		"p90":{"damage":1.10,"reload":0.82},"vector":{"damage":1.12,"cooldown":0.90},
		"saiga12":{"damage":1.12,"reload":0.90},"benelli_m4":{"damage":1.18,"accuracy":1.06},
		"scar_h":{"damage":1.17,"accuracy":1.04},"m249":{"damage":1.12,"reload":0.85},
		"awm":{"damage":1.18,"accuracy":1.06},"barrett_m82":{"damage":1.20}
	}
	for id in tuning:
		for stat in tuning[id]:_weapon_models_cache[id][stat]*=float(tuning[id][stat])
	_freeze(_weapon_models_cache)
	return _weapon_models_cache

static func _weapon_model(category:String,role:String,price:int,damage:float,cooldown:float,range_value:float,reload:float,accuracy:float,noise:float,penetration:float,view_range:float=1.0,spread:float=0.0) -> Dictionary:
	var nominal_price := roundi(price*.75)
	var purchase_price := roundi(nominal_price*({"advanced":.83,"elite":.64}.get(category,1.0)))
	return {"weapon_category":category,"weapon_role":role,"base_shop_price":Economy.amount(purchase_price),"nominal_shop_price":nominal_price,"damage":damage,"cooldown":cooldown,"range":range_value,"reload":reload,"accuracy":accuracy,"noise":noise,"penetration":penetration,"view_range":view_range,"spread":spread}

static func attachment_slots(entry:Dictionary) -> Dictionary:
	var data:Dictionary=items().get(str(entry.get("id","")),{})
	if data.get("kind","")!="gun":return {}
	var result:Dictionary=ATTACHMENT_SLOTS.duplicate()
	if data.get("gun_class","")=="bow":return {"optic":"瞄具"}
	if data.get("gun_class","")=="pistol":result.erase("stock");result.erase("grip")
	return result

static func compatible_attachment(entry:Dictionary,attachment_id:String) -> bool:
	var data:Dictionary=items().get(attachment_id,{})
	if data.get("kind","")!="attachment" or not attachment_slots(entry).has(str(data.get("slot",""))):return false
	if "all" in data.get("tags",[]):return true
	for tag in items().get(str(entry.get("id","")),{}).get("tags",[]):
		if tag in data.get("tags",[]):return true
	return false

static func attachment_tier(attachment_id:String) -> int:
	return clampi(int(items().get(attachment_id,{}).get("attachment_tier",0)),0,PRISM_ATTACHMENT_TIER)

static func attachment_rarity(attachment_id: String) -> int:
	var definition: Dictionary=items().get(attachment_id,{})
	return int(definition.rarity) if definition.get("kind","")=="attachment" else 0

static func mounted_attachment_rarity(entry: Dictionary, slot: String) -> int:
	var parts: Variant = entry.get("attachments", {})
	var part_id := str(parts.get(slot, "")) if parts is Dictionary else ""
	if part_id.is_empty():
		return 0
	var rarities: Variant = entry.get("attachment_rarities", {})
	var stored: Variant = rarities.get(slot) if rarities is Dictionary else null
	if stored is int:
		return clampi(stored, 0, 6)
	if stored is float and is_finite(stored):
		return int(clampf(stored, 0.0, 6.0))
	if stored is String and stored.is_valid_int():
		return clampi(int(stored), 0, 6)
	return attachment_rarity(part_id)

static func normalize_mounted_attachments(entry: Dictionary) -> void:
	var raw_parts: Variant = entry.get("attachments", {})
	var raw_favorites: Variant = entry.get("attachment_favorites", {})
	var parts := {}
	var rarities := {}
	var favorites := {}
	if raw_parts is Dictionary:
		var catalogue := items()
		for slot in raw_parts:
			var id: Variant = raw_parts[slot]
			if not slot is String or not id is String:
				continue
			var definition: Dictionary = catalogue.get(id, {})
			if definition.get("kind", "") != "attachment" or definition.get("slot", "") != slot:
				continue
			parts[slot] = id
			rarities[slot] = mounted_attachment_rarity(entry, slot)
			if raw_favorites is Dictionary and raw_favorites.has(slot):
				favorites[slot] = bool(raw_favorites[slot])
	entry.attachments = parts
	entry.attachment_rarities = rarities
	entry.attachment_favorites = favorites

static func medicine_use_seconds(entry:Dictionary) -> float:
	if items().get(str(entry.get("id","")),{}).get("kind","")!="medicine":return 0.0
	return float([4.0,3.0,2.2,1.5,0.9,0.5][clampi(quality_tier(entry),0,5)])

static func medicine_title(data: Dictionary) -> String:
	if not data.has("buff"):
		return "止血敷料" if data.get("medicine_form","")=="dressing" else "输血制剂"
	return {
		"adrenaline":"机动针剂",
		"painkiller":"防护针剂",
		"regeneration":"再生针剂",
		"focus":"专注针剂",
		"assault":"伤害针剂",
		"prism_speed":"机动针剂",
		"attack_speed":"攻速针剂",
	}.get(data.buff,"战术针剂")

static func medicine_effect_text(data: Dictionary) -> String:
	var effects: Dictionary = data.get("effects",{})
	var lines := PackedStringArray()
	if float(data.get("health",0))>0:
		lines.append("恢复 %.0f 生命"%float(data.health))
	for spec in [["heal_per_second","每秒恢复 %.0f 生命",1.0],["speed","移速 +%.0f%%",100.0],["stamina_recovery","体力恢复 +%.0f%%",100.0],["damage_reduction","所受伤害 −%.0f%%",100.0],["accuracy","精度 +%.0f%%",100.0],["reload_reduction","装填时间 −%.0f%%",100.0],["damage_bonus","攻击伤害 +%.0f%%",100.0],["attack_speed","攻速 +%.0f%%",100.0]]:
		if effects.has(spec[0]):
			lines.append(str(spec[1])%(float(effects[spec[0]])*float(spec[2])))
	return "  ·  ".join(lines)

static func _injection(name: String, rarity: int, family: String, seconds: float, effects: Dictionary, restricted: bool = false, weight: float = 0.1) -> Dictionary:
	var data := {"name":name,"kind":"medicine","weight":weight,"rarity":rarity,"buff":family,"duration":seconds,"effects":effects,"medicine_loot_only":restricted}
	data.desc="%s，持续 %s。"%[medicine_effect_text(data),medicine_duration_text(seconds)]
	return data

static func medicine_duration_text(seconds: float) -> String:
	if seconds>=120.0 and is_zero_approx(fmod(seconds,60.0)):
		return "%d 分钟"%roundi(seconds/60.0)
	return "%d 秒"%roundi(seconds)

static func weapon_skin(entry:Dictionary) -> Dictionary:
	var raw=entry.get("weapon_skin",{})
	if not raw is Dictionary or raw.is_empty():return {}
	var series := SkinCollection.series_for_weapon(str(entry.get("id","")))
	if series.is_empty() or str(raw.get("id",""))!=str(SkinCollection.series_defs()[series].skin_id):return {}
	return raw.duplicate(true)

static func weapon_skin_damage_bonus(entry: Dictionary) -> float:
	var raw = entry.get("weapon_skin",{})
	if not raw is Dictionary or raw.is_empty():return 0.0
	var series := SkinCollection.series_for_weapon(str(entry.get("id","")))
	if series.is_empty():return 0.0
	var definition: Dictionary = SkinCollection.series_defs()[series]
	if str(raw.get("id",""))!=str(definition.skin_id):return 0.0
	var variant: Dictionary = definition.variants.get(str(raw.get("variant","")),{})
	if variant.is_empty():return 0.0
	return 0.20 if variant.hidden else 0.10

static func weapon_profile(entry:Dictionary) -> Dictionary:
	var data:Dictionary=items().get(str(entry.get("id","")),{})
	if data.get("kind","")!="gun":return {}
	var stats:Dictionary=weapon_stats(entry)
	var expected:float=float(stats.damage)*float(stats.ammo_damage_mult)*(1.0+float(stats.crit_chance)*(float(stats.crit_damage)-1.0))
	var interval:float=maxf(0.001,float(stats.cooldown));var magazine:int=maxi(1,int(stats.magazine))
	var category:String=str(data.get("weapon_category","entry"))
	return {"category":category,"category_name":WEAPON_CATEGORY_NAMES[category],"role":str(data.weapon_role),"price":int(data.base_shop_price),"burst_dps":expected/interval,"sustain_dps":expected*magazine/(magazine*interval+maxf(0,float(stats.reload))),"shot_damage":float(stats.damage),"expected_shot_damage":expected,"magazine":magazine,"reload":float(stats.reload),"range":float(stats.range),"accuracy":float(stats.accuracy),"view_range":float(stats.view_range),"noise":float(stats.noise),"penetration":float(stats.penetration),"penetration_bonus":float(stats.penetration_bonus),"gun_class":str(stats.gun_class),"calculation":"期望暴击；当前弹药品质；无护甲且全部命中；持续周期=弹匣×射击间隔+装填"}

static func items() -> Dictionary:
	if not _items_cache.is_empty(): return _items_cache
	var data: Dictionary = {
		"legacy_manifest":{"name":"旧藏品价值凭证","kind":"valuable","weight":0.0,"size":[1,1],"desc":"旧版本收益或退役藏品的实物价值凭证；保留原货值与来源，回基地可出售。"},
		"wood": {"name":"木材", "kind":"material", "weight":0.18, "desc":"建造和篝火的基础材料。"},
		"scrap": {"name":"金属废料", "kind":"material", "weight":0.15, "desc":"来自旧机械的金属部件。"},
		"cloth": {"name":"布料", "kind":"material", "weight":0.05, "desc":"可制作绷带、背包与床铺。"},
		"stone": {"name":"石料", "kind":"material", "weight":0.2, "desc":"加固设施和搭建火塘。"},
		"electronics": {"name":"电子元件", "kind":"material", "weight":0.12, "desc":"用于无线电修复、科技插件。"},
		"fuel": {"name":"燃油", "kind":"material", "weight":0.3, "desc":"修复渡船所需的珍贵燃料。"},
		"boat_key": {"name":"港务钥匙", "kind":"quest", "weight":0.0, "desc":"守关者身上的渡船控制钥匙。"},
		"family_letter": {"name":"父亲的便条", "kind":"quest", "weight":0.0, "desc":"「我们沿着旧国道回临川。别走隧道。——爸」"},
		"repair_kit": {"name":"维修工具", "kind":"material", "weight":0.8, "desc":"船只与精密设备的维修工具。"},
		"protection_card":{"name":"强化保护卡","kind":"protection","weight":0.0,"rarity":5,"size":[1,1],"desc":"首领掉落。勾选强化保护后，每次强化消耗 1＋当前强化等级整除 10 张。失败保留等级，成功率照常计算。"},
		"secure_case_core":{"name":"保险箱扩展核心","kind":"talent_material","weight":0.18,"rarity":5,"size":[1,1],"shop_disabled":true,"unit_sale_price":500000,"desc":"战区首领掉落的锁舱组件。在养成的保险箱扩容中消耗，永久增加保险箱容量。"},
		"car_upgrade_gold":{"name":"金色强化芯片","kind":"talent_material","weight":0.08,"rarity":5,"size":[1,1],"shop_disabled":true,"desc":"消耗 1 枚，将金色汽车模型强化为红色。"},
		"car_upgrade_red":{"name":"红色强化芯片","kind":"talent_material","weight":0.08,"rarity":6,"size":[1,1],"shop_disabled":true,"desc":"消耗 1 枚，将红色汽车模型强化为彩色。"},
		"awaken_stone":{"name":"觉醒石","kind":"talent_material","weight":0.08,"rarity":6,"size":[1,1],"desc":"极难首领挑战的通关奖励。在角色成长中消耗 1 枚可永久解锁所选角色的觉醒技能。"},
		"talent_medic_filter":{"name":"净烟滤芯","kind":"talent_material","weight":0.08,"rarity":3,"size":[1,1],"desc":"首领挑战击败潮闸破浪者后获得。用于强化医生的烽烟。"},
		"talent_blink_capacitor":{"name":"相位电容","kind":"talent_material","weight":0.08,"rarity":3,"size":[1,1],"desc":"首领挑战击败冷却塔守望者后获得。用于强化威虫的瞬身。"},
		"talent_monkey_seal":{"name":"赤铜行者印","kind":"talent_material","weight":0.08,"rarity":3,"size":[1,1],"desc":"首领挑战击败赤海舰长后获得。用于强化猴哥的身外身。"},
		"talent_dualgun_supply":{"name":"炎纹击针","kind":"talent_material","weight":0.08,"rarity":3,"size":[1,1],"desc":"首领挑战击败撒旦后获得。用于强化双枪的神枪。"},
		"talent_xuanwu_plate":{"name":"天穹玄片","kind":"talent_material","weight":0.08,"rarity":3,"size":[1,1],"desc":"首领挑战击败米迦勒后获得。用于强化玄武的玄甲。"},
		"talent_medic_stat":{"name":"水坝救生配方","kind":"talent_material","weight":0.08,"rarity":4,"size":[1,1],"desc":"强化医生的属性。可从潮汐水坝的战区首领与地标珍藏箱获得。无人生还 1 档起，高价值保险箱也有概率产出。"},
		"talent_blink_stat":{"name":"超导纤维束","kind":"talent_material","weight":0.08,"rarity":4,"size":[1,1],"desc":"强化威虫的属性。可从灰塔研究所的战区首领与地标珍藏箱获得。无人生还 1 档起，高价值保险箱也有概率产出。"},
		"talent_monkey_stat":{"name":"赤海筋骨药","kind":"talent_material","weight":0.08,"rarity":4,"size":[1,1],"desc":"强化猴哥的属性。可从赤港货运区的战区首领与地标珍藏箱获得。无人生还 1 档起，高价值保险箱也有概率产出。"},
		"talent_dualgun_stat":{"name":"熔火耐能核心","kind":"talent_material","weight":0.08,"rarity":4,"size":[1,1],"desc":"强化双枪的属性。可从地狱的战区首领与地标珍藏箱获得。无人生还 1 档起，高价值保险箱也有概率产出。"},
		"talent_xuanwu_stat":{"name":"圣域承力晶","kind":"talent_material","weight":0.08,"rarity":4,"size":[1,1],"desc":"强化玄武的属性。可从天堂的战区首领与地标珍藏箱获得。无人生还 1 档起，高价值保险箱也有概率产出。"},
		"bandage":{"name":"干净绷带","kind":"medicine","weight":0.08,"rarity":0,"medicine_form":"dressing","health":22.0,"desc":"包扎伤口，恢复 22 生命。"},
		"medkit":{"name":"应急血包","kind":"medicine","weight":0.5,"rarity":1,"health":65.0,"desc":"随身应急输血装，恢复 65 生命。"},
		"trauma_kit":{"name":"浓缩血包","kind":"medicine","weight":0.7,"rarity":2,"health":90.0,"desc":"野战输血装，恢复 90 生命。"},
		"adrenaline":_injection("肾上腺素针剂",2,"adrenaline",60.0,{"speed":0.18,"stamina_recovery":0.50},false,0.08),
		"painkiller":_injection("止痛针剂",2,"painkiller",90.0,{"damage_reduction":0.15},false,0.06),
		"regeneration":_injection("再生修复针剂",3,"regeneration",60.0,{"heal_per_second":1.0}),
		"regen_stim":_injection("金髓再生针",4,"regeneration",75.0,{"heal_per_second":2.0},true),
		"surge_stim":_injection("奔流机动针",4,"adrenaline",90.0,{"speed":0.24,"stamina_recovery":0.65},true),
		"guard_stim":_injection("壁垒防护针",4,"painkiller",110.0,{"damage_reduction":0.22},true),
		"phoenix_stim":_injection("涅槃再生针",5,"regeneration",90.0,{"heal_per_second":4.0},true),
		"titan_stim":_injection("铁脊防护针",5,"painkiller",120.0,{"damage_reduction":0.32},true),
		"focus_stim":_injection("鹰眼专注针",5,"focus",80.0,{"accuracy":0.30,"reload_reduction":0.20},true),
		"assault_stim":_injection("突击增幅针",3,"assault",18.0,{"damage_bonus":0.15}),
		"ember_stim":_injection("炽脉增幅针",5,"assault",12.0,{"damage_bonus":0.30},true),
		"prism_guard_stim":_injection("虹彩屏障针",6,"painkiller",1800.0,{"damage_reduction":0.50},true),
		"prism_power_stim":_injection("虹彩强袭针",6,"assault",1800.0,{"damage_bonus":0.50},true),
		"prism_speed_stim":_injection("虹彩疾行针",6,"prism_speed",1800.0,{"speed":0.50},true),
		"prism_tempo_stim":_injection("虹彩疾奏针",6,"attack_speed",1800.0,{"attack_speed":0.50},true),
		"crowbar": _melee("撬棍","blunt",1.7,25,70,0.48,"结实耐用，前期近战主力。"),
		"knife": _melee("野营刀","blade",0.4,17,51,0.28,"攻速快，攻击距离较短。"),
		"axe": _melee("伐木斧","heavy",2.1,43,76,0.76,"沉重有力，也适合采集。"),
		"spear": _melee("自制长矛","polearm",1.3,28,108,0.65,"在安全距离阻击感染者。"),
		"bat": _melee("棒球棍","blunt",1.1,22,78,0.4,"趁手而轻巧。"),
		"m1911": _gun("M1911 手枪",1.1,34,440,0.3,7,1.4,"ammo_45",["pistol"],"大口径半自动手枪。"),
		"glock17": _gun("G17 手枪",0.85,25,430,0.23,17,1.3,"ammo_9mm",["pistol"],"轻便可靠的通用手枪。"),
		"mp5": _gun("MP5 冲锋枪",2.6,22,480,0.095,30,1.8,"ammo_9mm",["smg","rifle"],"近距离连续射击。"),
		"akm": _gun("AKM 步枪",3.1,38,650,0.16,30,2.1,"ammo_762",["rifle"],"高威力突击步枪。"),
		"m4a1": _gun("M4A1 步枪",2.9,31,680,0.12,30,1.8,"ammo_556",["rifle"],"模块化步枪，配件选择丰富。"),
		"remington870": _gun("R870 霰弹枪",3.2,72,300,0.85,6,2.5,"ammo_12g",["shotgun","rifle"],"近距离高伤害泵动霰弹枪。"),
		"sks": _gun("SKS 卡宾枪",3.4,48,760,0.42,10,2.2,"ammo_762",["rifle"],"稳定的半自动步枪。"),
		"mosin": _gun("莫辛步枪",3.8,88,950,1.15,5,2.9,"ammo_762",["rifle"],"射程远、间隔长的栓动步枪。"),
		"p226": _gun("P226 手枪",0.96,29,460,0.27,15,1.35,"ammo_9mm",["pistol"],"精准通勤手枪，平衡射程与装填。"),
		"usp45": _gun("USP45 手枪",1.05,36,450,0.34,12,1.6,"ammo_45",["pistol"],"大口径战术手枪，十二发弹匣。"),
		"ump45": _gun("UMP45 冲锋枪",2.4,30,470,0.14,25,1.9,"ammo_45",["smg","rifle"],"低射速大口径冲锋枪。"),
		"p90": _gun("P90 冲锋枪",2.8,20,530,0.075,50,2.4,"ammo_57",["smg","rifle"],"高速五十发个人防卫武器。"),
		"aug": _gun("AUG 突击步枪",3.3,33,720,0.14,30,2.2,"ammo_556",["rifle"],"紧凑无托步枪，中远距离稳定输出。"),
		"scar_h": _gun("SCAR-H 战斗步枪",3.7,47,760,0.21,20,2.35,"ammo_762n",["rifle"],"全威力步枪弹，火力强但弹匣较小。"),
		"svd": _gun("SVD 精确射手步枪",4.3,67,900,0.62,10,2.5,"ammo_762",["rifle","dmr"],"半自动精确射手平台，适合中远距离点射。"),
		"m24": _gun("M24 狙击步枪",5.1,112,1150,1.5,5,3.1,"ammo_762n",["rifle","sniper"],"高威力栓动狙击枪，射击后需较长间隔。"),
		"m249": _gun("M249 轻机枪",7.5,29,710,0.10,100,5.8,"ammo_556",["rifle","machinegun"],"一百发弹链持续压制，重且换弹缓慢。"),
		"benelli_m4": _gun("M4 半自动霰弹枪",3.8,66,330,0.46,7,3.0,"ammo_12g",["shotgun","rifle"],"八枚霰弹散射，近距离连续阻击。"),
		"awm": _gun("AWM 狙击步枪",6.5,145,1320,1.72,5,3.5,"ammo_338",["rifle","sniper"],".338 远程栓动平台，强力单发与长射击间隔。"),
		"barrett_m82": _gun("巴雷特 M82",12.9,175,1260,1.4,10,4.7,"ammo_50bmg",["rifle","sniper"],"重型半自动狙击平台，威力与声响都很突出。"),
		"compound_bow": _gun("复合弓",1.7,68,610,0.95,1,0.72,"ammo_arrow",["bow"],"安静的单箭武器，开弓与搭箭需要节奏。"),
		"saiga12": _gun("Saiga-12 半自动霰弹枪",3.6,64,350,0.38,8,2.6,"ammo_12g",["shotgun","rifle"],"弹匣供弹的半自动霰弹枪，近战压制。"),
		"ksg": _gun("KSG 双管仓霰弹枪",3.1,78,320,0.91,14,4.2,"ammo_12g",["shotgun","rifle"],"双管弹仓容量较高，逐发装填时间较长。"),
		"g36c": _gun("G36C 突击步枪",2.8,30,660,0.105,30,1.9,"ammo_556",["rifle"],"紧凑步枪，适合建筑之间的短距移动。"),
		"vector": _gun("Vector 冲锋枪",2.7,24,460,0.068,25,1.75,"ammo_45",["smg","rifle"],"极高射速的近距离冲锋枪，需管理弹药。"),
		"ammo_338":{"name":".338 马格南弹","kind":"ammo","weight":0.045,"desc":"AWM 使用的远程狙击弹。"},
		"ammo_50bmg":{"name":".50 BMG 弹药","kind":"ammo","weight":0.115,"desc":"巴雷特 M82 使用的重型狙击弹。"},
		"ammo_arrow":{"name":"复合弓箭矢","kind":"ammo","weight":0.035,"desc":"复合弓使用的箭矢，各品质具有不同穿透力。"},
		"ammo_57":{"name":"5.7mm 弹药","kind":"ammo","weight":0.009,"desc":"P90 使用的轻型高速弹。"},
		"ammo_762n":{"name":"7.62 NATO 弹药","kind":"ammo","weight":0.025,"desc":"SCAR-H / M24 使用，与通用 7.62mm 弹药不互通。"},
		"ammo_9mm": {"name":"9mm 弹药", "kind":"ammo", "weight":0.012,"desc":"G17 / P226 / MP5 使用。"},
		"ammo_45": {"name":".45 弹药", "kind":"ammo", "weight":0.018,"desc":"M1911 / USP45 / UMP45 使用。"},
		"ammo_556": {"name":"5.56mm 弹药", "kind":"ammo", "weight":0.012,"desc":"M4A1 / AUG / M249 使用。"},
		"ammo_762": {"name":"7.62mm 弹药", "kind":"ammo", "weight":0.024,"desc":"AKM / SKS / SVD / 莫辛使用。"},
		"ammo_12g": {"name":"12 号霰弹", "kind":"ammo", "weight":0.04,"desc":"R870 / M4 半自动霰弹枪使用。"},
		"survey_pack":{"name":"测绘行军包","kind":"equipment","slot":"backpack","weight":2.2,"capacity":36.0,"grid":[14,12],"size":[3,4],"weight_reduction":0.38,"desc":"14×12 格，负重 +36 kg，内容物减重38%；可扩两行。"},
		"cargo_pack":{"name":"重载远行包","kind":"equipment","slot":"backpack","weight":3.2,"capacity":48.0,"grid":[16,14],"size":[4,4],"weight_reduction":0.42,"desc":"16×14 格，负重 +48 kg，内容物减重42%；可安装储存芯片。"},
		"machete":_melee("开山刀","blade",1.1,34,65,0.40,"轻快的短距劈砍武器。"),
		"fire_axe":_melee("消防斧","heavy",2.8,61,72,0.88,"高伤害重斧，攻击间隔较长。"),
		"katana":_melee("长柄战刀","blade",1.5,43,85,0.53,"攻速与触及距离均衡。"),
		"war_hammer":_melee("破拆重锤","heavy",5.0,86,66,1.15,"缓慢但威力很高的重型近战武器。"),
		"halberd":_melee("改制长戟","polearm",3.1,55,115,0.92,"长距离宽幅突刺，适合控制正前方的接近路线。"),
		"tidegate_anchor":_melee("水压破浪锚","heavy",5.6,202,140,1.02,"潮闸破浪者极难首通奖励。重锚砸出翻涌的水压冲击波。"),
		"frostline_lance":_melee("霜脉贯柱枪","polearm",3.9,171,195,0.72,"冷却塔守望者极难首通奖励。枪尖沿直线推开一列碎冰。"),
		"redtide_cutlass":_melee("赤潮登舷刃","blade",2.8,126,131,0.46,"赤海舰长极难首通奖励。连斩迸出一对交错的炽红刃弧。"),
		"reaper_scythe":_melee("死神镰刀","polearm",4.8,180,160,0.85,"撒旦极难首通奖励。横扫时释放三道短程追踪冤魂。"),
		"angel_sword":_melee("天使之剑","blade",3.2,145,145,0.58,"米迦勒极难首通奖励。挥出带双翼轮廓的金色剑气。"),
		"ep9_lightsaber":_melee("极昼光剑","blade",2.6,167,145+20.0/NON_SNIPER_RANGE_SCALE,0.58,"未来 EP9 单车战力成就奖励。以光刃近身斩击。手持时按 0 切换白、红、蓝、绿、紫五种光色，每种光色对应不同战斗属性。"),
		"light_pack": {"name":"帆布背包", "kind":"equipment", "slot":"backpack","weight":0.5,"capacity":8.0,"desc":"负重上限 +8 kg；8×6 格。只有装备中的背包提供空间，备用包不含内部容器。"},
		"hiking_pack": {"name":"登山背包", "kind":"equipment", "slot":"backpack","weight":1.1,"capacity":16.0,"desc":"负重上限 +16 kg；10×8 格。装备后替换原背包，备用包折叠存放。"},
		"military_pack": {"name":"远征背包", "kind":"equipment", "slot":"backpack","weight":1.8,"capacity":24.0,"desc":"负重上限 +24 kg；12×10 格。备用包没有内部空间，不允许容器嵌套。"},
		"reinforced_pack": {"name":"加固登山包","kind":"equipment","slot":"backpack","weight":1.4,"capacity":20.0,"desc":"10×8 格；内容物减重 25%，可扩展两行。"},
		"expedition_pack": {"name":"科考远征包","kind":"equipment","slot":"backpack","weight":1.6,"capacity":28.0,"desc":"12×10 格；内容物减重 35%，可扩展两行。"},
		"cap": {"name":"防护帽", "kind":"equipment", "slot":"helmet","weight":0.3,"armor":0.06,"desc":"受到的伤害减少 6%。"},
		"helmet": {"name":"战术头盔", "kind":"equipment", "slot":"helmet","weight":1.1,"armor":0.14,"desc":"受到的伤害减少 14%。"},
		"jacket": {"name":"厚实外套", "kind":"equipment", "slot":"vest","weight":0.7,"armor":0.09,"desc":"受到的伤害减少 9%。"},
		"vest": {"name":"防弹背心", "kind":"equipment", "slot":"vest","weight":2.2,"armor":0.24,"desc":"受到的伤害减少 24%。"},
		"light_rig":{"name":"轻型勤务弹挂","kind":"equipment","slot":"rig","weight":0.6,"grid":[6,2],"size":[2,2],"desc":"独立 6×2 收纳格，自动优先整理弹药与药品。"},
		"tactical_rig":{"name":"战术模块弹挂","kind":"equipment","slot":"rig","weight":1.0,"grid":[8,2],"size":[3,2],"desc":"独立 8×2 收纳格，自动优先整理弹药与药品。"},
		"assault_rig":{"name":"重型突击弹挂","kind":"equipment","slot":"rig","weight":1.5,"grid":[10,3],"size":[3,3],"desc":"独立 10×3 收纳格，自动优先整理弹药与药品。"},
		"padded_legs":{"name":"加衬护腿","kind":"equipment","slot":"legs","weight":0.6,"armor":0.08,"size":[2,2],"desc":"腿部基础防护 8%。"},
		"tactical_legs":{"name":"战术护腿","kind":"equipment","slot":"legs","weight":1.2,"armor":0.16,"size":[2,3],"desc":"腿部基础防护 16%。"},
		"armored_legs":{"name":"复合装甲护腿","kind":"equipment","slot":"legs","weight":2.0,"armor":0.23,"size":[2,3],"desc":"腿部基础防护 23%。"},
		"ballistic_helmet":{"name":"复合防弹头盔","kind":"equipment","slot":"helmet","weight":1.5,"armor":0.22,"desc":"头部基础防护 22%。"},
		"plate_carrier":{"name":"重型插板护甲","kind":"equipment","slot":"vest","weight":3.2,"armor":0.32,"size":[3,3],"desc":"胸部基础防护 32%。"},
		"red_dot": _attachment("红点瞄具","optic",0.18,{"range":1.12},["all"],"瞄准距离 +12%。"),
		"scope_4x": _attachment("4 倍瞄准镜","optic",0.4,{"range":1.35,"view_range":1.22,"accuracy":1.15,"cooldown_flat":0.016},["rifle"],"攻击间隔 +0.016 秒，视野 +22%、精度 +15%、射程 +35%。"),
		"scope_8x": _attachment("8 倍远距瞄准镜","optic",0.62,{"range":1.55,"view_range":1.42,"accuracy":1.30,"cooldown_flat":0.02},["rifle","sniper","dmr"],"攻击间隔 +0.020 秒，视野 +42%、精度 +30%、射程 +55%。"),
		"thermal_scope": _attachment("热成像瞄具","optic",0.55,{"range":1.42,"view_range":1.25,"accuracy":1.18,"damage":1.08},["rifle"],"科技瞄具：视野 +25%、精度 +18%、射程 +42%，伤害 +8%。"),
		"vertical_grip": _attachment("垂直握把","grip",0.16,{"cooldown_flat":-0.02},["rifle","smg"],"攻击间隔 −0.020 秒。"),
		"angled_grip": _attachment("轻量握把","grip",0.12,{"reload":0.88},["rifle","smg"],"装填时间 -12%。"),
		"suppressor": _attachment("消音器","muzzle",0.32,{"noise":0.35,"damage":0.95},["pistol","smg","rifle"],"枪声范围 -65%，伤害 -5%。"),
		"compensator": _attachment("枪口制退器","muzzle",0.2,{"cooldown_flat":-0.024,"noise":1.1},["all"],"攻击间隔 −0.024 秒，噪音 +10%。"),
		"light_stock": _attachment("轻量枪托","stock",0.3,{"reload":0.88},["rifle","smg"],"装填时间 -12%。"),
		"precision_stock": _attachment("精密枪托","stock",0.5,{"damage":1.1,"range":1.08},["rifle"],"伤害 +10%，射程 +8%。"),
		"extended_mag": _attachment("扩容弹匣","magazine",0.25,{"magazine":1.5,"reload":1.12},["all"],"弹匣容量 +50%，装填时间 +12%。"),
		"quick_mag": _attachment("快速弹匣","magazine",0.2,{"reload":0.72},["all"],"装填时间 -28%。"),
		"plugin_damage": _plugin("增压核心",{"damage_flat":18.0},"ranged"),
		"plugin_speed": _plugin("疾速处理器",{"cooldown_flat":-0.025},"ranged"),
		"plugin_range": _plugin("弹道校准器",{"range_flat":110.0},"ranged"),
		"plugin_reload": _plugin("供弹协处理器",{"reload_flat":-0.45},"ranged"),
		"plugin_quiet": _plugin("声学抑制核心",{"noise_flat":-160.0},"ranged"),
		"plugin_capacity": _plugin("空间弹仓",{"magazine_flat":8.0},"ranged"),
		"plugin_crit": _plugin("弱点分析芯片",{"crit_chance_flat":10.0},"ranged"),
		"plugin_crit_damage": _plugin("暴击增幅芯片",{"crit_damage_flat":60.0},"ranged"),
		"plugin_penetration": _plugin("穿甲计算芯片",{"penetration_flat":8.4},"ranged"),
		"plugin_armor": _plugin("复合装甲芯片",{"armor_rating_flat":30.0},"armor"),
		"plugin_shield": _plugin("屏障储能芯片",{"shield_add":75.0},"armor"),
		"plugin_shield_regen": _plugin("屏障再生芯片",{"shield_regen_add":8.0},"armor"),
		"plugin_impact_damper": _plugin("冲击缓冲芯片",{"guard_flat":5.0},"armor"),
		"plugin_shield_restart": _plugin("屏障复位芯片",{"shield_recharge_reduction_add":0.30},"armor","受击后护盾恢复等待最低为 1.5 秒。"),
		"plugin_storage":_plugin("负载分配芯片",{"capacity_add":8.0},"storage"),
		"plugin_compression":_plugin("压缩收纳芯片",{"weight_flat":3.0},"storage"),
		"plugin_grid":_plugin("折叠空间芯片",{"grid_rows_add":2.0},"storage","仅扩容当前背包或弹挂。拆卸前须留够空间。"),
		"plugin_grid_width":_plugin("横向扩舱芯片",{"grid_columns_add":1.0},"storage","仅扩容当前背包或弹挂。拆卸前须留够空间。"),
		"plugin_load_stabilizer":_plugin("稳载平衡芯片",{"overload_speed_flat":7.0},"storage","超重时补偿移速。达到负重上限的两倍仍会停步。"),
		"plugin_blade":_plugin("锋刃增幅芯片",{"damage_flat":18.0},"melee"),
		"plugin_melee_speed":_plugin("动作协调芯片",{"cooldown_flat":-0.08},"melee"),
		"plugin_melee_range":_plugin("延展挥击芯片",{"range_flat":5.0},"melee"),
		"plugin_melee_coverage":_plugin("弧面扩展芯片",{"coverage_flat":24.0},"melee"),
		"plugin_melee_efficiency":_plugin("省力驱动芯片",{"stamina_cost_flat":-1.40},"melee"),
		"plugin_overclock": _plugin("过载芯片",{"damage_flat":25.0,"cooldown_flat":-0.015,"noise_flat":140.0},"ranged")
	}
	data.merge({
		"holo_sight":_attachment("全息速瞄镜","optic",0.26,{"accuracy":1.14,"range":1.18},["all"],"精度 +14%、射程 +18%，快速捕获近距目标。"),
		"recon_scope":_attachment("侦察复合瞄具","optic",0.7,{"accuracy":1.45,"view_range":1.50,"range":1.55,"reload":1.08},["rifle","dmr","sniper"],"顶级侦察瞄具：视野 +50%、精度 +45%，装填时间 +8%。",2),
		"stabilizing_grip":_attachment("稳态战术握把","grip",0.22,{"accuracy":1.18,"cooldown_flat":-0.01},["rifle","smg"],"攻击间隔 −0.010 秒，精度 +18%。",1),
		"servo_grip":_attachment("伺服阻尼握把","grip",0.35,{"accuracy":1.25,"cooldown_flat":-0.032,"reload":1.04},["rifle","smg"],"攻击间隔 −0.032 秒，精度 +25%、装填时间 +4%。",2),
		"flash_hider":_attachment("消焰器","muzzle",0.13,{"noise":0.85,"accuracy":1.08},["pistol","smg","rifle"],"声响范围 -15%、精度 +8%。"),
		"hybrid_suppressor":_attachment("复合声学枪口","muzzle",0.40,{"noise":0.24,"accuracy":1.15,"range":1.08},["pistol","smg","rifle"],"顶级复合枪口：声音范围 -76%，精度 +15%，不降低伤害。",2),
		"adaptive_stock":_attachment("自适应平衡枪托","stock",0.55,{"damage":1.14,"accuracy":1.15,"reload":0.86},["rifle","smg"],"顶级枪托：伤害 +14%、精度 +15%、装填时间 -14%。",2),
		"drum_mag":_attachment("双鼓供弹组件","magazine",0.8,{"magazine":2.0,"reload":1.20},["rifle","smg"],"顶级双鼓：弹匣容量翻倍，装填时间 +20%。",2),
		"weapon_light":_attachment("战术白光灯","light",0.16,{"accuracy":1.02},["pistol","smg","rifle"],"战术灯：精度 +2%。"),
		"wide_light":_attachment("广域照明灯","light",0.25,{"accuracy":1.04},["pistol","smg","rifle"],"精度 +4%。",1),
		"spectral_light":_attachment("多谱段识别灯","light",0.28,{"accuracy":1.12},["pistol","smg","rifle"],"顶级识别灯：精度 +12%。",2),
		"red_laser":_attachment("红色指示激光","laser",0.08,{"accuracy":1.12},["pistol","smg","rifle"],"精度 +12%。"),
		"green_laser":_attachment("绿色校准激光","laser",0.10,{"accuracy":1.20,"crit_chance_add":0.025},["pistol","smg","rifle"],"精度 +20%，暴击率 +2.5 个百分点。",1),
		"targeting_laser":_attachment("主动追踪激光","laser",0.18,{"accuracy":1.30,"crit_chance_add":0.05},["pistol","smg","rifle"],"顶级激光：精度 +30%，暴击率 +5 个百分点。",2),
		"optic_riser":_attachment("标准瞄具增高架","riser",0.08,{"accuracy":1.06},["all"],"优化观察轴线，精度 +6%。"),
		"offset_riser":_attachment("偏置快瞄增高架","riser",0.12,{"accuracy":1.10,"cooldown_flat":-0.006},["rifle","smg"],"攻击间隔 −0.006 秒，精度 +10%。",1),
		"carbon_riser":_attachment("碳纤维稳定增高架","riser",0.05,{"accuracy":1.16},["rifle","smg"],"顶级增高架：精度 +16%。",2),
		"short_barrel":_attachment("短管突击组件","barrel",0.25,{"cooldown_flat":-0.012,"reload":0.94,"range":0.90,"noise":1.15},["pistol","smg","rifle"],"攻击间隔 −0.012 秒，装填时间 −6%、射程 −10%、声响半径 +15%。"),
		"long_barrel":_attachment("加长精密枪管","barrel",0.55,{"damage":1.06,"range":1.20,"accuracy":1.10,"cooldown_flat":0.008,"noise":0.92},["rifle","smg"],"攻击间隔 +0.008 秒，伤害 +6%、射程 +20%、精度 +10%、声响半径 −8%。",1),
		"match_barrel":_attachment("竞赛级复合枪管","barrel",0.65,{"damage":1.14,"range":1.30,"accuracy":1.22,"penetration_add":0.04,"noise":0.90},["rifle","smg"],"顶级枪管：伤害 +14%、射程 +30%、精度 +22%、穿甲 +2.8 点，声响半径 -10%。",2)
	},true)
	data.merge({
		"prism_optic":_attachment("棱镜观测瞄具","optic",0.68,{"view_range":1.65,"range":1.62,"accuracy":1.54,"reload":1.06},["all"],"视野 +65%，射程 +62%，精度 +54%，装填时间 +6%。",PRISM_ATTACHMENT_TIER),
		"prism_grip":_attachment("棱镜稳压握把","grip",0.33,{"cooldown_flat":-0.042,"accuracy":1.32,"reload":1.02},["all"],"攻击间隔 −0.042 秒，精度 +32%、装填时间 +2%。",PRISM_ATTACHMENT_TIER),
		"prism_muzzle":_attachment("棱镜静流枪口","muzzle",0.42,{"noise":0.18,"range":1.12},["all"],"声响半径 −82%，射程 +12%。",PRISM_ATTACHMENT_TIER),
		"prism_stock":_attachment("棱镜缓冲枪托","stock",0.56,{"damage":1.19,"accuracy":1.21,"reload":0.81},["all"],"伤害 +19%，精度 +21%，装填时间 −19%。",PRISM_ATTACHMENT_TIER),
		"prism_magazine":_attachment("棱镜供弹盒","magazine",0.78,{"magazine":2.25,"reload":1.10},["all"],"弹匣容量 +125%，装填时间 +10%。",PRISM_ATTACHMENT_TIER),
		"prism_light":_attachment("棱镜导光灯","light",0.26,{"accuracy":1.18,"view_range":1.04},["all"],"精度 +18%，视野 +4%。",PRISM_ATTACHMENT_TIER),
		"prism_laser":_attachment("棱镜定向激光","laser",0.17,{"accuracy":1.38,"crit_chance_add":0.075},["all"],"精度 +38%，暴击率 +7.5 个百分点。",PRISM_ATTACHMENT_TIER),
		"prism_riser":_attachment("棱镜稳定增高架","riser",0.07,{"accuracy":1.24,"view_range":1.05},["all"],"精度 +24%，视野 +5%。",PRISM_ATTACHMENT_TIER),
		"prism_barrel":_attachment("棱镜复合枪管","barrel",0.67,{"damage":1.21,"range":1.38,"accuracy":1.28,"penetration_add":0.065,"noise":0.87},["all"],"伤害 +21%，射程 +38%，精度 +28%，穿甲 +4.55 点，声响半径 −13%。",PRISM_ATTACHMENT_TIER),
	})
	data.akm.name="AK47 / AKM 突击步枪"
	for id in ["thermal_scope","scope_8x"]:data[id].attachment_tier=2
	for id in ["scope_4x","precision_stock","suppressor","extended_mag","quick_mag"]:data[id].attachment_tier=1

	var armor_definitions:Dictionary=armor_models()
	for id in armor_definitions:data[id]=armor_definitions[id]
	var storage_prices:Dictionary=storage_model_prices()
	for id in storage_prices:
		data[id].base_shop_price=int(storage_prices[id]);data[id].nominal_shop_price=int(storage_prices[id])*Economy.DIVISOR
		data[id].storage_model=true
	var collection_data: Dictionary = collectible_defs()
	data.spear.melee_thrust_width=18.0
	data.halberd.melee_thrust_width=24.0
	data.war_hammer.melee_signature="hammer_sparks"
	data.katana.melee_signature="steel_crescent"
	data.tidegate_anchor.melee_special="tide_surge"
	data.tidegate_anchor.melee_arc_cos=-0.24
	data.tidegate_anchor.melee_targets=8
	data.tidegate_anchor.melee_tint=Color("79cdd3")
	data.frostline_lance.melee_thrust_width=24.0
	data.frostline_lance.melee_special="frost_shards"
	data.frostline_lance.melee_targets=5
	data.frostline_lance.melee_tint=Color("bceaff")
	data.redtide_cutlass.melee_arc_cos=0.02
	data.redtide_cutlass.melee_special="ember_cross"
	data.redtide_cutlass.melee_targets=4
	data.redtide_cutlass.melee_tint=Color("f3a769")
	data.reaper_scythe.melee_special="reaper_soul"
	data.reaper_scythe.penetration=0.12
	data.reaper_scythe.melee_arc_cos=-0.10
	data.reaper_scythe.melee_targets=7
	data.angel_sword.melee_special="angel_wave"
	data.angel_sword.penetration=0.20
	data.angel_sword.melee_arc_cos=0.15
	data.angel_sword.melee_targets=5
	for relic_id in ["tidegate_anchor","frostline_lance","redtide_cutlass","reaper_scythe","angel_sword"]:
		var relic:Dictionary=data[relic_id]
		relic.challenge_exclusive=true
		relic.shop_disabled=true
		relic.weapon_category="elite"
		relic.resale_gun="awm"
		relic.resale_multiplier=0.94
	data.ep9_lightsaber.race_reward_only=true
	data.ep9_lightsaber.shop_disabled=true
	data.ep9_lightsaber.weapon_category="elite"
	data.ep9_lightsaber.resale_gun="barrett_m82"
	data.ep9_lightsaber.resale_multiplier=1.06
	data.ep9_lightsaber.melee_signature="lightsaber"
	data.ep9_lightsaber.melee_arc_cos=0.15
	data.ep9_lightsaber.melee_targets=5
	for id in collection_data:
		var collectible: Dictionary = collection_data[id].duplicate(true)
		collectible.kind = "collectible"
		collectible.weight = float(collectible.get("weight",0.08*int(collectible.size[0])*int(collectible.size[1])))
		data[id] = collectible
	data.merge(Elemental.definitions(),false)
	data.merge(preload("res://scripts/raid_contracts.gd").definitions(),false)
	for id in data:
		var item: Dictionary = data[id]
		if item.kind=="attachment":
			item.rarity=ATTACHMENT_RARITIES[int(item.attachment_tier)]
		item.size = item.get("size",[2,2] if item.kind=="equipment" else [1,1])
		item.stack_max = 1
		match str(item.kind):
			"ammo": item.stack_max = 60
			"medicine": item.stack_max = 5
			"material": item.stack_max = 20
			"talent_material": item.stack_max = 20
			"plugin", "attachment", "upgrade": item.stack_max = 1
			"gun": item.size = [4,2]
			"melee": item.size = [1,3]
			"equipment": item.size = item.get("size",[2,2])
	for info: Dictionary in Elemental.ELEMENTS.values():data[info.core].stack_max=25
	var sizes: Dictionary = {
		"machete":[1,3], "fire_axe":[2,4], "katana":[1,4], "war_hammer":[2,4], "halberd":[2,5], "wood":[2,1], "scrap":[2,1], "stone":[2,1], "fuel":[1,2], "repair_kit":[2,2], "medkit":[2,2], "trauma_kit":[2,2],
		"knife":[1,2], "axe":[2,3], "spear":[1,5], "bat":[1,4],
		"vector":[3,2], "compound_bow":[2,3], "scope_8x":[2,1], "p226":[2,1], "usp45":[2,1], "ump45":[3,2], "p90":[3,2], "glock17":[2,1], "m1911":[2,1], "mp5":[3,2], "remington870":[4,2], "mosin":[4,2],
		"light_pack":[2,3], "hiking_pack":[3,3], "military_pack":[3,4], "vest":[3,3], "cap":[2,1],
		"scope_4x":[2,1], "thermal_scope":[2,1], "suppressor":[2,1], "light_stock":[2,1], "precision_stock":[2,1]
	}
	for id in sizes: data[id].size = sizes[id]
	data.tidegate_anchor.size=[2,5];data.frostline_lance.size=[1,5];data.redtide_cutlass.size=[1,4]
	data.reaper_scythe.size=[2,5];data.angel_sword.size=[2,4]
	data.ep9_lightsaber.size=[1,4]
	# Each bit represents an occupied column in the upright inventory sprite.
	data.war_hammer.grid_shape=[3,3,1,1]
	data.tidegate_anchor.grid_shape=[3,3,3,1,1]
	data.reaper_scythe.grid_shape=[3,3,3,2,2]
	data.angel_sword.grid_shape=[1,1,3,1]
	data.legacy_manifest.stack_max=1000000
	data.protection_card.stack_max=50
	data.electronics.stack_max = 10
	data.fuel.stack_max = 5
	data.repair_kit.stack_max = 1
	data.light_pack.grid = [8,6]
	data.hiking_pack.grid = [10,8]
	data.military_pack.grid = [12,10]
	data.reinforced_pack.grid = [10,8]
	data.reinforced_pack.size = [3,3]
	data.expedition_pack.grid = [12,10]
	data.expedition_pack.size = [3,4]
	for pair in [["light_pack",0.10],["hiking_pack",0.20],["military_pack",0.30],["reinforced_pack",0.25],["expedition_pack",0.35]]:
		data[pair[0]].weight_reduction = pair[1]
	var classes: Dictionary={"awm":"sniper","barrett_m82":"sniper","compound_bow":"bow","saiga12":"shotgun","ksg":"shotgun","g36c":"ar","vector":"smg","m1911":"pistol","glock17":"pistol","p226":"pistol","usp45":"pistol","mp5":"smg","ump45":"smg","p90":"smg","akm":"ar","m4a1":"ar","aug":"ar","scar_h":"ar","sks":"dmr","svd":"dmr","mosin":"sniper","m24":"sniper","m249":"machinegun","remington870":"shotgun","benelli_m4":"shotgun"}
	var coefficients: Dictionary={"awm":5.2,"barrett_m82":7.5,"compound_bow":1.6,"saiga12":2.8,"ksg":3.0,"g36c":2.6,"vector":2.1,"p226":1.2,"usp45":1.3,"ump45":1.7,"p90":2.2,"aug":2.8,"scar_h":3.4,"svd":3.2,"m24":3.8,"m249":4.0,"benelli_m4":2.6}
	for id in classes:
		data[id].gun_class=classes[id]
		data[id].fire_mode="automatic" if classes[id] in ["smg","ar","machinegun"] else ("bolt" if classes[id]=="sniper" else "semi")
		data[id].pellets=8 if classes[id]=="shotgun" else 1
		data[id].spread=0.18 if classes[id]=="shotgun" else (0.035 if classes[id]=="machinegun" else 0.0)
		data[id].accuracy=1.0
		if classes[id]=="sniper":data[id].accuracy=1.20
		if classes[id]=="machinegun":data[id].accuracy=0.80
		if coefficients.has(id):data[id].value_coefficient=coefficients[id]
	data.compound_bow.fire_mode="draw"
	data.compound_bow.noise=55.0
	data.compound_bow.accuracy=1.1
	data.barrett_m82.noise=850.0
	data.awm.noise=650.0
	for id in weapon_models():
		data[id].merge(weapon_models()[id],true)
		if data[id].gun_class=="sniper":
			data[id].damage*=SNIPER_DAMAGE_MULTIPLIER
			data[id].view_range*=1.18
	for id in ["war_hammer","tidegate_anchor","frostline_lance","redtide_cutlass","reaper_scythe","angel_sword","ep9_lightsaber"]:
		data[id].view_range=data.m24.view_range
		data[id].fixed_melee_view=true
	ForgeGear.populate(data)
	_freeze(data)
	_items_cache = data
	return _items_cache

static func _freeze(value) -> void:
	if value is Dictionary:
		for child in value.values(): _freeze(child)
		value.make_read_only()
	elif value is Array:
		for child in value: _freeze(child)
		value.make_read_only()

# Old saves may contain these IDs in unopened containers or on the ground.
static func retired_food(id: String) -> bool:
	return id in [
		"water", "canned_beans", "canned_fish", "canned_meat", "canned_peaches", "bread", "crackers", "rice",
		"noodles", "oats", "apple", "pear", "banana", "orange", "berries", "carrot", "tomato", "potato",
		"corn", "jerky", "sausage", "nuts", "chocolate", "energy_bar", "soup", "stew", "cooked_fish",
		"coffee", "tea", "juice", "milk", "soda",
	]

static func without_retired_food(entries: Array) -> Array:
	return entries.filter(func(entry):
		if entry is Dictionary:
			return not retired_food(str(entry.get("id", "")))
		if entry is Array and not entry.is_empty():
			return not retired_food(str(entry[0]))
		return true
	)

static func _melee(title:String,subtype:String,w:float,d:float,r:float,c:float,description:String) -> Dictionary:
	return {"name":title,"kind":"melee","melee_subtype":subtype,"slot":"weapon","weight":w,"damage":d,"range":r,"cooldown":c,"noise":65.0,"desc":description}

static func melee_subtype_name(definition: Dictionary) -> String:
	return MELEE_SUBTYPES.get(str(definition.get("melee_subtype", "")), "近战")

static func _gun(title:String,w:float,d:float,r:float,c:float,m:int,re:float,ammo:String,tags:Array,description:String) -> Dictionary:
	return {"name":title,"kind":"gun","slot":"weapon","weight":w,"damage":d,"range":r,"cooldown":c,"noise":520.0,"magazine":m,"reload":re,"ammo_type":ammo,"tags":tags,"desc":description}

static func _attachment(title:String,slot:String,w:float,mods:Dictionary,tags:Array,description:String,tier:int=0) -> Dictionary:
	return {"name":title,"kind":"attachment","weight":w,"slot":slot,"mods":mods,"tags":tags,"desc":description,"attachment_tier":tier}

static func _plugin(title:String,mods:Dictionary,group:String,notes:String="") -> Dictionary:
	var description := _format_stat_changes(mods,group=="melee")
	if not notes.is_empty():description+="。"+notes
	return {"name":title,"kind":"plugin","weight":0.1,"mods":mods,"plugin_group":group,"desc":description,"plugin_notes":notes}

static func recipes() -> Dictionary:
	return {
		"bandage":{"name":"干净绷带 ×2","cost":{"cloth":3},"result":"bandage","qty":2,"station":"hand","desc":"手工制作"},
		"spear":{"name":"自制长矛","cost":{"wood":4,"scrap":2},"result":"spear","qty":1,"station":"hand","desc":"手工制作"},
		"axe":{"name":"伐木斧","cost":{"wood":3,"scrap":6},"result":"axe","qty":1,"station":"workbench","desc":"需要工作台"},
		"hiking_pack":{"name":"登山背包","cost":{"cloth":10,"scrap":3},"result":"hiking_pack","qty":1,"station":"workbench","desc":"需要工作台"},
		"reinforced_pack":{"name":"加固登山包","cost":{"cloth":16,"scrap":10},"result":"reinforced_pack","qty":1,"station":"workbench","desc":"内容物减重25%；10×8格"},
		"military_pack":{"name":"远征背包","cost":{"cloth":22,"scrap":12,"electronics":3},"result":"military_pack","qty":1,"station":"workbench","desc":"内容物减重30%；12×10格"},
		"expedition_pack":{"name":"科考远征包","cost":{"cloth":28,"scrap":18,"electronics":8},"result":"expedition_pack","qty":1,"station":"workbench","desc":"内容物减重35%；12×10格"},
		"medkit":{"name":"应急血包","cost":{"bandage":3,"cloth":3},"result":"medkit","qty":1,"station":"workbench","desc":"需要工作台"},
		"repair_kit":{"name":"维修工具","cost":{"scrap":8,"wood":3},"result":"repair_kit","qty":1,"station":"workbench","desc":"需要工作台"},
		"suppressor":{"name":"消音器","cost":{"scrap":8,"cloth":3},"result":"suppressor","qty":1,"station":"workbench","desc":"需要工作台"},
		"plugin_damage":{"name":"增压核心","cost":{"electronics":4,"scrap":6},"result":"plugin_damage","qty":1,"station":"workbench","desc":"需要工作台"},
		"plugin_reload":{"name":"供弹协处理器","cost":{"electronics":3,"scrap":5},"result":"plugin_reload","qty":1,"station":"workbench","desc":"需要工作台"},
	}

static func builds() -> Dictionary:
	return {
		"floor":{"name":"木地板","cost":{"wood":2},"hp":120,"solid":false,"desc":"可独立铺设的营地地面"},
		"roof":{"name":"木屋顶","cost":{"wood":3,"cloth":1},"hp":100,"solid":false,"desc":"遮蔽营地；进入屋下时自动淡出，保持视野"},
		"wall":{"name":"木墙","cost":{"wood":4},"hp":180,"solid":true,"desc":"阻挡感染者，构筑庇护所"},
		"door":{"name":"木门","cost":{"wood":4,"scrap":1},"hp":140,"solid":true,"desc":"靠近按 E 开关"},
		"window":{"name":"窗墙","cost":{"wood":3,"scrap":1},"hp":110,"solid":true,"desc":"保留视野的围墙"},
		"workbench":{"name":"工作台","cost":{"wood":8,"scrap":4},"hp":150,"solid":true,"desc":"解锁武器、装备与科技制作"},
		"campfire":{"name":"篝火","cost":{"wood":4,"stone":3},"hp":80,"solid":false,"desc":"在夜间照亮营地"},
		"chest":{"name":"储物箱","cost":{"wood":5,"scrap":1},"hp":100,"solid":true,"desc":"把统一背包中的材料存进箱子"},
		"bed":{"name":"简易床铺","cost":{"wood":5,"cloth":4},"hp":80,"solid":false,"desc":"休息恢复生命与体力"},
	}

static func enhancement_eligible(entry: Dictionary) -> bool:
	var item: Dictionary = items().get(str(entry.get("id","")),{})
	return item.get("kind","") in ["gun","melee"] or item.get("slot","") in ["helmet","vest","backpack","rig","legs"]

static func quality_for_level(level: int) -> int:
	return 6 if level>=80 else mini(5,int(clampi(level,0,100)/5))

static func progression_level(entry: Dictionary) -> int:
	var level: int = int(entry.get("upgrade",0))
	if int(entry.get("progression_version",0))<1 or not entry.has("upgrade"): level=maxi(level,level_for_quality(int(entry.get("rarity",0))))
	return clampi(level,0,100)

static func affixes() -> Dictionary:
	if not _affixes_cache.is_empty(): return _affixes_cache
	_affixes_cache = {
		"damage":{"name":"伤害","stat":"damage_mult","min":0.12,"max":0.30},
		"fire_rate":{"name":"攻击间隔","stat":"cooldown_mult","min":0.06,"max":0.16,"negative":true},
		"crit_chance":{"name":"暴击率","stat":"crit_chance_add","min":0.05,"max":0.12},
		"crit_damage":{"name":"暴击伤害","stat":"crit_damage_add","min":0.30,"max":0.75},
		"penetration":{"name":"穿甲","stat":"penetration_add","min":0.06,"max":0.15},
		"reload":{"name":"装弹时间","stat":"reload_mult","min":0.08,"max":0.22,"negative":true},
		"magazine":{"name":"弹匣容量","stat":"magazine_mult","min":0.12,"max":0.32},
		"range":{"name":"射程","stat":"range_mult","min":0.10,"max":0.30},
		"vision":{"name":"视野范围","stat":"view_range_mult","min":0.08,"max":0.20},
		"precision":{"name":"精度","stat":"accuracy_mult","min":0.10,"max":0.30},
		"pellet_spread":{"name":"弹丸散布","stat":"pellet_spread_degrees","min":0.025,"max":0.08,"negative":true},
		"suppression":{"name":"开火声音半径","stat":"noise_mult","min":0.12,"max":0.35,"negative":true},
		"melee_impact":{"name":"近战伤害","label":"近战伤害","stat":"damage_mult","min":0.12,"max":0.30},
		"melee_tempo":{"name":"挥击间隔","label":"挥击间隔","stat":"cooldown_mult","min":0.06,"max":0.16,"negative":true},
		"melee_reach":{"name":"近战距离","label":"触及距离","stat":"range_mult","min":0.10,"max":0.30},
		"melee_coverage":{"name":"横扫角度／突刺宽度","label":"横扫角度／突刺宽度","stat":"melee_coverage_mult","min":0.10,"max":0.25},
		"melee_efficiency":{"name":"攻击体力消耗","label":"单次体力消耗","stat":"melee_stamina_mult","min":0.10,"max":0.24,"negative":true},
		"melee_quiet":{"name":"挥击声音半径","label":"挥击声音半径","stat":"noise_mult","min":0.12,"max":0.35,"negative":true},
		"melee_vision":{"name":"视野范围","label":"视野范围","stat":"view_range_mult","min":0.08,"max":0.20},
		"storage_rows":{"name":"额外行数","stat":"grid_rows_add","min":1.0,"max":2.0},
		"storage_columns":{"name":"额外列数","stat":"grid_columns_add","min":1.0,"max":1.0},
		"health_cap":{"name":"生命上限","stat":"health_cap_add","min":46.0,"max":66.0},
		"control_resistance":{"name":"异常抗性","stat":"control_resist_add","min":0.045,"max":0.085},
		"damage_reduction":{"name":"伤害减免","stat":"damage_reduction_add","min":0.015,"max":0.06},
		"armor":{"name":"护甲","stat":"armor_add","min":0.025,"max":0.07},
		"shield":{"name":"护盾上限","stat":"shield_add","min":25.0,"max":80.0},
		"shield_regen":{"name":"护盾恢复","stat":"shield_regen_add","min":2.0,"max":7.0},
		"resistance":{"name":"护甲","stat":"armor_add","min":0.02,"max":0.06},
		"resurgence":{"name":"护盾恢复","stat":"shield_regen_add","min":1.0,"max":4.0},
		# Legacy IDs remain active and retain their prior values after migration.
		"power":{"name":"伤害","stat":"damage_mult","min":0.08,"max":0.16},
		"tempo":{"name":"攻击间隔","stat":"cooldown_mult","min":0.04,"max":0.10,"negative":true},
		"reach":{"name":"射程","stat":"range_mult","min":0.08,"max":0.20},
		"loader":{"name":"装弹时间","stat":"reload_mult","min":0.06,"max":0.16,"negative":true},
		"silent":{"name":"开火声音半径","stat":"noise_mult","min":0.10,"max":0.25,"negative":true},
		"guardian":{"name":"护甲","stat":"armor_add","min":0.02,"max":0.05},
		"mobility":{"name":"移动速度","stat":"speed_add","min":0.02,"max":0.06},
		"recovery":{"name":"体力恢复","stat":"recovery_add","min":0.05,"max":0.15},
		"hauler":{"name":"负重上限","stat":"capacity_add","min":1.0,"max":3.0},
		"compression":{"name":"物品减重","stat":"reduction_add","min":0.02,"max":0.06}
	}
	for id: String in Elemental.RESONANCE_AFFIXES:
		var element: String = Elemental.RESONANCE_AFFIXES[id]
		_affixes_cache[id]={"name":str(Elemental.ELEMENTS[element].name)+"共鸣","stat":id,"min":1.0,"max":1.0}
	for id: String in _affixes_cache:
		var definition: Dictionary = _affixes_cache[id]
		definition.unit=affix_unit(id)
		if definition.unit in ["行","列","层"]:continue
		var center := (float(definition.min)+float(definition.max))*.5
		definition.min=center*.90
		definition.max=center*1.10
	_freeze(_affixes_cache)
	return _affixes_cache

static func affix_pool(entry: Dictionary) -> Array:
	var data: Dictionary = items().get(str(entry.get("id","")),{})
	match str(data.get("kind","")):
		"gun":
			var pool := ["damage","fire_rate","crit_chance","crit_damage","penetration","reload","magazine","range","vision","precision","suppression"]
			if data.get("gun_class","")=="shotgun":pool.append("pellet_spread")
			return pool + Elemental.RESONANCE_AFFIXES.keys()
		"melee": return MELEE_AFFIX_POOL + Elemental.RESONANCE_AFFIXES.keys()
	if data.get("slot","") in ["backpack","rig"]: return ["hauler","compression","storage_rows","storage_columns","shield","shield_regen","damage_reduction","control_resistance","recovery","mobility","armor"] + Elemental.RESONANCE_AFFIXES.keys()
	return ["armor","shield","shield_regen","damage_reduction","health_cap","control_resistance","recovery"] + Elemental.RESONANCE_AFFIXES.keys()

static func affix_effect_scale(entry: Dictionary) -> float:
	var kind: String = str(items().get(str(entry.get("id", "")), {}).get("kind", ""))
	if kind in ["gun", "melee", "plugin"]:
		return AFFIX_REBALANCE_SCALE
	return 1.0

static func canonical_affix_id(id: String) -> String:
	return FixedAffixes.canonical(id)

static func affix_display_scale(id: String, base_scale: float) -> float:
	return float(FixedAffixes.effect(id)[1])*base_scale

static func affix_effect_key(id: String) -> String:
	return str(FixedAffixes.effect(id)[0])

static func affix_unit(id: String) -> String:
	return str(FixedAffixes.effect(id)[2])

static func affix_label(affix: Dictionary, effect_scale: float = 1.0) -> String:
	var id := str(affix.get("id",""))
	var definition: Dictionary = affixes().get(id,{})
	if definition.is_empty():return "未知词条（未生效）"
	var prefix := affix_quality_name(affix)+" · "
	if definition.unit=="层":return prefix+str(definition.name)+" +1 层"
	var value := FixedAffixes.value(id,float(affix.get("value",0)),effect_scale)
	return prefix+"%s %s%s %s" % [definition.name,"−" if definition.get("negative",false) else "+",String.num(value,2),affix_unit(id)]

static func enhancement_stats(entry: Dictionary,item_data: Dictionary = {}) -> Dictionary:
	var data: Dictionary = item_data if not item_data.is_empty() else items().get(str(entry.get("id","")),{})
	if not derived_cache_enabled:return _calculate_enhancement_stats(entry,data)
	var signature: Array=_enhancement_signature(entry,data)
	var cached: Dictionary=_derived_stats_read("enhancement",signature)
	if not cached.is_empty():return cached
	return _derived_stats_store("enhancement",signature,_calculate_enhancement_stats(entry,data))

static func _calculate_enhancement_stats(entry: Dictionary,data: Dictionary) -> Dictionary:
	var level: int = progression_level(entry)
	var late: float = maxf(0,level-25)
	var weapon: bool = data.get("kind", "") in ["gun", "melee"]
	var affix_scale := AFFIX_REBALANCE_SCALE if weapon else 1.0
	var stats: Dictionary = {
		"armor_add":0.0,"capacity_add":0.0,"reduction_add":0.0,
		"shield_add":0.0,"shield_regen_add":0.0,"shield_recharge_reduction_add":0.0,
		"health_cap_add":0.0,"grid_rows_add":0.0,"grid_columns_add":0.0,
	}
	if weapon:
		stats.damage_flat=float(data.damage)*(level*0.045+late*0.025)*WEAPON_LEVEL_BONUS_SCALE
		stats.cooldown_flat=-float(data.cooldown)*level*0.006*WEAPON_LEVEL_BONUS_SCALE
		if data.kind=="gun":stats.reload_flat=-float(data.reload)*level*0.006*WEAPON_LEVEL_BONUS_SCALE
		stats.crit_chance_flat=level*0.15*WEAPON_LEVEL_BONUS_SCALE
		stats.crit_damage_flat=level*0.8*WEAPON_LEVEL_BONUS_SCALE
	elif data.get("slot","") in ["helmet","vest","legs"]:
		stats.armor_add += minf(level,25)*0.016
		stats.shield_add += level*2.0+late*2.0
		stats.shield_regen_add += minf(level,25)*0.06+late*0.84
	elif data.get("slot","") in ["backpack","rig"]:
		stats.capacity_add += level*0.3
		stats.shield_add += late*0.8
	var definitions: Dictionary = affixes()
	for affix in entry.get("affixes",[]):
		if not affix is Dictionary: continue
		var id := str(affix.get("id",""))
		var definition: Dictionary = definitions.get(id,{})
		if definition.is_empty(): continue
		var effect_id := str(MELEE_LEGACY_AFFIXES.get(id,id)) if data.get("kind","")=="melee" else id
		if effect_id=="pellet_spread" and data.get("gun_class","")!="shotgun":continue
		var key := str(FixedAffixes.effect(effect_id)[0])
		var value := FixedAffixes.value(effect_id,float(affix.get("value",0)),affix_scale)
		stats[key]=float(stats.get(key,0.0))+(-value if definition.get("negative",false) else value)
	if data.get("kind","")=="equipment":
		for instance in installed_plugins(entry):
			if plugin_group(instance) not in ["armor","storage"]: continue
			var mods: Dictionary=plugin_stats(instance)
			for key in mods:
				if stats.has(key) or key in FixedAffixes.FLAT_DEFENSE_STATS:stats[key]=float(stats.get(key,0.0))+float(mods[key])
	return stats

static func affix_limit(entry: Dictionary) -> int:
	return mini(5,maxi(int(progression_level(entry)/10),int(entry.get("legacy_affix_slots",0))))

static func normalize_enhancement(entry: Dictionary, roll_rng: RandomNumberGenerator = null, rainbow_bonus: float = 0.0) -> void:
	migrate_retired_entry(entry)
	if entry.has("saber_mode"):
		if entry.get("id","")==LightsaberModes.WEAPON_ID:
			entry.saber_mode=LightsaberModes.mode(entry)
		else:entry.erase("saber_mode")
	var valid_stage := Elemental.stage(entry)
	if valid_stage>0 and items().get(str(entry.get("id","")),{}).get("kind","") in ["gun","melee"]:
		entry.element_stage=valid_stage
	else:
		entry.erase("element")
		entry.erase("element_stage")
	normalize_plugin(entry,roll_rng,rainbow_bonus)
	if entry.get("plugins",[]) is Array and not entry.get("plugins",[]).is_empty():entry.plugin_instances=installed_plugins(entry,roll_rng,rainbow_bonus)
	var eligible: bool = enhancement_eligible(entry)
	var legacy: bool = int(entry.get("progression_version",0))<1 or not entry.has("upgrade")
	entry.upgrade = progression_level(entry) if eligible else 0
	if eligible: entry.rarity = quality_for_level(int(entry.upgrade))
	entry.progression_version = 1
	entry.bag_expansions = clampi(int(entry.get("bag_expansions",0)),0,2)
	var cleaned: Array = []
	var definitions: Dictionary = affixes()
	var source = entry.get("affixes",[])
	var melee := equipment_group(entry)=="melee"
	var shotgun: bool = items().get(entry.get("id",""),{}).get("gun_class","")=="shotgun"
	var preserved_locks: Array = []
	if eligible and source is Array:
		var source_locks := valid_lock_indices(entry.get("affix_locks",[]),source.size())
		for index in source.size():
			var affix = source[index]
			if not affix is Dictionary: continue
			var id: String = str(affix.get("id",""))
			if not definitions.has(id) or cleaned.size()>=5: continue
			if id=="pellet_spread" and not shotgun:continue
			var preserved: Dictionary=affix.duplicate(true)
			normalize_affix(preserved)
			if melee:_migrate_melee_affix(preserved)
			if index in source_locks:preserved_locks.append(cleaned.size())
			cleaned.append(preserved)
	entry.legacy_affix_slots = clampi(maxi(int(entry.get("legacy_affix_slots",0)),cleaned.size() if legacy else 0),0,5)
	if not legacy and cleaned.size()>affix_limit(entry): cleaned.resize(affix_limit(entry))
	entry.affixes = cleaned
	entry.affix_locks=valid_lock_indices(preserved_locks,cleaned.size())
	if not eligible: return
	if entry.affixes.size()>=affix_limit(entry):return
	# Callers with a physical loot source provide its own stream; previews stay deterministic.
	var pool: Array = affix_pool(entry)
	var rng := roll_rng
	if rng==null:
		rng=RandomNumberGenerator.new()
		rng.seed=absi((str(entry.get("uid",entry.get("id","")))+":"+str(entry.upgrade)).hash())+6149
	while entry.affixes.size()<affix_limit(entry) and not pool.is_empty():
		var index: int = rng.randi_range(0,pool.size()-1)
		var id: String = str(pool[index])
		entry.affixes.append(roll_affix_value(id,roll_affix_quality(rng,rainbow_bonus),rng))

static func equipment_group(entry: Dictionary) -> String:
	var data: Dictionary=items().get(str(entry.get("id","")),{})
	if data.get("kind","")=="gun":return "ranged"
	if data.get("kind","")=="melee":return "melee"
	if data.get("slot","") in ["backpack","rig"]:return "storage"
	if data.get("slot","") in ["helmet","vest","legs"]:return "armor"
	return ""

static func plugin_group(instance: Dictionary) -> String:
	var group: String=str(instance.get("chip_group",items().get(str(instance.get("id","")),{}).get("plugin_group","ranged")))
	if group=="attack":return "ranged"
	if group=="defense":return "armor"
	return group if group in ["armor","storage","melee","ranged"] else "ranged"

static func plugin_compatible(entry: Dictionary,plugin_id: String,instance: Dictionary = {}) -> bool:
	if items().get(plugin_id,{}).get("kind","")!="plugin":return false
	var chip: Dictionary=instance.duplicate(true)
	chip.id=plugin_id
	return equipment_group(entry)==plugin_group(chip)

static func weapon_stats(entry: Dictionary) -> Dictionary:
	if not derived_cache_enabled:return _calculate_weapon_stats(entry)
	var data: Dictionary=items().get(str(entry.get("id","")),{})
	var signature: Array=_enhancement_signature(entry,data)
	signature.append(entry.get("attachments",{}));signature.append(entry.get("ammo_rarity",0))
	signature.append(weapon_skin_damage_bonus(entry))
	signature.append(entry.get("workshop_mod",""))
	if ForgeGear.uses_internal_magazine(data):signature.append(forge_uses_internal_ammo(entry))
	if entry.get("id","")==LightsaberModes.WEAPON_ID:signature.append(LightsaberModes.mode(entry))
	var cached: Dictionary=_derived_stats_read("weapon",signature)
	if not cached.is_empty():return cached
	return _derived_stats_store("weapon",signature,_calculate_weapon_stats(entry))

static func _calculate_weapon_stats(entry: Dictionary) -> Dictionary:
	var data: Dictionary = items().get(str(entry.get("id","")),{})
	if data.get("kind","") not in ["gun","melee"]:
		return {"name":"徒手","kind":"melee","damage":10.0,"range":48.0,"melee_reach_limit":48.0*MELEE_REACH_BONUS_LIMIT,"cooldown":0.45,"noise":45.0,"view_range":1.0,"accuracy":1.0,"magazine":0,"reload":0.0,"ammo_type":"","ammo_rarity":0,"penetration":0.0,"ammo_damage_mult":1.0,"penetration_bonus":0.0,"crit_chance":0.05,"crit_damage":1.5}
	var result: Dictionary = {"name":data.name,"kind":data.kind,"damage":float(data.get("damage",10)),"range":float(data.get("range",55)),"cooldown":float(data.get("cooldown",0.5)),"noise":float(data.get("noise",50)),"view_range":float(data.get("view_range",1.0)),"accuracy":float(data.get("accuracy",1.0)),"magazine":float(data.get("magazine",0)),"reload":float(data.get("reload",0)),"ammo_type":str(data.get("ammo_type","")),"crit_chance":0.05,"crit_damage":1.5,"penetration":float(data.get("penetration",0.0))}
	var saber := str(entry.get("id",""))==LightsaberModes.WEAPON_ID
	var saber_profile := LightsaberModes.profile(entry) if saber else {}
	if saber:result.damage*=float(saber_profile.damage)
	result.gun_class=str(data.get("gun_class","melee"));result.fire_mode=str(data.get("fire_mode","semi"))
	result.armor_bypass=0.0
	var chassis_penetration := float(result.penetration)
	if data.kind=="melee":
		result.armor_bypass=MELEE_ARMOR_BYPASS
		result.melee_style="thrust" if data.has("melee_thrust_width") else "slash"
		result.melee_special=str(data.get("melee_special",""))
		result.melee_signature=str(data.get("melee_signature",""))
		result.melee_tint=data.get("melee_tint",Color("eee0bb"))
		result.melee_targets=int(data.get("melee_targets",3))
		result.melee_stamina=8.0
	result.noise_base=float(result.noise)
	result.pellets=int(data.get("pellets",1));result.spread=float(data.get("spread",0))
	var enhancement := enhancement_stats(entry,data)
	var flat: Dictionary = {}
	for key in FixedAffixes.FLAT_WEAPON_STATS:
		flat[key]=float(enhancement.get(key,0.0))
	for instance in installed_plugins(entry):
		if not plugin_compatible(entry,str(instance.id),instance):continue
		var mods := plugin_stats(instance)
		for key in FixedAffixes.FLAT_WEAPON_STATS:
			flat[key]+=float(mods.get(key,0.0))
	for id in entry.get("attachments",{}).values():
		var mods: Dictionary = items().get(str(id),{}).get("mods",{})
		for key in mods:
			if flat.has(key):
				flat[key]+=float(mods[key])
				continue
			var target: String=str(key).trim_suffix("_add")
			if result.has(target):result[target]=float(result[target])+float(mods[key]) if str(key).ends_with("_add") else float(result[target])*float(mods[key])
	if result.gun_class!="sniper":result.range*=NON_SNIPER_RANGE_SCALE
	if data.kind=="gun":
		result.skin_damage_bonus=weapon_skin_damage_bonus(entry)
		result.damage=float(result.damage)*(1.0+float(result.skin_damage_bonus))
	result.damage=maxf(1.0,float(result.damage)+float(flat.damage_flat))
	var interval_floor := MACHINEGUN_MIN_INTERVAL if result.gun_class=="machinegun" else 0.035
	result.cooldown=maxf(maxf(interval_floor,float(data.cooldown)*0.24),float(result.cooldown)+float(flat.cooldown_flat))/float(data.get("melee_tempo",1.0))
	result.range=maxf(10.0,float(result.range)+float(flat.range_flat))
	result.noise=maxf(1.0,float(result.noise)+float(flat.noise_flat))
	result.view_range=float(result.view_range)+float(flat.view_flat)*0.01
	result.accuracy=float(result.accuracy)+float(flat.accuracy_flat)*0.01
	if data.kind=="gun":
		result.reload=maxf(maxf(0.20,float(data.reload)*0.24),float(result.reload)+float(flat.reload_flat))
		result.magazine=maxf(1.0,float(result.magazine)+float(flat.magazine_flat))
	if data.kind=="melee":
		var base_reach := float(data.range)*NON_SNIPER_RANGE_SCALE
		var extended_reach: bool = data.get("challenge_exclusive",false) or data.get("race_reward_only",false)
		result.melee_reach_limit=RELIC_MELEE_REACH_LIMIT if extended_reach else minf(MELEE_REACH_LIMIT,base_reach*MELEE_REACH_BONUS_LIMIT)
		if saber:result.melee_reach_limit=LIGHTSABER_REACH_LIMIT
		result.range=minf(float(result.range),float(result.melee_reach_limit))
		if saber:
			result.melee_tint=saber_profile.color
			result.cooldown/=float(saber_profile.tempo)
			result.range*=float(saber_profile.reach)
			result.melee_reach_limit*=float(saber_profile.reach)
		var base_arc: float = rad_to_deg(acos(clampf(float(data.get("melee_arc_cos",0.3)),-1.0,1.0)))*2.0
		result.melee_arc_degrees=clampf(base_arc+float(flat.coverage_flat),0.0,270.0)
		result.melee_arc_cos=cos(deg_to_rad(float(result.melee_arc_degrees)*0.5))
		result.melee_thrust_width=clampf(float(data.get("melee_thrust_width",0.0))+float(flat.coverage_flat)*0.4,0.0,56.0) if result.melee_style=="thrust" else 0.0
		result.melee_stamina=clampf(float(result.melee_stamina)+float(flat.stamina_cost_flat),2.5,8.0)
	result.crit_chance=clampf(float(result.crit_chance)+float(flat.crit_chance_flat)*0.01,0,0.85)
	result.crit_damage=maxf(1.0,float(result.crit_damage)+float(flat.crit_damage_flat)*0.01)
	result.ammo_rarity=clampi(int(entry.get("ammo_rarity",0)),0,RAINBOW_AMMO_TIER)
	result.forge_internal_ammo=ForgeGear.uses_internal_magazine(data) and forge_uses_internal_ammo(entry)
	if result.forge_internal_ammo:result.ammo_rarity=RAINBOW_AMMO_TIER
	result.ammo_damage_mult=float(weapon_ammo_stats(result,result.ammo_rarity).damage_mult) if data.kind=="gun" else 1.0
	var mod_penetration := float(result.penetration)-chassis_penetration
	var fitted: String = str(entry.get("workshop_mod",""))
	var sniper_bonus := SNIPER_PENETRATION_POINTS if result.gun_class=="sniper" else 0.0
	if result.gun_class=="sniper" and fitted=="survey_scope":sniper_bonus+=250.0
	result.penetration_bonus=maxf(0.0,chassis_penetration*WEAPON_PENETRATION_POINTS+mod_penetration*MOD_PENETRATION_POINTS+sniper_bonus+float(flat.penetration_flat)) if data.kind=="gun" else 0.0
	result.penetration=armor_penetration_points(result.ammo_rarity,result.penetration_bonus) if data.kind=="gun" else 0.0
	result.view_range=clampf(float(result.view_range),0.7,2.0)
	result.accuracy=clampf(float(result.accuracy),0.25,4.0)
	if result.gun_class=="shotgun":
		result.pellet_spread_degrees=float(flat.pellet_spread_degrees)-(3.0 if fitted=="furnace_choke" else 0.0)
	if result.gun_class=="machinegun" and fitted=="winch_feed":result.magazine+=30
	if result.gun_class=="ar" and fitted=="phase_grip":result.accuracy=clampf(float(result.accuracy)+.45,.25,4.0)
	result.noise=maxf(1.0,float(result.noise))
	result.noise_reduction=maxf(0.0,1.0-float(result.noise)/maxf(1.0,float(result.noise_base)))
	result.magazine=int(round(float(result.magazine)))
	return result

static func shot_spread(stats: Dictionary,aiming: bool = false) -> float:
	var base := float(stats.get("spread",0.0))
	if base<=0.0:base=0.055 if stats.get("gun_class","")=="sniper" else 0.09
	var spread := base/maxf(0.35,float(stats.get("accuracy",1.0)))
	if stats.get("gun_class","")=="shotgun":
		var change := deg_to_rad(float(stats.get("pellet_spread_degrees",0.0)))*0.5
		spread=maxf(spread*SHOTGUN_SPREAD_RETAINED,spread+change)
	return spread*(0.75 if int(stats.get("pellets",1))>1 else 0.30) if aiming else spread

static func collectible_defs() -> Dictionary:
	if not _collectibles_cache.is_empty(): return _collectibles_cache
	var result: Dictionary = {
		"dam_badge":{"name":"旧坝区工牌","rarity":0,"zone":"dam","value":45,"desc":"蓝漆剥落的工牌，背面写着夜班交接时间。","hint":"潮汐水坝的宿舍、工具架与办公容器。","icon":"badge"},
		"dam_silver_coin":{"name":"开闸纪念银币","rarity":1,"zone":"dam","value":130,"desc":"为了第一次成功开闸而铸造，波纹仍然清晰。","hint":"潮汐水坝的办公容器与高价值保险箱。","icon":"coin"},
		"dam_bronze_bell":{"name":"沉船铜铃","rarity":2,"zone":"dam","value":420,"desc":"水库旧渡轮的铜铃，轻晃便传来低沉的回声。","hint":"潮汐水坝的珍品容器与高价值保险箱。","icon":"bell"},
		"dam_tide_atlas":{"name":"鎏金潮汐图","rarity":3,"zone":"dam","value":1400,"desc":"金线描出的水道与现实地图并不完全一致。","hint":"潮汐水坝的珍品容器与高价值保险箱。","icon":"book"},
		"dam_tidal_seal":{"name":"潮汐金印","rarity":4,"zone":"dam","value":6500,"desc":"首任坝务长的金印，印面是一轮被海潮托起的月亮。","hint":"仅潮汐水坝高价值保险箱；地图红藏独立概率随档位提升。","icon":"seal"},
		"dam_deep_compass":{"name":"深水罗盘","rarity":4,"zone":"dam","value":8500,"desc":"密封玻璃下的指针总指向水库最深的地方。","hint":"仅潮汐水坝高价值保险箱。","icon":"compass"},
		"dam_abyss_crown":{"name":"海渊王冠","rarity":4,"zone":"dam","value":12000,"desc":"出土于旧河床的冠饰，暗蓝宝石仿佛藏着深海。","hint":"仅潮汐水坝高价值保险箱。","icon":"crown"},
		"lab_glass_slide":{"name":"签名载玻片","rarity":0,"zone":"lab","value":55,"desc":"玻璃边缘刻着研究员缩写，样本早已风干。","hint":"灰塔研究所的样本柜、办公及医疗容器。","icon":"vial"},
		"lab_memory_chip":{"name":"旧式存储芯片","rarity":1,"zone":"lab","value":160,"desc":"写保护开关被胶封住，里面可能是一份未寄出的报告。","hint":"灰塔研究所的电子与办公容器。","icon":"chip"},
		"lab_crystal_vial":{"name":"紫晶标本瓶","rarity":2,"zone":"lab","value":480,"desc":"瓶中晶体在黑暗里仍保留微弱的颜色。","hint":"灰塔研究所珍品容器与高价值保险箱。","icon":"vial"},
		"lab_golden_archive":{"name":"金箔实验手稿","rarity":3,"zone":"lab","value":1650,"desc":"金箔隔页保护着最后一组实验记录。","hint":"灰塔研究所珍品容器与高价值保险箱。","icon":"book"},
		"lab_zero_dish":{"name":"零号培养皿","rarity":4,"zone":"lab","value":7000,"desc":"编号零的培养皿被单独封存，没有任何销毁记录。","hint":"仅灰塔研究所高价值保险箱。","icon":"vial"},
		"lab_eternal_sprout":{"name":"永生胚芽","rarity":4,"zone":"lab","value":9500,"desc":"隔离玻璃内，一株微小胚芽一直保持着新绿。","hint":"仅灰塔研究所高价值保险箱。","icon":"sprout"},
		"lab_meteor_prism":{"name":"陨星棱镜","rarity":4,"zone":"lab","value":13500,"desc":"陨石切成的棱镜把灯光分成陌生的颜色。","hint":"仅灰塔研究所高价值保险箱。","icon":"prism"},
		"harbor_token":{"name":"旧货运铜章","rarity":0,"zone":"harbor","value":65,"desc":"每天交班都要传递的铜章，已被无数双手磨平。","hint":"赤港货运区的宿舍、仓库与办公容器。","icon":"badge"},
		"harbor_signal_clock":{"name":"船用信号表","rarity":1,"zone":"harbor","value":180,"desc":"秒针停在最后一次靠港广播结束的时刻。","hint":"赤港货运区办公容器与高价值保险箱。","icon":"clock"},
		"harbor_pearl_seal":{"name":"珍珠船主印","rarity":2,"zone":"harbor","value":550,"desc":"温润的珍珠被镶在一枚私人货单印章上。","hint":"赤港货运区珍品容器与高价值保险箱。","icon":"seal"},
		"harbor_gilded_compass":{"name":"鎏金领航仪","rarity":3,"zone":"harbor","value":1900,"desc":"来自远洋货轮的领航仪，刻度细得像发丝。","hint":"赤港货运区珍品容器与高价值保险箱。","icon":"compass"},
		"harbor_gold_seal":{"name":"赤港金玺","rarity":4,"zone":"harbor","value":8000,"desc":"据说持有它的人，曾能让整座港口为一艘船让路。","hint":"仅赤港货运区高价值保险箱。","icon":"seal"},
		"harbor_lost_clock":{"name":"失落航海钟","rarity":4,"zone":"harbor","value":11000,"desc":"没有船名的航海钟，在港口沉默后仍然走时。","hint":"仅赤港货运区高价值保险箱。","icon":"clock"},
		"harbor_crimson_heart":{"name":"赤海之心","rarity":4,"zone":"harbor","value":16000,"desc":"货运清单里唯一没有目的地的红色宝石。","hint":"仅赤港货运区高价值保险箱，赤港标志藏品。","icon":"heart"},
		"stellar_heart":{"name":"星海之心","rarity":4,"zone":"all","value":60000,"desc":"宝石深处仿佛有一片缓慢旋转的星海，没有人知道它从哪里来。","hint":"所有行动地图的高价值保险箱独立抽取；不同地图与难度具有不同出现概率。","icon":"gem"}
	}

	# Keep legacy IDs stable while giving every quality all eight physical footprints.
	var original_sizes: Array = [[1,1],[2,1],[2,2],[3,2],[1,1],[2,2],[3,3]]
	var index: int = 0
	for id in result:
		var item: Dictionary = result[id]
		item.rarity = [0,2,3,4,5][int(item.rarity)]
		item.size = original_sizes[index%7].duplicate()
		index += 1
		item.value = int([500,1500,5000,15000,50000,200000][item.rarity])*int(item.size[0])*int(item.size[1])
	result.stellar_heart.size = [2,2]
	result.stellar_heart.value_multiplier = 25.0
	result.stellar_heart.value = 20000000
	var shapes: Array = [[1,1],[2,1],[3,1],[2,2],[3,2],[4,2],[3,3],[4,3]]
	var zones: Array = ["dam","lab","harbor"]
	var names: Dictionary = {
		"dam":["水位传感芯片","手持测距仪","铜制压力计","巡坝相机","坝务档案匣","水轮调速器","纪念铜雕","水文控制服务器"],
		"lab":["光谱芯片","医用成像镜","激光校准棒","研究相机","恒温样本箱","实验分析仪","结晶展示柜","阵列计算服务器"],
		"harbor":["导航芯片","航海望远镜","古董海图卷","港务胶片机","船主藏品匣","真空管航海电台","珊瑚艺术雕像","船载导航服务器"]}
	var icons: Array = ["chip","camera","instrument","camera","case","radio","statue","server"]
	var labels: Array = ["旧式","修复型","精密","典藏","鎏金","孤品"]
	for rarity in range(6):
		for shape_index in range(shapes.size()):
			var zone: String = zones[(rarity+shape_index)%3]
			var size: Array = shapes[shape_index].duplicate()
			var id: String = "%s_valuable_%d_%d" % [zone,rarity,shape_index]
			var name: String = str(labels[rarity])+str(names[zone][shape_index])
			result[id] = {"name":name,"kind":"collectible","rarity":rarity,"zone":zone,"size":size,"value":int([500,1500,5000,15000,50000,200000,600000][rarity])*int(size[0])*int(size[1]),"desc":"封存在旧时代设施中的%s，完整铭牌与保存状态决定它的收藏价值。"%name,"hint":"对应行动地图的贵重物资容器；高档行动提高高品质出现概率。","icon":icons[shape_index]}
	result.stellar_tear={"name":"星海之泪","kind":"collectible","rarity":5,"zone":"all","size":[2,2],"value":20000000,"value_multiplier":25.0,"desc":"水滴形晶体封存着一线蓝色星光，与星海之心一样罕见。","hint":"高价值保险箱独立抽取；不同地图与难度具有不同出现概率。","icon":"tear"}
	for id in ["stellar_heart","stellar_tear"]:
		result[id].hint="五张战区的高价值保险箱、地标珍藏箱和战区首领。与该地图的其他限定红藏共用掉落池，单件等概率。"
	var district_rows: Array=[
		["hell_rustplate","熔炉锈蚀铭板",0,"hell",[2,1],"badge"],["hell_guardtag","禁区守卫识别牌",1,"hell",[1,1],"badge"],["hell_moltenlens","熔光监测镜片",2,"hell",[2,2],"prism"],["hell_ashledger","灰烬生产账簿",3,"hell",[3,2],"book"],["hell_thermalcore","恒温聚变核心",4,"hell",[3,3],"core"],["hell_emberseal","余烬典狱金印",5,"hell",[2,2],"seal"],["hell_blackheart","黑曜熔心",5,"hell",[3,3],"heart"],
		["heaven_featherfoil","羽纹云箔",0,"heaven",[2,1],"feather"],["heaven_accessseal","圣域通行印",1,"heaven",[1,1],"seal"],["heaven_crystalvial","净空水晶试管",2,"heaven",[2,2],"vial"],["heaven_cloudatlas","云海观测图册",3,"heaven",[3,2],"book"],["heaven_celestialchart","天穹星象仪",4,"heaven",[3,3],"compass"],["heaven_sunshard","破晓日轮碎片",5,"heaven",[2,2],"prism"],["heaven_angelring","天使之环",5,"heaven",[3,3],"crown"]]
	for row in district_rows:
		result[str(row[0])]={"name":row[1],"kind":"collectible","rarity":row[2],"zone":row[3],"size":row[4],"value":int([500,1500,5000,15000,50000,200000][int(row[2])])*int(row[4][0])*int(row[4][1]),"desc":"封存在%s深处的%s，仍留着灾变之前的刻痕。"%["炼狱禁区" if row[3]=="hell" else "天穹圣域",row[1]],"hint":"所属高危地区的贵重物资与保险箱；红色藏品仅本地图特殊保险箱。","icon":row[5]}
	var rainbow_rows:Array=[
		["hell_cinder_sun","熄星炉芯","hell",[2,3],20.0,"cinder_core","黑色炉壳包裹着一枚熄灭的微型恒星。六道光芒停留在最后一次点火的瞬间。"],
		["hell_last_ember","终焉余烬","hell",[2,2],25.0,"ember_hourglass","断裂的黑曜石沙漏里，红金火焰反向流动，记录着禁区没有等到的黎明。"],
		["heaven_zero_halo","零点天环","heaven",[3,2],21.0,"zero_halo","两枚倾斜的空心环始终围绕同一个蓝点悬浮，支架上没有任何能源接口。"],
		["heaven_dawn_seed","初晓之种","heaven",[2,3],19.0,"dawn_seed","六边玻璃筒中舒展着白金色双叶。封签写着：待最后的云散去后播种。"]]
	for row in rainbow_rows:
		result[str(row[0])] = {"name":row[1],"kind":"collectible","rarity":6,"zone":row[2],"size":row[3],"value_multiplier":row[4],"value":roundi(600000*int(row[3][0])*int(row[3][1])*float(row[4])),"icon":row[5],"desc":row[6],"hint":"仅在%s的高价值保险箱、地标珍藏柜和首领身上获得。地标珍藏柜命中彩藏后，从两件地区彩藏中等概率抽取。"%("地狱" if row[2]=="hell" else "天堂")}
	var landmark_rainbows: Array=[
		["dam_tidal_prism","潮汐棱镜","dam","潮汐水坝",[2,3],20.0,"黄铜框架锁住一块会随水位折射光线的透明棱镜。"],
		["dam_abyss_rotor","渊流涡轮","dam","潮汐水坝",[2,2],22.0,"叶片在停机多年后仍缓慢转动，中央刻着第一次深水调度的日期。"],
		["lab_quantum_seed","量子胚种","lab","灰塔研究所",[2,3],21.0,"淡紫光在玻璃舱中沿着胚种的细小叶脉来回跃迁。"],
		["lab_phase_lattice","相位晶格","lab","灰塔研究所",[2,2],23.0,"相互嵌套的晶面短暂显影，封存架从未成功为它拍下一张静止照片。"],
		["harbor_signal_heart","赤港信标","harbor","赤港货运区",[2,3],22.0,"铜壳中的红宝石仍按港口最后一艘领航船的节拍闪动。"],
		["harbor_leviathan_chart","鲸落航图","harbor","赤港货运区",[2,2],24.0,"潮痕顺着蓝绿海图凝成一条航线，末端记着一座无人抵达的浮码头。"],
	]
	for row in landmark_rainbows:
		result[str(row[0])] = {"name":row[1],"kind":"collectible","rarity":6,"zone":row[2],"size":row[4],"value_multiplier":row[5],"value":roundi(600000*int(row[4][0])*int(row[4][1])*float(row[5])),"icon":row[0],"desc":row[6],"hint":"仅在%s的地标珍藏柜获得。命中彩藏时，两件地区彩藏等概率。"%row[3],"signature_only":true}
	var global_rainbow:Array=[
		["meme_nailong","奶龙",[2,3],48000000,"meme_nailong","一尊圆肚子的黄色幼龙摆件。底座上的小灯在废墟里仍会闪烁。"],
		["meme_dolphin_lulu","水豚噜噜",[2,2],32000000,"meme_lulu","头顶一颗小橘子的水豚收藏摆件。世界已经乱了，它还是一脸平静。"],
		["meme_kunkun","坤坤",[2,3],50000000,"meme_kunkun","银灰中分、背带装与篮球的舞台纪念摆件。一段旧时代的节奏被封存在底座里。"],
		["meme_blade_shield","我的刀盾",[2,2],40000000,"meme_blade_shield","圆滚滚的柴犬举着小刀和盾。它似乎在认真守护一件完全不重要的东西。"],
		["rainbow_riemann","黎曼猜想",[2,2],44000000,"riemann","临界线上的荧光圆点把书页分成两半。扉页留着研究者最后一个问号。"],
		["rainbow_tide_knot","折光潮汐结",[2,2],38000000,"tide_knot","三叶形玻璃沿边缘连续转色，转动底座时，仿佛三次潮汐同时经过。"],
		["rainbow_gpu10090","10090 显卡",[3,2],42000000,"rainbow_gpu10090","三组风扇围着钛色散热导轨排开，偏转背板时能看见镀层由青转紫。"]]
	for row in global_rainbow:
		result[str(row[0])]={"name":row[1],"kind":"collectible","rarity":6,"zone":"all","size":row[2],"value":row[3],"value_multiplier":float(row[3])/(600000.0*int(row[2][0])*int(row[2][1])),"icon":row[4],"desc":row[5],"hint":"全图彩色珍藏：五张搜打撤地图的高价值保险箱与首领有极小概率产出；普通箱与人类敌人不会掉落。"}
	for id: String in COMMON_RED_COLLECTIBLES:
		var treasure: Array = COMMON_RED_COLLECTIBLES[id]
		var size: Array = treasure[1].duplicate()
		var value_multiplier: float = treasure[2]
		var sources := "五张战区的高价值保险箱、地标珍藏箱和战区首领。"
		if id.begins_with("red_salvage_"):sources+="也可在普通主题容器中发现。"
		result[id]={"name":treasure[0],"kind":"collectible","rarity":5,"zone":"all","size":size,"value":roundi(200000*int(size[0])*int(size[1])*value_multiplier),"value_multiplier":value_multiplier,"icon":id,"desc":treasure[3],"hint":sources}
	# Retired event items and migration vouchers can never become codex entries.
	result.merge(preload("res://scripts/container_relics.gd").definitions(),false)
	result.merge(preload("res://scripts/depth_trophies.gd").definitions(),false)
	result.merge(preload("res://scripts/curio_relics.gd").definitions(),false)
	result.merge(preload("res://scripts/gold_collectibles41.gd").definitions(),false)
	result.merge(preload("res://scripts/car_collectibles.gd").definitions(),false)
	for retired_id in RETIRED_COLLECTIBLES + ["legacy_manifest"]:result.erase(retired_id)
	for entry: Dictionary in result.values():
		var value := int(entry.get("value",0))
		if int(entry.rarity)==4:value=roundi(value*GOLD_COLLECTIBLE_VALUE_MULTIPLIER)
		entry.value=Economy.amount(value)
	result.merge(preload("res://scripts/common_collectibles.gd").definitions().duplicate(true),false)
	result.merge(NightRaid.collectible_defs(),false)
	for id in result:
		result[id].value=apply_sale_ratio(int(result[id].value))*(10 if int(result[id].rarity)>=5 else 1)
	_freeze(result)
	_collectibles_cache=result
	return _collectibles_cache

static func ammo_stats(tier: int,ammo_id: String = "") -> Dictionary:
	var quality := clampi(tier,0,RAINBOW_AMMO_TIER)
	var damage_mult:float=[1.0,1.08,1.18,1.30,1.45,1.65,3.30][quality]
	if not ammo_id.is_empty():
		damage_mult=float(items().get(ammo_id,{}).get("ammo_damage_mult",damage_mult))
	return {"damage_mult":damage_mult,"penetration":[0.0,5.0,10.0,20.0,30.0,50.0,100.0][quality]}

static func forge_uses_internal_ammo(entry: Dictionary) -> bool:
	return bool(entry.get("forge_internal_ammo",false)) or int(entry.get("ammo",0))<=0

static func weapon_ammo_stats(stats: Dictionary,tier: int) -> Dictionary:
	if stats.get("forge_internal_ammo",false):return ammo_stats(RAINBOW_AMMO_TIER)
	return ammo_stats(tier,str(stats.get("ammo_type","")))

static func armor_rating(protection: float,base: float=ARMOR_RATING_BASE) -> float:
	var bounded := clampf(protection,0.0,0.995)
	return base*bounded/(1.0-bounded)

static func armor_reduction(rating: float,base: float=ARMOR_RATING_BASE) -> float:
	var points := maxf(0.0,rating)
	return points/(base+points)

static func armor_penetration_points(ammo_tier: int, weapon_points: float = 0.0) -> float:
	var ammo_points := float(ammo_stats(ammo_tier).penetration) if ammo_tier >= 0 else 0.0
	return ammo_points+maxf(0.0,weapon_points)

static func armor_points(entry: Dictionary) -> float:
	var data: Dictionary = items().get(str(entry.get("id","")),{})
	var slot := str(data.get("slot",""))
	if slot not in ["helmet","vest","legs","backpack","rig"]:return 0.0
	var level: int = progression_level(entry)
	var enhancements := enhancement_stats(entry,data)
	var flat := float(enhancements.get("armor_rating_flat",0.0))+float(data.get("forge_armor",0))
	if slot in ["backpack","rig"]:
		return armor_rating(float(enhancements.armor_add))+flat
	var defense: float = float(data.get("armor",0))+float(enhancements.armor_add)
	var basic := clampf(defense,0.0,0.90)
	var remaining_damage := (1.0-basic)*pow(LATE_ARMOR_DAMAGE_FACTOR,maxi(0,level-25))
	return armor_rating(clampf(1.0-remaining_damage,0.0,armor_protection_cap(entry)))+flat

static func armor_protection(entry: Dictionary,ammo_tier: int = -1,extra_penetration: float = 0.0) -> float:
	return armor_reduction(armor_points(entry)-armor_penetration_points(ammo_tier,extra_penetration))

static func storage_grid(entry:Dictionary)->Vector2i:
	var data:Dictionary=items().get(str(entry.get("id","")),{})
	var slot:String=str(data.get("slot",""))
	if slot not in ["backpack","rig"]:return Vector2i.ZERO
	var base:Array=data.get("grid",[0,0]);var stats:Dictionary=enhancement_stats(entry,data)
	return Vector2i(clampi(int(base[0])+roundi(float(stats.grid_columns_add)),0,16),clampi(int(base[1])+roundi(float(stats.grid_rows_add))+(clampi(int(entry.get("bag_expansions",0)),0,2) if slot=="backpack" else 0),0,20 if slot=="backpack" else 10))

static func storage_summary(entry:Dictionary)->Dictionary:
	var data:Dictionary=items().get(str(entry.get("id","")),{})
	var base:Array=data.get("grid",[0,0]);var actual:Vector2i=storage_grid(entry)
	var stats:Dictionary=enhancement_stats(entry,data)
	return {"base":Vector2i(int(base[0]),int(base[1])),"actual":actual,"added_rows":maxi(0,actual.y-int(base[1])),"added_columns":maxi(0,actual.x-int(base[0])),"cells":actual.x*actual.y,"max":Vector2i(16,20 if data.get("slot","")=="backpack" else 10),"capacity_kg":float(stats.capacity_add),"description":"实际 %d 列 × %d 行，共 %d 格；格子扩容只作用于安装芯片的背包或弹挂。"%[actual.x,actual.y,actual.x*actual.y]}

static func sale_value(entry: Dictionary) -> int:
	var data: Dictionary = items().get(str(entry.get("id","")),{})
	if bool(entry.get("bound",false)) or data.is_empty() or data.kind=="quest":return 0
	return item_value(entry)

static func item_value(entry: Dictionary) -> int:
	if not derived_cache_enabled:return _calculate_item_sale_value(entry)
	var signature:Array=[entry]
	var cached:Dictionary=_derived_stats_read("sale_value",signature)
	if not cached.is_empty():return int(cached.amount)
	var value:int=_calculate_item_sale_value(entry)
	_derived_stats_store("sale_value",signature,{"amount":value})
	return value

static func _calculate_item_sale_value(entry:Dictionary)->int:
	# Sum the complete item (body, installed components and loaded rounds) before
	# rounding its sale value once. Purchase and workshop formulas keep nominal prices.
	var amount:int=apply_sale_ratio(Economy.amount(nominal_item_value(entry)))
	# Apply after the existing whole-item rounding: old red/rainbow treasures are
	# worth exactly ten times their former sale price, without rewriting save data.
	var data:Dictionary=items().get(str(entry.get("id","")),{})
	return amount*10 if data.get("kind","")=="collectible" and quality_tier(entry)>=5 else amount

static func apply_sale_ratio(previous_value: int) -> int:
	return int(maxi(0,previous_value)/SALE_VALUE_DIVISOR)

static func nominal_item_value(entry: Dictionary) -> int:
	# Internal 3.1 denomination used only for one-time conversion of complete price formulas.
	return _item_value(entry,items())

const WORKSHOP_BODY_CAP_MAX: int=900000000000000

static func nominal_body_value(entry: Dictionary) -> int:
	return _item_value(entry,items(),false)

static func _gun_resale_base(data: Dictionary,rarity: int) -> float:
	return float(data.get("nominal_shop_price",12000))/1.5*float([1.0,2.0,4.375,10.0,25.0,62.5,250.0][rarity])

static func _body_progression_value(base_amount: float,entry: Dictionary,quantity: int) -> float:
	var amount := base_amount*quantity
	amount += maxf(0,float(entry.get("upgrade",0)))*amount*0.08
	amount += entry.get("affixes",[]).size()*amount*0.04
	return amount

static func _item_value(entry: Dictionary,catalogue: Dictionary,include_contents: bool=true) -> int:
	var data: Dictionary = catalogue.get(str(entry.get("id","")),{})
	if data.is_empty() or bool(entry.get("bound",false)) or data.kind=="quest": return 0
	if str(entry.get("id",""))=="legacy_manifest": return maxi(0,int(entry.get("legacy_value",0)))*maxi(0,int(entry.get("qty",1)))*Economy.DIVISOR
	var rarity: int = quality_tier({"id":entry.get("id",""),"rarity":entry.get("rarity",data.get("rarity",0))})
	var quantity: int = maxi(0,int(entry.get("qty",1)))
	if data.has("unit_sale_price"):
		return int(data.unit_sale_price)*quantity*Economy.DIVISOR*SALE_VALUE_DIVISOR
	var amount: float = 0.0
	var legacy_relic_base := 0.0
	var dimensions: Array = data.get("size",[1,1])
	match str(data.kind):
		"collectible", "valuable":
			amount=float([500,1500,5000,15000,50000,200000,600000][rarity])*int(dimensions[0])*int(dimensions[1])*float(data.get("value_multiplier",1.0))
			if data.kind=="collectible" and rarity==4:amount*=GOLD_COLLECTIBLE_VALUE_MULTIPLIER
		"gun":
			amount=_gun_resale_base(data,rarity)
		"ammo": amount=float([20,60,180,500,1400,4000,10000][rarity])*float(AMMO_CALIBER_VALUE.get(entry.id,1.0))
		"equipment":
			if data.has("armor_rank") or data.get("storage_model",false):
				amount=float(data.nominal_shop_price)*float(ARMOR_VALUE_QUALITY_MULTIPLIERS[rarity])
			else:amount=float([3000,7000,18000,45000,120000,320000,1200000][rarity])*(1.4 if data.get("slot","")=="backpack" else 1.0)
		"melee":
			var reference: Dictionary = catalogue.get(data.get("resale_gun",""),{})
			legacy_relic_base=float([1500,3500,8000,18000,45000,120000,450000][rarity])
			amount=legacy_relic_base if reference.is_empty() else _gun_resale_base(reference,rarity)*float(data.resale_multiplier)
		"attachment": amount=float([600,1500,4000,11000,30000,80000,240000][rarity])
		"plugin", "upgrade": amount=float([1500,4000,10000,25000,70000,180000,600000][rarity])
		"protection": amount=25000.0
		"medicine":
			amount=float([150,450,1400,4000,12000,35000,100000][rarity])
			if data.has("buff"):amount*=100.0 if int(data.get("rarity",0))==6 else 10.0
		_: amount=float([50,150,500,1500,5000,15000,45000][rarity])
	amount=_body_progression_value(amount,entry,quantity)
	if (data.kind in ["gun","melee"] or data.has("forge_region") and data.kind=="equipment") and entry.has("workshop_body_cap_nominal"):
		var cap=entry.workshop_body_cap_nominal
		# Invalid persisted provenance fails closed; natural unmarked loot is unchanged.
		var valid_cap: bool=(cap is int or cap is float) and is_finite(float(cap)) and float(cap)>=0.0 and float(cap)<=float(WORKSHOP_BODY_CAP_MAX) and float(cap)==floorf(float(cap))
		var limit := float(cap) if valid_cap else 0.0
		if valid_cap and data.get("challenge_exclusive",false) and entry.get("relic_resale_current",false)!=true:
			# Old relic entries have an upgrade cap in the former, much lower appraisal.
			# Preserve the original discount relative to the base when changing that appraisal.
			limit+=amount-_body_progression_value(legacy_relic_base,entry,quantity)
		amount=minf(amount,limit)
	if not include_contents:return maxi(0,roundi(amount))
	var mounts: Variant = entry.get("attachments", {})
	if mounts is Dictionary:
		for slot in mounts:
			if slot is String:
				amount += _item_value({"id":mounts[slot],"qty":1,"rarity":mounted_attachment_rarity(entry,slot)},catalogue)
	var plugin_tiers: Dictionary = entry.get("plugin_rarities",{})
	for instance in installed_plugins(entry): amount += _item_value(instance,catalogue)
	if data.kind=="gun" and not bool(entry.get("forge_internal_ammo",false)):
		amount += _item_value({"id":data.get("ammo_type",""),"qty":maxi(0,int(entry.get("ammo",0))),"rarity":entry.get("ammo_rarity",0)},catalogue)
	return maxi(0,roundi(amount))


static func installed_plugins(entry: Dictionary, roll_rng: RandomNumberGenerator = null, rainbow_bonus: float = 0.0) -> Array:
	var result: Array=[]
	var instances = entry.get("plugin_instances",[])
	for index in range(entry.get("plugins",[]).size()):
		var id: String=str(entry.plugins[index])
		var item: Dictionary={"id":id,"qty":1,"rarity":int(entry.get("plugin_rarities",{}).get(id,0)),"favorite":bool(entry.get("plugin_favorites",{}).get(id,false))}
		if instances is Array and index<instances.size() and instances[index] is Dictionary and str(instances[index].get("id",""))==id:item=instances[index].duplicate(true)
		if int(item.get("chip_group_version",0))<1 and equipment_group(entry)!="":
			item.chip_group=equipment_group(entry);item.chip_group_version=1;item.legacy_host_group=true
		normalize_plugin(item,roll_rng,rainbow_bonus)
		result.append(item)
	return result

static func plugin_affix_pool(instance: Dictionary) -> Array:
	match plugin_group(instance):
		"armor":return ["armor","shield","shield_regen","damage_reduction","health_cap","control_resistance","recovery"]
		"storage":return ["hauler","compression","storage_rows","storage_columns","shield","shield_regen","damage_reduction","control_resistance","recovery","mobility","armor"]
		"melee":return MELEE_AFFIX_POOL.duplicate()
	return ["damage","fire_rate","crit_chance","crit_damage","penetration","reload","magazine","range","vision","precision","suppression"]

const RAINBOW_CHIP_CORE_SCALE := 1.55
const STAT_CHANGE_FIELDS := {
	"damage_flat":["伤害","点"], "cooldown_flat":["攻击间隔","秒"],
	"reload_flat":["装填时间","秒"], "range_flat":["射程","点"],
	"noise_flat":["声音半径","点"], "magazine_flat":["弹匣容量","发"],
	"view_flat":["视野范围","点"], "accuracy_flat":["精度","点"],
	"pellet_spread_degrees":["弹丸散布","度"],
	"crit_chance_flat":["暴击率","点"], "crit_damage_flat":["暴击伤害","点"],
	"penetration_flat":["穿甲","点"], "armor_rating_flat":["护甲","点"],
	"shield_add":["护盾上限","点"], "shield_regen_add":["护盾恢复","点/秒"],
	"guard_flat":["伤害减免","点"], "shield_recharge_reduction_add":["护盾恢复等待","秒"],
	"capacity_add":["负重上限","kg"], "weight_flat":["物品减重","kg"],
	"grid_rows_add":["额外行数","行"], "grid_columns_add":["额外列数","列"],
	"overload_speed_flat":["超重移速补偿上限","点/秒"],
	"coverage_flat":["横扫角度／突刺宽度","点"], "stamina_cost_flat":["攻击体力消耗","点"],
	"health_cap_add":["生命上限","点"], "control_seconds_flat":["异常抗性","秒"],
	"move_speed_flat":["移动速度","点/秒"], "stamina_regen_flat":["体力恢复","点/秒"],
}
const MELEE_STAT_NAMES := {
	"damage_flat":"近战伤害","range_flat":"近战距离","cooldown_flat":"挥击间隔","noise_flat":"挥击声音半径",
}

static func _format_stat_changes(stats: Dictionary, melee: bool = false) -> String:
	var lines := PackedStringArray()
	for key: String in stats:
		if not STAT_CHANGE_FIELDS.has(key):continue
		var value := float(stats[key])
		if key=="shield_recharge_reduction_add":value=-value
		if is_zero_approx(value):continue
		var spec: Array = STAT_CHANGE_FIELDS[key]
		var label: String = MELEE_STAT_NAMES.get(key,spec[0]) if melee else spec[0]
		var precision := 3 if key=="cooldown_flat" else 2
		lines.append("%s %s%s %s"%[label,"+" if value>0.0 else "−",String.num(absf(value),precision).trim_suffix(".0"),spec[1]])
	return " · ".join(lines)

static func enhancement_description(entry: Dictionary) -> String:
	var data: Dictionary = items().get(str(entry.get("id","")),{})
	var stats := enhancement_stats(entry,data)
	if data.get("slot","") in ["helmet","vest","legs"]:
		stats.armor_rating_flat=armor_points(entry)-armor_rating(float(data.get("armor",0.0)))
	return _format_stat_changes(stats,data.get("kind","")=="melee")

static func plugin_core_stats(instance: Dictionary) -> Dictionary:
	var data: Dictionary = items().get(str(instance.get("id","")),{})
	if data.get("kind","")!="plugin":return {}
	var core: Dictionary = data.mods.duplicate()
	if quality_tier(instance)!=6:return core
	for key: String in core:
		var value := float(core[key])
		# Overclocking always adds the same noise even when its benefits improve.
		if key=="noise_flat" and value>0.0:continue
		var scaled := value*RAINBOW_CHIP_CORE_SCALE
		if key in ["damage_flat","magazine_flat","grid_rows_add","grid_columns_add"]:scaled=roundf(scaled)
		core[key]=scaled
	return core

static func plugin_core_description(instance: Dictionary) -> String:
	return _format_stat_changes(plugin_core_stats(instance),plugin_group(instance)=="melee")

static func plugin_stats(instance: Dictionary) -> Dictionary:
	if not derived_cache_enabled:return _calculate_plugin_stats(instance)
	var signature: Array=[instance]
	var cached: Dictionary=_derived_stats_read("plugin",signature)
	if not cached.is_empty():return cached
	return _derived_stats_store("plugin",signature,_calculate_plugin_stats(instance))

static func _calculate_plugin_stats(instance: Dictionary) -> Dictionary:
	instance=instance.duplicate(true)
	normalize_plugin(instance)
	var data: Dictionary=items().get(str(instance.get("id","")),{})
	if data.get("kind","")!="plugin":return {}
	var result := plugin_core_stats(instance)
	var group := plugin_group(instance)
	var defense: bool=group in ["armor","storage"]
	for affix in instance.get("plugin_affixes",[]):
		if not affix is Dictionary or not affixes().has(str(affix.get("id",""))):continue
		var definition: Dictionary=affixes()[str(affix.id)]
		var defensive_stat: bool=str(definition.stat) in ["armor_add","shield_add","shield_regen_add","damage_reduction_add","control_resist_add","health_cap_add","capacity_add","reduction_add","recovery_add","speed_add","grid_rows_add","grid_columns_add"]
		if defense!=defensive_stat and not bool(instance.get("legacy_host_group",false)) and not (group=="melee" and str(definition.stat)=="speed_add"):continue
		var effect: Array = FixedAffixes.effect(str(affix.id))
		var key := str(effect[0])
		var value := FixedAffixes.value(str(affix.id),maxf(0.0,float(affix.get("value",0))),AFFIX_REBALANCE_SCALE)
		result[key]=float(result.get(key,0.0))+(-value if definition.get("negative",false) else value)
	return result

static func plugin_description(instance: Dictionary) -> String:
	instance=instance.duplicate(true)
	normalize_plugin(instance)
	var data: Dictionary=items().get(str(instance.get("id","")),{})
	if data.get("kind","")!="plugin":return ""
	var lines: PackedStringArray=["基础效果 · "+plugin_core_description(instance)]
	var notes := str(data.get("plugin_notes",""))
	if not notes.is_empty():lines.append(notes)
	var affix_scale := affix_effect_scale(instance)
	for affix in instance.get("plugin_affixes",[]):
		if affix is Dictionary:lines.append("可洗练 · "+affix_label(affix, affix_scale))
	if instance.get("plugin_affixes",[]).is_empty():lines.append("基础芯片：未洗练，原始能力完整生效。")
	return "\n".join(lines)


static func quality_tier(entry: Dictionary) -> int:
	var id: String=str(entry.get("id",entry.get("item_id","")))
	if id=="awaken_stone" or id in Elemental.CORES:return 6
	if id=="protection_card":return 5
	if not entry.has("rarity"):return attachment_rarity(id)
	return clampi(int(entry.get("rarity",0)),0,6)

static func quality_name(entry: Dictionary) -> String:
	return str(RARITY_NAMES[quality_tier(entry)])

static func quality_color(entry: Dictionary) -> Color:
	return Color(str(RARITY_COLORS[quality_tier(entry)]))

static func level_for_quality(tier: int) -> int:
	return 80 if tier>=6 else clampi(tier,0,5)*5

static func affix_quality(affix: Dictionary) -> int:
	if affix.has("rarity"):return clampi(int(affix.rarity),0,6)
	var definition: Dictionary=affixes().get(str(affix.get("id","")),{})
	if definition.is_empty():return 0
	var midpoint: float=(float(definition.min)+float(definition.max))*0.5
	var ratio: float=float(affix.get("value",0))/maxf(0.0001,midpoint)
	var nearest: int=0;var distance: float=INF
	for tier in range(7):
		var delta: float=absf(ratio-float(AFFIX_QUALITY_SCALES[tier]))
		if delta<distance:distance=delta;nearest=tier
	return nearest

static func affix_quality_name(affix: Dictionary) -> String:
	return str(RARITY_NAMES[affix_quality(affix)])

static func affix_quality_color(affix: Dictionary) -> Color:
	var quality := affix_quality(affix)
	return Color("91e3db") if quality==6 else Color(str(RARITY_COLORS[quality]))

static func normalize_affix(affix: Dictionary) -> void:
	var quality := affix_quality(affix)
	affix.rarity=quality
	var definition: Dictionary = affixes().get(str(affix.get("id","")),{})
	if definition.get("unit","")=="层":
		affix.value=1.0
		return
	if definition.is_empty() or definition.unit in ["行","列"]:return
	var multiplier: float = AFFIX_QUALITY_SCALES[quality]
	var value := float(affix.get("value",0))
	if not is_finite(value):value=float(definition.min)*multiplier
	affix.value=snappedf(clampf(value,float(definition.min)*multiplier,float(definition.max)*multiplier),.001)

static func _migrate_melee_affix(affix: Dictionary) -> void:
	var old_id := str(affix.id)
	var new_id := str(MELEE_LEGACY_AFFIXES.get(old_id,""))
	if new_id.is_empty():return
	var old: Dictionary = affixes()[old_id]
	var replacement: Dictionary = affixes()[new_id]
	if old.stat!=replacement.stat:
		# Preserve tier and relative quality when old gun-only rolls gain a melee effect.
		var scale: float = AFFIX_QUALITY_SCALES[int(affix.rarity)]
		var point := clampf(inverse_lerp(float(old.min),float(old.max),float(affix.value)/scale),0.0,1.0)
		affix.value=snappedf(lerpf(float(replacement.min),float(replacement.max),point)*scale,0.001)
	affix.id=new_id

static func roll_affix_quality(rng: RandomNumberGenerator, rainbow_bonus: float = 0.0) -> int:
	var roll := rng.randf()*100.0
	var bonus := clampf(rainbow_bonus,0.0,float(AFFIX_QUALITY_WEIGHTS[0]))
	for quality in range(AFFIX_QUALITY_WEIGHTS.size()):
		var weight: float = AFFIX_QUALITY_WEIGHTS[quality]
		if quality==0:weight-=bonus
		elif quality==6:weight+=bonus
		roll-=weight
		if roll<0.0:return quality
	return AFFIX_QUALITY_WEIGHTS.size()-1

static func roll_affix_value(id: String,tier: int,rng: RandomNumberGenerator) -> Dictionary:
	var definition: Dictionary=affixes()[id]
	var quality: int=clampi(tier,0,6)
	if Elemental.RESONANCE_AFFIXES.has(id):return {"id":id,"rarity":quality,"value":1.0}
	var value: float=snappedf(rng.randf_range(float(definition.min),float(definition.max))*float(AFFIX_QUALITY_SCALES[quality]),0.001)
	if str(definition.stat) in ["grid_rows_add","grid_columns_add"]:value=float(maxi(1,roundi(value)))
	return {"id":id,"rarity":quality,"value":value}

static func valid_lock_indices(source,count: int) -> Array:
	var result: Array=[]
	if source is Array:
		for value in source:
			var index: int=int(value)
			if index>=0 and index<count and not index in result:result.append(index)
	result.sort()
	return result

static func plugin_slots(entry: Dictionary) -> int:
	return quality_tier(entry)+1

static func normalize_plugin(entry: Dictionary, roll_rng: RandomNumberGenerator = null, rainbow_bonus: float = 0.0) -> void:
	if items().get(str(entry.get("id","")),{}).get("kind","")!="plugin":return
	entry.qty=maxi(1,int(entry.get("qty",1)))
	entry.rarity=quality_tier(entry)
	entry.chip_group=plugin_group(entry);entry.chip_group_version=1
	var pool: Array=plugin_affix_pool(entry)
	var cleaned: Array=[]
	var melee := plugin_group(entry)=="melee"
	var source = entry.get("plugin_affixes",[])
	if not source is Array:source=[]
	var source_locks := valid_lock_indices(entry.get("plugin_locks",[]),source.size())
	var preserved_locks: Array = []
	for index in source.size():
		var raw = source[index]
		if not raw is Dictionary or not affixes().has(str(raw.get("id",""))):continue
		var affix: Dictionary=raw.duplicate(true);normalize_affix(affix)
		# Valid old effects are never lowered or silently dropped by a migration.
		if melee:_migrate_melee_affix(affix)
		if index in source_locks:preserved_locks.append(cleaned.size())
		cleaned.append(affix)
	entry.plugin_legacy_slots=maxi(int(entry.get("plugin_legacy_slots",0)),cleaned.size())
	var target: int=maxi(plugin_slots(entry),mini(7,int(entry.plugin_legacy_slots)))
	var rng:=roll_rng
	if rng==null and cleaned.size()<target:
		rng=RandomNumberGenerator.new()
		rng.seed=absi((str(entry.get("uid",entry.get("id","")))+":"+str(entry.rarity)).hash())+110019
	while cleaned.size()<target and not pool.is_empty():
		var index: int=rng.randi_range(0,pool.size()-1)
		var id: String=str(pool[index])
		cleaned.append(roll_affix_value(id,roll_affix_quality(rng,rainbow_bonus),rng))
	entry.plugin_affixes=cleaned
	entry.plugin_legacy_slots=maxi(int(entry.plugin_legacy_slots),cleaned.size())
	entry.plugin_locks=valid_lock_indices(preserved_locks,cleaned.size())
	entry.chip_roll_version=2

static func migrate_retired_entry(entry: Dictionary) -> bool:
	if str(entry.get("id","")) in Elemental.CORES and entry.get("rarity",0)!=Elemental.CORE_RARITY:
		entry.rarity=Elemental.CORE_RARITY
		return true
	var converted_mounts := RetiredNightChips.convert_mounts(entry)
	if RetiredNightChips.convert_chip(entry):return true
	var id: String=str(entry.get("id",""))
	if id in RETIRED_RIGS:
		entry.id="assault_rig"
		return true
	if id=="tech_core":
		entry.id="plugin_grid";entry.legacy_origin="tech_core";entry.chip_group="storage";entry.chip_group_version=1
		return true
	if id=="legacy_manifest":
		entry.legacy_value=maxi(0,int(entry.get("legacy_value",0)))
		var dimensions=entry.get("legacy_size",[1,1])
		if dimensions is Array and dimensions.size()==2:entry.legacy_size=[maxi(1,int(dimensions[0])),maxi(1,int(dimensions[1]))]
		return false
	if not id in RETIRED_COLLECTIBLES:return converted_mounts
	var tier: int=clampi(int(entry.get("rarity",5)),0,5)
	var per_unit: int=64800000 if id=="rainbow_packet_648" else int([500,1500,5000,15000,50000,200000][tier])*44
	entry.id="legacy_manifest";entry.legacy_origin=id
	entry.legacy_value=Economy.amount(per_unit);entry.currency_version=Economy.VERSION;entry.legacy_size=[2,3] if id=="rainbow_packet_648" else [1,2]
	entry.rarity=6 if id=="rainbow_packet_648" else tier
	return true
