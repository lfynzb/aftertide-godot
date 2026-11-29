extends SceneTree
## Reproducible static-target benchmark. Real chart, weapons, ammo, reloads and damage.
const Gear := preload("res://scripts/raid_workshop_gear.gd")
const GUNS := {"scar_h":"phase_grip","m249":"winch_feed","barrett_m82":"survey_scope","saiga12":"furnace_choke"}
const DT := 1.0/60.0
const RED := 5
const STANDARD_RESERVE := 600
var game
var baseline: Dictionary
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide-target-040-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.test_lab.authenticated=true
	game.test_lab.start()
	var s:SurvivalState=game.state
	s.inventory=s.inventory.filter(func(e):return e.uid in s.equipped.values() and s.catalog[e.id].kind=="equipment")
	s.equipped.weapon=""
	s.equipped.secondary=""
	baseline=s.serialize()
	game.raid_tier="no_return"
	game.raid_depth=10
	game.in_raid=true
	var ads:=InputEventMouseButton.new()
	ads.button_index=MOUSE_BUTTON_RIGHT
	ads.pressed=true
	Input.parse_input_event(ads)
	Input.flush_buffered_events()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		push_error("Sighted input not active")
		failures+=1
	for map_seed in [139,236,333]:
		game.world_seed=map_seed
		game.rng.seed=map_seed
		game._switch_raid_world("heaven",true)
		var spawned: Array=game.zombies.filter(func(e):return e.get("boss_variant","")=="michael")
		if spawned.size()!=1:
			push_error("Missing Michael on seed "+str(map_seed))
			failures+=1
			continue
		var original:Dictionary=spawned[0].duplicate(true)
		var pos:=firing_position(original)
		if not pos.is_finite():
			push_error("No legal firing lane on seed "+str(map_seed))
			failures+=1
			continue
		for id:String in GUNS:
			print("D10 ", JSON.stringify(fire(map_seed,original,pos,id,true,false)))
		# Same seeds and same level-100 sniper, with its awakening removed.
		for aim_wing in [true,false]:
			print("D10 ", JSON.stringify(fire(map_seed,original,pos,"barrett_m82",aim_wing,true)))
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	var release_aim:=InputEventMouseButton.new()
	release_aim.button_index=MOUSE_BUTTON_RIGHT
	release_aim.pressed=false
	Input.parse_input_event(release_aim)
	Input.flush_buffered_events()
	game.queue_free()
	await process_frame
	quit(int(failures>0))

func firing_position(boss: Dictionary) -> Vector2:
	for step in range(32):
		var from:=Vector2(boss.pos)+Vector2.from_angle(TAU*step/32)*120.0
		if not game.world.is_walkable(from,12):continue
		if not game._line_clear(from,boss.pos):continue
		var visible:=true
		for side in [-1,1]:
			if not game._line_clear(from,Vector2(boss.pos)+Vector2(33*side,-44)):visible=false
		if visible:return from
	return Vector2.INF

func fire(map_seed:int,original:Dictionary,pos:Vector2,id:String,aim_wing:bool,physical:bool) -> Dictionary:
	var s:SurvivalState=game.state
	s.deserialize(baseline.duplicate(true),"extraction")
	var gun:Dictionary=game.test_lab._sample_gear(id,6)
	if physical:
		gun.erase("element")
		gun.erase("element_stage")
	Gear.install(gun,GUNS[id])
	gun.ammo_rarity=RED
	gun.preferred_ammo_rarity=RED
	var fitted:=s.receive_and_equip(gun,"weapon")
	var ammo_type:=str(s.catalog[id].ammo_type)
	var reserve:=1400 if id=="barrett_m82" else 1800
	var packed:=s.add_item(ammo_type,reserve,RED)
	if not fitted.ok or not packed or not s.overflow_items().is_empty():
		failures+=1
		return {"seed":map_seed,"id":id,"error":"invalid loadout"}
	s.active_weapon_slot="weapon"
	gun=s.get_active_weapon()
	var stats:Dictionary=game.player_weapon_stats()
	var actual_mag:=int(stats.magazine)
	gun.ammo=actual_mag
	var boss:=original.duplicate(true)
	game.zombies=[boss]
	game.player_pos=pos
	game.cooldown=0.0
	game.reload_timer=0.0
	game.focus_paused=false
	game.rng.seed=map_seed
	var total:=reserve+actual_mag
	var price:int=ExpeditionState.shop_offers()[ExpeditionState.ammo_offer_id(ammo_type,RED)].price
	var row:Dictionary={"seed":map_seed,"id":id,"wing":aim_wing,"physical":physical,"mag":actual_mag,"reserve":reserve,"price30":price,"cost_load":ceili(total/30.0)*price,"range":roundi(stats.range),"damage":roundi(stats.damage),"element":gun.get("element",""),"stage":gun.get("element_stage",0),"weight":snappedf(s.weight(),.1),"capacity":snappedf(s.capacity(),.1),"hp1":roundi(boss.health),"shield1":roundi(boss.shield),"armor1":roundi(game._enemy_armor_rating(boss,"vest"))}
	var steps:=0
	var breaches:=0
	var machinegun:=id=="m249"
	while steps<60*900 and boss.health>0.0:
		steps+=1
		var rebirth:=float(boss.get("boss_rebirth",0.0))>0.0
		if rebirth:boss.boss_rebirth=maxf(0.0,boss.boss_rebirth-DT)
		elif int(boss.get("boss_form",1))==2:Gear.advance_wing(boss,DT)
		boss.shield_delay=maxf(0.0,float(boss.get("shield_delay",0.0))-DT)
		if boss.shield_delay<=0:boss.shield=minf(boss.shield_max,boss.shield+boss.shield_regen*DT)
		if int(boss.get("elemental_burn_ticks",0))>0:game._tick_elemental_burn(boss,DT)
		var open:=Gear.exposed(boss)
		var point:=Gear.wing_position(boss) if aim_wing and open else Vector2(boss.pos)
		game.player_facing=pos.direction_to(point)
		if machinegun:game._advance_reload_timer(DT,true)
		game._advance_attack_cooldown(DT,machinegun)
		if not rebirth and boss.health>0:game._attack_held(machinegun)
		if not machinegun:game._advance_reload_timer(DT,false)
		game.effects.clear()
		if open and boss.get("wing_breach",0.0)==Gear.WING_BREACH_TIME:breaches+=1
		if boss.get("boss_form",1)==2 and not row.has("phase1"):
			row.phase1=snappedf(steps*DT,.01)
			row.hp2=roundi(boss.max_health)
			row.shield2=roundi(boss.shield_max)
			row.armor2=roundi(game._enemy_armor_rating(boss,"vest"))
		var active:=s.get_active_weapon()
		if not row.has("health600") and total-int(active.ammo)-s.ammo_available(active)>=STANDARD_RESERVE+actual_mag:
			row.health600=roundi(maxf(boss.health,0.0))
			row.seconds600=snappedf(steps*DT,.01)
		if int(active.ammo)==0 and s.ammo_available(active)==0 and int(boss.get("elemental_burn_ticks",0))==0:break
	var active:=s.get_active_weapon()
	row.used=total-int(active.ammo)-s.ammo_available(active)
	row.cost_spent=ExpeditionState.ammo_supply_price({"price":price,"qty":30},row.used)
	row.seconds=snappedf(steps*DT,.01)
	row.breaches=breaches
	row.killed=boss.health<=0.0
	row.health_left=roundi(maxf(boss.health,0.0))
	if not row.killed:failures+=1
	return row
