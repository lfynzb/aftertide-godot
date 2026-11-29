extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
const Raids = preload("res://scripts/raid_catalog.gd")
const Relics = preload("res://scripts/container_relics.gd")

var checks := 0
var errors: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:errors.append(label)

func close(actual: float,expected: float,label: String) -> void:
	check(absf(actual-expected)<0.000015,"%s (%s; expected %s)"%[label,actual,expected])

func clear_rate(rates: Vector2,counts: Vector2i) -> float:
	return 1.0-pow(1.0-rates.x,counts.x)*pow(1.0-rates.y,counts.y)

func run() -> void:
	check_loot()
	check_updated_pools()
	check_common_salvage()
	check_fixed_cores()
	print("BALANCE025 "+JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))

func check_loot() -> void:
	var reference: Vector4i = Raids.RARE_LOOT_ROUTE_COUNTS.heaven
	var ref_supply: Vector3i = Raids.RARE_SUPPLY_ROUTE_COUNTS.heaven
	var retention := Raids.loot_retention("heaven")
	for map: String in Raids.RAINBOW_CLEAR_MAP_SCALE:
		var route: Vector4i = Raids.RARE_LOOT_ROUTE_COUNTS[map]
		var supply: Vector3i = Raids.RARE_SUPPLY_ROUTE_COUNTS[map]
		var map_scale: float = Raids.RAINBOW_CLEAR_MAP_SCALE[map]
		for depth: int in range(1,11):
			var tier := "no_return"
			var extra := float(maxi(0,depth-5))*0.015
			var label := "%s depth %d"%[map,depth]
			close(Raids.rainbow_route_depth_bonus(map,tier,depth),extra*map_scale,label+" route bonus")
			close(Raids.field_rainbow_affix_bonus(tier,depth),extra*100.0,label+" field rolls")
			var collect: Dictionary = Raids.rainbow_collection_rates(tier,depth)
			var collection_base := clear_rate(Vector2(collect.secure,collect.signature)*retention,Vector2i(reference.x,reference.y+reference.w))
			var collection_rates := Raids.rainbow_collection_drop_rates(map,tier,depth)
			var ordinary := Raids.container_relic_rates(map,tier,depth).y/Relics.ORDINARY_PRISM_RATE_FACTOR
			var ordinary_miss := pow(1.0-ordinary,int(Relics.ORDINARY_COUNTS[map]))
			var current_clear := clear_rate(collection_rates,Vector2i(route.x,route.y+route.w))
			close(1.0-(1.0-current_clear)*ordinary_miss,(collection_base+extra)*map_scale,label+" baseline collectibles before the ordinary-container increase")
			var chip_other := float(Raids.rare_drop_rates(tier,depth).boss_rainbow)
			var chip_secure := chip_other*float(Raids.loot_depth_modifiers(tier,depth).secure)
			var chip_base := clear_rate(Vector2(chip_secure,chip_other)*retention,Vector2i(reference.x,reference.y+reference.z+reference.w))
			close(clear_rate(Raids.rainbow_chip_drop_rates(map,tier,depth),Vector2i(route.x,route.y+route.z+route.w)),(chip_base+extra)*map_scale,label+" chips")
			var ammo_base := clear_rate(Vector2(.002,.004)*Raids.RAINBOW_AMMO_DROP_MULTIPLIER,Vector2i(ref_supply.x,ref_supply.z))
			var part_base := clear_rate(Vector2(.002,.004),Vector2i(ref_supply.y,ref_supply.z))
			close(clear_rate(Raids.rainbow_ammo_rates(map,tier,depth),Vector2i(supply.x,supply.z)),(ammo_base+extra)*map_scale,label+" ammo")
			close(clear_rate(Raids.rainbow_attachment_rates(map,tier,depth),Vector2i(supply.y,supply.z)),(part_base+extra)*map_scale,label+" attachments")

