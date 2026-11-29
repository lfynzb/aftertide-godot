extends SceneTree
## Compare cached results with the same authoritative calculation uncached after
## real workshop transactions and in-place changes. Never opens a career save.
const C=preload("res://scripts/catalog.gd")
const S=preload("res://scripts/survival.gd")
const E=preload("res://scripts/expedition.gd")
const Auto=preload("res://scripts/auto_enhancement.gd")

class Fixture:
	extends RefCounted
	var state=S.new()
	var economy=E.new()
	var uid:String=""
	func _init():
		state.reset();state.inventory.clear()
		for slot in state.equipped:state.equipped[slot]=""
		state.receive_and_equip({"id":"scar_h","uid":"cache-workshop-gun","qty":1,"upgrade":79,"progression_version":1},"weapon")
		uid=str(state.get_equipped("weapon").uid)
		economy.credits=900000000000
		for station in E.station_defs():economy.stations[station]=true
	func context()->Dictionary:
		return {"allowed":true,"state":state,"economy":economy,"profile_key":"cache-regression-memory-only","selected_uid":uid}
	func execute(target:String,protection:bool)->Dictionary:
		var counter:int=economy._roll_counter
		var message:String=economy.upgrade_item(state,target,protection)
		return {"attempted":counter!=economy._roll_counter,"saved":true,"message":message}
	func force_next(success:bool)->void:
		var rate:float=float(economy.cost_preview(state,uid).success_rate)
		for counter in range(10000):
			var rng=RandomNumberGenerator.new();rng.seed=absi(uid.hash())+(counter+1)*130363+1101
			if (rng.randf()<rate)==success and (success or rng.randf()>=0.50):economy._roll_counter=counter;return

var checks:int=0
var failures:Array=[]
var report:Dictionary={}

func _initialize():call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label);push_error("DERIVED_STATS_CACHE40 "+label)

func gear(id:String,level:int=80)->Dictionary:
	var entry:Dictionary={"id":id,"uid":"cache-"+id,"qty":1,"upgrade":level,"progression_version":1,"affixes":[],"plugins":[],"attachments":{},"ammo_rarity":0}
	C.normalize_enhancement(entry)
	return entry

func chip(id:String,group:String,rarity:int=6)->Dictionary:
	var entry:Dictionary={"id":id,"uid":"cache-"+id,"qty":1,"rarity":rarity,"chip_group":group,"chip_group_version":1}
	C.normalize_plugin(entry)
	return entry

func attach_chips(entry:Dictionary,ids:Array)->void:
	entry.plugins=ids.duplicate();entry.plugin_instances=[]
	for id in ids:entry.plugin_instances.append(chip(str(id),C.equipment_group(entry)))

func compare_gear(entry:Dictionary,label:String,item_data:Dictionary={})->Dictionary:
	var before:Dictionary=entry.duplicate(true)
	C.derived_cache_enabled=false
	var reference:Dictionary={"enhancement":C.enhancement_stats(entry,item_data),"weapon":C.weapon_stats(entry)}
	C.derived_cache_enabled=true
	var actual:Dictionary={"enhancement":C.enhancement_stats(entry,item_data),"weapon":C.weapon_stats(entry)}
	check(actual==reference,label+" cached equals uncached")
	check(C.enhancement_stats(entry,item_data)==reference.enhancement and C.weapon_stats(entry)==reference.weapon,label+" cache hit equals uncached")
	check(entry==before,label+" evaluation does not mutate source")
	return actual

func compare_chip(entry:Dictionary,label:String)->Dictionary:
	var before:Dictionary=entry.duplicate(true)
	C.derived_cache_enabled=false;var reference:Dictionary=C.plugin_stats(entry)
	C.derived_cache_enabled=true;var actual:Dictionary=C.plugin_stats(entry)
	check(actual==reference and C.plugin_stats(entry)==reference,label+" cached and hit equal uncached")
	check(entry==before,label+" evaluation does not mutate source")
	return actual

