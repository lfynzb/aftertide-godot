class_name SurvivalState
extends RefCounted

signal inventory_committed

const Catalog = preload("res://scripts/catalog.gd")
const ChallengeLoadout = preload("res://scripts/boss_challenge_loadout.gd")
const SECURE_CASE_SIZES := [Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6), Vector2i(6, 6)]
# A separate address range keeps secured items independent of backpack and rig resizing.
const SECURE_FIRST_ROW := 1024
const RAID_INSURANCE_PART := "raid_insurance_part"
const RAID_INSURANCE_MOUNTS := "raid_insurance_mounts"
const EXPEDITION_SKILLS := {
	"health": {"name": "生命上限", "desc": "每级生命上限 +10。", "max": 40, "gain": 10.0},
	"stamina": {"name": "体力上限", "desc": "每级体力上限 +5。", "max": 20, "gain": 5.0},
	"speed": {"name": "移动速度", "desc": "每级移动速度 +1%。", "max": 20, "gain": 0.01},
	"recovery": {"name": "体力恢复", "desc": "每级体力恢复速度 +1%。", "max": 20, "gain": 0.01},
	"carry": {"name": "负重上限", "desc": "每级负重上限 +1%。", "max": 20, "gain": 0.01},
}
var catalog: Dictionary = Catalog.items()
var inventory: Array = []
var equipped: Dictionary = {"weapon":"", "secondary":"", "helmet":"", "vest":"", "backpack":"", "rig":"", "legs":""}
var active_weapon_slot: String = "weapon"
var health: float = 100.0
const SHIELD_RECHARGE_DELAY:float=2.4
var shield_recharge_delay:float=0.0
var shield: float = 0.0
var stamina: float = 100.0
var level: int = 1
var xp: int = 0
var skill_points: int = 0
var progression_mode: String = "classic"
var skills: Dictionary = {"carry":0,"speed":0,"recovery":0,"melee":0}
var day_time: float = 8.0
var flags: Dictionary = {}
var buffs: Dictionary = {}
var uid_prefix:String=""
var _next_uid: int = 1
var auto_organize: bool = true
var secure_case_level := 0
var modification_locked: bool = false
var operator_bonuses: Dictionary = {}
var challenge_kit: bool = false

func reset() -> void:
	uid_prefix=""
	operator_bonuses={}
	challenge_kit=false
	progression_mode="classic"
	auto_organize = true
	secure_case_level = 0
	inventory.clear()
	active_weapon_slot = "weapon"
	equipped = {"weapon":"", "secondary":"", "helmet":"", "vest":"", "backpack":"", "rig":"", "legs":""}
	health = 100.0
	shield = 0.0
	shield_recharge_delay=0.0
	stamina = 100.0
	level = 1
	xp = 0
	skill_points = 0
	skills = {"carry":0,"speed":0,"recovery":0,"melee":0}
	day_time = 8.0
	buffs.clear()
	flags = {"day":1,"near_workbench":false,"near_campfire":false}
	_next_uid = 1
	add_item("light_pack")
	use_item(str(inventory[0].uid))
	add_item("crowbar")
	use_item(str(inventory[1].uid))
	add_item("jacket")
	use_item(str(inventory[2].uid))
	add_item("bandage",3)
	add_item("wood",20)
	add_item("scrap",12)
	add_item("cloth",8)
	add_item("stone",6)

func skill_definitions() -> Dictionary:
	if progression_mode=="dungeon":return {}
	if progression_mode=="extraction":return EXPEDITION_SKILLS
	return {"carry":{"name":"负重","desc":"每级负重上限 +4 kg。","max":5},"speed":{"name":"移速","desc":"每级移动速度 +5%。","max":5},"recovery":{"name":"体力恢复","desc":"每级体力恢复速度 +18%。","max":5},"melee":{"name":"近战","desc":"每级近战伤害 +12%。","max":5}}

func growth_level() -> int:
	var total := 0
	for key in EXPEDITION_SKILLS:
		total += clampi(int(skills.get(key, 0)), 0, int(EXPEDITION_SKILLS[key].max))
	return total

static func growth_limit() -> int:
	var total := 0
	for definition in EXPEDITION_SKILLS.values():
		total += int(definition.max)
	return total

func _expedition_growth_bonus(key: String) -> float:
	var definition: Dictionary = EXPEDITION_SKILLS[key]
	return float(clampi(int(skills.get(key, 0)), 0, int(definition.max))) * float(definition.gain)

func set_progression_mode(mode: String) -> void:
	var desired: String=mode if mode in ["classic","extraction","dungeon"] else "classic"
	if desired==progression_mode:return
	var previous: Dictionary=skills.duplicate(true)
	var has_expedition_skills := previous.has("health") or previous.has("stamina")
	if desired=="extraction":
		skills={}
		for key in EXPEDITION_SKILLS:
			skills[key]=clampi(int(previous.get(key,0)),0,int(EXPEDITION_SKILLS[key].max))
		if not has_expedition_skills:
			# Earlier classic saves migrated carry and melee into health and stamina.
			skills.health=clampi(int(previous.get("carry",0)),0,int(EXPEDITION_SKILLS.health.max))
			skills.stamina=clampi(int(previous.get("melee",0)),0,int(EXPEDITION_SKILLS.stamina.max))
			skills.carry=0
	else:
		skills={"carry":int(previous.get("health",previous.get("carry",0))),"speed":int(previous.get("speed",0)),"recovery":int(previous.get("recovery",0)),"melee":int(previous.get("melee",previous.get("stamina",0)))}
		for key in skills:skills[key]=clampi(int(skills[key]),0,5)
	progression_mode=desired
	health=minf(health,max_health());stamina=minf(stamina,max_stamina())

func max_health() -> float:
	return 100.0+(_expedition_growth_bonus("health")+operator_bonus("health")+equipped_bonus("health_cap_add") if progression_mode=="extraction" else 0.0)

func max_stamina() -> float:
	if progression_mode!="extraction":return 100.0
	return (100.0+_expedition_growth_bonus("stamina"))*(1.0+operator_bonus("stamina"))

func operator_bonus(key: String) -> float:
	return float(operator_bonuses.get(key,0.0)) if progression_mode=="extraction" else 0.0

func _spawn_rarity(id: String, rarity: int) -> int:
	var data: Dictionary = catalog.get(id,{})
	return maxi(rarity,int(data.get("rarity",0))) if data.get("kind","")=="medicine" else rarity

func _entry(id: String,qty: int,rarity: int) -> Dictionary:
	rarity=_spawn_rarity(id,rarity)
	var entry: Dictionary = {"id":id,"qty":qty,"uid":uid_prefix+"item_%d" % _next_uid,"rarity":Catalog.quality_tier({"id":id,"rarity":rarity}),"attachments":{},"plugins":[],"attachment_rarities":{},"plugin_rarities":{},"attachment_favorites":{},"plugin_favorites":{},"plugin_instances":[],"ammo":0,"ammo_rarity":0,"preferred_ammo_rarity":-1,"expanded":false,"grid_x":-2,"grid_y":-2,"rotated":false,"upgrade":0,"affixes":[],"bag_expansions":0,"favorite":false}
	if Catalog.enhancement_eligible(entry):
		entry.upgrade=Catalog.level_for_quality(rarity)
	entry.progression_version=1
	Catalog.normalize_enhancement(entry)
	_next_uid += 1
	return entry

func add_item(id: String,qty: int = 1,rarity: int = 0) -> bool:
	if not catalog.has(id) or qty <= 0: return false
	var plan: Array = inventory.duplicate(true)
	var counter: int = _next_uid
	if not _plan_add(plan,equipped,id,qty,Catalog.quality_tier({"id":id,"rarity":rarity})):
		_next_uid = counter
		return false
	_commit(plan)
	return true

func count_item(id: String) -> int:
	var count: int = 0
	for entry in inventory:
		if str(entry.get("id","")) == id:
			count += int(entry.qty)
	return count

func remove_item(id: String,qty: int = 1) -> bool:
	if qty <= 0: return false
	var plan: Array = inventory.duplicate(true)
	if not _plan_remove(plan,id,qty): return false
	_commit(plan)
	return true

func _remove_uid(uid: String,qty: int = 1) -> bool:
	for index in range(inventory.size()):
		var entry: Dictionary = inventory[index]
		if entry.uid == uid and int(entry.qty) >= qty:
			entry.qty -= qty
			if entry.qty <= 0:
				_unequip_uid(uid)
				inventory.remove_at(index)
			return true
	return false

func _unequip_uid(uid: String) -> void:
	for slot in equipped.keys():
		if equipped[slot] == uid:
			equipped[slot] = ""

func get_item(uid: String) -> Dictionary:
	for entry in inventory:
		if str(entry.get("uid","")) == uid:
			return entry
	return {}

func get_equipped(slot: String) -> Dictionary:
	return get_item(str(equipped.get(slot,"")))

func entry_weight(entry: Dictionary) -> float:
	var data: Dictionary = catalog.get(entry.get("id",""),{})
	var result: float = float(data.get("weight",0.0)) * int(entry.get("qty",1))
	for attachment in entry.get("attachments",{}).values():
		result += float(catalog.get(attachment,{}).get("weight",0.0))
	for plugin in entry.get("plugins",[]):
		result += float(catalog.get(plugin,{}).get("weight",0.0))
	if str(data.get("kind","")) == "gun" and not bool(entry.get("forge_internal_ammo",false)):
		result += int(entry.get("ammo",0)) * float(catalog.get(data.get("ammo_type",""),{}).get("weight",0))
	return result

func raw_weight() -> float:
	var total: float = 0.0
	for entry in inventory: total += entry_weight(entry)
	return total

func weight_reduction() -> float:
	var bag: Dictionary = get_equipped("backpack")
	if bag.is_empty(): return 0.0
	var reduction: float = float(catalog.get(bag.id,{}).get("weight_reduction",0)) + int(bag.get("bag_expansions",0))*0.025
	for uid in equipped.values():
		var gear: Dictionary = get_item(str(uid))
		if not gear.is_empty(): reduction += float(Catalog.enhancement_stats(gear,catalog[gear.id]).reduction_add)
	return clampf(reduction,0,0.65)

func rig_weight_reduction() -> float:
	var rig: Dictionary=get_equipped("rig")
	return clampf(float(Catalog.enhancement_stats(rig,catalog[rig.id]).reduction_add),0,0.65) if not rig.is_empty() else 0.0

func weight() -> float:
	var bag_weight := 0.0
	var rig_weight := 0.0
	var worn_weight := 0.0
	var bag_height := backpack_grid_size().y
	var worn: Array = equipped.values()
	for entry in inventory:
		var weight_kg := entry_weight(entry)
		if entry.uid in worn or item_is_secured(entry):worn_weight+=weight_kg
		elif int(entry.get("grid_y",-2))<bag_height:bag_weight+=weight_kg
		else:rig_weight+=weight_kg
	var worn_rig := get_equipped("rig")
	var rig_flat := float(Catalog.enhancement_stats(worn_rig).get("weight_flat",0.0))
	var bag_flat := maxf(0.0,equipped_bonus("weight_flat")-rig_flat)
	return worn_weight+maxf(.35*bag_weight,bag_weight*(1.0-weight_reduction())-bag_flat)+maxf(.35*rig_weight,rig_weight*(1.0-rig_weight_reduction())-rig_flat)

func encumbrance_multiplier() -> float:
	if challenge_kit:return 1.0
	var mobility := clampf(2.0-weight()/maxf(1.0,capacity()),0.0,1.0)
	if mobility<=0.0 or mobility>=1.0:return mobility
	var support_speed := clampf(equipped_bonus("overload_speed_flat"),0.0,14.0)
	return minf(1.0,mobility+4.0*mobility*(1.0-mobility)*support_speed/140.0)