func check_updated_pools() -> void:
	var tier := "no_return"
	for map: String in Raids.maps():
		var previous := Raids.rainbow_collection_clear_chance(map,tier)
		var limited := Raids.limited_red_collectible_pool(map)
		check(Raids.SHARED_LIMITED_RED.all(func(id):return id in limited) and limited.size()==Raids.maps()[map].red_ids.size()+2,map+" uniform merged pool")
		for depth in range(1,Raids.MAX_NO_RETURN_DEPTH+1):
			var chance := Raids.rainbow_collection_clear_chance(map,tier,depth)
			check(chance>previous,map+" progressive non-car rainbow clear odds "+str(depth))
			previous=chance
		for active_tier: String in Raids.available_tiers(map):
			for depth: int in (range(Raids.MAX_NO_RETURN_DEPTH+1) if active_tier==tier else [0]):
				var baseline := Raids.rainbow_collection_drop_rates(map,active_tier,depth,true)
				for source: String in ["secure","signature","boss"]:
					var old_pool := baseline.x if source=="secure" else baseline.y
					var common: Dictionary = Raids.common_red_collectible_rule(map,active_tier,depth,source)
					var limited_chance := Raids.red_collectible_chance(map,active_tier,depth,source)
					check(float(common.chance)>=limited_chance,map+" common red pool stays attainable "+source)
					check(float(common.chance)*int(common.distinct_items)/Catalog.COMMON_RED_COLLECTIBLES.size()>=limited_chance/limited.size(),map+" common red single item rate "+source)
					close(Raids.elemental_core_drop_chance(map,active_tier,source,depth),2.0*old_pool if active_tier==tier else 0.0,map+" core double baseline "+source)
					close(Raids.rainbow_car_drop_chance(map,active_tier,source,depth),2.0*old_pool if source!="signature" else 0.0,map+" car tenfold former 20% share "+source)
		if map in ["hell","heaven"]:
			for depth in range(Raids.MAX_NO_RETURN_DEPTH+1):
				var final := Raids.final_boss_red_pool_rates(map,tier,depth)
				check(final.x<=final.y and final.x+final.y>=0.999999,map+" final boss guarantee and order")
			var fallback_hits := { "common":0, "limited":0 }
			for seed_value in range(1000):
				var previous_loot: Array = []
				Raids.ensure_boss_red_collectible(previous_loot,map,seed_value)
				Raids.ensure_boss_red_collectible(previous_loot,map,seed_value+1)
				var id: String = previous_loot[0].id
				check(previous_loot.size()==1 and int(previous_loot[0].rarity)==5,map+" guarantee only once")
				if id in limited:fallback_hits.limited+=1
				elif Catalog.COMMON_RED_COLLECTIBLES.has(id):fallback_hits.common+=1
			check(fallback_hits.common>fallback_hits.limited and fallback_hits.common+fallback_hits.limited==1000,map+" common fallback remains more frequent")
	for map: String in ["dam","lab","harbor","hell","heaven"]:
		var field_hits := 0
		for seed_value in range(1200):
			var drops: Array = []
			Raids._append_car_loot(drops,map,"no_return","boss",seed_value,10)
			for entry: Dictionary in drops:
				if int(entry.rarity)==6:
					check(Catalog.items()[entry.id].car_model,map+" independent rainbow item is a car")
					field_hits+=1
		check(field_hits>0,map+" rainbow car exists in the actual field drop path")

func check_common_salvage() -> void:
	var art := preload("res://scripts/item_art.gd")
	var ids: Array = art.COMMON_SALVAGE_SPRITES
	var entries := Catalog.collectible_defs()
	check(ids.size()==12 and Relics.COMMON_RED_IDS.size()==6,"six new gold models and six new red models")
	for id: String in ids:
		var data: Dictionary = entries[id]
		var grade := 5 if id in Relics.COMMON_RED_IDS else 4
		check(data.zone=="all" and data.rarity==grade and data.value>0,id+" collectible catalogue")
		close(data.value,Catalog.item_value({"id":id,"qty":1,"rarity":grade}),id+" actual sale value")
	var crate_witnesses := [
		-5669282743470282873,-8617039834556852240,1501151922103916911,4577588752243217687,
		9186305543889042331,1501151922103916911,-2416896959103061090,-7971674899957143164,
		4112025779433592826,5165455919437772740,6834201106231295287,1904887293286579417,
	]
	var rng:=RandomNumberGenerator.new()
	for index in ids.size():
		rng.state=crate_witnesses[index]
		var drops:=Raids.roll_loot([],"office","heaven","no_return",rng,10,false,"cabinet")
		check(drops.any(func(entry):return (entry.id if entry is Dictionary else entry[0])==ids[index]),
			str(ids[index])+" appears in a real ordinary crate")
	var ordinary_chances := Vector2(.10,.01)
	for model: int in Relics.MODELS:
		for index in Relics.COMMON_RED_IDS.size():
			var shared_roll := (float(index)+0.5)/Relics.COMMON_RED_IDS.size()
			var red_slice := lerpf(Relics.MODEL_RED_SHARE+Relics.SHARED_RED_SHARE,1.0,shared_roll)
			var token := Relics.item_for_roll(model,ordinary_chances,ordinary_chances.y+ordinary_chances.x*red_slice)
			check(token==[Relics.COMMON_RED_IDS[index],1,5],"ordinary container can yield "+Relics.COMMON_RED_IDS[index])
	var baseline := Raids.quality_weights("no_return")
	var last_gold := float(baseline[4])
	for rank in range(Raids.MAX_NO_RETURN_DEPTH+1):
		var weights := Raids.field_container_quality_weights("no_return",rank)
		for grade in range(4):
			check(float(weights[grade])<=float(baseline[grade]),"basic rarity shrinks at rank "+str(rank))
		close(float(weights.reduce(func(sum, value):return sum+value,0.0)),1.0,"all container odds sum to one")
		close(float(weights[5]),float(baseline[5]),"core equipment red weight conserved")
		check(float(weights[4])>last_gold,"progressively more gold weight")
		last_gold=float(weights[4])
	var crate := [["gold_salvage_satellite_model",1,4]]
	check(Raids.ensure_container_basics(crate,"household","lab","no_return",540)==crate,"valuable haul skips ordinary filler")
	check(Raids.ensure_container_basics([],"household","lab","no_return",540).size()==1,"empty high tier crate still receives one item")

