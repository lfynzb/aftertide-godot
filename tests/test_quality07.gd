extends SceneTree

const State=preload("res://scripts/survival.gd")
const Expedition=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0

func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)

func empty_state()->SurvivalState:
	var state=State.new();state.reset();state.auto_organize=false;state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state

func add(state:SurvivalState,id:String,quantity:int=1,tier:int=0)->Dictionary:
	check(state.add_item(id,quantity,tier),"fixture insertion "+id)
	return state.inventory.back()

func equip(state:SurvivalState,id:String,slot:String="weapon")->Dictionary:
	var gun:Dictionary=add(state,id)
	state.equip_weapon(gun.uid,slot)
	return gun

func stash(expedition:ExpeditionState,state:SurvivalState,id:String,quantity:int,tier:int=0,favorite:bool=false)->Dictionary:
	var entry:Dictionary=state._entry(id,quantity,tier)
	entry.favorite=favorite
	expedition.warehouse.append(entry)
	return entry

func warehouse_count(expedition:ExpeditionState,id:String,tier:int=-1)->int:
	var count:int=0
	for entry in expedition.warehouse:
		if entry.id==id and (tier<0 or int(entry.rarity)==tier):count+=int(entry.qty)
	return count

func total_rounds(state:SurvivalState,expedition:ExpeditionState)->int:
	var count:int=0
	for entry in state.inventory+expedition.warehouse:
		if state.catalog[entry.id].kind=="ammo":count+=int(entry.qty)
		elif state.catalog[entry.id].kind=="gun":count+=int(entry.get("ammo",0))
	return count

func unique_uids(state:SurvivalState,expedition:ExpeditionState)->bool:
	var seen:Dictionary={}
	for entry in state.inventory+expedition.warehouse:
		if seen.has(str(entry.uid)):return false
		seen[str(entry.uid)]=true
	return true

