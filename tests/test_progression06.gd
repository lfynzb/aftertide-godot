extends SceneTree

const Catalog=preload("res://scripts/catalog.gd")
const State=preload("res://scripts/survival.gd")
var checks:int=0
var failures:int=0

func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)

func empty_state()->SurvivalState:
	var state=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state

func item(id:String,level:int)->Dictionary:
	var entry={"id":id,"uid":"test_"+id,"qty":1,"upgrade":level,"rarity":0,"progression_version":1,"affixes":[],"plugins":[],"attachments":{},"ammo":0,"ammo_rarity":0}
	Catalog.normalize_enhancement(entry)
	return entry

func _initialize():
	cache_and_progression()
	legacy_migration()
	attack_and_chips()
	defense_and_shield()
	print("%s: %d progression 0.6 checks"%["PASS" if failures==0 else "FAIL",checks])
	quit(0 if failures==0 else 1)

func cache_and_progression():
	var definitions:Dictionary=Catalog.items()
	check(definitions.is_read_only() and definitions.m4a1.is_read_only() and definitions.m4a1.size.is_read_only(),"catalogue and nested records are read-only")
	check(is_same(definitions,Catalog.items()),"items reuses same cached dictionary")
	check(is_same(Catalog.affixes(),Catalog.affixes()) and is_same(Catalog.collectible_defs(),Catalog.collectible_defs()),"affixes and collectibles also cached")
	var started:int=Time.get_ticks_usec()
	for i in range(10000):Catalog.items()
	var elapsed:int=Time.get_ticks_usec()-started
	print("CATALOG_CACHE_10000_CALLS_US ",elapsed)
	check(elapsed<250000,"ten thousand warm catalogue accesses fit in 250ms")
	for id in ["glock17","crowbar","helmet","vest","armored_legs","hiking_pack","tactical_rig"]:
		for level in range(51):
			var entry:Dictionary=item(id,level)
			check(entry.upgrade==level and entry.rarity==mini(5,int(level/5)),"level derives quality: %s +%d"%[id,level])
			check(entry.affixes.size()==int(level/10),"ten-level affix milestones: %s +%d"%[id,level])
			var before:Dictionary=entry.duplicate(true)
			Catalog.normalize_enhancement(entry)
			check(entry==before,"normalization is deterministic/idempotent: %s +%d"%[id,level])
	check(item("glock17",999).upgrade==100 and item("glock17",-3).upgrade==0,"level clamps at 0 and 100")
	var state:SurvivalState=empty_state()
	for tier in range(6):
		var created:Dictionary=state._entry("glock17",1,tier)
		check(created.upgrade==tier*5 and created.rarity==tier and created.progression_version==1,"entry constructor maps spawned quality to level")
	var ammunition:Dictionary={"id":"ammo_9mm","rarity":5,"qty":60}
	Catalog.normalize_enhancement(ammunition)
	check(ammunition.rarity==5 and ammunition.upgrade==0,"non-equipment six-tier ammo is not regraded as +0")
	var gun:Dictionary=item("glock17",0)
	var previous:float=float(Catalog.weapon_stats(gun).damage)
	for level in [5,10,20,25,30,40,50]:
		gun=item("glock17",level);gun.affixes=[]
		check(float(Catalog.weapon_stats(gun).damage)>previous,"weapon damage increases across growth milestones")
		previous=float(Catalog.weapon_stats(gun).damage)

