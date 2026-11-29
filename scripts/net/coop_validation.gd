class_name CoopValidation
extends RefCounted
## Admission checks only. Never repairs, normalizes, executes, or mutates network data.
## Local save migration remains the owner's responsibility before sending a loadout.
const Catalog=preload("res://scripts/catalog.gd")
const State=preload("res://scripts/survival.gd")
const Skins=preload("res://scripts/skins.gd")
const SLOTS=["weapon","secondary","helmet","vest","backpack","rig","legs"]
const MAX_ITEMS:int=500
const MAX_NODES:int=60000
const MAX_DEPTH:int=12
const MAX_COUNTER:int=9007199254740990

static func valid_loadout(data)->bool:
	if not data is Dictionary or not _tree(data,[0],0):return false
	if not data.get("inventory") is Array or data.inventory.size()>MAX_ITEMS or not data.get("equipped") is Dictionary:return false
	var mode: Variant=data.get("progression_mode","classic")
	if mode not in ["classic","extraction","dungeon"]:return false
	var new_growth:bool=mode=="extraction" and _integer(data.get("skill_schema",0),3,MAX_COUNTER)
	var stamina:Dictionary=State.EXPEDITION_SKILLS.stamina
	var health:Dictionary=State.EXPEDITION_SKILLS.health
	var stamina_ceiling:float=100.0+float(stamina.max)*float(stamina.gain) if new_growth else 175.0
	var health_ceiling:float=100.0+float(health.max)*float(health.gain) if new_growth else 300.0
	for key in ["health","stamina","shield","day_time"]:
		var ceiling:float={"health":health_ceiling,"stamina":stamina_ceiling,"shield":5000.0,"day_time":100000000.0}[key]
		if data.has(key) and not _number(data[key],0,ceiling):return false
	if data.has("shield_recharge_delay") and not _number(data.shield_recharge_delay,0,2.4):return false
	for key in ["version","skill_schema","level","xp","skill_points","next_uid"]:
		if data.has(key) and not _integer(data[key],1 if key in ["level","next_uid"] else 0,MAX_COUNTER):return false
	if data.has("auto_organize") and not data.auto_organize is bool:return false
	if data.has("uid_prefix") and not _text(data.uid_prefix,100,true):return false
	if data.get("active_weapon_slot","weapon") not in ["weapon","secondary"]:return false
	if not data.get("skills",{}) is Dictionary or not data.get("flags",{}) is Dictionary or not data.get("buffs",{}) is Dictionary:return false
	for key in data.get("skills",{}):
		var current_branch: bool = new_growth and State.EXPEDITION_SKILLS.has(key)
		if not current_branch and key not in ["carry","melee","health","stamina","speed","recovery"]:return false
		var cap: int=int(State.EXPEDITION_SKILLS[key].max) if current_branch else 20 if key=="health" else 5
		if not _integer(data.skills[key],0,cap):return false
	if data.get("flags",{}).has("day") and not _integer(data.flags.day,0,100000000):return false
	for key in data.get("buffs",{}):
		if not data.buffs[key] is Dictionary:return false
		var buff:Dictionary=data.buffs[key]
		var id = buff.get("item_id",key)
		if not _text(id,80):return false
		var medicine: Dictionary=Catalog.items().get(id,{})
		if medicine.get("kind","")!="medicine" or medicine.get("buff","")!=key:return false
		if not _number(buff.get("remaining"),0,float(medicine.duration)):return false
		if buff.has("name") and not _text(buff.name,100,true):return false
	var ids:Dictionary={};var all_uids:Dictionary={}
	for entry in data.inventory:
		if not _item(entry,all_uids,false):return false
		ids[entry.uid]=entry
	var equipped_ids:Dictionary={}
	for slot in data.equipped:
		if slot not in SLOTS or not _text(data.equipped[slot],180,true):return false
		var uid:String=data.equipped[slot]
		if uid=="":continue
		if not ids.has(uid) or equipped_ids.has(uid):return false
		if Catalog.items()[ids[uid].id].get("slot","")!=("weapon" if slot=="secondary" else slot):return false
		equipped_ids[uid]=true
	# Safe primitives and all stat-bearing nested fields have now been checked.
	# Reuse the real layout rules, without deserialize/reset/auto-sort or UID allocation.
	var probe:=State.new();probe.inventory=data.inventory;probe.equipped=data.equipped
	var bounds:Vector2i=probe.grid_size()
	for entry in data.inventory:
		if equipped_ids.has(entry.uid):
			if int(entry.grid_x)!=-1 or int(entry.grid_y)!=-1:return false
		elif not probe._fits(entry,Vector2i(int(entry.grid_x),int(entry.grid_y)),entry.get("rotated",false),probe.inventory,probe.equipped,bounds):return false
	return true

