extends SceneTree

const R = preload("res://scripts/raid_catalog.gd")
const A = preload("res://scripts/field_archive.gd")
const Base = preload("res://scripts/raid_enemy_baselines.gd")
const Deep = preload("res://scripts/depth_infected.gd")
const Enc = preload("res://scripts/depth_encounters.gd")
const Special = preload("res://scripts/raid_special_infected.gd")
const Night = preload("res://scripts/night_raid.gd")
const Cast = preload("res://scripts/raid_boss_cast.gd")
const ForgeRooms := preload("res://scripts/forge_rooms.gd")
const SEEDS = [139,236,333,430,527]
var game
var cache: Dictionary = {}

func _initialize()->void:
	run.call_deferred()

func plain_span(range_values: Array) -> Array:
	var numbers := range_values.filter(func(v): return v >= 0.0)
	if numbers.is_empty():return []
	return [float(numbers.min()),float(numbers.max())]

func span_add(range_values: Array,values: Array)->Array:
	return plain_span(range_values+values)

func pass_any(_p: Vector2,_r: float)->bool:
	return true

func boss_spell_bases(map: String,variant: String,depth: int,form: int)->Array:
	var key := [map,variant,depth,form]
	if cache.has(key):return cache[key]
	var base_vals: Dictionary={"breaker":[15.,21.,22.,25.],"toxic":[16.,21.,22.],"frost":[15.,21.,22.],"artillery":[21.,22.,26.],
		"charger":[21.,22.,25.],"captain":[15.,21.,22.],"inferno":[21.,22.,33.],"sentinel":[21.,22.,33.],
		"storm":[21.,22.,25.],"seraph":[21.,22.,33.],"satan":[21.,22.,23.,29.],"michael":[21.,22.,35.,39.]}
	var vals: Array=base_vals.get(variant,[15.,21.,22.,25.]).duplicate()
	if variant=="seraph" or (game.raid_tier=="no_return" and map in ["hell","heaven"] and variant not in ["satan","michael"]) or form==2:
		vals.append(18.0/1.12)
	if depth>=3:
		for seq in range(3):
			var cast=Cast.new()
			if not cast.begin(variant,map,depth,seq,Vector2.ZERO,Vector2(120,20),form,139,pass_any):continue
			for event: Dictionary in cast.get("_events"):
				var kind:=str(event.kind)
				var base_dmg: float=Cast.DAMAGE[2 if depth>=5 else 1]
				var factor:=1.55 if kind=="catastrophe" else (1.0 if kind in ["volley","summon","seeker"] else 1.4)
				vals.append(base_dmg*factor)
	cache[key]=plain_span(vals)
	return cache[key]

func enemy_ranges(z: Dictionary,map: String,tier: String,depth: int)->Dictionary:
	var result := {}
	var kind:=str(z.kind)
	var variant:=str(z.boss_variant)
	var armor: float=game._enemy_armor_rating(z,"vest")
	var scale:=R.raid_damage_scale(map,tier)
	var tactical: float=game._enemy_combat_profile(z).damage_mult
	var attack: Array=[]
	var pellet_attack: Array=[]
	if kind=="boss":
		var form:=int(z.get("boss_form",1))
		var multiplier: float=1.12*tactical*game._raid_enemy_damage_scale(z)*scale
		attack=boss_spell_bases(map,variant,depth,form).map(func(v):return float(v)*multiplier)
		pellet_attack=attack
	elif R.is_human(kind):
		var stats: Dictionary=game._enemy_weapon_stats(z)
		attack=[float(game._enemy_bullet_damage(z,1.0))*scale,float(game._enemy_bullet_damage(z,0.0))*scale]
		pellet_attack=attack.map(func(v):return float(v)/maxi(1,int(stats.get("pellets",1))))
	else:
		var hits := infected_single_hit_bases(kind)
		attack=hits.map(func(v):return float(v)*tactical*scale)
		pellet_attack=attack
	var tempo: float=R.biological_tempo(tier).move
	var move_speed:=Base.pace(kind,variant)*float(R.tier_profile(tier).speed)
	move_speed*=float(R.combat_profile(kind,tier).movement_mult) if R.is_human(kind) else tempo
	if kind=="boss":
		if depth>=5:move_speed*=1.12
		if int(z.get("boss_form",1))==2:move_speed*=2.0
	result.hp=[float(z.max_health),float(z.max_health)]
	result.shield=[float(z.shield_max),float(z.shield_max)]
	result.armor=[armor,armor]
	result.damage=plain_span(attack)
	result.pellet_damage=plain_span(pellet_attack)
	result.speed=[move_speed,move_speed]
	return result

