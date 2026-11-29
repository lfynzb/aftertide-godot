extends RefCounted

const Catalog := preload("res://scripts/catalog.gd")
const PLANS := {
	"none": {"name": "不投保", "description": "保留保险箱内的物资。", "cost": 0},
	"coins": {"name": "金币保险", "description": "撤离失败时，按出击前带入估值返还 40% 金币。", "cost": 10},
	"weapons": {"name": "武器保险", "description": "失败时装回出击时的主副武器，保留原配件和芯片，也带回结算时仍装在受保枪上的新配件。", "cost": 10},
	"super": {"name": "超级保险", "description": "失败时装回出击时的武器和穿戴装备，受保武器享有同样的配件保护。背包、弹挂内物资由保险箱保护。", "cost": 20},
}
const PART_MARK := SurvivalState.RAID_INSURANCE_PART
const MOUNT_MARKS := SurvivalState.RAID_INSURANCE_MOUNTS
const WEAPON_SLOTS := ["weapon","secondary"]

static func quote(state: SurvivalState, kind: String) -> Dictionary:
	if not PLANS.has(kind):return {"valid":false, "premium":0, "payout":0, "covered":[]}
	var carried := state.carried_value()
	var covered := []
	var covered_slots := {}
	var slots: Array = state.equipped.keys() if kind=="super" else WEAPON_SLOTS if kind=="weapons" else []
	for slot: String in slots:
		var entry := state.get_equipped(slot)
		if entry.is_empty():continue
		covered.append(entry)
		covered_slots[str(entry.uid)]=slot
	return {"kind":kind, "valid":kind in ["none","coins"] or not covered.is_empty(),
		"premium":_percentage(carried,int(PLANS[kind].cost)),
		"payout":_percentage(carried,40) if kind=="coins" else 0,"covered":covered,"covered_slots":covered_slots}

static func _percentage(amount: int, pct: int) -> int:
	return floori(float(amount)*pct/100.0)

static func open(policy: Dictionary) -> Dictionary:
	if policy.kind=="none":return {}
	var recovered := []
	for item: Dictionary in policy.covered:
		var snapshot := item.duplicate(true)
		snapshot.grid_x=-2;snapshot.grid_y=-2;snapshot.rotated=false
		snapshot.ammo=0
		snapshot.erase(MOUNT_MARKS)
		Catalog.normalize_mounted_attachments(snapshot)
		recovered.append(snapshot)
		var mounts: Dictionary = {}
		for socket in snapshot.attachments:
			mounts[socket]=str(item.uid)+":"+str(socket)
		if not mounts.is_empty():item[MOUNT_MARKS]=mounts
	return {"kind":policy.kind,"premium":policy.premium,"payout":policy.payout,"covered":recovered,"covered_slots":policy.covered_slots.duplicate(),"tracks_mounts":true}

static func restored(raw: Variant) -> Dictionary:
	if not raw is Dictionary:return {}
	var kind := str(raw.get("kind",""))
	if not PLANS.has(kind) or kind=="none":return {}
	var covered := []
	var covered_slots := {}
	var saved_slots: Variant = raw.get("covered_slots",{})
	var ids := {}
	var catalog := Catalog.items()
	var entries: Variant = raw.get("covered",[])
	if entries is Array and kind!="coins":
		for entry in entries:
			if not entry is Dictionary:continue
			var uid := str(entry.get("uid",""))
			var data: Dictionary = catalog.get(str(entry.get("id","")),{})
			if uid.is_empty() or ids.has(uid) or data.is_empty():continue
			if data.kind not in (["gun","melee"] if kind=="weapons" else ["gun","melee","equipment"]):continue
			ids[uid]=true
			var snapshot: Dictionary = entry.duplicate(true)
			Catalog.normalize_mounted_attachments(snapshot)
			covered.append(snapshot)
			if saved_slots is Dictionary and saved_slots.has(uid):
				covered_slots[uid]=str(saved_slots[uid])
	return {"kind":kind,"premium":maxi(0,int(raw.get("premium",0))),
		"payout":maxi(0,int(raw.get("payout",0))) if kind=="coins" else 0,"covered":covered,"covered_slots":covered_slots,
		"tracks_mounts":bool(raw.get("tracks_mounts",false))}

