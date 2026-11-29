extends SceneTree
const Rules=preload("res://scripts/depth_encounters.gd")
const Status=preload("res://scripts/raid_player_status.gd")
const Archive=preload("res://scripts/field_archive.gd")
var checks:=0
var errors:Array[String]=[]
var game
var templates:Dictionary={}
var origin:=Vector2.ZERO

func _initialize() -> void:run.call_deferred()
func check(value:bool,label:String) -> void:
	checks+=1
	if not value:errors.append(label);push_error(label)

func roster() -> void:
	for zone:String in ["dam","lab","harbor","hell","heaven"]:
		for depth:int in [2,3,4,5,6,7,10]:
			game.raid_tier="no_return";game.raid_depth=depth;game._switch_raid_world(zone,true)
			var found:={}
			for e:Dictionary in game.zombies:
				found[e.kind]=int(found.get(e.kind,0))+1
				if Rules.FIGURES.has(e.kind):templates[e.kind]=e.duplicate(true)
			for k:String in Rules.DEPTHS:
				check((int(found.get(k,0))>0)==(depth>=Rules.DEPTHS[k]),"%s/%d %s"%[zone,depth,k])
			check(found.get(Rules.GUARD,0)==3 and found.get(Rules.BEAR,0)==0,zone+str(depth)+" guard quota and no free bear")
		for tier:String in ["normal","confidential","black","despair"]:
			game.raid_tier=tier;game.raid_depth=0;game._switch_raid_world(zone,true)
			check(game.zombies.filter(func(e):return e.kind==Rules.GUARD).size()=={"normal":0,"confidential":1,"black":2,"despair":2}[tier],zone+"/"+tier+" armed")
			check(not game.zombies.any(func(e):return Rules.DEPTHS.has(e.kind)),zone+"/"+tier+" no deep infection")
	game.raid_tier="no_return";game.raid_depth=10;game._switch_raid_world("dam",true)
	for x in range(200,int(game.world.world_size.x)-210,32):
		for y in range(200,int(game.world.world_size.y)-210,32):
			var p:=Vector2(x,y)
			if not game.world.is_walkable(p,21):continue
			var valid:=true
			for offset:Vector2 in [Vector2(-135,0),Vector2(160,0),Vector2(0,-160),Vector2(0,160)]:
				if not game.raid_footpaths.corridor(game.world,p,p+offset,19):valid=false;break
			if valid:origin=p;return

func actor(kind:String,offset:Vector2=Vector2.ZERO) -> Dictionary:
	var z:Dictionary=templates[kind].duplicate(true)
	z.id=kind;z.pos=origin+offset;z.home=z.pos;z.spawn_anchor=z.pos;z.last_seen_pos=origin
	z.cooldown=0.0;z.stun=0.0;z.windup=0.0;z.alert=8.0;z.health=500.0;z.max_health=500.0
	z.shield=0.0;z.shield_max=0.0;z.shield_regen=0.0;z.loot_dropped=false;z.normal_loadout_checked=true
	return z