func capacity() -> float:
	return _capacity_for(inventory,equipped)

func area_armor_points() -> float:
	if challenge_kit:return 0.0
	var total := 0.0
	for slot in ["helmet","vest","legs","backpack","rig"]:
		total+=Catalog.armor_protection(get_equipped(slot))
	return Catalog.armor_rating(clampf(total,0.0,0.80),Catalog.AREA_ARMOR_RATING_BASE)

func armor(enemy_penetration: float=0.0) -> float:
	return Catalog.armor_reduction(area_armor_points()-maxf(0.0,enemy_penetration),Catalog.AREA_ARMOR_RATING_BASE)

func armor_for_slot(slot: String,ammo_tier: int = -1,extra_penetration: float = 0.0,enemy_penetration: float = 0.0,armor_scale: float = 1.0) -> float:
	if challenge_kit:return 0.0
	var rating := Catalog.armor_points(get_equipped(slot))
	for support in ["backpack","rig"]:
		rating+=Catalog.armor_points(get_equipped(support))
	var penetration := Catalog.armor_penetration_points(ammo_tier,extra_penetration)+maxf(0.0,enemy_penetration)
	var armor_reduction := Catalog.armor_reduction(rating-penetration)*armor_scale
	return 1.0-(1.0-armor_reduction)*(1.0-buff_damage_reduction())

func elemental_armor_rating() -> float:
	if challenge_kit:return 0.0
	var total := 0.0
	for slot in ["helmet","vest","legs","backpack","rig"]:
		var item := get_equipped(slot)
		total+=float(catalog.get(item.get("id",""),{}).get("elemental_armor",0.0))
	return maxf(0.0,total)

func elemental_affix_counts() -> Dictionary:
	var counts := {"fire":0, "frost":0, "thunder":0, "gale":0, "dark":0}
	if progression_mode!="extraction" or challenge_kit:return counts
	var worn := equipped.values()
	for item: Dictionary in inventory:
		var uid: String = item.get("uid","")
		if uid.is_empty() or uid not in worn:continue
		for roll: Dictionary in item.get("affixes",[]):
			var element: String = Catalog.Elemental.RESONANCE_AFFIXES.get(roll.get("id",""),"")
			if not element.is_empty():counts[element]+=1
	return counts

func forge_set_counts() -> Dictionary:
	var counts := {}
	if progression_mode!="extraction" or challenge_kit:return counts
	var seen := {}
	for slot:String in Catalog.ForgeGear.SET_SLOTS:
		var id:String=get_equipped(slot).get("id","")
		if not id.begins_with("forge_") or seen.has(id):continue
		var model:Dictionary=catalog.get(id,{})
		var part:String=model.get("forge_part","")
		if part not in Catalog.ForgeGear.SET_PARTS:continue
		if part!=slot and not (slot in ["weapon","secondary"] and part in ["gun","melee"]):continue
		var zone:String=model.forge_region
		counts[zone]=int(counts.get(zone,0))+1
		seen[id]=true
	return counts

func max_shield() -> float:
	var base:=clampf(equipped_bonus("shield_add"),0,5000)
	for count:int in forge_set_counts().values():
		if count>=3:return base+Catalog.ForgeGear.SET_SHIELD
	return base

func shield_regen() -> float:
	return clampf(equipped_bonus("shield_regen_add"),0,1000)

func shield_recharge_wait() -> float:
	return maxf(1.5,SHIELD_RECHARGE_DELAY-equipped_bonus("shield_recharge_reduction_add"))

func absorb_damage(amount: float) -> float:
	if amount>0.0:shield_recharge_delay=shield_recharge_wait()
	shield=clampf(shield,0,max_shield())
	var absorbed: float=minf(shield,maxf(0,amount))
	shield-=absorbed
	return maxf(0,amount-absorbed)

func equipped_bonus(key: String) -> float:
	if challenge_kit:return 0.0
	var total: float = 0.0
	for uid in equipped.values():
		var entry: Dictionary = get_item(str(uid))
		if not entry.is_empty(): total += float(Catalog.enhancement_stats(entry,catalog[entry.id]).get(key,0))
	return total

func control_resistance() -> float:
	return maxf(0.0,equipped_bonus("control_seconds_flat"))

func move_speed() -> float:
	var growth: float = _expedition_growth_bonus("speed") if progression_mode=="extraction" else int(skills.get("speed",0))*0.05 if progression_mode=="classic" else 0.0
	if challenge_kit:return 1.0 + growth + operator_bonus("speed")
	var result: float = 1.0 + growth + equipped_bonus("move_speed_flat")/140.0 + operator_bonus("speed")
	var prism_speed := _buff_value("prism_speed","speed")
	result = result*(1.0+prism_speed) if prism_speed>0.0 else result+_buff_value("adrenaline","speed")
	return result * encumbrance_multiplier()

func use_item(uid: String, overflow: Variant = null) -> String:
	var item: Dictionary = get_item(uid)
	if item.is_empty():
		return "物品已不在背包中。"
	var data: Dictionary = catalog[item.id]
	var kind: String = str(data.kind)
	if kind == "medicine":
		if health<=0:return "已失去行动能力，无法使用物品。"
		var check := can_use_medicine(uid)
		if not check.ok:return str(check.message)
		health = clampf(health + float(data.get("health",0)),0,max_health())
		stamina = clampf(stamina + float(data.get("stamina",0)),0,max_stamina())
		if data.has("buff"):
			buffs[str(data.buff)] = {"name":str(data.name),"remaining":float(data.duration),"item_id":str(item.id)}
		_remove_uid(uid)
		return "已使用：%s" % data.name
	if kind in ["gun","melee"]:
		for weapon_slot in ["weapon","secondary"]:
			if equipped.get(weapon_slot,"") == uid:
				select_weapon(weapon_slot)
				return "已切换：%s" % data.name
		return equip_weapon(uid,active_weapon_slot)
	if kind == "equipment":
		var slot: String = str(data.get("slot","weapon"))
		if str(equipped.get(slot,"")) == uid: return "已经装备：%s" % data.name
		var plan: Array = inventory.duplicate(true)
		var next_equipped: Dictionary = equipped.duplicate()
		next_equipped[slot] = uid
		if not _layout_with_overflow(plan,next_equipped,overflow): return "更换失败：现有摆放超出新背包，或没有空位放回原装备，请先整理。"
		_commit(plan,next_equipped,true)
		return "已装备：%s" % data.name
	if kind == "attachment":
		return install_attachment(str(equipped.get(active_weapon_slot,"")),uid)
	if kind == "plugin":
		if Catalog.plugin_group(item) in ["armor","storage"]:
			for slot in (["backpack","rig"] if Catalog.plugin_group(item)=="storage" else ["vest","helmet","legs"]):
				var target: Dictionary=get_equipped(slot)
				if not target.is_empty() and Catalog.plugin_compatible(target,str(item.id),item) and target.get("plugins",[]).size()<plugin_capacity(target): return install_plugin(str(target.uid),uid)
			return "请先装备对应类型且有空芯片槽的装具，或在改装面板选择目标。"
		return install_plugin(str(equipped.get(active_weapon_slot,"")),uid)
	if kind == "upgrade":
		var gun: Dictionary = get_active_weapon()
		if gun.is_empty() or str(catalog.get(gun.id,{}).get("kind","")) != "gun":
			return "请先装备一把传说枪械。"
		if int(gun.get("rarity",0)) != 5:
			return "只有红色传说枪械可以解锁第 5 槽。"
		if bool(gun.get("expanded",false)):
			return "这把枪已经完成扩展。"
		gun.expanded = true
		_remove_uid(uid)
		return "已解锁第 5 个插件槽。"
	if kind == "protection":
		return "在强化工坊勾选强化保护，每次强化消耗 1＋当前等级整除 10 张，失败时保留等级。"
	if item.id in ["awaken_stone","secure_case_core"]:return str(data.desc)
	if kind == "quest":
		return str(data.desc)
	return "这件物品用于制作、建造或任务。"

func can_use_medicine(uid:String) -> Dictionary:
	var item:Dictionary=get_item(uid)
	if item.is_empty() or catalog.get(str(item.get("id","")),{}).get("kind","")!="medicine":return {"ok":false,"message":"药品已不在随身背包中。","duration":0.0}
	if health<=0:return {"ok":false,"message":"已失去行动能力，无法使用药品。","duration":0.0}
	var medicine: Dictionary = catalog[item.id]
	if not medicine.has("buff") and health>=max_health():return {"ok":false,"message":"现在没有需要治疗的伤口。","duration":0.0}
	if medicine.has("buff") and buff_remaining(str(medicine.buff))>0:
		var active: Dictionary = catalog.get(str(buffs[medicine.buff].get("item_id",medicine.buff)),{})
		var stronger: Dictionary = active.get("effects",{})
		var incoming: Dictionary = medicine.get("effects",{})
		for attribute: String in stronger:
			if float(stronger[attribute])>float(incoming.get(attribute,0.0)):
				return {"ok":false,"message":"更强的同类针剂仍在生效。","duration":0.0}
	return {"ok":true,"message":"","duration":Catalog.medicine_use_seconds(item)}

func finish_medicine_use(uid:String) -> String:
	var result:Dictionary=can_use_medicine(uid)
	if not result.ok:return str(result.message)
	return use_item(uid)

func drop_item(uid: String) -> String:
	var item: Dictionary = get_item(uid)
	if item.is_empty(): return "物品已不存在。"
	if str(catalog[item.id].kind) == "quest": return "任务物品不能丢弃。"
	if bool(item.get("favorite",false)): return "收藏物品已锁定，请先取消收藏再丢弃。"
	if uid in equipped.values(): return "请先卸下装备再丢弃。"
	var title: String = str(catalog[item.id].name)
	extract_entry(uid)
	return "已丢弃：%s" % title

func xp_to_next() -> int:
	return 60 + (level - 1) * 35

func add_xp(amount: int) -> void:
	var limit := growth_limit() if progression_mode=="extraction" else 0
	if limit>0 and level>=limit and growth_level()+skill_points>=limit:
		return
	xp += maxi(amount,0)
	while xp >= xp_to_next():
		if limit>0 and level>=limit and growth_level()+skill_points>=limit:
			xp=0
			break
		xp -= xp_to_next()
		if limit==0 or level<limit:
			level += 1
		# A new profile starts at level 1. Earning the final point at
		# the rank cap lets every supported branch reach its full limit.
		skill_points += 1
		if health>0:health = minf(max_health(),health + 12)

func upgrade_skill(key: String) -> String:
	var definition: Dictionary = skill_definitions().get(key,{})
	if definition.is_empty():
		return "未知技能。"
	if skill_points <= 0:
		return "升级后可获得技能点。"
	var current := int(skills.get(key,0))
	if current >= int(definition.max):
		return "这项技能已经达到最高等级。"
	skill_points -= 1
	skills[key] = current + 1
	if progression_mode=="extraction":
		if key=="health" and health>0:health=minf(max_health(),health+float(definition.gain))
		if key=="stamina":stamina=minf(max_stamina(),stamina+float(definition.gain))
	return "技能提升至 %d / %d。" % [int(skills[key]),int(definition.max)]

func weapon_stats() -> Dictionary:
	if challenge_kit:return ChallengeLoadout.weapon_stats(get_active_weapon())
	var result:=configured_weapon_stats(get_active_weapon())
	result.damage = float(result.damage)*(1.0+operator_bonus("damage"))*(1.0+attack_stim_bonus())
	result.cooldown = float(result.cooldown)/weapon_tempo_multiplier()
	if result.kind=="gun" and buff_remaining("focus")>0:
		result.accuracy=clampf(float(result.accuracy)*(1.0+_buff_value("focus","accuracy")),0.25,4.0)
		result.reload=float(result.reload)*(1.0-_buff_value("focus","reload_reduction"))
	return result