func test_mutations()->void:
	var gun:Dictionary=gear("scar_h",79)
	attach_chips(gun,["plugin_damage","plugin_speed","plugin_capacity"])
	var original:Dictionary=compare_gear(gun,"initial loaded SCAR")
	gun.upgrade=80;gun.rarity=6
	var upgraded:Dictionary=compare_gear(gun,"in-place +79 to +80")
	check(upgraded.weapon.damage>original.weapon.damage,"upgrading changes actual damage")
	gun.upgrade=78;gun.rarity=5
	check(compare_gear(gun,"in-place downgrade").weapon.damage<upgraded.weapon.damage,"downgrade changes actual damage")
	gun.affixes[0]={"id":"damage","rarity":5,"value":0.4}
	var rerolled:Dictionary=compare_gear(gun,"in-place affix replacement")
	gun.affixes[0].value=0.7
	check(compare_gear(gun,"nested affix value mutation").weapon.damage>rerolled.weapon.damage,"nested gear affix invalidates cache")
	gun.affixes[0].id="magazine"
	compare_gear(gun,"nested affix id mutation")
	gun.affix_locks=[0,2]
	compare_gear(gun,"gear locks")
	gun.attachments.optic="scope_4x"
	var scoped:Dictionary=compare_gear(gun,"install optic")
	gun.attachments.optic="scope_8x"
	check(compare_gear(gun,"replace nested optic").weapon.range>scoped.weapon.range,"optic replacement changes range")
	gun.attachments.muzzle="suppressor"
	var suppressed:Dictionary=compare_gear(gun,"install suppressor")
	gun.attachments.erase("muzzle")
	check(compare_gear(gun,"remove suppressor").weapon.noise>suppressed.weapon.noise,"removing suppressor changes noise")
	for tier in range(6):
		gun.ammo_rarity=tier
		check(compare_gear(gun,"ammo quality %d"%tier).weapon.ammo_rarity==tier,"ammo quality is represented %d"%tier)
	var red_damage: Dictionary=C.affixes().damage
	var red_scale: float=C.AFFIX_QUALITY_SCALES[5]
	gun.plugin_instances[0].plugin_affixes[0]={"id":"damage","rarity":5,"value":float(red_damage.min)*red_scale}
	var installed:Dictionary=compare_gear(gun,"installed chip affix replacement")
	gun.plugin_instances[0].plugin_affixes[0].value=float(red_damage.max)*red_scale
	check(compare_gear(gun,"nested installed chip affix mutation").weapon.damage>installed.weapon.damage,"nested installed chip invalidates weapon cache")
	gun.plugin_instances[0].chip_group="armor"
	compare_gear(gun,"installed chip group mutation")
	gun.plugin_instances[0].legacy_host_group=true
	compare_gear(gun,"installed chip legacy group mutation")
	gun.plugin_instances[0].chip_group_version=0
	compare_gear(gun,"installed chip host migration")
	gun.plugins.reverse()
	compare_gear(gun,"plugin order with mismatched instance indices")
	gun.plugin_instances=[];gun.plugin_rarities={"plugin_damage":0,"plugin_speed":0,"plugin_capacity":0}
	compare_gear(gun,"legacy chip list")
	gun.plugin_rarities.plugin_damage=6
	compare_gear(gun,"legacy chip rarity mutation")
	gun.plugins.erase("plugin_capacity")
	compare_gear(gun,"remove installed chip")
	for id in ["helmet","plate_carrier","armored_legs","cargo_pack","siege_rig","crowbar"]:
		var entry:Dictionary=gear(id)
		var ids:Array=["plugin_grid","plugin_storage"] if C.equipment_group(entry)=="storage" else (["plugin_shield","plugin_armor"] if C.equipment_group(entry)=="armor" else ["plugin_blade"])
		attach_chips(entry,ids)
		compare_gear(entry,"host group "+id)
		entry.plugin_instances[0].plugin_affixes[0]={"id":"storage_columns" if C.equipment_group(entry)=="storage" else "shield","rarity":6,"value":5.0}
		compare_gear(entry,"host nested chip mutation "+id)
	var override:Dictionary={"kind":"equipment","slot":"vest"}
	compare_gear(gun,"explicit item data defense",override)
	override.slot="backpack"
	compare_gear(gun,"explicit item data changed in place",override)
	var legacy:Dictionary={"id":"m4a1","rarity":5,"upgrade":7}
	var migrated:Dictionary=compare_gear(legacy,"legacy progression")
	legacy.progression_version=1
	check(compare_gear(legacy,"explicit progression version").weapon.damage<migrated.weapon.damage,"progression marker changes effective level")
	legacy.erase("upgrade")
	compare_gear(legacy,"missing progression level")
	compare_gear({},"empty item")