func _initialize():
	favorite_locks()
	stack_metadata_and_preview()
	restock_two_guns()
	restock_partial_and_grade()
	print("%s: %d quality 0.7 checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(0 if failures==0 else 1)

func favorite_locks():
	var state:SurvivalState=empty_state();var expedition:ExpeditionState=Expedition.new()
	var gun:Dictionary=add(state,"glock17",1,5)
	check(not gun.favorite,"new entries default unlocked")
	var revision:int=expedition.revision
	check(expedition.toggle_favorite(state,gun.uid).begins_with("已收藏") and gun.favorite and expedition.revision>revision,"favorite toggle applies to carried item and invalidates cache")
	var snapshot:Dictionary=state.serialize()
	check(state.drop_item(gun.uid).contains("锁定") and state.serialize()==snapshot,"locked item cannot be dropped")
	var coins:int=expedition.credits
	check(expedition.sell_items(state,[gun.uid]).begins_with("没有可出售") and state.get_item(gun.uid)==gun and expedition.credits==coins,"explicit sale also refuses favorite")
	var loose:Dictionary=add(state,"knife")
	expedition.store_all(state)
	check(not state.get_item(gun.uid).is_empty() and state.get_item(loose.uid).is_empty(),"one-click store skips favorite while moving ordinary item")
	state.equip_weapon(gun.uid,"weapon")
	check(state.get_active_weapon().uid==gun.uid,"favorite weapon remains equippable")
	state.unequip("weapon")
	check(expedition.store(state,gun.uid).begins_with("已入库") and state.get_item(gun.uid).is_empty(),"favorite can be individually stored")
	check(expedition._find(state,gun.uid).favorite,"warehouse preserves favorite")
	var saved:Dictionary=expedition.serialize();var restored:ExpeditionState=Expedition.new();restored.deserialize(saved)
	check(restored._find(state,gun.uid).favorite,"warehouse favorite survives serialization")
	check(expedition.retrieve(state,gun.uid).begins_with("已取回") and state.get_item(gun.uid).favorite,"individual retrieve preserves favorite and UID")
	var carried:SurvivalState=State.new();carried.deserialize(state.serialize())
	check(carried.get_item(gun.uid).favorite,"carried favorite survives serialization")
	expedition.toggle_favorite(state,gun.uid)
	check(not state.get_item(gun.uid).favorite and expedition.sell_items(state,[gun.uid,gun.uid]).begins_with("已出售所选 1"),"unlock permits one sale despite duplicate selection")
	var supply:Dictionary=stash(expedition,state,"bandage",3)
	check(expedition.toggle_favorite(state,supply.uid).begins_with("已收藏") and supply.favorite,"toggle can find warehouse UID")
	coins=expedition.credits
	expedition.sell_items(state,[supply.uid])
	check(warehouse_count(expedition,"bandage")==3 and expedition.credits==coins,"warehouse favorite cannot be sold")
	expedition.retrieve(state,supply.uid);state.health=40
	state.use_item(supply.uid)
	check(state.health==62 and state.get_item(supply.uid).qty==2 and state.get_item(supply.uid).favorite,"favorite consumable can still be used")
	var unknown_revision:int=expedition.revision
	check(expedition.toggle_favorite(state,"absent").begins_with("未找到") and expedition.revision==unknown_revision,"missing favorite target does not invalidate or create item")
	var modifier_state:SurvivalState=empty_state();var weapon:Dictionary=add(modifier_state,"glock17",1,5)
	modifier_state.equip_weapon(weapon.uid,"weapon")
	var attachment:Dictionary=add(modifier_state,"red_dot",1,2);attachment.favorite=true
	modifier_state.install_attachment(weapon.uid,attachment.uid)
	var plugin:Dictionary=add(modifier_state,"plugin_damage",1,3);plugin.favorite=true
	modifier_state.install_plugin(weapon.uid,plugin.uid)
	var copy:SurvivalState=State.new();copy.deserialize(modifier_state.serialize())
	copy.remove_mod(weapon.uid,"optic");copy.remove_mod(weapon.uid,"plugin_damage")
	var locked_parts:int=0
	for entry in copy.inventory:
		if entry.id in ["red_dot","plugin_damage"] and bool(entry.get("favorite",false)):locked_parts+=1
	check(locked_parts==2,"installed favorite attachment and chip preserve lock through save and removal")

func stack_metadata_and_preview():
	var state:SurvivalState=empty_state()
	var locked:Dictionary=add(state,"ammo_9mm",10,2);locked.favorite=true
	add(state,"ammo_9mm",7,2)
	check(state.inventory.size()==2 and locked.qty==10,"ordinary acquisition never merges into favorite stack")
	var incoming:Dictionary=state._entry("ammo_9mm",5,2);incoming.favorite=true
	check(state.insert_entry(incoming,true) and locked.qty==15 and state.inventory.size()==2,"compatible favorite fragment may merge without changing its lock")
	var provenance:Dictionary=state._entry("ammo_9mm",3,2);provenance.raid_found=47
	check(state.insert_entry(provenance,true) and state.inventory.size()==3,"different raid provenance stays in separate stack")
	var full:SurvivalState=empty_state();add(full,"plugin_grid",29)
	var before:Dictionary=full.serialize()
	var started:int=Time.get_ticks_usec()
	var possible:int=full.max_insertable_quantity({"id":"ammo_9mm","qty":240,"rarity":0})
	print("CAPACITY_PREVIEW_240_US ",Time.get_ticks_usec()-started)
	check(possible==60 and full.serialize()==before,"240-round partial preview returns one stack without mutating UID or layout")
	check(full.insert_entry({"id":"ammo_9mm","qty":possible,"rarity":0}),"predicted partial pickup succeeds once")
	check(full.max_insertable_quantity({"id":"ammo_9mm","qty":240,"rarity":0})==0,"full bag independent pickup has zero capacity")
	full.remove_item("ammo_9mm",5);before=full.serialize()
	check(full.max_insertable_quantity({"id":"ammo_9mm","qty":240,"rarity":0},true)==5 and full.serialize()==before,"merge preview sees exact partial-stack space and remains read-only")
	var ammo:Dictionary=full.inventory.back();ammo.favorite=true
	check(full.max_insertable_quantity({"id":"ammo_9mm","qty":240,"rarity":0},true)==0,"preview cannot fill a differently locked partial stack")
	check(full.max_insertable_quantity({"id":"ammo_9mm","qty":240,"rarity":0,"favorite":true},true)==5,"same-lock preview may fill partial stack")
	check(full.max_insertable_quantity({"id":"absent","qty":100})==0 and full.max_insertable_quantity({"id":"ammo_9mm","qty":0})==0,"invalid and empty capacity requests return zero")

func restock_two_guns():
	var state:SurvivalState=empty_state();var expedition:ExpeditionState=Expedition.new()
	var pistol:Dictionary=equip(state,"glock17")
	var smg:Dictionary=equip(state,"mp5","secondary")
	stash(expedition,state,"ammo_9mm",240,2)
	var locked:Dictionary=stash(expedition,state,"ammo_9mm",60,5,true)
	var before:int=total_rounds(state,expedition);var coins:int=expedition.credits
	var result:Dictionary=expedition.restock_ammo(state)
	check(result.full and result.moved_rounds==141 and result.loaded_rounds==47,"two same-caliber guns load 47 and reserve combined 94 rounds")
	check(pistol.ammo==17 and smg.ammo==30 and pistol.ammo_rarity==2 and smg.ammo_rarity==2,"empty automatic guns choose highest unlocked warehouse grade")
	check(state.count_ammo("ammo_9mm",2)==94 and warehouse_count(expedition,"ammo_9mm",2)==99,"two magazine reserve targets aggregate instead of double-counting one stack")
	check(locked.qty==60 and state.count_ammo("ammo_9mm",5)==0,"favorite red warehouse ammo is untouched")
	check(pistol.preferred_ammo_rarity==-1 and smg.preferred_ammo_rarity==-1,"restock does not rewrite automatic preferences")
	check(total_rounds(state,expedition)==before and expedition.credits==coins and unique_uids(state,expedition),"restock conserves rounds, coins and unique IDs")
	var inventory_before:Dictionary=state.serialize();var warehouse_before:Dictionary=expedition.serialize();var revision:int=expedition.revision
	result=expedition.restock_ammo(state)
	check(result.full and result.moved_rounds==0 and result.loaded_rounds==0 and state.serialize()==inventory_before and expedition.serialize()==warehouse_before and expedition.revision==revision,"restock already prepared loadout is idempotent")
	var manual:SurvivalState=empty_state();var base:ExpeditionState=Expedition.new();var gun:Dictionary=equip(manual,"glock17")
	gun.ammo=5;gun.ammo_rarity=0
	stash(base,manual,"ammo_9mm",60,0);stash(base,manual,"ammo_9mm",120,5)
	var marker:Dictionary=add(manual,"knife");manual.move_item(marker.uid,Vector2i(5,2),false)
	before=total_rounds(manual,base);result=base.restock_ammo(manual)
	check(result.full and gun.ammo==17 and gun.ammo_rarity==0 and manual.count_ammo("ammo_9mm",0)==34,"automatic loaded gun stays at its current ammunition grade")
	check(warehouse_count(base,"ammo_9mm",5)==120 and marker.grid_x==5 and marker.grid_y==2,"better-grade stash and manual item placement remain unchanged")
	check(total_rounds(manual,base)==before,"loaded automatic restock conserves all ammunition")
	var other:Dictionary=equip(manual,"m1911","secondary");other.preferred_ammo_rarity=3
	stash(base,manual,"ammo_45",40,3)
	result=base.restock_ammo(manual)
	check(result.full and other.ammo==7 and other.ammo_rarity==3 and manual.count_ammo("ammo_45",3)==14,"different-caliber secondary gets its own selected grade and reserve")

func restock_partial_and_grade():
	var state:SurvivalState=empty_state();var expedition:ExpeditionState=Expedition.new();var gun:Dictionary=equip(state,"glock17")
	gun.preferred_ammo_rarity=4
	stash(expedition,state,"ammo_9mm",100,0);stash(expedition,state,"ammo_9mm",100,5)
	var before:int=total_rounds(state,expedition)
	var result:Dictionary=expedition.restock_ammo(state)
	check(not result.full and result.moved_rounds==0 and result.loaded_rounds==0 and gun.ammo==0,"explicit missing grade never falls back to cheaper or more expensive ammo")
	check(result.missing.size()==1 and result.missing[0].rarity==4 and result.missing[0].missing_magazine==17 and result.missing[0].missing_reserve==34,"partial result reports actual selected-grade deficits")
	check(total_rounds(state,expedition)==before,"missing grade does not consume any other stock")
	stash(expedition,state,"ammo_9mm",7,4);before=total_rounds(state,expedition)
	result=expedition.restock_ammo(state)
	check(not result.full and result.moved_rounds==7 and result.loaded_rounds==7 and gun.ammo==7 and gun.ammo_rarity==4,"insufficient stash can partially fill selected magazine")
	check(total_rounds(state,expedition)==before and warehouse_count(expedition,"ammo_9mm",0)==100 and warehouse_count(expedition,"ammo_9mm",5)==100,"partial fill conserves selected rounds and leaves other grades intact")
	var full:SurvivalState=empty_state();var full_base:ExpeditionState=Expedition.new();var empty_gun:Dictionary=equip(full,"glock17")
	add(full,"plugin_grid",30);stash(full_base,full,"ammo_9mm",60)
	var positions:Array=[]
	for entry in full.inventory:positions.append([entry.uid,entry.grid_x,entry.grid_y])
	before=total_rounds(full,full_base);result=full_base.restock_ammo(full)
	check(not result.full and result.moved_rounds==17 and result.loaded_rounds==17 and empty_gun.ammo==17,"full bag still permits direct loading from stash")
	check(full.count_ammo("ammo_9mm",0)==0 and warehouse_count(full_base,"ammo_9mm")==43 and result.missing[0].missing_reserve==34,"blocked reserve remains in warehouse")
	var after_positions:Array=[]
	for entry in full.inventory:after_positions.append([entry.uid,entry.grid_x,entry.grid_y])
	check(positions==after_positions and before==total_rounds(full,full_base),"full-bag partial restock preserves layout and total rounds")
	var merge:SurvivalState=empty_state();var merge_base:ExpeditionState=Expedition.new();var ready:Dictionary=equip(merge,"glock17")
	ready.ammo=17;ready.ammo_rarity=1
	add(merge,"plugin_grid",29);var partial:Dictionary=add(merge,"ammo_9mm",10,1)
	stash(merge_base,merge,"ammo_9mm",40,1)
	result=merge_base.restock_ammo(merge)
	check(result.full and result.moved_rounds==24 and partial.qty==34 and merge.inventory.size()==31,"full-grid restock merges into compatible partial stack")
	var locked_merge:SurvivalState=empty_state();var locked_base:ExpeditionState=Expedition.new();var locked_gun:Dictionary=equip(locked_merge,"glock17")
	locked_gun.ammo=17;locked_gun.ammo_rarity=2
	add(locked_merge,"plugin_grid",29);var locked_ammo:Dictionary=add(locked_merge,"ammo_9mm",10,2);locked_ammo.favorite=true
	stash(locked_base,locked_merge,"ammo_9mm",40,2)
	result=locked_base.restock_ammo(locked_merge)
	check(not result.full and result.moved_rounds==0 and locked_ammo.qty==10 and warehouse_count(locked_base,"ammo_9mm")==40,"different favorite state prevents hidden merge in full bag")
	var mismatch:SurvivalState=empty_state();var mismatch_base:ExpeditionState=Expedition.new();var odd:Dictionary=equip(mismatch,"glock17")
	odd.ammo=5;odd.ammo_rarity=0;odd.preferred_ammo_rarity=5
	add(mismatch,"plugin_grid",30);stash(mismatch_base,mismatch,"ammo_9mm",100,5)
	var snapshot:Dictionary=mismatch.serialize();var stash_before:Dictionary=mismatch_base.serialize()
	result=mismatch_base.restock_ammo(mismatch)
	check(not result.full and mismatch.serialize()==snapshot and mismatch_base.serialize()==stash_before,"full bag cannot discard old magazine to change grade")
	var recovered:SurvivalState=empty_state();var recovered_base:ExpeditionState=Expedition.new();equip(recovered,"glock17")
	var old_stock:Dictionary=stash(recovered_base,recovered,"ammo_9mm",100);old_stock.uid="item_2000";recovered._next_uid=12
	before=total_rounds(recovered,recovered_base);result=recovered_base.restock_ammo(recovered)
	check(result.full and unique_uids(recovered,recovered_base) and total_rounds(recovered,recovered_base)==before,"legacy warehouse UID reservation prevents duplicate identity during partial transfer")
	var no_gun:SurvivalState=empty_state();var no_gun_base:ExpeditionState=Expedition.new()
	result=no_gun_base.restock_ammo(no_gun)
	check(result.moved_rounds==0 and result.loaded_rounds==0 and result.missing.is_empty(),"melee-only or empty loadout produces a no-op explanation")