func configured_weapon_stats(gun: Dictionary) -> Dictionary:
	var result:=Catalog.weapon_stats(gun)
	if progression_mode=="extraction":
		var model:Dictionary=catalog.get(gun.get("id",""),{})
		var vest:Dictionary=catalog.get(get_equipped("vest").get("id",""),{})
		var helmet:Dictionary=catalog.get(get_equipped("helmet").get("id",""),{})
		if Catalog.ForgeGear.matches_family(vest,model):
			result.forge_shot_flat=int(Catalog.ForgeGear.REGIONS[vest.forge_region].shot)
		result.magazine+=_forge_magazine_bonus(gun,inventory,equipped)
		var region:String=model.get("forge_region","")
		var has_melee_set:bool=model.get("forge_part","")=="melee" and gun.get("uid","") in [equipped.get("weapon",""),equipped.get("secondary","")] and int(forge_set_counts().get(region,0))==5
		result.forge_set_ratio=0.0
		result.forge_set_element=""
		result.forge_element_flat=Catalog.ForgeGear.elemental_flat(model,helmet,str(gun.get("element","")),Catalog.Elemental.stage(gun),has_melee_set)
		if has_melee_set:Catalog.ForgeGear.apply_melee_set(result,region)
	if result.kind=="melee" and progression_mode=="classic": result.damage*=1.0+int(skills.get("melee",0))*0.12
	return result

func _apply_modifiers(stats: Dictionary,mods: Dictionary) -> void:
	for key in mods:
		if stats.has(key):
			stats[key] = float(stats[key]) * float(mods[key])

func plugin_capacity(gun: Dictionary) -> int:
	var natural: int=int([0,1,1,2,3,4,5][clampi(int(gun.get("rarity",0)),0,6)]) + (1 if int(gun.get("rarity",0)) == 5 and bool(gun.get("expanded",false)) else 0)
	# A quality downgrade retains every already installed chip, without granting an extra empty slot.
	return maxi(natural,gun.get("plugins",[]).size())

func install_attachment(gun_uid: String,item_uid: String) -> String:
	return str(_mount_attachment(gun_uid, get_item(item_uid), item_uid).message)

func install_external_attachment(gun_uid: String, part: Dictionary, return_to_source: bool = false) -> Dictionary:
	return _mount_attachment(gun_uid, part, "", "", return_to_source)

func transfer_attachment(gun_uid: String, source_uid: String, socket: String) -> Dictionary:
	if gun_uid == source_uid:
		return {"ok": false, "message": "这件配件已经装在这把枪上。"}
	return _mount_attachment(gun_uid, mounted_attachment(get_item(source_uid), socket), "", source_uid)

static func mounted_attachment(gun: Dictionary, socket: String) -> Dictionary:
	var parts: Variant = gun.get("attachments", {})
	var id := str(parts.get(socket, "")) if parts is Dictionary else ""
	if id.is_empty():
		return {}
	var favorites: Variant = gun.get("attachment_favorites", {})
	var part := {"id": id, "qty": 1, "rarity": Catalog.mounted_attachment_rarity(gun, socket),
		"favorite": bool(favorites.get(socket, false)) if favorites is Dictionary else false}
	var marks: Variant = gun.get(RAID_INSURANCE_MOUNTS,{})
	var mark := str(marks.get(socket,"")) if marks is Dictionary else ""
	if not mark.is_empty():part[RAID_INSURANCE_PART]=mark
	return part

static func replace_mounted_attachment(gun: Dictionary, socket: String, part: Dictionary) -> void:
	for field in ["attachments", "attachment_rarities", "attachment_favorites"]:
		if not gun.get(field) is Dictionary:
			gun[field] = {}
	if part.is_empty():
		gun.attachments.erase(socket)
		gun.attachment_rarities.erase(socket)
		gun.attachment_favorites.erase(socket)
	else:
		gun.attachments[socket] = str(part.id)
		gun.attachment_rarities[socket] = int(part.get("rarity", Catalog.attachment_rarity(str(part.id))))
		gun.attachment_favorites[socket] = bool(part.get("favorite", false))
	var raw_marks: Variant = gun.get(RAID_INSURANCE_MOUNTS,{})
	var marks: Dictionary = raw_marks if raw_marks is Dictionary else {}
	marks.erase(socket)
	if part.has(RAID_INSURANCE_PART):marks[socket]=part[RAID_INSURANCE_PART]
	if marks.is_empty():gun.erase(RAID_INSURANCE_MOUNTS)
	else:gun[RAID_INSURANCE_MOUNTS]=marks

func _loose_attachment(part: Dictionary) -> Dictionary:
	var loose := _entry(str(part.id),1,int(part.rarity))
	loose.favorite=bool(part.get("favorite",false))
	if part.has(RAID_INSURANCE_PART):loose[RAID_INSURANCE_PART]=part[RAID_INSURANCE_PART]
	return loose

func _mount_attachment(gun_uid: String, item: Dictionary, carried_uid: String = "", source_uid: String = "", return_to_source: bool = false) -> Dictionary:
	if challenge_kit:
		return {"ok": false, "message": "挑战配装已锁定。"}
	var gun := get_item(gun_uid)
	if catalog.get(gun.get("id", ""), {}).get("kind", "") != "gun":
		return {"ok": false, "message": "请选择一把随身枪械。"}
	if int(item.get("qty", 1)) <= 0 or not Catalog.compatible_attachment(gun, str(item.get("id", ""))):
		return {"ok": false, "message": "这件配件不兼容当前枪械或槽位。"}
	var data: Dictionary = catalog[item.id]
	var plan: Array = inventory.duplicate(true)
	if not carried_uid.is_empty() and not _plan_take_uid(plan, carried_uid):
		return {"ok": false, "message": "配件已经移动，请重新选择。"}
	var next_gun := _item_in(plan, gun_uid)
	var slot: String = str(data.slot)
	var source := _item_in(plan, source_uid)
	var previous := mounted_attachment(next_gun, slot)
	var counter := _next_uid
	replace_mounted_attachment(next_gun, slot, item)
	var swapped := not source.is_empty() and not previous.is_empty() and Catalog.compatible_attachment(source, str(previous.id))
	if not source.is_empty():
		replace_mounted_attachment(source, slot, previous if swapped else {})
	var with_ammo := plan.duplicate(true)
	var next_with_ammo := _item_in(with_ammo,gun_uid)
	var source_with_ammo := _item_in(with_ammo,source_uid)
	var returned_ammo: Array[Dictionary] = []
	if _normalize_magazine_plan(next_with_ammo,with_ammo) and (source_with_ammo.is_empty() or _normalize_magazine_plan(source_with_ammo,with_ammo)):
		plan=with_ammo
	elif return_to_source:
		_next_uid = counter
		returned_ammo = release_magazine_ammo(next_gun,true)
		if not source.is_empty():returned_ammo.append_array(release_magazine_ammo(source,true))
	else:
		_next_uid = counter
		return {"ok": false, "message": "格子不足，无法收回多余弹药。"}
	var displaced: Dictionary = {}
	var message := "已安装：%s" % data.name
	if swapped:
		message += "，原配件已换到来源枪械。"
	elif not previous.is_empty():
		var carried := plan.duplicate(true)
		var after_ammo := _next_uid
		var placed: bool
		if previous.has(RAID_INSURANCE_PART):
			var loose := _loose_attachment(previous)
			placed=_find_spot(loose,carried,equipped)
			if placed:carried.append(loose)
		else:
			placed=_plan_add(carried,equipped,str(previous.id),1,int(previous.rarity),bool(previous.favorite))
		if placed:
			plan = carried
			message += "，原配件已放回背包。"
		elif return_to_source:
			_next_uid = after_ammo
			displaced = _loose_attachment(previous)
			message += "，原配件已留在来源处。"
		else:
			_next_uid = counter
			return {"ok": false, "message": "格子不足，无法收回原配件。"}
	_commit(plan)
	if not returned_ammo.is_empty():
		message += "多余弹药已留在来源处。"
	return {"ok": true, "message": message, "displaced": displaced, "returned_ammo": returned_ammo}

func install_plugin(gun_uid: String,item_uid: String) -> String:
	if modification_locked:return "行动中不能安装芯片，请返回避难所改装。"
	var gun: Dictionary = get_item(gun_uid)
	var item: Dictionary = get_item(item_uid)
	if gun.is_empty() or not Catalog.enhancement_eligible(gun):
		return "请选择可强化的武器或装具。"
	if item.is_empty() or str(catalog.get(item.get("id",""),{}).get("kind","")) != "plugin":
		return "请选择科技插件。"
	if not Catalog.plugin_compatible(gun,str(item.id),item): return "芯片类型不匹配：防具、储存、近战、远程四类需要对应装备。"
	if gun.get("plugins",[]).size() >= plugin_capacity(gun):
		return "插件槽已满：%d / %d。高等级装备拥有更多插槽。" % [gun.plugins.size(),plugin_capacity(gun)]
	if str(item.id) in gun.plugins:
		return "同类插件不可重复安装。"
	var plan: Array=inventory.duplicate(true)
	var target: Dictionary=_item_in(plan,gun_uid)
	target.plugin_instances=Catalog.installed_plugins(target)
	var instance: Dictionary=item.duplicate(true)
	instance.qty=1;instance.grid_x=-1;instance.grid_y=-1
	if not _plan_take_uid(plan,item_uid):return "芯片数量无效，安装未生效。"
	target.plugins.append(str(instance.id));target.plugin_instances.append(instance)
	target.plugin_rarities[str(instance.id)]=int(instance.get("rarity",0))
	target.plugin_favorites[str(instance.id)]=bool(instance.get("favorite",false))
	if not _layout_effect_change(plan):return "安装后无法安全调整储存区域，所有物品保持原样。"
	_commit(plan)
	return "已安装插件：%s" % str(catalog[instance.id].name)

func remove_mod(gun_uid: String,slot: String,cell: Vector2i = Vector2i(-1,-1),rotated: bool = false) -> String:
	if modification_locked and (slot.begins_with("plugin_") or slot in get_item(gun_uid).get("plugins",[])):return "行动中不能拆卸芯片，请返回避难所改装。"
	var plan: Array=inventory.duplicate(true)
	var gun: Dictionary=_item_in(plan,gun_uid)
	if gun.is_empty():return "未找到装备。"
	var id: String=""
	var tier: int=0
	var favorite: bool=false
	var instance: Dictionary={}
	var counter: int=_next_uid
	if gun.attachments.has(slot):
		var part := mounted_attachment(gun,slot)
		id=str(part.id);tier=int(part.rarity);favorite=bool(part.favorite)
		if part.has(RAID_INSURANCE_PART):instance=_loose_attachment(part)
		replace_mounted_attachment(gun,slot,{})
	else:
		var index: int=int(slot.trim_prefix("plugin_")) if slot.begins_with("plugin_") and slot.trim_prefix("plugin_").is_valid_int() else gun.get("plugins",[]).find(slot)
		if index>=0 and index<gun.get("plugins",[]).size():
			gun.plugin_instances=Catalog.installed_plugins(gun)
			instance=gun.plugin_instances[index].duplicate(true);id=str(instance.id)
			gun.plugins.remove_at(index);gun.plugin_instances.remove_at(index)
			gun.get("plugin_rarities",{}).erase(id);gun.get("plugin_favorites",{}).erase(id)
	if id=="":return "这个插槽是空的。"
	var returned: bool=true
	if cell.x >= 0:
		if instance.is_empty():
			instance = _entry(id,1,tier)
			instance.favorite = favorite
		if not _normalize_magazine_plan(gun,plan) or not _layout_effect_change(plan) or not place_module_on_plan(instance,plan,cell,rotated):
			_next_uid = counter
			return "指定格子无法收回部件或余弹，装备保持原样。"
		_commit(plan,{},true)
		return "已卸下：%s" % str(catalog[id].name)
	if instance.is_empty():returned=_plan_add(plan,equipped,id,1,tier,favorite)
	else:
		if str(instance.get("uid",""))=="":instance.uid=_entry(id,1,int(instance.get("rarity",0))).uid
		if not _item_in(plan,str(instance.uid)).is_empty():returned=false
		else:
			instance.grid_x=-2;instance.grid_y=-2;instance.rotated=bool(instance.get("rotated",false));plan.append(instance)
			returned=_layout_effect_change(plan)
	if not returned or not _normalize_magazine_plan(gun,plan):
		_next_uid=counter
		return "格子不足，无法收回配件或多余弹药。"
	_commit(plan)
	return "已卸下：%s" % str(catalog[id].name)

