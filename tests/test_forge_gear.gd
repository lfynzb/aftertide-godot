extends SceneTree

const Art=preload("res://scripts/forge_gear_art.gd")
const Forge=preload("res://scripts/forge_gear.gd")
const Codes=preload("res://scripts/formal_item_codes.gd")
const Raids=preload("res://scripts/raid_catalog.gd")
var errors:Array[String]=[]
var checks:=0

func verify(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		errors.append(note)
		push_error(note)

func _initialize()->void:
	run.call_deferred()

func equip(s:SurvivalState, id:String, slot:String)->Dictionary:
	var item:=s._entry(id,1,6)
	s.inventory.append(item)
	s.equipped[slot]=item.uid
	return item

func native_shield(s:SurvivalState)->float:
	return clampf(s.equipped_bonus("shield_add"),0,5000)

func verify_set(zone:String,spec:Dictionary)->void:
	var state:=SurvivalState.new()
	state.progression_mode="extraction"
	var gun:=equip(state,Forge.item_id(zone,"gun"),"weapon")
	var ammo:=Forge.item_id(zone,"ammo")
	gun.ammo_rarity=6
	gun.ammo=1
	verify(is_equal_approx(GameCatalog.ammo_stats(6,ammo).damage_mult,4.5) and is_equal_approx(state.weapon_stats().ammo_damage_mult,4.5),zone+" projectile multiplier and preview")
	verify(GameCatalog.ammo_stats(6,ammo).penetration==GameCatalog.ammo_stats(6,"ammo_556").penetration,zone+" penetration unchanged")
	equip(state,Forge.item_id(zone,"gun"),"secondary")
	equip(state,Forge.item_id(zone,"helmet"),"helmet")
	verify(state.forge_set_counts().get(zone,0)==2 and state.max_shield()==native_shield(state),zone+" duplicate gun does not count")
	var blade:=equip(state,Forge.item_id(zone,"melee"),"secondary")
	verify(state.forge_set_counts().get(zone,0)==3 and state.max_shield()==native_shield(state)+3000,zone+" three unique parts")
	equip(state,Forge.item_id(zone,"vest"),"vest")
	verify(state.weapon_stats().forge_set_ratio==0 and state.max_shield()==native_shield(state)+3000,zone+" four parts")
	state.active_weapon_slot="secondary"
	var plain:=state.weapon_stats()
	verify(plain.forge_set_ratio==0 and (zone=="dam" or plain.melee_signature=="forge_"+str(spec.element)),zone+" standalone weapon keeps its attack pattern at ordinary strength")
	equip(state,Forge.item_id(zone,"legs"),"legs")
	state.active_weapon_slot="weapon"
	verify(state.weapon_stats().forge_set_ratio==0 and state.max_shield()==native_shield(state)+3000,zone+" full set does not enhance gun")
	state.active_weapon_slot="secondary"
	var forged:=state.weapon_stats()
	verify(forged.forge_set_element==spec.element and forged.forge_set_ratio==.50 and state.max_shield()==native_shield(state)+3000,zone+" full set enhances only the melee item")
	verify(is_equal_approx(float(forged.cooldown)*float(spec.get("melee_tempo",Forge.SET_MELEE_TEMPO)),plain.cooldown) and forged.melee_signature=="forge_"+str(spec.element),zone+" enhanced melee tempo and signature")
	verify(is_equal_approx(forged.damage-plain.damage,Forge.SET_MELEE_DAMAGE) and forged.range>plain.range and forged.view_range>plain.view_range,zone+" enhanced damage, reach and view")
	state.progression_mode="classic"
	verify(state.forge_set_counts().is_empty() and state.max_shield()==native_shield(state),zone+" raid-only")
	state.progression_mode="extraction"
	var another_zone: String="lab" if zone=="dam" else "dam"
	equip(state,Forge.item_id(another_zone,"helmet"),"helmet")
	verify(state.weapon_stats().forge_set_ratio==0 and state.max_shield()==native_shield(state)+3000,zone+" mixed equipment")

func compare_sabers(game, state: SurvivalState) -> void:
	for affix: String in game.test_lab.LIGHTSABER_VARIANTS:
		var sword: Dictionary=game.test_lab._sample_gear("ep9_lightsaber",6,{"element":"thunder","stage":5,"affixes":{affix:40}})
		var peaks:=Vector4.ZERO
		for mode: String in GameCatalog.LightsaberModes.MODES:
			sword.saber_mode=mode
			var light:=GameCatalog.weapon_stats(sword)
			peaks=peaks.max(Vector4(light.damage,1.0/light.cooldown,light.range,light.view_range))
		print("LIGHTSABER BASELINE ",affix," ",peaks)
		for zone:String in Forge.REGIONS:
			var blade:=equip(state,Forge.item_id(zone,"melee"),"weapon")
			blade.upgrade=sword.upgrade
			blade.affixes=sword.affixes.duplicate(true)
			blade.plugins=sword.plugins.duplicate(true)
			blade.plugin_instances=sword.plugin_instances.duplicate(true)
			var base:=state.configured_weapon_stats(blade)
			for part:String in ["helmet","vest","legs"]:
				equip(state,Forge.item_id(zone,part),part)
			equip(state,Forge.item_id(zone,"gun"),"secondary")
			var weapon:=state.configured_weapon_stats(blade)
			verify(base.range<peaks.z and base.damage<peaks.x,zone+" normal melee "+affix)
			verify(weapon.damage>peaks.x and 1.0/weapon.cooldown>peaks.y and weapon.range>peaks.z and weapon.view_range>peaks.w,zone+" complete set beats all five saber modes "+affix)
			print("FORGE MELEE ",zone," ",affix," ",Vector4(weapon.damage,1.0/weapon.cooldown,weapon.range,weapon.view_range))

func run()->void:
	var s:=SurvivalState.new()
	s.progression_mode="extraction"
	var all:=GameCatalog.items()
	var pool:=Raids._kind_pool(["gun","melee","equipment","ammo","material"])
	verify(is_equal_approx(GameCatalog.ammo_stats(6,"ammo_556").damage_mult,3.3),"regular rainbow multiplier")
	for zone:String in Forge.REGIONS:
		var spec:Dictionary=Forge.REGIONS[zone]
		verify_set(zone,spec)
		var stock:=equip(s,spec.base,"weapon")
		var helm:=equip(s,Forge.item_id(zone,"helmet"),"helmet")
		var vest:=equip(s,Forge.item_id(zone,"vest"),"vest")
		var legs:=equip(s,Forge.item_id(zone,"legs"),"legs")
		s.active_weapon_slot="weapon"
		for part:String in ["helmet","vest","legs","melee","gun","ammo","blank"]:
			var id:=Forge.item_id(zone,part)
			var model:Dictionary=all[id]
			verify(not ExpeditionState.shop_offers().has(id) and not pool.has(id) and not Codes.index().has(id) and model.get("shop_disabled",false),id+" restricted source")
			if part not in ["ammo","blank"]:verify(Art.frame(model).has_area(),id+" illustration")
		for item in [helm,vest,legs]:
			var data:Dictionary=all[item.id]
			var comparison:Dictionary=item.duplicate(true)
			comparison.id=Forge.ARMOR[data.forge_part][1]
			verify(is_equal_approx(GameCatalog.armor_points(item)-GameCatalog.armor_points(comparison),float(data.forge_armor)),zone+" armor points")
		verify(s.weapon_stats().forge_shot_flat==spec.shot and s.magazine_capacity(stock)-int(GameCatalog.weapon_stats(stock).magazine)==spec.mag,zone+" family / per shot")
		stock.element=spec.element
		stock.element_stage=5
		verify(s.weapon_stats().forge_element_flat==60.0,zone+" original weapon receives helmet")
		var rifle:=equip(s,Forge.item_id(zone,"gun"),"weapon")
		rifle.element=spec.element
		rifle.element_stage=5
		verify(s.weapon_stats().forge_element_flat==60+5*int(spec.per_stage),zone+" awakened barrel")
		rifle.element="fire" if spec.element!="fire" else "dark"
		verify(s.weapon_stats().forge_element_flat==0.0,zone+" wrong element")
		var blade:=equip(s,Forge.item_id(zone,"melee"),"weapon")
		blade.element=spec.element
		blade.element_stage=5
		verify(s.weapon_stats().forge_element_flat==60.0,zone+" unfinished set has no weapon-specific awakening points")
		s.equipped.secondary=rifle.uid
		for stage in range(1,6):
			blade.element_stage=stage
			verify(s.weapon_stats().forge_element_flat==60+Forge.MELEE_STAGE[stage],zone+" melee rank "+str(stage))
		s.inventory.clear()
		s.equipped.clear()
	var game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-forge-gear-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	verify(game.start_profile(1,false,"铸站装备校验").is_empty(),"test session")
	var state:SurvivalState=game.state
	var compare_state:=SurvivalState.new()
	compare_state.progression_mode="extraction"
	compare_sabers(game,compare_state)
	game.expedition.credits=100000000
	game.deploy_raid("dam","normal",0)
	game.hud.close_panels()
	verify(game.in_raid,"normal mission deployed")
	equip(state,"forge_dam_legs","legs")
	var gun:=equip(state,"forge_dam_gun","weapon")
	state.active_weapon_slot="weapon"
	gun.ammo=state.magazine_capacity(gun)
	gun.ammo_rarity=6
	var loose_before:=state.count_ammo("forge_dam_ammo",6)
	var result:=state.unequip_plan("legs",Vector2i(-1,-1),false,true)
	verify(result.ok and int(state.get_item(gun.uid).ammo)==state.magazine_capacity(gun),"warehouse preview preserves original")
	if result.ok:
		state._commit(result.inventory,result.equipped,true)
		verify(int(gun.ammo)==state.magazine_capacity(gun) and state.count_ammo("forge_dam_ammo",6)==loose_before+6,"remove legs returns surplus rounds at original quality")
	var blade:=equip(state,"forge_dam_melee","weapon")
	verify(state.add_item("forge_dam_ammo",2,6),"special ammo fits pack")
	game.zombies=[]
	game.focus_paused=false
	var before:=state.count_item("forge_dam_ammo")
	game.cooldown=0
	game._attack()
	verify(state.count_item("forge_dam_ammo")==before,"missed melee does not consume ammunition")
	state.remove_item("forge_dam_ammo",state.count_item("forge_dam_ammo"))
	var stamina:=state.stamina
	game.cooldown=0
	game._attack()
	verify(state.stamina<stamina,"melee swings without any ammunition")
	var dummy:Dictionary={"kind":"zombie","id":"dummy","pos":game.player_pos+Vector2(35,0),"health":100000.0,"max_health":100000.0,"innate_armor":0,"normal_loadout_checked":true,"biological_schema":2}
	game.zombies=[dummy]
	state.equipped.weapon=gun.uid
	gun.ammo=3
	gun.ammo_rarity=6
	game.cooldown=0
	game.zombies=[]
	game._attack()
	verify(gun.ammo==2,"missed firearm consumes one even with multiple pellets")
	gun.ammo=0
	game.cooldown=0
	game._attack()
	verify(game.reload_timer>0.0 and game.reload_uid==gun.uid,"empty forge firearm automatically reloads without reserve")
	game._advance_reload_timer(5.0,false)
	gun=state.get_item(gun.uid)
	verify(gun.ammo==state.magazine_capacity(gun) and gun.forge_internal_ammo and state.count_ammo("forge_dam_ammo",6)==0,"internal reload creates no physical rounds")
	var copied:=SurvivalState.new()
	copied.deserialize(state.serialize(),"extraction")
	var restored:=copied.get_item(gun.uid)
	verify(restored.get("forge_internal_ammo",false) and copied.weapon_stats().ammo_damage_mult==3.3,"internal ammo survives round trip")
	var old_description:=GameCatalog.item_value(gun)
	var empty:=gun.duplicate()
	empty.ammo=0
	verify(old_description==GameCatalog.item_value(empty),"internal ammo adds no resale value")
	equip(state,"forge_dam_legs","legs")
	var internal_excess:=gun.duplicate()
	internal_excess.ammo=state.magazine_capacity(gun)
	verify(state.release_magazine_ammo(internal_excess).is_empty() and internal_excess.ammo<GameCatalog.weapon_stats(gun).magazine+6,"discarding surplus cannot materialize internal ammo")
	verify(state.add_item("forge_dam_ammo",4,6),"optional ammunition fits pack")
	game.cooldown=0
	game._reload()
	game._advance_reload_timer(5.0,false)
	gun=state.get_item(gun.uid)
	verify(gun.ammo==4 and not gun.get("forge_internal_ammo",false) and state.weapon_stats().ammo_damage_mult==4.5 and state.count_ammo("forge_dam_ammo",6)==0,"reload switches to exactly the purchased optional shots")
	var expected_shot:=float(GameCatalog.ammo_stats(6).damage_mult)*100.0+140.0
	var roll:Dictionary=game._weapon_damage_roll({"damage":100.0,"forge_shot_flat":140.0,"crit_chance":0.0,"crit_damage":1.5},6,1.0)
	verify(is_equal_approx(float(roll.damage),expected_shot),"chestplate adds once after ammunition multiplication")
	var forge_roll:Dictionary=game._weapon_damage_roll({"damage":100.0,"forge_shot_flat":140.0,"ammo_type":"forge_dam_ammo","crit_chance":0.0,"crit_damage":1.5},6,1.0)
	verify(forge_roll.damage==590.0,"specialized ammunition increases base damage before chestplate")
	var free_roll:Dictionary=game._weapon_damage_roll({"damage":100.0,"forge_shot_flat":140.0,"ammo_type":"forge_dam_ammo","forge_internal_ammo":true,"crit_chance":0.0,"crit_damage":1.5},6,1.0)
	verify(free_roll.damage==470.0,"internal ammunition retains normal rainbow strength")
	var baseline:Dictionary=dummy.duplicate(true)
	game.zombies=[dummy]
	for melee:bool in [false,true]:
		var ending:Array[float]=[]
		for direct_flat:float in [0.0,100.0]:
			dummy.clear()
			dummy.merge(baseline,true)
			game._apply_weapon_hit(dummy,100.0,-1 if melee else 6,"vest",100.0,false,0.0,melee,"fire",2,false,false,1.0,direct_flat)
			ending.append(float(dummy.health))
			verify(is_equal_approx(float(dummy.elemental_burn_damage),12.0*(.6 if melee else 1.0)),"flat independent of burn pool")
		verify(is_equal_approx(ending[0]-ending[1],60.0 if melee else 100.0),"direct element per attack")
		for awakening:String in ["","fire","frost"]:
			var endings:Array[float]=[]
			for ratio:float in [0.0,.5]:
				dummy.clear()
				dummy.merge(baseline,true)
				game._apply_weapon_hit(dummy,200.0,-1 if melee else 6,"vest",100.0,true,0.0,melee,awakening,0 if awakening=="" else 2,false,false,2.0,0.0,ratio,"frost")
				endings.append(float(dummy.health))
				if awakening=="fire":verify(is_equal_approx(dummy.elemental_burn_damage,12.0*(.6 if melee else 1.0)),"set does not spread into burn")
				if awakening!="frost":verify(not dummy.has("elemental_freeze"),"extra frost does not add another control effect")
			verify(is_equal_approx(endings[0]-endings[1],30.0 if melee else 50.0),"set bypasses crit and respects melee element scale "+awakening)
	verify(is_instance_valid(game) and blade.id=="forge_dam_melee","field remains live")
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	s=null
	game.queue_free()
	game=null
	await process_frame
	print("FORGE_GEAR ",JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
