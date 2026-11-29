# Frozen 3.2 container algorithm and removal stream, before the 3.3 supplement.
# New 3.3 catalogue records are excluded to reproduce the original 93-item catalogue.
extends RefCounted

const Economy=preload("res://scripts/economy.gd")
const Catalog = preload("res://scripts/catalog.gd")
static var _loot_catalog: Dictionary = {}
static var _collectible_catalog: Dictionary = {}
static var _map_catalog: Dictionary = {}
static var _tier_cache:Dictionary={}
static var _combat_cache:Dictionary={}

static func biological_tempo(tier_id:String)->Dictionary:
	return {"black":{"move":1.10,"cooldown":0.94,"windup":0.94},"despair":{"move":1.18,"cooldown":0.88,"windup":0.88},"no_return":{"move":1.26,"cooldown":0.82,"windup":0.82}}.get(tier_id,{"move":1.0,"cooldown":1.0,"windup":1.0})

static func loot_retention(map_id:String)->float:
	return float({"dam":0.60,"lab":0.72,"harbor":0.83,"hell":0.92,"heaven":0.97}.get(map_id,1.0))

static func map_loot_profile(map_id:String,tier_id:String)->Dictionary:
	var factor:float=loot_retention(map_id)
	return {"retention":factor,"red_chance":float(tier_profile(tier_id).red_chance)*factor,"secure_top":float(rare_drop_rates(tier_id).secure_top)*factor,"rainbow_secure":float(rainbow_collection_rates(tier_id).secure)*factor,"rainbow_boss":float(rainbow_collection_rates(tier_id).boss)*factor,"rainbow_chip":float(rare_drop_rates(tier_id).boss_rainbow)*factor}

static func human_weapon_pool(map_id:String)->Array:
	return {"dam":["glock17","m1911","p226","usp45","mp5","mp5","ump45","remington870","ksg","sks","akm"],"lab":["mp5","ump45","p226","usp45","ksg","remington870","mp5","m4a1","g36c","aug"],"harbor":["ump45","mp5","ksg","ksg","remington870","usp45","p226","akm","svd","mosin"],"hell":["akm","m249","saiga12","scar_h","ump45","ksg","p90","vector"],"heaven":["awm","barrett_m82","aug","p90","g36c","m24","vector","scar_h"]}.get(map_id,["mp5","ump45","ksg","m4a1"])

static func _retain_generated_loot(generated:Array,map_id:String,random_state:int)->Array:
	var retained:Array=[];var probability:float=loot_retention(map_id)
	# Separate deterministic stream: no changes to the gameplay generator's RNG state.
	var filter_rng:=RandomNumberGenerator.new();filter_rng.seed=absi(random_state)^320319
	for item in generated:
		if filter_rng.randf()<probability:retained.append(item)
	return retained

static func roll_loot(base_items:Array,loot_kind:String,map_id:String,tier_id:String,rng:RandomNumberGenerator)->Array:
	var generated:Array=_roll_loot_original(base_items,loot_kind,map_id,tier_id,rng)
	return _retain_generated_loot(generated,map_id,rng.state)

static func biological_loot(kind:String,map_id:String,tier_id:String,rng:RandomNumberGenerator)->Array:
	var generated:Array=_biological_loot_original(kind,map_id,tier_id,rng)
	return _retain_generated_loot(generated,map_id,rng.state)

