extends "res://tests/test_combat08.gd"
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const Catalog=preload("res://scripts/catalog.gd")
var profiles:Dictionary={}

func empty_state()->SurvivalState:
	var state:SurvivalState=State.new();state.reset();state.inventory.clear()
	for slot in state.equipped:state.equipped[slot]=""
	return state
func funded()->ExpeditionState:
	var economy:ExpeditionState=Economy.new();economy.credits=2000000000000
	for key in Economy.station_defs():economy.stations[key]=true
	return economy
func give_gun(state:SurvivalState,id:String,level:int=0)->Dictionary:
	var result:Dictionary=state.receive_and_equip({"id":id,"qty":1,"upgrade":level,"progression_version":1},"weapon")
	check(result.ok,"equip test gun "+id)
	return state.get_equipped("weapon")
func affix(id:String,tier:int=5)->Dictionary:
	return {"id":id,"rarity":tier,"value":float(Catalog.affixes()[id].max)*float(Catalog.AFFIX_QUALITY_SCALES[tier])}
func rounds(state:SurvivalState,economy:ExpeditionState,ammo_id:String)->int:
	var count:int=0
	for entry in state.inventory+economy.warehouse:
		if entry.id==ammo_id:count+=int(entry.qty)
		elif Catalog.items().get(entry.id,{}).get("ammo_type","")==ammo_id:count+=int(entry.get("ammo",0))
	return count
func unique_uids(state:SurvivalState,economy:ExpeditionState)->bool:
	var seen:Dictionary={}
	for entry in state.inventory+economy.warehouse:
		if seen.has(entry.uid):return false
		seen[entry.uid]=true
	return true

