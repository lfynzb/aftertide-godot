class_name RaidCatalog
extends RefCounted

const Economy=preload("res://scripts/economy.gd")
const Catalog = preload("res://scripts/catalog.gd")
const ContainerRelics = preload("res://scripts/container_relics.gd")
const ContainerArt = preload("res://scripts/raid_container_art.gd")
const CommonLoot=preload("res://scripts/common_collectibles.gd")
const CarLoot=preload("res://scripts/car_collectibles.gd")
const OperatorProgression=preload("res://scripts/operator_progression.gd")
const TALENT_MATERIAL_RULES := 1
const RAINBOW_DROP_MULTIPLIER := 2.0
const RAINBOW_AMMO_DROP_MULTIPLIER := 1.65
const NUMBERED_COLLECTIBLE_WEIGHTS := [1.0,1.65,2.25,2.95,4.0,5.75]
const PREVIOUS_COLLECTIBLE_WEIGHTS := [1.0,1.0,1.0,1.0,4.0,5.75]
const SHARED_LIMITED_RED := ["stellar_heart","stellar_tear"]
# The ratios also keep per-source rates increasing on the smaller early routes.
const RAINBOW_CLEAR_MAP_SCALE := {
	"dam":0.22, "lab":0.40, "harbor":0.65, "hell":0.82, "heaven":1.0
}
const GOLD_LOOT_RETENTION := 0.85
const MELEE_CHIP_WEIGHT := 0.50
const RED_CHIP_RETENTION := 0.80
const STANDARD_INFECTED_HEALTH := 3.5
const INFECTED_HEALTH := 5.0
# High-value safes, landmarks, chip cabinets, and bosses in the current raid layouts.
const RARE_LOOT_ROUTE_COUNTS := {
	"dam":Vector4i(5,3,3,1), "lab":Vector4i(6,3,3,2), "harbor":Vector4i(7,3,3,3),
	"hell":Vector4i(6,3,6,4), "heaven":Vector4i(7,3,7,5),
}
# Ammunition crates, weapon crates, and bosses in the same layouts.
const RARE_SUPPLY_ROUTE_COUNTS := {
	"dam":Vector3i(2,2,1), "lab":Vector3i(3,3,2), "harbor":Vector3i(5,5,3),
	"hell":Vector3i(5,5,4), "heaven":Vector3i(5,5,5),
}
const WEAPON_CRATE_KINDS := ["weapons","weapon","police","armory"]
const COMMON_INFECTED := ["zombie","runner","crawler","gunner","elite"]
const EARLY_INFECTED_KEEP := {
	"normal":{"spitter":0.42,"brute":0.16},
	"confidential":{"spitter":0.68,"brute":0.56,"stalker":0.50,"screamer":0.44,"volatile":0.40,"flamer":0.38},
}
static var _loot_catalog: Dictionary = {}
static var _collectible_catalog: Dictionary = {}
static var _rare_medicine_pool: Dictionary = {}
static var _container_relic_rates: Dictionary = {}
static var _map_catalog: Dictionary = {}
static var _tier_cache:Dictionary={}
static var _combat_cache:Dictionary={}
static var _biological_tempo_cache:Dictionary={}

static func biological_health_multiplier(kind:String,tier_id:String="")->float:
	if kind=="boss":return 10.0
	if is_human(kind):return 1.0
	return STANDARD_INFECTED_HEALTH if tier_id=="normal" else INFECTED_HEALTH

static func biological_tempo(tier_id:String)->Dictionary:
	if _biological_tempo_cache.has(tier_id):return _biological_tempo_cache[tier_id]
	var previous:Dictionary={"black":{"move":1.10,"cooldown":0.94,"windup":0.94},"despair":{"move":1.18,"cooldown":0.88,"windup":0.88},"no_return":{"move":1.26,"cooldown":0.82,"windup":0.82}}.get(tier_id,{"move":1.0,"cooldown":1.0,"windup":1.0})
	# Faster biological skills, with separate unchanged Boss timing and cue floors.
	var result:Dictionary={"move":previous.move,"cooldown":float(previous.cooldown)*(0.70 if tier_id in ["despair","no_return"] else 0.75),"windup":float(previous.windup)*0.80,"boss_cooldown":previous.cooldown,"boss_windup":previous.windup}
	result.make_read_only();_biological_tempo_cache[tier_id]=result
	return result

static func fire_zombie_chance(map_id:String,tier_id:String)->float:
	var chance:float={"normal":0.04,"confidential":0.07,"black":0.11,"despair":0.15,"no_return":0.19}.get(tier_id,0.04)
	return minf(0.26,chance+(0.06 if map_id=="hell" else 0.02 if map_id=="heaven" else 0.0))

static func early_infected_kind(kind: String,tier_id: String,spawn_seed: String) -> String:
	if not EARLY_INFECTED_KEEP.has(tier_id) or kind in COMMON_INFECTED:return kind
	var roll := (absi((spawn_seed+":infected").hash())%10000)/10000.0
	if roll<float(EARLY_INFECTED_KEEP[tier_id].get(kind,0.0)):return kind
	var ordinary := absi((spawn_seed+":ordinary").hash())%10
	return "zombie" if ordinary<7 else "runner" if ordinary<9 else "crawler"

static func supports_boss_rebirth(kind: String,variant: String,tier_id: String) -> bool:
	return kind=="boss" and variant in ["satan","michael"] and tier_id=="no_return"

static func ensure_boss_red_collectible(contents: Array,map_id: String,seed_value: int) -> void:
	for item: Dictionary in contents:
		if int(item.get("rarity",0))!=5:continue
		var definition: Dictionary=_catalogue().get(str(item.get("id","")),{})
		if definition.get("kind","")=="collectible" and not definition.get("car_model",false):return
	var map_reds := limited_red_collectible_pool(map_id)
	if map_reds.is_empty():return
	var random := RandomNumberGenerator.new()
	random.seed=seed_value
	var eligible:=map_reds+Catalog.COMMON_RED_COLLECTIBLES.keys()
	contents.append({"id":_pick(eligible,random),"qty":1,"rarity":5})

static func loot_retention(map_id:String)->float:
	return float({"dam":0.60,"lab":0.72,"harbor":0.83,"hell":0.92,"heaven":0.97}.get(map_id,1.0))

static func loot_depth_modifiers(tier_id: String, depth: int) -> Dictionary:
	var level := mini(5,no_return_depth(tier_id,depth))
	return {"secure":1.5 if level>=1 else 1.0,
		"red":2.0 if level>=2 else 1.0,
		"rainbow_chip":[1.0,1.0,1.0,2.0,4.0,5.0][level],
		"rainbow_collectible":NUMBERED_COLLECTIBLE_WEIGHTS[level]}

static func red_item_bonus(tier_id: String,depth: int) -> float:
	return float(no_return_depth(tier_id,depth))*.01

static func red_collectible_chance(map_id: String,tier_id: String,depth: int=0,source: String="secure") -> float:
	var bonus:=red_item_bonus(tier_id,depth)
	if source=="boss":return bonus
	var scale:=loot_depth_modifiers(tier_id,depth)
	var source_multiplier:=1.75 if source=="signature" else float(scale.secure)
	var retention:=loot_retention(map_id)
	var base:=float(tier_profile(tier_id).red_chance)*float(scale.red)*source_multiplier*retention
	return minf(retention,base+bonus)

static func limited_red_collectible_pool(map_id: String) -> Array:
	var regional_ids: Array=maps().get(map_id,{}).get("red_ids",[])
	return regional_ids+SHARED_LIMITED_RED if not regional_ids.is_empty() else []

static func final_boss_red_pool_rates(map_id: String,tier_id: String,depth: int=0) -> Vector2:
	var limited := red_collectible_chance(map_id,tier_id,depth,"boss")
	var common := float(common_red_collectible_rule(map_id,tier_id,depth,"boss").chance)
	var variant := "satan" if map_id=="hell" else "michael" if map_id=="heaven" else ""
	if not supports_boss_rebirth("boss",variant,tier_id):return Vector2(limited,common)
	var limited_count := limited_red_collectible_pool(map_id).size()
	var common_count := Catalog.COMMON_RED_COLLECTIBLES.size()
	var fallback := (1.0-limited)*(1.0-common)/float(limited_count+common_count)
	return Vector2(limited+fallback*limited_count,common+fallback*common_count)

static func secure_case_core_drop_rate(map_id: String,tier_id: String,depth: int=0) -> float:
	var regional_ids: Array=maps().get(map_id,{}).get("red_ids",[])
	if regional_ids.is_empty():return 0.0
	var scale:=loot_depth_modifiers(tier_id,depth)
	var base: float={"normal":0.00005,"confidential":0.0006,"black":0.0025,"despair":0.004,"no_return":0.006}.get(tier_id,0.00005)
	var chance:=base*float(scale.red)*float(scale.secure)*loot_retention(map_id)+red_item_bonus(tier_id,depth)
	var original_regional_item:=red_collectible_chance(map_id,tier_id,depth)/regional_ids.size()
	return minf(1.0,2.0*minf(chance,original_regional_item*.90))

static func _rare_loot_other_source_count(route:Vector4i,source_group:String)->int:
	match source_group:
		"collectible":return route.y+route.w
		"chip":return route.y+route.z+route.w
		_:return route.y

static func _rare_clear_bonus(tier_id: String,depth: int) -> float:
	return float(maxi(0,no_return_depth(tier_id,depth)-5))*0.015

static func rainbow_route_depth_bonus(map_id: String,tier_id: String,depth: int) -> float:
	return _rare_clear_bonus(tier_id,depth)*float(RAINBOW_CLEAR_MAP_SCALE.get(map_id,1.0))

static func field_rainbow_affix_bonus(tier_id: String,depth: int) -> float:
	return _rare_clear_bonus(tier_id,depth)*100.0

