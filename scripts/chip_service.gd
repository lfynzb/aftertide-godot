extends RefCounted
## Base-only atomic modification. Warehouse chips never need a temporary bag slot.
static func candidate_fits(state: SurvivalState, target: Dictionary, chip: Dictionary, slot_index: int = -1) -> bool:
	if chip.is_empty() or int(chip.get("qty", 0)) <= 0 or not GameCatalog.plugin_compatible(target, str(chip.get("id", "")), chip):
		return false
	var plugins: Array = target.get("plugins", [])
	var duplicate := plugins.find(chip.id)
	if duplicate >= 0 and duplicate != slot_index:
		return false
	if slot_index >= 0 and slot_index < plugins.size():
		return true
	return plugins.size() < state.plugin_capacity(target)

static func _detach_chip(target: Dictionary, index: int, state: SurvivalState, bank: ExpeditionState) -> Dictionary:
	var chip: Dictionary = target.plugin_instances[index].duplicate(true)
	target.plugins.remove_at(index)
	target.plugin_instances.remove_at(index)
	target.get("plugin_rarities", {}).erase(chip.id)
	target.get("plugin_favorites", {}).erase(chip.id)
	chip.grid_x = -2
	chip.grid_y = -2
	if str(chip.get("uid", "")).is_empty():
		bank._reserve_warehouse_uids(state)
		chip.uid = state._entry(chip.id, 1, int(chip.get("rarity", 0))).uid
	return chip

static func change(game:Node,gun_uid:String,chip_uid:String="",remove_index:int=-1,replace_index:int=-1,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false)->Dictionary:
	if game.in_raid or not game.session_started or game.game_mode!="extraction" or (game.world.zone_id!="base" and not game.tutorial_active()):return {"ok":false,"message":"芯片仅可在避难所装卸；行动中的配装已锁定。"}
	var state:SurvivalState=game.state;var bank=game.expedition
	var before:Dictionary=state.serialize();var economy:Dictionary=bank.serialize()
	var carried:Array=state.inventory.duplicate(true);var stored:Array=bank.warehouse.duplicate(true)
	var target:Dictionary=state._item_in(carried,gun_uid);var carried_target:bool=not target.is_empty()
	if target.is_empty():target=state._item_in(stored,gun_uid)
	if target.is_empty() or not GameCatalog.enhancement_eligible(target):return {"ok":false,"message":"请选择可安装芯片的武器或装具。"}
	target.plugin_instances=GameCatalog.installed_plugins(target)
	for key in ["plugin_rarities", "plugin_favorites"]:
		if not target.get(key) is Dictionary:
			target[key] = {}
	var message:String=""
	var removed: Dictionary = {}
	if remove_index>=0:
		if remove_index>=target.plugins.size():return {"ok":false,"message":"该插槽为空。"}
		removed = _detach_chip(target, remove_index, state, bank)
		if cell.x < 0:
			stored.append(removed)
		message="已拆下芯片并放入背包。" if cell.x >= 0 else "已拆下芯片并放入分类仓库。"
	else:
		var chip:Dictionary=state._item_in(carried,chip_uid);var source:Array=carried
		if chip.is_empty():chip=state._item_in(stored,chip_uid);source=stored
		if not candidate_fits(state, target, chip, replace_index):
			return {"ok":false,"message":"该芯片不可安装，请检查兼容性、剩余槽位和同类芯片。"}
		var replacing: bool = replace_index >= 0 and replace_index < target.plugins.size()
		if replacing:
			stored.append(_detach_chip(target, replace_index, state, bank))
		var instance:Dictionary=chip.duplicate(true);instance.qty=1;instance.grid_x=-1;instance.grid_y=-1
		if int(chip.qty)>1:bank._reserve_warehouse_uids(state);instance.uid=state._entry(chip.id,1,int(chip.get("rarity",0))).uid
		chip.qty-=1
		if chip.qty<=0:source.erase(chip)
		var index: int = replace_index if replacing else target.plugins.size()
		target.plugins.insert(index, instance.id)
		target.plugin_instances.insert(index, instance)
		target.plugin_rarities[instance.id]=int(instance.get("rarity",0));target.plugin_favorites[instance.id]=bool(instance.get("favorite",false))
		message=("已更换：" if replacing else "已安装：")+str(state.catalog[instance.id].name)
	if carried_target and not state._normalize_magazine_plan(target,carried):state._next_uid=int(before.next_uid);return {"ok":false,"message":"背包无法收回多余弹药，操作已取消。"}
	if not carried_target and state.catalog[target.id].get("kind","")=="gun":
		if int(target.get("ammo",0))>int(GameCatalog.weapon_stats(target).magazine):
			bank._reserve_warehouse_uids(state)
			stored.append_array(state.release_magazine_ammo(target))
	if not state._layout_effect_change(carried):state._next_uid=int(before.next_uid);return {"ok":false,"message":"储存格子不足，无法安全拆卸；物品保持不变。"}
	if cell.x >= 0 and not removed.is_empty() and not state.place_module_on_plan(removed,carried,cell,rotated):
		state._next_uid = int(before.next_uid)
		return {"ok":false,"message":"指定背包格放不下，芯片仍在原槽。"}
	state._commit(carried,{},true);bank._commit_warehouse(stored);bank.revision+=1
	var result:Dictionary=game._finish_skin_transaction({"ok":true,"message":message,"uid":str(removed.get("uid",""))},before,economy)
	game.hud.rebuild_current_panel()
	return result
