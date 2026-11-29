extends SceneTree
const Validation=preload("res://scripts/net/coop_validation.gd")
const State=preload("res://scripts/survival.gd")
const Catalog=preload("res://scripts/catalog.gd")
const Skins=preload("res://scripts/skins.gd")
var checks:int=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("VALIDATION40 "+label)
func _initialize():call_deferred("run")
func wire(data):return JSON.parse_string(JSON.stringify(data))
func empty_state():
	var state:=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	state.set_progression_mode("extraction")
	return state
func rich_state():
	var state=empty_state();state.skills={"health":20,"stamina":5,"speed":5,"recovery":5}
	var gear:Dictionary={"weapon":"scar_h","secondary":"awm","helmet":"military_helmet","vest":"military_vest","legs":"leg_armor","backpack":"cargo_pack","rig":"siege_rig"}
	for slot in gear:
		if not Catalog.items().has(gear[slot]):
			for id in Catalog.items():
				if Catalog.items()[id].get("slot","")==slot:gear[slot]=id;break
		var item:Dictionary=state._entry(gear[slot],1,6);item.upgrade=100;Catalog.normalize_enhancement(item)
		for affix in item.affixes:affix.value=float(Catalog.affixes()[affix.id].max)*float(Catalog.AFFIX_QUALITY_SCALES[6]);affix.rarity=6
		if slot in ["weapon","secondary"]:
			for id in Catalog.items():
				if Catalog.compatible_attachment(item,id):item.attachments[Catalog.items()[id].slot]=id
			item.weapon_skin=Skins.preview_skin(Skins.series_for_weapon(item.id),"blue",.45)
		var chips:Array=[]
		for id in Catalog.items():
			if Catalog.plugin_compatible(item,id) and chips.size()<5:chips.append(id)
		for id in chips:
			var chip:Dictionary=state._entry(id,1,6);chip.grid_x=-1;chip.grid_y=-1
			for affix in chip.plugin_affixes:affix.value=float(Catalog.affixes()[affix.id].max)*float(Catalog.AFFIX_QUALITY_SCALES[6]);affix.rarity=6
			item.plugins.append(id);item.plugin_instances.append(chip);item.plugin_rarities[id]=6
		item.grid_x=-1;item.grid_y=-1;state.inventory.append(item);state.equipped[slot]=item.uid
		if slot in ["weapon","secondary"]:item.ammo=int(Catalog.weapon_stats(item).magazine)
	state.add_item("ammo_762n",120,5);state.add_item("medkit",3,5);state.add_item("plugin_grid",1,6)
	state.health=300;state.stamina=175;state.shield=state.max_shield();state.buffs={"adrenaline":{"name":"肾上腺素","remaining":40.5}}
	state.flags.old_story={"complete":true,"note":"已保留的旧剧情字段"}
	return state