func legacy_migration():
	var affixes:Array=[{"id":"guardian","value":0.04},{"id":"mobility","value":0.03},{"id":"recovery","value":0.10},{"id":"hauler","value":2.0},{"id":"compression","value":0.04}]
	for affix in affixes:Catalog.normalize_affix(affix)
	var legacy:Dictionary={"id":"vest","rarity":5,"upgrade":20,"affixes":affixes.duplicate(true)}
	Catalog.normalize_enhancement(legacy)
	check(legacy.upgrade==25 and legacy.rarity==5 and legacy.progression_version==1,"old red +20 becomes level25 red")
	check(legacy.affixes==affixes and legacy.legacy_affix_slots==5,"all five legacy affixes and values preserved")
	for level in [26,30,40,50]:
		legacy.upgrade=level;Catalog.normalize_enhancement(legacy)
		check(legacy.affixes==affixes and legacy.affixes.size()==5,"legacy slots do not lose or grow duplicate affixes during future upgrade")
	var explicit:Dictionary={"id":"glock17","rarity":5,"upgrade":7,"progression_version":1}
	Catalog.normalize_enhancement(explicit)
	check(explicit.upgrade==7 and explicit.rarity==1,"marked explicit spawn level overrides stale quality")
	var missing:Dictionary={"id":"glock17","rarity":3,"progression_version":1}
	Catalog.normalize_enhancement(missing)
	check(missing.upgrade==15,"missing old level uses quality-derived migration")
	var locked:Dictionary={"id":"glock17","upgrade":0,"progression_version":1,"affixes":[{"id":"damage","value":0.2}]}
	Catalog.normalize_enhancement(locked)
	check(locked.affixes.is_empty(),"marked low-level entries cannot bypass new affix unlock gates")
	var stronger_old:Dictionary={"id":"glock17","rarity":1,"upgrade":20}
	Catalog.normalize_enhancement(stronger_old)
	check(stronger_old.upgrade==20 and stronger_old.rarity==4,"legacy migration takes higher of old upgrade and quality level")
	var state:SurvivalState=empty_state()
	var payload:Dictionary=state.serialize();legacy.uid="legacy_armor";legacy.qty=1
	payload.inventory=[legacy];payload.equipped={"vest":"legacy_armor"}
	state.deserialize(payload)
	check(state.get_equipped("vest").upgrade==50 and state.get_equipped("vest").affixes==affixes,"state load does not truncate +50 or legacy five affixes")
	var save:Dictionary=state.serialize();var restored=State.new();restored.deserialize(save)
	check(restored.serialize().inventory==save.inventory,"v6 progression fields round-trip without repeated migration")

func attack_and_chips():
	var weapon:Dictionary=item("m4a1",25);weapon.affixes=[]
	var base:Dictionary=Catalog.weapon_stats(weapon)
	for pair in [["damage","damage"],["crit_chance","crit_chance"],["crit_damage","crit_damage"],["penetration","penetration_bonus"],["range","range"]]:
		weapon.affixes=[{"id":pair[0],"value":float(Catalog.affixes()[pair[0]].max)}]
		check(float(Catalog.weapon_stats(weapon)[pair[1]])>float(base[pair[1]]),"attack affix changes actual stat: "+pair[0])
	weapon.affixes=[{"id":"fire_rate","value":0.16}]
	check(Catalog.weapon_stats(weapon).cooldown<base.cooldown,"fire rate affix shortens actual attack interval")
	weapon.affixes=[];weapon.plugins=["plugin_crit","plugin_crit_damage","plugin_penetration"]
	var chip_stats:Dictionary=Catalog.weapon_stats(weapon)
	check(chip_stats.crit_chance>base.crit_chance and chip_stats.crit_damage>base.crit_damage,"critical attack chips modify actual critical stats")
	check(is_equal_approx(float(chip_stats.penetration_bonus),float(base.penetration_bonus)+8.4),"model and chip penetration bonus excludes ammunition base")
	weapon.ammo_rarity=5
	var red_stats:Dictionary=Catalog.weapon_stats(weapon)
	check(is_equal_approx(float(red_stats.penetration),float(base.penetration_bonus)+29.4) and red_stats.penetration_bonus==chip_stats.penetration_bonus,"display penetration adds ammo once and keeps model/chip bonus separate")
	check(red_stats.damage==chip_stats.damage and red_stats.ammo_damage_mult==1.65,"shared weapon stats do not pre-multiply ammo damage")
	var state:SurvivalState=empty_state();weapon.uid="weapon_shared"
	check(state.insert_entry(weapon),"shared test weapon inserted")
	state.equip_weapon(weapon.uid,"weapon")
	check(state.weapon_stats()==Catalog.weapon_stats(state.get_active_weapon()),"player and AI share identical gun calculation")
	state.add_item("plugin_shield");var defense_uid:String=state.inventory.back().uid
	var snapshot:Dictionary=state.serialize()
	check(state.install_plugin(weapon.uid,defense_uid).begins_with("芯片类型") and state.serialize()==snapshot,"defensive chip on gun rejects atomically")
	state.add_item("plate_carrier",1,1);var armor:Dictionary=state.inventory.back();state.use_item(armor.uid)
	check(state.install_plugin(armor.uid,defense_uid).begins_with("已安装") and state.max_shield()>=85,"defensive chip installs and increases actual shield capacity")
	state.add_item("plugin_damage");var attack_uid:String=state.inventory.back().uid
	snapshot=state.serialize()
	check(state.install_plugin(armor.uid,attack_uid).begins_with("芯片类型") and state.serialize()==snapshot,"attack chip on armor rejects atomically")
	check(not Catalog.plugin_compatible(item("crowbar",5),"plugin_capacity"),"melee cannot silently accept useless magazine chip")
	check(Catalog.affix_label({"id":"missing","value":1}).contains("未生效"),"unknown displayed affix explicitly reports inactive state")

