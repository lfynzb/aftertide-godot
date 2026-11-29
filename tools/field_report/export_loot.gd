extends SceneTree
const Raid = preload("res://scripts/raid_catalog.gd")
const Relics = preload("res://scripts/container_relics.gd")
const Crates = preload("res://scripts/raid_container_art.gd")
const Cars = preload("res://scripts/car_collectibles.gd")
const Operators = preload("res://scripts/operator_progression.gd")
const World = preload("res://scripts/world.gd")
const Chapters = preload("res://scripts/forge_chapters.gd")
const Rooms = preload("res://scripts/forge_rooms.gd")

func _initialize() -> void:
	run.call_deferred()

func combined(sources: Dictionary, counts: Dictionary) -> float:
	var miss := 1.0
	for key: String in sources:
		miss*=pow(1.0-float(sources[key]),int(counts.get(key,0)))
	return 1.0-miss

func average_hit(probability: float, first: int, last: int) -> float:
	var result := 0.0
	for n in range(first,last+1):result+=1.0-pow(1.0-probability,n)
	return result/float(last-first+1)
	
func tally(map: String,tier: String,depth: int,counts: Dictionary) -> Dictionary:
	var chips := Raid.rainbow_chip_drop_rates(map,tier,depth)
	var ammo := Raid.rainbow_ammo_rates(map,tier,depth)
	var parts := Raid.rainbow_attachment_rates(map,tier,depth)
	var ordinary := Raid.container_relic_rates(map,tier,depth)
	var attributes := Raid.attribute_material_drop_rates(map,tier,depth)
	var reanimated := int(tier=="no_return" and map in ["hell","heaven"])
	var sources := {
		"rainbow_noncar":{"ordinary":ordinary.y},
		"rainbow_chip":{"safe":chips.x,"signature":chips.y,"boss":chips.y,"chip":chips.y},
		"rainbow_ammo":{"ammo":ammo.x,"boss":ammo.y},
		"rainbow_attachment":{"weapon":parts.x,"boss":parts.y},
		"element_core":{},
		"rainbow_car":{},
		"car_red":{},
		"car_gold":{},
		"attribute_material":{"safe":attributes.x,"signature":attributes.y,"boss":attributes.z},
		"red_regional":{},
		"red_collectible":{},
		"red_common":{},
		"red_medicine":{},
		"gold_medicine":{},
		"rainbow_medicine":{},
		"safe_expansion_core":{},
	}
	for source: String in ["secure","signature","boss"]:
		var label := "safe" if source=="secure" else source
		var car := Cars.drop_chances(tier,source,depth)
		sources.car_gold[label]=car.x
		sources.car_red[label]=car.y
		sources.rainbow_noncar[label]=Raid.rainbow_collectible_drop_chance(map,tier,source,depth)
		sources.element_core[label]=Raid.elemental_core_drop_chance(map,tier,source,depth)
		if source!="signature":sources.rainbow_car[label]=Raid.rainbow_car_drop_chance(map,tier,source,depth)
		sources.red_regional[label]=Raid.red_collectible_chance(map,tier,depth,source)
		sources.red_common[label]=Raid.common_red_collectible_rule(map,tier,depth,source).chance
		sources.red_collectible[label]=1.0-(1.0-sources.red_regional[label])*(1.0-sources.red_common[label])
	sources.safe_expansion_core.boss=Raid.secure_case_core_drop_rate(map,tier,depth)
	sources.red_common.ordinary=ordinary.x
	sources.red_collectible.ordinary=ordinary.x
	if reanimated:
		var final_red:=Raid.final_boss_red_pool_rates(map,tier,depth)
		sources.red_regional.reborn_boss=final_red.x
		sources.red_common.reborn_boss=final_red.y
		sources.red_collectible.reborn_boss=1.0
	for source: String in ["secure","signature","medical"]:
		var label := "safe" if source=="secure" else source
		var med:=Raid.rare_medicine_drop_rates(source,map,tier,depth)
		sources.gold_medicine[label]=med.gold
		sources.red_medicine[label]=med.red
		sources.rainbow_medicine[label]=med.rainbow
	var raw_weights := Raid.field_container_quality_weights(tier,depth)
	var boss_weights := Raid.quality_weights(tier)
	var gold_draw := float(raw_weights[4])+float(raw_weights[5])
	var boosted_draw := gold_draw+float(raw_weights[3])
	var boss_gold_draw := float(boss_weights[3])+float(boss_weights[4])+float(boss_weights[5])
	var kept_gold := Raid.loot_retention(map)*(Raid.GOLD_LOOT_RETENTION if Raid._reduced_gold_tier(tier) else 1.0)
	var ordinary_gold := gold_draw*kept_gold
	var safe_gold := average_hit(ordinary_gold,2,3) if depth==0 else (1.0-pow(1.0-ordinary_gold,3))*.5 + average_hit(ordinary_gold,4,5)*.5
	sources.gold_collectible={
		"safe":safe_gold,
		"signature":average_hit(boosted_draw*kept_gold,4,6),
		"boss":boss_gold_draw*average_hit(kept_gold,4,7),
		"ordinary_basic":average_hit(ordinary_gold,1,2),
	}
	var actual_counts := counts.merged({},true)
	var clear := {}
	for category: String in sources:
		actual_counts.boss=int(counts.boss)-reanimated if sources[category].has("reborn_boss") else int(counts.boss)
		actual_counts.reborn_boss=reanimated
		clear[category]=combined(sources[category],actual_counts)
	var deep_red := .0135+.0015*(depth-1) if depth>0 else 0.0
	var deep_rainbow := .00045+.00010*(depth-1) if depth>0 else 0.0
	var night_treasure := {"safe":.37,"signature":.48,"boss":.72,"night_enemy":.20,"ordinary":.12}
	var night_red := {}
	var night_local_red := {}
	for source: String in night_treasure:
		night_red[source]=float(night_treasure[source])*(.025+float(depth)*.008)
		night_local_red[source]=night_red[source]*.45
	var expected := 0.0
	for source: String in sources.element_core:expected += float(sources.element_core[source]) * int(counts.get(source,0))
	return {"map":map,"tier":tier,"depth":depth,"label":Raid.tier_label(tier,depth),"clear":clear,"sources":sources,
		"expected_core":expected,
		"night":{"chest_boss_clear_red_treasure":1.0-(1.0-combined(night_red,{"safe":counts.safe,"signature":counts.signature,"boss":counts.boss}))*pow(1.0-float(night_red.ordinary),int(counts.crates)-int(counts.safe)-int(counts.signature)),"bonus_treasure":night_treasure,"red_treasure":night_red,"red_regional_night":night_local_red,
			"dark_core_each_source":{"safe":float(sources.element_core.safe)/5.0,"signature":float(sources.element_core.signature)/5.0,"boss":float(sources.element_core.boss)/5.0}},
		"special":{"deep_enemy_red":deep_red,"deep_enemy_rainbow":deep_rainbow,
			"rainbow_affix_field_bonus":Raid.field_rainbow_affix_bonus(tier,depth)/100.0}}