static func failure(state: SurvivalState, contract: Dictionary, warehouse: Array) -> Dictionary:
	var kept: Array = state.secure_items().duplicate(true)
	var recovered: Array = []
	var recovered_by_uid := {}
	var insured_bodies := {}
	var insured_parts := {}
	var legacy_insured_ids := {}
	var insured_chips := {}
	var tracks_mounts := bool(contract.get("tracks_mounts",false))
	var stored := {}
	for entry: Dictionary in warehouse:stored[str(entry.get("uid",""))]=true
	for entry: Dictionary in contract.get("covered",[]):
		var uid := str(entry.uid)
		insured_bodies[uid]=true
		for socket in entry.get("attachments",{}):
			insured_parts[uid+":"+str(socket)]=true
			if not tracks_mounts:legacy_insured_ids[entry.attachments[socket]]=true
		for chip: Dictionary in Catalog.installed_plugins(entry):
			var chip_uid := str(chip.get("uid",""))
			var key := chip_uid if not chip_uid.is_empty() else uid+":chip:"+str(chip.id)
			insured_chips[key]=true
		if not stored.has(uid):
			var returned := entry.duplicate(true)
			recovered.append(returned)
			recovered_by_uid[uid]=returned
	var retained_value := 0
	var extras: Array = []
	for live: Dictionary in state.inventory:
		var returned: Dictionary = recovered_by_uid.get(str(live.uid),{})
		if returned.is_empty():continue
		_recover_fitted_parts(state,live,returned,insured_parts,legacy_insured_ids,extras)
	for index in range(kept.size()-1,-1,-1):
		var item: Dictionary = kept[index]
		if insured_parts.has(str(item.get(PART_MARK,""))) or insured_chips.has(str(item.uid)):
			kept.remove_at(index)
			continue
		var covered_body := insured_bodies.has(str(item.uid))
		for socket in item.get(MOUNT_MARKS,{}).keys():
			if insured_parts.has(str(item[MOUNT_MARKS][socket])):
				SurvivalState.replace_mounted_attachment(item,str(socket),{})
		_reconcile_chips(state,item,covered_body,insured_chips,extras)
		if covered_body:
			# If the gun is already present in storage, preserve the case's loose claims.
			if not recovered_by_uid.has(str(item.uid)):
				for socket in item.get("attachments",{}):
					extras.append(_loose_part(state,SurvivalState.mounted_attachment(item,str(socket))))
			var remaining := int(item.get("ammo",0))
			if remaining>0 and state.catalog[item.id].kind=="gun" and not bool(item.get("forge_internal_ammo",false)):
				var ammo_id := str(state.catalog[item.id].ammo_type)
				while remaining>0:
					var quantity := mini(remaining,int(state.catalog[ammo_id].stack_max))
					extras.append(state._entry(ammo_id,quantity,int(item.get("ammo_rarity",0))))
					remaining-=quantity
			kept.remove_at(index)
		else:
			var info: Dictionary = state.catalog.get(str(item.id),{})
			if info.get("kind","")=="gun" and int(item.get("ammo",0))>int(Catalog.weapon_stats(item).magazine):
				extras.append_array(state.release_magazine_ammo(item))
			retained_value+=Catalog.item_value(item)
	clear_marks(kept)
	clear_marks(recovered)
	for entry: Dictionary in recovered+extras:
		retained_value+=Catalog.item_value(entry)
	return {"kept":kept,"recovered":recovered,"equipped":_recovery_slots(state,recovered,contract.get("covered_slots",{})),"extras":extras,
		"retained_value":retained_value,"payout":int(contract.get("payout",0))}

static func _recover_fitted_parts(state: SurvivalState, live: Dictionary, returned: Dictionary, insured_parts: Dictionary, legacy_insured_ids: Dictionary, extras: Array) -> void:
	for socket in live.get("attachments",{}):
		var part := SurvivalState.mounted_attachment(live,str(socket))
		if part.is_empty():continue
		var mark := str(part.get(PART_MARK,""))
		if insured_parts.has(mark):continue
		# Old saves can lack mount identity. Avoid manufacturing a second copy of an original.
		if mark.is_empty() and legacy_insured_ids.has(part.id):continue
		if not returned.get("attachments",{}).has(socket) and Catalog.compatible_attachment(returned,str(part.id)):
			SurvivalState.replace_mounted_attachment(returned,str(socket),part)
		else:
			extras.append(_loose_part(state,part))

static func _loose_part(state: SurvivalState, part: Dictionary) -> Dictionary:
	var loose := state._entry(str(part.id),1,int(part.rarity))
	loose.favorite=bool(part.get("favorite",false))
	return loose

static func _recovery_slots(state: SurvivalState, items: Array, covered_slots: Dictionary) -> Dictionary:
	var equipped := {}
	var unmapped_weapons: Array[String] = []
	for item: Dictionary in items:
		var uid := str(item.uid)
		var slot := str(state.catalog[item.id].get("slot",""))
		if slot=="weapon":
			var original := str(covered_slots.get(uid,""))
			if original in WEAPON_SLOTS and not equipped.has(original):
				equipped[original]=uid
			else:
				unmapped_weapons.append(uid)
		elif state.equipped.has(slot) and not equipped.has(slot):
			equipped[slot]=uid
	if unmapped_weapons.size()==1:
		# Legacy policies omitted slots. A lone weapon still worn can identify its slot.
		var current := str(state.equipped.find_key(unmapped_weapons[0]))
		if current in WEAPON_SLOTS and not equipped.has(current):
			equipped[current]=unmapped_weapons.pop_front()
	# Legacy policies stored primary before secondary when both were covered.
	for slot: String in WEAPON_SLOTS:
		if not equipped.has(slot) and not unmapped_weapons.is_empty():
			equipped[slot]=unmapped_weapons.pop_front()
	return equipped

static func _reconcile_chips(state: SurvivalState, item: Dictionary, covered_body: bool, insured_chips: Dictionary, extras: Array) -> void:
	if item.get("plugins",[]).is_empty():return
	var chips := Catalog.installed_plugins(item)
	for index in range(chips.size()-1,-1,-1):
		var chip: Dictionary = chips[index]
		var uid := str(chip.get("uid",""))
		var key := uid if not uid.is_empty() else str(item.uid)+":chip:"+str(chip.id)
		var insured := insured_chips.has(key)
		if not covered_body and not insured:continue
		if covered_body and not insured:
			if uid.is_empty():chip.uid=state._entry(str(chip.id),1,int(chip.rarity)).uid
			chip.grid_x=-2;chip.grid_y=-2;chip.rotated=false
			extras.append(chip)
		item.plugins.remove_at(index)
		item.get("plugin_rarities",{}).erase(chip.id)
		item.get("plugin_favorites",{}).erase(chip.id)
		chips.remove_at(index)
	item.plugin_instances=chips

static func clear_marks(entries: Array) -> void:
	for entry: Dictionary in entries:
		entry.erase(PART_MARK)
		entry.erase(MOUNT_MARKS)