static func maps() -> Dictionary:
	if not _map_catalog.is_empty():return _map_catalog
	_map_catalog = {
		"dam":{"name":"潮汐水坝","description":"沿水库外圈搜集补给，穿越泵房与宿舍，进入重兵守卫的坝体控制中心。","pressure":1.0,"gunner_ratio":0.12,"spitter_ratio":0.08,"red_ids":["dam_tidal_seal","dam_deep_compass","dam_abyss_crown"]},
		"lab":{"name":"灰塔研究所","description":"在温室、隔离病区与实验室之间穿行；污染池和吐酸感染者封锁通道。","pressure":1.16,"gunner_ratio":0.18,"spitter_ratio":0.28,"red_ids":["lab_zero_dish","lab_eternal_sprout","lab_meteor_prism"]},
		"hell":{"name":"地狱·炼狱禁区","description":"熔翼恶魔穿行焦土，撒旦以扇形熔波与锁定火柱守卫焚炉。四位统领各占领地，预警之间仍有可穿越的空隙。","pressure":1.72,"gunner_ratio":0.23,"spitter_ratio":0.13,"red_ids":["hell_emberseal","hell_blackheart"]},
		"heaven":{"name":"天堂·天穹圣域","description":"光翼天使巡守高塔，米迦勒施放交叉光波与裁决之环。五位首领封锁圣域，绿圈和光路之间提供躲避空间。","pressure":2.08,"gunner_ratio":0.30,"spitter_ratio":0.12,"red_ids":["heaven_sunshard","heaven_angelring"]},
		"harbor":{"name":"赤港货运区","description":"利用集装箱侧路避开长视距火力，深入海关、车场和货轮泊位争夺珍品。","pressure":1.34,"gunner_ratio":0.32,"spitter_ratio":0.10,"red_ids":["harbor_gold_seal","harbor_lost_clock","harbor_crimson_heart"]}
	}

	var ordered:Dictionary={}
	for id in ["dam","lab","harbor","hell","heaven"]:ordered[id]=_map_catalog[id]
	_map_catalog=ordered
	for id in _map_catalog:
		_map_catalog[id].loot_retention=loot_retention(id)
		_map_catalog[id].size={"dam":Vector2(4000,3400),"lab":Vector2(4800,3900),"harbor":Vector2(5800,4600),"hell":Vector2(6000,4800),"heaven":Vector2(6400,5200)}[id]
		_map_catalog[id].boss_count={"dam":1,"lab":2,"harbor":3,"hell":4,"heaven":5}[id]
	var definitions: Dictionary = Catalog.collectible_defs()
	for id in definitions:
		var data: Dictionary = definitions[id]
		if int(data.rarity)==5 and _map_catalog.has(str(data.zone)) and id not in _map_catalog[data.zone].red_ids:
			_map_catalog[data.zone].red_ids.append(id)
	return _map_catalog

static func available_tiers(map_id:String)->Array:
	return ["black","despair","no_return"] if map_id in ["hell","heaven"] else ["normal","confidential","black"]

static func entry_fee(map_id:String,tier_id:String)->int:
	var choices:Array=available_tiers(map_id)
	if tier_id not in choices:return -1
	return Economy.amount(int({"dam":[0,20000,80000],"lab":[8000,32000,110000],"harbor":[18000,50000,150000],"hell":[220000,480000,900000],"heaven":[300000,650000,1200000]}.get(map_id,[0,20000,80000])[choices.find(tier_id)]))

static func tier_profile(tier_id:String)->Dictionary:
	return tiers().get(tier_id,tiers().normal)

static func pressure_profile(map_id:String,tier_id:String)->Dictionary:
	var map_pressure:float=float(maps().get(map_id,{"pressure":1.0}).pressure)
	var tier:Dictionary=tier_profile(tier_id)
	var index:int={"normal":0,"confidential":1,"black":2,"despair":3,"no_return":4}.get(tier_id,0)
	return {"health":map_pressure*float(tier.health),"damage":map_pressure*float(tier.damage),"armor":map_pressure*float([1.0,1.08,1.18,1.5,1.85][index]),"shield":map_pressure*float([1.0,1.18,1.4,2.0,2.8][index]),"shield_regen":map_pressure*float([1.0,1.1,1.25,1.6,2.1][index])}

static func rare_drop_rates(tier_id:String)->Dictionary:
	return {"secure_top":float({"normal":0.00005,"confidential":0.0006,"black":0.0025,"despair":0.004,"no_return":0.006}.get(tier_id,0.00005)),"boss_rainbow":float({"black":0.00005,"despair":0.0001,"no_return":0.0002}.get(tier_id,0.0))}