func test_plugin_normalization_keys()->void:
	var entry:Dictionary={"id":"plugin_damage","rarity":0,"uid":"missing-affix-A"}
	var first:Dictionary=compare_chip(entry,"unnormalized plugin")
	entry.uid="missing-affix-B"
	var second:Dictionary=compare_chip(entry,"unnormalized plugin changed UID")
	check(first!=second,"UID affects deterministic fill when affixes absent")
	entry.rarity=6
	compare_chip(entry,"unnormalized plugin increased quality")
	entry.rarity=0;entry.plugin_legacy_slots=7
	compare_chip(entry,"plugin retained legacy slots")
	entry=chip("plugin_grid","storage")
	entry.plugin_affixes[0]={"id":"storage_columns","value":2.0,"rarity":6}
	var initial:Dictionary=compare_chip(entry,"storage chip")
	entry.plugin_affixes[0].value=4.0
	check(compare_chip(entry,"storage chip nested grid value").grid_columns_add>initial.grid_columns_add,"grid expansion invalidates chip cache")
	entry.plugin_locks=[0,1]
	compare_chip(entry,"plugin locks")
	entry.chip_group="ranged"
	compare_chip(entry,"standalone plugin group")
	entry.legacy_host_group=true
	compare_chip(entry,"standalone legacy host group")
	entry.id="plugin_overclock"
	compare_chip(entry,"standalone plugin item ID")
	compare_chip({"id":"not-a-plugin"},"invalid plugin")

func test_transactions()->void:
	var f=Fixture.new();var auto=Auto.new();auto.configure(f.context,f.execute)
	var before:Dictionary=compare_gear(f.state.get_item(f.uid),"transaction before auto")
	f.force_next(true);check(auto.start(f.uid).ok,"automatic enhancement starts")
	var step:Dictionary=auto.tick(.45)
	check(step.attempted and step.current_level==80,"real automatic upgrade crosses rainbow level")
	var upgraded:Dictionary=compare_gear(f.state.get_item(f.uid),"transaction after auto upgrade")
	check(upgraded.weapon.damage>before.weapon.damage,"real auto upgrade invalidates damage")
	f.force_next(false);step=auto.tick(.45)
	check(step.attempted and step.current_level in [78,79],"real automatic failure downgrades")
	check(compare_gear(f.state.get_item(f.uid),"transaction after failed auto").weapon.damage<upgraded.weapon.damage,"real failed auto invalidates damage")
	auto.stop()
	var entry:Dictionary=f.state.get_item(f.uid)
	var locked:Dictionary=entry.affixes[0].duplicate(true)
	var prior_roll:int=f.economy._roll_counter
	f.economy.set_item_locks(f.state,f.uid,[0])
	compare_gear(f.state.get_item(f.uid),"transaction set equipment lock")
	f.economy.reroll_item_all(f.state,f.uid,[0])
	check(f.economy._roll_counter==prior_roll+1 and f.state.get_item(f.uid).affixes[0]==locked,"real gear reroll preserves selected lock")
	compare_gear(f.state.get_item(f.uid),"transaction rerolled equipment")
	var loose:Dictionary=chip("plugin_damage","ranged")
	locked=loose.plugin_affixes[0].duplicate(true);prior_roll=f.economy._roll_counter
	check(not f.economy.chip_reroll_cost_preview(f.state,str(loose.uid),0,[0]).valid,"loose chip is ineligible for workshop reroll")
	f.state.get_item(f.uid).plugins=[loose.id]
	f.state.get_item(f.uid).plugin_instances=[loose]
	compare_gear(f.state.get_item(f.uid),"transaction with mounted chip before reroll")
	f.economy.set_chip_locks(f.state,f.uid,0,[0])
	var quote:Dictionary=f.economy.chip_reroll_cost_preview(f.state,f.uid,0,[0])
	var credits:int=f.economy.credits
	f.economy.reroll_chip(f.state,f.uid,0,[0])
	var mounted:Dictionary=f.economy.installed_gun_chips(f.state,f.uid)[0]
	check(f.economy._roll_counter==prior_roll+1 and mounted.plugin_affixes[0]==locked,"mounted chip reroll preserves selected lock")
	check(mounted.uid==loose.uid and mounted.plugin_locks==[0] and f.economy.credits==credits-int(quote.credits),"mounted chip reroll keeps identity and charges quote")
	compare_chip(mounted,"transaction rerolled mounted chip")
	compare_gear(f.state.get_item(f.uid),"transaction with mounted chip after reroll")
	var restored=S.new();restored.deserialize(f.state.serialize(),"extraction")
	compare_gear(restored.get_equipped("weapon"),"serialized and reloaded upgraded weapon")