static func _calibrate_rare_source_rates(rates: Vector2,counts: Vector2i,reference_counts: Vector2i,extra_chance: float,map_scale: float) -> Vector2:
	if counts==Vector2i.ZERO or rates.is_zero_approx():return rates
	if extra_chance<=0.0 and counts==reference_counts and map_scale==1.0:return rates
	var miss_logs:=Vector2(log(1.0-rates.x),log(1.0-rates.y))
	var reference_miss:=exp(Vector2(reference_counts).dot(miss_logs))
	var target_hit:=(1.0-reference_miss+extra_chance)*map_scale
	var target_miss:=maxf(0.000001,1.0-target_hit)
	# Keep the source weighting while scaling the reference full-clear hit chance by map.
	var weight:=log(target_miss)/Vector2(counts).dot(miss_logs)
	return Vector2(1.0-pow(1.0-rates.x,weight),1.0-pow(1.0-rates.y,weight))

static func _numbered_rare_rates(map_id: String,rates: Vector2,source_group: String,extra_chance: float) -> Vector2:
	var route:Vector4i=RARE_LOOT_ROUTE_COUNTS.get(map_id,Vector4i.ZERO)
	var reference:Vector4i=RARE_LOOT_ROUTE_COUNTS.heaven
	var counts:=Vector2i(route.x,_rare_loot_other_source_count(route,source_group))
	var reference_counts:=Vector2i(reference.x,_rare_loot_other_source_count(reference,source_group))
	return _calibrate_rare_source_rates(rates,counts,reference_counts,extra_chance,RAINBOW_CLEAR_MAP_SCALE.get(map_id,1.0))

static func map_loot_profile(map_id:String,tier_id:String,depth: int=0)->Dictionary:
	var factor:float=loot_retention(map_id)
	var limited_count:=limited_red_collectible_pool(map_id).size()
	var chip := rainbow_chip_drop_rates(map_id,tier_id,depth)
	return {"retention":factor,
		"red_chance":red_collectible_chance(map_id,tier_id,depth),
		"limited_red_each":red_collectible_chance(map_id,tier_id,depth)/maxi(limited_count,1),
		"rainbow_secure":rainbow_collectible_drop_chance(map_id,tier_id,"secure",depth),
		"rainbow_signature":rainbow_collectible_drop_chance(map_id,tier_id,"signature",depth),
		"rainbow_boss":rainbow_collectible_drop_chance(map_id,tier_id,"boss",depth),
		"rainbow_chip":chip.y,"rainbow_chip_secure":chip.x}

static func human_weapon_pool(map_id:String)->Array:
	return {"dam":["glock17","m1911","p226","usp45","mp5","mp5","ump45","remington870","ksg","sks","akm"],"lab":["mp5","ump45","p226","usp45","ksg","remington870","mp5","m4a1","g36c","aug"],"harbor":["ump45","mp5","ksg","ksg","remington870","usp45","p226","akm","svd","mosin"],"hell":["akm","m249","saiga12","scar_h","ump45","ksg","p90","vector"],"heaven":["awm","barrett_m82","aug","p90","g36c","m24","vector","scar_h"]}.get(map_id,["mp5","ump45","ksg","m4a1"])

static func _retain_generated_loot(generated:Array,map_id:String,random_state:int)->Array:
	var retained:Array=[];var probability:float=loot_retention(map_id)
	# Separate deterministic stream: no changes to the gameplay generator's RNG state.
	var filter_rng:=RandomNumberGenerator.new();filter_rng.seed=absi(random_state)^320319
	for item in generated:
		if filter_rng.randf()<probability:retained.append(item)
	return retained

static func roll_loot(base_items:Array,loot_kind:String,map_id:String,tier_id:String,rng:RandomNumberGenerator,depth: int=0,night:bool=false,appearance:String="")->Array:
	var generated:Array=_roll_loot_original(base_items,loot_kind,map_id,tier_id,rng,depth,night)
	var retained:Array=_retain_generated_loot(generated,map_id,rng.state)
	for id: String in _common_red_loot(loot_kind,map_id,tier_id,depth,rng.state):
		retained.append([id,1,5])
	retained=_adjust_red_chips41(retained,rng.state)
	retained.append_array(_extra_attachments41(loot_kind,map_id,tier_id,rng.state,depth))
	if loot_kind in WEAPON_CRATE_KINDS:
		retained.append_array(rainbow_attachment_loot(map_id,tier_id,"weapon",rng.state,depth))
	retained.append_array(_rare_medicine_loot(loot_kind,map_id,tier_id,rng.state,depth))
	if loot_kind in ["ammo","ammunition"]:
		retained.append_array(rainbow_ammo_loot(map_id,tier_id,"ammo",rng.state,depth))
	if loot_kind in ["signature","secure"]:
		var attribute := special_attribute_material(map_id,rng.state,tier_id,depth,loot_kind)
		if not attribute.is_empty():retained.append(attribute)
	if loot_kind=="signature":
		# The landmark uses one separate roll, with retention applied inside it.
		var special_rng := RandomNumberGenerator.new()
		special_rng.seed=absi(rng.state)^absi((map_id+":signature_rainbow").hash())
		for entry in rainbow_collection_loot(map_id,tier_id,"signature",special_rng,depth,night):
			retained.append([entry.id,1,6])
	retained=_trim_gold_loot(retained,map_id,tier_id,rng.state)
	_append_car_loot(retained,map_id,tier_id,loot_kind,rng.state,depth)
	_append_elemental_core(retained,map_id,tier_id,loot_kind,rng.state,depth,night)
	if ContainerArt.COMMON_SPRITES.has(loot_kind) and ContainerRelics.ORDINARY_COUNTS.has(map_id):
		var model:=ContainerArt.sprite_index({"type":"crate","loot_kind":loot_kind,"appearance":appearance},map_id)
		if ContainerRelics.MODELS.has(model):
			var pick:=RandomNumberGenerator.new()
			pick.seed=rng.state^hash("source-collection:"+loot_kind+":"+appearance)
			var relic:=ContainerRelics.item_for_roll(model,container_relic_rates(map_id,tier_id,depth),pick.randf())
			if not relic.is_empty():retained.append(relic)
	return ensure_container_basics(retained,loot_kind,map_id,tier_id,rng.state)

static func elemental_core_drop_chance(map_id: String,tier_id: String,source: String,depth: int=0) -> float:
	if tier_id!="no_return" or source not in ["secure","signature","boss"] or not maps().has(map_id):return 0.0
	var baseline:=rainbow_collection_drop_rates(map_id,tier_id,depth,true)
	return minf(1.0,2.0*(baseline.x if source=="secure" else baseline.y))

static func _append_elemental_core(entries: Array,map_id: String,tier: String,source: String,seed_value: int,depth: int,night: bool) -> void:
	var core := Catalog.Elemental.drop(seed_value,map_id+":"+source,elemental_core_drop_chance(map_id,tier,source,depth),night)
	if not core.is_empty():entries.append(core)

static func rainbow_car_drop_chance(map_id: String,tier_id: String,source: String,depth: int=0) -> float:
	if source not in ["secure","boss"] or not maps().has(map_id):return 0.0
	var baseline:=rainbow_collection_drop_rates(map_id,tier_id,depth,true)
	return minf(1.0,10.0*CarLoot.FORMER_RAINBOW_POOL_SHARE*(baseline.x if source=="secure" else baseline.y))

static func _append_car_loot(entries: Array,map_id: String,tier_id: String,source: String,seed_value: int,depth: int) -> void:
	if source not in ["secure","signature","boss"] or not maps().has(map_id):return
	var entry:=CarLoot.roll(tier_id,source,map_id,no_return_depth(tier_id,depth),seed_value)
	if not entry.is_empty():entries.append(entry)
	var rainbow:=CarLoot.roll_rainbow(rainbow_car_drop_chance(map_id,tier_id,source,depth),map_id,source,seed_value)
	if not rainbow.is_empty():entries.append(rainbow)

static func common_red_collectible_rule(map_id: String,tier_id: String,depth: int=0,source: String="secure") -> Dictionary:
	var limited_count:=limited_red_collectible_pool(map_id).size()
	if limited_count==0 or source not in ["secure","signature","boss"]:
		return {"chance":0.0,"distinct_items":0}
	var regional:=red_collectible_chance(map_id,tier_id,depth,source)
	var common_count:=Catalog.COMMON_RED_COLLECTIBLES.size()
	# Match the per-item limited chance even when the common pool is wider.
	var distinct_items:=ceili(float(common_count)/limited_count)
	var edge:=minf(.02,regional*.10) if source!="boss" else 0.0
	var chance:=regional+(edge*.60 if source=="secure" else edge)
	return {"chance":chance,"distinct_items":distinct_items}

static func _common_red_loot(loot_kind: String,map_id: String,tier_id: String,depth: int,seed_value: int) -> Array[String]:
	var rule:=common_red_collectible_rule(map_id,tier_id,depth,loot_kind)
	if float(rule.chance)<=0.0:return []
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value^absi((map_id+":"+loot_kind+":common_red").hash())
	if rng.randf()>=float(rule.chance):return []
	var candidates:=Catalog.COMMON_RED_COLLECTIBLES.keys()
	var result: Array[String]=[]
	for index in range(int(rule.distinct_items)):
		var id:=_pick(candidates,rng)
		candidates.erase(id)
		result.append(id)
	return result