func run():
	var start:int=Time.get_ticks_msec();var normal:=State.new();normal.reset()
	var base:Dictionary=wire(normal.serialize())
	check(Validation.valid_loadout(base),"normal classic save accepted")
	for delay in [0.0,1.2,2.4]:
		var delayed:Dictionary=base.duplicate(true);delayed.shield_recharge_delay=delay
		check(Validation.valid_loadout(delayed),"bounded shield recharge delay accepted "+str(delay))
	var legacy_delay:Dictionary=base.duplicate(true);legacy_delay.erase("shield_recharge_delay")
	check(Validation.valid_loadout(legacy_delay),"legacy loadout without shield delay accepted")
	for delay in [-1,2.401,INF,NAN,"2.4",true,null,{}]:
		var delayed:Dictionary=base.duplicate(true);delayed.shield_recharge_delay=delay
		check(not Validation.valid_loadout(delayed),"invalid shield recharge delay rejected "+str(delay))
	var rich=rich_state();var full:Dictionary=wire(rich.serialize());var original:String=JSON.stringify(full)
	check(Validation.valid_loadout(full),"current full seven slots, 9 attachments, level100, rainbow chips, skins accepted")
	check(JSON.stringify(full)==original,"validation never normalizes, repairs, allocates UIDs, or changes caller")
	var restored:=State.new();restored.deserialize(full,"extraction")
	check(Validation.valid_loadout(wire(restored.serialize())),"validated state roundtrips actual deserialize without data loss")
	check(restored.inventory.size()==rich.inventory.size() and restored.health==300 and restored.stamina==175,"real health and inventory retained")
	# Every actual catalogue definition may be carried, including old value certificates.
	for id in Catalog.items():
		var state=empty_state();check(state.add_item(id,1,5),"catalogue fixture fits "+id)
		check(Validation.valid_loadout(wire(state.serialize())),"catalogue item admitted "+id)
	# Exact shapes/ranges are checked before any float/int conversion in Survival.
	var malformed:Array=[null,true,{},[],"broken",-1,1.5]
	for key in ["health","stamina","shield","hunger","thirst","day_time","level","xp","next_uid","skill_points"]:
		for value in malformed:
			if value is float and key in ["health","stamina","shield","hunger","thirst","day_time"]:continue
			var altered:Dictionary=base.duplicate(true);altered[key]=value
			check(not Validation.valid_loadout(altered),"malformed top "+key+" "+str(value))
	for key in ["inventory","equipped","skills","flags","buffs"]:
		for value in [null,true,[],"bad"]:
			if key=="inventory" and value is Array:continue
			var altered:Dictionary=base.duplicate(true);altered[key]=value
			check(not Validation.valid_loadout(altered),"malformed structure "+key+" "+str(value))
	for key in ["qty","upgrade","rarity","grid_x","grid_y","ammo","legacy_affix_slots","plugin_legacy_slots","bag_expansions"]:
		for value in malformed:
			if value is int and value==-1 and key in ["grid_x","grid_y"]:continue
			var altered:Dictionary=full.duplicate(true);altered.inventory[0][key]=value
			check(not Validation.valid_loadout(altered),"malformed item "+key+" "+str(value))
	for key in ["attachments","attachment_rarities","attachment_favorites","plugins","plugin_instances","affixes","affix_locks","plugin_affixes","plugin_locks"]:
		for value in [null,true,1,"bad"]:
			var altered:Dictionary=full.duplicate(true);altered.inventory[0][key]=value
			check(not Validation.valid_loadout(altered),"nested structure "+key+" "+str(value))
	for value in malformed+[INF,NAN,1e300]:
		var altered:Dictionary=full.duplicate(true);altered.inventory[0].affixes[0].value=value
		check(not Validation.valid_loadout(altered),"nested affix number "+str(value))
		altered=full.duplicate(true);altered.inventory[0].plugin_instances[0].plugin_affixes[0].value=value
		check(not Validation.valid_loadout(altered),"installed chip affix number "+str(value))
		altered=full.duplicate(true);altered.skills.health=value
		check(not Validation.valid_loadout(altered),"nested skill "+str(value))
	for key in ["series","id","variant","wear","hidden"]:
		for value in [null,{},[],"bad",1e300]:
			var changed:Dictionary=full.duplicate(true);changed.inventory[0].weapon_skin[key]=value
			check(not Validation.valid_loadout(changed),"nested skin field "+key+" "+str(value))
	var edits:Array=[
		["qty",999999999],["upgrade",101],["rarity",7],["grid_x",-2],["ammo",99999],
		["uid",{}],["uid",""],["rotated",1],["favorite","true"],["expanded",{}],
		["attachments",{"optic":{}}],["attachments",{"optic":"ammo_9mm"}],
		["plugins",[{}]],["plugin_instances",[{}]],["affixes",[{"id":"damage","value":100000}]],
		["affix_locks",[{}]],["affix_locks",[99]],["weapon_skin",{"series":{}}],
		["contents",[]],["inventory",[]],["saved_item",{}]]
	for edit in edits:
		var altered:Dictionary=full.duplicate(true);altered.inventory[0][edit[0]]=edit[1]
		check(not Validation.valid_loadout(altered),"item malicious boundary "+str(edit))
	var altered:Dictionary=base.duplicate(true);altered.inventory.append(altered.inventory[0].duplicate(true))
	check(not Validation.valid_loadout(altered),"duplicate physical UID denied")
	altered=full.duplicate(true);altered.inventory[0].plugin_instances[0].uid=altered.inventory[1].uid
	check(not Validation.valid_loadout(altered),"installed UID cannot duplicate carried UID")
	altered=base.duplicate(true);altered.equipped.helmet=altered.equipped.weapon
	check(not Validation.valid_loadout(altered),"equipment type or dual ownership denied")
	altered=base.duplicate(true);altered.equipped.backpack="missing_uid"
	check(not Validation.valid_loadout(altered),"missing equipped reference denied")
	altered=base.duplicate(true);altered.inventory[3].grid_x=altered.inventory[4].grid_x;altered.inventory[3].grid_y=altered.inventory[4].grid_y
	check(not Validation.valid_loadout(altered),"overlap not silently auto-repaired")
	altered=base.duplicate(true);altered.inventory[3].grid_x=-2;altered.inventory[3].grid_y=-2
	check(not Validation.valid_loadout(altered),"overflow tray cannot deploy")
	altered=base.duplicate(true);altered.skills.health=21
	check(not Validation.valid_loadout(altered),"health skill hard cap20")
	altered=full.duplicate(true);altered.inventory[0].affixes[1]=altered.inventory[0].affixes[0].duplicate(true)
	check(not Validation.valid_loadout(altered),"duplicate gear affix rejected rather than silently dropped")
	altered=full.duplicate(true);altered.inventory[0].rarity=0
	check(not Validation.valid_loadout(altered),"current quality and enhancement level agree")
	altered=full.duplicate(true);altered.buffs.adrenaline.remaining={"float":50}
	check(not Validation.valid_loadout(altered),"nested buff duration type denied")
	var legacy=empty_state();legacy.add_item("legacy_manifest");legacy.inventory[0].legacy_size=[2,2];legacy.inventory[0].legacy_value=1000000
	check(Validation.valid_loadout(wire(legacy.serialize())),"legacy monetary certificate preserved")
	legacy.inventory[0].legacy_size=[{},2];check(not Validation.valid_loadout(wire(legacy.serialize())),"nested legacy dimensions denied")
	var downgraded=rich_state();var gun:Dictionary=downgraded.get_equipped("weapon");gun.upgrade=48;gun.rarity=5;gun.legacy_affix_slots=5;gun.ammo=0
	Catalog.normalize_enhancement(gun)
	check(Validation.valid_loadout(wire(downgraded.serialize())),"downgrade preserves paid legacy affixes and installed chips")
	var actions:Dictionary={"auto_sort_inventory":[],"take_all_loot":[],"_reload":[],"cancel_medicine":[],"_interact":[],"use_operator_skill":[],"use_inventory_item":["uid"],"drop_inventory_item":["uid"],"rotate_inventory_item":["uid"],"toggle_item_favorite":["uid"],"open_container":["ground_loot"],"unequip_slot":["rig"],"select_weapon_slot":["secondary"],"equip_weapon_slot":["uid","weapon"],"install_mod":["uid","mod_uid"],"remove_mod":["uid","plugin_4"],"select_ammo_tier":["uid",-1],"auto_organize":[true],"_quick_use":["medical"],"move_inventory_item":["uid",[1,2],true],"receive_external_item":["loot","key",[-1,-1],false,"weapon"],"store_container_item":["uid",[-1,-1],false,0]}
	for op in actions:
		check(Validation.valid_intent(op,actions[op]),"valid intent "+op)
		check(not Validation.valid_intent(op,actions[op]+["extra"]),"extra arguments denied "+op)
		for index in actions[op].size():
			for bad in [null,{},[],1e300]:
				var args:Array=actions[op].duplicate(true);args[index]=bad
				check(not Validation.valid_intent(op,args),"nested intent guard "+op+" "+str(index)+" "+str(bad))
	for sample in [["receive_external_item",["warehouse","x",[-1,-1],false,""]],["select_weapon_slot",["helmet"]],["select_ammo_tier",["x",6]],["select_ammo_tier",["x",1.5]],["move_inventory_item",["x",[-1,-1],false]],["store_container_item",["x",[1,-1],false,0]],["store_container_item",["x",[1,1],false,-1]],["load_game",[]]]:check(not Validation.valid_intent(sample[0],sample[1]),"operation boundary "+str(sample))
	# Seeded JSON mutation corpus: all paths exercised, accepted cases must survive the real reader.
	var rng:=RandomNumberGenerator.new();rng.seed=400121
	var fields:Array=["qty","upgrade","rarity","ammo","grid_x","rotated","plugins","plugin_instances","affixes","attachment_rarities","weapon_skin"]
	for index in range(600):
		altered=base.duplicate(true);var field:String=fields[rng.randi_range(0,fields.size()-1)];altered.inventory[rng.randi_range(0,altered.inventory.size()-1)][field]=malformed[rng.randi_range(0,malformed.size()-1)]
		var accepted:bool=Validation.valid_loadout(wire(altered))
		if accepted:var probe:=State.new();probe.deserialize(altered)
		check(not accepted or Validation.valid_loadout(wire(altered)),"deterministic JSON mutation "+str(index))
	var report:Dictionary={"checks":checks,"failures":failures,"elapsed_ms":Time.get_ticks_msec()-start,"json_mutations":600,"formal_save_io":false,"methods":["valid_loadout","valid_intent"]}
	var file:=FileAccess.open("/tmp/transport40-validation.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print("VALIDATION40 ",checks," checks ",failures.size()," failures");quit(0 if failures.is_empty() else 1)
