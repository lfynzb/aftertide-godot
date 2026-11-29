extends SceneTree
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;push_error("SYSTEM12 FAIL: "+label)
func empty()->SurvivalState:
	var state:SurvivalState=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func economy()->ExpeditionState:
	var result:ExpeditionState=Economy.new();result.credits=90000000000
	for id in Economy.station_defs():result.stations[id]=true
	return result
func equip(state:SurvivalState,id:String,slot:String,level:int=25)->Dictionary:
	var result:Dictionary=state.receive_and_equip({"id":id,"qty":1,"upgrade":level,"progression_version":1},slot)
	check(result.ok,"fixture equips "+id)
	return state.get_equipped(slot)
func valid(state:SurvivalState)->bool:
	var seen:Dictionary={}
	for item in state.inventory:
		if seen.has(item.uid):return false
		seen[item.uid]=true
		if item.uid in state.equipped.values():continue
		if not state.can_place(item.uid,Vector2i(item.grid_x,item.grid_y),item.rotated):return false
	return true
func _initialize():
	locks();upgrades();downgrade_slots();storage();groups();ammunition();history();skills();shops()
	print("SYSTEM12_CHECKS=%d FAILURES=%d"%[checks,failures])
	quit(1 if failures else 0)
func locks():
	var state:SurvivalState=empty();var bank:ExpeditionState=economy()
	state.add_item("plugin_damage",1,6);var item:Dictionary=state.inventory.back();var uid:String=item.uid
	bank.credits=0;bank.stations={}
	check(bank.set_chip_locks(state,uid,[0,2]).contains("免费") and bank.credits==0 and item.plugin_locks==[0,2],"locks free even without money or workshop")
	var quote:Dictionary=bank.chip_reroll_cost_preview(state,uid,[0,2])
	check(quote.lock_fee==0 and quote.maintenance==420000 and quote.credits==1020000,"per-wash price includes selected locks without upfront fee")
	var original:Dictionary=state.serialize();var funds:Dictionary=bank.serialize()
	check(not bank.reroll_chip(state,uid,[0,2]).contains("洗练完成") and state.serialize()==original and bank.serialize()==funds,"missing facility wash changes nothing")
	bank.stations.recycler=true;funds=bank.serialize()
	check(bank.reroll_chip(state,uid,[0,2]).contains("不足") and state.serialize()==original and bank.serialize()==funds,"insufficient wash budget changes nothing")
	bank.credits=10000000;var before:Array=item.plugin_affixes.duplicate(true);var coins:int=bank.credits
	check(bank.reroll_chip(state,uid,[0,2]).contains("洗练完成") and coins-bank.credits==quote.credits,"actual wash charges reviewed total once")
	check(item.plugin_affixes[0]==before[0] and item.plugin_affixes[2]==before[2] and item.plugin_affixes!=before,"free selections lock actual values during wash")
	var gear:Dictionary=equip(state,"vest","vest",50);coins=bank.credits
	check(bank.set_gear_locks(state,gear.uid,[1,3]).contains("免费") and bank.credits==coins,"gear lock selection equally free")
	check(bank.gear_reroll_cost_preview(state,gear.uid,[1,3]).lock_fee==0,"gear quote removes upfront lock fee")
