extends SceneTree

const Elemental = preload("res://scripts/elemental.gd")
const Catalog = preload("res://scripts/catalog.gd")
var game
var failures: Array[String]=[]
var checks := 0

class UnwritableSave extends "res://scripts/save_io.gd":
	func write_json(_path: String,_content: Dictionary)->bool:return false

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,label: String) -> void:
	checks+=1
	if not value:
		failures.append(label)
		push_error(label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_temp_dir().path_join("elemental-021-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"元素测试").is_empty(),"isolated new session")
	var state: SurvivalState=game.state
	var bank: ExpeditionState=game.expedition
	var rifle := state._entry("m4a1",1,6)
	rifle.upgrade=100
	rifle.ammo=20
	var uid: String=rifle.uid
	bank.warehouse.append(rifle)
	var incomplete := state._entry("m4a1",1,6)
	incomplete.upgrade=99
	bank.warehouse.append(incomplete)
	var melee := state._entry("fire_axe",1,6)
	melee.upgrade=100
	bank.warehouse.append(melee)
	for info: Dictionary in Elemental.ELEMENTS.values():
		check(state.catalog[info.core].rarity==6 and state.catalog[info.core].stack_max==25,"rainbow material stats "+str(info.core))
		bank.warehouse.append(state._entry(info.core,24,5))
		check(bank.warehouse.back().rarity==6,"legacy red input becomes rainbow "+str(info.core))
	check(not game.empower_weapon(incomplete.uid,"fire"),"reject under-level rifle")
	check(game.empower_weapon(melee.uid,"fire") and bank._find(state,melee.uid).element=="fire","max level melee gains fire")
	check(game.empower_weapon(uid,"fire") and bank._find(state,uid).element=="fire","warehouse rifle gains fire")
	check(bank.material_count(state,"core_fire")==4,"exactly ten cores consumed")
	check(not game.empower_weapon(uid,"fire") and bank.material_count(state,"core_fire")==4,"same-element repeat rejects without cost")
	check(game.load_game() and bank._find(state,uid).element=="fire","warehouse element confirmed after save and reload")
	for _stack in range(5):bank.warehouse.append(state._entry("core_fire",25,6))
	var expected_cores := 129
	for rank in range(2,6):
		var quote:Dictionary=game.elemental_quote(uid,"fire")
		var expected_cost:int=[15,20,30,50][rank-2]
		expected_cores-=expected_cost
		check(quote.target_stage==rank and quote.cost==expected_cost and game.empower_weapon(uid,"fire"),"advances through stage "+str(rank))
		check(bank.material_count(state,"core_fire")==expected_cores,"only the current stage cost was consumed "+str(rank))
	check(not game.empower_weapon(uid,"fire") and bank.material_count(state,"core_fire")==14,"max stage never charges cores")
	check(game.load_game() and int(bank._find(state,uid).element_stage)==5,"stage five survives save and reload")
	check(game.empower_weapon(uid,"dark") and bank._find(state,uid).element=="dark" and bank.material_count(state,"core_dark")==14,"replace element using target cores")
	check(int(bank._find(state,uid).element_stage)==1,"element replacement starts at stage one")
	var save = game.save_io
	game.save_io=UnwritableSave.new()
	check(not game.empower_weapon(uid,"gale") and bank._find(state,uid).element=="dark" and bank.material_count(state,"core_gale")==24,"write failure rolls back inventory and element")
	game.save_io=save
	var ready: Dictionary=bank._find(state,uid).duplicate(true)
	bank.warehouse=bank.warehouse.filter(func(entry):return entry.uid!=uid)
	check(state.receive_and_equip(ready,"weapon").ok and state.get_active_weapon().element=="dark","element survives move from stock into active slot")
	game.hud.close_panels()
	bank.credits=10000000
	bank.no_return_map_ranks.dam=10
	game.deploy_raid("dam","no_return",10)
	check(game.in_raid and game.active_raid_depth()==10,"actual depth 10 departure")
	check(not game.empower_weapon(uid,"frost"),"field crafting blocked")
	var start: Vector2=game.player_pos
	var direction := Vector2.ZERO
	for heading in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
		if game._line_clear(start,start+heading*140) and game.world.is_walkable(start+heading*115,16):
			direction=heading
			break
	check(not direction.is_zero_approx(),"shot lane")
	game.player_facing=direction
	if not direction.is_zero_approx():
		var target := enemy(start+direction*105)
		game.zombies=[target]
		var damage := 100.0
		game._hit_enemy(target,damage,0)
		var physical := 5000.0-float(target.health)
		var damage_taken := 1.0-RaidCatalog.depth_damage_reduction(10)
		check(physical>0 and physical<50.0,"depth physical reduction applies to ordinary hit")
		target=enemy(start+direction*105)
		game._hit_enemy(target,0.0,-1,"vest",0.0,false,true,0.0,false,20.0)
		check(is_equal_approx(float(target.health),5000.0-20.0*damage_taken),"global damage reduction also applies to elements")
		for element: String in Elemental.ELEMENTS:
			target=enemy(start+direction*106)
			var chain := enemy(start+direction*120+direction.orthogonal()*33.0)
			game.zombies=[target,chain]
			game.effects.clear()
			var active := state.get_active_weapon()
			active.ammo=15;active.ammo_rarity=0
			active.erase("element")
			game.focus_paused=false
			game.cooldown=0.0
			game.reload_timer=0.0
			game.rng.seed=42
			game._attack()
			var base_health := float(target.health)
			var base_position: Vector2=target.pos
			target=enemy(start+direction*106)
			chain=enemy(start+direction*120+direction.orthogonal()*33.0)
			game.zombies=[target,chain]
			game.effects.clear()
			active.element=element
			game.cooldown=0.0
			game.reload_timer=0.0
			game.rng.seed=42
			game._attack()
			var has_effect: bool = game.effects.any(func(fx):return fx.kind=="elemental_"+element)
			check(has_effect,"weapon produces the equipped elemental impact "+element)
			check(float(target.health)<base_health,"extra damage from live gun "+element)
			match element:
				"fire":
					check(int(target.get("elemental_burn_ticks",0))==4,"ignites target with four pulses")
					var before := float(target.health)
					game._tick_elemental_burn(target,1.15)
					check(int(target.get("elemental_burn_ticks",0))==2 and target.health<before,"burn applies progressive damage")
				"frost":check(is_equal_approx(float(target.get("elemental_freeze",0)),Elemental.SLOW_DURATION),"frost sets slow duration")
				"thunder":check(chain.health<5000.0 and game.effects.any(func(fx):return fx.kind=="elemental_thunder" and fx.has("end")),"thunder hits nearby enemy and draws a link")
				"gale":check(target.pos.distance_to(start)>base_position.distance_to(start),"gale knocks enemy beyond ordinary hit")
				"dark":check(float(target.health)<base_health,"dark bonus is applied as elemental damage")
		for rank in range(1,6):
			target=enemy(start+direction*106)
			game.zombies=[target]
			var expected:float=[physical+20.0*damage_taken,physical*.5+70.0*damage_taken,120.0*damage_taken,150.0*damage_taken,200.0*damage_taken][rank-1]
			game._apply_weapon_hit(target,100.0,0,"vest",0.0,false,0.0,false,"gale",rank)
			check(is_equal_approx(5000.0-float(target.health),expected),"stage splits physical and elemental damage "+str(rank))
		var immune := enemy(start+direction*106)
		immune.kind="depth_pumpkin"
		immune.innate_armor=.70
		game._apply_weapon_hit(immune,200.0,-1,"vest",0.0,true,.50,true,"frost",3,false,false,2.0)
		check(is_equal_approx(5000.0-float(immune.health),120.0*.60*damage_taken) and not game.hit_marker_critical,"melee element uses the base roll and bypasses melee immunity and physical armor")
		immune.health=5000.0
		immune.elemental_armor=Catalog.armor_rating(.50)
		game._apply_weapon_hit(immune,200.0,-1,"vest",0.0,true,.50,true,"frost",3,false,false,2.0)
		check(is_equal_approx(5000.0-float(immune.health),120.0*.60*.50*damage_taken),"elemental armor applies solely to the elemental hit")
		var fallen := enemy(start+direction*68)
		fallen.health=10.0
		var neighbor := enemy(start+direction*108)
		neighbor.id="elemental-test-neighbor"
		game.zombies=[fallen,neighbor]
		var player_health:=state.health
		var player_shield:=state.shield
		game._apply_weapon_hit(fallen,100.0,0,"vest",0.0,false,0.0,false,"dark",1)
		check(fallen.health<=0.0 and is_equal_approx(float(neighbor.health),5000.0-500.0*damage_taken),"dark blast is elemental and receives global damage reduction")
		check(state.health==player_health and state.shield==player_shield,"dark blast does not hit its owner in range")

		check_resonance(state,start+direction*70.0,direction,damage_taken)

	var counts: Dictionary={}
	var day := 0
	var night := 0
	var samples := 30000
	var hits := RaidCatalog.rainbow_collection_drop_rates("heaven","no_return",10,true).x*2.0
	for seed_value in samples:
		var drops: Array = []
		RaidCatalog._append_elemental_core(drops,"heaven","no_return","secure",seed_value,10,false)
		day+=drops.size()
		if not drops.is_empty():counts[drops[0].id]=true
		drops.clear()
		RaidCatalog._append_elemental_core(drops,"heaven","no_return","secure",seed_value,10,true)
		night+=drops.size()
		if not drops.is_empty():counts["night_"+str(drops[0].id)]=true
	check(day==night and absf(float(day)/samples-hits)<6.0*sqrt(hits*(1.0-hits)/samples),"cores double the previous same-source prismatic collectible probability")
	check(counts.size()==9 and counts.has("night_core_dark") and not counts.has("core_dark"),"dark cores can only occur at night")
	var drops: Array = []
	RaidCatalog._append_elemental_core(drops,"heaven","despair","secure",11,10,true)
	check(drops.is_empty(),"cores never added on despair")
	for player in game.audio.voices+game.audio.music_players:
		player.stop();player.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	print("ELEMENTAL_021 ",JSON.stringify({"checks":checks,"errors":failures,"core_drops":day}))
	quit(int(not failures.is_empty()))

func enemy(pos: Vector2) -> Dictionary:
	return {"kind":"zombie","id":"elemental-test","pos":pos,"home":pos,"spawn_anchor":pos,"health":5000.0,
		"max_health":5000.0,"normal_loadout_checked":true,"biological_schema":2,"shield":0.0,"innate_armor":0.0}

func check_resonance(state: SurvivalState,pos: Vector2,direction: Vector2,damage_taken: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=19216
	var found := {}
	for index in 100:
		var rolled := {"id":"m4a1","upgrade":50,"progression_version":1,"uid":"roll_%d"%index}
		Catalog.normalize_enhancement(rolled,rng)
		for row: Dictionary in rolled.affixes:
			if Elemental.RESONANCE_AFFIXES.has(row.id):
				found[row.id]=true
				check(row.value==1 and Catalog.affix_label(row,.5).ends_with("+1 层"),"rolled resonance is one layer at any quality")
	check(found.size()==5,"all five elements can appear in normal gear rolls")
	for id: String in Elemental.RESONANCE_AFFIXES:
		for item in ["m4a1","crowbar","plate_carrier","tactical_rig","light_pack"]:
			check(id in Catalog.affix_pool({"id":item}),"available in workshop: "+item+" / "+id)
		check(id not in Catalog.plugin_affix_pool({"id":"plugin_damage"}),"chip rolls remain independent")

	var weapon := state.get_active_weapon()
	var spare := state._entry("plate_carrier",1,6)
	var ice := {"id":"resonance_frost","rarity":5,"value":1.0}
	spare.affixes=[ice,ice]
	spare.upgrade=20
	state.inventory.append(spare)
	var old_vest: String=state.equipped.vest
	weapon.affixes=[]
	for slot in state.equipped.keys():
		if slot!="weapon" and not state.get_equipped(slot).is_empty():state.get_equipped(slot).affixes=[]
	var factors := [1.0,1.0,1.0,1.5,1.5,2.0,2.0]
	for count in range(7):
		weapon.affixes=[]
		if count>=2:
			state.equipped.vest=spare.uid
		else:state.equipped.vest=old_vest
		for index in range(count-(2 if count>=2 else 0)):weapon.affixes.append(ice)
		check(state.elemental_affix_counts().frost==count,"only the equipped rolls count at "+str(count))
		var target:=enemy(pos)
		game.zombies=[target]
		game._apply_weapon_hit(target,200.0,6,"vest",5000.0,true,1.0,false,"frost",3,false,false,2.0,10.0)
		check(is_equal_approx(5000.0-target.health,130.0*float(factors[count])*damage_taken),"element point, conversion and bonus scale once without crit at "+str(count))
		target=enemy(pos)
		target.kind="depth_pumpkin"
		game._apply_weapon_hit(target,200.0,-1,"vest",0.0,true,.5,true,"frost",3,false,false,2.0,10.0,.50,"fire")
		check(is_equal_approx(5000.0-target.health,(130.0*float(factors[count])+50.0)*.60*damage_taken),"melee keeps immunity bypass, matching color only and one .60 factor")
		target=enemy(pos)
		game._apply_weapon_hit(target,100.0,6,"vest",5000.0,false,1.0,false,"",0,false,false,1.0,0.0,.5,"frost")
		check(is_equal_approx(5000.0-target.health,(100.0+50.0*float(factors[count]))*damage_taken),"unawakened set's frost packet scales independently")
		target=enemy(pos)
		game._apply_weapon_hit(target,100.0,6,"vest",5000.0,false,1.0,false,"",0)
		check(is_equal_approx(5000.0-target.health,100.0*damage_taken),"physical hit never amplified")

	# A delayed strike retains the launch-time rolls even if gear changes mid-flight.
	var launched := state.elemental_affix_counts()
	state.equipped.vest=old_vest
	var delayed := enemy(pos)
	game._apply_melee_contact({"target":delayed,"damage":100.0,"element":"frost","element_stage":3,"resonance_counts":launched})
	check(is_equal_approx(5000.0-delayed.health,120.0*2.0*.60*damage_taken),"projectile retains launch-time resonance")
	var saved := state.serialize()
	var loaded := SurvivalState.new()
	loaded.deserialize(saved,"extraction")
	check(loaded.elemental_affix_counts().frost==4,"equipped rolls survive save and reload while backpack's two rolls stay inactive")
	loaded.challenge_kit=true
	check(loaded.elemental_affix_counts().frost==0,"challenge loadout is isolated")
	for element in ["fire","thunder","dark"]:
		var row := {"id":"resonance_"+str(element),"rarity":6,"value":1.0}
		weapon.affixes=[row,row,row,row,row]
		var target:=enemy(pos)
		var nearby:=enemy(pos+direction*32.0)
		nearby.id="resonance-neighbor"
		game.zombies=[target,nearby]
		if element=="dark":target.health=1.0
		game._apply_weapon_hit(target,100.0,6,"vest",0.0,false,1.0,false,element,1)
		match element:
			"fire":
				check(is_equal_approx(target.elemental_burn_damage,24.0),"resonant burn stores only one multiplier")
				var hp:float=target.health
				game._tick_elemental_burn(target,3.0)
				check(is_equal_approx(hp-target.health,24.0*damage_taken),"four burn ticks share scaled budget")
			"thunder":check(is_equal_approx(5000.0-nearby.health,20.0*damage_taken),"chain receives one resonance multiplier")
			"dark":check(is_equal_approx(5000.0-nearby.health,1000.0*damage_taken),"dark blast scales once from maximum life")