static func boss_bonus_loot(tier_id:String,rng:RandomNumberGenerator)->Array:
	# One roll at spawn, stored in the loadout. No normal-enemy or shop rainbow source.
	if rng.randf()<float(rare_drop_rates(tier_id).boss_rainbow):return [boss_chip_entry(6,rng)]
	return []

static func rainbow_collection_rates(tier_id:String)->Dictionary:
	return {"secure":float({"normal":0.000001,"confidential":0.000005,"black":0.000025,"despair":0.00005,"no_return":0.0001}.get(tier_id,0.0)),"boss":float({"normal":0.000002,"confidential":0.00001,"black":0.00005,"despair":0.0001,"no_return":0.0002}.get(tier_id,0.0))}

static func rainbow_collection_loot(map_id:String,tier_id:String,source:String,rng:RandomNumberGenerator)->Array:
	if map_id not in ["dam","lab","harbor","hell","heaven"] or source not in ["secure","boss"]:return []
	var chance:float=float(rainbow_collection_rates(tier_id).get(source,0.0))
	if chance<=0 or rng.randf()>=chance:return []
	# One probability roll for the whole pool, never an additional roll per new item.
	var pool:Array=["meme_nailong","meme_dolphin_lulu","meme_kunkun","meme_blade_shield"]
	if map_id=="hell":pool.append_array(["hell_cinder_sun","hell_last_ember"])
	elif map_id=="heaven":pool.append_array(["heaven_zero_halo","heaven_dawn_seed"])
	pool=pool.filter(func(id):return Catalog.items().has(id))
	if pool.is_empty():return []
	return [{"id":_pick(pool,rng),"qty":1,"rarity":6}]

static func is_human(kind:String)->bool:return kind in ["gunner","elite"]

static func innate_profile(kind:String,tier_id:String)->Dictionary:
	var rank:int={"normal":0,"confidential":1,"black":2,"despair":3,"no_return":4}.get(tier_id,0)
	var shield:float={"boss":180.0,"angel":30.0,"herald":40.0}.get(kind,0.0)
	var armor:float={"boss":0.18,"brute":0.12,"demon":0.08,"angel":0.06,"bombardier":0.04}.get(kind,0.0)
	return {"armor":minf(0.55,armor+rank*(0.035 if kind=="boss" else 0.015)),"shield":shield*[1.0,1.3,1.8,2.5,3.5][rank],"shield_regen":(5.0 if kind=="boss" else 1.5 if shield>0 else 0.0)*(1.0+rank*0.2),"melee":26.0 if kind=="brute" else 18.0 if kind=="boss" else 8.0}

static func _biological_loot_original(kind:String,map_id:String,tier_id:String,rng:RandomNumberGenerator)->Array:
	var result:Array=[]
	var boss:bool=kind=="boss"
	var special:bool=kind not in ["zombie","runner","crawler"]
	var quality:int=_weighted(quality_weights(tier_id),rng)
	if boss:quality=clampi(quality+1,2,5)
	var medical:Array=_kind_pool(["medicine"])
	if not medical.is_empty():result.append({"id":_pick(medical,rng),"qty":rng.randi_range(2,4) if boss else rng.randi_range(1,2),"rarity":quality})
	var chip_chance:float={"normal":0.12,"confidential":0.20,"black":0.28,"despair":0.36,"no_return":0.44}.get(tier_id,0.12)+(0.12 if special else 0.0)
	if boss:
		for i in range(2):result.append(boss_chip_entry({"normal":3,"confidential":4,"black":5,"despair":5,"no_return":5}.get(tier_id,3),rng))
		result.append({"id":"plugin_grid","qty":1,"rarity":4})
		result.append_array(boss_bonus_loot(tier_id,rng));result.append_array(rainbow_collection_loot(map_id,tier_id,"boss",rng))
		if map_id in ["hell","heaven"]:
			var amount:Array={"black":[2,4],"despair":[4,7],"no_return":[7,10]}.get(tier_id,[2,4])
			result.append({"id":"protection_card","qty":rng.randi_range(amount[0],amount[1]),"rarity":5})
	elif rng.randf()<chip_chance:result.append(boss_chip_entry(quality,rng))
	for i in range(rng.randi_range(4,7) if boss else rng.randi_range(2,3) if special else rng.randi_range(1,2)):
		var value:Array=_collection(map_id,quality,rng)
		if not value.is_empty():result.append({"id":value[0],"qty":value[1],"rarity":value[2]})
	return result