func upgrades():
	var state:SurvivalState=empty();var bank:ExpeditionState=economy()
	state.add_item("glock17");var gun:Dictionary=state.inventory.back();var uid:String=gun.uid
	var before:Dictionary=state.serialize();var funds:Dictionary=bank.serialize()
	check(bank.cost_preview(state,uid).max and not bank.cost_preview(state,uid).eligible and bank.upgrade_item(state,uid).contains("请先穿戴") and state.serialize()==before and bank.serialize()==funds,"carried spare cannot be enhanced")
	bank.store(state,uid);funds=bank.serialize()
	check(bank.upgrade_item(state,uid).contains("请先穿戴") and bank.serialize()==funds,"warehouse cannot be enhanced")
	bank.retrieve(state,uid);state.equip_weapon(uid,"weapon");gun=state.get_item(uid)
	var candidate:Dictionary=bank._upgrade_candidate(gun)
	var expected:int=3734 # G17 +1 after3.0 price adjustment: standardized resale delta576 + service1498, times1.8.
	check(bank.cost_preview(state,uid).credits==expected,"enhancement standardized model quote retains1.8overall multiplier")
	var coins:int=bank.credits;var batch:Dictionary=bank.upgrade_item_batch(state,uid)
	check(batch.attempts==10 and batch.successes==10 and batch.failures==0 and gun.upgrade==10,"batch ten performs ten guaranteed upgrades")
	check(coins-bank.credits==batch.credits_spent and batch.cards_spent==0 and batch.levels_lost==0,"batch aggregates actual payment")
	bank.credits=int(bank.cost_preview(state,uid).credits);coins=bank.credits
	batch=bank.upgrade_item_batch(state,uid)
	check(batch.attempts==1 and gun.upgrade==11 and batch.credits_spent==coins and bank.credits==0 and batch.message.contains("不足"),"batch stops on insufficient funds after exact completed attempts")
	bank.credits=90000000000
	var drops:Dictionary={1:0,2:0};var failed:int=0
	for counter in range(300):
		gun.upgrade=79;Catalog.normalize_enhancement(gun);bank._roll_counter=counter
		var quote:Dictionary=bank.cost_preview(state,uid)
		check(quote.drop_rate==1.0 and quote.drop_one_chance==0.5 and quote.drop_two_chance==0.5,"quote exposes certain failure drop and equal1/2 distribution")
		bank.upgrade_item(state,uid)
		if not bank.last_upgrade_result.success:
			var loss:int=79-int(gun.upgrade);check(loss in [1,2],"every unprotected high-level failure loses1or2")
			drops[loss]+=1;failed+=1
	check(failed>80 and drops[1]>30 and drops[2]>30,"both downgrade magnitudes occur over seeded attempts")
	gun.upgrade=50;Catalog.normalize_enhancement(gun)
	for index in range(30):
		gun.upgrade=50;bank.upgrade_item(state,uid);check(gun.upgrade>=48 and (gun.upgrade<50 if not bank.last_upgrade_result.success else gun.upgrade==51),"current50 failure necessarily drops to49or48")
	for boundary in [50,51]:
		for loss in [1,2]:
			gun.upgrade=boundary;Catalog.normalize_enhancement(gun)
			var kept:Array=gun.affixes.duplicate(true);gun.affix_locks=[4]
			var probability:float=bank.cost_preview(state,uid).success_rate
			for counter in range(1000):
				var rng:=RandomNumberGenerator.new();rng.seed=absi(uid.hash())+(counter+1)*130363+1101
				if rng.randf()>=probability and rng.randi_range(1,2)==loss:bank._roll_counter=counter;break
			bank.upgrade_item(state,uid)
			check(gun.upgrade==boundary-loss and bank.cost_preview(state,uid).drop_floor==0,"50/51 boundary failure drops exact1or2 without artificial floor")
			check(gun.affixes==kept and gun.affix_locks==[4],"dropping below50 preserves earned fifth affix and its locked value")
	gun.upgrade=79;Catalog.normalize_enhancement(gun);bank.warehouse.append(state._entry("protection_card",1000,5))
	coins=bank.credits;var cards:int=bank.material_count(state,"protection_card")
	batch=bank.upgrade_item_batch(state,uid,true)
	check(batch.attempts==10 and batch.levels_lost==0 and batch.successes+batch.failures==10,"protected batch preserves levels on failures")
	check(coins-bank.credits==batch.credits_spent and cards-bank.material_count(state,"protection_card")==batch.cards_spent,"batch charges exact cards only from failed attempts")
	gun.upgrade=99;Catalog.normalize_enhancement(gun);bank.warehouse=[state._entry("protection_card",50,5)]
	for counter in range(1000):
		var rng:=RandomNumberGenerator.new();rng.seed=absi(uid.hash())+(counter+1)*130363+1101
		if rng.randf()>=0.36:bank._roll_counter=counter;break
	batch=bank.upgrade_item_batch(state,uid,true)
	check(batch.attempts==1 and batch.failures==1 and batch.cards_spent==50 and batch.levels_lost==0 and batch.message.contains("保护卡不足"),"batch consumes failed protection then stops before next insufficient-card attempt")
	gun.upgrade=100;Catalog.normalize_enhancement(gun);before=state.serialize();funds=bank.serialize()
	check(bank.upgrade_item_batch(state,uid).attempts==0 and state.serialize()==before and bank.serialize()==funds,"maxed batch is immutable")
