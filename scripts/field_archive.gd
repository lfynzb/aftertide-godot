extends RefCounted
## Encounter IDs are shared by the bestiary, the kill ledger, and the trophy cabinet.
const DepthFoes=preload("res://scripts/depth_infected.gd")
const Encounters=preload("res://scripts/depth_encounters.gd")
const FOES := {
	Encounters.BLINDER:"雾毒投手",Encounters.MEDIC:"愈铃花医",Encounters.CORE:"塌星囊兽",Encounters.MASTER:"牵丝傀儡师",Encounters.GUARD:"光盾卫兵",
	"zombie":"游荡感染者","runner":"疾奔者","crawler":"伏爬者","stalker":"潜袭者","spitter":"吐酸者",
	"screamer":"尖啸者","volatile":"爆囊者","brute":"大力士","binder":"束缚者","bombardier":"轰击者",
	"herald":"唤群者","flamer":"喷焰者","demon":"焰翼恶魔","angel":"巡游天使",
	"rock_thrower":"投石怪","venom_mage":"毒术师","dart_stalker":"毒镖僵尸",
	"gunner":"持枪掠夺者","elite":"精英枪手",RaidCatalog.ACE_KIND:"王牌枪手",
	"night_stalker":"潜影兽","night_witch":"烛影女巫","night_blade":"暮刃猎手","ghost":"幽灵"
}
const Night=preload("res://scripts/night_raid.gd")
const Baselines=preload("res://scripts/raid_enemy_baselines.gd")
const Foundries=preload("res://scripts/forge_rooms.gd")
static var BOSSES:Array=RaidCatalog.BOSS_PROFILES.keys()+Foundries.ROOMS.keys().map(func(room):return str(room)+"_boss")
static var NIGHT:Array=Night.ENEMY_NAMES.keys()+["ghost"]
const TROPHIES := [
	["灯下初逢","累计击败 1 名战区敌人","kills",1,"beacon"],
	["雾岸守夜人","累计击败 100 名战区敌人","kills",100,"crescent"],
	["潮线守望者","累计击败 1,000 名战区敌人","kills",1000,"anchor"],
	["实地手记","登记 8 种已击败的敌人","species",8,"book"],
	["万象底片","登记 24 种已击败的敌人","species",24,"camera"],
	["逆潮航标","击败 3 种不同的战区首领","bosses",3,"helm"],
	["星图测绘师","击败 12 种不同的战区首领","bosses",12,"star"],
	["长夜将明","击败 3 种夜战敌人","night",3,"dawn"],
	["码头策展人","登记 25 种不同藏品","collectibles",25,"gallery"],
	["流光折射","登记 3 种不同的彩色藏品","prisms",3,"prism"],
	["海岸车会","登记 5 种不同的汽车模型","cars",5,"wheel"],
	["满架引擎","登记 20 种不同的汽车模型","cars",20,"piston"]
]

static func ids() -> Array:
	var result:=FOES.keys()
	for id in Baselines.BODY_HEALTH.keys()+DepthFoes.NAMES.keys()+Encounters.HEALTH.keys()+NIGHT+BOSSES:
		if id=="boss":continue
		if id not in result:result.append(id)
	return result

static func key(enemy: Dictionary) -> String:
	if enemy.get("training",false):return ""
	var kind:=str(enemy.get("kind",""))
	if kind=="boss":
		var variant:=str(enemy.get("boss_variant",""))
		return variant if variant in BOSSES else ""
	return kind if kind in ids() else ""

static func group(id: String) -> String:
	if id in BOSSES:return "战区首领"
	if id in NIGHT:return "夜行种"
	if DepthFoes.NAMES.has(id) or Encounters.DEPTHS.has(id):return "深层变种"
	return "武装人员" if RaidCatalog.is_human(id) else "感染者"

static func title(id: String) -> String:
	return RaidCatalog.boss_profile(id).name if id in BOSSES else Encounters.NAMES.get(id,Night.ENEMY_NAMES.get(id,FOES.get(id,DepthFoes.NAMES.get(id,id))))

static func clean_counts(value: Variant) -> Dictionary:
	var cleaned := {}
	var known:=ids()
	if value is Dictionary:
		for id in value:
			if id in known and (value[id] is int or value[id] is float) and int(value[id])>0:
				cleaned[id]=int(value[id])
	return cleaned

static func progress(bank) -> Dictionary:
	var result:={"kills":0,"species":0,"bosses":0,"night":0,"collectibles":0,"prisms":0,"cars":0}
	for id in bank.monster_kills:
		result.kills+=int(bank.monster_kills[id])
		result.species+=1
		if id in BOSSES:result.bosses+=1
		if id in NIGHT:result.night+=1
	var catalogue:=GameCatalog.collectible_defs()
	for id in bank.collection_log:
		if not catalogue.has(id) or int(bank.collection_log[id].get("count",0))<=0:continue
		result.collectibles+=1
		if int(catalogue[id].get("rarity",0))==6:result.prisms+=1
		if catalogue[id].get("car_model",false):result.cars+=1
	return result

const AXES:=["生命","伤害倍率","基础移速","固有护盾","警戒距离"]
const UNITS:=["","×"," /秒","",""]
const REF_TIER:="normal"
const REF_MAP:="dam"

