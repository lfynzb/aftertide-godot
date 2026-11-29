extends SceneTree
const Relics = preload("res://scripts/container_relics.gd")
const Crates = preload("res://scripts/raid_container_art.gd")
const Elemental = preload("res://scripts/elemental.gd")
const Codes = preload("res://scripts/formal_item_codes.gd")
# PCG stream positions that produce each rare result through the complete container pipeline.
const WITNESSES := [
	["medical","medical",2,-4125684858905142412,-4391947521854622614],
	["police","weapons",1,4516213279188021811,3190020455432642053],
	["ammo","weapons",4,-3367089531575245733,-2806473914988555282],
	["tech","electronics",5,8426597010832739573,9176451124553860081],
	["office","cabinet",3,-8752355125142854009,-7679288632271462068]
]
var checks:=0
var errors: Array[String]=[]
func _initialize() -> void:run.call_deferred()
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:errors.append(label)
func run() -> void:
	var catalog:=GameCatalog.collectible_defs()
	for id:String in Relics.definitions():
		var row:Dictionary=catalog[id]
		check(row.zone=="all" and int(row.rarity) in [5,6] and row.value==GameCatalog.item_value({"id":id,"qty":1,"rarity":row.rarity}),id+" codex price")
		check(Codes.index().has(id) and not Codes.index().has(id+".q4"),id+" fixed serial")
	var rng:=RandomNumberGenerator.new()
	for witness:Array in WITNESSES:
		for quality:int in [5,6]:
			rng.state=witness[3+quality-5]
			var drops:=RaidCatalog.roll_loot([],witness[0],"heaven","no_return",rng,10,false,witness[1])
			var matches: Array=[]
			for item in drops:
				var id:=str(item[0]) if item is Array else str(item.id)
				if catalog.get(id,{}).has("container_model"):matches.append(id)
			var group:Dictionary=Relics.MODELS[witness[2]]
			check(matches==[group["red" if quality==5 else "prism"][0]],"actual "+str(witness[0])+"/"+str(quality))
	var world:=IslandWorld.new()
	root.add_child(world)
	for map:String in RaidCatalog.maps():
		world.generate_zone(map,217)
		var ordinary:=0
		var models:Dictionary={}
		for obj in world.objects:
			var model:=Crates.sprite_index(obj,map)
			if Relics.MODELS.has(model):
				ordinary+=1
				models[model]=true
		check(ordinary==Relics.ORDINARY_COUNTS[map] and models.size()==Relics.MODELS.size(),map+" live source counts")
		for tier:String in RaidCatalog.available_tiers(map):
			for depth in (range(11) if tier=="no_return" else [0]):
				var safe_count:int=RaidCatalog.RARE_LOOT_ROUTE_COUNTS[map].x
				var actual:=RaidCatalog.container_relic_rates(map,tier,depth)
				var prior:=RaidCatalog._original_rainbow_collection_drop_rates(map,tier,depth)
				var prism:=RaidCatalog.rainbow_collection_drop_rates(map,tier,depth)
				var local_red:=RaidCatalog.red_collectible_chance(map,tier,depth,"secure")
				var old_red:=local_red+minf(.02,local_red*.10)
				var red:=float(RaidCatalog.common_red_collectible_rule(map,tier,depth,"secure").chance)
				check(absf(pow(1-prior.x,safe_count)-pow(1-prism.x,safe_count)*pow(1-actual.y/Relics.ORDINARY_PRISM_RATE_FACTOR,ordinary))<.000001,map+" increased ordinary prismatic rate")
				check(absf(pow(1-old_red,safe_count)-pow(1-red,safe_count)*pow(1-actual.x/Relics.ORDINARY_RED_RATE_FACTOR,ordinary))<.000001,map+" increased ordinary red rate")
				check(red>local_red and actual.x>actual.y and actual.x+actual.y<1.0,map+" standard red stays above the regional red")
				for source:String in ["secure","signature","boss","medical"]:
					var rate:=RaidCatalog.elemental_core_drop_chance(map,tier,source,depth)
					for night:bool in [true,false]:
						var examples:Array=[]
						# Identical seeded outcome, including quality and day/night selection.
						for seed_value in [63,334,882,1573]:
							RaidCatalog._append_elemental_core(examples,map,tier,source,seed_value,depth,night)
							var expected:=Elemental.drop(seed_value,map+":"+source,rate,night)
							check((examples.is_empty() and expected.is_empty()) or examples==[expected],map+" actual core rate "+source)
							examples.clear()
	print("CONTAINER_RELICS_022 "+JSON.stringify({"checks":checks,"errors":errors}))
	world.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