static func attribute_material_drop_rates(map_id: String,tier_id: String,depth: int=0) -> Vector3:
	if not RARE_LOOT_ROUTE_COUNTS.has(map_id):return Vector3.ZERO
	var level:=no_return_depth(tier_id,depth)
	var base: float={"normal":.020,"confidential":.024,"black":.028,"despair":.031,"no_return":.034}.get(tier_id,.020)
	var landmark:=base+(.002+float(level)*.004 if level>0 else 0.0)
	var rates:=Vector3(landmark*.5 if level>0 else 0.0,landmark,landmark*1.35)
	var route:Vector4i=RARE_LOOT_ROUTE_COUNTS[map_id]
	var heaven:Vector4i=RARE_LOOT_ROUTE_COUNTS.heaven
	if route.x==heaven.x and route.y==heaven.y and route.w==heaven.w:return rates
	# Equalize the chance of at least one material across routes with different source counts.
	var log_miss:=Vector3(log(1.0-rates.x),log(1.0-rates.y),log(1.0-rates.z))
	var scale:=Vector3(heaven.x,heaven.y,heaven.w).dot(log_miss)/Vector3(route.x,route.y,route.w).dot(log_miss)
	return Vector3(1.0-pow(1.0-rates.x,scale),1.0-pow(1.0-rates.y,scale),1.0-pow(1.0-rates.z,scale))

static func attribute_material_id(map_id: String) -> String:
	return OperatorProgression.STAT_MATERIALS.get(OperatorProgression.MAP_OPERATORS.get(map_id,""),"")

static func special_attribute_material(map_id: String,seed_value: int,tier_id: String="",depth: int=0,source: String="signature") -> Dictionary:
	var id := attribute_material_id(map_id)
	if id.is_empty() or source not in ["secure","signature","boss"]:return {}
	var rates:=attribute_material_drop_rates(map_id,tier_id,depth)
	var chance:=rates.x if source=="secure" else rates.y if source=="signature" else rates.z
	if chance<=0.0:return {}
	var random := RandomNumberGenerator.new()
	random.seed=seed_value^("attribute_material:"+map_id+":"+source).hash()
	if random.randf()>=chance:return {}
	return {"id":id,"qty":1,"rarity":int(_catalogue()[id].rarity)}

static func rare_medicine_drop_rates(loot_kind: String,map_id: String,tier_id: String,depth: int=0) -> Dictionary:
	if loot_kind not in ["medical","medicine","secure","signature"] or not maps().has(map_id):
		return {"gold":0.0,"red":0.0,"rainbow":0.0}
	var base_rates: Vector2 = {
		"normal":Vector2(0.012,0.0005),
		"confidential":Vector2(0.024,0.0012),
		"black":Vector2(0.038,0.0025),
		"despair":Vector2(0.052,0.0055),
		"no_return":Vector2(0.07,0.0095),
	}.get(tier_id,Vector2.ZERO)
	var scale := loot_retention(map_id) * float({"secure":1.8,"signature":2.4}.get(loot_kind,1.0))
	if loot_kind=="secure":scale*=float(loot_depth_modifiers(tier_id,depth).secure)
	var gold := GOLD_LOOT_RETENTION if _reduced_gold_tier(tier_id) else 1.0
	var red := base_rates.y*scale+red_item_bonus(tier_id,depth)
	return {"gold":base_rates.x*scale*gold,"red":red,"rainbow":red*.07}

static func _rare_medicine_loot(loot_kind: String,map_id: String,tier_id: String,seed_value: int,depth: int=0) -> Array:
	var rates := rare_medicine_drop_rates(loot_kind,map_id,tier_id,depth)
	if rates.gold<=0.0 and rates.red<=0.0:
		return []
	# Extra roll uses its own stream so safes keep their original collectible and chip rolls.
	var random := RandomNumberGenerator.new()
	random.seed = absi(seed_value)^absi((map_id+":"+loot_kind+":rare_medicine").hash())
	var roll := random.randf()
	if roll>=rates.gold+rates.red+rates.rainbow:
		return []
	var rarity := 5 if roll<rates.red else 4 if roll<rates.red+rates.gold else 6
	if _rare_medicine_pool.is_empty():
		_rare_medicine_pool = {4:[],5:[],6:[]}
		var catalogue := _catalogue()
		for id in catalogue:
			var definition: Dictionary = catalogue[id]
			var quality := int(definition.get("rarity",0))
			if definition.kind=="medicine" and definition.get("medicine_loot_only",false) and _rare_medicine_pool.has(quality):
				_rare_medicine_pool[quality].append(id)
	var pool: Array = _rare_medicine_pool[rarity]
	return [[_pick(pool,random),1,rarity]] if not pool.is_empty() else []

static func _adjust_red_chips41(entries:Array,seed_value:int,red_retention: float=RED_CHIP_RETENTION)->Array:
	# Independent stream leaves the existing rare collectible/rainbow rolls intact.
	var random:=RandomNumberGenerator.new();random.seed=absi(seed_value)^410541
	var result:Array=entries.duplicate(true)
	for entry in result:
		var id:String=str(entry.get("id","")) if entry is Dictionary else str(entry[0])
		var quality:int=int(entry.get("rarity",0)) if entry is Dictionary else int(entry[2]) if entry.size()>2 else 0
		if Catalog.items().get(id,{}).get("kind","")!="plugin" or quality!=5:continue
		if random.randf()>=1.0-red_retention:continue
		if entry is Array:entry[2]=4
		else:
			entry.rarity=4
			if entry.has("plugin_affixes"):entry.plugin_affixes=entry.plugin_affixes.slice(0,5)
			entry.plugin_legacy_slots=mini(5,int(entry.get("plugin_legacy_slots",0)))
			Catalog.normalize_plugin(entry)
	return result

static func _extra_attachments41(loot_kind:String,map_id:String,tier_id:String,seed_value:int,depth: int=0)->Array:
	if map_id not in ["dam","lab","harbor","hell","heaven"]:return []
	if loot_kind in ["enemy","corpse","drop","player","training"]:return []
	var weapons:bool=loot_kind in ["weapons","weapon","police","armory"]
	var probability:float=0.75 if weapons else 0.38 if loot_kind in ["tools","gear","armor","equipment","signature"] else 0.28 if loot_kind in ["tech","electronics","secure"] else 0.08
	var random:=RandomNumberGenerator.new();random.seed=absi(seed_value)^absi((map_id+":"+loot_kind+":attachments41").hash())
	var item_chance:=probability*loot_retention(map_id)
	if random.randf()>=item_chance:return []
	var top_chance:=_red_attachment_chance(tier_id,depth,item_chance)
	var top:bool=weapons and random.randf()<top_chance
	var pool:Array=_kind_pool(["attachment"]).filter(func(id):return (Catalog.attachment_tier(id)==2) if top else (Catalog.attachment_tier(id)<2))
	if pool.is_empty():return []
	var part := _pick(pool,random)
	return [[part,1,Catalog.attachment_rarity(part)]]

static func basic_loot_minimum(loot_kind:String)->int:
	if loot_kind in ["enemy","corpse","drop","player","training"]:return 0
	if loot_kind=="signature":return 3
	return 2 if loot_kind in ["secure","office","documents","archive"] else 1

static func basic_loot_weights(map_id:String,tier_id:String)->Array:
	var weights:Array={"normal":[0.70,0.24,0.055,0.005],"confidential":[0.43,0.40,0.15,0.02],"black":[0.24,0.40,0.30,0.06],"despair":[0.12,0.35,0.40,0.13],"no_return":[0.08,0.24,0.45,0.23]}.get(tier_id,[0.70,0.24,0.055,0.005]).duplicate()
	var factor:float=loot_retention(map_id)
	weights[0]+=(float(weights[2])+float(weights[3]))*(1.0-factor)
	weights[2]*=factor;weights[3]*=factor
	return weights

static func ensure_container_basics(items:Array,loot_kind:String,map_id:String,tier_id:String,seed_value:int)->Array:
	var result:Array=items.duplicate(true)
	if map_id not in ["dam","lab","harbor","hell","heaven"]:return result
	var target:int=basic_loot_minimum(loot_kind)
	if target==0:return result
	var high_tier:=tier_id=="no_return"
	if high_tier:target=maxi(1,target-1)
	var basic_count:int=0
	for entry in items:
		var id:String=str(entry.get("id","")) if entry is Dictionary else str(entry[0]) if entry is Array and entry.size()>=2 else ""
		var data:Dictionary=Catalog.items().get(id,{})
		var quality:int=int(entry.get("rarity",data.get("rarity",0))) if entry is Dictionary else int(entry[2]) if entry is Array and entry.size()>2 else int(data.get("rarity",0))
		if high_tier and not data.is_empty():
			basic_count+=1
		elif data.get("kind","")=="collectible" and quality in [0,1,2,3]:
			basic_count+=1
	var random:=RandomNumberGenerator.new();random.seed=absi(seed_value)^absi((map_id+":"+loot_kind+":"+tier_id).hash())^330033
	while basic_count<target:
		var quality:int=_weighted(basic_loot_weights(map_id,tier_id),random)
		var pool:Array=CommonLoot.pool(map_id,loot_kind,quality)
		if pool.is_empty():break
		result.append([_pick(pool,random),1,quality]);basic_count+=1
	return result

static func biological_loot(kind:String,map_id:String,tier_id:String,rng:RandomNumberGenerator,depth: int=0,night:bool=false)->Array:
	var generated:Array=_biological_loot_original(kind,map_id,tier_id,rng,depth,night)
	var red_chip_retention:=RED_CHIP_RETENTION
	if kind=="boss":red_chip_retention=minf(1.0,red_chip_retention+red_item_bonus(tier_id,depth)/loot_retention(map_id))
	var result:Array=_adjust_red_chips41(_retain_generated_loot(generated,map_id,rng.state),rng.state,red_chip_retention)
	if kind=="boss":
		var red_chance:=red_collectible_chance(map_id,tier_id,depth,"boss")
		if red_chance>0.0:
			var red_rng:=RandomNumberGenerator.new()
			red_rng.seed=rng.state^absi((map_id+":boss_red").hash())
			var map_reds := limited_red_collectible_pool(map_id)
			if not map_reds.is_empty() and red_rng.randf()<red_chance:
				result.append({"id":_pick(map_reds,red_rng),"qty":1,"rarity":5})
		for id: String in _common_red_loot("boss",map_id,tier_id,depth,rng.state):
			result.append({"id":id,"qty":1,"rarity":5})
		result.append_array(rainbow_ammo_loot(map_id,tier_id,"boss",rng.state,depth))
		result.append_array(rainbow_attachment_loot(map_id,tier_id,"boss",rng.state,depth))
		result.append_array(secure_case_core_loot(map_id,tier_id,rng.state,depth))
		var attribute:=special_attribute_material(map_id,rng.state,tier_id,depth,"boss")
		if not attribute.is_empty():result.append(attribute)
	result=_trim_gold_loot(result,map_id,tier_id,rng.state)
	if kind=="boss":_append_car_loot(result,map_id,tier_id,"boss",rng.state,depth)
	return result