func downgrade_slots():
	var state:SurvivalState=empty();var bank:ExpeditionState=economy()
	var gun:Dictionary=equip(state,"m4a1","weapon",80)
	for id in ["plugin_damage","plugin_speed","plugin_range","plugin_crit","plugin_reload"]:
		state.add_item(id);var chip:Dictionary=state.inventory.back()
		check(state.install_plugin(gun.uid,chip.uid).begins_with("已安装"),"rainbow gun accepts original five distinct chips")
	var original:Array=gun.plugin_instances.duplicate(true)
	for counter in range(1000):
		var rng:=RandomNumberGenerator.new();rng.seed=absi(str(gun.uid).hash())+(counter+1)*130363+1101
		if rng.randf()>=0.55 and rng.randi_range(1,2)==1:bank._roll_counter=counter;break
	check(bank.upgrade_item(state,gun.uid).contains("强化失败") and gun.upgrade==79 and gun.rarity==5,"actual failed rainbow attempt downgrades80to79")
	check(gun.plugin_instances==original and gun.plugins.size()==5 and state.plugin_capacity(gun)==5,"quality downgrade preserves all five chip UIDs and instances with retained occupied capacity")
	var bare:Dictionary=gun.duplicate(true);bare.plugins=[];bare.plugin_instances=[]
	check(Catalog.weapon_stats(gun).damage>Catalog.weapon_stats(bare).damage and Catalog.weapon_stats(gun).cooldown<Catalog.weapon_stats(bare).cooldown,"all retained chip abilities remain active after downgrade")
	var restored:SurvivalState=State.new();restored.deserialize(JSON.parse_string(JSON.stringify(state.serialize())))
	check(restored.get_active_weapon().plugins.size()==5 and restored.plugin_capacity(restored.get_active_weapon())==5,"retained fifth chip survives saved downgrade")
	var detached_uid:String=str(gun.plugin_instances[4].uid)
	check(state.remove_mod(gun.uid,"plugin_4").begins_with("已卸下") and state.plugin_capacity(gun)==4,"after detach red gun returns to four natural slots")
	var before:Dictionary=state.serialize()
	check(state.install_plugin(gun.uid,detached_uid).contains("槽已满") and state.serialize()==before,"retention cannot be exploited to add a new fifth chip slot")
	state.add_item("tech_core");var core:Dictionary=state.inventory.back()
	check(state.use_item(core.uid).contains("已解锁") and state.install_plugin(gun.uid,detached_uid).begins_with("已安装") and gun.plugins.size()==5,"exploration core permanently unlocks red fifth slot for reinstall")