static func biological_item_allowed(item:Dictionary)->bool:
	return Catalog.items().get(str(item.get("id","")),{}).get("kind","") not in ["gun","melee","equipment","ammo"]

static func boss_profile(variant:String)->Dictionary:
	return {
		"satan":{"name":"撒旦·熔狱之主","color":"f08a54","radius":700.0,"health":1.20,"range":620.0},
		"michael":{"name":"米迦勒·天穹裁决","color":"eee0a0","radius":700.0,"health":1.15,"range":620.0},
		"inferno":{"name":"焚炉暴君","color":"ef8450","radius":640.0,"health":1.15,"range":590.0},
		"sentinel":{"name":"棱镜裁决者","color":"e9d791","radius":650.0,"health":1.05,"range":610.0},
		"storm":{"name":"雷暴先知","color":"9da7ec","radius":640.0,"health":1.0,"range":600.0},
		"seraph":{"name":"双翼审判官","color":"d8e4dd","radius":680.0,"health":1.15,"range":610.0},
		"breaker":{"name":"潮闸破浪者","color":"74b9c8","radius":560.0,"health":1.0,"range":440.0},
		"toxic":{"name":"零号播疫体","color":"b5d66f","radius":530.0,"health":0.95,"range":470.0},
		"frost":{"name":"冷却塔守望者","color":"9cceed","radius":540.0,"health":1.05,"range":480.0},
		"artillery":{"name":"赤港迫击统领","color":"ebad64","radius":650.0,"health":1.0,"range":580.0},
		"charger":{"name":"装甲拖车手","color":"d57864","radius":560.0,"health":1.1,"range":430.0},
		"captain":{"name":"赤海舰长","color":"a69bdf","radius":590.0,"health":1.05,"range":520.0}
	}.get(variant,{"name":"港务守关者","color":"dfba87","radius":480.0,"health":1.0,"range":440.0})

static func tiers() -> Dictionary:
	if not _tier_cache.is_empty():return _tier_cache
	_tier_cache={
		"normal":{"name":"普通","entry_fee":0,"health":1.0,"damage":1.0,"density":0.85,"speed":1.0,"loot_multiplier":1.0,"red_chance":0.002,"heart_chance":0.00005,"time_limit":1080,"relay_required":false},
		"confidential":{"name":"机密","entry_fee":20000,"health":1.35,"damage":1.25,"density":1.15,"speed":1.04,"loot_multiplier":1.0,"red_chance":0.025,"heart_chance":0.0008,"time_limit":900,"relay_required":true},
		"despair":{"name":"绝望","entry_fee":480000,"health":2.5,"damage":2.1,"density":1.8,"speed":1.18,"loot_multiplier":1.0,"red_chance":0.12,"heart_chance":0.004,"time_limit":780,"relay_required":true},
		"no_return":{"name":"无人生还","entry_fee":900000,"health":3.4,"damage":2.85,"density":2.2,"speed":1.28,"loot_multiplier":1.0,"red_chance":0.18,"heart_chance":0.006,"time_limit":660,"relay_required":true},
		"black":{"name":"绝密","entry_fee":80000,"health":1.8,"damage":1.55,"density":1.45,"speed":1.08,"loot_multiplier":1.0,"red_chance":0.065,"heart_chance":0.0025,"time_limit":720,"relay_required":true}
	}

	for id in _tier_cache:_tier_cache[id].entry_fee=Economy.amount(int(_tier_cache[id].entry_fee))
	return _tier_cache