static func ratings(id:String)->PackedFloat32Array:
	var boss:=id in BOSSES
	var kind:="boss" if boss else id
	var tier:=RaidCatalog.tier_profile(REF_TIER)
	var pressure:=RaidCatalog.pressure_profile(REF_MAP,REF_TIER)
	var tactics:=RaidCatalog.combat_profile(kind,REF_TIER)
	var speed:=Baselines.pace(kind,id)*float(tier.speed)
	speed*=float(tactics.movement_mult) if RaidCatalog.is_human(kind) else float(RaidCatalog.biological_tempo(REF_TIER).move)
	var sight:=Baselines.boss_sight(0,true)*1.12 if boss else Baselines.sight(kind,false,REF_TIER)*RaidCatalog.enemy_detection_scale()
	if Foundries.ROOMS.has(id.trim_suffix("_boss")):
		speed = 54.0 if id.contains("_10_") else 46.0
		sight = 800.0
	var innate:Dictionary=RaidCatalog.innate_profile(kind,REF_TIER)
	var shield:=0.0 if RaidCatalog.is_human(kind) else float(innate.shield)*float(pressure.shield)
	if boss:shield*=Foundries.pool_scale(id,REF_TIER)
	return PackedFloat32Array([Baselines.spawn_health(kind,id,pressure.health,REF_TIER,REF_TIER,0),
		float(tactics.damage_mult)*float(pressure.damage)*RaidCatalog.armed_damage_scale(kind),speed,shield,sight])

static var _axis_maxima:=PackedFloat32Array()
static func axis_maxima()->PackedFloat32Array:
	if _axis_maxima.is_empty():
		_axis_maxima.resize(AXES.size())
		for id:String in ids():
			var values:=ratings(id)
			for i in values.size():_axis_maxima[i]=maxf(_axis_maxima[i],values[i])
	return _axis_maxima

const DepthTrophies=preload("res://scripts/depth_trophies.gd")
const Regions=preload("res://scripts/raid_atlas_layout.gd")
const Challenge=preload("res://scripts/boss_challenge_rules.gd")

static func special_drop_groups(id:String)->Array[Dictionary]:
	var groups:Array[Dictionary]=[]
	if DepthTrophies.SPECIMENS.has(id):
		var specimens:Array=[]
		for grade in DepthTrophies.SPECIMENS[id].size():
			specimens.append({"id":DepthTrophies.item_id(id,grade)})
		groups.append({"name":"变种专属","hint":"击败后有机会在战利品包中发现其中一件。","items":specimens})
	if id not in BOSSES and id not in NIGHT:return groups
	var habitats:Array=[]
	var room := id.trim_suffix("_boss")
	if Foundries.ROOMS.has(room):habitats.append(room.get_slice("_",0))
	for map_id:String in Regions.REGIONS:
		if (id in NIGHT or Regions.REGIONS[map_id].guardians.any(func(row):return row[1]==id)) and map_id not in habitats:
			habitats.append(map_id)
	if id in BOSSES:
		for map_id:String in habitats:
			groups.append(_regional_boss_drops(map_id))
		var cores:Array=[]
		for element:String in GameCatalog.Elemental.ELEMENTS:
			cores.append({"id":GameCatalog.Elemental.ELEMENTS[element].core,
				"note":"仅限夜战" if element not in GameCatalog.Elemental.DAY else "昼夜均可"})
		groups.append({"name":"元素核心","hint":"无人生还战区首领有机会掉落一枚。","items":cores})
		if Challenge.ROSTER.has(id):groups.append(_challenge_drops(id))
	var shared:Array=[]
	for tier:Array in Night.CREATURE_TIERS:
		for item_id:String in tier:shared.append({"id":item_id})
	groups.append({"name":"夜战共有","hint":"夜间在战区首领或夜行种的战利品包中有机会发现。","items":shared})
	for map_id:String in habitats:
		var regional:Array=[]
		var rows:Array=Night.Curios.BY_MAP.get(map_id,[])
		for index in mini(Night.REGIONAL_GRADES.size(),rows.size()):
			regional.append({"id":rows[index][0]})
		if not regional.is_empty():
			groups.append({"name":Night.Curios.MAP_NAMES[map_id]+" · 夜战","hint":"仅在此地图的夜间行动中出现。","items":regional})
	return groups

static func _regional_boss_drops(map_id:String)->Dictionary:
	var items:Array=[{"id":"secure_case_core"},{"id":"protection_card","note":"数量随档位变化"}]
	var material:=RaidCatalog.attribute_material_id(map_id)
	if not material.is_empty():items.append({"id":material,"note":"角色强化材料"})
	for id:String in RaidCatalog.limited_red_collectible_pool(map_id):
		items.append({"id":id,"note":"无人生还限定池"})
	var catalogue:=RaidCatalog.collectibles()
	for id:String in RaidCatalog.rainbow_collectible_pool(map_id,"boss",true):
		var data:Dictionary=catalogue[id]
		if data.zone==map_id:items.append({"id":id,"note":"仅限夜战" if data.get("night_only",false) else "地图彩藏"})
	return {"name":Night.Curios.MAP_NAMES[map_id],"hint":"搜打撤 · 此地图战区首领的特色物资。","items":items}

static func _challenge_drops(boss_id:String)->Dictionary:
	var items:Array=[]
	var notes:Dictionary={}
	for difficulty in Challenge.DIFFICULTIES.size():
		var id:=Challenge.reward_item(boss_id,difficulty)
		if not notes.has(id):notes[id]=PackedStringArray()
		notes[id].append("%s ×%d"%[Challenge.DIFFICULTIES[difficulty],Challenge.reward_count(difficulty)])
		var weapon:=Challenge.weapon_reward_item(boss_id,difficulty)
		if not weapon.is_empty():
			items.append({"id":weapon,"upgrade":Challenge.WEAPON_REWARD_LEVEL,"note":Challenge.DIFFICULTIES[difficulty]+"首通"})
	for id:String in notes:items.append({"id":id,"note":"\n".join(notes[id])})
	return {"name":"挑战首通","hint":"首领挑战各难度首次通关时发放至仓库。","items":items}
