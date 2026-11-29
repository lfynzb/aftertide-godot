extends SceneTree

const State = preload("res://scripts/survival.gd")
const Catalog = preload("res://scripts/catalog.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+label)

func empty_state() -> SurvivalState:
	var state: SurvivalState = State.new()
	state.reset();state.auto_organize=false;state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state

func add(state: SurvivalState,id: String,qty: int = 1,tier: int = 0) -> Dictionary:
	if not state.add_item(id,qty,tier):
		check(false,"fixture fits: "+id)
		return {}
	return state.inventory.back()

func _initialize() -> void:
	catalogue_and_values()
	ammunition()
	rig_and_loadout()
	buffs_and_needs()
	print("%s: %d loadout 0.5 checks" % ["PASS" if failures==0 else "FAIL",checks])
	quit(0 if failures==0 else 1)

func catalogue_and_values() -> void:
	var items: Dictionary = Catalog.items()
	check(Catalog.RARITY_NAMES.size()==7 and Catalog.RARITY_COLORS.size()==7,"seven shared equipment quality labels and colors; ammo uses first six")
	check(items.glock17.size==[2,1] and items.m1911.size==[2,1],"pistols occupy two horizontal cells")
	check(items.mp5.size==[3,2],"short gun occupies six cells")
	for id in ["akm","m4a1","remington870","sks","mosin"]:check(items[id].size==[4,2],"long gun occupies eight: "+id)
	var definitions: Dictionary = Catalog.collectible_defs()
	var areas: Dictionary = {}
	for tier in range(6):areas[tier]={}
	for id in definitions:
		var item: Dictionary=definitions[id]
		if int(item.rarity)==6:
			check(Catalog.quality_tier({"id":id,"rarity":item.rarity})==6 and Catalog.item_value({"id":id,"qty":1})==int(item.value) and int(item.value)>0,"rainbow collectible preserves catalogue quality and value: "+id)
			continue
		var area: int=int(item.size[0])*int(item.size[1])
		areas[int(item.rarity)][area]=true
		check(items[id].size==item.size and items[id].stack_max==1,"collectible preserves shape and unique stack: "+id)
		var entry: Dictionary={"id":id,"rarity":item.rarity,"qty":1}
		check(Catalog.item_value(entry)==int(item.value),"catalogue value agrees with physical instance: "+id)
	for tier in range(6):
		for area in [1,2,3,4,6,8,9,12]:check(areas[tier].has(area),"quality %d has %d-cell collectible"%[tier,area])
		check(Catalog.item_value({"id":"glock17","rarity":tier})==int([600,1200,2625,6000,15000,37500][tier]),"gun tier price %d"%tier)
		check(Catalog.item_value({"id":"ammo_9mm","rarity":tier,"qty":17})==17*int([2,6,18,50,140,400][tier]),"per-round price %d"%tier)
		check(Catalog.ammo_stats(tier).damage_mult>=1.0,"ammo damage multiplier supported")
		if tier>0:
			check(Catalog.ammo_stats(tier).penetration>Catalog.ammo_stats(tier-1).penetration,"penetration grows with tier")
			check(Catalog.item_value({"id":"vest","rarity":tier})>Catalog.item_value({"id":"vest","rarity":tier-1}),"armor values monotonic")
	var gun: Dictionary={"id":"m4a1","rarity":2,"qty":1}
	var bare: int=Catalog.item_value(gun)
	gun.attachments={"optic":"red_dot"};gun.attachment_rarities={"optic":3}
	check(Catalog.item_value(gun)==bare+Catalog.item_value({"id":"red_dot","rarity":3}),"installed attachment retains quality value")
	gun.ammo=10;gun.ammo_rarity=4
	check(Catalog.item_value(gun)==bare+Catalog.item_value({"id":"red_dot","rarity":3})+1400,"loaded ammunition contributes exact quality value")
	gun.upgrade=4;gun.affixes=[{"id":"power","value":0.08}]
	check(Catalog.item_value(gun)>bare+2500,"enhancement and affixes increase sale value")
	check(Catalog.item_value({"id":"legacy_manifest","legacy_value":98765})==98765,"legacy receipt keeps exact prior pending value")
	check(Catalog.item_value({"id":"legacy_manifest","legacy_value":-3})==0,"legacy receipt cannot create negative value")
	check(Catalog.item_value({"id":"glock17","rarity":5,"bound":true})==0,"bound rescue gear cannot be sold")
	check(Catalog.item_value({"id":"boat_key","rarity":5})==0,"quest objects have no sale price")

func ammunition() -> void:
	var state: SurvivalState=empty_state()
	var gun: Dictionary=add(state,"glock17",1,5)
	state.equip_weapon(gun.uid,"weapon")
	for tier in range(6):add(state,"ammo_9mm",7,tier)
	check(state.inventory.size()==7,"same ID ammunition stays split by six tiers")
	check(state.ammo_available(gun)==7,"automatic choice sees highest tier reserve")
	check(state.reload_weapon(gun.uid).begins_with("已装填") and gun.ammo==7 and gun.ammo_rarity==5,"automatic reload chooses red ammo")
	check(state.count_ammo("ammo_9mm",5)==0 and state.count_ammo("ammo_9mm",4)==7,"reload consumes only selected tier")
	check(state.weapon_stats().damage==Catalog.weapon_stats(gun).damage and state.weapon_stats().penetration>=0.5,"gun stats expose penetration without multiplying damage")
	check(state.select_ammo(gun.uid,2).begins_with("弹药选择") and gun.ammo==0,"changing loaded tier first unloads magazine")
	check(state.count_ammo("ammo_9mm",5)==7 and gun.preferred_ammo_rarity==2,"unloaded ammunition keeps its quality")
	state.reload_weapon(gun.uid)
	check(gun.ammo==7 and gun.ammo_rarity==2,"chosen blue ammo loads without mixing")
	add(state,"ammo_9mm",20,2);state.reload_weapon(gun.uid)
	check(gun.ammo==17 and state.count_ammo("ammo_9mm",2)==10,"same tier tops up only to magazine capacity")
	var snapshot: Dictionary=state.serialize()
	check(state.select_ammo(gun.uid,6).begins_with("弹药品质") and state.serialize()==snapshot,"invalid ammo selection is atomic")
	var restored: SurvivalState=State.new();restored.deserialize(snapshot)
	check(restored.get_active_weapon().ammo_rarity==2 and restored.get_active_weapon().preferred_ammo_rarity==2,"save preserves loaded and preferred ammunition tier")
	check(restored.get_active_weapon().rarity==5,"deserialize does not remap current red quality")
	var full: SurvivalState=empty_state()
	var packed_gun: Dictionary=add(full,"glock17");full.use_item(packed_gun.uid)
	packed_gun.ammo=5;packed_gun.ammo_rarity=0
	add(full,"ammo_9mm",30,5);add(full,"plugin_grid",29)
	snapshot=full.serialize()
	check(full.select_ammo(packed_gun.uid,5).begins_with("格子不足") and full.serialize()==snapshot,"full bag rejects unload and preference change atomically")
	packed_gun.preferred_ammo_rarity=5;snapshot=full.serialize()
	check(full.reload_weapon(packed_gun.uid).begins_with("格子不足") and full.serialize()==snapshot,"failed reload restores reserve, magazine, UID counter and layout")
	full.remove_item("ammo_9mm",20)
	check(full.reload_weapon(packed_gun.uid).begins_with("已装填"),"reload may use cell freed by selected ammo stack")
	check(packed_gun.ammo==10 and packed_gun.ammo_rarity==5 and full.count_ammo("ammo_9mm",0)==5,"reload exchange conserves old and new rounds")
	var modified: SurvivalState=empty_state()
	var rifle: Dictionary=add(modified,"m4a1",1,5);modified.use_item(rifle.uid)
	var mag: Dictionary=add(modified,"extended_mag",1,4);modified.install_attachment(rifle.uid,mag.uid)
	add(modified,"ammo_556",45,3);modified.select_ammo(rifle.uid,3);modified.reload_weapon(rifle.uid)
	check(rifle.ammo==45,"extended magazine loads selected grade")
	modified.remove_mod(rifle.uid,"magazine")
	check(rifle.ammo==30 and modified.count_ammo("ammo_556",3)==15,"magazine shrink returns excess at loaded grade")
	var returned_tier: int=-1
	for entry in modified.inventory:
		if entry.id=="extended_mag":returned_tier=int(entry.rarity)
	check(returned_tier==4,"detached attachment keeps quality")
	var plugin: Dictionary=add(modified,"plugin_damage",1,5);modified.install_plugin(rifle.uid,plugin.uid)
	modified.remove_mod(rifle.uid,"plugin_damage")
	var plugin_tier: int=-1
	for entry in modified.inventory:
		if entry.id=="plugin_damage":plugin_tier=int(entry.rarity)
	check(plugin_tier==5,"detached plugin keeps quality")

func rig_and_loadout() -> void:
	var state: SurvivalState=empty_state()
	check(state.grid_size()==Vector2i(6,5) and state.rig_grid_size()==Vector2i.ZERO,"unrigged legacy layout unchanged")
	var rig: Dictionary=add(state,"tactical_rig",1,3);rig.affixes=[{"id":"hauler","value":1.0,"rarity":0}];state.use_item(rig.uid)
	check(state.equipped.rig==rig.uid and rig.grid_x==-1,"rig is equipment outside bag")
	check(state.backpack_grid_size()==Vector2i(6,5) and state.rig_grid_size()==Vector2i(8,2) and state.grid_size()==Vector2i(8,7),"combined bounding grid reports both real regions")
	var ammo: Dictionary=add(state,"ammo_9mm",30,2)
	check(state.move_item(ammo.uid,Vector2i(7,5),false),"wide rig cell beyond bag width is usable")
	check(not state.move_item(ammo.uid,Vector2i(7,0),false),"same column is invalid above rig")
	var medicine: Dictionary=add(state,"medkit")
	check(state.move_item(medicine.uid,Vector2i(0,5),false),"medicine can use rig area")
	check(not state.move_item(medicine.uid,Vector2i(0,4),false),"item cannot straddle backpack and rig")
	var knife: Dictionary=add(state,"knife")
	check(state.move_item(knife.uid,Vector2i(3,5),false),"rig accepts fitting non-supply items")
	var snapshot: Dictionary=state.serialize()
	check(state.unequip("rig").begins_with("卸下失败") and state.serialize()==snapshot,"rig removal cannot swallow or silently relocate its supplies")
	var bag: Dictionary=add(state,"light_pack");state.use_item(bag.uid)
	check(medicine.grid_y>=6 and ammo.grid_y>=6 and state.can_place(ammo.uid,Vector2i(ammo.grid_x,ammo.grid_y),ammo.rotated),"backpack replacement replans supplies into the new rig region")
	state.move_item(knife.uid,Vector2i(5,2),false)
	check(state.apply_bag_expansion(bag.uid) and medicine.grid_y==7 and knife.grid_y==2,"expansion shifts rig only and preserves manually arranged bag")
	check(state.apply_bag_expansion(bag.uid) and not state.apply_bag_expansion(bag.uid),"two expansions maximum")
	check(medicine.grid_y==8 and state.grid_size()==Vector2i(8,10),"expanded bag and rig sizes stay independent")
	var legs: Dictionary=add(state,"armored_legs",1,5);state.use_item(legs.uid)
	check(state.equipped.legs==legs.uid and legs.grid_x==-1,"legs equipped in own slot")
	check(Catalog.armor_protection(legs,0)>Catalog.armor_protection(legs,5),"high-tier ammo penetrates more armor")
	check(Catalog.armor_protection({"id":"vest","rarity":5},2)>Catalog.armor_protection({"id":"vest","rarity":0},2),"higher armor tier protects more at same incoming ammo")
	check(state.armor_for_slot("helmet",0)==0 and state.armor_for_slot("legs",0)>0,"armor applies only to selected body slot")
	check(Catalog.enhancement_eligible(legs) and Catalog.enhancement_eligible(rig),"legs and rig can be enhanced")
	snapshot=state.serialize()
	var restored: SurvivalState=State.new();restored.deserialize(snapshot)
	check(restored.serialize().inventory==snapshot.inventory and restored.equipped==state.equipped,"new slots and exact rig layouts survive save")
	check(restored.occupied_cells()==state.occupied_cells(),"occupied cells excludes equipped gear and invalid bounding blanks")
	var expected: int=0
	for entry in state.inventory:expected+=Catalog.item_value(entry)
	check(state.carried_value()==expected,"carried value includes every carried instance including equipment")
	var tight: SurvivalState=empty_state()
	var tight_rig: Dictionary=add(tight,"tactical_rig");tight.use_item(tight_rig.uid)
	add(tight,"ammo_9mm",960)
	check(tight.auto_sort(),"supply-first inventory can be explicitly sorted")
	# Place each supply stack into actual rig cells before filling every backpack cell.
	var supply_index: int=0
	for entry in tight.inventory:
		if entry.id=="ammo_9mm":
			tight.move_item(entry.uid,Vector2i(supply_index%8,5+int(supply_index/8)),false)
			supply_index+=1
	check(tight.add_item("plugin_grid",30),"bag and rig can both be filled to their exact real area")
	check(tight.occupied_cells()==46 and not tight.add_item("plugin_grid"),"outer bounding blanks never provide phantom capacity")
	check(tight.auto_sort() and tight.count_item("plugin_grid")==30 and tight.count_ammo("ammo_9mm",0)==960,"explicit sort respects restricted rig while retaining all 46 occupied cells")
	var old_quantity: int=state.count_ammo("ammo_9mm",2)
	var stored: Dictionary=state.extract_entry(ammo.uid)
	stored.raid_found=42
	check(state.insert_entry(stored) and state.get_item(stored.uid).raid_found==42 and state.count_ammo("ammo_9mm",2)==old_quantity,"physical transfer preserves arbitrary raid provenance and ammunition")

func buffs_and_needs() -> void:
	var state: SurvivalState=empty_state()
	var adrenaline: Dictionary=add(state,"adrenaline",2)
	check(state.use_item(adrenaline.uid).begins_with("已使用") and state.buff_remaining("adrenaline")==60,"stimulant can be used at full health")
	check(is_equal_approx(state.move_speed(),1.18),"stimulant increases actual speed")
	state.stamina=0;state.tick(1,false,false)
	check(state.stamina==18 and state.buff_remaining("adrenaline")==59,"stimulant increases actual recovery and ticks duration")
	state.use_item(adrenaline.uid)
	check(state.buffs.size()==1 and state.buff_remaining("adrenaline")==60,"same buff refreshes rather than stacking")
	var painkiller: Dictionary=add(state,"painkiller");state.use_item(painkiller.uid)
	check(is_equal_approx(state.buff_damage_reduction(),0.15) and is_equal_approx(state.armor_for_slot("helmet",0),0.15),"painkiller applies final reduction even without armor")
	check(state.armor()==0,"generic armor API excludes buff to avoid caller double application")
	state.health=20
	var regeneration: Dictionary=add(state,"regeneration");state.use_item(regeneration.uid)
	state.hunger=0;state.thirst=0;state.stamina=0
	var start_time: float=state.day_time
	state.tick(10,false,false)
	check(state.health==30 and state.hunger==0 and state.thirst==0,"extraction disables hunger/thirst damage while regen heals")
	check(state.stamina==100 and is_equal_approx(state.move_speed(),1.18),"old empty hunger does not penalize extraction recovery or speed")
	check(state.day_time>start_time and state.buff_remaining("regeneration")==50,"disabled needs still advances time and buffs")
	var serialized: Dictionary=state.serialize()
	var restored: SurvivalState=State.new();restored.deserialize(serialized)
	check(restored.buffs==state.buffs,"active buffs serialize with remaining seconds")
	state.tick(100,false,false)
	check(state.health==80 and state.buffs.is_empty(),"regen caps at actual remaining duration and all buffs expire")
	state.health=90;state.tick(1,false,true)
	check(state.health<90 and state.move_speed()<1,"classic hunger and thirst still penalize health and speed")
	var corrupt: Dictionary=serialized.duplicate(true)
	corrupt.buffs={"adrenaline":{"remaining":100000},"painkiller":{"remaining":-1},"unknown":{"remaining":100}}
	restored.deserialize(corrupt)
	check(restored.buff_remaining("adrenaline")==60 and restored.buffs.size()==1,"corrupt buff data clamps duration and rejects unknown or expired buffs")