func infected_single_hit_bases(kind:String)->Array:
	if kind in ["depth_wolf",Deep.MAGIC]:return []
	if Deep.ATTRIBUTES.has(kind):return [float(Deep.ATTRIBUTES[kind][5])]
	if Night.ENEMY_NAMES.has(kind):return [(12.0 if kind=="night_blade" else 15.0)]
	if kind=="ghost":return [14.0]
	if Special.ATTACKS.has(kind):
		var hit := float(Special.ATTACKS[kind].damage)
		return [hit] if hit>0 else []
	match kind:
		"zombie":return [7.0]
		"runner":return [6.0]
		"crawler":return [7.0]
		"stalker":return [9.0,13.0]
		"spitter":return [10.0]
		"screamer":return [Base.SCREAMER_RAID_SCREAM_DAMAGE]
		"volatile":return [6.0,Base.VOLATILE_RAID_BLAST_DAMAGE]
		"brute":return [Base.BRUTE_RAID_LEAP_DAMAGE]
		"flamer":return [7.0,14.0]
		"demon":return [17.0]
		"angel":return [19.0]
		"binder":return [7.0]
		"bombardier":return [18.0]
		"herald":return []
		Enc.BLINDER,Enc.MEDIC:return [Enc.SUPPORT_HIT_DAMAGE]
		Enc.CORE:return [9.0,24.0]
		Enc.MASTER:return [Enc.SUPPORT_HIT_DAMAGE,Enc.BEAR_DAMAGE]
	return []