static func _item(entry,seen:Dictionary,installed:bool)->bool:
	if not entry is Dictionary or not _text(entry.get("id"),100) or not Catalog.items().has(entry.id):return false
	var definition:Dictionary=Catalog.items()[entry.id];var kind:String=definition.kind
	if entry.has("workshop_body_cap_nominal") and (kind not in ["gun","melee"] or not _integer(entry.workshop_body_cap_nominal,0,Catalog.WORKSHOP_BODY_CAP_MAX)):return false
	if installed and kind!="plugin":return false
	if not _integer(entry.get("qty",1),1,1 if installed else int(definition.stack_max)):return false
	if not _integer(entry.get("rarity",0),0,6):return false
	if entry.has("uid"):
		if not _text(entry.uid,180) or seen.has(entry.uid):return false
		seen[entry.uid]=true
	elif not installed:return false
	for key in ["rotated","favorite","expanded","bound","legacy_host_group","_collection_discovered","_container_player_item","relic_resale_current","forge_internal_ammo"]:
		if entry.has(key) and not entry[key] is bool:return false
	if bool(entry.get("forge_internal_ammo",false)) and not Catalog.ForgeGear.uses_internal_magazine(Catalog.items()[entry.id]):return false
	for key in ["upgrade","legacy_affix_slots","bag_expansions","plugin_legacy_slots","ammo","ammo_rarity","preferred_ammo_rarity","progression_version","chip_group_version","chip_roll_version","enemy_recovery_version","enemy_original_level","raid_found","raid_extracted","currency_version"]:
		var maximum:int=MAX_COUNTER
		if key in ["upgrade","enemy_original_level"]:maximum=100
		elif key=="legacy_affix_slots":maximum=5
		elif key in ["ammo_rarity","preferred_ammo_rarity"]:maximum=Catalog.RAINBOW_AMMO_TIER
		elif key=="bag_expansions":maximum=2
		elif key=="plugin_legacy_slots":maximum=7
		elif key=="ammo":maximum=10000
		if entry.has(key) and not _integer(entry[key],-1 if key=="preferred_ammo_rarity" else 0,maximum):return false
	if not installed:
		if not _integer(entry.get("grid_x"),-1,31) or not _integer(entry.get("grid_y"),-1,63):return false
	elif entry.has("grid_x") or entry.has("grid_y"):
		if not _integer(entry.get("grid_x",-2),-2,31) or not _integer(entry.get("grid_y",-2),-2,63):return false
	if not _affixes(entry.get("affixes",[]),5) or not _affixes(entry.get("plugin_affixes",[]),7):return false
	if kind!="plugin" and not entry.get("plugin_affixes",[]).is_empty():return false
	if not Catalog.enhancement_eligible(entry) and not entry.get("affixes",[]).is_empty():return false
	if Catalog.enhancement_eligible(entry):
		if int(entry.get("progression_version",0))>=1 and int(entry.get("rarity",0))!=Catalog.quality_for_level(int(entry.get("upgrade",0))):return false
	elif int(entry.get("upgrade",0))!=0:return false
	if not _locks(entry.get("affix_locks",[]),entry.get("affixes",[]).size()) or not _locks(entry.get("plugin_locks",[]),entry.get("plugin_affixes",[]).size()):return false
	if entry.has("chip_group") and entry.chip_group not in ["attack","defense","armor","storage","melee","ranged"]:return false
	if not entry.get("attachments",{}) is Dictionary or entry.get("attachments",{}).size()>9:return false
	for slot in entry.get("attachments",{}):
		var id=entry.attachments[slot]
		if not _text(id,100) or not Catalog.items().has(id):return false
		if Catalog.items()[id].get("kind","")!="attachment" or Catalog.items()[id].get("slot","")!=slot or not Catalog.compatible_attachment(entry,id):return false
	for key in ["attachment_rarities","attachment_favorites","plugin_rarities","plugin_favorites"]:
		var mapping=entry.get(key,{})
		if not mapping is Dictionary or mapping.size()>9:return false
		for id in mapping:
			if key.begins_with("attachment"):
				if not Catalog.ATTACHMENT_SLOTS.has(id):return false
			elif Catalog.items().get(id,{}).get("kind","")!="plugin":return false
			if key.ends_with("rarities"):
				if not _integer(mapping[id],0,6):return false
			elif not mapping[id] is bool:return false
	var plugins=entry.get("plugins",[]);var instances=entry.get("plugin_instances",[])
	if not plugins is Array or plugins.size()>5 or not instances is Array or instances.size()>plugins.size():return false
	if not plugins.is_empty() and not Catalog.enhancement_eligible(entry):return false
	var plugin_ids:Dictionary={}
	for index in plugins.size():
		var id=plugins[index]
		if not _text(id,100) or Catalog.items().get(id,{}).get("kind","")!="plugin" or plugin_ids.has(id):return false
		plugin_ids[id]=true
		if index<instances.size():
			if not _item(instances[index],seen,true) or instances[index].id!=id:return false
			# Pre-1.2 chips were intentionally migrated to their existing host group.
			if int(instances[index].get("chip_group_version",0))>=1 and not Catalog.plugin_compatible(entry,id,instances[index]):return false
	if kind=="gun":
		if int(entry.get("ammo",0))>int(Catalog.weapon_stats(entry).magazine):return false
	elif int(entry.get("ammo",0))!=0:return false
	if entry.id=="legacy_manifest":
		if not _integer(entry.get("legacy_value",0),0,9000000000000):return false
		if float(entry.get("legacy_value",0))*float(entry.get("qty",1))>900000000000000.0:return false
		if entry.has("legacy_size") and not _pair(entry.legacy_size,1,16):return false
	if entry.has("weapon_skin") and not _skin(entry):return false
	if entry.has("saber_mode") and (entry.id!=Catalog.LightsaberModes.WEAPON_ID or entry.saber_mode not in Catalog.LightsaberModes.MODES):return false
	if entry.has("element"):
		if kind not in ["gun","melee"] or not Catalog.Elemental.ELEMENTS.has(str(entry.element)):return false
		var stage = entry.get("element_stage",1)
		if not _integer(stage,1,Catalog.Elemental.STAGES.size()):return false
	elif entry.has("element_stage"):return false
	# Flat inventory is intentional; no executable resources or nested containers.
	for key in ["contents","inventory","saved_item","script","resource_path"]:
		if entry.has(key):return false
	return true

