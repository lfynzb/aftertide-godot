extends SceneTree
const State=preload("res://scripts/survival.gd")
const Expedition=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0

func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("FAIL: "+label)

func empty_state():
	var state=State.new();state.reset()
	state.inventory.clear()
	state.equipped={"weapon":"","secondary":"","helmet":"","vest":"","backpack":""}
	return state

func entry(state,id:String)->Dictionary:
	for item in state.inventory:
		if item.id==id:return item
	return {}

func deposit(expedition,state,id:String,qty:int):
	var remaining:int=qty
	while remaining>0:
		var amount:int=mini(remaining,int(state.catalog[id].stack_max))
		expedition.warehouse.append(state._entry(id,amount,0))
		remaining-=amount

func _initialize():
	test_weight_and_slots()
	test_base_and_enhancement()
	print("%s: %d expedition / weight / dual-weapon checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(1 if failures else 0)

func test_weight_and_slots():
	var state=empty_state()
	state.catalog=state.catalog.duplicate(true)
	state.catalog.stone.weight=1.0
	check(state.add_item("stone",18),"capacity-level pickup fits grid")
	check(is_equal_approx(state.weight(),18) and state.encumbrance_multiplier()==1,"capacity has full movement speed")
	check(state.add_item("stone",9),"overweight pickup allowed when grid fits")
	check(is_equal_approx(state.encumbrance_multiplier(),0.5),"1.5 capacity reduces movement to half")
	check(state.add_item("stone",9) and state.encumbrance_multiplier()==0 and state.move_speed()==0,"twice capacity makes player immobile")
	check(state.add_item("stone",100),"extreme overweight still does not reject grid-fitting pickup")
	state.add_item("light_pack")
	check(state.use_item(entry(state,"light_pack").uid).begins_with("已装备"),"overweight can equip backpack")
	check(is_equal_approx(state.raw_weight(),136.5) and is_equal_approx(state.weight(),136*0.9+0.5),"equipped backpack full mass; contents get ten percent reduction")
	state.add_item("m1911")
	var gun:Dictionary=entry(state,"m1911")
	state.equip_weapon(gun.uid,"secondary")
	check(is_equal_approx(state.weight(),136*0.9+0.5+1.1),"equipped weapon has full mass rather than backpack discount")
	check(state.unequip("backpack").begins_with("已卸下"),"overweight does not prevent unequip if grid fits")
	check(state.weight_reduction()==0 and state.raw_weight()==state.weight(),"no equipped backpack means no mass discount")
	var state2=State.new();state2.reset()
	var primary:String=state2.get_equipped("weapon").uid
	state2.add_item("glock17",1,1)
	var secondary:String=entry(state2,"glock17").uid
	check(state2.equip_weapon(secondary,"secondary").begins_with("已装备"),"secondary weapon can be equipped")
	check(state2.get_equipped("weapon").uid==primary and state2.get_equipped("secondary").uid==secondary,"equipping secondary leaves primary equipped")
	check(state2.get_item(primary).grid_x==-1 and state2.get_item(secondary).grid_x==-1,"both weapons live outside inventory grid")
	check(state2.get_active_weapon().uid==secondary and state2.weapon_stats().kind=="gun","equipped secondary becomes active")
	state2.select_weapon("weapon")
	check(state2.get_active_weapon().uid==primary and state2.weapon_stats().kind=="melee","slot selection changes actual weapon stats")
	state2.use_item(secondary)
	check(state2.active_weapon_slot=="secondary" and state2.get_equipped("weapon").uid==primary,"using equipped other weapon selects it without duplicate equip")
	check(state2.extract_entry(primary).is_empty() and state2.extract_entry(secondary).is_empty(),"both equipped weapon slots protected from storage extraction")
	state2.equip_weapon(primary,"secondary")
	check(state2.get_equipped("secondary").uid==primary and state2.get_equipped("weapon").uid==secondary,"explicit slot transfer swaps two weapons atomically")
	var restored=State.new();restored.deserialize(state2.serialize())
	check(restored.get_equipped("secondary").uid==primary and restored.active_weapon_slot=="secondary","dual weapons and active selection survive save")
	var full=empty_state();full.add_item("tech_core",30)
	var old:Dictionary=full.serialize()
	check(not full.add_item("water") and full.serialize()==old,"removing weight gates retains atomic grid-space restriction")

func test_base_and_enhancement():
	var state=State.new();state.reset()
	var expedition=Expedition.new();expedition.reset(state)
	check(expedition.credits==300000 and expedition.stations.stash and expedition.stations.radio,"new expedition grants 300000 and free stash radio")
	check(expedition.warehouse.size()>0 and expedition.material_count(state,"wood")==0 and expedition.material_count(state,"ammo_9mm")==60,"new base starts with physical pistol supplies and no material hoard")
	var primary:String=state.get_equipped("weapon").uid
	var initial:Dictionary=state.serialize()
	check(expedition.store(state,primary).begins_with("已装备") and state.serialize()==initial,"cannot store equipped weapon")
	state.add_item("boat_key")
	var quest:String=entry(state,"boat_key").uid
	check(expedition.store(state,quest).begins_with("已装备"),"cannot store quest item")
	state.add_item("glock17",1,2)
	var gun:Dictionary=entry(state,"glock17")
	var uid:String=gun.uid
	gun.ammo=13;gun.attachments={"muzzle":"suppressor"};gun.plugins=["plugin_damage"]
	check(expedition.store(state,uid).begins_with("已入库") and state.get_item(uid).is_empty(),"warehouse stores complete weapon instance")
	check(expedition.retrieve(state,uid).begins_with("已取回") and state.get_item(uid).ammo==13 and state.get_item(uid).plugins==["plugin_damage"],"warehouse retrieval preserves gun instance data")
	gun=state.get_item(uid)
	state.equip_weapon(uid,"secondary")
	var current:Dictionary=expedition.serialize()
	check(expedition.upgrade_item(state,uid).begins_with("请先建造") and expedition.serialize()==current,"enhancement requires appropriate station without charging")
	expedition.credits=0
	current=expedition.serialize()
	check(expedition.build_station(state,"weapon_bench").begins_with("建造所需") and expedition.serialize()==current,"station payment fails atomically")
	expedition.credits=300000
	var before_credit:int=expedition.credits
	var wood_before:int=expedition.material_count(state,"wood")
	check(expedition.build_station(state,"weapon_bench").begins_with("已建成"),"weapon station builds using banked coins")
	check(expedition.credits==before_credit-int(expedition.station_defs().weapon_bench.cost.credits) and expedition.material_count(state,"wood")==wood_before,"station coin cost deducted once without consuming materials")
	before_credit=expedition.credits
	expedition.build_station(state,"weapon_bench")
	check(expedition.credits==before_credit,"already built station cannot charge twice")
	expedition.credits=50000000
	deposit(expedition,state,"scrap",300);deposit(expedition,state,"electronics",150);deposit(expedition,state,"cloth",200)
	var bag:Dictionary=state.get_equipped("backpack")
	var bag_uid:String=bag.uid
	check(expedition.upgrade_item(state,bag_uid).begins_with("请先建造"),"weapon station cannot enhance armor gear")
	var grid_before:Vector2i=Vector2i(gun.grid_x,gun.grid_y)
	for level in range(int(gun.upgrade)+1,51):
		var cost:Dictionary=expedition.cost_preview(state,uid)
		before_credit=expedition.credits
		var result:String=expedition.upgrade_item(state,uid)
		check(result.begins_with("强化成功") and int(gun.upgrade)==level and expedition.credits==before_credit-int(cost.credits),"enhancement +%d succeeds and pays advertised cost"%level)
		if level%10==0:check(gun.affixes.size()==int(level/10),"+%d unlocks correct affix count"%level)
	check(gun.affixes.size()==5 and gun.plugins==["plugin_damage"],"five enhancement affixes remain independent of rarity plugins")
	check(Vector2i(gun.grid_x,gun.grid_y)==grid_before,"enhancement does not rearrange inventory")
	current=expedition.serialize();initial=state.serialize()
	check(not expedition.cost_preview(state,uid).max and expedition.cost_preview(state,uid).next_level==51 and expedition.cost_preview(state,uid).success_rate<1.0 and expedition.serialize()==current and state.serialize()==initial,"+50 now quotes risky +51 without mutating either state")
	state.equip_weapon(uid,"secondary")
	check(state.weapon_stats().damage>31,"enhancement and plugin actually increase active weapon damage")
	check(expedition.reroll_affix(state,uid,0).begins_with("需要精密"),"reroll requires recycler and matching station")
	expedition.build_station(state,"recycler")
	var affixes:Array=gun.affixes.duplicate(true)
	var reroll:Dictionary=expedition.reroll_cost_preview(state,uid,0)
	before_credit=expedition.credits
	check(expedition.reroll_affix(state,uid,0).contains("洗练完成") and gun.affixes[0]!=affixes[0],"group wash changes unlocked affixes")
	check(gun.affixes!=affixes and gun.affixes.size()==affixes.size() and expedition.credits==before_credit-int(reroll.credits),"group wash preserves count and pays advertised price")
	expedition.build_station(state,"armor_bench")
	var before_layout:Array=[]
	for item in state.inventory:before_layout.append([item.uid,item.grid_x,item.grid_y,item.rotated])
	check(expedition.expand_backpack(state,bag_uid).begins_with("扩容完成") and state.grid_size()==Vector2i(8,7),"first expansion adds one row")
	check(expedition.expand_backpack(state,bag_uid).begins_with("扩容完成") and state.grid_size()==Vector2i(8,8),"second expansion adds one row")
	check(expedition.expand_backpack(state,bag_uid).begins_with("请选择") and state.grid_size()==Vector2i(8,8),"expansion caps at two rows")
	check(is_equal_approx(state.weight_reduction(),0.15),"two bag expansions improve content discount by five points")
	for record in before_layout:
		var item:Dictionary=state.get_item(record[0])
		if not item.is_empty():check([item.uid,item.grid_x,item.grid_y,item.rotated]==record,"backpack expansion preserves every existing item position")
	var old_capacity:float=state.capacity()
	check(expedition.upgrade_item(state,bag_uid).begins_with("强化成功") and state.capacity()>old_capacity,"bag enhancement increases real capacity")
	var jacket:Dictionary=state.get_equipped("vest")
	var old_armor:float=state.armor()
	expedition.upgrade_item(state,jacket.uid)
	check(state.armor()>old_armor,"armor enhancement increases real damage resistance")
	jacket.upgrade=20;jacket.erase("progression_version");jacket.affixes=[{"id":"guardian","value":0.05},{"id":"mobility","value":0.06},{"id":"recovery","value":0.15},{"id":"hauler","value":3.0},{"id":"compression","value":0.06}]
	Catalog.normalize_enhancement(jacket)
	check(state.equipped_bonus("speed_add")>=0.06 and state.equipped_bonus("recovery_add")>=0.15 and state.equipped_bonus("capacity_add")>=3,"equipped affixes contribute movement recovery and carry stats")
	state.select_weapon("weapon");state.unequip("secondary")
	expedition.store(state,uid)
	var stored:Dictionary=expedition._find(state,uid)
	check(stored.upgrade==50 and stored.affixes.size()==5 and stored.ammo==13,"enhanced weapon retains all data when stored")
	var restored=Expedition.new();restored.deserialize(expedition.serialize())
	var restored_state=State.new();restored_state.deserialize(state.serialize())
	check(restored._find(restored_state,uid).upgrade==50 and restored._find(restored_state,uid).affixes==stored.affixes,"warehouse save roundtrip preserves +50 and rolled affixes")
	check(restored_state.get_equipped("backpack").bag_expansions==2 and restored_state.get_equipped("vest").affixes.size()==5,"survivor save roundtrip preserves expanded and enhanced equipped gear")
	var bound:Dictionary=state._entry("crowbar",1,0);bound.bound=true
	state.insert_entry(bound)
	before_credit=expedition.credits
	expedition.sell_items(state,[bound.uid,primary,quest])
	check(expedition.credits==before_credit and state.get_item(bound.uid).is_empty() and state.get_item(quest).is_empty() and not state.get_item(primary).is_empty() and expedition.sale_value(bound)==0,"bound and quest objects sell for zero; equipped weapon remains protected")
	var sale:int=expedition.sale_value(stored)
	var unsold_count:int=expedition.warehouse.size()
	expedition.sell_items(state,[uid,uid])
	check(expedition.credits==before_credit+sale and expedition.warehouse.size()==unsold_count-1,"selected-only sale deduplicates IDs and leaves other inventory alone")
	expedition.build_station(state,"med_bench");expedition.build_station(state,"construction_bench")
	var qty:int=expedition.material_count(state,"medkit")
	check(expedition.craft_base(state,"medkit").contains("成品已入仓") and expedition.material_count(state,"medkit")==qty+1,"medical station produces actual first aid kit into warehouse")
	qty=expedition.material_count(state,"repair_kit")
	check(expedition.craft_base(state,"repair_kit").contains("成品已入仓") and expedition.material_count(state,"repair_kit")==qty+1,"construction station produces actual repair kit")
	qty=expedition.material_count(state,"ammo_9mm")
	check(expedition.craft_base(state,"ammo_9mm").contains("成品已入仓") and expedition.material_count(state,"ammo_9mm")==qty+30,"weapon station produces ammo")
	check(expedition.craft_base(state,"expedition_pack").contains("成品已入仓"),"armor station crafts advanced bag")
	var blank=Expedition.new();blank.warehouse=[];blank.credits=0
	check(blank.retrieve(state,"missing").begins_with("仓库中没有") and blank.sell_items(state,[]).begins_with("没有可出售"),"empty warehouse and empty selection behave safely")
	var credits_before:int=blank.credits
	check(blank.craft_base(state,"medkit").begins_with("请先建造") and blank.credits==credits_before,"unbuilt facility recipe never charges")
