extends "res://tests/test_auto_enhancement40.gd"

func run():
	quotes()
	outcomes()
	stats_and_old_saves()
	print("ENHANCEMENT_REBALANCE ",checks," checks / ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

func quotes() -> void:
	for level in [0,1,2,9,10,19,25,49,50,59,60,80,99,100]:
		var weapon := Fixture.new(level,"scar_h")
		var melee := Fixture.new(level,"spear")
		for fixture in [weapon,melee]:
			var quote: Dictionary = fixture.economy.cost_preview(fixture.state,fixture.selected_uid)
			check(is_equal_approx(float(quote.success_rate),float(100-level)/100.0),"weapon rate at +%d"%level)
			var cards := 1+floori(float(level)/10.0) if level<100 else 0
			check(quote.protection_cards==cards and quote.max==(level==100),"weapon protection quote at +%d"%level)
		if level==0:continue
		var armor := Fixture.new()
		var entry := armor.state._entry("vest",1,0)
		entry.upgrade=level; C.normalize_enhancement(entry)
		check(armor.state.receive_and_equip(entry,"vest").ok,"borrow vest for quote")
		var quote: Dictionary = armor.economy.cost_preview(armor.state,entry.uid)
		var rate: float = 1.0 if level<50 else maxf(0.36,0.85-float(level-50)*0.01)
		check(is_equal_approx(float(quote.success_rate),rate),"armor success keeps old curve at +%d"%level)
		if level>=50 and level<100:
			check(quote.protection_cards==1+floori(float(level)/10.0) and quote.drop_two_chance==0.0 and quote.retain_chance==0.5,"armor retains or loses one level")

func outcomes() -> void:
	for loss in [0,1]:
		var f := Fixture.new(19,"scar_h")
		f.force_next(false,loss)
		var before: int = f.economy.credits
		var cost := f.price()
		check("强化失败" in f.economy.upgrade_item(f.state,f.selected_uid),"weapon actually executes failure branch %d"%loss)
		check(f.level()==19-loss and before-f.economy.credits==cost and f.economy.last_upgrade_result.dropped==(loss>0),"failure charges attempted quote then retains or drops %d"%loss)
		check(f.price()==E.enhancement_cost_at_level("scar_h",19-loss),"current quote follows result %d"%loss)
	var low := Fixture.new(1,"spear")
	low.force_next(false,1)
	check(low.economy.cost_preview(low.state,low.selected_uid).drop_two_chance==0.0,"floor-adjusted quote shows no two-level loss at +1")
	low.economy.upgrade_item(low.state,low.selected_uid)
	check(low.level()==0,"failure cannot fall below +0")
	var single := Fixture.new(59,"scar_h")
	var batch := Fixture.new(59,"scar_h")
	batch.add_cards(50)
	batch.economy.deserialize(batch.economy.serialize())
	single.state.deserialize(batch.state.serialize())
	single.economy.deserialize(batch.economy.serialize())
	var wallet: int = batch.economy.credits
	var result: Dictionary = batch.economy.upgrade_item_batch(batch.state,batch.selected_uid,true,10)
	for attempt in range(int(result.attempts)):single.economy.upgrade_item(single.state,single.selected_uid,true)
	check(result.attempts>0 and result.credits_spent==wallet-batch.economy.credits,"batch counts real payments")
	var batches := [batch.state.serialize(),batch.economy.serialize()]
	var singles := [single.state.serialize(),single.economy.serialize()]
	var mismatches: Array[String] = []
	for index in range(2):
		for key in batches[index]:
			if batches[index][key]!=singles[index][key]:mismatches.append(str(key))
	check(mismatches.is_empty(),"batch exactly matches single paid sequence with a changing quote: "+str(mismatches))

func stats_and_old_saves() -> void:
	for id in ["scar_h","spear"]:
		var base := C.weapon_stats({"id":id})
		var level := C.weapon_stats({"id":id,"upgrade":50})
		check(is_equal_approx(float(level.damage),float(base.damage)*(1.0+(50.0*0.045+25.0*0.025)*2.0/3.0)),"damage scales only the level bonus "+id)
		check(is_equal_approx(float(level.cooldown),float(base.cooldown)*0.80) and is_equal_approx(float(level.crit_chance),0.10),"cooldown and crit level bonus scaled "+id)
		var affix := {"id":"damage","rarity":4,"value":0.30}
		var rolled := C.weapon_stats({"id":id,"upgrade":50,"affixes":[affix]})
		var fixed_damage := 7.8 if id=="scar_h" else 10.8
		check(is_equal_approx(float(rolled.damage),float(level.damage)+fixed_damage) and affix.value==0.30,"weapon affix halves at application only "+id)
	var armor := C.enhancement_stats({"id":"vest","upgrade":20,"affixes":[{"id":"armor","value":0.06}]})
	check(is_equal_approx(float(armor.armor_add),0.32) and is_equal_approx(float(armor.armor_rating_flat),15.0),"armor roll adds points separately from the level bonus")
	var ranged := {"id":"plugin_damage","plugin_affixes":[{"id":"damage","rarity":4,"value":0.30}]}
	var melee := {"id":"plugin_blade","plugin_affixes":[{"id":"damage","rarity":4,"value":0.30}]}
	var defense := {"id":"plugin_armor","plugin_affixes":[{"id":"armor","rarity":4,"value":0.06}]}
	var ranged_copy := ranged.duplicate(true)
	var melee_copy := melee.duplicate(true)
	melee_copy.plugin_affixes[0].id="melee_impact"
	C.normalize_plugin(ranged_copy)
	C.normalize_plugin(melee_copy)
	var ranged_roll := snappedf(float(ranged_copy.plugin_affixes[0].value)*26.0,.01)
	var melee_roll := snappedf(float(melee_copy.plugin_affixes[0].value)*36.0,.01)
	check(is_equal_approx(float(C.plugin_stats(ranged).damage_flat),18.0+ranged_roll) and is_equal_approx(float(C.plugin_stats(melee).damage_flat),18.0+melee_roll),"ranged and melee chips preserve core plus half roll")
	var defense_copy := defense.duplicate(true)
	C.normalize_plugin(defense_copy)
	var armor_roll := snappedf(float(defense_copy.plugin_affixes[0].value)*125.0,.01)
	check(is_equal_approx(float(C.plugin_stats(defense).armor_rating_flat),30.0+armor_roll),"defense chip preserves core plus half roll")
	check(C.plugin_description(ranged).contains("+18 点") and not C.plugin_description(ranged).contains("%") and ranged.plugin_affixes[0].value==0.30,"chip text shows effective value and raw roll survives")
	var f := Fixture.new()
	var pack := f.state._entry("light_pack",1,0)
	var chip := {"id":"plugin_grid","plugin_affixes":[{"id":"storage_rows","rarity":6,"value":4.0}],"plugin_locks":[0]}
	pack.plugins=["plugin_grid"];pack.plugin_instances=[chip];pack.grid_x=-1;pack.grid_y=-1
	f.state.inventory.append(pack);f.state.equipped.backpack=pack.uid
	check(is_equal_approx(float(C.plugin_stats(chip).grid_rows_add),4.0) and C.storage_grid(pack)==Vector2i(8,10),"storage affix halves then sums with natural expansion")
	for y in range(12):
		for x in range(8):
			var item := f.state._entry("bandage",1,0)
			item.grid_x=x;item.grid_y=y;f.state.inventory.append(item)
	var old := f.state.serialize()
	var reloaded := S.new()
	reloaded.deserialize(old,"extraction")
	check(reloaded.inventory.size()==old.inventory.size() and reloaded.overflow_items().size()==16,"old full bag preserves 16 overflow items")
	var saved_chip: Dictionary = reloaded.get_equipped("backpack").plugin_instances[0]
	check(saved_chip.plugin_affixes[0].value==4.0 and saved_chip.plugin_locks==[0],"storage roll and lock survive old save")
	var saved := reloaded.serialize()
	reloaded.deserialize(saved,"extraction")
	check(reloaded.backpack_grid_size()==Vector2i(8,10) and reloaded.overflow_items().size()==16,"next load does not halve or remove items again")