static func _affixes(values,maximum:int)->bool:
	if not values is Array or values.size()>maximum:return false
	for affix in values:
		if not affix is Dictionary or not _text(affix.get("id"),100) or not Catalog.affixes().has(affix.id):return false
		var definition:Dictionary=Catalog.affixes()[affix.id]
		var ceiling:float=ceilf(float(definition.max)*float(Catalog.AFFIX_QUALITY_SCALES[6])) if str(definition.stat).begins_with("grid_") else float(definition.max)*float(Catalog.AFFIX_QUALITY_SCALES[6])+0.001
		if not _number(affix.get("value"),0,ceiling) or (affix.has("rarity") and not _integer(affix.rarity,0,6)):return false
	return true

static func _locks(values,count:int)->bool:
	if not values is Array or values.size()>count:return false
	var seen:Dictionary={}
	for value in values:
		if not _integer(value,0,count-1) or seen.has(int(value)):return false
		seen[int(value)]=true
	return true

static func _skin(entry:Dictionary)->bool:
	var skin=entry.weapon_skin
	if not skin is Dictionary:return false
	if skin.is_empty():return true
	var series:String=Skins.series_for_weapon(entry.id)
	if series=="" or not _text(skin.get("series"),100) or skin.series!=series:return false
	var definition:Dictionary=Skins.series_defs()[series]
	if not _text(skin.get("id"),100) or skin.id!=definition.skin_id or not _text(skin.get("variant"),100) or not definition.variants.has(skin.variant):return false
	if not _number(skin.get("wear"),0.001,0.999) or not skin.get("hidden") is bool:return false
	return skin.hidden==definition.variants[skin.variant].hidden

