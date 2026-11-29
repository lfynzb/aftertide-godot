extends SceneTree

const Insurance := preload("res://scripts/raid_insurance.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks+=1
	if not condition:failures+=1;push_error(description)

func stored(uid: String) -> Dictionary:
	return game.state._item_in(game.expedition.warehouse,uid)

func dressed(slot: String, uid: String) -> bool:
	var item: Dictionary = game.state.get_equipped(slot)
	return item.get("uid","")==uid and int(item.get("grid_x",0))==-1 and int(item.get("grid_y",0))==-1 and stored(uid).is_empty()

func run() -> void:
	var directory := "/tmp/homeward-raid-insurance-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.audio.set_process(false)
	game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1,false,"保险验收").is_empty(),"Initial isolated profile")
	var state: SurvivalState=game.state
	state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	state.set_auto_organize(false)
	game.expedition.credits=2500000
	var balance: int=game.expedition.credits
	check(state.receive_and_equip({"id":"mp5","qty":1,"upgrade":22,"progression_version":1},"weapon").ok,"Insured primary")
	check(state.receive_and_equip({"id":"hiking_pack","qty":1},"backpack").ok,"Worn backpack")
	var gun := state.get_equipped("weapon")
	var gun_uid := str(gun.uid)
	gun.ammo=12
	var original_chip := state._entry("plugin_damage",1,2)
	gun.plugins=[original_chip.id]
	gun.plugin_instances=[original_chip]
	SurvivalState.replace_mounted_attachment(gun,"optic",{"id":"red_dot","rarity":2,"favorite":true})
	var other_gun := state._entry("glock17",1,0)
	var case_row:=SurvivalState.SECURE_FIRST_ROW
	check(state.receive_entry_at(other_gun,Vector2i(0,case_row),false),"Uninsured firearm in the case")
	var medical := state._entry("bandage",1,0)
	check(state.receive_entry_at(medical,Vector2i(2,case_row),false),"Protected medicinal supply")
	var loose := state._entry("medkit",1,0)
	check(state.receive_entry_at(loose,Vector2i(0,0),false),"Ordinary bag contents")
	var entry_value := state.carried_value()
	var quote := Insurance.quote(state,"weapons")
	check(quote.premium==floori(entry_value*.1) and quote.covered.size()==1,"Weapon premium and worn-only coverage")
	game.expedition.credits=int(quote.premium)-1
	game.deploy_raid("dam","normal",0,"weapons")
	check(not game.in_raid and game.expedition.credits==int(quote.premium)-1,"Unaffordable deployment debits nothing")
	game.expedition.credits=balance
	var profile_path: String=game.save_path
	game.save_path=directory
	game.deploy_raid("dam","normal",0,"weapons")
	check(not game.in_raid and game.expedition.credits==balance and game.raid_insurance.is_empty(),"Write failure rolls back insured deployment")
	game.save_path=profile_path

	game.deploy_raid("dam","normal",0,"weapons")
	check(game.in_raid and game.expedition.credits==balance-int(quote.premium),"Deployment debits once")
	check(state.transfer_attachment(other_gun.uid,gun_uid,"optic").ok,"Original attachment can move during the raid")
	check(SurvivalState.mounted_attachment(state.get_item(other_gun.uid),"optic").has(Insurance.PART_MARK),"Moved mount keeps its claim identity")
	state.health = 37.0
	check(game.save_game(false) and game.load_game() and game.in_raid,"Active contract round-trips with the save")
	check(state.health == 37.0, "Loading a raid keeps the saved injuries")
	check(game.raid_insurance.get("kind","")=="weapons","Restored active insurance kind")
	check(game.raid_insurance.get("covered_slots",{}).get(gun_uid,"")=="weapon","Active insurance saves the original equipment slot")
	check(state.get_item(other_gun.uid).has(Insurance.MOUNT_MARKS),"Moved mount identity survives load")
	var history_size: int=game.expedition.history.size()
	game.save_path=directory
	game.return_after_death("保存失败测试")
	check(game.in_raid and dressed("weapon",gun_uid) and game.raid_insurance.kind=="weapons","Write failure rolls back insured settlement")
	check(int(state.get_equipped("weapon").ammo)==12 and state.get_item(other_gun.uid).attachments.get("optic","")=="red_dot","Write failure restores the live ammo and moved attachment without applying recovery")
	check(game.expedition.history.size()==history_size,"Write failure restores the action history")
	game.save_path=profile_path
	game.insurance_retry_after=0
	game.abandon_raid()
	check(state.health == state.max_health(), "Abandoning the raid restores full health")
	var recovered := state.get_equipped("weapon")
	check(not game.in_raid and dressed("weapon",gun_uid) and recovered.get("upgrade",0)==22,"Original gun and enhancement return still worn")
	check(int(recovered.get("ammo",-1))==0,"Insurance restores the gun with an empty magazine")
	check(recovered.get("attachments",{}).get("optic","")=="red_dot" and bool(recovered.get("attachment_favorites",{}).get("optic",false)),"Original mount returns only on the covered gun")
	var chips := GameCatalog.installed_plugins(recovered)
	check(chips.size()==1 and chips[0].uid==original_chip.uid,"Original installed chip UID preserved")
	check(not state.get_item(other_gun.uid).attachments.has("optic"),"Moved part is not duplicated in case")
	check(state.item_is_secured(state.get_item(medical.uid)) and state.get_item(loose.uid).is_empty(),"Case contents survive and ordinary contents are lost")
	check(game.raid_report.insurance_recovered==1 and game.expedition.history[0].insurance_premium==quote.premium,"Report and history record recovery and premium")
	check(game.raid_report.get("insurance_equipped",0)==1 and game.raid_report.secure_groups==2,"Report counts worn equipment separately from secured stacks")
	check(game.raid_report.net_value==int(game.raid_report.carried_value)-entry_value-int(quote.premium),"Returned gear and premium count toward net")
	check(game.save_game(false) and game.load_game() and not game.in_raid,"Claimed report persists")
	check(dressed("weapon",gun_uid) and state.get_active_weapon().get("uid","")==gun_uid,"Reloading the settlement leaves the insured gun equipped and selected")
	var warehouse_count: int=game.expedition.warehouse.size()
	var inventory_count := state.inventory.size()
	game.return_after_death()
	check(game.expedition.warehouse.size()==warehouse_count and state.inventory.size()==inventory_count,"Settled claim cannot duplicate its items")

	check(state.receive_and_equip({"id":"hiking_pack","qty":1},"backpack").ok,"Super insurance pack")
	check(state.receive_and_equip({"id":"tactical_rig","qty":1},"rig").ok,"Super insurance chest rig")
	check(state.receive_and_equip({"id":"ballistic_helmet","qty":1},"helmet").ok,"Super insurance helmet")
	var pack_uid := str(state.equipped.backpack)
	var rig_uid := str(state.equipped.rig)
	var helmet_uid := str(state.equipped.helmet)
	var ordinary := state._entry("ammo_9mm",12,2)
	check(state.receive_entry_at(ordinary,Vector2i(0,1),false),"Super insurance ordinary contents")
	quote=Insurance.quote(state,"super")
	check(quote.covered.size()==4 and quote.premium==floori(state.carried_value()*.2),"Super quote covers the retained weapon and all newly worn gear")
	game.deploy_raid("dam","normal",0,"super")
	check(game.in_raid and dressed("weapon",gun_uid),"The next action deploys with the recovered weapon still equipped")
	game.raid_elapsed=99999.0
	game._tick_raid(.01)
	check(not game.in_raid and dressed("weapon",gun_uid) and dressed("backpack",pack_uid) and dressed("rig",rig_uid) and dressed("helmet",helmet_uid),"Super insurance returns the gun, worn containers, and helmet in their slots after timeout")
	check(game.raid_report.get("insurance_equipped",0)==4 and game.raid_report.secure_groups==2,"Super coverage reports four worn pieces and two protected stacks")
	check(state.get_item(ordinary.uid).is_empty() and stored(ordinary.uid).is_empty(),"Super insurance does not return ordinary container contents")

	quote=Insurance.quote(state,"coins")
	balance=game.expedition.credits
	check(quote.payout==floori(state.carried_value()*.4) and quote.premium==floori(state.carried_value()*.1),"Coin insurance uses entry value for both amounts")
	game.deploy_raid("dam","normal",0,"coins")
	game.return_after_death()
	check(game.expedition.credits==balance-quote.premium+quote.payout and game.raid_report.insurance_payout==quote.payout,"Coin insurance credits only its fixed loss payout")
	quote=Insurance.quote(state,"coins")
	balance=game.expedition.credits
	game.deploy_raid("dam","normal",0,"coins")
	state.health = 37.0
	state.stamina = 61.0
	game.save_path = directory
	game._finish_extraction()
	check(game.in_raid and state.health == 37.0, "A failed extraction save restores the field health")
	game.save_path = profile_path
	game._finish_extraction()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile_path))
	check(not game.in_raid and state.health == state.max_health() and saved.state.health == state.max_health(), "Successful extraction refills health before saving and opening the result")
	check(state.stamina == 61.0, "Successful extraction preserves stamina")
	check(game.expedition.credits==balance-quote.premium and game.raid_report.insurance_payout==0,"Success pays no payout")
	check(game.raid_insurance.is_empty(),"Active contract cleared after completion")

	await check_swapped_weapons()
	await check_legacy_secondary()
	await check_raid_fitted_parts()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	game.queue_free()
	await process_frame
	print("RAID_INSURANCE %d checks / %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func prepare_weapon_profile(slot: int) -> SurvivalState:
	check(game.start_profile(slot,false,"保险槽位验收").is_empty(),"Open isolated insurance slot %d"%slot)
	var state: SurvivalState=game.state
	state.inventory.clear()
	for worn in state.equipped:state.equipped[worn]=""
	state.set_auto_organize(false)
	game.expedition.credits=2500000
	return state

func check_swapped_weapons() -> void:
	var state := prepare_weapon_profile(2)
	var primary: Dictionary=state.receive_and_equip({"id":"mp5","qty":1,"ammo":12},"weapon")
	var secondary: Dictionary=state.receive_and_equip({"id":"glock17","qty":1,"ammo":9},"secondary")
	check(primary.ok and secondary.ok,"Prepare two loaded insured weapon slots")
	game.deploy_raid("dam","normal",0,"weapons")
	check(game.in_raid and state.equip_weapon(secondary.uid,"weapon").begins_with("已装备"),"Switch the two gun slots during the action")
	check(state.equipped.weapon==secondary.uid and state.equipped.secondary==primary.uid,"Both live slots are switched before saving")
	check(game.save_game(false) and game.load_game() and game.in_raid,"Save and reload switched raid slots")
	await process_frame
	game.return_after_death()
	check(dressed("weapon",primary.uid) and dressed("secondary",secondary.uid),"Insurance restores both weapons to their original paid slots")
	check(int(state.get_equipped("weapon").get("ammo",-1))==0 and int(state.get_equipped("secondary").get("ammo",-1))==0,"Both recovered guns are empty")
	check(game.raid_report.get("insurance_equipped",0)==2 and game.raid_report.secure_groups==0,"Insured guns do not fill the case count")
	await process_frame

func check_legacy_secondary() -> void:
	var state := prepare_weapon_profile(3)
	var secondary: Dictionary=state.receive_and_equip({"id":"glock17","qty":1,"ammo":11},"secondary")
	check(secondary.ok and str(state.equipped.weapon).is_empty(),"Prepare a secondary-only legacy fixture")
	var legacy_gun := state.get_equipped("secondary")
	legacy_gun.attachments={"optic":"prism_optic"}
	legacy_gun.attachment_favorites={"optic":true}
	game.deploy_raid("dam","normal",0,"weapons")
	check(game.in_raid,"Start the secondary-only insured action")
	game.raid_insurance.erase("covered_slots")
	game.raid_insurance.erase("tracks_mounts")
	game.raid_insurance.covered[0].erase("attachment_rarities")
	legacy_gun.erase(Insurance.MOUNT_MARKS)
	var loose_count: int = game.expedition.warehouse.size()
	check(game.save_game(false) and game.load_game() and game.in_raid,"Load a legacy contract without original slot metadata")
	await process_frame
	game.return_after_death()
	check(dressed("secondary",secondary.uid) and str(state.equipped.weapon).is_empty(),"A legacy policy infers the still-worn secondary slot")
	check(state.get_active_weapon().get("uid","")==secondary.uid,"A secondary-only recovery leaves the player armed")
	var part := SurvivalState.mounted_attachment(state.get_equipped("secondary"),"optic")
	check(part.id=="prism_optic" and part.rarity==6 and part.favorite,"Legacy insured optic returns with catalogue rarity and original favorite")
	check(game.expedition.warehouse.size()==loose_count,"A legacy unmarked accessory is not counted twice")
	await process_frame

func check_raid_fitted_parts() -> void:
	var state := prepare_weapon_profile(3)
	var primary: Dictionary = state.receive_and_equip({"id":"mp5","qty":1},"weapon")
	var secondary: Dictionary = state.receive_and_equip({"id":"glock17","qty":1},"secondary")
	check(primary.ok and secondary.ok and state.receive_and_equip({"id":"hiking_pack","qty":1},"backpack").ok,"Prepare two insured guns with space for new parts")
	var original := state.get_equipped("weapon")
	SurvivalState.replace_mounted_attachment(original,"optic",{"id":"red_dot","rarity":2,"favorite":true})
	SurvivalState.replace_mounted_attachment(original,"light",{"id":"prism_light","rarity":0})
	game.deploy_raid("dam","normal",0,"super")
	check(game.in_raid and state.transfer_attachment(secondary.uid,primary.uid,"optic").ok,"Move the original tracked optic to the other insured gun")
	for part_id in ["prism_optic","prism_muzzle"]:
		var part := state._entry(part_id,1,6)
		part.favorite=true
		check(state.receive_entry(part),"Pick up new raid part "+part_id)
		state.install_attachment(primary.uid,part.uid)
		check(state.get_item(part.uid).is_empty(),"Install a newly acquired part on the live insured gun")
	check(game.save_game(false) and game.load_game() and game.in_raid,"Save and resume the live insurance with two raid-fitted parts")
	await process_frame
	game.return_after_death()
	var returned := state.get_equipped("weapon")
	var optic := SurvivalState.mounted_attachment(returned,"optic")
	var muzzle := SurvivalState.mounted_attachment(returned,"muzzle")
	check(dressed("weapon",primary.uid) and dressed("secondary",secondary.uid),"The two original weapon slots are restored")
	check(optic.id=="red_dot" and optic.rarity==2 and optic.favorite,"Original occupied slot recovers the original part")
	check(muzzle.id=="prism_muzzle" and muzzle.rarity==6 and muzzle.favorite,"New part in an unused socket stays fitted with its metadata")
	check(SurvivalState.mounted_attachment(returned,"light").rarity==0,"Explicit stored low rarity wins over high catalog rarity")
	check(SurvivalState.mounted_attachment(state.get_equipped("secondary"),"optic").is_empty(),"Moved original is not duplicated on the other insured body")
	var replacements: Array = game.expedition.warehouse.filter(func(entry: Dictionary):return entry.id=="prism_optic")
	check(replacements.size()==1 and replacements[0].rarity==6 and replacements[0].favorite,"Conflicting new part returns as one loose warehouse item")
	check(game.save_game(false) and game.load_game() and SurvivalState.mounted_attachment(state.get_equipped("weapon"),"muzzle").id=="prism_muzzle","New mount survives reloading the settlement")
	await process_frame
