class_name EnemyRecovery33
extends RefCounted
## Salvage is a copy-only death operation; combat equipment is never changed here.
const Catalog=preload("res://scripts/catalog.gd")
const RaidData=preload("res://scripts/raid_catalog.gd")
const VERSION:int=33

static func recovered_level(original:int)->int:
	var level:int=clampi(original,0,100)
	var loss:int=clampi(floori(level*0.4),10,50)
	return clampi(level-loss,0,50)

static func player_owned(entry:Dictionary)->bool:
	return bool(entry.get("_container_player_item",false)) or entry.has("saved_item") or int(entry.get("raid_found",0))>0 or int(entry.get("raid_extracted",0))>0

static func boost_numbered_salvage(items: Array,kind: String,map_id: String,tier_id: String,depth: int,seed_value: int) -> void:
	var bonus:=RaidData.red_item_bonus(tier_id,depth)
	if bonus<=0.0 or not RaidData.is_human(kind):return
	var weights:=RaidData.quality_weights(tier_id)
	var old_ammo_chance:=float(weights[5])+float(weights[4] if RaidData.is_elite_gunner(kind) else 0.0)
	var red_level:=Catalog.level_for_quality(5)
	var level_cap:=RaidData.field_level_cap(map_id)
	var original_level:=red_level
	while original_level<=level_cap and recovered_level(original_level)<red_level:
		original_level+=1
	var red_fraction:=float(level_cap-original_level+1)/float(level_cap-red_level+1)
	var equipment_chance:=bonus/(1.0-old_ammo_chance*red_fraction)
	var ammo_chance:=bonus/(1.0-old_ammo_chance)
	var random:=RandomNumberGenerator.new()
	random.seed=seed_value^0x366912
	for item: Dictionary in items:
		if player_owned(item) or int(item.get("rarity",0))>=6:continue
		var data: Dictionary=Catalog.items().get(str(item.get("id","")),{})
		if data.get("kind","")=="ammo" and int(item.get("rarity",0))<5:
			if random.randf()<ammo_chance:item.rarity=5
		elif original_level<=level_cap and Catalog.enhancement_eligible(item) and recovered_level(Catalog.progression_level(item))<red_level:
			if random.randf()>=equipment_chance:continue
			item.upgrade=random.randi_range(original_level,level_cap)
			Catalog.normalize_enhancement(item,random,RaidData.field_rainbow_affix_bonus(tier_id,depth))

static func recover_item(source:Dictionary)->Dictionary:
	var item:Dictionary=source.duplicate(true)
	var result:Dictionary={"item":item,"overflow":[],"changed":false}
	if player_owned(item) or int(item.get("enemy_recovery_version",0))>=VERSION or not Catalog.enhancement_eligible(item):return result
	var original:int=Catalog.progression_level(item)
	var level:int=recovered_level(original)
	item.upgrade=level;item.progression_version=1
	# An enemy's old unlocked slots cannot carry high-level bonuses into lower salvage.
	item.legacy_affix_slots=0
	Catalog.normalize_enhancement(item)
	item.enemy_recovery_version=VERSION
	item.enemy_original_level=original
	item.enemy_recovered_level=level
	item.enemy_recovery_loss=original-level
	var definition:Dictionary=Catalog.items().get(str(item.get("id","")),{})
	if definition.get("kind","")=="gun":
		var loaded:int=maxi(0,int(item.get("ammo",0)))
		var capacity:int=maxi(0,int(Catalog.weapon_stats(item).get("magazine",0)))
		item.ammo=mini(loaded,capacity)
		if loaded>capacity and not bool(item.get("forge_internal_ammo",false)):
			result.overflow.append({"id":str(definition.ammo_type),"qty":loaded-capacity,"rarity":clampi(int(item.get("ammo_rarity",0)),0,Catalog.RAINBOW_AMMO_TIER),"enemy_recovery_version":VERSION})
	result.changed=true
	return result

static func recover_contents(source:Array)->Array:
	var contents:Array=[]
	for entry in source:
		if not entry is Dictionary:
			contents.append(entry.duplicate(true) if entry is Array else entry)
			continue
		var recovered:Dictionary=recover_item(entry)
		contents.append(recovered.item)
		contents.append_array(recovered.overflow)
	return contents

static func recover_new_enemy_bag(source: Array,kind: String) -> Array:
	var recovered := recover_contents(source)
	if not RaidData.is_human(kind):
		return recovered
	var loose_remaining := RaidData.enemy_salvage_reserve(kind).y
	var contents: Array = []
	for item in recovered:
		if item is Dictionary and not player_owned(item):
			var definition: Dictionary = Catalog.items().get(item.get("id",""),{})
			match definition.get("kind",""):
				"gun":
					item.ammo=clampi(int(item.get("ammo",0)),0,RaidData.enemy_salvage_magazine(item.id))
				"ammo":
					# Magazine overflow and old physical reserves share the same cap.
					item.qty=clampi(int(item.get("qty",0)),0,loose_remaining)
					if item.qty==0:continue
					loose_remaining-=int(item.qty)
		contents.append(item)
	return contents

static func is_enemy_bag(object:Dictionary)->bool:
	return bool(object.get("dynamic_loot",false)) and str(object.get("id","")).begins_with("raid_bag_")

static func migrate_bag(object:Dictionary,map_id:String="")->bool:
	if not is_enemy_bag(object) or int(object.get("enemy_recovery_version",0))>=VERSION or not object.get("contents",[]) is Array:return false
	var source:Array=object.get("contents",[]).duplicate(true)
	var original_npc:Array=[]
	for entry in source:
		if entry is Dictionary and not player_owned(entry) and int(entry.get("enemy_recovery_version",0))<VERSION:original_npc.append(entry)
	# Keep the 3.2 map/model correction for legacy NPC guns. A non-normal tier
	# deliberately excludes the live-enemy +19 cap: salvage uses its original level.
	if map_id in ["dam","lab","harbor"]:
		var before:Array=original_npc.duplicate(true)
		RaidData.enforce_enemy_loadout_limits({"kind":"gunner","loadout":original_npc},"black",map_id)
		for index in original_npc.size():
			var old:Dictionary=before[index];var item:Dictionary=original_npc[index]
			if Catalog.items().get(str(old.get("id","")),{}).get("kind","")!="gun":continue
			# Normalize the new magazine only once in recover_item, where overflow
			# becomes physical ammunition rather than disappearing during model repair.
			item.ammo=maxi(0,int(old.get("ammo",0)))
			for slot in old.get("attachments",{}):
				if item.get("attachments",{}).has(slot):continue
				var part_id:String=str(old.attachments[slot])
				if not Catalog.items().has(part_id):continue
				source.append({"id":part_id,"qty":1,"rarity":int(old.get("attachment_rarities",{}).get(slot,0)),"favorite":bool(old.get("attachment_favorites",{}).get(slot,false)),"enemy_recovery_version":VERSION})
	object.contents=recover_contents(source)
	object.enemy_recovery_version=VERSION
	return true