func battle() -> void:
	check(origin!=Vector2.ZERO,"open training ground on real dam")
	var myst:=actor(Rules.BLINDER)
	game.zombies=[myst];game.player_pos=origin+Vector2(80,0);game.projectiles.clear()
	game._step_enemies(.01)
	check(myst.windup>0 and game.projectiles.is_empty(),"poison windup before shot")
	game._step_enemies(.75)
	check(game.projectiles.size()==1 and game.projectiles[0].kind==Rules.TOXIN,"AI launches toxin")
	game.state.health=5000.0;game.hurt_timer=0
	game._step_projectiles(.26)
	check(is_equal_approx(game.raid_status.blind_remaining,3.0),"true projectile applies three-second blind")
	game.raid_status.blind_remaining=0.0;game.hurt_timer=.4
	game.projectiles=[{"kind":Rules.TOXIN,"pos":game.player_pos-Vector2(12,0),"velocity":Vector2(80,0),"life":1.0,"damage":0.1,"radius":7.0}]
	game._step_projectiles(.02)
	check(game.raid_status.blind_remaining==3.0,"toxin contact still blinds during ordinary damage grace")
	for dark:bool in [false,true]:
		game.raid_night=dark;game.night_view.refresh(game,.01)
		check(game.night_view.haze.visible and game.night_view.visible and game.night_view.veil.visible==dark,"vision overlay "+str(dark))
	game.raid_status.tick(3);game.night_view.refresh(game,.01)
	check(not game.night_view.haze.visible and game.night_view.veil.visible,"restores natural night light")
	var s:=Status.new()
	s.apply_dart_slow(.6);s.apply_corrosion(.6);s.apply_stun(.6,Status.SNOW_FREEZE_DURATION);s.apply_blind(.6)
	check(is_equal_approx(s.dart_remaining,3.4) and is_equal_approx(s.corrosion_remaining,8.4) and is_equal_approx(s.stun_remaining,1.15) and is_equal_approx(s.blind_remaining,2.4),"seconds shaved from four statuses")
	var data:=s.serialize();var restored:=Status.new();restored.restore(data)
	check(restored.serialize()==data,"all four statuses roundtrip")
	s.apply_corrosion(999);s.apply_dart_slow(999);s.stun_remaining=0;s.apply_stun(999);s.blind_remaining=0;s.apply_blind(999)
	check(is_equal_approx(s.dart_remaining,.45) and is_equal_approx(s.corrosion_remaining,1) and is_equal_approx(s.stun_remaining,.15) and is_equal_approx(s.blind_remaining,.30),"floor per status")
	s.restore({"stun":.4});check(s.blind_remaining==0 and s.stun_remaining==.4,"legacy save default")
	var priest:=actor(Rules.MEDIC)
	var ally:=actor(Rules.CORE,Vector2(80,0));ally.health=200
	var remote:=actor(Rules.CORE,Vector2(160,0));remote.health=200
	var guard:=actor(Rules.GUARD,Vector2(40,0));guard.health=200
	var corpse:=ally.duplicate(true);corpse.health=0;corpse.loot_dropped=true
	var boss:=ally.duplicate(true);boss.kind="boss";boss.max_health=100000.0;boss.health=28000
	game.zombies=[priest,ally,remote,guard,corpse,boss];game.projectiles.clear()
	Rules.step(game,priest,.01,true,false,game.player_pos,60,1)
	check(priest.windup>0,"injured ally starts healer windup")
	Rules.step(game,priest,.71,true,false,game.player_pos,60,1)
	game._step_projectiles(.51)
	check(ally.health==300 and remote.health==200 and guard.health==200 and corpse.health==0 and boss.health==29500,"aura respects faction, distance and life, with a gentler boss percentage")
	for i in 4:game._step_projectiles(1.0)
	check(game.projectiles.is_empty() and ally.health==500 and boss.health==37000,"six healing pulses then fade")
	var master:=actor(Rules.MASTER);game.zombies=[master];game.projectiles.clear();game.player_pos=origin+Vector2(110,0)
	game._step_enemies(.02);game._step_enemies(.96)
	var bears:Array=game.zombies.filter(func(e):return e.kind==Rules.BEAR)
	check(bears.size()==1 and master.get("bear_called",false),"puppeteer summons a single bear")
	if not bears.is_empty():
		var bear:Dictionary=bears[0]
		game._apply_weapon_hit(bear,999999,6,"vest",0,true,1,true,"fire",3)
		game._hit_enemy(bear,999999,-1,"vest",0,true,false,1,true,999999)
		check(bear.health==1 and not bear.has("elemental_burn_ticks"),"bear immune to bullets, blow and elemental damage")
		bear.pos=origin-Vector2(80,0);game.player_pos=origin+Vector2(60,0)
		var initial_dist:float=bear.pos.distance_to(game.player_pos)
		for i in 20:game._step_enemies(.016)
		check(bear.pos.distance_to(game.player_pos)<initial_dist-37,"bear high-speed pursuit")
		var snap:Dictionary=game._snapshot_zone()
		game._restore_zone(snap)
		master=game.zombies.filter(func(e):return e.kind==Rules.MASTER)[0]
		bear=game.zombies.filter(func(e):return e.kind==Rules.BEAR)[0]
		check(master.get("bear_called",false) and bear.get("master_id","")==master.id,"save linkage")
		bear.pos=origin;bear.cooldown=0.0;bear.windup=0.0
		game.player_pos=origin+Vector2(51,0);game.hurt_timer=0.0
		var before_hit:float=game.state.health+game.state.shield
		Rules.step_bear(game,bear,.016)
		check(is_equal_approx(float(bear.windup),Rules.BEAR_WINDUP) and game.state.health+game.state.shield==before_hit,"bear telegraphs within swipe range before hitting")
		Rules.step_bear(game,bear,Rules.BEAR_WINDUP)
		check(game.state.health+game.state.shield<before_hit and float(bear.bear_swing)>0.0,"bear swipe damages its target and plays a follow-through")
		bear.pos=origin;bear.cooldown=0.0;bear.bear_swing=0.0
		game.hurt_timer=0.0
		before_hit=game.state.health+game.state.shield
		Rules.step_bear(game,bear,.016)
		game.player_pos=origin+Vector2(0,60)
		Rules.step_bear(game,bear,Rules.BEAR_WINDUP)
		check(game.state.health+game.state.shield==before_hit and float(bear.bear_swing)>0.0,"sidestep avoids the swipe but the animation still plays")
		var k:int=game.kills
		game._hit_enemy(master,999999,-1,"vest",0,false,true,1,true)
		check(bear.health<=0 and bear.loot_dropped and game.kills==k+1,"master death removes bear without bonus loot/kill")
		var after_death:Dictionary=game._snapshot_zone();game._restore_zone(after_death)
		check(not game.zombies.any(func(e):return e.kind==Rules.BEAR),"no resurrected orphan")
	var core:=actor(Rules.CORE);game.zombies=[core];game.projectiles.clear();game.player_pos=origin+Vector2(70,0)
	game._hit_enemy(core,999999,-1,"vest",0,false,true,1,true)
	check(game.projectiles.size()==1 and game.projectiles[0].kind==Rules.WELL,"death starts well")
	var before:float=game.player_pos.distance_to(origin)
	for i in 30:game._step_projectiles(.016)
	check(game.player_pos.distance_to(origin)<before-40,"pull moves player inward")
	var saved:Dictionary=game._snapshot_zone()
	game._restore_zone(saved)
	check(game.projectiles.size()==1 and abs(game.projectiles[0].life-1.52)<.002,"well time persisted")
	var live:float=game.state.max_health();game.state.health=live;game.hurt_timer=0
	for i in 100:game._step_projectiles(.016)
	check(game.projectiles.is_empty() and game.state.health<live,"well explodes once at its own time")
	game.projectiles.clear();Rules.on_death(game,core);game.player_pos=origin+Vector2(83,0);game.state.health=live;game.hurt_timer=0
	for i in 125:
		game.player_pos=game._move(game.player_pos,Vector2.RIGHT*200*.016,12)
		game._step_projectiles(.016)
	check(game.player_pos.distance_to(origin)>Rules.BLAST_RADIUS+12 and game.state.health==live,"fast outward movement escapes")
	guard=actor(Rules.GUARD)
	var plain:=guard.duplicate(true);plain.kind="gunner";plain.id="plain";game.zombies=[guard,plain]
	game._hit_enemy(guard,100,3,"vest",0,false,true)
	game._hit_enemy(plain,100,3,"vest",0,false,true)
	check(is_equal_approx((500.0-guard.health)/(500.0-plain.health),.20),"guard absorbs exactly 80% bullet component")
	guard.health=500;plain.health=500
	game._apply_weapon_hit(guard,100,3,"vest",0,false,0,false,"",0,true,true)
	game._apply_weapon_hit(plain,100,3,"vest",0,false,0,false,"",0,true,true)
	check(is_equal_approx(guard.health,plain.health),"arrows bypass its optical filter")
	check(game._enemy_gun(guard).size()>0 and RaidCatalog.is_human(guard.kind),"guard carries a functional primary")
	for id:String in Rules.HINTS:
		check(id in Archive.ids() and Archive.key({"kind":id})==id and Archive.title(id)==Rules.NAMES[id] and Archive.clean_counts({id:6})[id]==6,id+" in archive/ledger")
	check(not Rules.BEAR in Archive.ids() and Archive.group(Rules.GUARD)=="武装人员" and Archive.group(Rules.CORE)=="深层变种","killable catalogue only")
	check(Rules.ATLAS.get_size()==Vector2(768,512),"six original models imported")
	game.raid_status.restore({});game.raid_night=false

func run() -> void:
	game=load("res://main.tscn").instantiate()
	var args:=OS.get_cmdline_user_args()
	game.save_directory_override=args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-encounters024-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override);root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	check(game.start_profile(1,false,"雾境调查").is_empty(),"isolated new profile")
	game.world_seed=231331;game.in_raid=true
	roster();battle()
	for player in game.audio.voices+game.audio.music_players:player.stop();player.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout
	print("DEPTH_ENCOUNTERS_024 ",JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
