extends SceneTree

const Raid := preload("res://scripts/raid_catalog.gd")
const Deep := preload("res://scripts/depth_infected.gd")
const Enc := preload("res://scripts/depth_encounters.gd")
const Archive := preload("res://scripts/field_archive.gd")
const Catalog := preload("res://scripts/catalog.gd")
const Status := preload("res://scripts/raid_player_status.gd")
var game
var checked := 0
var failures: Array[String] = []
var measures := {}
var combat_roster: Array

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	checked+=1
	if not condition:
		failures.append(message)
		push_error(message)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	var args := OS.get_cmdline_user_args()
	game.save_directory_override=args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide027-combat-"+str(OS.get_process_id()))
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	game.game_mode="extraction"
	game.in_raid=true
	game.raid_tier="no_return"
	for rank in range(11):
		for pair: Array in [["gunner",Raid.HUMAN_DEPTH_PROFILE],["zombie",Raid.INFECTED_DEPTH_PROFILE],["boss",Raid.BOSS_DEPTH_PROFILE]]:
			var base: float = pair[1][rank].x
			expect(Raid.enemy_depth_health(pair[0],rank)==(ceilf(base*.5) if rank>=4 else base),"Depth health rounds up at "+str(rank)+" "+pair[0])
	check_population()
	check_hit_rules()
	check_variants()
	check_healing()
	print("RAIDCOMBAT027 ",JSON.stringify({"checks":checked,"errors":failures,"measurements":measures}))
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))

func deploy(map: String,rank: int,night: bool,seed: int) -> void:
	game.world_seed=seed
	game.rng.seed=seed
	game.raid_depth=rank
	game.raid_night=night
	game.world.raid_tier="no_return"
	game.world.raid_depth=rank
	game.world.generate_zone(map,seed)
	game.player_pos=game.world.spawn_position
	game._spawn_enemies()

func check_population() -> void:
	var shares := {}
	for map: String in Raid.maps():
		for night: bool in [false,true]:
			var prior := 0.0
			var ratios := []
			for rank in range(1,11):
				deploy(map,rank,night,139)
				var infected := 0
				var variants := 0
				var ace := false
				for enemy: Dictionary in game.zombies:
					var kind := str(enemy.kind)
					if kind==Raid.ACE_KIND:ace=true
					if kind=="boss" or Raid.is_human(kind):continue
					infected+=1
					if Deep.ATTRIBUTES.has(kind) or Enc.DEPTHS.has(kind):variants+=1
				var share := float(variants)/maxi(1,infected)
				expect(share>=prior-.02,"Variant share increases: %s/%s/%d"%[map,night,rank])
				ratios.append(share)
				if rank==10:
					expect(infected>0 and infected==variants,"Only deep infected are initially spawned at 10 (%s/%s)"%[map,night])
					expect(ace,"Highest tier has an ace, "+map)
				prior=share
			shares[map+(" night" if night else " day")]=ratios
	deploy("dam",10,false,139)
	var first: Array = game.zombies.filter(func(enemy):return Deep.ATTRIBUTES.has(enemy.kind)).map(func(enemy):return enemy.kind)
	deploy("dam",10,false,271)
	var second: Array = game.zombies.filter(func(enemy):return Deep.ATTRIBUTES.has(enemy.kind)).map(func(enemy):return enemy.kind)
	expect(first!=second,"Distinct raid seeds create different variant orders")
	measures.variant_shares=shares

func check_hit_rules() -> void:
	deploy("heaven",10,false,139)
	combat_roster=game.zombies.duplicate(true)
	for model: String in ["mp5","remington870","barrett_m82"]:
		for level: int in [0,45,100]:
			var equipment := {"id":model,"upgrade":level,"ammo_rarity":5,"qty":1,"progression_version":1}
			var elite := {"kind":"elite","loadout":[equipment]}
			var ace := {"kind":Raid.ACE_KIND,"loadout":[equipment.duplicate(true)]}
			for roll: float in [0.0,1.0]:
				var base: float = game._enemy_bullet_damage(elite,roll)
				expect(is_equal_approx(float(game._enemy_bullet_damage(ace,roll)),base*1.5),"Ace fires at 1.5× damage per hit with identical gear %s/%d/%s"%[model,level,roll])
	expect(Archive.title(Raid.ACE_KIND)=="王牌枪手" and Archive.group(Raid.ACE_KIND)=="武装人员","Ace is registered in the bestiary as an armed enemy")
	var boss: Dictionary = game.zombies.filter(func(enemy):return enemy.kind=="boss").front()
	var protection := clampf(float(boss.innate_armor),0.0,.75)
	var pressure: float = game._enemy_pressure(boss).armor
	var remaining := (1.0-protection)*(1.0-Raid.enemy_depth_armor(10))/pressure
	var before := Catalog.armor_rating(minf(.985,1.0-remaining))+Raid.enemy_bonus_armor_points("boss",10)
	var after: float = game._enemy_armor_rating(boss,"vest")
	expect(is_equal_approx(after,before*1.50),"Boss armor points are 1.5× after all tiers and armor factors")
	var profile := Raid.combat_profile("boss","no_return")
	expect(is_equal_approx(float(profile.damage_mult),1.65*1.10*1.40*1.35*.50),"Raid boss base hit was halved only once")
	expect(Raid.RAID_BOSS_REACH_SCALE==1.2 and Raid.enemy_pursuit_range("zombie")==375.0 and Raid.enemy_pursuit_range("gunner")==465.0,"Enlarged reach and pursuit vary by group")
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	var strike_boss:=actor("boss")
	strike_boss.phase=.01
	strike_boss.boss_action="slam"
	game._update_boss(strike_boss,.02,game._combat_settings())
	var checked_boss_hit:=50000.0-float(game.state.health)
	var old_boss_hit:=21.0 * 1.65 * 1.10 * 1.40 * 1.35 * 1.12 * Raid.enemy_depth_damage("boss",10) * Raid.raid_damage_scale("heaven","no_return")
	expect(is_equal_approx(checked_boss_hit,old_boss_hit*.50),"Actual boss slam hits for half the old pre-mitigation damage")
	measures.boss_slam=[old_boss_hit,checked_boss_hit]
	var total: float = game.state.max_health()+game.state.max_shield()
	var wolf: Dictionary = actor("depth_wolf")
	wolf.rush_left=.31;wolf.rush_dir=Vector2.RIGHT;wolf.rush_hit=false;wolf.windup=0.0
	game.state.health=50000.0
	game._step_enemies(.10)
	var raw: float = 50000.0-game.state.health
	expect(wolf.rush_hit and absf(raw-total*.30)<.0001,"Wolf hit applies exactly 30% of unarmored target max capacity at 10")
	var shield_before: float = game.state.max_shield()
	var vest: Dictionary=game.state._entry("vest",1,0)
	vest.upgrade=25
	game.state.receive_and_equip(vest,"vest")
	var shield_after: float = game.state.max_shield()
	expect(shield_after>shield_before,"Wolf test gear grants shield capacity")
	expect(is_equal_approx(float(game._capacity_based_enemy_hit(.30))*Raid.raid_damage_scale("heaven","no_return"),(float(game.state.max_health())+shield_after)*.30),"Wolf raw hit includes max shield but only uses environmental scale once")
	measures.wolf_unarmored=raw
	measures.boss_armor=[before,after]