static func secure_case_core_loot(map_id: String,tier_id: String,seed_value: int,depth: int=0) -> Array:
	if not maps().has(map_id):return []
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value^absi((map_id+":secure_case_core").hash())
	var chance:=secure_case_core_drop_rate(map_id,tier_id,depth)
	if rng.randf()>=chance:return []
	return [{"id":"secure_case_core","qty":1,"rarity":5}]

static func _rainbow_supply_rates(map_id: String,tier_id: String,depth: int,attachments: bool) -> Vector2:
	var chance := float({"normal":0.0005,"confidential":0.00075,"black":0.001,"despair":0.0015,"no_return":0.002}.get(tier_id,0.0))
	# Raise ammunition's baseline before applying the existing numbered clear bonus.
	if not attachments:chance*=RAINBOW_AMMO_DROP_MULTIPLIER
	var rates:=Vector2(chance,chance*2.0)
	if no_return_depth(tier_id,depth)==0:return rates
	var route:Vector3i=RARE_SUPPLY_ROUTE_COUNTS.get(map_id,Vector3i.ZERO)
	var reference:Vector3i=RARE_SUPPLY_ROUTE_COUNTS.heaven
	var counts:=Vector2i(route.y if attachments else route.x,route.z)
	var reference_counts:=Vector2i(reference.y if attachments else reference.x,reference.z)
	return _calibrate_rare_source_rates(rates,counts,reference_counts,_rare_clear_bonus(tier_id,depth),RAINBOW_CLEAR_MAP_SCALE.get(map_id,1.0))

static func rainbow_ammo_rates(map_id: String,tier_id: String,depth: int=0) -> Vector2:
	return _rainbow_supply_rates(map_id,tier_id,depth,false)

static func rainbow_attachment_rates(map_id: String,tier_id: String,depth: int=0) -> Vector2:
	return _rainbow_supply_rates(map_id,tier_id,depth,true)

static func rainbow_ammo_loot(map_id: String,tier_id: String,source: String,seed_value: int,depth: int=0) -> Array:
	if not maps().has(map_id) or source not in ["ammo","boss"]:return []
	var rates:=rainbow_ammo_rates(map_id,tier_id,depth)
	var random := RandomNumberGenerator.new()
	random.seed=seed_value^absi(("rainbow_ammo:"+map_id+":"+source).hash())
	var boss := source=="boss"
	if random.randf()>=(rates.y if boss else rates.x):return []
	return [{"id":_pick(_kind_pool(["ammo"]),random),"qty":random.randi_range(8,18) if boss else random.randi_range(4,10),"rarity":Catalog.RAINBOW_AMMO_TIER}]

static func rainbow_attachment_loot(map_id: String,tier_id: String,source: String,seed_value: int,depth: int=0) -> Array:
	if not maps().has(map_id) or source not in ["weapon","boss"]:return []
	var rates:=rainbow_attachment_rates(map_id,tier_id,depth)
	var random:=RandomNumberGenerator.new()
	random.seed=seed_value^absi(("prism_attachment:"+map_id+":"+source).hash())
	if random.randf()>=(rates.y if source=="boss" else rates.x):return []
	return [{"id":_pick(Catalog.PRISM_ATTACHMENTS.values(),random),"qty":1,"rarity":6}]

static func _reduced_gold_tier(tier_id: String) -> bool:
	return tier_id in ["black","despair","no_return"]

static func _trim_gold_loot(entries: Array, map_id: String, tier_id: String, seed_value: int) -> Array:
	if not _reduced_gold_tier(tier_id) or not maps().has(map_id):return entries
	var random := RandomNumberGenerator.new()
	random.seed=seed_value^0x620F41
	for index in range(entries.size()):
		var item = entries[index]
		if item is Array and item.size()<3:continue
		var id:=str(item.get("id","")) if item is Dictionary else str(item[0])
		var definition: Dictionary = _catalogue().get(id,{})
		var quality:=int(item.get("rarity",0)) if item is Dictionary else int(item[2])
		if quality!=4 or definition.get("kind","") in ["medicine","talent_material","attachment"]:continue
		if random.randf()<GOLD_LOOT_RETENTION:continue
		if definition.get("kind","")=="collectible":
			var replacement:=_collection(map_id,3,random)
			if not replacement.is_empty():
				if item is Dictionary:
					item.id=replacement[0]
					item.rarity=int(replacement[2])
				else:
					replacement[1]=item[1]
					entries[index]=replacement
			continue
		if item is Array:
			item[2]=3
			if item.size()>3 and Catalog.enhancement_eligible({"id":id}):
				item[3]=clampi(int(item[3])-5,15,19)
		else:
			item.rarity=3
			if Catalog.enhancement_eligible(item):
				item.upgrade=clampi(int(item.get("upgrade",20))-5,15,19)
				if int(item.get("ammo_rarity",0))==4:item.ammo_rarity=3
				Catalog.normalize_enhancement(item)
			elif definition.get("kind","")=="plugin":
				item.plugin_legacy_slots=mini(4,int(item.get("plugin_legacy_slots",0)))
				Catalog.normalize_plugin(item)
	return entries