func storage():
	var state:SurvivalState=empty();state.auto_organize=false
	var bag:Dictionary=equip(state,"light_pack","backpack");bag.affixes=[]
	var rig:Dictionary=equip(state,"light_rig","rig");rig.affixes=[]
	state.add_item("ammo_9mm",10);var ammo:Dictionary=state.inventory.back();var old_row:int=ammo.grid_y
	state.add_item("plugin_grid");var chip:Dictionary=state.inventory.back();chip.plugin_affixes=[{"id":"hauler","value":1.0,"rarity":0}]
	var chip_uid:String=chip.uid
	check(state.install_plugin(bag.uid,chip_uid).begins_with("已安装") and state.backpack_grid_size()==Vector2i(8,8),"capacity chip adds two real backpack rows")
	check(ammo.grid_y==old_row+2 and valid(state),"manual rig contents move with changed bag origin")
	for y in range(8):
		for x in range(8):
			var filler:Dictionary=state._entry("tech_core",1,0);filler.grid_x=x;filler.grid_y=y;state.inventory.append(filler)
	var before:Dictionary=state.serialize()
	check(state.remove_mod(bag.uid,"plugin_grid").contains("格子不足") and state.serialize()==before,"filled expansion chip cannot be removed and swallow grid items")
	state.auto_organize=true;state.remove_item("tech_core",17)
	check(state.remove_mod(bag.uid,"plugin_grid").begins_with("已卸下") and state.backpack_grid_size()==Vector2i(8,6) and state.get_item(chip_uid).chip_group=="storage" and valid(state),"after freeing space capacity chip returns intact atomically")
	var big:Dictionary=state.receive_and_equip({"id":"cargo_pack","qty":1,"upgrade":0,"progression_version":1},"backpack")
	check(big.ok and state.backpack_grid_size()==Vector2i(16,14) and valid(state),"larger16x14 pack replaces old pack directly")
	var large:Dictionary=state.get_equipped("backpack");large.affixes=[]
	check(state.receive_and_equip({"id":"siege_rig","qty":1,"upgrade":0,"progression_version":1},"rig").ok and state.rig_grid_size()==Vector2i(14,5),"larger rig actual independent area")
	state.add_item("tech_core",80);before=state.serialize()
	check(not state.receive_and_equip({"id":"light_pack","qty":1},"backpack").ok and state.serialize()==before,"too-small replacement cannot lose any items")
	var bank:ExpeditionState=economy();large=state.get_equipped("backpack");large.upgrade=50;large.affixes=[{"id":"storage_rows","value":4,"rarity":6}]
	state.auto_sort();var row_count:int=state.backpack_grid_size().y
	check(row_count==18,"storage affix increases actual row count")
	var saved:Dictionary=state.serialize();var restored:SurvivalState=State.new();restored.deserialize(saved)
	check(restored.backpack_grid_size()==Vector2i(16,18) and restored.rig_grid_size()==Vector2i(14,5) and valid(restored),"larger grids and row affix survive save without lost entries")
	var crowded:SurvivalState=empty();var box:Dictionary=equip(crowded,"light_pack","backpack",50);box.affixes=[{"id":"storage_rows","value":2,"rarity":3}]
	crowded.auto_organize=false
	for y in range(8):
		for x in range(8):
			var filler:Dictionary=crowded._entry("tech_core",1,0);filler.grid_x=x;filler.grid_y=y;crowded.inventory.append(filler)
	var replacement:Dictionary=box.duplicate(true);replacement.affixes=[];var wallet:int=bank.credits;before=crowded.serialize();var serial:Dictionary=bank.serialize()
	check(not bank._apply_item_transaction(crowded,box.uid,replacement,{"credits":999,"materials":{}}) and crowded.serialize()==before and bank.serialize()==serial and bank.credits==wallet,"capacity-reducing affix transaction rejects before charging or removing rows")
	var observed:bool=false
	for counter in range(30):
		var probe:SurvivalState=State.new();probe.deserialize(before);var trial:ExpeditionState=economy();trial._roll_counter=counter
		var untouched:Dictionary=probe.serialize();var unchanged:Dictionary=trial.serialize()
		var result:String=trial.reroll_item_all(probe,box.uid,[])
		if result.contains("新容量"):
			check(probe.serialize()==untouched and trial.serialize()==unchanged,"public storage wash fails atomically without charging or advancing random sequence")
			observed=true;break
	check(observed,"capacity-losing random wash follows the tested rollback path")