func place_module_on_plan(entry: Dictionary,plan: Array,cell: Vector2i,rotated: bool) -> bool:
	var uid := str(entry.get("uid",""))
	if uid.is_empty() or not _item_in(plan,uid).is_empty() or not _fits(entry,cell,rotated,plan,equipped,_grid_for(plan,equipped)):
		return false
	entry.grid_x = cell.x
	entry.grid_y = cell.y
	entry.rotated = rotated
	plan.append(entry)
	return true

func _forge_magazine_bonus(gun:Dictionary,entries:Array,gear:Dictionary)->int:
	var uid:String=gun.get("uid","")
	if progression_mode!="extraction" or challenge_kit or uid.is_empty() or uid not in [gear.get("weapon",""),gear.get("secondary","")]:return 0
	var legs:Dictionary=catalog.get(_item_in(entries,str(gear.get("legs",""))).get("id",""),{})
	if not Catalog.ForgeGear.matches_family(legs,catalog.get(gun.get("id",""),{})):return 0
	return int(Catalog.ForgeGear.REGIONS[legs.forge_region].mag)

func magazine_capacity(gun: Dictionary) -> int:
	return int(Catalog.weapon_stats(gun).magazine)+_forge_magazine_bonus(gun,inventory,equipped)

func _normalize_magazine_plan(gun: Dictionary,plan: Array) -> bool:
	var excess: int = take_excess_magazine_ammo(gun,_forge_magazine_bonus(gun,plan,equipped))
	if excess == 0:
		return true
	return _plan_add(plan,equipped,str(catalog[gun.id].get("ammo_type","")),excess,clampi(int(gun.get("ammo_rarity",0)),0,Catalog.RAINBOW_AMMO_TIER))

static func take_excess_magazine_ammo(gun: Dictionary,bonus:int=0) -> int:
	var size: float = float(Catalog.weapon_stats(gun).magazine)+bonus
	var excess: int = maxi(0,int(gun.get("ammo",0))-int(round(size)))
	if excess > 0:
		gun.ammo -= excess
	return 0 if bool(gun.get("forge_internal_ammo",false)) else excess

func release_magazine_ammo(gun: Dictionary, carried:bool=false) -> Array[Dictionary]:
	var rounds: Array[Dictionary] = []
	var bonus:=_forge_magazine_bonus(gun,inventory,equipped) if carried else 0
	var excess := take_excess_magazine_ammo(gun,bonus)
	if excess > 0:
		var ammo_id: String = catalog[gun.id].ammo_type
		while excess > 0:
			var stack := mini(excess,int(catalog[ammo_id].stack_max))
			rounds.append(_entry(ammo_id,stack,int(gun.get("ammo_rarity",0))))
			excess -= stack
	return rounds

func craft(id: String) -> String:
	var recipes: Dictionary = Catalog.recipes()
	if not recipes.has(id):
		return "未知制作配方。"
	var recipe: Dictionary = recipes[id]
	var station: String = str(recipe.get("station","hand"))
	if station != "hand" and not bool(flags.get("near_" + station,false)):
		return "请靠近%s再制作。" % ("工作台" if station == "workbench" else "篝火")
	for material in recipe.cost:
		if count_item(material) < int(recipe.cost[material]):
			return "缺少%s：需要 %d，持有 %d。" % [catalog[material].name,int(recipe.cost[material]),count_item(material)]
	var plan: Array = inventory.duplicate(true)
	var counter: int = _next_uid
	for material in recipe.cost: _plan_remove(plan,material,int(recipe.cost[material]))
	if not _plan_add(plan,equipped,str(recipe.result),int(recipe.qty),0):
		_next_uid = counter
		return "没有足够格子放下成品，请先整理背包。"
	_commit(plan)
	add_xp(8)
	return "制作完成：%s" % recipe.name

func buff_remaining(id: String) -> float:
	return maxf(0,float(buffs.get(id,{}).get("remaining",0)))

func _buff_value(family: String, attribute: String) -> float:
	var active: Dictionary = buffs.get(family,{})
	if float(active.get("remaining",0))<=0:return 0.0
	var medicine: Dictionary = catalog.get(str(active.get("item_id",family)),{})
	return float(medicine.get("effects",{}).get(attribute,0.0))

func buff_damage_reduction() -> float:
	return _buff_value("painkiller","damage_reduction")

func attack_stim_bonus() -> float:
	return 0.0 if challenge_kit else _buff_value("assault","damage_bonus")

func weapon_tempo_multiplier() -> float:
	return 1.0 if challenge_kit else 1.0+_buff_value("attack_speed","attack_speed")

func damage_after_flat_guard(amount: float) -> float:
	return maxf(amount*0.65,amount-maxf(0.0,equipped_bonus("guard_flat")))

func _stamina_recovery() -> float:
	var growth: float = _expedition_growth_bonus("recovery") if progression_mode=="extraction" else int(skills.get("recovery",0))*0.18 if progression_mode=="classic" else 0.0
	return 12.0 * (1.0 + growth + operator_bonus("recovery")) + equipped_bonus("stamina_regen_flat")

func tick(delta: float,sprinting: bool,_legacy_needs_flag: bool = false) -> void:
	shield=clampf(shield,0,max_shield())
	if health <= 0 or delta<=0: return
	if challenge_kit:
		var rate := -16.0 if sprinting else _stamina_recovery()
		stamina=clampf(stamina+rate*delta,0.0,max_stamina())
		return
	var recharge_time:float=maxf(0.0,delta-shield_recharge_delay)
	shield_recharge_delay=maxf(0.0,shield_recharge_delay-delta)
	shield=minf(max_shield(),shield+shield_regen()*recharge_time)
	day_time += delta / 60.0
	flags.day = 1 + int(day_time / 24.0)
	if sprinting:
		stamina = maxf(0,stamina - delta * 16.0)
	else:
		var recovery := _stamina_recovery()
		var extra_recovery := _buff_value("adrenaline","stamina_recovery")*minf(delta,buff_remaining("adrenaline"))
		stamina = minf(max_stamina(),stamina + recovery * (delta+extra_recovery))
	health = minf(max_health(),health+_buff_value("regeneration","heal_per_second")*minf(delta,buff_remaining("regeneration")))
	for id in buffs.keys():
		buffs[id].remaining=maxf(0,float(buffs[id].remaining)-delta)
		if float(buffs[id].remaining)<=0: buffs.erase(id)

func serialize() -> Dictionary:
	return {"version":6,"progression_mode":progression_mode,"skill_schema":3,"auto_organize":auto_organize,"secure_case_level":secure_case_level,"shield":shield,"shield_recharge_delay":shield_recharge_delay,"buffs":buffs.duplicate(true),"inventory":inventory.duplicate(true),"equipped":equipped.duplicate(true),"active_weapon_slot":active_weapon_slot,"health":health,"stamina":stamina,"level":level,"xp":xp,"skill_points":skill_points,"skills":skills.duplicate(true),"day_time":day_time,"flags":flags.duplicate(true),"next_uid":_next_uid,"uid_prefix":uid_prefix}

func deserialize(data: Dictionary,mode: String = "") -> void:
	# Talents are persisted by the operator roster, separate from inventory snapshots.
	var active_operator_bonuses := operator_bonuses
	reset()
	operator_bonuses=active_operator_bonuses
	var saved_recharge:float=float(data.get("shield_recharge_delay",0.0))
	shield_recharge_delay=clampf(saved_recharge,0.0,SHIELD_RECHARGE_DELAY) if is_finite(saved_recharge) else 0.0
	uid_prefix=str(data.get("uid_prefix",""))
	auto_organize=bool(data.get("auto_organize",true))
	var saved_case_level: Variant = data.get("secure_case_level", 0)
	if saved_case_level is int or saved_case_level is float:
		secure_case_level = clampi(int(saved_case_level), 0, SECURE_CASE_SIZES.size() - 1)
	if not data.get("inventory",[]) is Array: return
	inventory.clear()
	active_weapon_slot = "weapon"
	equipped = {"weapon":"","secondary":"","helmet":"","vest":"","backpack":"","rig":"","legs":""}
	var seen: Dictionary = {}
	_next_uid = maxi(1,int(data.get("next_uid",1)))
	for source in data.get("inventory",[]):
		if source is Dictionary:
			_next_uid = maxi(_next_uid,uid_counter(str(source.get("uid","")))+1)
	for source in data.get("inventory",[]):
		if source is Dictionary:source=source.duplicate(true);Catalog.migrate_retired_entry(source)
		if not source is Dictionary or not catalog.has(str(source.get("id",""))): continue
		var id: String = str(source.id)
		var remaining: int = maxi(0,int(source.get("qty",1)))
		while remaining > 0:
			var entry: Dictionary = source.duplicate(true)
			entry.qty = mini(remaining,int(catalog[id].stack_max))
			remaining -= int(entry.qty)
			entry.rarity = Catalog.quality_tier(entry)
			entry.uid = str(entry.get("uid",""))
			if entry.uid == "" or seen.has(entry.uid): entry.uid = _entry(id,1,0).uid
			seen[entry.uid] = true
			var valid_plugins: Array = []
			var valid_instances: Array = []
			var regular_ids: Dictionary = {}
			var saved_plugins: Array=entry.plugins if entry.get("plugins") is Array else []
			var saved_instances: Array=entry.plugin_instances if entry.get("plugin_instances") is Array else []
			for index in saved_plugins.size():
				var plugin:=str(saved_plugins[index])
				if catalog.get(plugin,{}).get("kind","")!="plugin":continue
				var instance:Dictionary=saved_instances[index] if index<saved_instances.size() and saved_instances[index] is Dictionary else {}
				# Converted chips can share a model with an original in a different slot.
				if Catalog.RetiredNightChips.REPLACEMENTS.get(instance.get("legacy_chip_id",""),"")!=plugin:
					if regular_ids.has(plugin):continue
					regular_ids[plugin]=true
				valid_plugins.append(plugin)
				valid_instances.append(instance)
			entry.plugins = valid_plugins
			entry.plugin_instances = valid_instances
			entry.ammo = maxi(0,int(entry.get("ammo",0)))
			_normalize_ammo_metadata(entry)
			entry.expanded = bool(entry.get("expanded",false))
			Catalog.normalize_enhancement(entry)
			entry.grid_x = int(entry.get("grid_x",-2))
			entry.grid_y = int(entry.get("grid_y",-2))
			entry.rotated = bool(entry.get("rotated",false))
			entry.favorite = bool(entry.get("favorite",false))
			inventory.append(entry)
	var saved_equipped: Dictionary = data.get("equipped",{}) if data.get("equipped",{}) is Dictionary else {}
	for slot in equipped.keys():
		var uid: String = str(saved_equipped.get(slot,""))
		var entry: Dictionary = get_item(uid)
		if not entry.is_empty() and catalog[entry.id].get("slot","") == ("weapon" if slot == "secondary" else slot) and not uid in equipped.values(): equipped[slot] = uid
	active_weapon_slot = str(data.get("active_weapon_slot","weapon"))
	if active_weapon_slot not in ["weapon","secondary"]: active_weapon_slot = "weapon"
	level = maxi(1,int(data.get("level",1)))
	xp = maxi(0,int(data.get("xp",0)))
	skill_points = maxi(0,int(data.get("skill_points",0)))
	var saved_skills: Dictionary = data.get("skills",{}) if data.get("skills",{}) is Dictionary else {}
	skills=saved_skills.duplicate(true)
	progression_mode="extraction" if saved_skills.has("health") or saved_skills.has("stamina") else "classic"
	var desired_mode: String=mode if mode!="" else str(data.get("progression_mode","classic"))
	if desired_mode==progression_mode:progression_mode=""
	set_progression_mode(desired_mode)
	health=clampf(float(data.get("health",100)),0,max_health())
	stamina=clampf(float(data.get("stamina",100)),0,max_stamina())
	day_time = maxf(0,float(data.get("day_time",8)))
	flags = data.get("flags",{}).duplicate(true) if data.get("flags",{}) is Dictionary else {}
	buffs.clear()
	var saved_buffs = data.get("buffs",{})
	if saved_buffs is Dictionary:
		for family in saved_buffs:
			var effect = saved_buffs[family]
			if not effect is Dictionary:continue
			var item_id := str(effect.get("item_id",family))
			var medicine: Dictionary = catalog.get(item_id,{})
			if medicine.get("kind","")!="medicine" or medicine.get("buff","")!=family:continue
			var remaining := clampf(float(effect.get("remaining",0)),0,float(medicine.duration))
			if remaining>0:buffs[family]={"name":str(medicine.name),"remaining":remaining,"item_id":item_id}
	# Legacy or corrupt layouts are repaired. An overflow tray preserves excess items.
	var plan: Array = inventory.duplicate(true)
	if not _layout(plan,equipped): _layout_partial(plan,equipped)
	_commit(plan)
	shield=clampf(float(data.get("shield",0)),0,max_shield())