func test_result_ownership()->void:
	var entry:Dictionary=gear("scar_h");attach_chips(entry,["plugin_damage"])
	var expected:Dictionary=compare_gear(entry,"ownership baseline")
	var weapon:Dictionary=C.weapon_stats(entry);weapon.damage=-999.0;weapon.clear()
	var enhancement:Dictionary=C.enhancement_stats(entry);enhancement.damage_flat=-999.0;enhancement.extra=123
	check(C.weapon_stats(entry)==expected.weapon and C.enhancement_stats(entry)==expected.enhancement,"caller mutations cannot corrupt gun or enhancement cache")
	var instance:Dictionary=entry.plugin_instances[0]
	var plugin:Dictionary=compare_chip(instance,"plugin ownership baseline")
	var altered:Dictionary=C.plugin_stats(instance);altered.damage=-999.0;altered.clear()
	check(C.plugin_stats(instance)==plugin,"caller mutation cannot corrupt plugin cache")
	var counters:Dictionary=C.derived_stats_cache_info()
	entry.ammo=3;entry.grid_x=7;entry.grid_y=4;entry.rotated=true;entry.affix_locks=[0,1]
	entry.favorite=true;entry.uid="same-stat-new-inventory-uid"
	check(C.weapon_stats(entry)==expected.weapon and C.enhancement_stats(entry)==expected.enhancement,"shooting and inventory metadata preserve stats")
	var after:Dictionary=C.derived_stats_cache_info()
	check(after.misses==counters.misses and int(after.hits)>=int(counters.hits)+2,"shooting and rearranging items reuse warm stat results")

func test_bounded_growth()->void:
	C.clear_derived_stats_cache()
	var entry:Dictionary=gear("scar_h")
	attach_chips(entry,["plugin_damage"])
	entry.affixes[0]={"id":"damage","rarity":5,"value":0.0}
	entry.plugin_instances[0].plugin_affixes[0]={"id":"damage","rarity":5,"value":0.0}
	for index in range(3200):
		entry.affixes[0].value=float(index)*0.00017
		entry.plugin_instances[0].plugin_affixes[0].value=float(index)*0.00019
		C.enhancement_stats(entry);C.weapon_stats(entry);C.plugin_stats(entry.plugin_instances[0])
		if index%251==0:
			compare_gear(entry,"stress %d"%index)
			compare_chip(entry.plugin_instances[0],"stress plugin %d"%index)
	report.cache_info=C.derived_stats_cache_info()
	check(report.cache_info.has("limit") and report.cache_info.has("size"),"cache diagnostics expose size and limit")
	check(int(report.cache_info.get("limit",0))>0 and int(report.cache_info.get("limit",999999))<=1536,"cache capacity has a small explicit upper bound")
	check(int(report.cache_info.get("size",999999))<=int(report.cache_info.get("limit",0)),"thousands of rerolls cannot grow derived cache beyond its limit")
	entry.affixes[0].value=0.0;entry.plugin_instances[0].plugin_affixes[0].value=0.0
	compare_gear(entry,"revisit evicted old value");compare_chip(entry.plugin_instances[0],"revisit evicted chip")
	C.clear_derived_stats_cache()
	check(int(C.derived_stats_cache_info().get("size",-1))==0,"explicit reset clears retained entries")

func run()->void:
	C.clear_derived_stats_cache();C.derived_cache_enabled=true
	test_mutations()
	test_plugin_normalization_keys()
	test_transactions()
	test_result_ownership()
	test_bounded_growth()
	C.derived_cache_enabled=true
	report.checks=checks;report.failures=failures;report.formal_saves_touched=false
	var file=FileAccess.open("/tmp/derived-stats-cache40-result.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "));file.close()
	print("DERIVED_STATS_CACHE40 ",checks," checks / ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