static func collectibles() -> Dictionary:
	return Catalog.collectible_defs()

static func _weighted(weights: Array,rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	var total: float = 0
	for index in range(weights.size()):
		total+=float(weights[index])
		if roll<total:return index
	return weights.size()-1

static func quality_weights(tier_id: String) -> Array:
	return {
		"normal":[0.51,0.28,0.145,0.052,0.0125,0.0005],
		"confidential":[0.16,0.30,0.28,0.17,0.075,0.015],
		"black":[0.035,0.115,0.26,0.32,0.22,0.05],
		"despair":[0.01,0.05,0.17,0.32,0.33,0.12],
		"no_return":[0.0,0.02,0.10,0.25,0.40,0.23]
	}.get(tier_id,[0.48,0.28,0.15,0.065,0.022,0.003])

static func _catalogue() -> Dictionary:
	if _loot_catalog.is_empty(): _loot_catalog=Catalog.items()
	return _loot_catalog

static func _pick(pool: Array,rng: RandomNumberGenerator) -> String:
	return str(pool[rng.randi_range(0,pool.size()-1)]) if not pool.is_empty() else ""

static func _kind_pool(kinds: Array,slot: String = "") -> Array:
	var pool: Array = []
	var catalogue: Dictionary = _catalogue()
	for id in catalogue:
		var data: Dictionary = catalogue[id]
		if data.kind in kinds and (slot=="" or str(data.get("slot",""))==slot):pool.append(id)
	return pool

static func _collection(map_id: String,rarity: int,rng: RandomNumberGenerator) -> Array:
	if _collectible_catalog.is_empty(): _collectible_catalog=collectibles()
	# Ordinary valuables never borrow exclusive red IDs; those have separate secure rolls.
	var desired: int = clampi(rarity,0,4)
	var pool: Array = []
	for offset in range(5):
		var target: int = maxi(0,desired-offset)
		for id in _collectible_catalog:
			var data: Dictionary = _collectible_catalog[id]
			# Keep the 3.2 pool and RNG range intact; new basics use an independent supplement.
			if bool(data.get("common_loot33",false)):continue
			if str(data.zone) in [map_id,"all"] and int(data.rarity)==target:pool.append(id)
		if not pool.is_empty():return [_pick(pool,rng),1,target]
	return []

static func field_level_cap(map_id:String)->int:
	return 50 if map_id in ["hell","heaven"] else 25

static func _field_tuple(id: String,quantity: int,quality: int,rng: RandomNumberGenerator,map_id:String="") -> Array:
	if Catalog.enhancement_eligible({"id":id}):
		var level: int = rng.randi_range(25,field_level_cap(map_id)) if quality>=5 else quality*5+rng.randi_range(0,4)
		return [id,quantity,Catalog.quality_for_level(level),level]
	return [id,quantity,quality]

static func _field_equipment(id: String,level: int) -> Dictionary:
	var entry: Dictionary = {"id":id,"qty":1,"upgrade":clampi(level,0,50),"rarity":Catalog.quality_for_level(level),"progression_version":1,"affixes":[]}
	Catalog.normalize_enhancement(entry)
	return entry

static func _roll_loot_original(base_items: Array,loot_kind: String,map_id: String,tier_id: String,rng: RandomNumberGenerator) -> Array:
	if not maps().has(map_id):return base_items.duplicate(true)
	var tier: Dictionary = tiers().get(tier_id,tiers().normal)
	var weights: Array = quality_weights(tier_id)
	var result: Array = []
	var secure: bool = loot_kind=="secure"
	match loot_kind:
		"weapons","weapon","police","armory":
			var guns: Array = _kind_pool(["gun"])
			result.append(_field_tuple(_pick(guns,rng),1,_weighted(weights,rng),rng,map_id))
			var parts: Array = _kind_pool(["attachment","plugin"]).filter(func(id):return Catalog.items()[id].kind!="attachment" or Catalog.attachment_tier(id)<2)
			var top_parts:Array=_kind_pool(["attachment"]).filter(func(id):return Catalog.attachment_tier(id)==2)
			for i in range(rng.randi_range(1,2)):
				var top_chance:float={"normal":0.025,"confidential":0.045,"black":0.07,"despair":0.10,"no_return":0.13}.get(tier_id,0.025)
				var part:String=_pick(top_parts,rng) if not top_parts.is_empty() and rng.randf()<top_chance else _pick(parts,rng)
				result.append(_field_tuple(part,1,_weighted(weights,rng),rng,map_id))
		"chip","chips":
			result.append([_pick(_kind_pool(["plugin"]),rng),1,_weighted(weights,rng)])
		"ammo","ammunition":
			var ammunition: Array = _kind_pool(["ammo"])
			for i in range(rng.randi_range(2,3)):
				result.append([_pick(ammunition,rng),rng.randi_range(15,40),_weighted(weights,rng)])
		"medical","medicine":
			var medicine: Array = _kind_pool(["medicine"])
			for i in range(rng.randi_range(2,3)):
				result.append([_pick(medicine,rng),rng.randi_range(1,2),_weighted(weights,rng)])
		"gear","armor","equipment","wardrobe":
			var equipment: Array = _kind_pool(["equipment"])
			for i in range(rng.randi_range(1,2)):
				result.append(_field_tuple(_pick(equipment,rng),1,_weighted(weights,rng),rng,map_id))
		_:
			for i in range(rng.randi_range(2,3) if secure else rng.randi_range(1,2)):
				var value: Array = _collection(map_id,_weighted(weights,rng),rng)
				if not value.is_empty():result.append(value)
	if secure:
		if rng.randf()<float(tier.red_chance):
			result.append([_pick(maps()[map_id].red_ids,rng),1,5])
		for id in ["stellar_heart","stellar_tear"]:
			if rng.randf()<float(rare_drop_rates(tier_id).secure_top):result.append([id,1,5])
		for entry in rainbow_collection_loot(map_id,tier_id,"secure",rng):result.append([entry.id,1,6])
	if (secure or loot_kind in ["chip","chips"]) and rng.randf()<float(rare_drop_rates(tier_id).boss_rainbow):result.append([_pick(_kind_pool(["plugin"]),rng),1,6])
	if loot_kind in ["tech","electronics","chip","chips"] and rng.randf()<0.05:result.append(["plugin_grid",1,4])
	return result

static func enemy_loadout(kind: String,map_id: String,tier_id: String,rng: RandomNumberGenerator) -> Array:
	if not is_human(kind):return biological_loot(kind,map_id,tier_id,rng)
	var catalogue: Dictionary = _catalogue()
	var weights: Array = quality_weights(tier_id)
	var armed: bool = kind in ["gunner","elite"]
	var elite: bool = kind in ["elite","boss"]
	var result: Array = []
	var quality: int = _weighted(weights,rng)
	if elite:quality=clampi(quality+1,1,5)
	var level: int = _equipment_level(tier_id,elite,rng,map_id)
	quality=Catalog.quality_for_level(level)
	if armed:

		var gun_id: String = _pick(human_weapon_pool(map_id),rng)
		var gun: Dictionary = _field_equipment(gun_id,level)
		gun.ammo=int(catalogue[gun_id].magazine);gun.ammo_rarity=quality
		gun.attachments={};gun.attachment_rarities={};gun.plugins=[]
		# Installed parts are part of the dropped gun, not a second generated reward.
		if elite or quality>=2:
			var attachments: Array = _kind_pool(["attachment"])
			for i in range(2 if elite else 1):
				var compatible: Array = []
				for id in attachments:
					var data: Dictionary = catalogue[id]
					var fits:bool=Catalog.attachment_tier(id)<2 and Catalog.compatible_attachment(gun,id)
					if fits and not gun.attachments.has(data.slot):compatible.append(id)
				if not compatible.is_empty():
					var part: String = _pick(compatible,rng)
					gun.attachments[catalogue[part].slot]=part
					gun.attachment_rarities[catalogue[part].slot]=quality
		var magazine: float = float(catalogue[gun_id].magazine)
		for part in gun.attachments.values():magazine*=float(catalogue[part].get("mods",{}).get("magazine",1.0))
		gun.ammo=roundi(magazine)
		result.append(gun)
		result.append({"id":str(catalogue[gun_id].ammo_type),"qty":rng.randi_range(180,240),"rarity":quality})
	elif kind=="boss" and map_id in ["hell","heaven"]:
		for barrel in range(2):
			var id:String=_pick(["mp5","p90","vector"],rng)
			var gun:Dictionary=_field_equipment(id,_equipment_level(tier_id,true,rng,map_id))
			gun.ammo=int(catalogue[id].magazine);gun.ammo_rarity=int(gun.rarity);gun.attachments={};gun.plugins=[]
			result.append(gun);result.append({"id":catalogue[id].ammo_type,"qty":240,"rarity":gun.rarity})
	elif kind in ["boss","brute"]:
		result.append(_field_equipment(_pick(_kind_pool(["melee"]),rng),level))
	elif rng.randf()<0.22:
		result.append(_field_equipment(_pick(_kind_pool(["melee"]),rng),level))
	if armed or kind in ["boss","brute"]:
		for slot in ["helmet","vest","legs","rig","backpack"]:
			var pool: Array = _kind_pool(["equipment"],slot)
			if not pool.is_empty():result.append(_field_equipment(_pick(pool,rng),_equipment_level(tier_id,elite,rng,map_id)))
	var medical: Array = _kind_pool(["medicine"])
	if not medical.is_empty():result.append({"id":_pick(medical,rng),"qty":rng.randi_range(1,2),"rarity":maxi(0,quality-1)})
	if kind=="boss":
		result.append({"id":"plugin_grid","qty":1,"rarity":4})
		result.append(boss_chip_entry({"normal":3,"confidential":4,"black":5,"despair":5,"no_return":5}.get(tier_id,3),rng))
		result.append_array(boss_bonus_loot(tier_id,rng))
		result.append_array(rainbow_collection_loot(map_id,tier_id,"boss",rng))
		if map_id in ["hell","heaven"]:
			var amount:Array={"black":[2,4],"despair":[4,7],"no_return":[7,10]}.get(tier_id,[2,4])
			result.append({"id":"protection_card","qty":rng.randi_range(amount[0],amount[1]),"rarity":5})
	for i in range(rng.randi_range(1,3)):
		var value: Array = _collection(map_id,maxi(quality-1,0),rng)
		if not value.is_empty():result.append({"id":value[0],"qty":value[1],"rarity":value[2]})
	enforce_enemy_loadout_limits({"kind":kind,"loadout":result},tier_id,map_id)
	return result

static func enforce_enemy_loadout_limits(enemy:Dictionary,tier_id:String,map_id:String="")->bool:
	# Applies to NPC inventory only; player-owned legacy items are never downgraded.
	var changed:bool=false
	var old_ammo:Dictionary={}
	if map_id in ["dam","lab","harbor"]:
		var pool:Array=human_weapon_pool(map_id)
		for entry in enemy.get("loadout",[]):
			if bool(entry.get("_container_player_item",false)):continue
			var definition:Dictionary=Catalog.items().get(str(entry.get("id","")),{})
			if definition.get("kind","")!="gun" or definition.get("weapon_category","")!="elite":continue
			var choice:int=absi((str(enemy.get("id",""))+":"+str(entry.get("uid",entry.id))).hash())%pool.size()
			var replacement:String=str(pool[choice]);old_ammo[str(definition.ammo_type)]=str(Catalog.items()[replacement].ammo_type)
			entry.id=replacement;entry.erase("weapon_skin")
			for slot in entry.get("attachments",{}).keys():
				if not Catalog.compatible_attachment(entry,str(entry.attachments[slot])):entry.attachments.erase(slot)
			entry.ammo=mini(int(entry.get("ammo",0)),int(Catalog.weapon_stats(entry).magazine));changed=true
		for entry in enemy.get("loadout",[]):
			if bool(entry.get("_container_player_item",false)):continue
			if old_ammo.has(str(entry.get("id",""))):entry.id=old_ammo[str(entry.id)]
	if tier_id!="normal" or enemy.get("kind","")=="boss":return changed
	for entry in enemy.get("loadout",[]):
		if bool(entry.get("_container_player_item",false)):continue
		if not Catalog.enhancement_eligible(entry):continue
		if Catalog.progression_level(entry)>19 or int(entry.get("rarity",0))>3:
			entry.upgrade=mini(19,Catalog.progression_level(entry));entry.rarity=Catalog.quality_for_level(entry.upgrade)
			entry.progression_version=1;entry.legacy_affix_slots=0
			if entry.get("affixes",[]) is Array:entry.affixes=entry.get("affixes",[]).slice(0,int(entry.upgrade/10))
			Catalog.normalize_enhancement(entry);changed=true
		if int(entry.get("ammo_rarity",0))>3:entry.ammo_rarity=3;changed=true
		for slot in entry.get("attachment_rarities",{}):
			if int(entry.attachment_rarities[slot])>3:entry.attachment_rarities[slot]=3;changed=true
	return changed

static func _equipment_level(tier_id:String,elite:bool,rng:RandomNumberGenerator,map_id:String="")->int:
	var quality:int=_weighted(quality_weights(tier_id),rng)
	if elite:quality=mini(5,quality+1)
	# Each weapon and each armor slot uses a separate roll, never a uniform outfit.
	return rng.randi_range(25,field_level_cap(map_id)) if quality>=5 else quality*5+rng.randi_range(0,4)

static func boss_chip_entry(tier:int,rng:RandomNumberGenerator)->Dictionary:
	var entry:Dictionary={"id":_pick(_kind_pool(["plugin"]),rng),"qty":1,"rarity":clampi(tier,0,6)}
	add_boss_chip_affix(entry,rng)
	return entry

static func add_boss_chip_affix(entry:Dictionary,_rng:RandomNumberGenerator)->void:
	Catalog.normalize_plugin(entry)

static func combat_profile(kind:String,tier:String)->Dictionary:
	var key:String=kind+":"+tier
	if _combat_cache.has(key):return _combat_cache[key]
	var index:int={"normal":0,"confidential":1,"black":2,"despair":3,"no_return":4}.get(tier,0)
	var elite:bool=kind=="elite"
	var boss:bool=kind=="boss"
	var health:Array=[1.0,1.20,1.65,1.8,2.0]
	if elite:health=[1.35,1.85,2.60,2.8,3.0]
	elif boss:health=[1.15,1.35,1.65,1.75,1.85]
	var result:Dictionary={
		"health_mult":float(health[index]),
		"damage_mult":float([1.0,1.10,1.25,1.45,1.65][index])*(1.20 if elite else (1.1 if boss else 1.0)),
		"aim_time":float(([0.30,0.21,0.13,0.11,0.09] if elite else [0.38,0.28,0.18,0.15,0.12])[index]),
		"shot_cooldown":float(([0.20,0.14,0.10,0.09,0.08] if elite else [0.38,0.26,0.18,0.14,0.11])[index]),
		"projectile_speed":float([640,800,1120,1200,1280][index])*(1.05 if elite else 1.0),
		"accuracy_spread":float([0.055,0.026,0.008,0.006,0.004][index])*(0.6 if elite else 1.0),
		"reload_time":float([2.2,1.8,1.4,1.25,1.1][index])*(0.85 if elite else 1.0),
		"movement_mult":float([1.0,1.0,1.18,1.28,1.38][index]),"tracking":0.28 if index>=3 else (0.24 if index==2 else 0.16),
		"boss_cooldown_mult":float([1.0,1.0,1.0,0.78,0.58][index])
	}

	result.make_read_only();_combat_cache[key]=result
	return result