func grid_size() -> Vector2i:
	return _grid_for(inventory,equipped)

func backpack_grid_size() -> Vector2i:
	return _backpack_grid_for(inventory,equipped)

func rig_grid_size() -> Vector2i:
	return _rig_grid_for(inventory,equipped)

func secure_grid_size() -> Vector2i:
	return SECURE_CASE_SIZES[secure_case_level] if progression_mode == "extraction" and not challenge_kit else Vector2i.ZERO

func item_is_secured(entry: Dictionary) -> bool:
	var row := int(entry.get("grid_y", -2)) - SECURE_FIRST_ROW
	var cell := Vector2i(int(entry.get("grid_x", -2)), row)
	return _within_secure_grid(entry, cell, bool(entry.get("rotated", false)))

func secure_items() -> Array:
	return inventory.filter(func(entry: Dictionary) -> bool: return item_is_secured(entry))

func secure_value() -> int:
	var total := 0
	for entry: Dictionary in secure_items():
		total += Catalog.item_value(entry)
	return total

func _within_secure_grid(entry: Dictionary, cell: Vector2i, rotated: bool) -> bool:
	var bounds := secure_grid_size()
	if cell.x < 0 or cell.y < 0 or cell.x >= bounds.x or cell.y >= bounds.y:
		return false
	var item_kind := str(catalog.get(entry.get("id", ""), {}).get("kind", ""))
	if item_kind.is_empty() or item_kind == "quest":
		return false
	var size := _size_for(entry, rotated)
	return cell.x + size.x <= bounds.x and cell.y + size.y <= bounds.y

func _backpack_grid_for(entries: Array,gear: Dictionary) -> Vector2i:
	var bag: Dictionary = _item_in(entries,str(gear.get("backpack","")))
	return Vector2i(6,5) if bag.is_empty() else Catalog.storage_grid(bag)

func _rig_grid_for(entries: Array,gear: Dictionary) -> Vector2i:
	var rig: Dictionary = _item_in(entries,str(gear.get("rig","")))
	return Vector2i.ZERO if rig.is_empty() else Catalog.storage_grid(rig)

func _grid_for(entries: Array,gear: Dictionary) -> Vector2i:
	var bag: Vector2i = _backpack_grid_for(entries,gear)
	var rig: Vector2i = _rig_grid_for(entries,gear)
	return Vector2i(maxi(bag.x,rig.x),bag.y+rig.y)

func _capacity_for(entries: Array,gear: Dictionary) -> float:
	if challenge_kit:return 18.0 * (1.0 + _expedition_growth_bonus("carry") + operator_bonus("carry"))
	var bag: Dictionary = _item_in(entries,str(gear.get("backpack","")))
	var total: float = 18.0 + (int(skills.get("carry",0))*4.0 if progression_mode=="classic" else 0.0) + float(catalog.get(bag.get("id",""),{}).get("capacity",0))
	for uid in gear.values():
		var entry: Dictionary = _item_in(entries,str(uid))
		if not entry.is_empty(): total += float(Catalog.enhancement_stats(entry,catalog[entry.id]).capacity_add)
	return total * (1.0 + _expedition_growth_bonus("carry") + operator_bonus("carry")) if progression_mode=="extraction" else total

func item_size(entry: Dictionary) -> Vector2i:
	return _size_for(entry,bool(entry.get("rotated",false)))

const Footprint := preload("res://scripts/item_footprint.gd")

func item_grid_rows(entry: Dictionary,rotated: bool) -> Array:
	var shape: Array = catalog.get(str(entry.get("id","")),{}).get("grid_shape",[])
	return Footprint.rows(_size_for(entry,false),shape,rotated)

func item_cell_count(entry: Dictionary) -> int:
	var shape: Array = catalog.get(str(entry.get("id","")),{}).get("grid_shape",[])
	if not shape.is_empty():return Footprint.area(shape)
	var size := _size_for(entry,false)
	return size.x*size.y

func item_contains_cell(entry: Dictionary, cell: Vector2i) -> bool:
	return Footprint.contains(item_grid_rows(entry,bool(entry.get("rotated",false))),cell)

func item_footprint_label(entry: Dictionary) -> String:
	var dimensions := item_size(entry)
	var cells := item_cell_count(entry)
	return "%d 格 · 异形" % cells if cells!=dimensions.x*dimensions.y else "%d×%d 格" % [dimensions.x,dimensions.y]

func _size_for(entry: Dictionary,rotated: bool) -> Vector2i:
	var size: Array = entry.get("legacy_size",catalog.get(str(entry.get("id","")),{}).get("size",[1,1])) if str(entry.get("id",""))=="legacy_manifest" else catalog.get(str(entry.get("id","")),{}).get("size",[1,1])
	return Vector2i(int(size[1]),int(size[0])) if rotated else Vector2i(int(size[0]),int(size[1]))

func _item_in(entries: Array,uid: String) -> Dictionary:
	for entry in entries:
		if str(entry.get("uid","")) == uid: return entry
	return {}

func can_place(uid: String,cell: Vector2i,rotated: bool) -> bool:
	var entry: Dictionary = get_item(uid)
	if entry.is_empty() or uid in equipped.values(): return false
	return _fits(entry,cell,rotated,inventory,equipped,grid_size())

func _fits(entry: Dictionary,cell: Vector2i,rotated: bool,entries: Array,gear: Dictionary,bounds: Vector2i,layout_entries: Array = []) -> bool:
	var size: Vector2i = _size_for(entry,rotated)
	if cell.y >= SECURE_FIRST_ROW:
		if not _within_secure_grid(entry, cell - Vector2i(0, SECURE_FIRST_ROW), rotated):
			return false
	else:
		if cell.x < 0 or cell.y < 0 or cell.x+size.x > bounds.x or cell.y+size.y > bounds.y: return false
		var region_entries: Array = entries if layout_entries.is_empty() else layout_entries
		var bag: Vector2i = _backpack_grid_for(region_entries,gear)
		var rig: Vector2i = _rig_grid_for(region_entries,gear)
		if cell.y < bag.y:
			if cell.x+size.x>bag.x or cell.y+size.y>bag.y: return false
		else:
			if cell.x+size.x>rig.x or cell.y+size.y>bag.y+rig.y: return false
	var target := Rect2i(cell,size)
	for other in entries:
		if other.uid == entry.uid or other.uid in gear.values() or int(other.get("grid_x",-2)) < 0: continue
		var rect := Rect2i(Vector2i(int(other.grid_x),int(other.grid_y)),item_size(other))
		if target.intersects(rect) and Footprint.intersects(item_grid_rows(entry,rotated),cell,item_grid_rows(other,bool(other.get("rotated",false))),rect.position):
			return false
	return true

func move_item(uid: String,cell: Vector2i,rotated: bool) -> bool:
	if not can_place(uid,cell,rotated): return false
	var entry: Dictionary = get_item(uid)
	entry.grid_x = cell.x
	entry.grid_y = cell.y
	entry.rotated = rotated
	return true

func rotate_item(uid: String) -> bool:
	var entry: Dictionary = get_item(uid)
	if entry.is_empty(): return false
	return move_item(uid,Vector2i(int(entry.get("grid_x",-2)),int(entry.get("grid_y",-2))),not bool(entry.get("rotated",false)))

func _find_spot(entry: Dictionary,entries: Array,gear: Dictionary) -> bool:
	var bounds: Vector2i = _grid_for(entries,gear)
	var preferred: bool = bool(entry.get("rotated",false))
	var bag: Vector2i = _backpack_grid_for(entries,gear)
	for y: int in _preferred_rows(entry,bag.y,bounds.y):
		for rotated in [preferred,not preferred]:
			for x in range(bounds.x):
				if _fits(entry,Vector2i(x,int(y)),rotated,entries,gear,bounds):
					entry.grid_x=x;entry.grid_y=y;entry.rotated=rotated
					return true
	return false

func _preferred_rows(entry: Dictionary, bag_end: int, rig_end: int) -> Array:
	var bag_rows := range(bag_end)
	var rig_rows := range(bag_end,rig_end)
	return rig_rows+bag_rows if catalog[entry.id].kind in ["ammo","medicine"] else bag_rows+rig_rows

func _layout_partial(entries: Array,gear: Dictionary) -> bool:
	var placed: Array = []
	var pending: Array = []
	var bounds: Vector2i = _grid_for(entries,gear)
	for entry in entries:
		if entry.uid in gear.values():
			entry.grid_x = -1
			entry.grid_y = -1
			placed.append(entry)
		elif _fits(entry,Vector2i(int(entry.get("grid_x",-2)),int(entry.get("grid_y",-2))),bool(entry.get("rotated",false)),placed,gear,bounds,entries):
			placed.append(entry)
		else:
			entry.grid_x = -2
			entry.grid_y = -2
			pending.append(entry)
	pending.sort_custom(func(a,b): return item_cell_count(a)>item_cell_count(b))
	var complete: bool = true
	for entry in pending:
		if not _find_spot(entry,entries,gear): complete = false
	return complete

