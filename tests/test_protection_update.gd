extends "res://tests/test_auto_enhancement40.gd"

const Raids = preload("res://scripts/raid_catalog.gd")
var game
var folder := "/tmp/homeward-protection-update-%d"%OS.get_process_id()

func run() -> void:
	test_payments()
	test_drop_rates()
	await test_sandbox_and_live_drops()
	print("PROTECTION_UPDATE %d checks / %d failures"%[checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func test_payments() -> void:
	for level in [0,1,9,10,19,49,50,59,80,99]:
		for success in [true,false]:
			if not success and level==0:continue
			var f := Fixture.new(level,"scar_h")
			var required := 1+floori(float(level)/10.0)
			f.add_cards(100)
			var coins: int=f.economy.credits
			f.force_next(success)
			f.economy.upgrade_item(f.state,f.selected_uid,true)
			check(f.economy.material_count(f.state,"protection_card")==100-required,"every checked attempt consumes its cards at +%d %s"%[level,success])
			check(f.level()==level+int(success),"protection preserves failed levels at +%d"%level)
			check(coins-f.economy.credits==f.economy.last_upgrade_result.paid and f.economy.last_upgrade_result.cards_consumed==required,"paid attempt reports exact ledger")
	var f := Fixture.new(0)
	f.economy.upgrade_item(f.state,f.selected_uid,true)
	check(f.level()==0 and f.economy._roll_counter==0,"guaranteed checked attempt also requires a card")
	f.add_cards(100)
	f.economy.credits=0
	var old_state := f.state.serialize()
	var old_bank := f.economy.serialize()
	f.economy.upgrade_item(f.state,f.selected_uid,true)
	check(f.state.serialize()==old_state and f.economy.serialize()==old_bank,"insufficient coins spend neither cards nor random counter")
	f.economy.credits=1000000000
	f.state.equipped.weapon=""
	old_state=f.state.serialize();old_bank=f.economy.serialize()
	f.economy.upgrade_item(f.state,f.selected_uid,true)
	check(f.state.serialize()==old_state and f.economy.serialize()==old_bank,"unequipped target cannot consume cards")
	for loss in [0,1]:
		f=Fixture.new(19)
		f.force_next(false,loss)
		f.economy.upgrade_item(f.state,f.selected_uid)
		check(f.level()==19-loss,"unprotected outcome is retain or one-level loss")
	var armor := Fixture.new()
	var item: Dictionary=armor.state._entry("vest",1,0)
	armor.state.receive_and_equip(item,"vest")
	armor.selected_uid=item.uid
	armor.add_cards(1)
	armor.economy.upgrade_item(armor.state,armor.selected_uid,true)
	check(C.progression_level(armor.state.get_item(item.uid))==1 and armor.economy.material_count(armor.state,"protection_card")==0,"guaranteed armor success consumes one checked card")
	for level in [50,80,99]:
		var quote: Dictionary=armor.economy.cost_preview(armor.state,armor.selected_uid)
		armor.state.get_item(item.uid).upgrade=level
		C.normalize_enhancement(armor.state.get_item(item.uid))
		quote=armor.economy.cost_preview(armor.state,armor.selected_uid)
		check(quote.drop_two_chance==0 and quote.drop_one_chance==.5 and quote.retain_chance==.5,"armor failure has two one-step outcomes")

func test_drop_rates() -> void:
	for map_id in ["dam","lab","harbor","hell","heaven"]:
		var map_bonus: int=["dam","lab","harbor","hell","heaven"].find(map_id)
		for tier in Raids.available_tiers(map_id):
			var variant := "satan" if map_id=="hell" else "michael" if map_id=="heaven" else "breaker"
			var final_boss: bool=map_id in ["hell","heaven"]
			var early_black: bool=not final_boss and tier=="black"
			var minimum := (5 if final_boss else 0 if early_black else 1)+map_bonus
			var maximum := (15 if final_boss else 5)+map_bonus
			var bonuses := 0
			var valid := true
			var random := RandomNumberGenerator.new()
			random.seed=(map_id+":"+str(tier)).hash()
			for index in range(10000):
				var drops: Array=Raids.boss_protection_loot(map_id,str(tier),variant,random)
				var count := 0 if drops.is_empty() else int(drops[0].qty)
				valid=valid and count>=minimum and count<=maximum
				if count>minimum:bonuses+=1
			check(valid,"protection count range "+map_id+" "+str(tier))
			check(absf(float(bonuses)/10000.0-float(Raids.map_loot_profile(map_id,str(tier)).red_chance))<.01,"protection bonus uses matching red probability "+map_id+" "+str(tier))
	var rng := RandomNumberGenerator.new()
	for index in range(200):
		var ordinary: Array=Raids.boss_protection_loot("hell","no_return","hell_brute",rng)
		check(ordinary.size()==1 and ordinary[0].qty>=4 and ordinary[0].qty<=8,"ordinary hell boss adds three to the ordinary floor")
	for depth in range(1,Raids.MAX_NO_RETURN_DEPTH+1):
		for variant in ["hell_brute","satan"]:
			var map_floor := 8 if variant=="satan" else 4
			var map_ceiling := 18 if variant=="satan" else 8
			var minimum := 100
			var maximum := 0
			rng.seed=6600+depth
			for index in range(400):
				var cards := Raids.boss_protection_loot("hell","no_return",variant,rng,depth)
				var amount:=0 if cards.is_empty() else int(cards[0].qty)
				minimum=mini(minimum,amount)
				maximum=maxi(maximum,amount)
			check(minimum==map_floor+depth and maximum==map_ceiling+depth,"numbered protection card minimum and bonus increase by %d for %s"%[depth,variant])

func test_sandbox_and_live_drops() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	await process_frame
	game.start_profile(1,false,"保护卡测试")
	game.skip_tutorial()
	game.hud.close_panels()
	game.audio.set_process(false)
	game.audio.sounds.clear()
	for voice in game.audio.music_players:
		voice.stop();voice.stream=null
	game.audio.music_cache.clear()
	check(game.save_game(false),"temporary test profile saves before sandbox")
	var formal := FileAccess.get_file_as_string(game.save_path)
	check(game.authenticate_test_access("aftertide-dev"),"test password accepted")
	game.open_test_sandbox()
	check(game.test_sandbox_active() and game.expedition.material_count(game.state,"protection_card")==99999,"sandbox owns exactly 99999 cards")
	check(game.expedition.warehouse.filter(func(e):return e.id=="protection_card").all(func(e):return e.qty<=game.state.catalog.protection_card.stack_max),"test cards obey normal stack size")
	var parts := {}
	var part_grades := {}
	for item: Dictionary in game.expedition.warehouse:
		if C.items()[item.id].kind!="attachment":continue
		parts[item.id]=item
		part_grades[C.quality_tier(item)]=true
	for id: String in C.items():
		if C.items()[id].kind!="attachment":continue
		check(parts.has(id) and parts[id].rarity==C.attachment_rarity(id) and not C.enhancement_eligible(parts[id]),"sandbox stores the native unupgradeable attachment "+id)
	check(part_grades.size()==4 and part_grades.has(0) and part_grades.has(3) and part_grades.has(5) and part_grades.has(6),"warehouse shows all four native attachment grades")
	check_test_loadouts()
	for id in ["reaper_scythe","angel_sword"]:
		var samples: Array=game.expedition.warehouse.filter(func(e):return e.id==id and e.upgrade==100)
		check(samples.size()==1,"one full relic sample "+id)
		if samples.is_empty():continue
		var sample: Dictionary=samples[0]
		var chips: Array=C.installed_plugins(sample)
		var ids := {}
		check(sample.affixes.size()==5 and sample.affixes.all(func(a):return a==game.test_lab._best_affix(str(a.id))),"relic has five optimal rainbow rolls")
		for chip: Dictionary in chips:
			ids[str(chip.id)]=true
			check(C.plugin_compatible(sample,str(chip.id),chip) and chip.rarity==6,"relic core is compatible rainbow")
			check(chip.plugin_affixes.size()==7 and chip.plugin_affixes.all(func(a):return a==game.test_lab._best_affix(str(a.id))),"relic core has optimal rainbow rolls")
		check(chips.size()==5 and ids.size()==5 and sample.attachments.is_empty(),"five legal unique melee cores")
	game.save_game(false)
	check(FileAccess.get_file_as_string(game.save_path)==formal,"sandbox does not write its inventory to disk")
	game.exit_test_sandbox()
	check(not game.test_sandbox_active() and game.expedition.material_count(game.state,"protection_card")==0 and FileAccess.get_file_as_string(game.save_path)==formal,"formal profile restored without test cards")
	game.hud.close_panels()
	game.world.generate_zone("hell",42)
	game.player_pos=game.world.spawn_position
	game.in_raid=true
	game.raid_tier="no_return"
	for depth in [Raids.MAX_NO_RETURN_DEPTH-1,Raids.MAX_NO_RETURN_DEPTH]:
		game.raid_depth=depth
		var enemy := {"id":"protection_live_test_%d"%depth,"kind":"boss","boss_variant":"satan","boss_form":2,"health":0.0,"pos":game.player_pos+Vector2(30,0),"loadout":[{"id":"protection_card","qty":50,"rarity":5}],"loot_dropped":false}
		var rng := RandomNumberGenerator.new()
		rng.seed=game.world_seed^str(enemy.id).hash()
		var expected: Array=Raids.boss_protection_loot("hell","no_return","satan",rng,depth)
		game._raid_enemy_loot(enemy)
		var bag_id := "raid_bag_%d_%s"%[game.world_seed,enemy.id]
		var bags: Array=game.world.objects.filter(func(e):return e.get("id","")==bag_id)
		check(bags.size()==1,"real boss death creates one bag at rank %d"%depth)
		if not bags.is_empty():
			var cards: Array=bags[0].contents.filter(func(e):return e.id=="protection_card")
			check(cards.size()==1 and cards[0].qty==expected[0].qty and cards[0].qty>=8+depth,"real final-boss roll includes the protection floor at rank %d"%depth)
			var reds: Array=bags[0].contents.filter(func(e):return GameCatalog.quality_tier(e)==5 and GameCatalog.items()[e.id].kind=="collectible")
			check(reds.size()==1,"second-form final boss still guarantees a red collectible at rank %d"%depth)
		game._raid_enemy_loot(enemy)
		check(game.world.objects.filter(func(e):return e.get("id","")==bag_id).size()==1,"repeated boss death does not duplicate protection")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop();voice.stream=null
	game.audio.sounds.clear();game.audio.music_cache.clear()
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame

func check_test_loadouts() -> void:
	check(game.expedition.no_return_unlocked_rank==Raids.MAX_NO_RETURN_DEPTH,"test mode unlocks every numbered depth")
	for slot: String in game.state.equipped:
		var worn: Dictionary = game.state.get_equipped(slot)
		check(full_grade(worn,6,100),"worn rainbow piece "+slot)
		if worn.is_empty():continue
		var comparison_id: String = C.BEST_RIFLE_ID if slot=="weapon" else worn.id
		var red: Array = game.expedition.warehouse.filter(func(entry):return entry.id==comparison_id and int(entry.rarity)==5)
		check(red.size()==1 and full_grade(red[0],5,50),"warehouse has the original red comparison piece "+slot)
		if slot in ["weapon","secondary"]:
			var reserves: int = game.state.count_ammo(C.items()[worn.id].ammo_type,6)
			check(worn.ammo>0 and worn.ammo_rarity==6 and worn.preferred_ammo_rarity==-1 and reserves>0,"loaded and reserve rainbow ammunition with strongest available selection "+slot)
			var preset: Dictionary = game.test_lab.GRADUATE_GUNS[worn.id]
			check(worn.attachments==C.PRISM_ATTACHMENTS.merged(preset.get("attachments",{}),true),"all nine configured mounts equipped "+slot)
			if red.size()==1:
				check(red[0].attachments.size()==9 and red[0].attachment_rarities.values().all(func(quality):return quality==5) and red[0].ammo_rarity==5,"matching red mounts and red ammunition "+slot)
	for id: String in C.items():
		if C.items()[id].kind!="plugin":continue
		var samples: Array = game.expedition.warehouse.filter(func(entry):return entry.id==id and entry.rarity==6)
		check(samples.size()==1 and full_chip(samples[0],6),"every loose chip model has a rainbow sample "+id)
	check(game.state.inventory.all(func(entry):return C.quality_tier(entry)==6),"default equipped and carried items show rainbow quality")
	check(game.state.count_item("awaken_stone")==1 and game.state.count_item("meme_dolphin_lulu")==1,"new test items are actually carried")
	var stats: Dictionary = game.player_weapon_stats()
	var red_damage: float = game._weapon_damage_roll(stats,5,1.0).damage
	var prism_damage: float = game._weapon_damage_roll(stats,6,1.0).damage
	check(is_equal_approx(prism_damage,red_damage*2.0),"rainbow ammunition doubles the actual attack damage")

func full_grade(item: Dictionary,quality: int,level: int) -> bool:
	if item.is_empty() or item.rarity!=quality or item.upgrade!=level:return false
	if item.affixes.size()!=5 or not item.affixes.all(func(effect):return effect.rarity==quality):return false
	var chips := C.installed_plugins(item)
	var group := C.equipment_group(item)
	var available := C.items().keys().filter(func(id):return C.items()[id].kind=="plugin" and C.plugin_group({"id":id})==group).size()
	return chips.size()==mini(available,game.state.plugin_capacity(item)) and chips.all(func(chip):return full_chip(chip,quality) and C.plugin_compatible(item,str(chip.id),chip))

func full_chip(chip: Dictionary,quality: int) -> bool:
	return chip.get("rarity",0)==quality and chip.get("plugin_affixes",[]).size()==quality+1 and chip.plugin_affixes.all(func(effect):return effect.rarity==quality)