func actor(kind: String) -> Dictionary:
	game.projectiles.clear()
	game.state.health=50000.0
	game.state.shield=0.0
	game.hurt_timer=0.0
	game.raid_status=Status.new()
	game.player_pos=game.world.spawn_position
	var found: Array = combat_roster.filter(func(enemy):return enemy.kind==kind)
	var enemy: Dictionary = (found.front() if not found.is_empty() else combat_roster.front()).duplicate(true)
	enemy.kind=kind
	enemy.pos=game.player_pos-Vector2(45,0)
	enemy.spawn_anchor=enemy.pos;enemy.home=enemy.pos;enemy.alert=10.0;enemy.windup=.01
	enemy.stun=0.0;enemy.shot_dir=Vector2.RIGHT;enemy.aim_point=game.player_pos
	game.zombies=[enemy]
	return enemy

func check_variants() -> void:
	var bomber:=actor("depth_bomber")
	bomber.aim_point=game.player_pos-Vector2(0,70)
	game._step_enemies(.05)
	expect(game.projectiles.filter(func(p):return p.get("style","")=="depth_bomb" and p.pos.is_equal_approx(game.player_pos)).size()==1,"Bomb aims at live feet at release")
	var vampire:=actor("depth_vampire")
	vampire.pos=game.player_pos-Vector2(130,0)
	vampire.spawn_anchor=vampire.pos;vampire.home=vampire.pos
	var start:Vector2=vampire.pos
	game._step_enemies(.05)
	expect(vampire.pos.distance_to(game.player_pos)<start.distance_to(game.player_pos) and game.world.is_walkable(vampire.pos,15),"Vampire blinks closer and lands on traversable ground")
	expect(game.projectiles.any(func(p):return p.kind=="depth_blood" and p.bypass_shield),"Vampire keeps its shield bypass")
	var yeti:=actor("depth_yeti")
	yeti.pos=game.player_pos-Vector2(44,0)
	Deep.cast(game,yeti,1.0)
	var ball: Dictionary=game.projectiles.front()
	var probe:=ball.duplicate()
	probe.life-=.5
	Deep.track_snowball(probe,probe.pos+Vector2(130,94),.5)
	expect(probe.radius>Deep.SNOW_MIN_RADIUS and probe.velocity.angle()>.15,"Snowball grows and steers toward a moving target")
	game._tick_projectiles(.17)
	expect(game.raid_status.is_stunned() and game.raid_status.stun_remaining>0,"A direct snowball reliably freezes the target")
	expect(game.projectiles.any(func(p):return p.get("style","")=="depth_snowburst" and p.get("direct_hit",false)),"The break animation records the direct hit to prevent double damage")
	var hit_health: float=game.state.health
	game.hurt_timer=0.0
	game._tick_projectiles(.32)
	expect(is_equal_approx(float(game.state.health),hit_health),"Direct hit and shatter never duplicate damage")

func check_healing() -> void:
	var healer:=actor(Enc.MEDIC)
	var ally:=healer.duplicate(true)
	ally.kind="depth_frost"
	ally.pos=healer.pos+Vector2(2,0)
	ally.max_health=10000.0;ally.health=1000.0
	var boss:=ally.duplicate(true)
	boss.kind="boss"
	game.zombies=[healer,ally,boss]
	var field := {"kind":Enc.FIELD,"pos":healer.pos,"pulse":.01,"life":3.9}
	Enc.update_field(game,field,.80)
	expect(is_equal_approx(float(ally.health),5000),"Two field pulses restore 40% total health to regular infected")
	expect(is_equal_approx(float(boss.health),1300),"Two field pulses restore 3% to bosses")