func _pack(entries: Array,gear: Dictionary,order: int = 0,allow_overflow: bool = false) -> bool:
	var pending: Array = []
	var protected: Array = []
	for entry in entries:
		if entry.uid not in gear.values() and item_is_secured(entry):
			var cell := Vector2i(int(entry.grid_x), int(entry.grid_y))
			if _fits(entry, cell, bool(entry.rotated), protected, gear, Vector2i.ZERO):
				protected.append(entry)
				continue
		entry.grid_x = -1 if entry.uid in gear.values() else -2
		entry.grid_y = entry.grid_x
		if not entry.uid in gear.values(): pending.append(entry)
	pending.sort_custom(func(a,b):
		if order==0 and str(gear.get("rig",""))!="":
			var a_supply: bool = catalog[a.id].kind in ["ammo","medicine"]
			var b_supply: bool = catalog[b.id].kind in ["ammo","medicine"]
			if a_supply!=b_supply: return a_supply
		var sa: Vector2i = _size_for(a,false)
		var sb: Vector2i = _size_for(b,false)
		if order == 1: return maxi(sa.x,sa.y) > maxi(sb.x,sb.y)
		if order == 2: return sa.x > sb.x
		return item_cell_count(a)>item_cell_count(b))
	var bag: Vector2i=_backpack_grid_for(entries,gear)
	var rig: Vector2i=_rig_grid_for(entries,gear)
	var occupied: Dictionary={}
	for entry in pending:
		var placed: bool=false
		var preferred: bool=bool(entry.get("rotated",false))
		for y: int in _preferred_rows(entry,bag.y,bag.y+rig.y):
			if placed:break
			var region_width: int=rig.x if int(y)>=bag.y else bag.x
			var region_end: int=bag.y+rig.y if int(y)>=bag.y else bag.y
			for rotated in [preferred,not preferred]:
				if placed:break
				var size: Vector2i=_size_for(entry,rotated)
				if int(y)+size.y>region_end:continue
				var shape := item_grid_rows(entry,rotated)
				for x in range(maxi(0,region_width-size.x+1)):
					var cell := Vector2i(x,y)
					if not Footprint.clear_at(shape,cell,occupied):continue
					entry.grid_x=x;entry.grid_y=int(y);entry.rotated=rotated
					Footprint.stamp(shape,cell,occupied)
					placed=true;break
		if not placed and not allow_overflow:return false
	return true

func _release_equipment_ammo(entries: Array,gear: Dictionary) -> bool:
	for slot in ["weapon","secondary"]:
		var uid:String=equipped.get(slot,"")
		var gun:=_item_in(entries,uid)
		if gun.is_empty():continue
		var old_bonus:=_forge_magazine_bonus(gun,inventory,equipped)
		var new_bonus:=_forge_magazine_bonus(gun,entries,gear)
		if old_bonus<=new_bonus:continue
		var excess:=take_excess_magazine_ammo(gun,new_bonus)
		if excess>0 and not _plan_add(entries,gear,str(catalog[gun.id].ammo_type),excess,int(gun.ammo_rarity)):return false
	return true

func _layout_equipment(entries: Array,gear: Dictionary) -> bool:
	if not _release_equipment_ammo(entries,gear):return false
	if auto_organize or str(gear.get("backpack",""))!=str(equipped.get("backpack","")):
		return _organize_plan(entries,gear)
	# Move the whole rig region with its origin when a different backpack is worn.
	_translate_rig_entries(entries,equipped,gear)
	# Ordinary equipment actions never repack the player's manual arrangement.
	var pending: Array = []
	var bounds: Vector2i = _grid_for(entries,gear)
	for entry in entries:
		if entry.uid in gear.values():
			entry.grid_x = -1
			entry.grid_y = -1
		elif entry.uid in equipped.values():
			entry.grid_x = -2
			entry.grid_y = -2
			pending.append(entry)
	for entry in entries:
		if entry.uid in gear.values() or int(entry.get("grid_x",-2)) < 0: continue
		if not _fits(entry,Vector2i(entry.grid_x,entry.grid_y),bool(entry.rotated),entries,gear,bounds): return false
	for entry in pending:
		if not _find_spot(entry,entries,gear): return false
	return true

func _layout_with_overflow(entries: Array, gear: Dictionary, overflow: Variant) -> bool:
	if _layout_equipment(entries,gear):return true
	if not overflow is Array or (gear.backpack==equipped.backpack and gear.rig==equipped.rig):return false
	# Fill both ordinary regions even when the next large item cannot fit.
	_pack(entries,gear,0,true)
	for index in range(entries.size()-1,-1,-1):
		var item: Dictionary=entries[index]
		if item.uid not in gear.values() and int(item.grid_x)<0:
			overflow.append(item)
			entries.remove_at(index)
	return true

func _layout_effect_change(entries: Array) -> bool:
	# A storage chip or affix can move the rig origin even without swapping gear.
	var old_height: int=_backpack_grid_for(inventory,equipped).y
	var new_height: int=_backpack_grid_for(entries,equipped).y
	if old_height!=new_height and str(equipped.get("rig",""))!="":
		for entry in entries:
			if entry.uid not in equipped.values() and int(entry.get("grid_y",-2))>=old_height and int(entry.grid_y)<SECURE_FIRST_ROW:entry.grid_y+=new_height-old_height
	if auto_organize:return _organize_plan(entries,equipped)
	var bounds: Vector2i=_grid_for(entries,equipped)
	for entry in entries:
		if entry.uid in equipped.values():entry.grid_x=-1;entry.grid_y=-1;continue
		if int(entry.get("grid_x",-2))>=0 and not _fits(entry,Vector2i(entry.grid_x,entry.grid_y),bool(entry.rotated),entries,equipped,bounds):return false
	for entry in entries:
		if entry.uid not in equipped.values() and int(entry.get("grid_x",-2))<0 and not _find_spot(entry,entries,equipped):return false
	return true

func _layout(entries: Array,gear: Dictionary) -> bool:
	if _layout_partial(entries,gear): return true
	for order in range(3):
		if _pack(entries,gear,order): return true
	return false

func _organize_plan(entries: Array,gear: Dictionary) -> bool:
	var original: Array = []
	for item in entries:
		original.append([item.get("grid_x", -2), item.get("grid_y", -2), item.get("rotated", false)])
	if secure_grid_size().x > 0:
		_assign_secure_slots(entries, gear)
		if _pack_ordinary_regions(entries, gear):
			return true
		_restore_positions(entries, original)
	# When the ordinary grid is full, preserve an alternate secure layout that still fits.
	if _pack_ordinary_regions(entries, gear):
		return true
	_restore_positions(entries, original)
	return false

func _assign_secure_slots(entries: Array, gear: Dictionary) -> void:
	var dimensions := secure_grid_size()
	var ranked: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if entry.uid in gear.values():
			continue
		if int(entry.get("grid_y", -2)) >= SECURE_FIRST_ROW:
			entry.grid_x = -2
			entry.grid_y = -2
		if _within_secure_grid(entry, Vector2i.ZERO, false) or _within_secure_grid(entry, Vector2i.ZERO, true):
			ranked.append({"entry": entry, "value": Catalog.sale_value(entry)})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.entry.uid) < str(b.entry.uid) if a.value == b.value else a.value > b.value)
	var secured: Array = []
	var free_cells := dimensions.x * dimensions.y
	for candidate: Dictionary in ranked:
		var entry: Dictionary = candidate.entry
		var cells := item_cell_count(entry)
		if cells > free_cells:
			continue
		if _place_secure_slot(entry, secured, gear, dimensions):
			secured.append(entry)
			free_cells -= cells
			if free_cells == 0:
				break

func _place_secure_slot(entry: Dictionary, secured: Array, gear: Dictionary, dimensions: Vector2i) -> bool:
	var preferred := bool(entry.get("rotated", false))
	for row in dimensions.y:
		for column in dimensions.x:
			var cell := Vector2i(column, SECURE_FIRST_ROW + row)
			for rotated: bool in [preferred, not preferred]:
				if _fits(entry, cell, rotated, secured, gear, Vector2i.ZERO):
					entry.grid_x = cell.x
					entry.grid_y = cell.y
					entry.rotated = rotated
					return true
	return false

func _pack_ordinary_regions(entries: Array, gear: Dictionary) -> bool:
	var bag: Vector2i=_backpack_grid_for(entries,gear);var rig: Vector2i=_rig_grid_for(entries,gear)
	var total_area: int=0
	for item in entries:
		if item.uid in gear.values() or item_is_secured(item):continue
		total_area+=item_cell_count(item)
	if total_area>bag.x*bag.y+rig.x*rig.y:return false
	for order in range(3):
		if _pack(entries,gear,order): return true
	return false

func _restore_positions(entries: Array, original: Array) -> void:
	for index in range(entries.size()):
		entries[index].grid_x=original[index][0];entries[index].grid_y=original[index][1];entries[index].rotated=original[index][2]

func auto_sort() -> bool:
	var plan: Array=inventory.duplicate(true)
	if not _organize_plan(plan,equipped): return false
	_commit(plan,{},true)
	return true

func set_auto_organize(enabled: bool) -> bool:
	if enabled and not auto_sort(): return false
	auto_organize=enabled
	return true

func overflow_items() -> Array:
	var result: Array = []
	for entry in inventory:
		if not entry.uid in equipped.values() and int(entry.get("grid_x",-2)) < 0: result.append(entry)
	return result

func unequip_plan(slot: String, cell: Vector2i = Vector2i(-1, -1), rotated: bool = false, to_storage: bool = false, overflow: Variant = null) -> Dictionary:
	if challenge_kit:
		return {"ok": false, "message": "挑战配装已锁定。"}
	var uid := str(equipped.get(slot, ""))
	if uid.is_empty() or get_item(uid).is_empty():
		return {"ok": false, "message": "这个装备栏是空的。"}
	var plan: Array = inventory.duplicate(true)
	var gear: Dictionary = equipped.duplicate()
	gear[slot] = ""
	var item := _item_in(plan, uid)
	var exact_drop := cell.x >= 0 and cell.y >= 0
	if exact_drop or to_storage:
		if not _release_equipment_ammo(plan,gear):
			return {"ok":false,"message":"卸下后多出的弹药需要背包空间。"}
		plan.erase(item)
	var capacity_changed := slot in ["backpack", "rig"]
	if (capacity_changed or (not exact_drop and not to_storage)) and not _layout_with_overflow(plan, gear, overflow):
		return {"ok": false, "message": "卸下失败：剩余格子不足，请先转移背包或弹挂里的物品。"}
	if exact_drop:
		if not _fits(item, cell, rotated, plan, gear, _grid_for(plan, gear)):
			return {"ok": false, "message": "卸下失败：这个落点放不下装备，请拖到剩余背包内的连续空格。"}
		item.grid_x = cell.x
		item.grid_y = cell.y
		item.rotated = rotated
		plan.append(item)
	return {"ok": true, "inventory": plan, "equipped": gear, "item": item}

func unequip(slot: String, cell: Vector2i = Vector2i(-1, -1), rotated: bool = false, overflow: Variant = null) -> String:
	var plan := unequip_plan(slot, cell, rotated, false, overflow)
	if not plan.ok:
		return str(plan.message)
	_commit(plan.inventory, plan.equipped, true)
	return "已卸下装备并放回背包。"