func check_fixed_cores() -> void:
	for id: String in Catalog.items():
		var data: Dictionary = Catalog.items()[id]
		if data.kind=="plugin":
			for rarity: int in [5,6]:
				var core := {"id":id,"rarity":rarity}
				var tooltip := Catalog.plugin_core_description(core)
				check(not tooltip.is_empty() and not tooltip.contains("%"),id+" fixed core label "+str(rarity))
				for key: String in Catalog.plugin_core_stats(core):
					check(Catalog.STAT_CHANGE_FIELDS.has(key),id+" mapped stat "+key)
			check(not str(data.desc).contains("%"),id+" catalog description")
		elif data.kind=="attachment":
			check(not data.mods.has("cooldown"),id+" attachment uses fixed interval")
	# Mount the same chip on very different gun models, with and without level bonuses.
	for level: int in [0,25]:
		for model: String in ["m4a1","barrett_m82"]:
			var plain := {"id":model,"upgrade":level,"progression_version":1}
			var reference := Catalog.weapon_stats(plain)
			for grade: int in [5,6]:
				var chip := {"id":"plugin_speed","rarity":grade,"plugin_affixes":neutral_rolls("damage",grade)}
				var host := plain.merged({"plugins":[chip.id],"plugin_instances":[chip]})
				var amount := float(Catalog.plugin_core_stats(chip).cooldown_flat)
				close(Catalog.weapon_stats(host).cooldown-reference.cooldown,amount,model+" fixed interval "+str(grade))
			check(not Catalog.enhancement_description(plain).contains("%"),model+" reinforcement detail")
	var gun := {"id":"m4a1","upgrade":25,"progression_version":1}
	var attached := gun.merged({"attachments":{"muzzle":"compensator","grip":"vertical_grip"}})
	close(Catalog.weapon_stats(attached).cooldown-Catalog.weapon_stats(gun).cooldown,-0.044,"Attachments add seconds independently of reinforcement")
	var blade := {"id":"spear","upgrade":0,"progression_version":1}
	var fast_blade := blade.merged({"plugins":["plugin_melee_speed"],"plugin_instances":[{"id":"plugin_melee_speed","rarity":5,"plugin_affixes":neutral_rolls("melee_impact",5)}]})
	close(Catalog.weapon_stats(fast_blade).cooldown-Catalog.weapon_stats(blade).cooldown,-0.08,"Melee core uses fixed seconds")
	var vest := {"id":"plate_carrier","upgrade":20,"progression_version":1}
	var plated := vest.merged({"plugins":["plugin_armor"],"plugin_instances":[{"id":"plugin_armor","rarity":5,"plugin_affixes":neutral_rolls("damage_reduction",5)}]})
	close(Catalog.armor_rating(Catalog.armor_protection(plated))-Catalog.armor_rating(Catalog.armor_protection(vest)),30.0,"Armor chip adds fixed protection points")
	check(not Catalog.enhancement_description(plated).contains("%"),"Armor reinforcement detail")


func neutral_rolls(id: String,grade: int) -> Array:
	var rolls: Array = []
	for i in range(grade+1):
		rolls.append({"id":id,"rarity":grade,"value":float(Catalog.affixes()[id].min)})
	return rolls