func run():
	model_profiles();magazine_stats();magazine_transactions();pricing_and_inheritance()
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-weapons20")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-weapons20"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	game._switch_raid_world("harbor",true);game.in_raid=true;game.raid_tier="normal"
	center=find_clear();actual_shots()
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	FileAccess.open("/tmp/homeward-weapons20/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"profiles":profiles},"\t"))
	print("WEAPONS20_RESULT: %d checks, %d failures"%[checks,failures])
	await create_timer(0.1).timeout
	quit(1 if failures else 0)

func model_profiles():
	check(Catalog.weapon_models().size()==25,"25 model-specific gun designs")
	check(Catalog.weapon_models().is_read_only() and Catalog.items().is_read_only(),"cached catalogue remains read-only")
	var groups:Dictionary={"entry":[],"advanced":[],"elite":[]}
	var offers:Dictionary=Economy.shop_offers()
	for id in Catalog.weapon_models():
		var entry:Dictionary={"id":id,"qty":1,"rarity":0,"upgrade":0,"affixes":[],"ammo_rarity":0}
		var before:Dictionary=entry.duplicate(true);var profile:Dictionary=Catalog.weapon_profile(entry);var stats:Dictionary=Catalog.weapon_stats(entry)
		profiles[id]=profile;groups[profile.category].append(int(profile.price))
		check(profile.role!="" and profile.category_name==Catalog.WEAPON_CATEGORY_NAMES[profile.category],id+" has an explicit model role")
		check(offers[id].price==profile.price and offers[id].rarity==0 and offers[id].weapon_category==profile.category,id+" shop uses declared white price")
		check(Catalog.item_value(entry)<int(offers[id].price),id+" purchase-resale cannot profit")
		check(is_equal_approx(profile.burst_dps,profile.expected_shot_damage/float(stats.cooldown)),id+" burst DPS uses actual stats")
		check(is_equal_approx(profile.sustain_dps,profile.expected_shot_damage*stats.magazine/(stats.magazine*stats.cooldown+stats.reload)),id+" sustained DPS includes reload")
		check(profile.sustain_dps>0 and profile.sustain_dps<profile.burst_dps and before==entry,id+" profile is non-mutating and valid")
		entry.upgrade=100;entry.rarity=6;entry.affixes=[affix("damage")]
		check(Catalog.weapon_profile(entry).category==profile.category,id+" model tier independent from enhancement/quality")
		check(is_equal_approx(float(stats.penetration_bonus),float(Catalog.items()[id].penetration)*Catalog.WEAPON_PENETRATION_POINTS+(Catalog.SNIPER_PENETRATION_POINTS if stats.gun_class=="sniper" else 0.0)),id+" model penetration points are exposed once as bonus")
	check(groups.entry.size()==10 and groups.advanced.size()==7 and groups.elite.size()==8,"10 entry / 7 advanced / 8 elite")
	check(groups.entry.min()>=750 and groups.entry.max()<=6000,"entry models retain the reviewed price band in3.2 coin denomination")
	check(groups.advanced.min()>=groups.entry.max()*2 and groups.elite.min()>=groups.advanced.max()*2,"both price-tier boundaries have at least 2x gap")
	for id in profiles:
		check(profiles.barrett_m82.shot_damage>=profiles[id].shot_damage,"Barrett strongest single shot vs "+id)
		check(profiles.m249.sustain_dps>=profiles[id].sustain_dps,"M249 highest sustained fire vs "+id)
		check(profiles.vector.burst_dps>=profiles[id].burst_dps,"Vector highest close-range burst vs "+id)
	check(profiles.awm.range>profiles.barrett_m82.range and profiles.awm.accuracy>profiles.barrett_m82.accuracy and profiles.awm.noise<profiles.barrett_m82.noise,"AWM trades damage for reach precision and lower noise")
	check(profiles.compound_bow.noise<50 and profiles.scar_h.shot_damage>profiles.m4a1.shot_damage,"stealth bow and strongest AR have distinct real properties")
	for id in offers:check(Catalog.items()[offers[id].item_id].kind not in ["attachment","plugin"] and offers[id].item_id!="tech_core","forbidden direct offer stays absent "+id)

func magazine_stats():
	check("magazine" in Catalog.affix_pool({"id":"m4a1"}) and "magazine" in Catalog.plugin_affix_pool({"id":"plugin_damage"}),"magazine belongs to both ranged pools")
	for id in ["knife","helmet","light_pack"]:check("magazine" not in Catalog.affix_pool({"id":id}),"magazine excluded from non-ranged gear "+id)
	for id in ["plugin_melee","plugin_armor","plugin_storage"]:
		if Catalog.items().has(id):check("magazine" not in Catalog.plugin_affix_pool({"id":id}),"magazine excluded from non-ranged chips "+id)
	for id in Catalog.weapon_models():
		var state:SurvivalState=empty_state();var economy:ExpeditionState=funded();var gun:Dictionary=give_gun(state,id,10)
		gun.affixes=[affix("magazine")];gun.attachments={"magazine":"extended_mag"}
		gun.plugins=["plugin_capacity"];gun.plugin_instances=[{"id":"plugin_capacity","rarity":0,"plugin_version":1,"plugin_affixes":[affix("magazine",0)]}]
		var base:float=float(Catalog.items()[id].magazine)
		var expected:int=int(round(base*1.5*1.3*(1.0+0.32*0.55)*(1.0+0.32*1.9)))
		var capacity:int=int(Catalog.weapon_stats(gun).magazine)
		check(capacity==expected,id+" magazine combines attachment, legacy chip, rolled chip and gear affix")
		var ammo_id:String=str(Catalog.items()[id].ammo_type);gun.preferred_ammo_rarity=4;gun.ammo_rarity=4
		check(state.add_item(ammo_id,capacity+7,4),id+" reserve capacity can be received")
		state.reload_weapon(gun.uid)
		gun=state.get_equipped("weapon")
		check(int(gun.ammo)==capacity and state.count_ammo(ammo_id,4)==7,id+" reload fills actual enlarged magazine without creating rounds")
		check(rounds(state,economy,ammo_id)==capacity+7 and int(gun.ammo_rarity)==4,id+" exact total and ammunition quality conserved")
	var last:int=0
	for quality in range(7):
		var capacity:int=int(Catalog.weapon_stats({"id":"m4a1","affixes":[affix("magazine",quality)]}).magazine)
		check(capacity>last,"every magazine affix quality improves capacity "+str(quality));last=capacity

func magazine_transactions():
	var state:SurvivalState=empty_state();var economy:ExpeditionState=funded();var gun:Dictionary=give_gun(state,"m4a1",10)
	gun.affixes=[affix("magazine")];gun.ammo=int(Catalog.weapon_stats(gun).magazine);gun.ammo_rarity=5
	var total:int=int(gun.ammo);var uid:String=str(gun.uid);var coins:int=economy.credits
	var result:String=economy.reroll_item_all(state,uid)
	check(result.begins_with("装备洗练完成"),"actual whole-group reroll succeeds")
	check(rounds(state,economy,"ammo_556")==total and state.get_item(uid).ammo<=Catalog.weapon_stats(state.get_item(uid)).magazine,"reroll shrink returns surplus ammunition at same quality")
	check(economy.credits<coins and unique_uids(state,economy),"successful reroll charges once with globally unique UIDs")
	# A full manually arranged bag cannot absorb surplus: all state, RNG and payment remain unchanged.
	state=empty_state();state.auto_organize=false;economy=funded();gun=give_gun(state,"m4a1",10)
	gun.affixes=[affix("magazine")];gun.ammo=int(Catalog.weapon_stats(gun).magazine);gun.ammo_rarity=5;uid=gun.uid
	while state.add_item("plugin_damage"):pass
	var before:Dictionary=state.serialize();var stored:Dictionary=economy.serialize();var found_failure:bool=false
	for counter in range(20):
		economy._roll_counter=counter;stored=economy.serialize();before=state.serialize()
		result=economy.reroll_item_all(state,uid)
		if result.begins_with("洗练失败"):
			found_failure=true;check(before==state.serialize() and stored==economy.serialize(),"full-bag reroll rejection preserves ammunition, positions, UID counter, coins and RNG");break
	check(found_failure,"capacity-reducing reroll is rejected in full manual bag")
	# Warehouse shrink creates original-quality ammo stacks without conflicting with existing warehouse UIDs.
	state=empty_state();economy=funded();gun=state._entry("m249",1,2);gun.affixes=[affix("magazine")];gun.ammo=999;gun.ammo_rarity=3
	economy.warehouse=[gun,{"id":"helmet","uid":"item_9000","qty":1}];uid=gun.uid
	var changed:Dictionary=gun.duplicate(true);changed.affixes=[]
	check(economy._apply_item_transaction(state,uid,changed,{"credits":123,"materials":{}}),"warehouse magazine shrink commits")
	check(rounds(state,economy,"ammo_556")==999 and unique_uids(state,economy),"warehouse shrink splits all surplus with unique reserved UIDs")
	var correct:bool=true
	for entry in economy.warehouse:
		if entry.id=="ammo_556":correct=correct and int(entry.rarity)==3 and int(entry.qty)<=int(Catalog.items().ammo_556.stack_max)
	check(correct,"warehouse returned rounds preserve quality and stack limit")

func pricing_and_inheritance():
	var state:SurvivalState=empty_state();var economy:ExpeditionState=funded();var gun:Dictionary=give_gun(state,"m4a1",20);var uid:String=gun.uid
	gun.attachments={"optic":"scope_4x","magazine":"extended_mag"};gun.ammo=19;gun.ammo_rarity=4;gun.favorite=true;gun.affixes=[affix("magazine"),affix("damage")]
	gun.plugins=["plugin_capacity"];gun.plugin_instances=[{"id":"plugin_capacity","uid":"legacy_chip_20","rarity":5,"plugin_affixes":[affix("reload")],"favorite":true}]
	var saved:Dictionary=state.serialize();var restored:SurvivalState=State.new();restored.deserialize(saved,"extraction");var loaded:Dictionary=restored.get_item(uid)
	check(loaded.uid==uid and loaded.attachments==gun.attachments and loaded.affixes==gun.affixes and loaded.plugin_instances[0].uid=="legacy_chip_20" and loaded.plugin_instances[0].plugin_affixes[0]==gun.plugin_instances[0].plugin_affixes[0] and loaded.plugin_instances[0].favorite and loaded.ammo==19,"old model instances preserve UID, attachments, affixes, chip abilities and loaded ammunition")
	var standard:int=int(economy.cost_preview(state,uid).credits);gun.legacy_price=999999999999;gun.legacy_affix_slots=5;economy._roll_counter=999999
	check(int(economy.cost_preview(state,uid).credits)==standard,"current-model quote ignores historical price and attempts")
	var coins:int=economy.credits;var total:int=0
	for level in range(20,30):total+=Economy.enhancement_cost_at_level("m4a1",level)
	var batch:Dictionary=economy.upgrade_item_batch(state,uid,false,10)
	check(batch.attempts==10 and batch.successes==10 and state.get_item(uid).upgrade==30 and coins-economy.credits==total,"real ten-upgrade batch quotes every current level and charges reviewed total")
	for id in Catalog.weapon_models():
		var monotonic:bool=true
		for level in range(48,99):monotonic=monotonic and Economy.enhancement_cost_at_level(id,level)<Economy.enhancement_cost_at_level(id,level+1)
		check(monotonic,id+" every possible failure landing has a lower quote")
	state=empty_state();economy=funded();gun=give_gun(state,"barrett_m82",100);gun.affixes=[affix("damage"),affix("fire_rate"),affix("magazine"),affix("penetration"),affix("crit_damage")]
	var value:int=Catalog.item_value(gun);check(Catalog.nominal_item_value(gun)>2147483647 and value==int(int(Catalog.nominal_item_value(gun)/10)/3) and not gun.has("workshop_body_cap_nominal"),"natural high-end appraisal preserves64-bit internal model and current one-third sale ratio")
	uid=gun.uid;state.unequip("weapon");coins=economy.credits;var sale:String=economy.sell_items(state,[uid])
	check(sale.begins_with("已出售") and economy.credits-coins==value and state.get_item(uid).is_empty(),"64-bit high-value sale credits exact amount once")
	coins=economy.credits;economy.sell_items(state,[uid]);check(coins==economy.credits,"same UID cannot be sold twice")

func actual_shots():
	for id in Catalog.weapon_models():
		reset_player(center);game.player_facing=Vector2.RIGHT
		var gun:Dictionary=gun_entry(id);gun.ammo_rarity=3;gun.affixes=[affix("magazine")];game.state.inventory=[gun];game.state.equipped.weapon=gun.uid
		var stats:Dictionary=Catalog.weapon_stats(gun)
		var target:Dictionary=enemy("gunner",center+Vector2(55,0));target.health=100000;target.max_health=100000;target.normal_loadout_checked=true;target.gear_pressure={"armor":1.0}
		game.zombies=[target];game.rng.seed=22020;var expected:Dictionary=game._weapon_damage_roll(stats,3)
		game.rng.seed=22020;game._attack()
		check(is_equal_approx(100000-float(target.health),float(expected.damage)),id+" actual shot uses ammo and crit once; pellets divide total")
		check(gun.ammo==9 and is_equal_approx(game.cooldown,float(stats.cooldown)),id+" actual shot consumes one and uses model cadence")
		var shooter:Dictionary=enemy("elite",center);shooter.loadout=[gun.duplicate(true)];shooter.shot_dir=Vector2.RIGHT
		game.projectiles.clear();game.rng.seed=22021;var damage:float=game._enemy_bullet_damage(shooter)
		game.rng.seed=22021;game._fire_enemy_weapon(shooter)
		var observed:float=0
		for shot in game.projectiles:observed+=float(shot.damage)
		check(is_equal_approx(damage,observed) and game.projectiles.size()==int(stats.pellets),id+" AI shares updated gun damage and split projectiles")
		check(game._enemy_combat_ammo(shooter)==int(game._enemy_weapon_stats(shooter).magazine)-1,id+" AI uses enhanced magazine capacity")