func run() -> void:
	var result:={"version":ProjectSettings.get_setting("application/config/version"),"maps":{},"rows":[]}
	var world:=World.new()
	root.add_child(world)
	for map: String in ["dam","lab","harbor","hell","heaven"]:
		world.generate_zone(map,217)
		var counts: Dictionary={"safe":0,"signature":0,"boss":0,"chip":0,"ordinary":0,"ammo":0,"weapon":0,"medical":0,"ordinary_basic":0,"crates":0}
		for entry: Dictionary in world.objects:
			if entry.get("type","")!="crate":continue
			var source:=str(entry.get("loot_kind",""))
			counts.crates+=1
			if source not in Raid.WEAPON_CRATE_KINDS+["chip","chips","ammo","ammunition","medical","medicine","gear","armor","equipment","wardrobe","secure","signature"]:
				counts.ordinary_basic+=1
			if Crates.COMMON_SPRITES.has(source) and Relics.MODELS.has(Crates.sprite_index(entry,map)):counts.ordinary+=1
			if source=="secure":counts.safe+=1
			if source=="signature":counts.signature+=1
			if source in ["chips","chip"]:counts.chip+=1
			if source in ["ammo","ammunition"]:counts.ammo+=1
			if source in Raid.WEAPON_CRATE_KINDS:counts.weapon+=1
			if source in ["medical","medicine"]:counts.medical+=1
		var bosses:Array=[]
		for spawn: Dictionary in world._spawns:
			if spawn.kind=="boss":bosses.append(spawn.boss_variant)
		counts.boss=bosses.size()
		var growth_item: String = Operators.STAT_MATERIALS[Operators.MAP_OPERATORS[map]]
		result.maps[map]={"name":Raid.maps()[map].name,"counts":counts,"bosses":bosses,
			"attribute_material":GameCatalog.items()[growth_item].name,"rainbow_scale":Raid.RAINBOW_CLEAR_MAP_SCALE[map],
			"retention":Raid.loot_retention(map)}
		var chapters: Array = []
		for depth in range(1,11):
			var spec := Chapters.entry(map,depth)
			var catalog := GameCatalog.items()
			chapters.append({"title":spec.title,"night":spec.night,"gun":catalog.get(spec.gun,{}).get("name",""),
				"reward":Chapters.reward_labels(catalog,map,depth)})
		var rooms: Array = []
		for depth in [5,10]:
			rooms.append(Rooms.profile(Rooms.boss_id(map,depth)).name)
		result.maps[map].forge = {"chapters":chapters,"rooms":rooms,"surface":counts.boss}
		for tier: String in Raid.available_tiers(map):
			var max_depth:=Raid.MAX_NO_RETURN_DEPTH if tier=="no_return" else 0
			for depth in range(max_depth+1):result.rows.append(tally(map,tier,depth,counts))
	var args:=OS.get_cmdline_user_args()
	var output_dir:=str(args[0]) if not args.is_empty() else OS.get_temp_dir()
	DirAccess.make_dir_recursive_absolute(output_dir)
	var file:=FileAccess.open(output_dir.path_join("loot.json"),FileAccess.WRITE)
	if file==null:
		push_error("Could not write field loot report: "+output_dir)
		quit(1)
		return
	file.store_string(JSON.stringify(result,"",false,true))
	file.close()
	world.queue_free()
	await process_frame
	quit()