func defense_and_shield():
	for id in ["helmet","vest","armored_legs"]:
		var pool:Array=Catalog.affix_pool({"id":id})
		for affix_id in pool:
			if Catalog.Elemental.RESONANCE_AFFIXES.has(affix_id):
				check(Catalog.affix_unit(affix_id)=="层","gear resonance is a loadout layer")
				continue
			check(Catalog.affixes()[affix_id].stat in ["armor_add","shield_add","shield_regen_add","damage_reduction_add","recovery_add"],"armor rolls only defensive stats: "+affix_id)
			var state:SurvivalState=empty_state();var armor:Dictionary=item(id,25);armor.affixes=[];state.insert_entry(armor);state.use_item(armor.uid)
			var baseline:Array=[state.armor_for_slot(str(state.catalog[id].slot),0),state.max_shield(),state.shield_regen(),state.equipped_bonus("recovery_add")]
			state.get_item(armor.uid).affixes=[{"id":affix_id,"value":float(Catalog.affixes()[affix_id].max)}]
			var changed:Array=[state.armor_for_slot(str(state.catalog[id].slot),0),state.max_shield(),state.shield_regen(),state.equipped_bonus("recovery_add")]
			check(changed!=baseline,"every armor affix has an observable defense effect: "+affix_id)
	var maxed:SurvivalState=empty_state()
	for id in ["ballistic_helmet","plate_carrier","armored_legs"]:
		var armor:Dictionary=item(id,50);armor.affixes=[]
		maxed.insert_entry(armor);maxed.use_item(armor.uid)
		# normalize on insertion fills slots; clear for measuring the published bare curve.
		maxed.get_item(armor.uid).affixes=[]
	check(maxed.max_shield()==450 and is_equal_approx(maxed.shield_regen(),67.5),"unaffixed three-armour +50 curve is 450 shield and 67.5/s")
	maxed.tick(2,false,false)
	check(maxed.shield==135,"shield regeneration is continuous in game time")
	check(maxed.absorb_damage(100)==0 and maxed.shield==35,"shield absorbs damage before health")
	check(maxed.absorb_damage(50)==15 and maxed.shield==0,"only excess damage reaches health")
	maxed.tick(100,false,false)
	check(maxed.shield==maxed.max_shield(),"shield restoration stops at actual capacity")
	maxed.shield=123.5;var restored=State.new();restored.deserialize(maxed.serialize())
	check(restored.shield==123.5,"shield amount saves and loads")
	var snapshot:Dictionary=maxed.serialize();snapshot.shield=999999;restored.deserialize(snapshot)
	check(restored.shield==restored.max_shield(),"corrupt excess shield clamps to equipped maximum")
	var before:float=maxed.max_shield();maxed.unequip("helmet")
	check(maxed.max_shield()<before and maxed.shield<=maxed.max_shield(),"removing armor cannot retain detached shield capacity")
	var middle:Dictionary=item("plate_carrier",25);middle.affixes=[]
	var top:Dictionary=item("plate_carrier",50);top.affixes=[]
	check(Catalog.armor_protection(top,5)>Catalog.armor_protection(middle,5),"post-red armor levels improve protection against red ammo")
	check(Catalog.armor_protection(top,5,0.1)<Catalog.armor_protection(top,5),"additional penetration lowers actual protection")
	var support:SurvivalState=empty_state();var bag:Dictionary=item("light_pack",10);bag.affixes=[{"id":"armor","value":0.06}]
	support.insert_entry(bag);support.use_item(bag.uid)
	check(support.armor_for_slot("vest",0)>0,"defensive backpack affix protects hit body slots")
	var rig:Dictionary=item("tactical_rig",10);rig.affixes=[{"id":"compression","value":0.06}]
	var rig_state:SurvivalState=empty_state();rig_state.insert_entry(rig);rig_state.use_item(rig.uid)
	rig_state.add_item("ammo_9mm",60);var ammo:Dictionary=rig_state.inventory.back();rig_state.move_item(ammo.uid,Vector2i(0,5),false)
	check(rig_state.rig_weight_reduction()>0 and rig_state.weight()<rig_state.raw_weight(),"rig compression works for its own supplies even without a backpack")
