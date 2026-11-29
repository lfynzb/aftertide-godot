extends RefCounted
## Plan an exact additional number of rounds. Physical stock takes precedence
## over the shop, including grades which cannot be purchased.
const Catalog = preload("res://scripts/catalog.gd")

static func quote(state: SurvivalState, bank: ExpeditionState, slot: String, uid: String, qty: int, requested_grade:int=-1) -> Dictionary:
	var result := {"ok":false,"message":"请选择已装备的枪械与有效数量。","from_stock":0,"purchase":0,"credits":0,"sources":[]}
	var gun := state.get_equipped(slot)
	if slot not in ["weapon","secondary"] or gun.is_empty() or gun.uid!=uid or state.catalog[gun.id].kind!="gun" or qty<1 or qty>9999:return result
	if requested_grade < -1 or requested_grade > Catalog.RAINBOW_AMMO_TIER:
		result.message="请选择有效的补给品质。"
		return result
	var caliber: String=state.catalog[gun.id].ammo_type
	result.caliber=caliber
	var by_grade: Array=[]
	by_grade.resize(Catalog.RAINBOW_AMMO_TIER+1)
	for grade in by_grade.size():by_grade[grade]=[]
	for item: Dictionary in bank.warehouse:
		if item.id!=caliber or bool(item.get("favorite",false)):continue
		var grade:=clampi(int(item.get("rarity",0)),0,Catalog.RAINBOW_AMMO_TIER)
		by_grade[grade].append(item)
	var grade_to_buy:=clampi(int(gun.get("ammo_rarity",0)),0,Catalog.SHOP_AMMO_MAX_QUALITY)
	var remaining:=qty
	for grade in range(Catalog.RAINBOW_AMMO_TIER,-1,-1):
		if requested_grade>=0 and requested_grade!=grade:continue
		if grade<=Catalog.SHOP_AMMO_MAX_QUALITY and (state.count_ammo(caliber,grade)>0 or not by_grade[grade].is_empty()):
			grade_to_buy=maxi(grade_to_buy,grade)
		for item: Dictionary in by_grade[grade]:
			var amount:=mini(remaining,int(item.qty))
			if amount>0:
				result.sources.append({"uid":item.uid,"qty":amount})
				result.from_stock+=amount
				remaining-=amount
			if remaining==0:break
	result.grade=grade_to_buy if requested_grade<0 else requested_grade
	result.purchase=remaining
	if remaining>0:
		if Catalog.ForgeGear.uses_internal_magazine(state.catalog[gun.id]):
			result.message="内置弹药不限量。仓库可选用的强化专弹还有 %d 发。"%int(result.from_stock)
			return result
		if requested_grade==Catalog.RAINBOW_AMMO_TIER:
			result.message="虹彩弹药仅可取仓，库存可取 %d 发。"%int(result.from_stock)
			return result
		var offer_id:=ExpeditionState.ammo_offer_id(caliber,result.grade)
		var offer: Dictionary=bank.shop_offers().get(offer_id,{})
		if offer.is_empty():result.message="缺少对应口径的商店库存。";return result
		result.credits=ExpeditionState.ammo_supply_price(offer,remaining)
	if result.credits>bank.credits:result.message="金币不足。";return result
	result.ok=true
	return result

static func supply(state: SurvivalState, bank: ExpeditionState, slot: String, uid: String, qty: int, requested_grade:int=-1) -> Dictionary:
	var result:=quote(state,bank,slot,uid,qty,requested_grade)
	if not result.ok:return result
	var probe:=SurvivalState.new()
	probe.deserialize(state.serialize())
	bank._reserve_warehouse_uids(probe)
	var stock_by_uid: Dictionary={}
	for item: Dictionary in bank.warehouse:stock_by_uid[item.uid]=item
	var portions: Array=[]
	for source: Dictionary in result.sources:
		var entry: Dictionary=stock_by_uid[source.uid].duplicate(true)
		entry.erase("uid")
		entry.qty=source.qty
		portions.append(entry)
	if result.purchase>0:portions.append({"id":result.caliber,"qty":result.purchase,"rarity":result.grade})
	# Admit the highest grade to the magazine first, including when all cells are full.
	portions.sort_custom(func(a: Dictionary,b: Dictionary):return int(a.get("rarity",0))>int(b.get("rarity",0)))
	var gun:=probe.get_item(uid)
	var maximum:=probe.magazine_capacity(gun)
	for portion: Dictionary in portions:
		var grade:=int(portion.get("rarity",0))
		var loaded:=int(gun.get("ammo",0))
		if bool(gun.get("forge_internal_ammo",false)):loaded=0
		if loaded==0 or grade==int(gun.get("ammo_rarity",0)):
			var rounds:=mini(maximum-loaded,int(portion.qty))
			gun.ammo=loaded+rounds
			gun.ammo_rarity=grade
			if rounds>0:gun.erase("forge_internal_ammo")
			portion.qty-=rounds
		if int(portion.qty)>0 and not probe.insert_entry(portion,true):
			result.ok=false;result.message="随身空间不足，请减少数量。";return result
	if probe._chosen_ammo_tier(gun,probe.inventory)>=int(gun.get("ammo_rarity",0)):
		probe.reload_weapon(uid)
	for source: Dictionary in result.sources:
		stock_by_uid[source.uid].qty-=int(source.qty)
	bank.warehouse=bank.warehouse.filter(func(entry: Dictionary):return int(entry.qty)>0)
	state._commit(probe.inventory.duplicate(true),probe.equipped,true)
	state._next_uid=probe._next_uid
	bank.credits-=int(result.credits)
	bank.revision+=1
	result.message="仓库取用 %d 发，补购 %d 发。"%[result.from_stock,result.purchase]
	return result