func groups():
	var hosts:Dictionary={"ranged":"m4a1","melee":"machete","armor":"vest","storage":"cargo_pack"}
	var chips:Dictionary={"ranged":"plugin_damage","melee":"plugin_blade","armor":"plugin_shield","storage":"plugin_grid"}
	for group in hosts:
		for other in chips:
			check(Catalog.plugin_compatible({"id":hosts[group]},chips[other])==(group==other),"four chip groups reject cross-class installation")
		var chip:Dictionary={"id":chips[group],"rarity":6};Catalog.normalize_plugin(chip)
		check(Catalog.plugin_group(chip)==group and chip.plugin_affixes.size()==7,"rainbow group has seven valid initial rows")
		for row in chip.plugin_affixes:check(row.id in Catalog.plugin_affix_pool(chip) and row.rarity==0,"new group row belongs to its own pool and starts white")
	var old:Dictionary={"id":"crowbar","qty":1,"rarity":5,"upgrade":25,"progression_version":1,"plugins":["plugin_damage"],"plugin_instances":[{"id":"plugin_damage","rarity":0,"plugin_affixes":[{"id":"power","value":0.47}]}]}
	var before:float=31.0
	Catalog.normalize_enhancement(old)
	check(old.plugin_instances[0].chip_group=="melee" and old.plugin_instances[0].legacy_host_group and old.plugin_instances[0].plugin_affixes[0].value==0.47,"old installed attack chip migrates with melee host and exact values")
	check(Catalog.plugin_compatible(old,"plugin_damage",old.plugin_instances[0]) and Catalog.weapon_stats(old).damage>before,"old installed melee chip still contributes real damage")
	var legacy_state:SurvivalState=empty();old.uid="old_melee";legacy_state.receive_and_equip(old,"weapon")
	check(legacy_state.remove_mod("old_melee","plugin_damage").begins_with("已卸下"),"legacy host-bound chip may detach normally")
	var detached:Dictionary=legacy_state.inventory.filter(func(i):return i.id=="plugin_damage")[0]
	var other:Dictionary=equip(legacy_state,"machete","secondary",25)
	check(Catalog.plugin_group(detached)=="melee" and detached.qty==1 and legacy_state.install_plugin(other.uid,detached.uid).begins_with("已安装") and legacy_state.get_item(detached.uid).is_empty(),"detached legacy chip keeps its melee compatibility instead of reverting to ranged")
	var old_bag:Dictionary={"id":"hiking_pack","qty":1,"rarity":5,"plugins":["plugin_armor"],"plugin_instances":[{"id":"plugin_armor","rarity":0,"plugin_affixes":[{"id":"armor","value":0.2}]}]}
	Catalog.normalize_enhancement(old_bag)
	check(old_bag.plugin_instances[0].chip_group=="storage" and Catalog.enhancement_stats(old_bag).armor_add>=0.26,"old defense chip on backpack keeps all protection")
	var count:int=0
	for data in Catalog.items().values():
		if data.kind=="melee":count+=1
	check(count>=10,"ten distinct melee models are available")
func ammunition():
	var state:SurvivalState=empty();var bank:ExpeditionState=economy()
	equip(state,"glock17","weapon",0);equip(state,"mp5","secondary",0);equip(state,"cargo_pack","backpack",0)
	check(bank.set_ammo_target("weapon",23).contains("已保存") and bank.set_ammo_target("secondary",77).contains("已保存"),"custom reserve target saved per weapon slot")
	var quote:Dictionary=bank.ammo_purchase_quote(state)
	check(quote.ok and quote.rounds==147,"same-caliber two slots aggregate23+77reserve plus47loaded")
	var money:int=bank.credits;var purchased:Dictionary=bank.buy_needed_ammo(state)
	check(purchased.ok and state.count_ammo("ammo_9mm",0)==100 and state.get_equipped("weapon").ammo==17 and state.get_equipped("secondary").ammo==30,"purchase fills exact configured reserve and both magazines")
	check(money-bank.credits==quote.credits and bank.ammo_purchase_quote(state).rounds==0,"configured quote remains atomic and repeated completion buys nothing")
	var reloaded:ExpeditionState=Economy.new();reloaded.deserialize(bank.serialize())
	check(reloaded.ammo_targets==bank.ammo_targets and reloaded.ammo_target(state,"secondary")==77,"targets persist across save")
	state.remove_item("ammo_9mm",100);bank.warehouse=[state._entry("ammo_9mm",200,0)]
	var restock:Dictionary=bank.restock_ammo(state)
	check(restock.full and restock.moved_rounds==100 and state.count_ammo("ammo_9mm",0)==100,"warehouse restock follows same custom target")
	var before:Dictionary=bank.serialize()
	check(bank.set_ammo_target("legs",20).contains("请选择") and bank.set_ammo_target("weapon",10000).contains("请选择") and bank.serialize()==before,"invalid targets cannot mutate saved configuration")
	bank.set_ammo_target("weapon",0);bank.set_ammo_target("secondary",0)
	check(bank.ammo_purchase_quote(state).rounds==0 and state.count_ammo("ammo_9mm",0)==100,"zero target never discards existing excess rounds")