func insert_entry(entry: Dictionary,merge_stacks: bool = false) -> bool:
	entry=entry.duplicate(true);Catalog.migrate_retired_entry(entry)
	var id: String = str(entry.get("id",""))
	var uid: String = str(entry.get("uid",""))
	if not catalog.has(id) or int(entry.get("qty",0)) <= 0: return false
	if uid != "" and not get_item(uid).is_empty(): return false
	var plan: Array = inventory.duplicate(true)
	var counter: int = _next_uid
	var remaining: int = int(entry.qty)
	if merge_stacks and int(catalog[id].stack_max)>1:
		for existing in plan:
			if existing.uid in equipped.values() or not _stacks_match(existing,entry): continue
			var merged: int=mini(remaining,maxi(0,int(catalog[id].stack_max)-int(existing.qty)))
			existing.qty+=merged;remaining-=merged
			if remaining<=0:
				_commit(plan)
				return true
	var first: bool = true
	while remaining > 0:
		var copy: Dictionary = entry.duplicate(true)
		copy.qty = mini(remaining,int(catalog[id].stack_max))
		remaining -= int(copy.qty)
		if not first or uid == "": copy.uid = _entry(id,1,int(entry.get("rarity",0))).uid
		copy.grid_x = -2
		copy.grid_y = -2
		copy.rotated = bool(copy.get("rotated",false))
		copy.favorite = bool(copy.get("favorite",false))
		copy.attachments = copy.get("attachments",{})
		copy.plugins = copy.get("plugins",[])
		copy.ammo = maxi(0,int(copy.get("ammo",0)))
		copy.rarity = Catalog.quality_tier(copy)
		_normalize_ammo_metadata(copy)
		copy.expanded = bool(copy.get("expanded",false))
		Catalog.normalize_enhancement(copy)
		plan.append(copy)
		if not auto_organize and not _find_spot(copy,plan,equipped):
			_next_uid = counter
			return false
		_next_uid = maxi(_next_uid,uid_counter(str(copy.uid))+1)
		first = false
	if auto_organize and not _organize_plan(plan,equipped):
		_next_uid=counter
		return false
	_commit(plan)
	return true

func extract_entry(uid: String,allow_quest:bool=false) -> Dictionary:
	var entry: Dictionary = get_item(uid)
	if entry.is_empty() or uid in equipped.values() or (not allow_quest and str(catalog[entry.id].kind) == "quest"): return {}
	var result: Dictionary = entry.duplicate(true)
	inventory.erase(entry)
	if auto_organize: auto_sort()
	return result

func _plan_add(plan: Array,gear: Dictionary,id: String,qty: int,rarity: int,favorite: bool = false) -> bool:
	if not catalog.has(id): return false
	rarity=_spawn_rarity(id,rarity)
	var maximum: int = int(catalog[id].get("stack_max",1))
	var remaining: int = qty
	if maximum > 1:
		for entry in plan:
			if entry.id == id and int(entry.get("rarity",0)) == rarity and not entry.uid in gear.values() and _stacks_match(entry,{"id":id,"rarity":rarity,"favorite":favorite}):
				var moved: int = mini(remaining,maxi(0,maximum-int(entry.qty)))
				entry.qty += moved
				remaining -= moved
				if remaining <= 0: return true
	while remaining > 0:
		var amount: int = mini(remaining,maximum)
		var entry: Dictionary = _entry(id,amount,rarity)
		entry.favorite=favorite
		plan.append(entry)
		if not auto_organize and not _find_spot(entry,plan,gear): return false
		remaining -= amount
	return not auto_organize or _organize_plan(plan,gear)

func _plan_take_uid(plan: Array,uid: String,qty: int = 1) -> bool:
	var entry: Dictionary = _item_in(plan,uid)
	if entry.is_empty() or int(entry.qty) < qty: return false
	entry.qty -= qty
	if entry.qty <= 0: plan.erase(entry)
	return true

func _plan_remove(plan: Array,id: String,qty: int) -> bool:
	var remaining: int = qty
	for i in range(plan.size()-1,-1,-1):
		var entry: Dictionary = plan[i]
		if entry.id != id or entry.uid in equipped.values(): continue
		var amount: int = mini(remaining,int(entry.qty))
		entry.qty -= amount
		remaining -= amount
		if entry.qty <= 0: plan.remove_at(i)
		if remaining <= 0: return true
	return false

func _commit(plan: Array,gear: Dictionary = {},layout_ready: bool = false) -> void:
	if auto_organize and not layout_ready: _organize_plan(plan,equipped if gear.is_empty() else gear)
	# Keep surviving dictionaries alive: combat/reload systems may hold their references.
	var previous: Dictionary = {}
	for entry in inventory: previous[entry.uid] = entry
	var updated: Array = []
	for entry in plan:
		if previous.has(entry.uid):
			var original: Dictionary = previous[entry.uid]
			original.clear()
			original.merge(entry,true)
			updated.append(original)
		else: updated.append(entry)
	inventory = updated
	if not gear.is_empty(): equipped = gear.duplicate()
	shield=clampf(shield,0,max_shield())

	inventory_committed.emit()

func get_active_weapon() -> Dictionary:
	return get_equipped(active_weapon_slot)

func select_weapon(slot: String) -> void:
	if slot in ["weapon","secondary"] and (not challenge_kit or equipped[slot] != ""):active_weapon_slot = slot

func equip_weapon(uid: String,slot: String) -> String:
	if challenge_kit:return "挑战配装已锁定。"
	var entry: Dictionary = get_item(uid)
	if entry.is_empty() or catalog[entry.id].get("kind","") not in ["gun","melee"]: return "这件物品不是武器。"
	if slot not in ["weapon","secondary"]: return "无效武器栏。"
	var plan: Array = inventory.duplicate(true)
	var gear: Dictionary = equipped.duplicate()
	var other: String = "secondary" if slot == "weapon" else "weapon"
	if str(gear.get(other,"")) == uid: gear[other] = str(gear.get(slot,""))
	gear[slot] = uid
	if not _layout_equipment(plan,gear): return "更换失败：没有空位放回原武器，请先整理。"
	_commit(plan,gear)
	active_weapon_slot = slot
	return "已装备%s：%s" % ["主武器" if slot == "weapon" else "副武器",catalog[entry.id].name]

func bag_expansion_cost(uid: String) -> Dictionary:
	var entry: Dictionary = get_item(uid)
	if entry.is_empty() or catalog[entry.id].get("slot","") != "backpack": return {}
	var count: int = int(entry.get("bag_expansions",0))
	if count >= 2: return {}
	return {"cloth":8+count*4,"scrap":6+count*4,"electronics":2+count}

func expand_backpack(uid: String) -> String:
	var cost: Dictionary = bag_expansion_cost(uid)
	if cost.is_empty(): return "请选择未完成两次扩容的背包。"
	for id in cost:
		if count_item(id)<int(cost[id]): return "扩容材料不足：%s ×%d。" % [catalog[id].name,cost[id]]
	var plan: Array = inventory.duplicate(true)
	for id in cost: _plan_remove(plan,id,int(cost[id]))
	var bag: Dictionary = _item_in(plan,uid)
	var old_height: int = _backpack_grid_for(plan,equipped).y
	bag.bag_expansions = int(bag.get("bag_expansions",0))+1
	_shift_rig_origin(plan,equipped,old_height)
	_commit(plan)
	return "背包增加 1 行，内容物减重提高 2.5%。原摆放保持不变。"

func _normalize_ammo_metadata(entry: Dictionary) -> void:
	Catalog.normalize_mounted_attachments(entry)
	entry.plugin_instances=Catalog.installed_plugins(entry)
	entry.plugin_favorites=entry.get("plugin_favorites",{}).duplicate(true) if entry.get("plugin_favorites",{}) is Dictionary else {}
	for slot in entry.plugin_favorites:entry.plugin_favorites[slot]=bool(entry.plugin_favorites[slot])
	entry.ammo_rarity = clampi(int(entry.get("ammo_rarity",0)),0,Catalog.RAINBOW_AMMO_TIER)
	entry.preferred_ammo_rarity = -1
	entry.plugin_rarities=entry.get("plugin_rarities",{}).duplicate(true) if entry.get("plugin_rarities",{}) is Dictionary else {}
	for slot in entry.plugin_rarities:entry.plugin_rarities[slot]=clampi(int(entry.plugin_rarities[slot]),0,6)

func _translate_rig_entries(entries: Array,old_gear: Dictionary,new_gear: Dictionary) -> void:
	if str(old_gear.get("rig",""))=="": return
	var old_height: int = _backpack_grid_for(inventory,old_gear).y
	var new_height: int = _backpack_grid_for(entries,new_gear).y
	if old_height==new_height: return
	for entry in entries:
		if entry.uid in old_gear.values(): continue
		if int(entry.get("grid_y",-2))>=old_height and int(entry.grid_y)<SECURE_FIRST_ROW: entry.grid_y += new_height-old_height

func _shift_rig_origin(entries: Array,gear: Dictionary,old_height: int) -> void:
	if str(gear.get("rig",""))=="": return
	var offset: int = _backpack_grid_for(entries,gear).y-old_height
	if offset==0: return
	for entry in entries:
		if not entry.uid in gear.values() and int(entry.get("grid_y",-2))>=old_height and int(entry.grid_y)<SECURE_FIRST_ROW: entry.grid_y += offset

func apply_bag_expansion(uid: String) -> bool:
	var item: Dictionary = get_item(uid)
	if item.is_empty() or catalog[item.id].get("slot","")!="backpack" or int(item.get("bag_expansions",0))>=2: return false
	var plan: Array = inventory.duplicate(true)
	var old_height: int = _backpack_grid_for(plan,equipped).y
	var bag: Dictionary = _item_in(plan,uid)
	bag.bag_expansions=int(bag.get("bag_expansions",0))+1
	_shift_rig_origin(plan,equipped,old_height)
	_commit(plan)
	return true

func carried_value() -> int:
	var total: int = 0
	for entry in inventory:
		total += Catalog.item_value(entry)
	return total

func occupied_cells() -> int:
	var total: int = 0
	for entry in inventory:
		if not entry.uid in equipped.values() and int(entry.get("grid_x",-2))>=0:
			total += item_cell_count(entry)
	return total

func _ammo_count(entries: Array,id: String,tier: int) -> int:
	var amount: int = 0
	for entry in entries:
		if entry.id==id and int(entry.get("rarity",0))==tier: amount += int(entry.qty)
	return amount

func _chosen_ammo_tier(gun: Dictionary,entries: Array) -> int:
	var preferred: int = clampi(int(gun.get("preferred_ammo_rarity",-1)),-1,Catalog.RAINBOW_AMMO_TIER)
	if preferred>=0: return preferred
	var id: String = str(catalog.get(gun.get("id",""),{}).get("ammo_type",""))
	for tier in range(Catalog.RAINBOW_AMMO_TIER,-1,-1):
		if _ammo_count(entries,id,tier)>0: return tier
	return clampi(int(gun.get("ammo_rarity",0)),0,Catalog.RAINBOW_AMMO_TIER)

func count_ammo(ammo_id: String,tier: int) -> int:
	return _ammo_count(inventory,ammo_id,tier)

func ammo_available(gun: Dictionary) -> int:
	if catalog.get(gun.get("id",""),{}).get("kind","")!="gun": return 0
	if challenge_kit:return int(ChallengeLoadout.weapon_stats(gun).magazine)
	if Catalog.ForgeGear.uses_internal_magazine(catalog[gun.id]):return magazine_capacity(gun)
	return _ammo_count(inventory,str(catalog[gun.id].ammo_type),_chosen_ammo_tier(gun,inventory))

func has_special_rounds(gun: Dictionary) -> bool:
	var id:String=catalog.get(gun.get("id",""),{}).get("ammo_type","")
	return _ammo_count(inventory,id,_chosen_ammo_tier(gun,inventory))>0

