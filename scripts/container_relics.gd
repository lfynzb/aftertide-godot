extends RefCounted
## These are ordinary, map-independent collections tied to the furniture holding them.
## Keys are the shared, visible crate models.
const MODELS := {
	1:{"source":"武器箱","red":["relic_gyro_sight","星盘瞄准校验座",[2,2],2700000,"三层铜环围住黑玻璃校准镜，底座内封着最后一次检验的星标。"],
		"prism":["relic_optical_bench","折光校靶台",[3,2],25500000,"微型光具座将一束白光在三面镀银镜间折回，终点的靶心浮在空中。"]},
	2:{"source":"医疗柜","red":["relic_ventilator","呼吸机",[3,2],3200000,"双波纹呼吸管盘在机身一侧，老式监护屏停在一张平稳的呼吸曲线上。"],
		"prism":["relic_holo_therapy","全息治疗仪",[3,2],36500000,"环形投影头在底座上方织出半透明的器官切面。收藏者仍在寻找它的病历卡。"]},
	3:{"source":"档案柜","red":["relic_route_seal","归航邮印",[1,2],1600000,"黄铜滚轮上刻着首航年月，磨薄的红木柄还留着航邮员的指痕。"],
		"prism":["relic_light_folio","浮光航图册",[2,2],19400000,"翻开蓝绒封皮，薄金航线在两页之间悬起，连成一座早已沉没的港口。"]},
	4:{"source":"补给箱","red":["relic_stamp_die","首铸压印模",[2,2],2400000,"上下两瓣硬钢模咬合出一颗编号星，嵌在模框的首件铜样始终没有取出。"],
		"prism":["relic_spectrograph","虹谱测速仪",[3,2],28600000,"平行玻璃栅将高速物体的残影展开，乳白标尺上留着最后一束七色光。"]},
	5:{"source":"技术箱","red":["relic_wafer","晶圆母片",[2,2],2500000,"防尘匣内固定着一枚完整硅晶圆，细密金线在边缘拢成签名。"],
		"prism":["relic_photon_clock","光子钟",[2,3],31000000,"两只镜腔隔着真空罩交换一缕蓝光，黄铜底盘的秒针每昼夜才颤动一次。"]}
}
# Ordinary sources displace a share of the existing safe rolls across the route.
const PRISM_SAFE_MISS_WEIGHT := .75
const ORDINARY_RED_RATE_FACTOR := 1.25
const ORDINARY_PRISM_RATE_FACTOR := 1.20
const MODEL_RED_SHARE := .70
const SHARED_RED_SHARE := .20
const SHARED_RED_IDS := ["red_jiangxiang_cask","red_landscape_scroll"]
const COMMON_RED_IDS := [
	"red_salvage_quantum_computer","red_salvage_mechanical_virus","red_salvage_fusion_catalyst",
	"red_salvage_flight_recorder","red_salvage_gravimeter","red_salvage_split_chronometer",
]
const ORDINARY_COUNTS := {"dam":50,"lab":60,"harbor":64,"hell":67,"heaven":75}

static func definitions() -> Dictionary:
	var entries:Dictionary={}
	for model:int in MODELS:
		var group:Dictionary=MODELS[model]
		for grade:String in ["red","prism"]:
			var row:Array=group[grade]
			var base_per_cell:=200000 if grade=="red" else 600000
			entries[row[0]]={"name":row[1],"kind":"collectible","zone":"all","rarity":5 if grade=="red" else 6,
				"size":row[2].duplicate(),"value":row[3],"value_multiplier":float(row[3])/(base_per_cell*row[2][0]*row[2][1]),
				"desc":row[4],"icon":row[0],"container_model":model,
				"hint":"五张行动地图均可在%s中发现。"%group.source}
	return entries

static func redistribute(old_safe:float,kept_safe:float,map_id:String,safes:int) -> float:
	if old_safe<=0.0 or not ORDINARY_COUNTS.has(map_id):return 0.0
	var misses_per_safe := (1.0-old_safe)/(1.0-kept_safe)
	return 1.0-pow(misses_per_safe,float(safes)/int(ORDINARY_COUNTS[map_id]))

static func item_for_roll(model:int,chances:Vector2,roll:float) -> Array:
	if not MODELS.has(model):return []
	if roll<chances.y:return [MODELS[model].prism[0],1,6]
	if roll<chances.y+chances.x:
		var selection:float=(roll-chances.y)/chances.x
		if selection<MODEL_RED_SHARE:return [MODELS[model].red[0],1,5]
		selection-=MODEL_RED_SHARE
		if selection<SHARED_RED_SHARE:
			return [SHARED_RED_IDS[mini(SHARED_RED_IDS.size()-1,int(selection/SHARED_RED_SHARE*SHARED_RED_IDS.size()))],1,5]
		var common_share:=1.0-MODEL_RED_SHARE-SHARED_RED_SHARE
		var index:=mini(COMMON_RED_IDS.size()-1,int((selection-SHARED_RED_SHARE)/common_share*COMMON_RED_IDS.size()))
		return [COMMON_RED_IDS[index],1,5]
	return []