func history():
	var bank:ExpeditionState=economy()
	for index in range(1,121):check(bank.record_result({"raid_id":index,"zone":"dam","success":index%2==0,"loot_value":index*10}),"new raid record accepted")
	check(bank.history.size()==100 and bank.history[0].raid_id==120 and bank.history.back().raid_id==21,"history newest first capped at100")
	var before:Dictionary=bank.serialize()
	check(not bank.record_result({"raid_id":1}) and not bank.record_result({"raid_id":120}) and not bank.record_result({}) and bank.serialize()==before,"dedupe includes evicted IDs and invalid records do not mutate")
	var restored:ExpeditionState=Economy.new();restored.deserialize(JSON.parse_string(JSON.stringify(bank.serialize())))
	check(restored.history.size()==100 and not restored.record_result({"raid_id":1}) and not restored.record_result({"raid_id":120}),"history cap ordering and global dedupe survive save")
	check(restored.record_result({"raid_id":121,"success":true}) and restored.history[0].raid_id==121,"new post-load record appears first")
	var duplicate:Dictionary=bank.serialize();duplicate.history=[{"raid_id":99,"loot_value":7},{"raid_id":99,"loot_value":2},{"raid_id":98,"loot_value":1}]
	restored.deserialize(duplicate)
	check(restored.history.size()==2 and restored.history[0].loot_value==7 and not restored.record_result({"raid_id":99}),"corrupt duplicate saved history is repaired by keeping newest record")
func skills():
	var state:SurvivalState=empty();state.skills={"carry":2,"melee":3,"speed":4,"recovery":5};state.skill_points=7
	var legacy:Dictionary=state.serialize();legacy.erase("progression_mode");legacy.erase("skill_schema")
	var raid:SurvivalState=State.new();raid.deserialize(legacy,"extraction")
	check(raid.skills=={"health":2,"stamina":3,"speed":4,"recovery":5} and raid.skill_points==7,"old carry/melee migrate to health/stamina while speed/recovery remain corresponding")
	check(raid.max_health()==120 and raid.max_stamina()==145 and is_equal_approx(raid.move_speed(),1.2),"extraction point effects are real")
	raid.health=115;raid.stamina=140;var saved:Dictionary=raid.serialize();var restored:SurvivalState=State.new();restored.deserialize(saved,"extraction")
	check(restored.skills==raid.skills and restored.health==115 and restored.stamina==140,"new skill schema reload does not remap or clip enhanced limits")
	raid.skill_points=100
	for key in raid.skill_definitions():
		for step in range(22):raid.upgrade_skill(key)
		check(raid.skills[key]==(20 if key=="health" else 5),"extraction health caps20 and other skills cap5")
	check(raid.max_health()==300 and raid.max_stamina()==175,"max health300 and stamina175")
	raid.health=130;raid.add_item("medkit");var med:Dictionary=raid.inventory.back();check(raid.use_item(med.uid).begins_with("已使用") and raid.health>130 and raid.health<=300,"medicine works above100 up to actual max")
	raid.health=299;raid.stamina=174;raid.buffs.regeneration={"name":"test","remaining":10.0};raid.tick(2,false,false)
	check(raid.health==300 and raid.stamina==175,"regen caps at mode-aware maxima")
	var classic:SurvivalState=State.new();classic.deserialize(legacy,"classic")
	check(classic.skills==state.skills and classic.max_health()==100 and classic.max_stamina()==100 and classic.capacity()==26,"classic original carry progression unchanged")
	var dungeon:SurvivalState=State.new();dungeon.deserialize(legacy,"dungeon")
	check(dungeon.skill_definitions().is_empty() and dungeon.max_health()==100 and dungeon.max_stamina()==100 and is_equal_approx(dungeon.move_speed(),1.0),"dungeon excludes extraction/classic skill bonuses")
func shops():
	var state:SurvivalState=empty();var bank:ExpeditionState=economy()
	for id in Catalog.items():
		var data:Dictionary=Catalog.items()[id]
		if data.kind in ["attachment","plugin"] or id=="tech_core":
			check(not Economy.shop_offers().has(id),"restricted part absent from shop "+id)
			var before:Dictionary=bank.serialize();var carried:Dictionary=state.serialize()
			check(not bank.buy_item(state,id).begins_with("购买完成") and not bank.buy_for_slot(state,id,"weapon").ok and bank.serialize()==before and state.serialize()==carried,"restricted part cannot be bought through stale wrappers "+id)
	Economy._shop_cache["scope_8x"]={"item_id":"scope_8x","qty":1,"price":1,"station":""};Economy._shop_cache_version=0
	check(not Economy.shop_offers().has("scope_8x"),"old cached attachment offers purged")
	var start:int=Time.get_ticks_usec()
	for index in range(10000):Economy.shop_offers()
	check(Time.get_ticks_usec()-start<300000,"warm cached shop remains fast after denylist")