static func maps() -> Dictionary:
	if not _map_catalog.is_empty():return _map_catalog
	_map_catalog = {
		"dam":{"name":"潮汐水坝","description":"沿水库外圈搜集补给，穿越泵房与宿舍，进入重兵守卫的坝体控制中心。","pressure":1.0,"damage_pressure":1.0,"gunner_ratio":0.12,"spitter_ratio":0.08,"red_ids":["dam_tidal_seal","dam_deep_compass","dam_abyss_crown"]},
		"lab":{"name":"灰塔研究所","description":"在温室、隔离病区与实验室之间穿行；污染池和吐酸感染者封锁通道。","pressure":1.16,"damage_pressure":1.09,"gunner_ratio":0.18,"spitter_ratio":0.28,"red_ids":["lab_zero_dish","lab_eternal_sprout","lab_meteor_prism"]},
		"hell":{"name":"地狱·炼狱禁区","description":"熔翼恶魔穿行焦土，撒旦以扇形熔波与锁定火柱守卫焚炉。四位统领各占领地，预警之间仍有可穿越的空隙。","pressure":1.72,"damage_pressure":1.32,"gunner_ratio":0.23,"spitter_ratio":0.13,"red_ids":["hell_emberseal","hell_blackheart"]},
		"heaven":{"name":"天堂·天穹圣域","description":"光翼天使巡守高塔，米迦勒施放交叉光波与裁决之环。五位首领封锁圣域，绿圈和光路之间提供躲避空间。","pressure":2.08,"damage_pressure":1.45,"gunner_ratio":0.30,"spitter_ratio":0.12,"red_ids":["heaven_sunshard","heaven_angelring"]},
		"harbor":{"name":"赤港货运区","description":"利用集装箱侧路避开长视距火力，深入海关、车场和货轮泊位争夺珍品。","pressure":1.34,"damage_pressure":1.18,"gunner_ratio":0.32,"spitter_ratio":0.10,"red_ids":["harbor_gold_seal","harbor_lost_clock","harbor_crimson_heart"]}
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
		if int(data.rarity)==5 and not data.get("night_only",false) and _map_catalog.has(str(data.zone)) and id not in _map_catalog[data.zone].red_ids:
			_map_catalog[data.zone].red_ids.append(id)
	return _map_catalog

static func available_tiers(map_id:String)->Array:
	return ["black","despair","no_return"] if map_id in ["hell","heaven"] else ["normal","confidential","black","despair","no_return"]

static func entry_fee(map_id:String,tier_id:String)->int:
	var choices:Array=available_tiers(map_id)
	if tier_id not in choices:return -1
	return Economy.amount(int({"dam":[0,20000,80000,180000,400000],"lab":[8000,32000,110000,270000,550000],"harbor":[18000,50000,150000,360000,720000],"hell":[220000,480000,900000],"heaven":[300000,650000,1200000]}.get(map_id,[0,20000,80000,180000,400000])[choices.find(tier_id)]))

static func tier_profile(tier_id:String)->Dictionary:
	return tiers().get(tier_id,tiers().normal)

const MAX_NO_RETURN_DEPTH := 10
const ACE_KIND := "ace_gunner"
const RAID_BOSS_DAMAGE_SCALE := 0.50
const RAID_BOSS_ARMOR_SCALE := 1.50
const RAID_BOSS_REACH_SCALE := 1.20
const HUMAN_DEPTH_PROFILE := [Vector2(1,1),Vector2(2,2),Vector2(3,2),Vector2(3,3.5),Vector2(5,3.5),Vector2(5,6.5),Vector2(7,6.5),Vector2(9,8.5),Vector2(13,10.5),Vector2(15,11.5),Vector2(17,12.5)]
const INFECTED_DEPTH_PROFILE := [Vector2(1,1),Vector2(3,2.5),Vector2(5,2.5),Vector2(5,4.5),Vector2(9,4.5),Vector2(9,8.5),Vector2(11,8.5),Vector2(13,10.5),Vector2(15,12.5),Vector2(17,13.5),Vector2(19,14.5)]
const BOSS_DEPTH_PROFILE := [Vector2(1,1),Vector2(3,2),Vector2(5,2),Vector2(5,3.5),Vector2(9,3.5),Vector2(9,6.5),Vector2(11,6.5),Vector2(13,8.5),Vector2(15,8.5),Vector2(17,9.5),Vector2(19,10.5)]
const ARMOR_PER_DEPTH := 0.03
const NO_RETURN_BASE_ENEMY_PENETRATION := 250.0
const ENEMY_PENETRATION_PER_DEPTH := 500.0

static func no_return_depth(tier_id:String,depth:int)->int:
	return clampi(depth,0,MAX_NO_RETURN_DEPTH) if tier_id=="no_return" else 0

static func tier_label(tier_id:String,depth:int=0)->String:
	var valid_depth := no_return_depth(tier_id,depth)
	var base := str(tier_profile(tier_id).name)
	return base+" %d 档"%valid_depth if valid_depth>0 else base

static func _enemy_depth_profile(kind:String,depth:int)->Vector2:
	var index:=clampi(depth,0,MAX_NO_RETURN_DEPTH)
	if kind=="boss":return BOSS_DEPTH_PROFILE[index]
	return HUMAN_DEPTH_PROFILE[index] if is_human(kind) else INFECTED_DEPTH_PROFILE[index]

static func enemy_depth_damage(kind:String,depth:int)->float:
	return _enemy_depth_profile(kind,depth).y * (1.0 + clampi(depth,0,MAX_NO_RETURN_DEPTH)*0.045 if kind=="boss" else 1.0)

static func enemy_pursuit_range(kind: String) -> float:
	return 465.0 if is_human(kind) else 375.0

static func enemy_detection_scale() -> float:
	return .75

static func boss_depth_tempo(depth: int) -> float:
	return lerpf(1.0,3.0,float(clampi(depth,0,MAX_NO_RETURN_DEPTH))/MAX_NO_RETURN_DEPTH)

static func depth_damage_reduction(depth: int) -> float:
	return float(clampi(depth-5,0,5)) * .10

static func enemy_depth_health(kind:String,depth:int)->float:
	var base := _enemy_depth_profile(kind,depth).x
	return ceilf(base/2.0) if depth>=4 else base

static func enemy_depth_armor(depth: int) -> float:
	return float(clampi(depth,0,MAX_NO_RETURN_DEPTH))*ARMOR_PER_DEPTH

static func enemy_bonus_armor_points(kind: String, depth: int) -> float:
	var rank := clampi(depth,0,MAX_NO_RETURN_DEPTH)
	if kind=="boss":return 36.0+9.0*rank
	if is_human(kind):return 18.0+7.0*rank
	return 12.0+5.0*rank

static func enemy_armor_penetration(tier_id: String,depth: int=0) -> float:
	if tier_id!="no_return":return 0.0
	var rank := no_return_depth(tier_id,depth)
	return NO_RETURN_BASE_ENEMY_PENETRATION if rank==0 else rank*ENEMY_PENETRATION_PER_DEPTH

static func enemy_spawn_health_scale(kind:String,tier_id:String,depth:int)->float:
	var scale:=biological_health_multiplier(kind,tier_id)*enemy_depth_health(kind,no_return_depth(tier_id,depth))
	return scale*(10.0/11.0) if kind=="depth_wolf" else scale

static func legacy_enemy_spawn_health_scale(kind:String,depth:int)->float:
	var scale:=2.0 if depth>=2 else 1.0
	if depth>=5 and kind!="boss":scale*=2.0 if is_human(kind) else 3.0
	return biological_health_multiplier(kind)*scale

static func raid_damage_scale(map_id: String,tier_id: String) -> float:
	var map_scale: float = maps().get(map_id,{}).get("damage_pressure",1.0)
	return map_scale*float(tier_profile(tier_id).damage)

static func controlled_firearm_damage(shot_damage: float,map_id: String,tier_id: String,kind: String,gun_class: String) -> float:
	# Balance the total shot before splitting shotgun pellets. NPCs keep their
	# real loot rolls while extreme enhancement, ammo and crit rolls level off.
	var map_budget: float = {"dam":86.0,"lab":96.0,"harbor":110.0,"hell":130.0,"heaven":145.0}.get(map_id,86.0)
	var tier_budget: float = {"normal":.72,"confidential":.86,"black":1.0,"despair":1.20,"no_return":1.40}.get(tier_id,.72)
	var weapon_budget: float = {"sniper":1.10,"dmr":1.05,"shotgun":1.02}.get(gun_class,1.0)
	var maximum := map_budget*tier_budget*weapon_budget*(1.10 if is_elite_gunner(kind) else 1.0)
	var scale := raid_damage_scale(map_id,tier_id)
	var raw := shot_damage*scale
	var knee := maximum*.60
	if raw<=knee:return shot_damage
	var headroom := maximum-knee
	var extra := raw-knee
	return (knee+headroom*extra/(extra+headroom))/scale

static func pressure_profile(map_id:String,tier_id:String)->Dictionary:
	var map_pressure:float=float(maps().get(map_id,{"pressure":1.0}).pressure)
	var tier:Dictionary=tier_profile(tier_id)
	var index:int={"normal":0,"confidential":1,"black":2,"despair":3,"no_return":4}.get(tier_id,0)
	return {"health":map_pressure*float(tier.health),"damage":raid_damage_scale(map_id,tier_id),"armor":map_pressure*float([1.0,1.08,1.18,1.5,1.85][index]),"shield":map_pressure*float([1.0,1.18,1.4,2.0,2.8][index]),"shield_regen":map_pressure*float([1.0,1.1,1.25,1.6,2.1][index])}

static func rare_drop_rates(tier_id:String,depth: int=0)->Dictionary:
	var scale := loot_depth_modifiers(tier_id,depth)
	return {"boss_rainbow":float({"black":0.00005,"despair":0.0001,"no_return":0.0002}.get(tier_id,0.0))*RAINBOW_DROP_MULTIPLIER*float(scale.rainbow_chip)}

static func rainbow_chip_drop_rates(map_id:String,tier_id:String,depth:int=0)->Vector2:
	var raw_other_chance:=float(rare_drop_rates(tier_id,depth).boss_rainbow)
	var raw_safe_chance:=raw_other_chance*float(loot_depth_modifiers(tier_id,depth).secure)
	if no_return_depth(tier_id,depth)>0:
		var reference:=loot_retention("heaven")
		return _numbered_rare_rates(map_id,Vector2(raw_safe_chance,raw_other_chance)*reference,"chip",_rare_clear_bonus(tier_id,depth))
	return Vector2(raw_safe_chance,raw_other_chance)*loot_retention(map_id)

static func boss_bonus_loot(tier_id:String,rng:RandomNumberGenerator,depth: int=0,map_id:String="")->Array:
	# One roll at spawn, stored in the loadout. No normal-enemy or shop rainbow source.
	var chance:=float(rare_drop_rates(tier_id,depth).boss_rainbow)
	if no_return_depth(tier_id,depth)>0 and maps().has(map_id):
		chance=rainbow_chip_drop_rates(map_id,tier_id,depth).y/loot_retention(map_id)
	if rng.randf()<chance:return [boss_chip_entry(6,rng,field_rainbow_affix_bonus(tier_id,depth))]
	return []

static func boss_protection_quantities(map_id: String,tier_id: String,variant: String,depth: int=0) -> Vector3i:
	var band := Vector3i(1,2,5)
	if map_id in ["hell","heaven"] and variant in ["satan","michael"]:
		band=Vector3i(5,6,15)
	elif map_id in ["dam","lab","harbor"] and tier_id=="black":
		band=Vector3i(0,1,5)
	var map_bonus := maxi(0,["dam","lab","harbor","hell","heaven"].find(map_id))
	var fixed_bonus := map_bonus+no_return_depth(tier_id,depth)
	return band+Vector3i.ONE*fixed_bonus

static func boss_protection_loot(map_id: String,tier_id: String,variant: String,rng: RandomNumberGenerator,depth: int=0) -> Array:
	var amounts := boss_protection_quantities(map_id,tier_id,variant,depth)
	var count := rng.randi_range(amounts.y,amounts.z) if rng.randf()<red_collectible_chance(map_id,tier_id,depth) else amounts.x
	return [{"id":"protection_card","qty":count,"rarity":5}] if count>0 else []

static func rainbow_collection_rates(tier_id:String,depth: int=0,previous: bool=false)->Dictionary:
	var scale := loot_depth_modifiers(tier_id,depth)
	var weight:=float(PREVIOUS_COLLECTIBLE_WEIGHTS[mini(5,no_return_depth(tier_id,depth))]) if previous else float(scale.rainbow_collectible)
	var chance: float=float({"normal":0.000001,"confidential":0.000005,"black":0.000025,"despair":0.00005,"no_return":0.0001}.get(tier_id,0.0))*RAINBOW_DROP_MULTIPLIER*weight
	return {"secure":chance*float(scale.secure),"signature":chance*2.0,"boss":chance*2.0}

static func _original_rainbow_collection_drop_rates(map_id:String,tier_id:String,depth:int,previous: bool=false)->Vector2:
	var rates:=rainbow_collection_rates(tier_id,depth,previous)
	if no_return_depth(tier_id,depth)>0:
		var reference:=loot_retention("heaven")
		return _numbered_rare_rates(map_id,Vector2(float(rates.secure),float(rates.signature))*reference,"collectible",_rare_clear_bonus(tier_id,depth))
	return Vector2(float(rates.secure),float(rates.signature))*loot_retention(map_id)

static func rainbow_collection_drop_rates(map_id:String,tier_id:String,depth:int=0,previous: bool=false)->Vector2:
	var rates := _original_rainbow_collection_drop_rates(map_id,tier_id,depth,previous)
	if ContainerRelics.ORDINARY_COUNTS.has(map_id):
		rates.x=1.0-pow(1.0-rates.x,ContainerRelics.PRISM_SAFE_MISS_WEIGHT)
	return rates

static func rainbow_collectible_drop_chance(map_id: String,tier_id: String,source: String,depth: int=0) -> float:
	if not maps().has(map_id):return 0.0
	var rate:=rainbow_collection_drop_rates(map_id,tier_id,depth)
	match source:
		"secure":return rate.x*(1.0-CarLoot.FORMER_RAINBOW_POOL_SHARE)
		"signature":return rate.y
		"boss":return rate.y*(1.0-CarLoot.FORMER_RAINBOW_POOL_SHARE)
		_:return 0.0

static func rainbow_collection_clear_chance(map_id: String,tier_id: String,depth: int=0) -> float:
	if not RARE_LOOT_ROUTE_COUNTS.has(map_id):return 0.0
	var counts: Vector4i=RARE_LOOT_ROUTE_COUNTS[map_id]
	var source_counts: Dictionary={"secure":counts.x,"signature":counts.y,"boss":counts.w}
	var miss:=pow(1.0-container_relic_rates(map_id,tier_id,depth).y,int(ContainerRelics.ORDINARY_COUNTS[map_id]))
	for source: String in source_counts:
		miss*=pow(1.0-rainbow_collectible_drop_chance(map_id,tier_id,source,depth),int(source_counts[source]))
	return 1.0-miss

static func container_relic_rates(map_id:String,tier_id:String,depth:int=0)->Vector2:
	if not ContainerRelics.ORDINARY_COUNTS.has(map_id):return Vector2.ZERO
	var key: String="%s/%s/%d"%[map_id,tier_id,no_return_depth(tier_id,depth)]
	if _container_relic_rates.has(key):return _container_relic_rates[key]
	var regional:=red_collectible_chance(map_id,tier_id,depth,"secure")
	var red_edge:=minf(.02,regional*.10)
	var red_safe:=float(common_red_collectible_rule(map_id,tier_id,depth,"secure").chance)
	var old_prism:=_original_rainbow_collection_drop_rates(map_id,tier_id,depth).x
	var safes:int=RARE_LOOT_ROUTE_COUNTS[map_id].x
	var prismatic:=ContainerRelics.redistribute(old_prism,1.0-pow(1.0-old_prism,ContainerRelics.PRISM_SAFE_MISS_WEIGHT),map_id,safes)
	prismatic=minf(1.0,prismatic*ContainerRelics.ORDINARY_PRISM_RATE_FACTOR)
	var red:=ContainerRelics.redistribute(regional+red_edge,red_safe,map_id,safes)
	var rates:=Vector2(minf(1.0-prismatic,red*ContainerRelics.ORDINARY_RED_RATE_FACTOR),prismatic)
	_container_relic_rates[key]=rates
	return rates

static func rainbow_collection_loot(map_id:String,tier_id:String,source:String,rng:RandomNumberGenerator,depth: int=0,night:bool=false)->Array:
	var chance:=rainbow_collectible_drop_chance(map_id,tier_id,source,depth)
	# Landmarks use a post-retention roll. Safes and bosses pass through retention later.
	if source!="signature":chance/=loot_retention(map_id)
	if chance<=0 or rng.randf()>=chance:return []
	var pool := rainbow_collectible_pool(map_id,source,night)
	if pool.is_empty():return []
	return [{"id":_pick(pool,rng),"qty":1,"rarity":6}]

static func rainbow_collectible_pool(map_id:String,source:String,night:bool)->Array:
	var pool:Array=[]
	var catalogue := collectibles()
	for id in catalogue:
		var item: Dictionary = catalogue[id]
		if item.has("depth_trophy") or (item.get("night_only",false) and not night):continue
		var global_relic:bool = source!="signature" and item.zone=="all" and not item.get("car_model",false) and not item.has("container_model")
		if (global_relic or item.zone==map_id) and item.rarity==6 and (source=="signature" or not item.get("signature_only",false)):
			pool.append(id)
	return pool

static func is_human(kind:String)->bool:return kind in ["gunner","elite","shield_guard",ACE_KIND]

static func is_elite_gunner(kind: String) -> bool:
	return kind in ["elite",ACE_KIND]

static func armed_damage_scale(kind: String) -> float:
	return 1.5 if kind==ACE_KIND else 1.0

static func promote_ace_gunners(samples: Array,seed_value: int,tier: String,depth: int) -> void:
	var share := float({"black":.10,"despair":.18,"no_return":.22+.018*no_return_depth(tier,depth)}.get(tier,0.0))
	if share<=0.0:return
	var pool:=samples.filter(func(entry):return entry.kind=="elite")
	if pool.is_empty():return
	pool.sort_custom(func(a,b):return hash("%s:%d:ace"%[a.spawn_id,seed_value])<hash("%s:%d:ace"%[b.spawn_id,seed_value]))
	for index in maxi(1,roundi(pool.size()*share)):pool[index].kind=ACE_KIND

static func enemy_salvage_reserve(kind: String) -> Vector2i:
	return Vector2i(10,18) if is_elite_gunner(kind) else Vector2i(6,12)

static func enemy_salvage_magazine(gun_id: String) -> int:
	var model: Dictionary = _catalogue().get(gun_id,{})
	return 2 if model.get("gun_class","") in ["sniper","bow"] else 4

static func innate_profile(kind:String,tier_id:String)->Dictionary:
	var rank:int={"normal":0,"confidential":1,"black":2,"despair":3,"no_return":4}.get(tier_id,0)
	var shield:float={"boss":180.0,"angel":30.0,"herald":40.0}.get(kind,0.0)
	var armor:float={"boss":0.18,"brute":0.12,"demon":0.08,"angel":0.06,"bombardier":0.04}.get(kind,0.0)
	return {"armor":minf(0.55,armor+rank*(0.035 if kind=="boss" else 0.015)),"shield":shield*[1.0,1.3,1.8,2.5,3.5][rank],"shield_regen":(5.0 if kind=="boss" else 1.5 if shield>0 else 0.0)*(1.0+rank*0.2),"melee":26.0 if kind=="brute" else 18.0 if kind=="boss" else 8.0}

static func _biological_loot_original(kind:String,map_id:String,tier_id:String,rng:RandomNumberGenerator,depth: int=0,night:bool=false)->Array:
	var result:Array=[]
	var boss:bool=kind=="boss"
	var special:bool=kind not in ["zombie","runner","crawler"]
	var weights:=quality_weights(tier_id)
	var quality_roll:=rng.randf()
	var quality:=_weighted_roll(weights,quality_roll)
	if boss:quality=clampi(quality+1,2,5)
	var medical:Array=_kind_pool(["medicine"])
	if not medical.is_empty():
		var medicine_id := _pick(medical,rng)
		result.append({"id":medicine_id,"qty":rng.randi_range(2,4) if boss else rng.randi_range(1,2),"rarity":int(_catalogue()[medicine_id].get("rarity",0))})
	var chip_chance:float={"normal":0.12,"confidential":0.20,"black":0.28,"despair":0.36,"no_return":0.44}.get(tier_id,0.12)+(0.12 if special else 0.0)
	var affix_bonus:=field_rainbow_affix_bonus(tier_id,depth)
	if boss:
		for i in range(2):result.append(boss_chip_entry({"normal":3,"confidential":4,"black":5,"despair":5,"no_return":5}.get(tier_id,3),rng,affix_bonus))
		var grid_chip:Dictionary={"id":"plugin_grid","qty":1,"rarity":4}
		add_boss_chip_affix(grid_chip,rng,affix_bonus)
		result.append(grid_chip)
		result.append_array(boss_bonus_loot(tier_id,rng,depth,map_id));result.append_array(rainbow_collection_loot(map_id,tier_id,"boss",rng,depth,night))
	elif rng.randf()<chip_chance:
		var red_bonus:=red_item_bonus(tier_id,depth)/(loot_retention(map_id)*RED_CHIP_RETENTION)
		var chip_quality:=_weighted_roll(_with_extra_red_weight(weights,red_bonus),quality_roll)
		result.append(boss_chip_entry(chip_quality,rng,affix_bonus))
	for i in range(rng.randi_range(4,7) if boss else rng.randi_range(2,3) if special else rng.randi_range(1,2)):
		var value:Array=_collection(map_id,quality,rng)
		if not value.is_empty():result.append({"id":value[0],"qty":value[1],"rarity":value[2]})
	return result

static func biological_item_allowed(item:Dictionary)->bool:
	var kind := str(Catalog.items().get(str(item.get("id","")),{}).get("kind",""))
	if kind=="ammo":return int(item.get("rarity",0))==Catalog.RAINBOW_AMMO_TIER
	return kind not in ["gun","melee","equipment"]

const BOSS_PROFILES := {
	"breaker":{"name":"潮闸破浪者","color":"74b9c8","radius":560.0,"health":1.0,"range":440.0},
	"toxic":{"name":"零号播疫体","color":"b5d66f","radius":530.0,"health":0.95,"range":470.0},
	"frost":{"name":"冷却塔守望者","color":"9cceed","radius":540.0,"health":1.05,"range":480.0},
	"artillery":{"name":"赤港迫击统领","color":"ebad64","radius":650.0,"health":1.0,"range":580.0},
	"charger":{"name":"装甲拖车手","color":"d57864","radius":560.0,"health":1.1,"range":430.0},
	"captain":{"name":"赤海舰长","color":"a69bdf","radius":590.0,"health":1.05,"range":520.0},
	"inferno":{"name":"焚炉暴君","color":"ef8450","radius":640.0,"health":1.15,"range":590.0},
	"satan":{"name":"撒旦·熔狱之主","color":"f08a54","radius":700.0,"health":1.20,"range":620.0},
	"sentinel":{"name":"棱镜裁决者","color":"e9d791","radius":650.0,"health":1.05,"range":610.0},
	"storm":{"name":"雷暴先知","color":"9da7ec","radius":640.0,"health":1.0,"range":600.0},
	"seraph":{"name":"双翼审判官","color":"d8e4dd","radius":680.0,"health":1.15,"range":610.0},
	"michael":{"name":"米迦勒·天穹裁决","color":"eee0a0","radius":700.0,"health":1.15,"range":620.0}
}

static func boss_profile(variant:String,tier:String="")->Dictionary:
	var forge: Dictionary = preload("res://scripts/forge_rooms.gd").profile(variant,tier)
	if not forge.is_empty():return forge
	return BOSS_PROFILES.get(variant,{"name":"港务守关者","color":"dfba87","radius":480.0,"health":1.0,"range":440.0})

static func tiers() -> Dictionary:
	if not _tier_cache.is_empty():return _tier_cache
	_tier_cache={
		"normal":{"name":"普通","entry_fee":0,"health":1.0,"damage":1.0,"density":0.85,"speed":1.0,"loot_multiplier":1.0,"red_chance":0.002,"heart_chance":0.00005,"time_limit":1680,"relay_required":false},
		"confidential":{"name":"机密","entry_fee":20000,"health":1.35,"damage":1.20,"density":1.15,"speed":1.04,"loot_multiplier":1.0,"red_chance":0.025,"heart_chance":0.0008,"time_limit":1500,"relay_required":true},
		"despair":{"name":"绝望","entry_fee":480000,"health":2.5,"damage":1.66,"density":1.8,"speed":1.18,"loot_multiplier":1.0,"red_chance":0.12,"heart_chance":0.004,"time_limit":1380,"relay_required":true},
		"no_return":{"name":"无人生还","entry_fee":900000,"health":3.4,"damage":1.95,"density":2.2,"speed":1.28,"loot_multiplier":1.0,"red_chance":0.18,"heart_chance":0.006,"time_limit":1260,"relay_required":true},
		"black":{"name":"绝密","entry_fee":80000,"health":1.8,"damage":1.40,"density":1.45,"speed":1.08,"loot_multiplier":1.0,"red_chance":0.065,"heart_chance":0.0025,"time_limit":1320,"relay_required":true}
	}

	for id in _tier_cache:_tier_cache[id].entry_fee=Economy.amount(int(_tier_cache[id].entry_fee))
	return _tier_cache

static func collectibles() -> Dictionary:
	return Catalog.collectible_defs()

static func _weighted(weights: Array,rng: RandomNumberGenerator) -> int:
	return _weighted_roll(weights,rng.randf())

static func _weighted_roll(weights: Array,roll: float) -> int:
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

static func field_container_quality_weights(tier_id: String,depth: int=0) -> Array:
	var weights:=quality_weights(tier_id)
	if tier_id!="no_return":return weights
	var keep_low:=lerpf(0.65,0.50,float(no_return_depth(tier_id,depth))/MAX_NO_RETURN_DEPTH)
	for quality in range(4):
		var moved:=float(weights[quality])*(1.0-keep_low)
		weights[quality]-=moved
		weights[4]+=moved
	return weights

static func _with_extra_red_weight(weights: Array,bonus: float) -> Array:
	if bonus<=0.0:return weights
	var red_weight:=float(weights[5])
	var adjusted:=minf(1.0,red_weight+bonus)
	var lower_scale:=(1.0-adjusted)/(1.0-red_weight)
	var result:=weights.duplicate()
	for quality in range(5):result[quality]=float(weights[quality])*lower_scale
	result[5]=adjusted
	return result

static func _red_attachment_chance(tier_id: String,depth: int,retention: float) -> float:
	var base: float={"normal":0.025,"confidential":0.045,"black":0.07,"despair":0.10,"no_return":0.13}.get(tier_id,0.025)
	return minf(1.0,base+red_item_bonus(tier_id,depth)/retention)

static func _catalogue() -> Dictionary:
	if _loot_catalog.is_empty(): _loot_catalog=Catalog.items()
	return _loot_catalog

static func _pick(pool: Array,rng: RandomNumberGenerator) -> String:
	return str(pool[rng.randi_range(0,pool.size()-1)]) if not pool.is_empty() else ""

static func _pick_raid_part(pool: Array, rng: RandomNumberGenerator) -> String:
	var id := _pick(pool,rng)
	if not id.is_empty() and _catalogue()[id].get("plugin_group","")=="melee" and rng.randf()>=MELEE_CHIP_WEIGHT:
		var preferred := pool.filter(func(candidate):return _catalogue()[candidate].get("plugin_group","")!="melee")
		if not preferred.is_empty():return _pick(preferred,rng)
	return id

static func _kind_pool(kinds: Array,slot: String = "") -> Array:
	var pool: Array = []
	var catalogue: Dictionary = _catalogue()
	for id in catalogue:
		var data: Dictionary = catalogue[id]
		if data.has("forge_region") or data.get("challenge_exclusive",false) or data.get("race_reward_only",false) or data.get("medicine_loot_only",false) or data.get("night_only",false):continue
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
			if bool(data.get("common_loot33",false)) or bool(data.get("car_model",false)) or data.get("night_only",false):continue
			if str(data.zone) in [map_id,"all"] and int(data.rarity)==target:pool.append(id)
		if not pool.is_empty():return [_pick(pool,rng),1,target]
	return []

static func field_level_cap(map_id:String)->int:
	return 50 if map_id in ["hell","heaven"] else 25

static func _field_tuple(id: String,quantity: int,quality: int,rng: RandomNumberGenerator,map_id:String="") -> Array:
	if Catalog.enhancement_eligible({"id":id}):
		var level: int = rng.randi_range(25,field_level_cap(map_id)) if quality>=5 else quality*5+rng.randi_range(0,4)
		return [id,quantity,Catalog.quality_for_level(level),level]
	var definition: Dictionary=_catalogue().get(id,{})
	if definition.get("kind","")=="attachment":return [id,quantity,int(definition.rarity)]
	return [id,quantity,quality]

static func _field_equipment(id: String,level: int,random: RandomNumberGenerator,rainbow_bonus:float=0.0) -> Dictionary:
	var entry: Dictionary = {"id":id,"qty":1,"upgrade":clampi(level,0,50),"rarity":Catalog.quality_for_level(level),"progression_version":1,"affixes":[]}
	var rolls := RandomNumberGenerator.new()
	rolls.seed=random.state^absi(id.hash())^0xBAD162
	Catalog.normalize_enhancement(entry,rolls,rainbow_bonus)
	return entry

static func _roll_loot_original(base_items: Array,loot_kind: String,map_id: String,tier_id: String,rng: RandomNumberGenerator,depth: int=0,night:bool=false) -> Array:
	if not maps().has(map_id):return base_items.duplicate(true)
	var weights:=field_container_quality_weights(tier_id,depth)
	var retention:=loot_retention(map_id)
	var extra_red_weight:=red_item_bonus(tier_id,depth)/retention
	var gear_weights:=_with_extra_red_weight(weights,extra_red_weight)
	var chip_weights:=_with_extra_red_weight(weights,extra_red_weight/RED_CHIP_RETENTION)
	var result: Array = []
	var secure: bool = loot_kind=="secure"
	var signature: bool = loot_kind=="signature"
	var scale := loot_depth_modifiers(tier_id,depth)
	var secure_boost: float = float(scale.secure) if secure else 1.0
	var rare := rare_drop_rates(tier_id,depth)
	match loot_kind:
		"weapons","weapon","police","armory":
			var guns: Array = _kind_pool(["gun"])
			result.append(_field_tuple(_pick(guns,rng),1,_weighted(gear_weights,rng),rng,map_id))
			var parts: Array = _kind_pool(["attachment","plugin"]).filter(func(id):return Catalog.items()[id].kind!="attachment" or Catalog.attachment_tier(id)<2)
			var top_parts:Array=_kind_pool(["attachment"]).filter(func(id):return Catalog.attachment_tier(id)==2)
			for i in range(rng.randi_range(1,2)):
				var top_chance:=_red_attachment_chance(tier_id,depth,retention)
				var part:String=_pick(top_parts,rng) if not top_parts.is_empty() and rng.randf()<top_chance else _pick_raid_part(parts,rng)
				result.append(_field_tuple(part,1,_weighted(chip_weights,rng),rng,map_id))
		"chip","chips":
			result.append([_pick_raid_part(_kind_pool(["plugin"]),rng),1,_weighted(chip_weights,rng)])
		"ammo","ammunition":
			var ammunition: Array = _kind_pool(["ammo"])
			for i in range(rng.randi_range(2,3)):
				result.append([_pick(ammunition,rng),rng.randi_range(15,40),_weighted(gear_weights,rng)])
		"medical","medicine":
			var medicine: Array = _kind_pool(["medicine"])
			for i in range(rng.randi_range(2,3)):
				var medicine_id := _pick(medicine,rng)
				result.append([medicine_id,rng.randi_range(1,2),int(_catalogue()[medicine_id].get("rarity",0))])
		"gear","armor","equipment","wardrobe":
			var equipment: Array = _kind_pool(["equipment"])
			for i in range(rng.randi_range(1,2)):
				var item_id:String=_pick(equipment,rng)
				var definition:Dictionary=Catalog.items().get(item_id,{})
				if definition.has("armor_rank"):item_id=armor_model_for_slot(str(definition.slot),map_id,tier_id,rng)
				result.append(_field_tuple(item_id,1,_weighted(gear_weights,rng),rng,map_id))
		_:
			var amount := rng.randi_range(4,6) if signature else rng.randi_range(2,3) if secure else rng.randi_range(1,2)
			if secure and secure_boost>1.0:
				var boosted := float(amount)*secure_boost
				amount=floori(boosted)+int(rng.randf()<fposmod(boosted,1.0))
			for i in range(amount):
				var quality := _weighted(weights,rng)
				if signature:quality=mini(4,quality+1)
				var value: Array = _collection(map_id,quality,rng)
				if not value.is_empty():result.append(value)
	if secure or signature:
		if rng.randf()<red_collectible_chance(map_id,tier_id,depth,loot_kind)/retention:
			result.append([_pick(limited_red_collectible_pool(map_id),rng),1,5])
	if secure:
		for entry in rainbow_collection_loot(map_id,tier_id,"secure",rng,depth,night):result.append([entry.id,1,6])
	if secure or signature or loot_kind in ["chip","chips"]:
		var rainbow_chip_chance:=float(rare.boss_rainbow)*secure_boost
		if no_return_depth(tier_id,depth)>0:
			var rates:=rainbow_chip_drop_rates(map_id,tier_id,depth)
			rainbow_chip_chance=(rates.x if secure else rates.y)/loot_retention(map_id)
		if rng.randf()<rainbow_chip_chance:result.append([_pick_raid_part(_kind_pool(["plugin"]),rng),1,6])
	if loot_kind in ["tech","electronics","chip","chips"] and rng.randf()<0.05:result.append(["plugin_grid",1,4])
	return result

static func enemy_loadout(kind: String,map_id: String,tier_id: String,rng: RandomNumberGenerator,depth: int=0,night:bool=false) -> Array:
	if not is_human(kind):return biological_loot(kind,map_id,tier_id,rng,depth,night)
	var catalogue: Dictionary = _catalogue()
	var weights: Array = quality_weights(tier_id)
	var armed: bool = is_human(kind)
	var elite: bool = is_elite_gunner(kind) or kind=="boss"
	var result: Array = []
	var affix_bonus:=field_rainbow_affix_bonus(tier_id,depth)
	var quality: int = _weighted(weights,rng)
	if elite:quality=clampi(quality+1,1,5)
	var level: int = _equipment_level(tier_id,elite,rng,map_id)
	quality=Catalog.quality_for_level(level)
	if armed:

		var gun_id: String = _pick(human_weapon_pool(map_id),rng)
		var gun: Dictionary = _field_equipment(gun_id,level,rng,affix_bonus)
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
					gun.attachment_rarities[catalogue[part].slot]=int(catalogue[part].rarity)
		var magazine: float = float(catalogue[gun_id].magazine)
		for part in gun.attachments.values():magazine*=float(catalogue[part].get("mods",{}).get("magazine",1.0))
		gun.ammo=mini(roundi(magazine),enemy_salvage_magazine(gun_id))
		result.append(gun)
		var reserve := enemy_salvage_reserve(kind)
		result.append({"id":str(catalogue[gun_id].ammo_type),"qty":rng.randi_range(reserve.x,reserve.y),"rarity":quality})
	elif kind=="boss" and map_id in ["hell","heaven"]:
		for barrel in range(2):
			var id:String=_pick(["mp5","p90","vector"],rng)
			var gun:Dictionary=_field_equipment(id,_equipment_level(tier_id,true,rng,map_id),rng,affix_bonus)
			gun.ammo=int(catalogue[id].magazine);gun.ammo_rarity=int(gun.rarity);gun.attachments={};gun.plugins=[]
			result.append(gun);result.append({"id":catalogue[id].ammo_type,"qty":240,"rarity":gun.rarity})
	elif kind in ["boss","brute"]:
		result.append(_field_equipment(_pick(_kind_pool(["melee"]),rng),level,rng,affix_bonus))
	elif rng.randf()<0.22:
		result.append(_field_equipment(_pick(_kind_pool(["melee"]),rng),level,rng,affix_bonus))
	if armed or kind in ["boss","brute"]:
		for slot in ["helmet","vest","legs","rig","backpack"]:
			var pool: Array = _kind_pool(["equipment"],slot)
			if not pool.is_empty():
				var model:String=armor_model_for_slot(slot,map_id,tier_id,rng) if slot in ["helmet","vest","legs"] else _pick(pool,rng)
				result.append(_field_equipment(model,_equipment_level(tier_id,elite,rng,map_id),rng,affix_bonus))
	var medical: Array = _kind_pool(["medicine"])
	if not medical.is_empty():
		var medicine_id := _pick(medical,rng)
		result.append({"id":medicine_id,"qty":rng.randi_range(1,2),"rarity":int(catalogue[medicine_id].get("rarity",0))})
	if kind=="boss":
		result.append({"id":"plugin_grid","qty":1,"rarity":4})
		result.append(boss_chip_entry({"normal":3,"confidential":4,"black":5,"despair":5,"no_return":5}.get(tier_id,3),rng))
		result.append_array(boss_bonus_loot(tier_id,rng,depth,map_id))
		result.append_array(rainbow_collection_loot(map_id,tier_id,"boss",rng,depth,night))
	for i in range(rng.randi_range(1,3)):
		var value: Array = _collection(map_id,maxi(quality-1,0),rng)
		if not value.is_empty():result.append({"id":value[0],"qty":value[1],"rarity":value[2]})
	enforce_enemy_loadout_limits({"kind":kind,"loadout":result},tier_id,map_id)
	return _trim_gold_loot(result,map_id,tier_id,rng.state)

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

static func armor_series_weights(map_id:String,tier_id:String)->Array:
	# Model and enhancement are separate rolls. Each body slot can differ; normal
	# guards never carry heavy models, while map difficulty gradually shifts stock.
	var table:Dictionary={
		"dam":{"normal":[72,25,3,0],"confidential":[48,40,11,1],"black":[18,46,30,6],"despair":[9,38,42,11],"no_return":[4,30,48,18]},
		"lab":{"normal":[58,35,7,0],"confidential":[32,44,20,4],"black":[10,35,42,13],"despair":[5,29,45,21],"no_return":[1,22,45,32]},
		"harbor":{"normal":[46,42,12,0],"confidential":[22,40,30,8],"black":[5,25,45,25],"despair":[2,19,44,35],"no_return":[0,12,40,48]},
		"hell":{"black":[4,20,46,30],"despair":[1,10,39,50],"no_return":[0,5,25,70]},
		"heaven":{"black":[2,15,43,40],"despair":[0,7,33,60],"no_return":[0,3,17,80]}}
	return table.get(map_id,table.dam).get(tier_id,[18,46,30,6]).duplicate()

static func armor_model_for_slot(slot:String,map_id:String,tier_id:String,rng:RandomNumberGenerator)->String:
	var chances:Array=armor_series_weights(map_id,tier_id).map(func(value):return float(value)/100.0)
	var rank:int=_weighted(chances,rng)+1
	return str(Catalog.ARMOR_SLOT_MODELS.get(slot,Catalog.ARMOR_SLOT_MODELS.vest)[rank-1])

static func boss_chip_entry(tier:int,rng:RandomNumberGenerator,rainbow_bonus:float=0.0)->Dictionary:
	var entry:Dictionary={"id":_pick_raid_part(_kind_pool(["plugin"]),rng),"qty":1,"rarity":clampi(tier,0,6)}
	add_boss_chip_affix(entry,rng,rainbow_bonus)
	return entry

static func add_boss_chip_affix(entry:Dictionary,random:RandomNumberGenerator,rainbow_bonus:float=0.0)->void:
	var rolls := RandomNumberGenerator.new()
	rolls.seed=random.state^absi(str(entry.id).hash())^0xAFF162
	Catalog.normalize_plugin(entry,rolls,rainbow_bonus)

static func boss_pressure_adjustment(tier:String)->Dictionary:
	return {"despair":{"health":1.30,"damage":1.20,"cooldown":0.85,"windup":0.90},"no_return":{"health":1.60,"damage":1.35,"cooldown":0.75,"windup":0.85}}.get(tier,{"health":1.0,"damage":1.0,"cooldown":1.0,"windup":1.0})

static func combat_profile(kind:String,tier:String)->Dictionary:
	var key:String=kind+":"+tier
	if _combat_cache.has(key):return _combat_cache[key]
	var index:int={"normal":0,"confidential":1,"black":2,"despair":3,"no_return":4}.get(tier,0)
	var elite:bool=is_elite_gunner(kind)
	var boss:bool=kind=="boss"
	var health:Array=[1.0,1.20,1.65,1.8,2.0]
	if elite:health=[1.35,1.85,2.60,2.8,3.0]
	elif boss:health=[1.15,1.35,1.65,1.75,1.85]
	var result:Dictionary={
		"health_mult":float(health[index]),
		"damage_mult":float([1.0,1.10,1.25,1.45,1.65][index])*(1.20 if elite else (1.1 if boss else 1.0))*float(([1.0,1.0,1.08,1.12,1.18] if is_human(kind) else [1.0,1.05,1.15,1.25,1.40])[index]),
		"aim_time":float(([0.30,0.21,0.13,0.11,0.09] if elite else [0.38,0.28,0.18,0.15,0.12])[index]),
		"shot_cooldown":float(([0.20,0.14,0.10,0.09,0.08] if elite else [0.38,0.26,0.18,0.14,0.11])[index]),
		"projectile_speed":float([640,800,1120,1200,1280][index])*(1.05 if elite else 1.0),
		"accuracy_spread":float([0.055,0.026,0.008,0.006,0.004][index])*(0.6 if elite else 1.0),
		"reload_time":float([2.2,1.8,1.4,1.25,1.1][index])*(0.85 if elite else 1.0),
		"movement_mult":float([1.0,1.0,1.18,1.28,1.38][index]),"tracking":0.28 if index>=3 else (0.24 if index==2 else 0.16),
		"boss_cooldown_mult":float([1.0,1.0,1.0,0.78,0.58][index])
	}

	if boss:
		var pressure:Dictionary=boss_pressure_adjustment(tier)
		result.health_mult*=float(pressure.health);result.damage_mult*=float(pressure.damage)*RAID_BOSS_DAMAGE_SCALE
		result.boss_cooldown_mult*=float(pressure.cooldown)
	result.make_read_only();_combat_cache[key]=result
	return result