static func valid_intent(op,args)->bool:
	if not op is String or not args is Array:return false
	match op:
		"auto_sort_inventory","take_all_loot","_reload","cancel_medicine","_interact","use_operator_skill","cycle_lightsaber_mode":return args.is_empty()
		"use_inventory_item","drop_inventory_item","rotate_inventory_item","toggle_item_favorite","open_container":return args.size()==1 and _text(args[0],256)
		"unequip_slot":return args.size()==1 and args[0] in SLOTS
		"select_weapon_slot":return args.size()==1 and args[0] in ["weapon","secondary"]
		"equip_weapon_slot":return args.size()==2 and _text(args[0],180) and args[1] in ["weapon","secondary"]
		"install_mod":return args.size()==2 and _text(args[0],180) and _text(args[1],180)
		"remove_mod":
			if args.size()!=2 or not _text(args[0],180) or not _text(args[1],100):return false
			return Catalog.ATTACHMENT_SLOTS.has(args[1]) or args[1] in ["plugin_0","plugin_1","plugin_2","plugin_3","plugin_4"] or Catalog.items().get(args[1],{}).get("kind","")=="plugin"
		"select_ammo_tier":return args.size()==2 and _text(args[0],180) and _integer(args[1],-1,5)
		"auto_organize":return args.size()==1 and args[0] is bool
		"_quick_use":return args.size()==1 and args[0] in ["medical","medicine"]
		"move_inventory_item":return args.size()==3 and _text(args[0],180) and _pair(args[1],0,63) and args[2] is bool
		"receive_external_item":return args.size()==5 and args[0] is String and args[0]=="loot" and _text(args[1],256) and _cell(args[2]) and args[3] is bool and (args[4] is String and (args[4]=="" or args[4] in SLOTS))
		"store_container_item":return args.size()==4 and _text(args[0],180) and _cell(args[1]) and args[2] is bool and _integer(args[3],0,500)
	return false

static func _cell(value)->bool:
	return _pair(value,0,63) or (_pair(value,-1,-1))
static func _pair(value,minimum:int,maximum:int)->bool:
	return value is Array and value.size()==2 and _integer(value[0],minimum,maximum) and _integer(value[1],minimum,maximum)
static func _integer(value,minimum:int,maximum:int)->bool:
	return _number(value,float(minimum),float(maximum)) and float(value)==floorf(float(value))
static func _number(value,minimum:float,maximum:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=minimum and float(value)<=maximum
static func _text(value,maximum:int,allow_empty:bool=false)->bool:
	return (value is String or value is StringName) and (allow_empty or not str(value).is_empty()) and str(value).length()<=maximum
static func _tree(value,nodes:Array,depth:int)->bool:
	nodes[0]+=1
	if nodes[0]>MAX_NODES or depth>MAX_DEPTH:return false
	if value==null or value is bool:return true
	if value is int or value is float:return _number(value,-float(MAX_COUNTER),float(MAX_COUNTER))
	if value is String or value is StringName:return _text(value,4096,true)
	if value is Array:
		if value.size()>MAX_ITEMS:return false
		for child in value:
			if not _tree(child,nodes,depth+1):return false
		return true
	if value is Dictionary:
		if value.size()>256:return false
		for key in value:
			if not _text(key,128) or not _tree(value[key],nodes,depth+1):return false
		return true
	return false