func difficulty_row(map: String,tier: String,depth: int,night: bool)->Dictionary:
	game.raid_tier=tier
	game.raid_depth=depth
	game.raid_night=night
	game.world.raid_tier=tier
	game.world.raid_depth=depth
	cache.clear()
	var groups: Dictionary={}
	var known_bosses: Dictionary={}
	for key: String in ["human","infected","boss"]:
		groups[key]={"count":[],"types":{},"hp":[],"shield":[],"armor":[],"damage":[],"pellet_damage":[],"speed":[]}
	for seed_value: int in SEEDS:
		game.world_seed=seed_value
		game.rng.seed=seed_value
		game.world.generate_zone(map,seed_value)
		game.player_pos=game.world.spawn_position
		game._spawn_enemies()
		var counts := {"human":0,"infected":0,"boss":0}
		for z: Dictionary in game.zombies:
			var kind:=str(z.kind)
			if R.enforce_enemy_loadout_limits(z,tier,map):
				game._sync_enemy_defense(z)
			var key := "boss" if kind=="boss" else "human" if R.is_human(kind) else "infected"
			var group: Dictionary=groups[key]
			var id:=str(z.boss_variant) if kind=="boss" else kind
			var r:=enemy_ranges(z,map,tier,depth)
			if not group.types.has(id):
				group.types[id]=r.duplicate(true)
			else:
				for field: String in r:
					group.types[id][field]=span_add(group.types[id][field],r[field])
			for field: String in r:
				group[field]=span_add(group[field],r[field])
			counts[key]+=1
			if kind=="boss" and not known_bosses.has(id):
				var boss := {"id":id,"name":str(A.title(id)),"hp":r.hp[0],"shield":r.shield[0],"armor":r.armor[0],"damage_range":r.damage,"speed":r.speed[0]}
				if R.supports_boss_rebirth(kind,id,tier):
					var rebirth:=z.duplicate(true)
					rebirth.boss_form=2
					rebirth.max_health=float(z.max_health)*2.0
					game._sync_enemy_defense(rebirth)
					var form2 := enemy_ranges(rebirth,map,tier,depth)
					boss.form2={"hp":form2.hp[0],"hp_total":float(z.max_health)+float(form2.hp[0]),"shield":form2.shield[0],"armor":form2.armor[0],"damage_range":form2.damage,"speed":form2.speed[0]}
				known_bosses[id]=boss
		for key: String in groups:
			groups[key].count=span_add(groups[key].count,[counts[key]])
	var forge_bosses: Array[Dictionary] = []
	for chapter in [5,10]:
		var room := ForgeRooms.room_id(map,chapter)
		game.world_seed=SEEDS[0]
		game.world.generate_zone(map,game.world_seed,room)
		game.player_pos=game.world.spawn_position
		game._spawn_enemies()
		for boss: Dictionary in game.zombies:
			if boss.kind!="boss":
				continue
			var variant := str(boss.boss_variant)
			var power: float = float(game._enemy_combat_profile(boss).damage_mult)*game._raid_enemy_damage_scale(boss)
			var base_damage := ForgeRooms.base_attack_damage(variant)
			var shield_initial := float(boss.shield_max)
			var initial: float = game._enemy_armor_rating(boss,"vest")
			boss.health=float(boss.max_health)*.50
			game._sync_enemy_defense(boss)
			var late: float = game._enemy_armor_rating(boss,"vest")
			forge_bosses.append({"name":A.title(variant),"reference":A.title(ForgeRooms.surface_reference(variant)),
				"chapter":chapter,"hp":float(boss.max_health),"shield":shield_initial,
				"armor":[minf(initial,late),maxf(initial,late)],"damage":base_damage*power*R.raid_damage_scale(map,tier)})
	return {"map":map,"tier":tier,"depth":depth,"night":night,"groups":groups,"bosses":known_bosses.values(),"forge_bosses":forge_bosses}

func run()->void:
	game=load("res://main.tscn").instantiate()
	var args := OS.get_cmdline_user_args()
	var directory := str(args[0]) if not args.is_empty() else OS.get_temp_dir()
	game.save_directory_override=directory.path_join("report-profile")
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.game_mode="extraction"
	game.in_raid=true
	var report := {"version":ProjectSettings.get_setting("application/config/version"),"samples":SEEDS,"rows":[],"depth":[],"titles":{},"maps":{},"tiers":{}}
	for id: String in A.ids():report.titles[id]=A.title(id)
	for map: String in R.maps():
		report.maps[map]=R.maps()[map].name
		for tier: String in R.available_tiers(map):
			report.tiers[tier]=R.tiers()[tier].name
			var ranks: Array=range(11) if tier=="no_return" else [0]
			for depth: int in ranks:
				for night: bool in [false,true]:
					report.rows.append(difficulty_row(map,tier,depth,night))
		print("STATS_MAP "+map)
		await process_frame
	for rank: int in range(11):
		var q := {"rank":rank,"reduction":R.depth_damage_reduction(rank),"penetration":R.enemy_armor_penetration("no_return",rank),"tempo":R.boss_depth_tempo(rank),"armor_factor":R.enemy_depth_armor(rank),"bonus_armor":[]}
		q.knockback_resistance = Deep.knockback_resistance(rank)
		for group: String in ["human","infected","boss"]:
			var kind: String={"human":"gunner","infected":"zombie","boss":"boss"}[group]
			q[group]=[R.enemy_depth_health(kind,rank),R.enemy_depth_damage(kind,rank)]
			q.bonus_armor.append(R.enemy_bonus_armor_points(kind,rank))
		report.depth.append(q)
	var file := FileAccess.open(directory.path_join("monsters.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	print("MONSTER_REPORT ",report.rows.size())
	game.queue_free()
	await process_frame
	quit()
