extends SceneTree

const Loot = preload("res://scripts/raid_catalog.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Loadout = preload("res://scripts/boss_challenge_loadout.gd")
const Recovery = preload("res://scripts/enemy_recovery.gd")
const Growth = preload("res://scripts/operator_progression.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:return
	failures += 1
	push_error(label)

func run() -> void:
	check_loot_rates()
	check_numbered_red_rolls()
	check_numbered_human_salvage()
	check_secure_case_core_drops()
	check_attribute_material_sources()
	check_common_gold_and_red_collectibles()
	check_weapon_skins()
	await check_equipment_wash()
	print("LOOT_CHIPS_SKINS62 %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_loot_rates() -> void:
	var gold := {"id":"harbor_gold_seal","qty":1,"rarity":4}
	var data: Dictionary = Catalog.items()[gold.id]
	var former := int(float(50000*int(data.size[0])*int(data.size[1]))*float(data.get("value_multiplier",1.0))/30.0)
	check(absf(float(Catalog.item_value(gold))/former-1.5)<.01,"gold collectibles are sold for about 150% of their old price")
	var rates := Loot.map_loot_profile("heaven","no_return")
	var first := Loot.map_loot_profile("heaven","no_return",1)
	var second := Loot.map_loot_profile("heaven","no_return",2)
	var third := Loot.map_loot_profile("heaven","no_return",3)
	var fourth := Loot.map_loot_profile("heaven","no_return",4)
	var fifth := Loot.map_loot_profile("heaven","no_return",5)
	check(is_equal_approx(first.red_chance,rates.red_chance*1.5+.01),"depth 1 adds a percentage point after the secure multiplier")
	check(is_equal_approx(second.red_chance,first.red_chance*2.0) and is_equal_approx(second.limited_red_each,first.limited_red_each*2.0),"depth 2 doubles the limited red pool and its individual item rate")
	check(is_equal_approx(third.rainbow_chip,second.rainbow_chip*2.0),"depth 3 doubles rainbow chip odds")
	check(fourth.rainbow_secure>third.rainbow_secure and fourth.rainbow_boss>third.rainbow_boss and is_equal_approx(fourth.rainbow_chip,third.rainbow_chip*2.0),"depth 4 boosts both rainbow channels")
	check(fifth.rainbow_chip>fourth.rainbow_chip and fifth.rainbow_signature>fourth.rainbow_signature,"depth 5 gives both rainbow channels a further increase")
	check(Loot.map_loot_profile("heaven","black",5)==Loot.map_loot_profile("heaven","black"),"non-No-Return tiers ignore a stray depth value")
	check_numbered_rare_rates()
	var melee := 0
	var gold_remaining := 0
	var material_hits := 0
	var dice := RandomNumberGenerator.new()
	dice.seed=621842
	for iteration in range(2000):
		var samples := Loot._trim_gold_loot([gold.duplicate(true)],"harbor","black",iteration)
		if int(samples[0].rarity)==4:gold_remaining+=1
		var chip := Loot.boss_chip_entry(6,dice)
		if Catalog.plugin_group(chip)=="melee":melee+=1
		if not Loot.special_attribute_material("dam",iteration,"no_return",1,"secure").is_empty():material_hits+=1
	check(gold_remaining>=1630 and gold_remaining<=1770,"about 15% of gold drops shift to purple")
	var catalogue := Catalog.items()
	var plugins := catalogue.keys().filter(func(id):return catalogue[id].kind=="plugin")
	var melee_ids := plugins.filter(func(id):return catalogue[id].get("plugin_group","")=="melee")
	check(melee>0 and float(melee)/2000.0<float(melee_ids.size())/float(plugins.size())*.75,"melee chips remain obtainable with a lower share")
	var secure_chance:=Loot.attribute_material_drop_rates("dam","no_return",1).x
	check(absf(material_hits/2000.0-secure_chance)<.014 and Loot.special_attribute_material("dam",34,"no_return",0,"secure").is_empty(),"numbered high-value safes use the increased role material chance")

func check_numbered_red_rolls() -> void:
	var tier := "no_return"
	for map_id: String in Loot.maps():
		for depth in range(1,Loot.MAX_NO_RETURN_DEPTH+1):
			var bonus := .01*depth
			var scaling := Loot.loot_depth_modifiers(tier,depth)
			var retention := Loot.loot_retention(map_id)
			var base := float(Loot.tier_profile(tier).red_chance)*float(scaling.red)*retention
			check(is_equal_approx(Loot.red_collectible_chance(map_id,tier,depth),base*float(scaling.secure)+bonus),"safe red odds include a point per rank")
			check(is_equal_approx(Loot.red_collectible_chance(map_id,tier,depth,"signature"),base*1.75+bonus),"landmark red odds include a point per rank")
			check(is_equal_approx(Loot.red_collectible_chance(map_id,tier,depth,"boss"),bonus),"ordinary boss red collectible roll gains a point per rank")
			check(is_equal_approx(Loot.rare_medicine_drop_rates("medical",map_id,tier,depth).red,Loot.rare_medicine_drop_rates("medical",map_id,tier).red+bonus),"red medicine gains a point per rank")
	var item_kinds := {"secure":"collectible","weapons":"gun","gear":"equipment","chip":"plugin","ammo":"ammo","medical":"medicine"}
	var differences := {}
	var catalog := Catalog.items()
	var rng := RandomNumberGenerator.new()
	for source: String in item_kinds:
		for depth in [0,Loot.MAX_NO_RETURN_DEPTH]:
			var count := 0
			rng.seed=69420
			for i in range(2500):
				for entry in Loot.roll_loot([],source,"dam",tier,rng,depth):
					var id := str(entry.id) if entry is Dictionary else str(entry[0])
					var quality := int(entry.rarity) if entry is Dictionary else int(entry[2])
					if quality==5 and catalog[id].kind==item_kinds[source]:count+=1
			if depth==0:differences[source]=-count
			else:differences[source]+=count
		check(int(differences[source])>=130,"real top-rank drops give more red loot from "+source)

func check_numbered_human_salvage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=66554
	var catalog:=Catalog.items()
	var old_red:=Vector2i.ZERO
	var new_red:=Vector2i.ZERO
	var correct_metadata:=true
	var unchanged:=true
	for seed_value in range(1400):
		var npc := Loot.enemy_loadout("gunner","heaven","no_return",rng)
		var originals:=npc.duplicate(true)
		var boosted:=npc.duplicate(true)
		var player_round:={"id":"ammo_9mm","qty":1,"rarity":1,"raid_found":1}
		boosted.append(player_round.duplicate(true))
		Recovery.boost_numbered_salvage(boosted,"gunner","heaven","no_return",Loot.MAX_NO_RETURN_DEPTH,seed_value)
		unchanged=unchanged and npc==originals and boosted.back()==player_round
		for item: Dictionary in Recovery.recover_new_enemy_bag(npc,"gunner"):
			if item.rarity!=5:continue
			if catalog[item.id].kind=="gun":old_red.x+=1
			elif catalog[item.id].kind=="ammo":old_red.y+=1
		for item: Dictionary in Recovery.recover_new_enemy_bag(boosted,"gunner"):
			if item.rarity!=5:continue
			if catalog[item.id].kind=="gun":
				new_red.x+=1
				correct_metadata=correct_metadata and int(item.upgrade)==Recovery.recovered_level(int(item.enemy_original_level))
			elif catalog[item.id].kind=="ammo":new_red.y+=1
	check(unchanged,"red salvage only affects NPC loot copies, with player items protected")
	check(correct_metadata and new_red.x-old_red.x>=75 and new_red.y-old_red.y>=75,"red salvage promotes eligible rifles and loose rounds while preserving recovery levels")

func check_secure_case_core_drops() -> void:
	var id := "secure_case_core"
	var definition: Dictionary=Catalog.items()[id]
	check(definition.kind=="talent_material" and definition.rarity==5 and definition.size==[1,1],"expansion core is a red one-slot material")
	check(Catalog.sale_value({"id":id,"qty":1})==500000 and Catalog.sale_value({"id":id,"qty":3})==1500000,"the actual sale price is 500,000 per core")
	check(not ExpeditionState.shop_offers().has(id),"the expansion core is unobtainable from the shop")
	var rank := Loot.MAX_NO_RETURN_DEPTH
	var previous_rate:=Loot.secure_case_core_drop_rate("heaven","no_return",rank-2)
	for depth in [rank-1,rank]:
		var expected:=Loot.secure_case_core_drop_rate("heaven","no_return",depth)
		var observed:=0
		for value in range(5000):
			var core:=Loot.secure_case_core_loot("heaven","no_return",value,depth)
			if not core.is_empty():observed+=1
		check(_chance_close(expected,previous_rate+.02) and absf(observed/5000.0-expected)<.014,"expansion core chance continues its established curve at depth %d"%depth)
		previous_rate=expected
	var rng:=RandomNumberGenerator.new()
	var drops:=0
	var boss_valid:=true
	var only_boss:=true
	for value in range(500):
		rng.seed=6300+value
		var found:=Loot.biological_loot("boss","heaven","no_return",rng,rank).filter(func(entry):return entry.id==id)
		boss_valid=boss_valid and found==Loot.secure_case_core_loot("heaven","no_return",rng.state,rank)
		drops+=found.size()
		for entry in Loot.biological_loot("brute","heaven","no_return",rng,rank):
			only_boss=only_boss and entry.id!=id
		for entry in Loot.roll_loot([],"secure","heaven","no_return",rng,rank):
			var item_id:=str(entry.id) if entry is Dictionary else str(entry[0])
			only_boss=only_boss and item_id!=id
	check(drops>0 and boss_valid,"actual battle-zone boss loot uses the expansion core roll")
	check(only_boss,"infected mobs and high-value safes exclude the expansion core")

func check_attribute_material_sources() -> void:
	var rng:=RandomNumberGenerator.new()
	var stat_ids: Array=Growth.STAT_MATERIALS.values()
	var skill_ids: Array=Growth.MATERIALS.values()
	for zone: String in Growth.MAP_OPERATORS:
		var role: String=Growth.MAP_OPERATORS[zone]
		var expected: String=Growth.STAT_MATERIALS[role]
		var tier: String=Loot.available_tiers(zone)[0]
		var ordinary:=Loot.attribute_material_drop_rates(zone,tier)
		var ranked:=Loot.attribute_material_drop_rates(zone,"no_return",1)
		check(ordinary.x==0.0 and ordinary.y>.01 and ordinary.z>ordinary.y and ranked.x>0.0,"boss and landmark are sources at ordinary tiers, and numbered raids keep secure sources in "+zone)
		var clear:=_attribute_route_chance(zone,tier,0,Loot.RARE_LOOT_ROUTE_COUNTS[zone])
		var reference:=_attribute_route_chance("heaven",tier,0,Loot.RARE_LOOT_ROUTE_COUNTS.heaven)
		check(_chance_close(clear,reference),"ordinary full-clear role material odds are equalized in "+zone)
		var previous:=Loot.attribute_material_drop_rates(zone,"no_return")
		for depth in range(1,Loot.MAX_NO_RETURN_DEPTH+1):
			var current:=Loot.attribute_material_drop_rates(zone,"no_return",depth)
			check(current.x>previous.x and current.y>previous.y and current.z>previous.z,"each material source improves from the previous rank in %s depth %d"%[zone,depth])
			previous=current
		var landmark_hits:=0
		var boss_hits:=0
		var unrelated_hits:=0
		var correct:=true
		for index in range(240):
			rng.seed=8311+index*97
			for source in ["signature","boss","secure","weapons","brute"]:
				var entries: Array
				if source in ["boss","brute"]:
					entries=Loot.enemy_loadout(source,zone,tier,rng)
				else:
					entries=Loot.roll_loot([],source,zone,tier,rng)
				var from_source:=0
				for entry in entries:
					var id:=str(entry.id) if entry is Dictionary else str(entry[0])
					if id in skill_ids:correct=false
					if id not in stat_ids:continue
					from_source+=1
					correct=correct and id==expected and entry is Dictionary and entry.qty==1 and entry.rarity==4
				correct=correct and from_source<=1
				match source:
					"signature":landmark_hits+=from_source
					"boss":boss_hits+=from_source
					_:unrelated_hits+=from_source
		check(correct and landmark_hits>0 and boss_hits>0 and unrelated_hits==0,"real locked crates and zone bosses give only matching stat material in "+zone)

func check_common_gold_and_red_collectibles() -> void:
	var gold_prices := {"gold_ceremonial_goblet":3500,"gold_engraved_spoon":2750,"gold_rtx3090":10000,"gold_harbor_whistle":3250,"gold_pocket_lighter":3000,"gold_blown_i7":4000}
	var red_prices := {"red_rtx5090":480000,"red_dongdong_card":300000,"red_royal_timepiece":180000,"red_ruby_seal":240000,"red_i9":240000}
	for group: Dictionary in [gold_prices,red_prices]:
		var rarity:=4 if group==gold_prices else 5
		for id: String in group:
			var data: Dictionary=Catalog.collectible_defs()[id]
			var entry: Dictionary={"id":id,"qty":1,"rarity":rarity}
			check(data.zone=="all" and data.rarity==rarity and data.value==group[id] and Catalog.sale_value(entry)==group[id],"catalogue and sale agree for "+id)
	var gpu: Dictionary = Catalog.collectible_defs()["rainbow_gpu10090"]
	check(gpu.zone=="all" and gpu.rarity==6 and Catalog.sale_value({"id":"rainbow_gpu10090","qty":1,"rarity":6})==14000000,"the common 10090 GPU keeps its rainbow tier and full sale value")
	var before:=RandomNumberGenerator.new()
	var actual:=RandomNumberGenerator.new()
	for zone: String in Loot.maps():
		var regional := Loot.limited_red_collectible_pool(zone)
		var older_reds: Array=regional
		for tier: String in Loot.available_tiers(zone):
			var rank_limit:=Loot.MAX_NO_RETURN_DEPTH if tier=="no_return" else 0
			for depth in range(rank_limit+1):
				for source in ["secure","signature"]:
					var limited:=Loot.red_collectible_chance(zone,tier,depth,source)
					var rule:=Loot.common_red_collectible_rule(zone,tier,depth,source)
					var ordinary: float=rule.chance
					var limited_piece:=limited/regional.size()
					var ordinary_piece:=ordinary*int(rule.distinct_items)/Catalog.COMMON_RED_COLLECTIBLES.size()
					check(limited_piece<=ordinary_piece,"individual red hierarchy in %s %s %d %s"%[zone,tier,depth,source])
					check(limited<=ordinary and regional.has("stellar_heart") and regional.has("stellar_tear"),"merged red category hierarchy in %s %s %d %s"%[zone,tier,depth,source])
		var preserved:=true
		var independent:=false
		var gold_found:={}
		var red_found:={}
		for source in ["secure","signature"]:
			var rule:=Loot.common_red_collectible_rule(zone,"no_return",8,source)
			var ordinary_hits:=0
			for index in range(750):
				before.seed=16241+index*79
				actual.seed=before.seed
				var generated:=Loot._roll_loot_original([],source,zone,"no_return",before,8)
				var baseline:=Loot._retain_generated_loot(generated,zone,before.state).filter(func(item):return item[0] in older_reds)
				var output:=Loot.roll_loot([],source,zone,"no_return",actual,8)
				var previous_hits:=output.filter(func(item):return item is Array and item[0] in older_reds)
				var extras:=output.filter(func(item):return item is Array and Catalog.COMMON_RED_COLLECTIBLES.has(item[0]))
				var regional_hit:=baseline.any(func(item):return item[0] in regional)
				preserved=preserved and baseline==previous_hits
				if not extras.is_empty():
					ordinary_hits+=1
					independent=independent or not regional_hit
					var distinct:={}
					for entry in extras:
						red_found[entry[0]]=true
						distinct[entry[0]]=true
						preserved=preserved and entry[1]==1 and entry[2]==5
					preserved=preserved and distinct.size()==extras.size() and extras.size()==int(rule.distinct_items)
				for entry in output:
					if entry is Array and gold_prices.has(entry[0]) and entry[2]==4:gold_found[entry[0]]=true
			check(absf(ordinary_hits/750.0-float(rule.chance))<.065,"real boxes roll common reds around the configured chance in "+zone+" "+source)
		check(preserved and independent,"the separate ordinary roll leaves the merged limited roll intact and can hit on its own in "+zone)
		check(gold_found.size()==gold_prices.size() and red_found.size()==Catalog.COMMON_RED_COLLECTIBLES.size(),"natural container loot exposes all common golds and reds in "+zone)
		var gpu_hits := {"secure":0,"boss":0,"signature":0}
		for source: String in gpu_hits:
			actual.seed=910090
			for index in range(12000):
				var rainbow := Loot.rainbow_collection_loot(zone,"no_return",source,actual,10)
				if not rainbow.is_empty() and rainbow[0].id=="rainbow_gpu10090":gpu_hits[source]+=1
		check(gpu_hits.secure>0 and gpu_hits.boss>0 and gpu_hits.signature==0,"10090 drops from safes and field bosses without entering the map-limited rainbow pool in "+zone)

func _attribute_route_chance(map_id: String,tier_id: String,depth: int,counts: Vector4i) -> float:
	var rates:=Loot.attribute_material_drop_rates(map_id,tier_id,depth)
	return 1.0-pow(1.0-rates.x,counts.x)*pow(1.0-rates.y,counts.y)*pow(1.0-rates.z,counts.w)

func check_numbered_rare_rates() -> void:
	var zones:Dictionary={}
	var supply_zones:Dictionary={}
	var world:=IslandWorld.new()
	for map_id:String in Loot.maps():
		world.generate_zone(map_id,139)
		var counts:=Vector4i.ZERO
		counts.w=world.get_spawn_points().filter(func(point:Dictionary):return point.kind=="boss").size()
		var supply:=Vector3i(0,0,counts.w)
		for object:Dictionary in world.objects:
			if object.type!="crate":continue
			match str(object.get("loot_kind","")):
				"secure":counts.x+=1
				"signature":counts.y+=1
				"chip","chips":counts.z+=1
				"ammo","ammunition":supply.x+=1
				"weapon","weapons","police","armory":supply.y+=1
		check(counts==Loot.RARE_LOOT_ROUTE_COUNTS[map_id],"rare balance uses actual route sources in "+map_id)
		check(supply==Loot.RARE_SUPPLY_ROUTE_COUNTS[map_id],"unique supply balance uses actual route sources in "+map_id)
		zones[map_id]=counts
		supply_zones[map_id]=supply
	world.free()
	var map_scales:={"dam":.22,"lab":.40,"harbor":.65,"hell":.82,"heaven":1.0}
	var previous_attribute:=0.0
	for depth in range(1,Loot.MAX_NO_RETURN_DEPTH+1):
		var reference:=_route_drop_odds("heaven",depth,zones.heaven)
		var heaven_supply:Vector3i=supply_zones.heaven
		var reference_ammo:=_full_clear(Loot.rainbow_ammo_rates("heaven","no_return",depth),heaven_supply.x,heaven_supply.z)
		var reference_attachments:=_full_clear(Loot.rainbow_attachment_rates("heaven","no_return",depth),heaven_supply.y,heaven_supply.z)
		check(reference.z>previous_attribute,"full-clear material probability increases at depth %d"%depth)
		previous_attribute=reference.z
		var prior_sources: Array[Vector2] = [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
		for map_id:String in map_scales:
			var odds:=_route_drop_odds(map_id,depth,zones[map_id])
			var map_scale:float=map_scales[map_id]
			check(_chance_close(odds.x,reference.x*map_scale) and _chance_close(odds.y,reference.y*map_scale),"numbered clear rainbow collectible and chip chances scale by map in %s depth %d"%[map_id,depth])
			check(_chance_close(odds.z,reference.z),"numbered clear material chances still match Heaven in %s depth %d"%[map_id,depth])
			var supply:Vector3i=supply_zones[map_id]
			var ammo:=Loot.rainbow_ammo_rates(map_id,"no_return",depth)
			var attachments:=Loot.rainbow_attachment_rates(map_id,"no_return",depth)
			check(_chance_close(_full_clear(ammo,supply.x,supply.z),reference_ammo*map_scale) and _chance_close(_full_clear(attachments,supply.y,supply.z),reference_attachments*map_scale),"numbered rainbow ammo and attachment chances scale by map in %s depth %d"%[map_id,depth])
			check(ammo.x>attachments.x and ammo.y>attachments.y,"both ranked ammo sources increase over the formerly shared supply rates in %s depth %d"%[map_id,depth])
			var source_rates: Array[Vector2] = [Loot.rainbow_collection_drop_rates(map_id,"no_return",depth),Loot.rainbow_chip_drop_rates(map_id,"no_return",depth),ammo,attachments]
			for channel in range(source_rates.size()):
				check(source_rates[channel].x>prior_sources[channel].x and source_rates[channel].y>prior_sources[channel].y,"individual source odds increase on %s at rank %d for rainbow channel %d"%[map_id,depth,channel])
			prior_sources=source_rates
			if depth<=5:
				check(odds.x<=0.03 and odds.y<=0.05,"full-clear rainbow caps hold in %s depth %d"%[map_id,depth])
				continue
			var bonus:=float(depth-5)*.01*map_scale
			var old:=_route_drop_odds(map_id,5,zones[map_id])
			check(_chance_close(odds.x,old.x+bonus) and _chance_close(odds.y,old.y+bonus),"collectible and chip each gain the intended absolute points in %s depth %d"%[map_id,depth])
			var old_ammo:=Loot.rainbow_ammo_rates(map_id,"no_return",5)
			check(_chance_close(_full_clear(ammo,supply.x,supply.z),_full_clear(old_ammo,supply.x,supply.z)+bonus),"rainbow ammo gains the intended absolute points in %s depth %d"%[map_id,depth])
			var old_attachments:=Loot.rainbow_attachment_rates(map_id,"no_return",5)
			check(_chance_close(_full_clear(attachments,supply.y,supply.z),_full_clear(old_attachments,supply.y,supply.z)+bonus),"rainbow attachments gain the intended absolute points in %s depth %d"%[map_id,depth])
		if depth>=6:
			check(is_equal_approx(Loot.field_rainbow_affix_bonus("no_return",depth),float(depth-5)),"field affix also gains percent points at depth %d"%depth)
	check(Loot.field_rainbow_affix_bonus("despair",Loot.MAX_NO_RETURN_DEPTH)==0.0 and Loot.field_rainbow_affix_bonus("no_return",5)==0.0,"field bonus applies only to numbered No Return starting at depth 6")
	var base_supply: Dictionary={"normal":.0005,"confidential":.00075,"black":.001,"despair":.0015,"no_return":.002}
	for map_id: String in map_scales:
		for tier: String in base_supply:
			var chance: float=base_supply[tier]
			var expected:=Vector2(chance,chance*2.0)
			check(Loot.rainbow_ammo_rates(map_id,tier).is_equal_approx(expected*1.65),"both non-numbered ammo sources gain 65%% in %s %s"%[map_id,tier])
			check(Loot.rainbow_attachment_rates(map_id,tier).is_equal_approx(expected),"non-numbered attachment rolls retain original source odds in %s %s"%[map_id,tier])
	check(Loot.rainbow_ammo_rates("heaven","black",Loot.MAX_NO_RETURN_DEPTH).is_equal_approx(Vector2(.00165,.0033)),"rank input outside No Return does not affect the base ammo increase")
	check_rainbow_supply_sources()

func _chance_close(a:float,b:float)->bool:
	return absf(a-b)<0.000001

func _full_clear(rates:Vector2,crates:int,bosses:int)->float:
	return 1.0-pow(1.0-rates.x,crates)*pow(1.0-rates.y,bosses)

func check_rainbow_supply_sources() -> void:
	var rng:=RandomNumberGenerator.new()
	var crate_hits:=0
	var boss_hits:=0
	var forbidden_hits:=0
	var ammo_crate_hits:=0
	var ammo_boss_hits:=0
	var ammo_forbidden_hits:=0
	for index in range(2400):
		rng.seed=139+index*97
		for entry in Loot.roll_loot([],"weapons","heaven","no_return",rng,10):
			if _is_prism(entry):crate_hits+=1
			if _is_rainbow_ammo(entry):ammo_forbidden_hits+=1
		for entry in Loot.biological_loot("boss","heaven","no_return",rng,10):
			if _is_prism(entry):boss_hits+=1
			if _is_rainbow_ammo(entry):ammo_boss_hits+=1
		for entry in Loot.roll_loot([],"ammo","heaven","no_return",rng,10):
			if _is_rainbow_ammo(entry):ammo_crate_hits+=1
		for entry in Loot.roll_loot([],"secure","heaven","no_return",rng,10):
			if _is_prism(entry):forbidden_hits+=1
			if _is_rainbow_ammo(entry):ammo_forbidden_hits+=1
		for entry in Loot.enemy_loadout("elite","heaven","no_return",rng,10):
			if _is_prism(entry) or entry.get("attachments",{}).values().any(func(id):return id in Catalog.PRISM_ATTACHMENTS.values()):forbidden_hits+=1
			if _is_rainbow_ammo(entry):ammo_forbidden_hits+=1
	check(crate_hits>0 and boss_hits>0,"prism attachments spawn in both eligible sources")
	check(forbidden_hits==0,"prism attachments never leak into ordinary enemy or non-weapon crate sources")
	check(ammo_crate_hits>0 and ammo_boss_hits>0,"rainbow ammunition spawns in ammunition crates and field boss loot")
	check(ammo_forbidden_hits==0,"rainbow ammunition stays outside weapon crates, safes, and ordinary enemy loot")

func _is_rainbow_ammo(entry:Variant)->bool:
	var id:=str(entry.get("id","")) if entry is Dictionary else str(entry[0])
	var rarity:=int(entry.get("rarity",0)) if entry is Dictionary else int(entry[2])
	return rarity==Catalog.RAINBOW_AMMO_TIER and Catalog.items().get(id,{}).get("kind","")=="ammo"

func _is_prism(entry:Variant)->bool:
	var id:=str(entry.get("id","")) if entry is Dictionary else str(entry[0])
	if not id in Catalog.PRISM_ATTACHMENTS.values():return false
	var rarity:=int(entry.get("rarity",0)) if entry is Dictionary else int(entry[2])
	return rarity==6 and Catalog.attachment_tier(id)==Catalog.PRISM_ATTACHMENT_TIER

func _route_drop_odds(map_id:String,depth:int,counts:Vector4i)->Vector3:
	var collectible:=Loot.rainbow_collection_drop_rates(map_id,"no_return",depth)
	var chip:=Loot.rainbow_chip_drop_rates(map_id,"no_return",depth)
	return Vector3(
		1.0-pow(1.0-collectible.x,counts.x)*pow(1.0-collectible.y,counts.y+counts.w),
		1.0-pow(1.0-chip.x,counts.x)*pow(1.0-chip.y,counts.y+counts.z+counts.w),
		_attribute_route_chance(map_id,"no_return",depth,counts))

func check_weapon_skins() -> void:
	for series: String in SkinCollection.series_defs():
		var definition: Dictionary=SkinCollection.series_defs()[series]
		var plain := {"id":definition.weapon_id,"upgrade":10,"progression_version":1}
		var normal: Dictionary=plain.merged({"weapon_skin":SkinCollection.preview_skin(series,"blue")})
		normal.weapon_skin.hidden=true
		var hidden: Dictionary=plain.merged({"weapon_skin":SkinCollection.preview_skin(series,definition.hidden_variant)})
		hidden.weapon_skin.hidden=false
		var base: float=Catalog.weapon_stats(plain).damage
		check(is_equal_approx(float(Catalog.weapon_stats(normal).damage),base*1.1) and is_equal_approx(float(Catalog.weapon_stats(hidden).damage),base*1.2),"skin damage derives from actual variant, not a flag: "+series)
		check(is_equal_approx(float(Catalog.weapon_stats(plain).damage),base) and Loadout.weapon_stats(hidden)==Loadout.weapon_stats(plain),"weapon stat cache and normalized challenge kit: "+series)

func check_equipment_wash() -> void:
	var folder := "/tmp/homeward-loot-chips62-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.start_profile(1,false,"洗练验收").is_empty(),"start isolated save")
	game.expedition.credits=10000000
	for case in [["ballistic_helmet","helmet","plugin_armor"],["tactical_rig","rig","plugin_storage"],["hiking_pack","backpack","plugin_compression"]]:
		var host: Dictionary=game.state._entry(case[0],1,3)
		host.upgrade=15
		var chip: Dictionary=game.state._entry(case[2],1,3)
		check(game.state.receive_entry(host) and game.state.receive_entry(chip),"add "+case[1]+" and chip")
		game.state.use_item(host.uid)
		check(str(game.state.equipped[case[1]])==host.uid and game.install_chip(host.uid,chip.uid).ok,"install "+case[1]+" chip")
		var mounted: Array=game.expedition.installed_equipment_chips(game.state,host.uid)
		if mounted.is_empty():continue
		var fixed_roll: Dictionary=mounted[0].plugin_affixes[0].duplicate(true)
		game.hud.base_ui.inspect_installed_chip(host.uid,0)
		game.hud.refresh(.2)
		await process_frame
		var control: Control=game.hud.modal.find_child("InstalledChip_"+case[1]+"_0",true,false)
		check(control!=null,"real workshop can select "+case[1]+" chip")
		var paid: int=game.expedition.credits
		game.reroll_chip(host.uid,0,[0])
		var washed: Array=game.expedition.installed_equipment_chips(game.state,host.uid)
		check(game.expedition.credits<paid and washed[0].plugin_affixes[0]==fixed_roll,"real "+case[1]+" reroll preserves the locked value")
		check(washed[0].plugin_affixes.all(func(affix):return affix.id in Catalog.plugin_affix_pool(washed[0])),"rerolled "+case[1]+" effects remain compatible")
	check(game.load_game(),"reload isolated profile after washes")
	for slot in ["helmet","rig","backpack"]:
		var chips: Array=game.expedition.installed_equipment_chips(game.state,game.state.equipped[slot])
		check(not chips.is_empty() and chips[0].plugin_locks==[0],"persisted "+slot+" chip lock")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.audio.set_process(false)
	await create_timer(.2).timeout
	game.queue_free()
	await process_frame