func select_ammo(uid: String,tier: int) -> String:
	if challenge_kit:return "挑战使用统一的补给弹药。"
	var gun: Dictionary = get_item(uid)
	if gun.is_empty() or catalog[gun.id].kind!="gun": return "请选择枪械。"
	if tier < -1 or tier > Catalog.RAINBOW_AMMO_TIER: return "请选择自动，或七档弹药品质中的一种。"
	var plan: Array = inventory.duplicate(true)
	var candidate: Dictionary = _item_in(plan,uid)
	candidate.preferred_ammo_rarity=tier
	var chosen: int = _chosen_ammo_tier(candidate,plan)
	var counter: int = _next_uid
	if int(candidate.get("ammo",0))>0 and not bool(candidate.get("forge_internal_ammo",false)) and chosen!=int(candidate.get("ammo_rarity",0)):
		var amount: int = int(candidate.ammo)
		candidate.ammo=0
		if not _plan_add(plan,equipped,str(catalog[gun.id].ammo_type),amount,int(candidate.get("ammo_rarity",0))):
			_next_uid=counter
			return "格子不足，无法退回原品质弹药；切换未生效。"
	_commit(plan)
	return "弹药选择：%s。" % ("自动使用最高品质" if tier<0 else str(Catalog.RARITY_NAMES[tier]))

func reload_weapon(uid: String) -> String:
	var gun: Dictionary = get_item(uid)
	if gun.is_empty() or catalog[gun.id].kind!="gun": return "请选择枪械。"
	if challenge_kit:
		gun.ammo = int(ChallengeLoadout.weapon_stats(gun).magazine)
		gun.ammo_rarity = 0
		return "装填完成。备弹无限。"
	var chosen: int = _chosen_ammo_tier(gun,inventory)
	var id: String = str(catalog[gun.id].ammo_type)
	var reserve: int = _ammo_count(inventory,id,chosen)
	var free_source:bool=Catalog.ForgeGear.uses_internal_magazine(catalog[gun.id])
	var has_internal:bool=Catalog.forge_uses_internal_ammo(gun) and free_source
	var maximum := magazine_capacity(gun)
	if reserve<=0 and free_source:
		if not has_internal:return "本匣仍有强化专弹。打完后自动装填内置弹药。"
		gun.ammo=maximum
		gun.ammo_rarity=Catalog.RAINBOW_AMMO_TIER
		gun.forge_internal_ammo=true
		return "内置弹药已装满。"
	if reserve<=0: return "没有匹配口径的备用弹药。"
	if not has_internal and int(gun.get("preferred_ammo_rarity",-1))<0 and int(gun.get("ammo",0))>0 and chosen<int(gun.get("ammo_rarity",0)):
		return "当前弹匣品质较高，打空后自动装填备用弹药。"
	var same: bool = not has_internal and chosen==int(gun.get("ammo_rarity",0))
	var loaded: int = int(gun.get("ammo",0)) if same else 0
	var amount: int = mini(reserve,maxi(0,maximum-loaded))
	if amount<=0: return "弹匣已满。"
	var plan: Array = inventory.duplicate(true)
	var candidate: Dictionary = _item_in(plan,uid)
	var remaining: int = amount
	for index in range(plan.size()-1,-1,-1):
		var entry: Dictionary = plan[index]
		if entry.id!=id or int(entry.get("rarity",0))!=chosen: continue
		var taken: int = mini(remaining,int(entry.qty))
		entry.qty-=taken;remaining-=taken
		if entry.qty<=0: plan.remove_at(index)
		if remaining<=0: break
	var counter: int = _next_uid
	if not same and not has_internal and int(candidate.get("ammo",0))>0:
		if not _plan_add(plan,equipped,id,int(candidate.ammo),int(candidate.get("ammo_rarity",0))):
			_next_uid=counter
			return "格子不足，无法收回原品质弹药；换弹未生效。"
	candidate.ammo=loaded+amount
	candidate.ammo_rarity=chosen
	candidate.erase("forge_internal_ammo")
	_commit(plan)
	return "已装填 %d 发%s弹药。" % [amount,Catalog.RARITY_NAMES[chosen]]

func _stack_metadata(entry: Dictionary) -> Dictionary:
	var metadata: Dictionary=entry.duplicate(true)
	for key in ["uid","qty","grid_x","grid_y","rotated"]:metadata.erase(key)
	var defaults: Dictionary={"rarity":0,"favorite":false,"bound":false,"raid_found":0,"raid_extracted":0,"attachments":{},"plugins":[],"attachment_rarities":{},"plugin_rarities":{},"attachment_favorites":{},"plugin_favorites":{},"plugin_instances":[],"ammo":0,"ammo_rarity":0,"preferred_ammo_rarity":-1,"expanded":false,"upgrade":0,"affixes":[],"bag_expansions":0,"progression_version":1,"legacy_affix_slots":0,"affix_locks":[]}
	for key in defaults:
		if not metadata.has(key):metadata[key]=defaults[key]
	metadata.favorite=bool(metadata.favorite);metadata.bound=bool(metadata.bound)
	return metadata

func _stacks_match(a: Dictionary,b: Dictionary) -> bool:
	return _stack_metadata(a)==_stack_metadata(b)

func max_insertable_quantity(entry: Dictionary,merge_stacks: bool = false) -> int:
	var id: String=str(entry.get("id",""))
	var desired: int=maxi(0,int(entry.get("qty",0)))
	if not catalog.has(id) or desired<=0:return 0
	var candidate: Dictionary=entry.duplicate(true)
	var stack_max: int=int(catalog[id].stack_max)
	if stack_max>1:candidate.erase("uid")
	# Area is a cheap upper bound, including overflow entries and invalid bounding corners.
	# It never assumes that fragmented free cells can actually hold a rectangle.
	var bag: Vector2i=backpack_grid_size();var rig: Vector2i=rig_grid_size()
	var free_cells: int=bag.x*bag.y+rig.x*rig.y
	var secure := secure_grid_size()
	if auto_organize: free_cells += secure.x * secure.y
	var merge_room: int=0
	for existing in inventory:
		if existing.uid in equipped.values():continue
		if auto_organize or not item_is_secured(existing): free_cells-=item_cell_count(existing)
		if merge_stacks and stack_max>1 and _stacks_match(existing,candidate):merge_room+=maxi(0,stack_max-int(existing.qty))
	var incoming_cells := item_cell_count(candidate)
	var high: int=mini(desired,merge_room+int(maxi(0,free_cells)/incoming_cells)*stack_max)
	if high<=0:return 0
	var probe: SurvivalState=SurvivalState.new()
	probe.equipped=equipped.duplicate(true);probe.skills=skills.duplicate(true);probe.progression_mode=progression_mode
	probe.active_weapon_slot=active_weapon_slot;probe.auto_organize=auto_organize
	probe.challenge_kit=challenge_kit
	probe.secure_case_level=secure_case_level
	probe.inventory=inventory.duplicate(true);probe._next_uid=_next_uid
	candidate.qty=high
	if probe.insert_entry(candidate,merge_stacks):return high
	var low: int=0
	high-=1
	while low<high:
		var middle: int=int((low+high+1)/2)
		probe.inventory=inventory.duplicate(true);probe._next_uid=_next_uid
		candidate.qty=middle
		if probe.insert_entry(candidate,merge_stacks):low=middle
		else:high=middle-1
	return low


func receive_entry(entry: Dictionary,merge_stacks: bool = false) -> bool:
	return insert_entry(entry,merge_stacks)

func insert_entry_at(entry: Dictionary,cell: Vector2i,rotated: bool) -> bool:
	var id: String=str(entry.get("id",""))
	if not catalog.has(id) or int(entry.get("qty",0))>int(catalog[id].stack_max):return false
	var probe: SurvivalState=SurvivalState.new()
	var snapshot: Dictionary=serialize();snapshot.auto_organize=false
	probe.deserialize(snapshot)
	var incoming: Dictionary=entry.duplicate(true);incoming.rotated=rotated
	var uid: String=str(incoming.get("uid",""))
	if uid=="":uid="item_%d"%probe._next_uid;incoming.uid=uid
	# Place without demanding an unrelated temporary free rectangle.
	incoming.grid_x=cell.x;incoming.grid_y=cell.y
	if not probe._fits(incoming,cell,rotated,probe.inventory,probe.equipped,probe.grid_size()):return false
	var result: Dictionary=probe._receive_external(incoming,"",cell,rotated)
	if not result.ok:return false
	var previous: bool=auto_organize;auto_organize=false
	_commit(probe.inventory.duplicate(true),probe.equipped);_next_uid=probe._next_uid
	auto_organize=previous
	return true

func _receive_external(entry: Dictionary,slot: String,cell: Vector2i = Vector2i(-2,-2),rotated: bool = false,overflow: Variant=null) -> Dictionary:
	var id: String=str(entry.get("id",""))
	if not catalog.has(id) or int(entry.get("qty",0))!=1 and slot!="":return {"ok":false,"message":"请选择一件可装备物品。"}
	if int(entry.get("qty",0))<=0:return {"ok":false,"message":"物品数量无效。"}
	var data: Dictionary=catalog[id]
	if slot!="" and (not equipped.has(slot) or str(data.get("slot",""))!=("weapon" if slot=="secondary" else slot)):
		return {"ok":false,"message":"物品与装备栏不匹配。"}
	var uid: String=str(entry.get("uid",""))
	if uid!="" and not get_item(uid).is_empty():return {"ok":false,"message":"这件物品已经在随身装备中。"}
	var counter: int=_next_uid
	var copy: Dictionary=_entry(id,int(entry.qty),int(entry.get("rarity",0)))
	var generated_uid: String=str(copy.uid)
	copy.merge(entry.duplicate(true),true)
	if not entry.has("progression_version"):copy.erase("progression_version")
	if uid=="":uid=generated_uid
	copy.uid=uid;copy.grid_x=cell.x;copy.grid_y=cell.y;copy.rotated=rotated if cell.x>=0 else bool(copy.get("rotated",false))
	copy.rarity=Catalog.quality_tier(copy)
	_normalize_ammo_metadata(copy);Catalog.normalize_enhancement(copy)
	var plan: Array=inventory.duplicate(true);plan.append(copy)
	var gear: Dictionary=equipped.duplicate()
	if slot!="":gear[slot]=uid
	var fits: bool=_layout_with_overflow(plan,gear,overflow) if slot!="" else _fits(copy,cell,rotated,plan,gear,_grid_for(plan,gear))
	if not fits:
		_next_uid=counter
		return {"ok":false,"message":"更换失败：新容积放不下随身物品和旧装备，所有物品保持原样。"}
	_next_uid=maxi(_next_uid,uid_counter(uid)+1)
	_commit(plan,gear,true)
	if slot in ["weapon","secondary"]:active_weapon_slot=slot
	return {"ok":true,"uid":uid,"message":"已直接装备：%s。"%data.name if slot!="" else "物品已放入指定格。"}

func receive_and_equip(entry: Dictionary,slot: String,overflow: Variant=null) -> Dictionary:
	return _receive_external(entry,slot,Vector2i(-2,-2),false,overflow)


func receive_entry_at(entry: Dictionary,cell: Vector2i,rotated: bool) -> bool:
	return insert_entry_at(entry,cell,rotated)

func can_insert_entry_at(entry: Dictionary,cell: Vector2i,rotated: bool) -> bool:
	var id: String=str(entry.get("id",""))
	if not catalog.has(id) or int(entry.get("qty",0))<=0 or int(entry.get("qty",0))>int(catalog[id].stack_max):return false
	var uid: String=str(entry.get("uid",""))
	if uid!="" and not get_item(uid).is_empty():return false
	var candidate: Dictionary=entry.duplicate(true)
	candidate.uid=uid if uid!="" else "external_preview"
	return _fits(candidate,cell,rotated,inventory,equipped,grid_size())

static func uid_counter(uid:String)->int:
	# Namespaced co-op identifiers contain random hexadecimal raid IDs, not integers.
	if not "item_" in uid:return 0
	var suffix:String=uid.get_slice("_",uid.get_slice_count("_")-1)
	if suffix.length()>9 or not suffix.is_valid_int():return 0
	return maxi(0,int(suffix))
