class_name ExpeditionState
extends RefCounted

const Economy=preload("res://scripts/economy.gd")
const Barter := preload("res://scripts/harbor_barter.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Raids = preload("res://scripts/raid_catalog.gd")
const Skins = preload("res://scripts/skins.gd")
const Pets = preload("res://scripts/pet_catalog.gd")
const ChallengeRules = preload("res://scripts/boss_challenge_rules.gd")
const RacingCourse = preload("res://scripts/racing_course.gd")
const RacingSim = preload("res://scripts/racing_sim.gd")
const RACING_SCORE_RULE := 1
const RACING_RECORD_SEASON := 1
const MAX_RECORD_TIME := 0x7fffffffffffffff
const SECURE_CASE_CORE := "secure_case_core"
const WORKSHOP_PRICE_MULTIPLIER: int=2
const WALLET_RESET_VERSION: int=1
const RACING_CHIP_GIFT := {"car_upgrade_gold":3,"car_upgrade_red":2}
const RACING_FINAL_POWER := 150000
const RACING_WEAPON_REWARD_LEVEL := 50
const RACING_CHAMPION := "champion"
const RACING_ACHIEVEMENTS := {
	"harbor_driver":{"name":"港湾车手","power":50000,"credits":1000000},
	"track_leader":{"name":"赛道领航员","power":100000,"credits":10000000},
	RACING_CHAMPION:{"name":"全域冠军","power":RACING_FINAL_POWER},
}
const RACING_CHAMPION_REWARDS := {
	"car_m4":{"pet":"corgi"},
	"car_ep9":{"item":"ep9_lightsaber","upgrade":RACING_WEAPON_REWARD_LEVEL},
}
var skins=Skins.new()
var credits: int = 30000
var pending_coins: int = 0
var pending_collections: Dictionary = {}
var monster_kills: Dictionary = {}
var equipped_pet: String = ""
var _earned_pets: Dictionary = {}
var collection_log: Dictionary = {}
var collection_discoveries: Dictionary = {}
var economy_version: int = 4
var current_raid_id: int = 0
var settled_raids: Dictionary = {}
var warehouse: Array = []
var stations: Dictionary = _available_stations()
var _roll_counter: int = 0
var first_voyage: Dictionary = {}
var revision: int = 0
var last_upgrade_result: Dictionary = {}
var ammo_targets: Dictionary = {"weapon":-1,"secondary":-1}
var history: Array = []
const NO_RETURN_CLEAR_RULE := 1
var no_return_map_ranks: Dictionary = {}
var no_return_unlocked_rank: int:
	get: return no_return_rank("dam")
	set(value):
		no_return_map_ranks["dam"] = clampi(value,0,Raids.MAX_NO_RETURN_DEPTH)
var starter_car_claimed := false
var racing_records: Dictionary = {}
var racing_upgrades: Dictionary = {}
var contract_claims: Dictionary = {}
const ForgeChapters := preload("res://scripts/forge_chapters.gd")
var forge_progress: Dictionary = {}
var forge_pending: Array = []
var forge_locks: int = 0
var racing_chip_gift_claimed := false
var racing_achievement_claims: Dictionary = {}
var no_return_unlocked: bool:
	get: return no_return_unlocked_rank>0
var _history_ids: Dictionary = {}
var _boss_reward_claims: Dictionary = {}
static var _shop_cache: Dictionary = {}
static var _shop_cache_version: int = 0
static var _enhancement_price_cache: Dictionary = {}

func reset(state: SurvivalState) -> void:
	first_voyage = {"status":"ready"}
	equipped_pet="";_earned_pets.clear()
	monster_kills.clear()
	revision+=1
	skins.reset()
	credits=30000
	warehouse.clear()
	stations=_available_stations()
	_roll_counter=0
	last_upgrade_result.clear()
	ammo_targets={"weapon":-1,"secondary":-1};history.clear();_history_ids.clear()
	_boss_reward_claims.clear()
	no_return_map_ranks.clear()
	contract_claims.clear()
	forge_progress.clear()
	forge_pending.clear()
	forge_locks = 0
	starter_car_claimed=false
	racing_records.clear()
	racing_upgrades.clear()
	racing_chip_gift_claimed=false
	racing_achievement_claims.clear()
	economy_version=4
	begin_raid()
	collection_log.clear()
	collection_discoveries.clear()
	settled_raids.clear()
	# New expedition only: no hidden material bundles or repeat-load subsidies.
	for entry in state.inventory.duplicate():
		if state.catalog[entry.id].kind == "material":state.inventory.erase(entry)
		else:entry.raid_found=0
	var starter_weapon := state.get_equipped("weapon")
	if starter_weapon.get("id","")=="crowbar":
		starter_weapon.upgrade=10
		Catalog.normalize_enhancement(starter_weapon)
	for pair in [["glock17",1],["ammo_9mm",60],["bandage",3],["medkit",1],["adrenaline",1]]:
		var remaining: int = int(pair[1])
		while remaining>0:
			var amount: int = mini(remaining,int(state.catalog[pair[0]].stack_max))
			var supply: Dictionary = state._entry(str(pair[0]),amount,0)
			supply.raid_found=0
			warehouse.append(supply)
			remaining-=amount

static func _available_stations() -> Dictionary:
	var available := {}
	for id in station_defs():
		available[id] = true
	return available

static func station_defs() -> Dictionary:
	return {
		"stash":{"name":"物资仓库","desc":"不限格子的基地仓储；基础补给商店免费开放，商品按标价购买。"},
		"radio":{"name":"行动电台","desc":"选择专属行动地图、档位和风险。"},
		"weapon_bench":{"name":"武器工坊","desc":"强化已穿戴武器至 +100；枪械与弹药可购买，配件需探索获得。"},
		"armor_bench":{"name":"装具工坊","desc":"强化防护装具至 +100，扩展背包；所有装具型号可直接购买。"},
		"recycler":{"name":"精密重铸台","desc":"配合对应工坊，整组重洗未锁定词条；锁定勾选免费，洗练总价包含锁定词条维护费。"},
		"med_bench":{"name":"医疗站","desc":"购买回血药品与临时增益药剂。"},
		"construction_bench":{"name":"科技工坊","desc":"制作高效创伤药剂与重型弹药；枪械配件及芯片需探索获得。"}
	}

func _find(state: SurvivalState,uid: String) -> Dictionary:
	var entry: Dictionary = state.get_item(uid)
	if not entry.is_empty():return entry
	for item in warehouse:
		if str(item.get("uid",""))==uid:return item
	return {}

func store(state: SurvivalState, uid: String, rotation: Variant = null, allow_unequip: bool = false) -> String:
	for entry in warehouse:
		if entry.uid==uid:return "这件物品已在仓库。"
	var entry: Dictionary
	var worn_slot := str(state.equipped.find_key(uid)) if uid in state.equipped.values() else ""
	if worn_slot.is_empty():
		entry = state.extract_entry(uid)
		if entry.is_empty():
			return "已装备或剧情物品不能入库，请先卸下装备。"
	else:
		if not allow_unequip:
			return "已装备或剧情物品不能入库，请先卸下装备。"
		var overflow: Array=[]
		var plan := state.unequip_plan(worn_slot, Vector2i(-1, -1), false, true, overflow)
		if not plan.ok:
			return str(plan.message)
		entry = plan.item
		warehouse.append_array(overflow)
		state._commit(plan.inventory, plan.equipped, true)
	if rotation is bool:
		entry.rotated = rotation
	elif state.catalog[entry.id].kind=="gun":
		entry.rotated = false
	entry.grid_x = -2
	entry.grid_y = -2
	warehouse.append(entry)
	revision+=1
	return "已入库：%s。" % state.catalog[entry.id].name

func retrieve(state: SurvivalState,uid: String) -> String:
	_reserve_warehouse_uids(state)
	for entry in warehouse:
		if entry.uid!=uid:continue
		var incoming: Dictionary = entry.duplicate(true)
		if state.catalog[entry.id].kind=="gun":incoming.rotated=false
		if not state.insert_entry(incoming):return "背包没有足够连续格子，请先整理。"
		warehouse.erase(entry)
		revision+=1
		return "已取回：%s。" % state.catalog[entry.id].name
	return "仓库中没有这件物品。"

func store_all(state: SurvivalState) -> String:
	var count: int = 0
	for entry in state.inventory.duplicate():
		if entry.uid in state.equipped.values() or state.catalog[entry.id].kind=="quest" or bool(entry.get("favorite",false)):continue
		var moved: Dictionary = state.extract_entry(str(entry.uid))
		if not moved.is_empty():
			if state.catalog[moved.id].kind=="gun":moved.rotated=false
			warehouse.append(moved);count+=1
	if count>0:revision+=1
	return "已将 %d 件随身物品放入仓库，装备、剧情和收藏物品仍随身携带。" % count

func sale_value(entry: Dictionary) -> int:
	return Catalog.sale_value(entry)

func _warehouse_entry(uid: String) -> Dictionary:
	for entry: Dictionary in warehouse:
		if str(entry.uid)==uid:return entry
	return {}

func _warehouse_same_supply(entry: Dictionary, selected: Dictionary) -> bool:
	return entry.id==selected.id and Catalog.quality_tier(entry)==Catalog.quality_tier(selected)

func _warehouse_same_protection(entry: Dictionary, selected: Dictionary) -> bool:
	return bool(entry.get("favorite",false))==bool(selected.get("favorite",false)) and bool(entry.get("bound",false))==bool(selected.get("bound",false))

func _warehouse_supply_sellable(entry: Dictionary) -> bool:
	return not bool(entry.get("favorite",false)) and not bool(entry.get("bound",false))

func warehouse_quantity_quote(uid: String) -> Dictionary:
	var selected := _warehouse_entry(uid)
	var data: Dictionary = Catalog.items().get(str(selected.get("id","")),{})
	if data.get("kind","") not in ["ammo","medicine"]:
		return {"ok":false,"available":0,"sellable":0,"stack_limit":0,"default_quantity":0}
	var stack_limit := int(data.stack_max)
	var available := 0
	var sellable := 0
	for entry: Dictionary in warehouse:
		if not _warehouse_same_supply(entry,selected):continue
		if _warehouse_same_protection(entry,selected):available+=int(entry.qty)
		if _warehouse_supply_sellable(entry):sellable+=int(entry.qty)
	return {"ok":true,"available":available,"sellable":sellable,"stack_limit":stack_limit,"default_quantity":mini(int(selected.qty),stack_limit)}

func withdraw_warehouse_quantity(state: SurvivalState, uid: String, quantity: int = -1) -> Dictionary:
	var quote := warehouse_quantity_quote(uid)
	var desired := int(quote.default_quantity) if quantity==-1 else quantity
	var failure := {"ok":false,"qty":0,"credits":0,"message":"请选择有效的取出数量。"}
	if not quote.ok or desired<=0 or desired>int(quote.available):return failure

	var probe := SurvivalState.new()
	var snapshot := state.serialize()
	snapshot.auto_organize=false
	probe.deserialize(snapshot,state.progression_mode)
	probe.auto_organize=state.auto_organize
	_reserve_warehouse_uids(probe)
	var store_plan := warehouse.duplicate(true)
	var selected: Dictionary = _warehouse_entry(uid)
	var ordered := store_plan.duplicate()
	for entry: Dictionary in ordered:
		if str(entry.uid)==uid:
			ordered.erase(entry)
			ordered.push_front(entry)
			break
	var remaining := desired
	for entry: Dictionary in ordered:
		if not _warehouse_same_supply(entry,selected) or not _warehouse_same_protection(entry,selected):continue
		var count := mini(remaining,int(entry.qty))
		var incoming := entry.duplicate(true)
		incoming.qty=count
		incoming.rotated=false
		if count<int(entry.qty):incoming.erase("uid")
		if not probe.insert_entry(incoming,true):
			failure.message="随身格子放不下该数量，物品仍在仓库。"
			return failure
		entry.qty-=count
		if int(entry.qty)==0:store_plan.erase(entry)
		remaining-=count
		if remaining==0:break
	state._commit(probe.inventory, probe.equipped)
	state._next_uid=probe._next_uid
	_commit_warehouse(store_plan)
	revision+=1
	return {"ok":true,"qty":desired,"credits":0,"message":"已取出%s ×%d。"%[state.catalog[selected.id].name,desired]}

func sell_warehouse_quantity(uid: String, quantity: int) -> Dictionary:
	var quote := warehouse_quantity_quote(uid)
	if not quote.ok or quantity<=0 or quantity>int(quote.sellable):
		return {"ok":false,"qty":0,"credits":0,"message":"请选择有效的出售数量。"}
	var selected := _warehouse_entry(uid)
	var value := sale_value({"id":selected.id,"rarity":Catalog.quality_tier(selected),"qty":quantity})
	var remaining := quantity
	for index in range(warehouse.size()-1,-1,-1):
		var entry: Dictionary = warehouse[index]
		if not _warehouse_same_supply(entry,selected) or not _warehouse_supply_sellable(entry):continue
		var count := mini(remaining,int(entry.qty))
		entry.qty-=count
		if int(entry.qty)==0:warehouse.remove_at(index)
		remaining-=count
		if remaining==0:break
	credits+=value
	revision+=1
	return {"ok":true,"qty":quantity,"credits":value,"message":"已出售%s ×%d，获得 %d 金币。"%[Catalog.items()[selected.id].name,quantity,value]}

func sort_warehouse() -> void:
	var catalogue := Catalog.items()
	var original := {}
	for index in warehouse.size():original[str(warehouse[index].uid)]=index
	warehouse.sort_custom(func(left: Dictionary, right: Dictionary):
		var a := Catalog.quality_tier(left)
		var b := Catalog.quality_tier(right)
		if a!=b:return a>b
		var left_kind: String = catalogue[left.id].kind
		var right_kind: String = catalogue[right.id].kind
		if left_kind!=right_kind:return left_kind<right_kind
		if left.id!=right.id:return str(left.id)<str(right.id)
		return int(original[str(left.uid)])<int(original[str(right.uid)]))
	revision+=1

func sell_items(state: SurvivalState,uids: Array) -> String:
	var equipped_uids := state.equipped.values()
	var requested := {}
	for raw_uid in uids:
		var uid := str(raw_uid)
		if uid not in equipped_uids:requested[uid] = true
	var total := 0
	var sold := 0
	var remaining_carry: Array = []
	for entry in state.inventory:
		if requested.erase(str(entry.uid)) and not bool(entry.get("favorite",false)):
			total += sale_value(entry)
			sold += 1
		else:
			remaining_carry.append(entry)
	if sold > 0:
		state.inventory = remaining_carry
		if state.auto_organize:state.auto_sort()
	if not requested.is_empty():
		var remaining_warehouse: Array = []
		for entry in warehouse:
			if requested.erase(str(entry.uid)) and not bool(entry.get("favorite",false)):
				total += sale_value(entry)
				sold += 1
			else:
				remaining_warehouse.append(entry)
		warehouse = remaining_warehouse
	if sold == 0:
		return "没有可出售的所选物品；请先卸下穿戴装备，并取消物品收藏锁。"
	credits += total
	revision += 1
	return "已出售所选 %d 件物品，获得 %d 金币（绑定及零价物品按 0 金币处理）。" % [sold,total]

func skin_inventory(series:String="") -> Array:return skins.inventory(series)

func skin_draw_quote(series:String,count:int=1) -> Dictionary:
	var result:Dictionary=skins.quote(series,count)
	result.affordable=result.ok and credits>=int(result.credits)
	return result

func draw_skins(state:SurvivalState,series:String,count:int=1) -> Dictionary:
	var quote:Dictionary=skin_draw_quote(series,count)
	if not quote.ok:return {"ok":false,"message":quote.message,"credits":0,"rewards":[]}
	if not quote.affordable:return {"ok":false,"message":"金币不足，未抽取、未扣费，也未推进保底。","credits":0,"rewards":[]}
	var candidate=Skins.new();candidate.deserialize(skins.serialize())
	var rewards:Array=candidate.roll(series,count)
	var stored:Array=warehouse.duplicate(true);var counter:int=state._next_uid
	_reserve_warehouse_uids(state)
	for reward in rewards:
		if reward.kind!="ammo":continue
		var data:Dictionary=reward.item
		if not state.catalog.has(str(data.id)):
			state._next_uid=counter;return {"ok":false,"message":"补给型号无效，抽取已取消。","credits":0,"rewards":[]}
		var item:Dictionary=state._entry(str(data.id),int(data.qty),int(data.rarity));item.raid_found=0;stored.append(item)
	_commit_warehouse(stored);skins.deserialize(candidate.serialize());credits-=int(quote.credits);revision+=1
	var skin_count:int=0
	for reward in rewards:
		if reward.kind=="skin":skin_count+=1
	return {"ok":true,"message":"完成 %d 抽：获得 %d 件皮肤、%d 份弹药补给；花费 %d 金币。"%[count,skin_count,count-skin_count,int(quote.credits)],"credits":int(quote.credits),"rewards":rewards,"pity":int(skins.pools[series].since_skin),"guarantee_in":80-int(skins.pools[series].since_skin)}

func skin_redemption_codes() -> Array:return skins.redemption_codes()

func redeem_skin_code(state:SurvivalState,code:String) -> Dictionary:
	if code.strip_edges().begins_with("FW01."):
		return preload("res://scripts/formal_item_codes.gd").redeem(self,state,code)
	var result:Dictionary=skins.redeem(code)
	if not result.ok:return result
	match str(result.kind):
		"currency":credits+=int(result.credits)
		"protection":
			_reserve_warehouse_uids(state)
			var stored:Array=warehouse.duplicate(true)
			var remaining:int=int(result.amount)
			var stack:int=int(state.catalog.protection_card.stack_max)
			while remaining>0:
				var amount:int=mini(remaining,stack)
				stored.append(state._entry("protection_card",amount,5));remaining-=amount
			_commit_warehouse(stored)
		"vehicle":result.message = _grant_redeemed_vehicle(state,str(result.car_id))
		"gold_car_chip":result.message = _grant_car_chip_supply(state,"car_upgrade_gold")
		"red_car_chip":result.message = _grant_car_chip_supply(state,"car_upgrade_red")
		"melee_bundle":result.message = _grant_melee_bundle(state)
	revision+=1
	return result

func _grant_redeemed_vehicle(state: SurvivalState, id: String) -> String:
	var data: Dictionary = state.catalog[id]
	var added := material_count(state,id)==0
	if added:
		_reserve_warehouse_uids(state)
		var model := state._entry(id,1,int(data.rarity))
		model.raid_found = 0
		warehouse.append(model)
	var first_raid := maxi(1,current_raid_id)
	if not has_collected_car(id):
		collection_log[id] = {"count":1,"first_raid":first_raid,"tier":"normal"}
	if not collection_discoveries.has(id):
		record_collection_discovery(id,1,first_raid,"normal")
	if added:return "已领取 %s。汽车模型已入库，并解锁参赛。"%data.name
	return "已登记 %s 的兑换码。现有模型已入藏，可用于参赛。"%data.name

func _grant_car_chip_supply(state: SurvivalState, id: String) -> String:
	const CHIP_TARGET := 99
	var data: Dictionary = state.catalog[id]
	var added := maxi(0,CHIP_TARGET-material_count(state,id))
	var remaining := added
	if remaining>0:_reserve_warehouse_uids(state)
	while remaining>0:
		var amount := mini(remaining,int(data.stack_max))
		var chip := state._entry(id,amount,int(data.rarity))
		chip.raid_found = 0
		warehouse.append(chip)
		remaining -= amount
	return "已领取 %s 补给。仓库补发 %d 枚，现有至少 %d 枚。"%[data.name,added,CHIP_TARGET]

func _grant_melee_bundle(state: SurvivalState) -> String:
	_reserve_warehouse_uids(state)
	var reward_level := ChallengeRules.WEAPON_REWARD_LEVEL
	var reward_quality := Catalog.quality_for_level(reward_level)
	var held := {}
	for entry: Dictionary in warehouse+state.inventory:
		var id: String = entry.id
		var data: Dictionary = state.catalog.get(id,{})
		if data.get("kind","")!="melee":continue
		if data.get("challenge_exclusive",false) and Catalog.progression_level(entry)!=reward_level:continue
		held[id] = true
	var count := 0
	var relics := 0
	var added := 0
	for id: String in state.catalog:
		var data: Dictionary = state.catalog[id]
		if data.kind!="melee" or data.get("race_reward_only",false) or data.has("forge_region"):continue
		count += 1
		var exclusive := bool(data.get("challenge_exclusive",false))
		if exclusive:relics += 1
		if held.has(id):continue
		var entry := state._entry(id,1,reward_quality if exclusive else 0)
		entry.raid_found = 0
		if exclusive:
			entry.upgrade = reward_level
			entry.favorite = true
			Catalog.normalize_enhancement(entry)
		warehouse.append(entry)
		added += 1
	return "已领取全近战补给包。现有 %d 种近战，仓库补发 %d 把，含 %d 种首领专属 +%d。"%[count,added,relics,reward_level]

func apply_skin(state:SurvivalState,gun_uid:String,skin_uid:String) -> String:
	var gun:Dictionary=_find(state,gun_uid);var instance:Dictionary=skins.get_instance(skin_uid)
	if gun.is_empty() or instance.is_empty():return "请选择已拥有的皮肤实例与枪械。"
	if str(gun.id)!=str(Skins.series_defs()[instance.series].weapon_id):return "此皮肤系列不兼容当前枪械。"
	# A collected finish is permanent; the appearance travels with this physical gun.
	gun.weapon_skin=instance.duplicate(true);skins.selected[instance.series]=skin_uid;revision+=1
	return "已装配皮肤：%s · %s。"%[Skins.series_defs()[instance.series].name,Skins.wear_label(float(instance.wear))]

func remove_skin(state:SurvivalState,gun_uid:String) -> String:
	var gun:Dictionary=_find(state,gun_uid)
	if gun.is_empty():return "枪械已不存在。"
	if not gun.has("weapon_skin"):return "当前使用原厂外观。"
	gun.erase("weapon_skin");revision+=1
	return "已恢复原厂外观；皮肤实例仍保留在收藏中。"

func install_gunsmith_attachment(state:SurvivalState,gun_uid:String,item_uid:String) -> String:
	return _gunsmith_transaction(state,gun_uid,item_uid,"")

func transfer_gunsmith_attachment(state: SurvivalState, gun_uid: String, source_uid: String, socket: String) -> String:
	if gun_uid == source_uid:
		return "这件配件已经装在这把枪上。"
	return _gunsmith_transaction(state,gun_uid,"","",Vector2i(-1,-1),false,false,source_uid,socket)

func remove_gunsmith_attachment(state:SurvivalState,gun_uid:String,slot:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,to_warehouse:bool=false) -> String:
	return _gunsmith_transaction(state,gun_uid,"",slot,cell,rotated,to_warehouse)

func _gunsmith_transaction(state:SurvivalState,gun_uid:String,item_uid:String,remove_slot:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,to_warehouse:bool=false,source_uid:String="",source_socket:String="") -> String:
	var gun:Dictionary=_find(state,gun_uid);var incoming:Dictionary=_find(state,item_uid)
	if gun.is_empty() or state.catalog.get(str(gun.get("id","")),{}).get("kind","")!="gun":return "请选择随身或仓库中的枪械。"
	if not source_uid.is_empty():
		incoming = SurvivalState.mounted_attachment(_find(state,source_uid),source_socket)
	var installing := not item_uid.is_empty() or not source_uid.is_empty()
	var slot:String=remove_slot
	if installing:
		if incoming.is_empty() or int(incoming.get("qty", 0)) <= 0 or not Catalog.compatible_attachment(gun,str(incoming.id)):return "配件不存在或不兼容当前枪械。"
		slot=str(state.catalog[incoming.id].slot)
	elif not gun.get("attachments",{}).has(slot):return "该槽位没有配件。"
	var carried:Array=state.inventory.duplicate(true);var stored:Array=warehouse.duplicate(true)
	var target:Dictionary=state._item_in(carried,gun_uid);var in_bag:bool=not target.is_empty()
	if not in_bag:target=state._item_in(stored,gun_uid)
	var previous := SurvivalState.mounted_attachment(target,slot)
	var old_id := str(previous.get("id",""))
	var source_gun := state._item_in(carried,source_uid)
	var source_in_bag := not source_gun.is_empty()
	if not source_uid.is_empty() and not source_in_bag:
		source_gun=state._item_in(stored,source_uid)
	var swapped := not source_gun.is_empty() and not previous.is_empty() and Catalog.compatible_attachment(source_gun,old_id)
	var counter:int=state._next_uid;_reserve_warehouse_uids(state)
	if not item_uid.is_empty():
		var source: Array = carried if not state._item_in(carried,item_uid).is_empty() else stored
		state._plan_take_uid(source,item_uid)
	SurvivalState.replace_mounted_attachment(target,slot,incoming if installing else {})
	if not source_gun.is_empty():
		SurvivalState.replace_mounted_attachment(source_gun,source_socket,previous if swapped else {})
	var placed_part: Dictionary = {}
	var displaced_to_warehouse := to_warehouse or not in_bag or not source_gun.is_empty()
	if old_id!="" and not swapped:
		if cell.x >= 0 or displaced_to_warehouse:
			var returned: Dictionary = state._entry(old_id,1,int(previous.rarity))
			returned.favorite = bool(previous.favorite)
			if cell.x >= 0:
				placed_part = returned
			else:
				stored.append(returned)
		else:
			if not state._plan_add(carried,state.equipped,old_id,1,int(previous.rarity),bool(previous.favorite)):state._next_uid=counter;return "格子不足，无法收回原配件；本次改装未执行。"
	for affected in [[target,in_bag],[source_gun,source_in_bag]]:
		var altered: Dictionary = affected[0]
		if altered.is_empty():
			continue
		if bool(affected[1]) and source_gun.is_empty():
			if not state._normalize_magazine_plan(altered,carried):state._next_uid=counter;return "格子不足，无法收回余弹；本次改装未执行。"
			continue
		stored.append_array(state.release_magazine_ammo(altered,bool(affected[1])))
	if not state._layout_effect_change(carried):state._next_uid=counter;return "背包无法整理，本次改装未执行。"
	if not placed_part.is_empty() and not state.place_module_on_plan(placed_part,carried,cell,rotated):
		state._next_uid = counter
		return "指定背包格放不下，配件仍在原槽。"
	state._commit(carried,{},true);_commit_warehouse(stored);revision+=1
	if not installing:return "已卸下：%s，配件与余弹已收回。"%state.catalog[old_id].name
	var message := "已安装：%s。" % state.catalog[incoming.id].name
	if swapped:message += "原配件已换到来源枪械。"
	elif not old_id.is_empty():message += "原配件已放回%s。" % ("仓库" if displaced_to_warehouse else "背包")
	return message

func material_count(state: SurvivalState,id: String) -> int:
	var total: int = state.count_item(id)
	for entry in warehouse:
		if entry.id==id:total+=int(entry.qty)
	return total

func expand_secure_case(state: SurvivalState) -> String:
	if state.secure_grid_size() == Vector2i.ZERO:
		return "请在避难所扩容保险箱。"
	var previous := state.secure_case_level
	if previous in [4,5]:
		var required := 2 if previous == 4 else 3
		if forge_locks < required:
			return "需要 %d 枚深舱锁芯，当前持有 %d 枚。"%[required,forge_locks]
		forge_locks -= required
		state.secure_case_level += 1
		revision += 1
		return ""
	if previous + 1 >= SurvivalState.SECURE_CASE_SIZES.size():
		return "保险箱已扩容至最大容量。"
	# Apply the new bounds before payment so automatic organization sees the new cells.
	state.secure_case_level = previous + 1
	if not _pay(state, {"materials": {SECURE_CASE_CORE: 1}}):
		state.secure_case_level = previous
		return "需要 1 枚保险箱扩展核心。"
	return ""

func _consume(entries: Array,id: String,amount: int) -> int:
	var remaining: int = amount
	for index in range(entries.size()-1,-1,-1):
		var entry: Dictionary = entries[index]
		if entry.id!=id:continue
		var used: int = mini(remaining,int(entry.qty))
		entry.qty-=used;remaining-=used
		if entry.qty<=0:entries.remove_at(index)
		if remaining<=0:break
	return remaining

func has_collected_car(id: String) -> bool:
	return bool(Catalog.items().get(id,{}).get("car_model",false)) and int(collection_log.get(id,{}).get("count",0))>0

static func needs_racing_record_reset(saved: Dictionary) -> bool:
	var season: Variant = saved.get("racing_record_season",0)
	return not (season is int or (season is float and is_finite(season))) or season<RACING_RECORD_SEASON

static func racing_power_for_record(record: Dictionary) -> int:
	var scores: Variant = record.get("best_scores",{})
	if not scores is Dictionary:return 0
	var points := 0
	for track_id: String in RacingCourse.TRACKS:
		points += _racing_record_number(scores.get(track_id,0),RacingSim.maximum_score(track_id))
	return points

func racing_car_power(id: String) -> int:
	var record: Variant = racing_records.get(id,{})
	return racing_power_for_record(record) if record is Dictionary and Catalog.items().get(id,{}).get("car_model",false) else 0

func racing_total_power() -> int:
	var total := 0
	for car_id in racing_records:
		if car_id is String:total += racing_car_power(car_id)
	return total

static func _racing_claim_key(car: String,id: String) -> String:
	return "%s:%s"%[car,id]

func racing_achievement_quote(car: String,id: String) -> Dictionary:
	var reward: Dictionary = RACING_ACHIEVEMENTS.get(id,{})
	if reward.is_empty() or not Catalog.items().get(car,{}).get("car_model",false):return {}
	if id==RACING_CHAMPION:reward=reward.merged(RACING_CHAMPION_REWARDS.get(car,{}))
	var power := racing_car_power(car)
	var achieved := has_collected_car(car) and power>=int(reward.power)
	var claimed := racing_achievement_claims.has(_racing_claim_key(car,id))
	var has_reward := reward.has("credits") or RACING_CHAMPION_REWARDS.has(car) and id==RACING_CHAMPION
	return reward.merged({"achieved":achieved,"progress":power,"claimed":claimed,"claimable":achieved and not claimed and has_reward})

func claim_racing_achievement(car: String,id: String,state: SurvivalState) -> String:
	var quote := racing_achievement_quote(car,id)
	if quote.is_empty():return "未找到这项单车成就。"
	if quote.claimed:return "已经领取过这项奖励。"
	if not quote.achieved:return "战力尚未达到成就要求。"
	if not quote.claimable:return "此档目前仅记录达成状态。"
	if quote.has("pet") and not owns_pet(quote.pet) and not grant_pet(quote.pet):return "宠物奖励领取失败。"
	if quote.has("item"):
		var level := int(quote.upgrade)
		_reserve_warehouse_uids(state)
		var weapon := state._entry(str(quote.item),1,Catalog.quality_for_level(level))
		weapon.upgrade=level
		weapon.favorite=true
		weapon.raid_found=0
		Catalog.normalize_enhancement(weapon)
		warehouse.append(weapon)
	credits+=int(quote.get("credits",0))
	racing_achievement_claims[_racing_claim_key(car,id)]=true
	revision+=1
	return ""

func _restore_racing_achievement_claims(raw: Variant) -> void:
	racing_achievement_claims.clear()
	if not raw is Dictionary:return
	for key in raw:
		if not key is String or raw[key]!=true:continue
		var parts: PackedStringArray = key.split(":")
		if parts.size()!=2:continue
		var car := parts[0]
		var id := parts[1]
		var achievement: Dictionary = RACING_ACHIEVEMENTS.get(id,{})
		if not Catalog.items().get(car,{}).get("car_model",false):continue
		if achievement.has("credits") or id==RACING_CHAMPION and RACING_CHAMPION_REWARDS.has(car):
			racing_achievement_claims[key]=true
	if raw.get("m4_corgi",false)==true:racing_achievement_claims[_racing_claim_key("car_m4",RACING_CHAMPION)]=true
	if raw.get("ep9_lightsaber",false)==true:racing_achievement_claims[_racing_claim_key("car_ep9",RACING_CHAMPION)]=true
	if raw.get("garage_50000",false)!=true and raw.get("garage_100000",false)!=true:return
	# Old claims identified only the garage. Attribute each paid tier to the highest scoring collected car.
	var cars := collection_log.keys()
	cars.sort()
	var best_car := "car_m4"
	var best_power := -1
	for car: String in cars:
		if not has_collected_car(car):continue
		var power := racing_car_power(car)
		if power>best_power:
			best_power=power
			best_car=car
	if raw.get("garage_50000",false)==true:racing_achievement_claims[_racing_claim_key(best_car,"harbor_driver")]=true
	if raw.get("garage_100000",false)==true:racing_achievement_claims[_racing_claim_key(best_car,"track_leader")]=true

func grant_racing_chip_gift(state: SurvivalState) -> bool:
	if racing_chip_gift_claimed:
		return false
	for id: String in RACING_CHIP_GIFT:
		var data: Dictionary = state.catalog[id]
		var remaining: int = RACING_CHIP_GIFT[id]
		while remaining > 0:
			var amount := mini(remaining,int(data.stack_max))
			var chip := state._entry(id,amount,int(data.rarity))
			chip.raid_found=0
			warehouse.append(chip)
			remaining-=amount
	racing_chip_gift_claimed=true
	revision+=1
	return true

func racing_car_upgrade_quote(state: SurvivalState, id: String) -> Dictionary:
	var car: Dictionary = Catalog.items().get(id,{})
	if not car.get("car_model",false):
		return {}
	var stage := int(racing_upgrades.get(id,0))
	var rarity := mini(6,int(car.rarity)+stage)
	var material := "car_upgrade_gold" if rarity==4 else "car_upgrade_red" if rarity==5 else ""
	return {"stage":stage,"rarity":rarity,"material_id":material,"owned":material_count(state,material) if not material.is_empty() else 0,"max":rarity>=6}

func upgrade_racing_car(state: SurvivalState, id: String) -> String:
	var quote := racing_car_upgrade_quote(state,id)
	if quote.is_empty():
		return "找不到这辆车。"
	if not has_collected_car(id):
		return "成功带出这辆车的模型后可强化。"
	if quote.max:
		return "这辆车已达到彩色品质。"
	var material := str(quote.material_id)
	if not _pay(state,{"materials":{material:1}}):
		return "需要 1 枚%s。"%str(Catalog.items().get(material,{}).get("name","车辆强化芯片"))
	racing_upgrades[id]=int(quote.stage)+1
	return ""

func _pay(state: SurvivalState,cost: Dictionary) -> bool:
	if credits<int(cost.get("credits",0)):return false
	var materials: Dictionary = cost.get("materials",{})
	for id in materials:
		if material_count(state,str(id))<int(materials[id]):return false
	var carry_plan: Array = state.inventory.duplicate(true)
	var store_plan: Array = warehouse.duplicate(true)
	for id in materials:
		var remaining: int = _consume(store_plan,str(id),int(materials[id]))
		if remaining>0:state._plan_remove(carry_plan,str(id),remaining)
	state._commit(carry_plan)
	_commit_warehouse(store_plan)
	credits-=int(cost.get("credits",0))
	revision+=1
	return true

func _commit_warehouse(plan: Array) -> void:
	var previous: Dictionary = {}
	for entry in warehouse:previous[entry.uid]=entry
	var updated: Array = []
	for entry in plan:
		if previous.has(entry.uid):
			var original: Dictionary = previous[entry.uid]
			original.clear();original.merge(entry,true);updated.append(original)
		else:updated.append(entry)
	warehouse=updated

func _required_station(entry: Dictionary) -> String:
	var data: Dictionary = Catalog.items().get(str(entry.get("id","")),{})
	return "weapon_bench" if data.get("kind","") in ["gun","melee"] else "armor_bench"

func _upgrade_candidate(entry: Dictionary) -> Dictionary:
	var candidate: Dictionary = entry.duplicate(true)
	candidate.upgrade=mini(100,Catalog.progression_level(entry)+1)
	candidate.progression_version=1
	candidate.rarity=Catalog.quality_for_level(int(candidate.upgrade))
	Catalog.normalize_enhancement(candidate)
	return candidate

static func enhancement_weapon_multiplier(item_id: String) -> int:
	var data: Dictionary=Catalog.items().get(item_id,{})
	if data.get("kind","")=="melee":return 2
	if data.get("kind","")!="gun":return 1
	return int({"entry":2,"advanced":3,"elite":4}.get(str(data.get("weapon_category","entry")),2))

static func enhancement_cost_at_level(item_id: String,current_level: int) -> int:
	if current_level<0 or current_level>=100 or not Catalog.enhancement_eligible({"id":item_id}):return 0
	var definition:Dictionary=Catalog.items().get(item_id,{})
	if definition.has("armor_rank"):
		return roundi(float(_standard_armor_enhancement_cost(current_level))*float(definition.enhancement_cost_multiplier))
	if definition.get("storage_model",false):
		return _standard_armor_enhancement_cost(current_level,1.4 if definition.get("slot","")=="backpack" else 1.0)
	var weapon_multiplier: int=enhancement_weapon_multiplier(item_id)
	if weapon_multiplier>1:
		# Weapon category sets the exact multiple of the existing normal armor quote.
		# Apply it after denomination rounding so every displayed level is exactly 2/3/4x.
		return enhancement_cost_at_level("vest",current_level)*weapon_multiplier
	var red_base: int=Catalog.nominal_item_value({"id":item_id,"qty":1,"rarity":5,"upgrade":0,"affixes":[]})
	var cache_key: String=item_id+":"+str(red_base)
	if not _enhancement_price_cache.has(cache_key):
		var prices: Array=[]
		for current in range(100):
			var target: int=current+1
			var service: int=1200+target*280+target*target*18
			if current>=48:
				# All possible risky downgrades land in this strictly increasing band.
				# Use an integer quadratic curve, not the rainbow resale-price discontinuity.
				# 3.2 rather than 3.0 also covers the 50→80 resale step for expensive 2.0 models.
				var numerator: int=red_base*16*target*target+service*125000
				prices.append(int((numerator*18+1249999)/1250000))
			else:
				# Standardize legal pre-50 affix counts; retained old rolls never change the quote.
				var appreciation: int=0
				for count in range(mini(5,int(current/10)),6):
					var before_affixes: Array=[];before_affixes.resize(count)
					var after_affixes: Array=[];after_affixes.resize(maxi(count,mini(5,int(target/10))))
					var before: Dictionary={"id":item_id,"qty":1,"rarity":Catalog.quality_for_level(current),"upgrade":current,"affixes":before_affixes}
					var after: Dictionary={"id":item_id,"qty":1,"rarity":Catalog.quality_for_level(target),"upgrade":target,"affixes":after_affixes}
					appreciation=maxi(appreciation,Catalog.nominal_item_value(after)-Catalog.nominal_item_value(before))
				prices.append(int(((appreciation+service)*18+9)/10))
		_enhancement_price_cache[cache_key]=prices
	# Apply the final workshop-wide increase once at the armor base; weapon quotes
	# recurse above and keep their exact category multiple without doubling again.
	# The additional post-50 fee follows the current level, including failed drops.
	var late_level_multiplier: int=2 if current_level>=50 else 1
	return Economy.amount(int(_enhancement_price_cache[cache_key][current_level]))*WORKSHOP_PRICE_MULTIPLIER*late_level_multiplier

static func _standard_armor_enhancement_cost(current_level:int,body_multiplier:float=1.0)->int:
	# The ballistic-series reference keeps the established weapon 2/3/4x quotes.
	# Shop/value tuning must never multiply every weapon's workshop price again.
	var key:String="standard_armor42:"+str(body_multiplier)
	if not _enhancement_price_cache.has(key):
		var prices:Array=[]
		for current in range(100):
			var target:int=current+1
			var service:int=1200+target*280+target*target*18
			if current>=48:
				var numerator:int=roundi(320000*body_multiplier)*16*target*target+service*125000
				prices.append(int((numerator*18+1249999)/1250000))
			else:
				var appreciation:int=0
				for count in range(mini(5,int(current/10)),6):
					appreciation=maxi(appreciation,_reference_armor_value(target,maxi(count,mini(5,int(target/10))),body_multiplier)-_reference_armor_value(current,count,body_multiplier))
				prices.append(int(((appreciation+service)*18+9)/10))
		_enhancement_price_cache[key]=prices
	return Economy.amount(int(_enhancement_price_cache[key][current_level]))*WORKSHOP_PRICE_MULTIPLIER*(2 if current_level>=50 else 1)

static func _reference_armor_value(level:int,affix_count:int,body_multiplier:float=1.0)->int:
	var amount:float=float([3000,7000,18000,45000,120000,320000,1200000][Catalog.quality_for_level(level)])*body_multiplier
	amount+=level*amount*0.08
	amount+=affix_count*amount*0.04
	return roundi(amount)

func cost_preview(state: SurvivalState,uid: String) -> Dictionary:
	var entry: Dictionary=_find(state,uid)
	var current: int=Catalog.progression_level(entry)
	var target: int=mini(100,current+1)
	var equipped: bool = uid in state.equipped.values() and not entry.is_empty()
	var eligible: bool = equipped and Catalog.enhancement_eligible(entry)
	var weapon: bool = enhancement_weapon_multiplier(str(entry.get("id", ""))) > 1
	var is_melee: bool = state.catalog.get(str(entry.get("id","")),{}).get("kind","") == "melee"
	var rate: float = 1.0
	if is_melee:
		rate = float(100-current)/100.0
	elif current >= 50:
		rate = maxf(0.36, 0.85 - float(current - 50) * 0.01)
	elif weapon:
		rate = lerpf(1.0, 0.85, float(current) / 50.0)
	var at_risk: bool = eligible and current < 100 and rate < 1.0
	# These probabilities are conditional on failing without protection.
	var retain_chance: float = 0.50 if at_risk else 0.0
	var drop_two_chance: float = 0.0
	var drop_one_chance: float = 1.0-retain_chance-drop_two_chance if at_risk else 0.0
	var result: Dictionary={"credits":0,"materials":{},"station":_required_station(entry),"max":not eligible or current>=100,"equipped":equipped,"eligible":eligible,"weapon":weapon,"reason":"请先穿戴装备，再进行强化。" if not equipped else "","current_level":current,"next_level":target,"next_rarity":Catalog.quality_for_level(target),"success_rate":rate,"risk":at_risk,"drop_rate":drop_one_chance,"retain_chance":retain_chance,"drop_one_chance":drop_one_chance,"drop_two_chance":drop_two_chance,"protection_cards":1+floori(float(current)/10.0) if eligible and current<100 else 0,"protection_available":material_count(state,"protection_card"),"drop_levels":mini(1,current) if at_risk else 0,"drop_floor":0}
	if result.max:return result
	var pity_failures := 0
	if current >= 50 and int(entry.get("protected_upgrade_target",0)) == target:
		pity_failures = clampi(int(entry.get("protected_upgrade_failures",0)),0,2)
	result.pity_failures = pity_failures
	result.pity_ready = pity_failures == 2
	result.protected_success_rate = 1.0 if result.pity_ready else rate
	result.credits=enhancement_cost_at_level(str(entry.id),current)
	result.pricing_version=40
	return result

func _replace_item(entry: Dictionary,candidate: Dictionary) -> void:
	# Payment may organize the bag; never restore obsolete pre-payment coordinates.
	for field in ["grid_x","grid_y","rotated"]:
		if entry.has(field):candidate[field]=entry[field]
	entry.clear();entry.merge(candidate,true)

func upgrade_item(state: SurvivalState,uid: String,use_protection: bool = false) -> String:
	var entry: Dictionary=_find(state,uid)
	if entry.is_empty() or not Catalog.enhancement_eligible(entry):return "请选择可强化的武器或装具。"
	var cost: Dictionary=cost_preview(state,uid)
	if not cost.equipped:return "请先穿戴装备，再进行强化；仓库和背包中的备用装备不能强化。"
	if cost.max:return "装备已达到 +100。"
	if credits<int(cost.credits):return "强化所需金币不足。"
	if use_protection and int(cost.protection_cards)>int(cost.protection_available):return "保护卡不足：本次需要 %d 张，强化未执行。"%int(cost.protection_cards)
	var random:=RandomNumberGenerator.new();random.seed=absi(uid.hash())+(_roll_counter+1)*130363+1101
	var consume_protection: bool=use_protection and int(cost.protection_cards)>0
	var rate := float(cost.protected_success_rate if consume_protection else cost.success_rate)
	var success := rate >= 1.0 or random.randf() < rate
	var protected: bool=not success and consume_protection
	var payment: Dictionary={"credits":cost.credits,"materials":{"protection_card":int(cost.protection_cards)} if consume_protection else {}}
	var before: int=int(cost.current_level)
	var candidate: Dictionary=_upgrade_candidate(entry) if success else entry.duplicate(true)
	var lost_levels := 0
	if not success and not protected:
		if random.randf()>=float(cost.retain_chance):lost_levels=1
	if lost_levels > 0:
		candidate.upgrade=maxi(0,before-lost_levels);candidate.progression_version=1
		candidate.legacy_affix_slots=maxi(int(candidate.get("legacy_affix_slots",0)),candidate.get("affixes",[]).size())
		Catalog.normalize_enhancement(candidate)
	if success or lost_levels > 0 or not consume_protection:
		candidate.erase("protected_upgrade_target")
		candidate.erase("protected_upgrade_failures")
	elif before >= 50:
		candidate.protected_upgrade_target = int(cost.next_level)
		candidate.protected_upgrade_failures = mini(2,int(cost.pity_failures)+1)
	if cost.weapon:
		# Cheaper workshop upgrades must not create buy/upgrade/sell currency loops.
		# Preserve the incoming gun's body value plus actual fees; detachable contents
		# are valued separately. Commit this provenance only with a successful payment.
		candidate.workshop_body_cap_nominal=mini(Catalog.WORKSHOP_BODY_CAP_MAX,Catalog.nominal_body_value(entry)+int(payment.credits)*Economy.DIVISOR)
		if Catalog.items()[entry.id].get("challenge_exclusive",false):
			candidate.relic_resale_current=true
	if not _apply_item_transaction(state,uid,candidate,payment):return "金币、保护卡或储存空间不足，强化未执行。"
	_roll_counter+=1
	entry=state.get_item(uid)
	state.shield=minf(state.shield,state.max_shield())
	var after: int=Catalog.progression_level(entry)
	last_upgrade_result={"uid":uid,"success":success,"before":before,"after":after,"paid":int(cost.credits),"protected":protected,"protection_enabled":consume_protection,"cards_consumed":int(cost.protection_cards) if consume_protection else 0,"dropped":after<before,"success_rate":rate,"roll_counter":_roll_counter}
	if success:return "强化成功：%s +%d · %s。"%[state.catalog[entry.id].name,after,Catalog.quality_name(entry)]
	if protected:return "强化失败，已消耗 %d 张保护卡，等级保持 +%d；本次花费 %d 金币。"%[int(cost.protection_cards),after,int(cost.credits)]
	return "强化失败：%s；本次花费 %d 金币。"%["等级从 +%d 降至 +%d"%[before,after] if after<before else "等级保持 +%d"%after,int(cost.credits)]

func upgrade_item_batch(state: SurvivalState,uid: String,use_protection: bool = false,attempts: int = 10) -> Dictionary:
	var result: Dictionary={"attempts":0,"successes":0,"failures":0,"levels_lost":0,"credits_spent":0,"cards_spent":0,"message":""}
	var stop: String=""
	for index in range(clampi(attempts,0,10)):
		var previous: int=_roll_counter
		stop=upgrade_item(state,uid,use_protection)
		if _roll_counter==previous:break
		result.attempts+=1
		result.successes+=1 if last_upgrade_result.success else 0
		result.failures+=0 if last_upgrade_result.success else 1
		result.levels_lost+=maxi(0,int(last_upgrade_result.before)-int(last_upgrade_result.after))
		result.credits_spent+=int(last_upgrade_result.paid);result.cards_spent+=int(last_upgrade_result.cards_consumed)
		stop=""
	result.message="已尝试 %d 次：成功 %d、失败 %d，降级合计 %d；花费 %d 金币、%d 张保护卡。%s"%[result.attempts,result.successes,result.failures,result.levels_lost,result.credits_spent,result.cards_spent,stop]
	return result

func _apply_item_transaction(state: SurvivalState,uid: String,candidate: Dictionary,cost: Dictionary) -> bool:
	if credits<int(cost.get("credits",0)):return false
	var materials: Dictionary=cost.get("materials",{})
	for id in materials:
		if material_count(state,str(id))<int(materials[id]):return false
	var carried: Array=state.inventory.duplicate(true);var stored: Array=warehouse.duplicate(true)
	for id in materials:
		var left: int=_consume(stored,str(id),int(materials[id]))
		if left>0 and not state._plan_remove(carried,str(id),left):return false
	var target: Dictionary=state._item_in(carried,uid)
	var is_carried: bool=not target.is_empty()
	if target.is_empty():target=state._item_in(stored,uid)
	if target.is_empty():return false
	target.clear();target.merge(candidate.duplicate(true),true)
	var uid_counter: int=state._next_uid
	if state.catalog.get(str(target.get("id","")),{}).get("kind","")=="gun":
		_reserve_warehouse_uids(state)
		if is_carried:
			if not state._normalize_magazine_plan(target,carried):state._next_uid=uid_counter;return false
		else:
			stored.append_array(state.release_magazine_ammo(target))
	if not state._layout_effect_change(carried):state._next_uid=uid_counter;return false
	# _layout_effect_change already validates/sorts this transaction's layout.
	state._commit(carried,{},true);_commit_warehouse(stored)
	credits-=int(cost.get("credits",0));revision+=1
	return true

func installed_equipment_chips(state: SurvivalState,host_uid: String) -> Array:
	if host_uid.is_empty() or host_uid not in state.equipped.values():
		return []
	var host := state.get_item(host_uid)
	if Catalog.equipment_group(host).is_empty():
		return []
	return Catalog.installed_plugins(host)

func installed_gun_chips(state: SurvivalState,gun_uid: String) -> Array:
	if gun_uid not in [state.equipped.get("weapon"),state.equipped.get("secondary")]:return []
	return installed_equipment_chips(state,gun_uid)

func _installed_equipment_chip(state: SurvivalState,host_uid: String,index: int) -> Dictionary:
	var chips := installed_equipment_chips(state,host_uid)
	if index<0 or index>=chips.size():return {}
	return chips[index]

func _affix_group_quote(entry: Dictionary,indices: Array,chip: bool) -> Dictionary:
	var valid: bool=not entry.is_empty() and (Catalog.items().get(entry.get("id",""),{}).get("kind","")=="plugin" if chip else Catalog.enhancement_eligible(entry))
	var candidate := entry.duplicate(true)
	if valid:
		if chip:Catalog.normalize_plugin(candidate)
		else:Catalog.normalize_enhancement(candidate)
	var field := "plugin_affixes" if chip else "affixes"
	var count: int=candidate.get(field,[]).size()
	var locked: Array=Catalog.valid_lock_indices(indices,count)
	var base: int=int([1500,4000,10000,25000,70000,180000,600000][Catalog.quality_tier(candidate)]) if chip else 35000+Catalog.progression_level(candidate)*2000
	var maintenance: int=locked.size()*ceili(base*0.35)
	return {"credits":Economy.amount(base+maintenance)*WORKSHOP_PRICE_MULTIPLIER,"materials":{},"base_cost":Economy.amount(base)*WORKSHOP_PRICE_MULTIPLIER,"lock_fee":0,"maintenance":Economy.amount(maintenance)*WORKSHOP_PRICE_MULTIPLIER,"station":"recycler" if chip else _required_station(candidate),"max":not valid or count==0 or locked.size()>=count,"valid":valid,"rarity":Catalog.quality_tier(candidate),"locked_indices":locked,"slots":count,"unlocked":maxi(0,count-locked.size()),"quality_weights":Catalog.AFFIX_QUALITY_WEIGHTS.duplicate()}

func gear_reroll_cost_preview(state: SurvivalState,uid: String,locked_indices: Array = []) -> Dictionary:
	return _affix_group_quote(_find(state,uid),locked_indices,false)

func chip_reroll_cost_preview(state: SurvivalState,gun_uid: String,index: int,locked_indices: Array = []) -> Dictionary:
	return _affix_group_quote(_installed_equipment_chip(state,gun_uid,index),locked_indices,true)

func set_chip_locks(state: SurvivalState,gun_uid: String,index: int,indices: Array) -> String:
	var chips := installed_equipment_chips(state,gun_uid)
	if index<0 or index>=chips.size():return "请选择已穿戴装备上的芯片。"
	chips[index].plugin_locks=Catalog.valid_lock_indices(indices,chips[index].plugin_affixes.size())
	state.get_item(gun_uid).plugin_instances=chips
	revision+=1
	return "已锁定 %d 条，锁定费用在洗练时结算。"%chips[index].plugin_locks.size()

func set_item_locks(state: SurvivalState,uid: String,indices: Array) -> String:
	var entry := _find(state,uid)
	var cost := _affix_group_quote(entry,indices,false)
	if not cost.valid:return "请选择可强化装备。"
	Catalog.normalize_enhancement(entry)
	entry.affix_locks=cost.locked_indices.duplicate()
	revision+=1
	return "已锁定 %d 条，锁定费用在洗练时结算。"%cost.locked_indices.size()

func set_gear_locks(state: SurvivalState,uid: String,indices: Array) -> String:
	return set_item_locks(state,uid,indices)

func _roll_group_affixes(entry: Dictionary,cost: Dictionary,chip: bool,seed_key: String) -> Dictionary:
	var candidate := entry.duplicate(true)
	if chip:Catalog.normalize_plugin(candidate)
	else:Catalog.normalize_enhancement(candidate)
	var field := "plugin_affixes" if chip else "affixes"
	var lock_field := "plugin_locks" if chip else "affix_locks"
	var pool: Array=Catalog.plugin_affix_pool(candidate) if chip else Catalog.affix_pool(candidate)
	var random := RandomNumberGenerator.new()
	random.seed=absi(seed_key.hash())+(_roll_counter+1)*104729+(11011 if chip else 12011)
	for index in range(candidate[field].size()):
		if index in cost.locked_indices:continue
		var choice: int=random.randi_range(0,pool.size()-1)
		var id := str(pool[choice])
		candidate[field][index]=Catalog.roll_affix_value(id,Catalog.roll_affix_quality(random),random)
	candidate[lock_field]=cost.locked_indices.duplicate()
	return candidate

func _wash_success(state: SurvivalState,cost: Dictionary,label: String) -> String:
	_roll_counter+=1
	state.shield=minf(state.shield,state.max_shield())
	return "%s洗练完成：重洗 %d 条，锁定 %d 条，花费 %d 金币。"%[label,int(cost.unlocked),cost.locked_indices.size(),int(cost.credits)]

func reroll_chip(state: SurvivalState,gun_uid: String,index: int,locked_indices: Array = []) -> String:
	var chips := installed_equipment_chips(state,gun_uid)
	if index<0 or index>=chips.size():return "请选择已穿戴装备上的芯片。"
	var entry: Dictionary=chips[index]
	var cost := _affix_group_quote(entry,locked_indices,true)
	if cost.max:return "请至少保留一条未锁定词条。"
	if credits<int(cost.credits):return "金币不足，无法洗练。"
	var host := state.get_item(gun_uid).duplicate(true)
	chips[index]=_roll_group_affixes(entry,cost,true,str(entry.get("uid","%s:%d"%[gun_uid,index])))
	host.plugin_instances=chips
	if not _apply_item_transaction(state,gun_uid,host,cost):
		return "随身物资无法放入调整后的格子，请先整理背包、弹挂或弹药。"
	return _wash_success(state,cost,"芯片")

func reroll_item_all(state: SurvivalState,uid: String,locked_indices: Array = []) -> String:
	var entry := _find(state,uid)
	var cost := _affix_group_quote(entry,locked_indices,false)
	if not cost.valid:return "请选择可强化装备。"
	if cost.max:return "请至少保留一条未锁定词条。"
	if credits<int(cost.credits):return "金币不足，无法洗练。"
	var candidate := _roll_group_affixes(entry,cost,false,uid)
	if not _apply_item_transaction(state,uid,candidate,cost):return "背包空间不足，无法应用新的装备属性。"
	return _wash_success(state,cost,"装备")

func reroll_cost_preview(state: SurvivalState,uid: String,index: int = 0) -> Dictionary:
	var entry: Dictionary=_find(state,uid)
	var result: Dictionary=gear_reroll_cost_preview(state,uid,entry.get("affix_locks",[]))
	result.max=entry.is_empty() or index<0 or index>=entry.get("affixes",[]).size() or index in entry.get("affix_locks",[])
	return result

func reroll_affix(state: SurvivalState,uid: String,index: int) -> String:
	# Compatibility action for old panels: a complete unlocked-group wash is authoritative.
	var entry: Dictionary=_find(state,uid)
	if entry.is_empty() or index<0 or index>=entry.get("affixes",[]).size():return "请选择一条已经解锁的词条。"
	return reroll_item_all(state,uid,entry.get("affix_locks",[]))

func expansion_cost_preview(state: SurvivalState,uid: String) -> Dictionary:
	var entry: Dictionary = _find(state,uid)
	var count: int = int(entry.get("bag_expansions",0))
	var valid: bool = not entry.is_empty() and state.catalog[entry.id].get("slot","")=="backpack" and count<2
	return {"credits":Economy.amount(35000+count*35000),"materials":{},"station":"armor_bench","max":not valid}

func expand_backpack(state: SurvivalState,uid: String) -> String:
	var cost: Dictionary = expansion_cost_preview(state,uid)
	if cost.max:return "请选择未完成两次扩容的背包。"
	if credits<int(cost.credits):return "扩容所需金币不足。"
	var entry: Dictionary = _find(state,uid)
	if not state.get_item(uid).is_empty():
		if not state.apply_bag_expansion(uid):return "扩容失败：请先整理背包与弹挂区域。"
	else:entry.bag_expansions=int(entry.get("bag_expansions",0))+1
	credits-=int(cost.credits)
	revision+=1
	return "扩容完成：增加 1 行，内容物减重提高 2.5%。原区域摆放保持不变。"

func has_boss_reward(boss_id: String, difficulty: int) -> bool:
	return _boss_reward_claims.has("%s:%d" % [boss_id,difficulty])

func mark_boss_reward(boss_id: String, difficulty: int) -> void:
	_boss_reward_claims["%s:%d" % [boss_id,difficulty]]=true

func has_boss_weapon_reward(boss_id: String) -> bool:
	return _boss_reward_claims.has("%s:weapon" % boss_id)

func mark_boss_weapon_reward(boss_id: String) -> void:
	_boss_reward_claims["%s:weapon" % boss_id]=true

func owns_pet(id:String)->bool:
	return Pets.PETS.has(id) and _earned_pets.has(id)

func grant_pet(id:String)->bool:
	if not Pets.PETS.has(id) or owns_pet(id):return false
	_earned_pets[id]=true
	revision+=1
	return true

func equip_pet(id:String)->bool:
	if not id.is_empty() and not owns_pet(id):return false
	equipped_pet=id
	revision+=1
	return true

func _restore_pets(saved:Variant)->void:
	_earned_pets.clear()
	equipped_pet=""
	var pet_data:Dictionary=saved if saved is Dictionary else {}
	var modern:bool=pet_data.get("version",0)==2
	var earned=pet_data.get("earned",{})
	if earned is Dictionary:
		for id:String in Pets.PETS:
			# Before 0.2.5 only the racing reward could produce an entitlement.
			if (modern or id=="corgi") and earned.get(id) is bool and earned[id]:
				_earned_pets[id]=true
	var corgi_claim := _racing_claim_key("car_m4",RACING_CHAMPION)
	if not modern and _earned_pets.has("corgi"):
		racing_achievement_claims[corgi_claim]=true
	if racing_achievement_claims.has(corgi_claim):
		_earned_pets["corgi"]=true
	var chosen=pet_data.get("equipped","")
	if chosen is String and owns_pet(chosen):equipped_pet=chosen

func serialize() -> Dictionary:
	return {"forge":{"progress":forge_progress.duplicate(),"pending":forge_pending.duplicate(true),"locks":forge_locks},"first_voyage":first_voyage.duplicate(true),"pets":{"version":2,"earned":_earned_pets.duplicate(),"equipped":equipped_pet},"monster_kills":monster_kills.duplicate(),"version":5,"currency_version":Economy.VERSION,"wallet_reset_version":WALLET_RESET_VERSION,"economy_version":economy_version,"skins":skins.serialize(),"current_raid_id":current_raid_id,"settled_raids":settled_raids.duplicate(true),"credits":credits,"warehouse":warehouse.duplicate(true),"stations":stations.duplicate(true),"roll_counter":_roll_counter,"last_upgrade_result":last_upgrade_result.duplicate(true),"ammo_targets":ammo_targets.duplicate(true),"history":history.duplicate(true),"history_ids":_history_ids.duplicate(true),"boss_reward_claims":_boss_reward_claims.duplicate(),"no_return_unlocked":no_return_unlocked,"no_return_map_ranks":no_return_map_ranks.duplicate(),"starter_car_claimed":starter_car_claimed,"no_return_clear_rule":NO_RETURN_CLEAR_RULE,"racing_score_rule":RACING_SCORE_RULE,"racing_record_season":RACING_RECORD_SEASON,"racing_records":_clean_racing_records(racing_records),"racing_achievement_claims":racing_achievement_claims.duplicate(),"racing_upgrades":racing_upgrades.duplicate(true),"racing_chip_gift_claimed":racing_chip_gift_claimed,"contract_claims":contract_claims.duplicate(),"pending_coins":pending_coins,"pending_collections":pending_collections.duplicate(true),"collection_log":collection_log.duplicate(true),"collection_discoveries":collection_discoveries.duplicate(true)}

func deserialize(data: Dictionary) -> void:
	var saved_voyage: Variant = data.get("first_voyage")
	first_voyage = saved_voyage.duplicate(true) if saved_voyage is Dictionary else {}
	monster_kills=preload("res://scripts/field_archive.gd").clean_counts(data.get("monster_kills",{}))
	revision+=1
	skins.deserialize(data.get("skins",{}) if data.get("skins",{}) is Dictionary else {})
	_boss_reward_claims.clear()
	var claims = data.get("boss_reward_claims",{})
	if claims is Dictionary:
		for boss_id: String in ChallengeRules.ROSTER:
			var weapon_claim := "%s:weapon" % boss_id
			var weapon_recorded = claims.get(weapon_claim,false)
			if weapon_recorded is bool and weapon_recorded:_boss_reward_claims[weapon_claim]=true
			for difficulty in range(ChallengeRules.DIFFICULTIES.size()):
				var claim := "%s:%d" % [boss_id,difficulty]
				var recorded = claims.get(claim,false)
				if recorded is bool and recorded:_boss_reward_claims[claim]=true
	# 4.1 preserves every existing wallet, including early 4.0 saves lacking a reset marker.
	credits=maxi(0,int(data.get("credits",0)))
	economy_version=int(data.get("economy_version",1))
	stations=_available_stations()
	warehouse.clear()
	var source: Array = data.get("warehouse",[]) if data.get("warehouse",[]) is Array else []
	var ids: Dictionary = {}
	var catalog: Dictionary = Catalog.items()
	for raw in source:
		if raw is Dictionary:raw=raw.duplicate(true);Catalog.migrate_retired_entry(raw)
		if not raw is Dictionary or not catalog.has(str(raw.get("id",""))):continue
		var entry: Dictionary = raw.duplicate(true)
		entry.uid=str(entry.get("uid",""))
		if entry.uid=="" or ids.has(entry.uid):entry.uid="warehouse_recovered_%d"%warehouse.size()
		ids[entry.uid]=true
		entry.qty=maxi(1,int(entry.get("qty",1)))
		entry.raid_found=maxi(0,int(entry.get("raid_found",0)))
		entry.rarity=Catalog.quality_tier(entry)
		entry.grid_x=int(entry.get("grid_x",-2));entry.grid_y=int(entry.get("grid_y",-2))
		entry.rotated=bool(entry.get("rotated",false))
		entry.favorite=bool(entry.get("favorite",false))
		Catalog.normalize_mounted_attachments(entry)
		entry.plugins=entry.get("plugins",[]) if entry.get("plugins",[]) is Array else []
		entry.ammo=maxi(0,int(entry.get("ammo",0)))
		entry.expanded=bool(entry.get("expanded",false))
		Catalog.normalize_enhancement(entry)
		warehouse.append(entry)
		if catalog[entry.id].kind in ["ammo","medicine"]:
			var limit := int(catalog[entry.id].stack_max)
			var excess := int(entry.qty)-limit
			entry.qty=mini(int(entry.qty),limit)
			while excess>0:
				var extra := entry.duplicate(true)
				extra.uid="warehouse_recovered_%d"%warehouse.size()
				ids[extra.uid]=true
				extra.qty=mini(limit,excess)
				excess-=int(extra.qty)
				warehouse.append(extra)
	current_raid_id=maxi(0,int(data.get("current_raid_id",0)))
	settled_raids.clear()
	var settled=data.get("settled_raids",{})
	if settled is Dictionary:
		for id in settled:
			if int(id)>0 and bool(settled[id]):settled_raids[str(id)]=true
	_roll_counter=maxi(0,int(data.get("roll_counter",0)))
	last_upgrade_result=data.get("last_upgrade_result",{}).duplicate(true) if data.get("last_upgrade_result",{}) is Dictionary else {}
	ammo_targets={"weapon":-1,"secondary":-1}
	for slot in ammo_targets:ammo_targets[slot]=clampi(int(data.get("ammo_targets",{}).get(slot,-1)),-1,9999) if data.get("ammo_targets",{}) is Dictionary else -1
	history=[];_history_ids=data.get("history_ids",{}).duplicate(true) if data.get("history_ids",{}) is Dictionary else {}
	no_return_map_ranks.clear()
	var stored_ranks: Variant = data.get("no_return_map_ranks")
	if stored_ranks is Dictionary:
		for map_id: String in Raids.maps():
			var rank := _rank_value(stored_ranks.get(map_id))
			if rank>0:no_return_map_ranks[map_id]=rank
	contract_claims=data.contract_claims.duplicate() if data.get("contract_claims") is Dictionary else {}
	var forge: Dictionary = data.get("forge",{}) if data.get("forge") is Dictionary else {}
	forge_progress.clear()
	var progress = forge.get("progress",{})
	if progress is Dictionary:
		for zone: String in ForgeChapters.ZONES:
			if progress.has(zone):
				forge_progress[zone] = clampi(int(progress[zone]),0,10)
	forge_pending = []
	if forge.get("pending") is Array:
		for offer in forge.pending:
			if offer is Dictionary and catalog.has(offer.get("id","")) and int(offer.get("qty",0)) > 0:
				forge_pending.append(offer.duplicate(true))
	var awarded := forge_progress.values().count(10)
	forge_locks = clampi(int(forge.get("locks",0)),0,awarded)
	starter_car_claimed = data.get("starter_car_claimed",false)==true
	_restore_racing_records(data.get("racing_records",{}),data.get("racing_score_rule",0)==0)
	_restore_racing_upgrades(data.get("racing_upgrades",{}))
	racing_chip_gift_claimed=data.get("racing_chip_gift_claimed",false)==true
	for key in _history_ids.keys():
		if str(key).begins_with("challenge_"):_history_ids.erase(key)
	var history_data=data.get("history",[])
	var restored_ids: Dictionary={}
	if history_data is Array:
		for raw_record in history_data:
			if not raw_record is Dictionary:continue
			var history_key: String=_history_key(raw_record.get("raid_id",""))
			if raw_record.get("kind","")=="boss_challenge" or history_key.begins_with("challenge_"):continue
			if history_key=="" or restored_ids.has(history_key):continue
			restored_ids[history_key]=true;_history_ids[history_key]=true
			if history.size()<100:history.append(raw_record.duplicate(true))
	pending_coins=maxi(0,int(data.get("pending_coins",0)))
	pending_collections.clear()
	collection_log.clear()
	var collections: Dictionary = Raids.collectibles()
	var pending = data.get("pending_collections",{})
	if pending is Dictionary:
		for id in pending:
			if collections.has(str(id)) and int(pending[id])>0:pending_collections[str(id)]=int(pending[id])
	collection_discoveries.clear()
	var discoveries=data.get("collection_discoveries",{})
	if discoveries is Dictionary:
		for id in discoveries:
			var record=discoveries[id]
			if not _tracks_collection_discovery(collections.get(str(id),{})) or not record is Dictionary or int(record.get("count",0))<=0:continue
			collection_discoveries[str(id)]={"count":int(record.count),"first_raid":maxi(1,int(record.get("first_raid",1))),"tier":str(record.get("tier","normal"))}
	var log_data = data.get("collection_log",{})
	if log_data is Dictionary:
		for id in log_data:
			var record = log_data[id]
			if not collections.has(str(id)) or not record is Dictionary or int(record.get("count",0))<=0:continue
			collection_log[str(id)]={"count":int(record.count),"first_raid":maxi(1,int(record.get("first_raid",1))),"tier":str(record.get("tier","normal"))}
	_restore_racing_achievement_claims(data.get("racing_achievement_claims",{}))
	_restore_pets(data.get("pets"))


static func base_recipes() -> Dictionary:
	# Compatibility API: each entry is an ordinary warehouse purchase, with no material payment.
	var catalogue: Dictionary = Catalog.items()
	var definitions: Dictionary = {
		"bandage":["med_bench",2],"medkit":["med_bench",1],"trauma_kit":["construction_bench",1],"ammo_762n":["construction_bench",30],
		"spear":["weapon_bench",1],"ammo_9mm":["weapon_bench",30],
		"hiking_pack":["armor_bench",1],"reinforced_pack":["armor_bench",1],"expedition_pack":["armor_bench",1]
	}
	var result: Dictionary = {}
	for id in definitions:
		var qty: int = int(definitions[id][1])
		var data: Dictionary = catalogue[id]
		var rarity := int(data.get("rarity",0)) if data.kind=="medicine" else 0
		var price: int = Economy.amount(maxi(1000,ceili(Catalog.nominal_item_value({"id":id,"qty":qty,"rarity":rarity})*1.5)+500))
		result[id]={"name":str(data.name)+(" ×%d"%qty if qty>1 else ""),"station":definitions[id][0],"cost":{"credits":price,"materials":{}},"result":id,"qty":qty,"rarity":rarity}
	return result

func craft_base(state: SurvivalState,id: String) -> String:
	_reserve_warehouse_uids(state)
	var recipes: Dictionary = base_recipes()
	if not recipes.has(id):return "未知基地制作配方。"
	var recipe: Dictionary = recipes[id]
	if not state.catalog.has(recipe.result):return "制作物品不存在。"
	if not _pay(state,recipe.cost):return "金币不足。"
	var remaining: int = int(recipe.qty)
	while remaining>0:
		var amount: int = mini(remaining,int(state.catalog[recipe.result].stack_max))
		var output: Dictionary = state._entry(str(recipe.result),amount,int(recipe.rarity))
		output.raid_found=0
		warehouse.append(output)
		remaining-=amount
	return "制作完成：%s，成品已入仓。" % recipe.name

func begin_raid(raid_number: int = 0) -> void:
	current_raid_id=maxi(0,raid_number)
	pending_coins=0
	pending_collections.clear()

func loot_value(entry: Dictionary,_tier: String = "normal") -> int:
	# One advertised resale price, independent of map difficulty or pickup method.
	return sale_value(entry)

func collect_loot(state: SurvivalState,entry: Dictionary,_tier: String) -> Dictionary:
	var response: Dictionary = {"ok":false,"converted":false,"coins":0,"collection_id":"","message":"无法拾取这件物品。"}
	var id: String = str(entry.get("id",""))
	var qty: int = int(entry.get("qty",1))
	if not state.catalog.has(id) or qty<=0:return response
	var data: Dictionary = state.catalog[id]
	var physical: Dictionary = entry.duplicate(true)
	# A partially taken stack must not share its UID with the remaining source stack.
	# Unique weapons/gear keep their identity and all installed component metadata.
	if int(data.get("stack_max",1))>1:physical.erase("uid")
	# Preserve found/extracted provenance when retrieving something previously dropped.
	if not physical.has("raid_found"):physical.raid_found=current_raid_id
	if not state.insert_entry(physical):
		response.message="背包没有足够连续格子，物品仍留在原处。"
		return response
	response.ok=true
	if data.kind=="collectible":response.collection_id=id
	response.message="已放入背包：%s ×%d；撤离后可在基地出售。" % [data.name,qty]
	return response

static func _tracks_collection_discovery(data: Dictionary) -> bool:
	return int(data.get("rarity",0))>=5 or bool(data.get("car_model",false))

func record_monster_kill(enemy: Dictionary) -> void:
	var id: String=preload("res://scripts/field_archive.gd").key(enemy)
	if not id.is_empty():
		monster_kills[id]=int(monster_kills.get(id,0))+1

func record_collection_discovery(id: String,qty: int,raid_number: int,tier: String) -> bool:
	var collections: Dictionary=Raids.collectibles()
	if qty<=0 or raid_number<=0 or not _tracks_collection_discovery(collections.get(id,{})):return false
	if not collection_discoveries.has(id):collection_discoveries[id]={"count":0,"first_raid":raid_number,"tier":tier}
	collection_discoveries[id].count=int(collection_discoveries[id].count)+qty
	revision+=1
	return true

func settle_raid(success: bool,raid_number: int,tier: String,carried: Array = []) -> Dictionary:
	var result: Dictionary = {"banked":0,"lost":0,"new_collections":[],"collections":{}}
	var key: String = str(raid_number)
	if settled_raids.has(key):return result
	if success and raid_number>0:
		var catalogue: Dictionary = Raids.collectibles()
		var seen: Dictionary = {}
		for entry in carried:
			if not entry is Dictionary:continue
			var id: String = str(entry.get("id",""))
			var uid: String = str(entry.get("uid",""))
			if not catalogue.has(id) or int(entry.get("raid_found",0))!=raid_number or int(entry.get("raid_extracted",0))>0:continue
			if uid!="" and seen.has(uid):continue
			seen[uid]=true
			var qty: int = maxi(0,int(entry.get("qty",0)))
			if qty<=0:continue
			result.collections[id]=int(result.collections.get(id,0))+qty
			entry.raid_extracted=raid_number
		for id in result.collections:
			if not collection_log.has(id):
				collection_log[id]={"count":0,"first_raid":raid_number,"tier":tier}
				result.new_collections.append(id)
			collection_log[id].count=int(collection_log[id].count)+int(result.collections[id])
	if raid_number>0:settled_raids[key]=true
	begin_raid()
	return result

static func _shop_allowed(id: String) -> bool:
	var data: Dictionary=Catalog.items().get(id,{})
	return not data.is_empty() and not data.get("shop_disabled",false) and not data.get("medicine_loot_only",false) and data.kind not in ["attachment","plugin"]

static func shop_offers() -> Dictionary:
	if not _shop_cache.is_empty():
		if _shop_cache_version>=43:return _shop_cache
		_shop_cache.clear()
	_shop_cache_version=43
	var catalogue: Dictionary = Catalog.items()
	for id in catalogue:
		var data: Dictionary = catalogue[id]
		var kind: String = str(data.kind)
		if not _shop_allowed(id):continue
		if kind not in ["gun","melee","ammo","equipment","medicine","upgrade"]:continue
		var qty: int = 30 if kind=="ammo" else (3 if id=="bandage" else 1)
		var rarity := int(data.get("rarity",0)) if kind=="medicine" else 0
		var value: int = Catalog.nominal_item_value({"id":id,"qty":qty,"rarity":rarity,"upgrade":0,"progression_version":1})
		var nominal_price: int = maxi(500,ceili(value*1.5)+200)
		var price: int = Economy.amount(nominal_price)
		if data.has("base_shop_price"):
			price=int(data.base_shop_price)
			nominal_price=price*Economy.DIVISOR
		_shop_cache[id]={"id":id,"name":str(data.name)+(" ×%d"%qty if qty>1 else ""),"item_id":id,"qty":qty,"rarity":rarity,"upgrade":0,"price":price,"nominal_price":nominal_price,"station":"","category":kind}
		if kind=="gun":_shop_cache[id].weapon_category=str(data.weapon_category)
		if data.has("armor_rank"):
			_shop_cache[id].armor_rank=int(data.armor_rank);_shop_cache[id].armor_series=str(data.armor_series);_shop_cache[id].armor_series_name=str(data.armor_series_name)
		if kind=="ammo":
			for quality in range(1,Catalog.SHOP_AMMO_MAX_QUALITY+1):
				var offer_id := ammo_offer_id(id,quality)
				var nominal_ammo_price: int = ceili(Catalog.nominal_item_value({"id":id,"qty":qty,"rarity":quality})*1.5)+200
				var ammo_price: int = Economy.amount(nominal_ammo_price)
				_shop_cache[offer_id]={"id":offer_id,"name":str(Catalog.RARITY_NAMES[quality])+" "+str(data.name)+" ×%d"%qty,"item_id":id,"qty":qty,"rarity":quality,"upgrade":0,"price":ammo_price,"nominal_price":nominal_ammo_price,"station":"","category":kind}
	return _shop_cache

static func ammo_offer_id(caliber:String,grade:int) -> String:
	return caliber if grade==0 else caliber+"_r%d"%grade

static func ammo_supply_price(offer:Dictionary, rounds:int) -> int:
	return ceili(float(offer.price)*rounds/int(offer.qty))

func buy_item(state: SurvivalState,offer_id: String,count: int = 1) -> String:
	_reserve_warehouse_uids(state)
	if count<1 or count>99:return "单次购买数量必须在 1–99 之间。"
	var offers: Dictionary = shop_offers()
	if not offers.has(offer_id) or not _shop_allowed(str(offers[offer_id].get("item_id",""))):return "没有这种商品。部分物资需在战区搜取。"
	var offer: Dictionary = offers[offer_id]
	var total: int = int(offer.price)*count
	if credits<total:return "金币不足。"
	credits-=total
	revision+=1
	var remaining: int = int(offer.qty)*count
	while remaining>0:
		var amount: int = mini(remaining,int(state.catalog[offer.item_id].stack_max))
		var purchase: Dictionary = state._entry(str(offer.item_id),amount,int(offer.rarity))
		purchase.raid_found=0
		warehouse.append(purchase)
		remaining-=amount
	return "购买完成：%s ×%d，已入仓，花费 %d 金币。" % [state.catalog[offer.item_id].name,int(offer.qty)*count,total]

func migrate_physical_loot(state: SurvivalState,in_raid: bool) -> String:
	if economy_version>=4:return "实物经济已升级，无需重复迁移。"
	var value: int = maxi(0,pending_coins)
	if value>0:
		var manifest: Dictionary = state._entry("legacy_manifest",1,0)
		manifest.legacy_value=value
		manifest.raid_found=current_raid_id if in_raid else 0
		if in_raid:
			if not state.insert_entry(manifest):
				# A recoverable overflow item is shown in the existing inventory recovery tray.
				manifest.grid_x=-2;manifest.grid_y=-2
				state.inventory.append(manifest)
		else:warehouse.append(manifest)
	pending_coins=0
	pending_collections.clear()
	economy_version=4
	revision+=1
	return "旧行动收益已保留为实物结算凭证（当前出售估价 %d 金币），原有物品与图鉴完整保留。"%Catalog.apply_sale_ratio(value)

func migrate_legacy_materials(state: SurvivalState) -> String:
	# Backward-compatible entry point. Never liquidate pre-existing materials.
	return migrate_physical_loot(state,false)

func toggle_favorite(state: SurvivalState,uid: String) -> String:
	var entry: Dictionary=_find(state,uid)
	if entry.is_empty():return "未找到这件物品。"
	entry.favorite=not bool(entry.get("favorite",false))
	revision+=1
	return "已收藏并锁定：%s。" % state.catalog[entry.id].name if entry.favorite else "已取消收藏：%s。" % state.catalog[entry.id].name

func _reserve_warehouse_uids(state: SurvivalState) -> void:
	for entry in warehouse:
		var uid: String=str(entry.get("uid",""))
		state._next_uid=maxi(state._next_uid,SurvivalState.uid_counter(uid)+1)

func _warehouse_ammo(id: String,tier: int) -> int:
	var amount: int=0
	for entry in warehouse:
		if str(entry.id)==id and int(entry.get("rarity",0))==tier and not bool(entry.get("favorite",false)):amount+=int(entry.qty)
	return amount

func _take_warehouse_ammo(id: String,tier: int,desired: int) -> int:
	var remaining: int=desired
	for index in range(warehouse.size()-1,-1,-1):
		var entry: Dictionary=warehouse[index]
		if str(entry.id)!=id or int(entry.get("rarity",0))!=tier or bool(entry.get("favorite",false)):continue
		var taken: int=mini(remaining,int(entry.qty))
		entry.qty-=taken;remaining-=taken
		if entry.qty<=0:warehouse.remove_at(index)
		if remaining<=0:break
	return desired-remaining

func set_ammo_target(slot: String,rounds: int) -> String:
	if slot not in ["weapon","secondary"] or rounds < -1 or rounds>9999:return "请选择武器栏和0–9999发备用弹；-1为默认两匣。"
	ammo_targets[slot]=rounds;revision+=1
	return "已保存%s备用弹目标：%s。"%["主武器" if slot=="weapon" else "副武器","默认两匣" if rounds<0 else "%d 发"%rounds]

func ammo_target(state: SurvivalState,slot: String) -> int:
	var target: int=clampi(int(ammo_targets.get(slot,-1)),-1,9999)
	if target>=0:return target
	var gun: Dictionary=state.get_equipped(slot)
	return state.magazine_capacity(gun)*2 if not gun.is_empty() and state.catalog[gun.id].kind=="gun" else 0

func _history_key(value) -> String:
	if value is int or value is float:
		if float(value)<=0 or float(value)!=floorf(float(value)):return ""
		return str(int(value))
	var key: String=str(value)
	return "" if key=="" or key=="0" or key.begins_with("-") else key

func no_return_rank(map_id: String) -> int:
	return int(no_return_map_ranks.get(map_id,0))

func can_deploy_no_return_rank(depth: int, map_id: String = "dam") -> bool:
	return Raids.maps().has(map_id) and depth>=0 and depth<=no_return_rank(map_id)

func grant_starter_car(state: SurvivalState) -> bool:
	if starter_car_claimed:
		return false
	if not has_collected_car("car_m4"):
		_grant_redeemed_vehicle(state,"car_m4")
	starter_car_claimed=true
	revision+=1
	return true

func _restore_racing_records(raw: Variant, legacy_unweighted: bool) -> void:
	racing_records = _clean_racing_records(raw,legacy_unweighted)

static func _clean_racing_records(raw: Variant, legacy_unweighted: bool = false) -> Dictionary:
	var records := {}
	if not raw is Dictionary:
		return records
	var catalogue := Catalog.items()
	for car_id in raw:
		var row: Variant = raw[car_id]
		if not row is Dictionary or not catalogue.get(car_id,{}).get("car_model",false):
			continue
		var record := {}
		for field in ["best_times","best_scores"]:
			var locations: Variant = row.get(field,{})
			var clean := {}
			if locations is Dictionary:
				var is_score: bool = field=="best_scores"
				for track_id: String in RacingCourse.TRACKS:
					var limit := MAX_RECORD_TIME
					if is_score:
						limit = RacingSim.MAX_BASE_SCORE if legacy_unweighted else RacingSim.maximum_score(track_id)
					var value := _racing_record_number(locations.get(track_id,0),limit)
					if value>0:
						clean[track_id] = RacingSim.weighted_score(value,track_id) if is_score and legacy_unweighted else value
			record[field]=clean
		record.points = racing_power_for_record(record)
		records[car_id] = record
	return records

static func _racing_record_number(value: Variant, limit: int) -> int:
	if value is int:return value if value>0 and value<=limit else 0
	if value is float and is_finite(value) and value>0.0 and value<float(MAX_RECORD_TIME) and value==floorf(value):
		var number := int(value)
		return number if number<=limit else 0
	return 0

func _restore_racing_upgrades(raw: Variant) -> void:
	racing_upgrades.clear()
	if not raw is Dictionary:
		return
	var catalogue := Catalog.items()
	for car_id in raw:
		var car: Dictionary = catalogue.get(car_id,{})
		var number: Variant = raw[car_id]
		if not car.get("car_model",false) or not (number is int or (number is float and is_finite(number))):
			continue
		var stage := clampi(int(number),0,6-int(car.rarity))
		if stage>0:racing_upgrades[car_id]=stage

static func _rank_value(raw: Variant) -> int:
	if raw is int:return raw
	if raw is float and is_finite(raw) and raw>=0.0 and raw<=Raids.MAX_NO_RETURN_DEPTH and raw==floorf(raw):return int(raw)
	return -1

static func _completed_no_return_rank(record: Dictionary) -> int:
	var success: Variant = record.get("success",false)
	if record.get("tier","")!="no_return" or not success is bool or not success or record.get("all_bosses_defeated",false)!=true:return -1
	var completed := _rank_value(record.get("depth",0))
	return completed if completed>=0 and completed<=Raids.MAX_NO_RETURN_DEPTH else -1

func record_result(record: Dictionary, deployed_raid: bool = false) -> bool:
	var key: String=_history_key(record.get("raid_id",""))
	if key=="" or key.begins_with("challenge_") or record.get("kind","")=="boss_challenge" or _history_ids.has(key):return false
	var copy: Dictionary=record.duplicate(true)
	if not copy.has("timestamp"):copy.timestamp=int(Time.get_unix_time_from_system())
	var completed := _completed_no_return_rank(copy)
	var map_id := str(copy.get("map_id","dam"))
	if deployed_raid and Raids.maps().has(map_id) and completed==no_return_rank(map_id):
		no_return_map_ranks[map_id]=mini(completed+1,Raids.MAX_NO_RETURN_DEPTH)
	_history_ids[key]=true;history.push_front(copy)
	if history.size()>100:history.resize(100)
	revision+=1
	return true

func _restock_tier(state: SurvivalState,gun: Dictionary) -> int:
	var selected: int=int(gun.get("preferred_ammo_rarity",-1))
	if selected>=0:return clampi(selected,0,Catalog.RAINBOW_AMMO_TIER)
	if int(gun.get("ammo",0))>0:return clampi(int(gun.get("ammo_rarity",0)),0,Catalog.RAINBOW_AMMO_TIER)
	var id: String=str(state.catalog[gun.id].ammo_type)
	for tier in range(Catalog.RAINBOW_AMMO_TIER,-1,-1):
		if state.count_ammo(id,tier)+_warehouse_ammo(id,tier)>0:return tier
	return clampi(int(gun.get("ammo_rarity",0)),0,Catalog.RAINBOW_AMMO_TIER)

func restock_ammo(state: SurvivalState) -> Dictionary:
	var result: Dictionary={"message":"没有已装备的枪械需要补弹。","moved_rounds":0,"loaded_rounds":0,"missing":[],"full":true}
	var guns: Array=[]
	var groups: Dictionary={}
	var self_loading:=false
	_reserve_warehouse_uids(state)
	# Resolve both guns before transfers so auto choices do not change mid-operation.
	for slot in ["weapon","secondary"]:
		var gun: Dictionary=state.get_equipped(slot)
		if gun.is_empty() or state.catalog[gun.id].kind!="gun":continue
		if Catalog.ForgeGear.uses_internal_magazine(state.catalog[gun.id]):
			self_loading=true
			state.reload_weapon(str(gun.uid))
			continue
		var tier: int=_restock_tier(state,gun)
		var id: String=str(state.catalog[gun.id].ammo_type)
		var magazine: int=state.magazine_capacity(gun)
		var key: String=id+":"+str(tier)
		guns.append({"uid":gun.uid,"id":id,"tier":tier,"magazine":magazine,"key":key})
		if not groups.has(key):groups[key]={"item_id":id,"rarity":tier,"target_reserve":0,"missing_magazine":0,"missing_reserve":0,"gun_uids":[]}
		groups[key].target_reserve+=ammo_target(state,slot)
		groups[key].gun_uids.append(gun.uid)
	if guns.is_empty():
		if self_loading:result.message="神铸枪械可随时装填内置弹药。"
		return result
	for record in guns:
		var gun: Dictionary=state.get_item(str(record.uid))
		var preferred: int=int(gun.get("preferred_ammo_rarity",-1))
		if int(gun.get("ammo",0))>0 and int(gun.get("ammo_rarity",0))!=int(record.tier):
			var outcome: String=state.select_ammo(str(gun.uid),int(record.tier))
			gun.preferred_ammo_rarity=preferred
			if not outcome.begins_with("弹药选择"):
				groups[record.key].missing_magazine+=int(record.magazine)
				continue
		var before: int=int(gun.get("ammo",0))
		gun.preferred_ammo_rarity=int(record.tier)
		state.reload_weapon(str(gun.uid))
		gun.preferred_ammo_rarity=preferred
		result.loaded_rounds+=maxi(0,int(gun.ammo)-before)
		var needed: int=maxi(0,int(record.magazine)-int(gun.ammo))
		var transferred: int=_take_warehouse_ammo(str(record.id),int(record.tier),needed)
		if transferred>0:
			gun.ammo+=transferred;gun.ammo_rarity=int(record.tier)
			result.loaded_rounds+=transferred;result.moved_rounds+=transferred
		groups[record.key].missing_magazine+=maxi(0,int(record.magazine)-int(gun.ammo))
	for key in groups:
		var group: Dictionary=groups[key]
		var needed: int=maxi(0,int(group.target_reserve)-state.count_ammo(str(group.item_id),int(group.rarity)))
		for index in range(warehouse.size()-1,-1,-1):
			if needed<=0:break
			var source: Dictionary=warehouse[index]
			if source.id!=group.item_id or int(source.get("rarity",0))!=int(group.rarity) or bool(source.get("favorite",false)):continue
			var portion: Dictionary=source.duplicate(true)
			portion.erase("uid")
			portion.qty=mini(needed,int(source.qty))
			var amount: int=state.max_insertable_quantity(portion,true)
			if amount<=0:continue
			portion.qty=amount
			if not state.insert_entry(portion,true):continue
			source.qty-=amount;needed-=amount;result.moved_rounds+=amount
			if source.qty<=0:warehouse.remove_at(index)
		group.missing_reserve=maxi(0,int(group.target_reserve)-state.count_ammo(str(group.item_id),int(group.rarity)))
		if int(group.missing_magazine)+int(group.missing_reserve)>0:result.missing.append(group.duplicate(true))
	result.full=result.missing.is_empty()
	if int(result.moved_rounds)>0 or int(result.loaded_rounds)>0:revision+=1
	result.message="%s：从仓库取用 %d 发，装填 %d 发。%s" % ["补弹完成" if result.full else "部分补弹",result.moved_rounds,result.loaded_rounds,"已达到设置的备用弹数量。" if result.full else "部分指定品质弹药缺货或格子不足，未取走的弹药仍在仓库。"]
	return result


func _purchase_tier(state: SurvivalState,gun: Dictionary) -> int:
	var selected: int=int(gun.get("preferred_ammo_rarity",-1))
	if selected>=0:return clampi(selected,0,Catalog.SHOP_AMMO_MAX_QUALITY)
	if int(gun.get("ammo",0))>0:return clampi(int(gun.get("ammo_rarity",0)),0,Catalog.SHOP_AMMO_MAX_QUALITY)
	for tier in range(Catalog.SHOP_AMMO_MAX_QUALITY,-1,-1):
		if state.count_ammo(str(state.catalog[gun.id].ammo_type),tier)>0:return tier
	return clampi(int(gun.get("ammo_rarity",0)),0,Catalog.SHOP_AMMO_MAX_QUALITY)

func _ammo_purchase_plan(state: SurvivalState,requests: Array) -> Dictionary:
	var result: Dictionary={"ok":false,"message":"没有需要购买的弹药。","rows":[],"rounds":0,"credits":0,"loaded_rounds":0}
	var groups: Dictionary={}
	var guns: Array=[]
	for slot in ["weapon","secondary"]:
		var gun: Dictionary=state.get_equipped(slot)
		if gun.is_empty() or state.catalog[gun.id].kind!="gun" or state.catalog[gun.id].has("forge_region"):continue
		if int(gun.get("preferred_ammo_rarity",-1))==Catalog.RAINBOW_AMMO_TIER or (int(gun.get("ammo",0))>0 and int(gun.get("ammo_rarity",0))==Catalog.RAINBOW_AMMO_TIER):continue
		var tier: int=_purchase_tier(state,gun)
		var id: String=str(state.catalog[gun.id].ammo_type)
		var key: String=id+":"+str(tier)
		var magazine: int=state.magazine_capacity(gun)
		guns.append({"uid":gun.uid,"item_id":id,"rarity":tier,"magazine":magazine,"key":key})
		if not groups.has(key):groups[key]={"item_id":id,"rarity":tier,"qty":0,"target":0,"loaded":0}
		groups[key].target+=magazine+ammo_target(state,slot)
		if int(gun.get("ammo_rarity",0))==tier:groups[key].loaded+=int(gun.get("ammo",0))
	var cart: Dictionary={}
	if requests.is_empty():
		for key in groups:
			var group: Dictionary=groups[key]
			var needed: int=maxi(0,int(group.target)-int(group.loaded)-state.count_ammo(str(group.item_id),int(group.rarity)))
			if needed>0:cart[key]={"item_id":group.item_id,"rarity":group.rarity,"qty":needed}
	else:
		for row in requests:
			if not row is Dictionary:result.message="弹药采购清单无效。";return result
			var id: String=str(row.get("item_id",""));var tier: int=int(row.get("rarity",-1));var qty: int=int(row.get("qty",0))
			if tier==Catalog.RAINBOW_AMMO_TIER:
				result.message="彩色弹药从弹药箱和战区首领获得。";return result
			if state.catalog.get(id,{}).has("forge_region") or state.catalog.get(id,{}).get("kind","")!="ammo" or tier<0 or tier>Catalog.SHOP_AMMO_MAX_QUALITY or qty<1 or qty>9999:
				result.message="请选择有效口径、品质与 1–9999 发数量。";return result
			var key: String=id+":"+str(tier)
			if not cart.has(key):cart[key]={"item_id":id,"rarity":tier,"qty":0}
			cart[key].qty+=qty
			if int(cart[key].qty)>9999:result.message="同口径同品质单次最多购买 9999 发。";return result
	# An empty automatic weapon may choose a newly purchased grade; a loaded one
	# keeps its current grade, and an explicit preference is never overridden.
	if not requests.is_empty():
		for record in guns:
			var source: Dictionary=state.get_item(str(record.uid))
			if int(source.get("preferred_ammo_rarity",-1))>=0 or int(source.get("ammo",0))>0:continue
			var selected: int=-1
			for tier in range(Catalog.SHOP_AMMO_MAX_QUALITY+1):
				if state.count_ammo(str(record.item_id),tier)>0:selected=tier
			for row in cart.values():
				if str(row.item_id)==str(record.item_id):selected=maxi(selected,int(row.rarity))
			if selected>=0:record.rarity=selected;record.key=str(record.item_id)+":"+str(selected)
	for key in cart:
		var row: Dictionary=cart[key]
		var offer_id := ammo_offer_id(row.item_id,row.rarity)
		var offer: Dictionary=shop_offers().get(offer_id,{})
		if offer.is_empty():result.message="商店没有对应弹药。";return result
		row.unit_price=float(offer.price)/int(offer.qty)
		row.credits=ammo_supply_price(offer,int(row.qty))
		result.rows.append(row.duplicate(true));result.rounds+=int(row.qty);result.credits+=int(row.credits)
	if credits<int(result.credits):result.message="需要 %d 金币，账户不足；没有扣费或改变子弹。"%int(result.credits);return result
	var probe: SurvivalState=SurvivalState.new();probe.deserialize(state.serialize())
	_reserve_warehouse_uids(probe)
	var remaining: Dictionary={}
	for key in cart:remaining[key]=int(cart[key].qty)
	# Load on the isolated plan, including direct purchase-to-magazine when no cells are free.
	for record in guns:
		var gun: Dictionary=probe.get_item(str(record.uid))
		var preferred: int=int(gun.get("preferred_ammo_rarity",-1))
		var old_loaded: int=int(gun.get("ammo",0))
		var mismatch: bool=old_loaded>0 and int(gun.get("ammo_rarity",0))!=int(record.rarity)
		if mismatch:
			if not probe.select_ammo(str(gun.uid),int(record.rarity)).begins_with("弹药选择"):
				result.message="格子不足，无法退回旧品质弹药；采购未扣费。";return result
		gun.preferred_ammo_rarity=int(record.rarity)
		var before: int=int(gun.get("ammo",0))
		probe.reload_weapon(str(gun.uid))
		result.loaded_rounds+=maxi(0,int(gun.ammo)-before)
		var loaded: int=mini(maxi(0,int(record.magazine)-int(gun.ammo)),int(remaining.get(record.key,0)))
		if loaded>0:gun.ammo+=loaded;gun.ammo_rarity=int(record.rarity);remaining[record.key]-=loaded;result.loaded_rounds+=loaded
		gun.preferred_ammo_rarity=preferred
	for key in cart:
		var row: Dictionary=cart[key]
		if int(remaining[key])>0 and not probe.add_item(str(row.item_id),int(remaining[key]),int(row.rarity)):
			result.message="随身格子不足以容纳全部购买弹药；金币与子弹均未改变。";return result
	result.ok=true
	result._inventory=probe.inventory.duplicate(true);result._next_uid=probe._next_uid
	result.message="购买 %d 发，花费 %d 金币；装填 %d 发，其余进入随身格子。"%[int(result.rounds),int(result.credits),int(result.loaded_rounds)] if int(result.rounds)>0 else "不需购买；可用随身弹药已按选择品质装填。"
	return result

func ammo_purchase_quote(state: SurvivalState,requests: Array = []) -> Dictionary:
	var result: Dictionary=_ammo_purchase_plan(state,requests)
	result.erase("_inventory");result.erase("_next_uid")
	return result

func buy_needed_ammo(state: SurvivalState,requests: Array = []) -> Dictionary:
	var result: Dictionary=_ammo_purchase_plan(state,requests)
	if not result.ok:return result
	state._commit(result._inventory,state.equipped);state._next_uid=int(result._next_uid)
	credits-=int(result.credits)
	if int(result.rounds)>0 or int(result.loaded_rounds)>0:revision+=1
	result.erase("_inventory");result.erase("_next_uid")
	return result

static func loadout_presets() -> Dictionary:
	return {
		"blue_3":{"name":"三级整备 · 蓝色战术装","description":"战术系列三部位 +10、MP5 与三匣蓝弹、基础医疗。","rarity":2,"upgrade":10,"weapons":["mp5"],"armor":["helmet","tactical_vest","tactical_legs","hiking_pack","tactical_rig"],"medicine":{"bandage":5,"medkit":2},"service":Economy.amount(12000),"nominal_service":12000},
		"purple_4":{"name":"四级整备 · 紫色防弹装","description":"防弹系列三部位 +15、MP5 与三匣紫弹、战术医疗。","rarity":3,"upgrade":15,"weapons":["mp5"],"armor":["ballistic_helmet","vest","armored_legs","military_pack","assault_rig"],"medicine":{"medkit":3,"adrenaline":2,"painkiller":2},"service":Economy.amount(25000),"nominal_service":25000},
		"gold_5":{"name":"五级整备 · 金色重型装","description":"重型系列三部位 +20、MP5 与三匣金弹、完整医疗。","rarity":4,"upgrade":20,"weapons":["mp5"],"armor":["heavy_helmet","plate_carrier","heavy_legs","cargo_pack","assault_rig"],"medicine":{"trauma_kit":3,"adrenaline":3,"painkiller":3,"regeneration":2},"service":Economy.amount(50000),"nominal_service":50000,"equipment_price_factor":.57}
	}

func _loadout_plan(state: SurvivalState,id: String) -> Dictionary:
	var result: Dictionary={"ok":false,"message":"没有这套预设配装。","credits":0,"items":[]}
	var definitions: Dictionary=loadout_presets()
	if not definitions.has(id):return result
	var definition: Dictionary=definitions[id]
	var probe: SurvivalState=SurvivalState.new();probe.deserialize(state.serialize())
	_reserve_warehouse_uids(probe)
	var stored: Array=[]
	var retained_items: Array=[]
	var secured_items: Array=[]
	var secondary_uid: String=str(state.equipped.get("secondary",""))
	for item in state.inventory:
		var retained: Dictionary=item.duplicate(true)
		if state.item_is_secured(retained):
			secured_items.append(retained)
			continue
		if retained.uid==secondary_uid:
			retained_items.append(retained)
			continue
		retained.grid_x=-2;retained.grid_y=-2
		if state.catalog[item.id].kind=="quest":retained_items.append(retained)
		else:stored.append(retained)
	probe.inventory=retained_items
	for slot in probe.equipped:
		if slot!="secondary":probe.equipped[slot]=""
	probe.auto_organize=false
	var value: int=0
	var ammo: Dictionary={}
	var ids: Array=definition.weapons+definition.armor
	for item_id: String in ids:
		var item: Dictionary=probe._entry(item_id,1,int(definition.rarity))
		item.raid_found=0
		var slot: String=str(state.catalog[item_id].slot)
		# A preset's rolls (including magazine capacity) cannot depend on the next UID.
		var template := {"uid":"preset_"+id+"_"+slot,"id":item_id,"upgrade":definition.upgrade,"progression_version":1,"affixes":[]}
		Catalog.normalize_enhancement(template)
		item.affixes=template.affixes
		probe.inventory.append(item);probe.equipped[slot]=item.uid;item.grid_x=-1;item.grid_y=-1
		value+=roundi(float(Catalog.nominal_item_value(item))*float(definition.get("equipment_price_factor",1.0)))
		result.items.append({"item_id":item_id,"qty":1,"rarity":int(definition.rarity),"upgrade":int(definition.upgrade),"slot":slot})
		if slot=="weapon":
			var maximum: int=int(Catalog.weapon_stats(item).magazine)
			var caliber: String=str(state.catalog[item_id].ammo_type)
			item.ammo=maximum;item.ammo_rarity=int(definition.rarity);item.preferred_ammo_rarity=-1
			if not ammo.has(caliber):ammo[caliber]={"total":0,"reserve":0}
			ammo[caliber].total+=maximum*3;ammo[caliber].reserve+=maximum*2
	for caliber in ammo:
		var total: int=int(ammo[caliber].total)
		result.items.append({"item_id":caliber,"qty":total,"rarity":int(definition.rarity),"upgrade":0})
		value+=Catalog.nominal_item_value({"id":caliber,"qty":total,"rarity":int(definition.rarity)})
		if not probe.add_item(str(caliber),int(ammo[caliber].reserve),int(definition.rarity)):result.message="预设弹药无法放入配套容积，原物品与金币未改变。";return result
	for medicine in definition.medicine:
		var quantity: int=int(definition.medicine[medicine])
		var rarity := int(state.catalog[medicine].get("rarity",0))
		result.items.append({"item_id":medicine,"qty":quantity,"rarity":rarity,"upgrade":0})
		value+=Catalog.nominal_item_value({"id":medicine,"qty":quantity,"rarity":rarity})
		if not probe.add_item(str(medicine),quantity,rarity):result.message="预设医疗品无法放入配套容积，原物品与金币未改变。";return result
	result.credits=Economy.amount(ceili(float(value)*1.5)+int(definition.nominal_service))
	result.resale_value=0
	for item in probe.inventory:
		if item.uid!=secondary_uid:result.resale_value+=Catalog.item_value(item)
	result.name=definition.name
	if credits<int(result.credits):result.message="整套需要 %d 金币，账户不足；现有装备和仓库均未改变。"%int(result.credits);return result
	# Preserve the secure cache's stack identities and coordinates. Do not merge
	# existing secure items into the newly purchased ammunition or medicine.
	probe.inventory.append_array(secured_items)
	var fits: bool=probe.auto_sort() if secured_items.is_empty() and state.auto_organize else probe._layout(probe.inventory,probe.equipped)
	if not fits:result.message="剧情物品与预设无法同时放下，请先整理后再整备。";return result
	result.ok=true;result._inventory=probe.inventory.duplicate(true);result._equipped=probe.equipped.duplicate();result._stored=stored;result._next_uid=probe._next_uid
	result.message="%s 已就绪，花费 %d 金币。副武器保留，主武器已装填，附两匣备用弹。"%[definition.name,int(result.credits)]
	return result

func loadout_quote(state: SurvivalState,id: String) -> Dictionary:
	var result: Dictionary=_loadout_plan(state,id)
	for key in ["_inventory","_equipped","_stored","_next_uid"]:result.erase(key)
	return result

func buy_loadout(state: SurvivalState,id: String) -> Dictionary:
	var result: Dictionary=_loadout_plan(state,id)
	if not result.ok:return result
	state._commit(result._inventory,result._equipped,true);state._next_uid=int(result._next_uid);state.active_weapon_slot="weapon"
	warehouse.append_array(result._stored)
	credits-=int(result.credits);revision+=1
	for key in ["_inventory","_equipped","_stored","_next_uid"]:result.erase(key)
	return result

func buy_for_slot(state: SurvivalState,offer_id: String,slot: String) -> Dictionary:
	var result: Dictionary={"ok":false,"message":"请选择与槽位相符的装备商品。","credits":0,"uid":""}
	var offer: Dictionary=shop_offers().get(offer_id,{})
	if offer.is_empty() or not _shop_allowed(str(offer.get("item_id",""))) or int(offer.qty)!=1 or not state.equipped.has(slot):return result
	var data: Dictionary=state.catalog[offer.item_id]
	if str(data.get("slot",""))!=("weapon" if slot=="secondary" else slot):return result
	result.credits=int(offer.price)
	if credits<int(offer.price):result.message="金币不足，原装备与仓库保持原样。";return result
	var probe: SurvivalState=SurvivalState.new();probe.deserialize(state.serialize())
	_reserve_warehouse_uids(probe)
	var previous: Dictionary=probe.get_equipped(slot).duplicate(true)
	if not previous.is_empty():
		probe.inventory.erase(probe.get_item(str(previous.uid)));probe.equipped[slot]=""
		previous.grid_x=-2;previous.grid_y=-2
	var purchase: Dictionary=probe._entry(str(offer.item_id),1,0);purchase.raid_found=0
	var equipped: Dictionary=probe.receive_and_equip(purchase,slot)
	if not equipped.ok:result.message=str(equipped.message);return result
	state._commit(probe.inventory.duplicate(true),probe.equipped);state._next_uid=probe._next_uid;state.active_weapon_slot=probe.active_weapon_slot
	if not previous.is_empty():warehouse.append(previous)
	credits-=int(offer.price);revision+=1
	result.ok=true;result.uid=equipped.uid
	result.message="已购买并穿戴%s，花费 %d 金币。%s"%[data.name,int(offer.price),"原装备完整收入仓库。" if not previous.is_empty() else ""]
	return result

func forge_completed(zone: String) -> int:
	return int(forge_progress.get(zone,0))

func forge_available(zone: String) -> int:
	var completed := forge_completed(zone)
	if completed == 10 or no_return_rank(zone) <= completed:
		return 0
	return completed + 1

func complete_forge_chapter(zone: String, chapter: int) -> bool:
	if ForgeChapters.entry(zone,chapter).is_empty() or forge_completed(zone)+1 != chapter or no_return_rank(zone) < chapter:
		return false
	forge_progress[zone] = chapter
	forge_pending.append_array(ForgeChapters.reward_items(zone,chapter))
	if chapter == 10:
		forge_locks += 1
	revision += 1
	return true

func _forge_append_item(state: SurvivalState, offer: Dictionary) -> void:
	var data: Dictionary = state.catalog.get(str(offer.id),{})
	if data.is_empty():
		return
	var left := int(offer.qty)
	var limit := maxi(1,int(data.get("stack_max",1)))
	while left > 0:
		var group := mini(limit,left)
		var item := state._entry(str(offer.id),group,int(offer.get("rarity",data.get("rarity",6))))
		if offer.has("upgrade"):
			item.upgrade = int(offer.upgrade)
			item.workshop_body_cap_nominal = 600000 * Economy.DIVISOR * Catalog.SALE_VALUE_DIVISOR
			Catalog.normalize_enhancement(item)
		if Catalog.ForgeGear.uses_internal_magazine(data):
			item.ammo = int(Catalog.weapon_stats(item).magazine)
			item.ammo_rarity = Catalog.RAINBOW_AMMO_TIER
			item.forge_internal_ammo = true
		warehouse.append(item)
		left -= group

func claim_forge_pending(state: SurvivalState) -> void:
	_reserve_warehouse_uids(state)
	for offer: Dictionary in forge_pending:
		_forge_append_item(state,offer)
	forge_pending.clear()
	revision += 1

func forge_tribute_batches(entry: Dictionary, zone: String) -> int:
	return Barter.batches_for(ForgeChapters.item_id(zone,"ammo"),entry,Catalog.items())

func exchange_market_treasure(state: SurvivalState, product: String, payment_uid: String) -> String:
	var payment := _warehouse_entry(payment_uid)
	var count := Barter.batches_for(product,payment,state.catalog)
	var batch := Barter.batch_size(product,state.catalog)
	if payment.is_empty() or int(payment.get("qty",0)) < 1 or count <= 0 or batch <= 0 or not _warehouse_supply_sellable(payment):
		return "请从仓库选择符合条件且未锁定的藏品。"
	_reserve_warehouse_uids(state)
	payment.qty = int(payment.qty)-1
	if int(payment.qty)==0:
		warehouse.erase(payment)
	_forge_append_item(state,{"id":product,"qty":count*batch,"rarity":6})
	revision += 1
	return ""
