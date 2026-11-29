extends SceneTree
const Foes=preload("res://scripts/depth_infected.gd")
const Hunt=preload("res://scripts/depth_trophies.gd")
const Paths=preload("res://scripts/raid_footpaths.gd")
const Codes=preload("res://scripts/formal_item_codes.gd")
var game
var checks:=0
var errors:Array[String]=[]
var patrols:Dictionary={}

func _initialize() -> void:run.call_deferred()
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors.append(label)
		push_error(label)

func thinning() -> void:
	var roster:Array=[]
	for kind:String in ["zombie","runner","crawler","spitter","screamer","volatile","gunner","brute","flamer","depth_wolf","ghost","boss"]:
		for i in 40:roster.append({"kind":kind,"spawn_id":kind+str(i)})
	for rank:int in [0,1,5,10]:
		var actual:=roster.duplicate(true)
		var repeat:=roster.duplicate(true)
		Foes.thin_basic_patrols(actual,153,rank)
		Foes.thin_basic_patrols(repeat,153,rank)
		check(actual==repeat,"stable spawn IDs "+str(rank))
		check(actual.filter(func(e):return e.kind in ["zombie","runner","crawler"]).size()==120-roundi(120*(.55+.015*rank)),"basic quota "+str(rank))
		check(actual.filter(func(e):return e.kind in ["spitter","screamer","volatile"]).size()==120-roundi(120*(.30+.015*rank)),"lower quota "+str(rank))
		for kind:String in ["gunner","brute","flamer","depth_wolf","ghost","boss"]:
			check(actual.filter(func(e):return e.kind==kind).size()==40,kind+" intact "+str(rank))

func corner() -> Array:
	var rectangles:Array=game.world.raid_cover.duplicate()
	for b:Dictionary in game.world.buildings:rectangles.append(b.rect)
	for box:Rect2 in rectangles:
		for signs:Vector2 in [Vector2.ONE,Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			var vertex:=box.get_center()-signs*box.size*.5
			var start:=vertex+Vector2(-21,31)*signs
			var end:=vertex+Vector2(42,-21)*signs
			var around:=vertex-Vector2(27,27)*signs
			if not game.world.is_walkable(start,16) or not game.world.is_walkable(end,16):continue
			if Paths.corridor(game.world,start,around,16) and Paths.corridor(game.world,around,end,16) and not Paths.corridor(game.world,start,end,15):return [start,end,vertex,around]
	return []

func check_map(zone:String) -> void:
	game._switch_raid_world(zone,true)
	var roster:Dictionary={}
	var legal:=true
	for z:Dictionary in game.zombies:
		roster[z.kind]=int(roster.get(z.kind,0))+1
		legal=legal and game.world.is_walkable(z.pos,Paths.radius(z.kind))
	patrols[zone]=roster
	check(legal,zone+" all spawned actors fit")
	check(roster.get("boss")==["dam","lab","harbor","hell","heaven"].find(zone)+1,zone+" named guardians present")
	for id:String in Foes.NAMES:check(roster.has(id),zone+" "+id+" present")
	var layout:=corner()
	check(layout.size()==4,zone+" authored collision corner fixture")
	if layout.is_empty():return
	var start:Vector2=layout[0]
	var target:Vector2=layout[1]
	var original:Dictionary=game.zombies.filter(func(z):return z.kind=="depth_wolf")[0]
	var wolf:=original.duplicate(true)
	wolf.pos=start;wolf.home=start;wolf.spawn_anchor=start
	game.zombies=[wolf]
	var steps:=0
	var legal_path:=true
	while wolf.pos.distance_to(target)>6 and steps<300:
		var heading:Vector2=game._enemy_move_toward(wolf,target,1.0/60)
		wolf.pos=game._move(wolf.pos,heading*2.5,Paths.radius(wolf.kind))
		legal_path=legal_path and game.world.is_walkable(wolf.pos,Paths.radius(wolf.kind))
		steps+=1
	check(legal_path and wolf.pos.distance_to(target)<=6,zone+" wolf walks around obstruction (%d steps)"%steps)
	wolf.pos=start;wolf.repath=0.0
	wolf.heard_pos=target;wolf.heard_left=4.0;wolf.alert=4.0
	game.player_pos=target
	game.hurt_timer=0
	var acquired:=false
	var attacked:=false
	for i in 160:
		game._update_enemies(1.0/60)
		acquired=acquired or bool(wolf.get("seen_tracking",false))
		if wolf.get("rush_hit",false):
			attacked=true
			break
	check(acquired and attacked,zone+" wolf reacquires after obstruction and lands a rush")
	check(game.world.is_walkable(wolf.pos,15),zone+" no unsafe rush endpoint")
	# Force a rush into a real wall with the player just behind it.
	var wall_tested:=false
	for rect:Rect2 in game.world.raid_cover:
		var start_wall:=Vector2(rect.get_center().x,rect.position.y-22)
		var other_side:=Vector2(rect.get_center().x,rect.end.y+22)
		if not game.world.is_walkable(start_wall,16) or not game.world.is_walkable(other_side,16):continue
		if game._line_clear(start_wall,other_side):continue
		wolf.pos=start_wall;wolf.home=start_wall;wolf.spawn_anchor=start_wall;wolf.cooldown=0.0
		wolf.rush_left=.31;wolf.rush_dir=Vector2.DOWN;wolf.rush_hit=false;wolf.stun=0.0
		game.player_pos=other_side
		var blocked:Dictionary=game._trace_player_pellet(Vector2.UP,300)
		check(blocked.enemy==null,zone+" aiming cannot acquire through cover")
		game._update_enemies(.09)
		check(wolf.rush_left==0 and not wolf.rush_hit and game.world.is_walkable(wolf.pos,15),zone+" blocked pounce stops on original side")
		game.player_pos=start_wall+Vector2(5,0)
		wolf.pursuit_return=true;wolf.search_time=0.0;wolf.seen_tracking=false
		game._update_enemies(.02)
		check(not wolf.pursuit_return and wolf.seen_tracking,zone+" returning patrol recognizes visible nearby player")
		var along_wall:=start_wall+Vector2(0,9)
		var outside:=start_wall-Vector2(0,36)
		if game.world.is_walkable(along_wall,12) and game.world.is_walkable(outside,15):
			game.player_pos=along_wall
			wolf.pos=outside;wolf.cooldown=0.0;wolf.stun=0.0;wolf.windup=0.0;wolf.rush_left=0.0;wolf.rush_hit=false
			for i in 80:
				game._update_enemies(1.0/60)
				if wolf.rush_hit:break
			check(wolf.rush_hit,zone+" player along the wall can still be bitten")
		wall_tested=true
		break
	check(wall_tested,zone+" solid cover between firing positions")
	var snap:Dictionary=game._snapshot_zone()
	var wall:Vector2=layout[2]
	snap.enemies[0].pos=[wall.x,wall.y]
	snap.enemies[0].health=15
	snap.enemies.append(snap.enemies[0].duplicate(true))
	snap.enemies[1].id="prior-extra-basic"
	snap.enemies[1].kind="zombie"
	game._restore_zone(snap)
	check(game.zombies.size()==2 and game.zombies[0].id==original.id and game.zombies[0].health==15,zone+" old in-progress population/health stay intact")
	check(game.zombies[1].id=="prior-extra-basic" and game.world.is_walkable(game.zombies[0].pos,15),zone+" old blocked wolf repaired, old extra basic retained")

func loot() -> void:
	var seeds:Dictionary={}
	for seed_value in 30000:
		var item:=Hunt.roll("depth_wolf",10,seed_value)
		if not item.is_empty():seeds[item.rarity]=seed_value
		if seeds.size()==2:break
	check(seeds.size()==2,"both trophy witness seeds")
	for kind:String in Hunt.SPECIMENS:
		for rarity:int in [5,6]:
			var source_seed:int=seeds[rarity]
			var expect:=Hunt.roll(kind,10,source_seed)
			var id:String=expect.id
			var row:Dictionary=game.state.catalog[id]
			check(row.depth_trophy==kind and row.rarity==rarity and Codes.index().has(id),id+" belongs to source, registration and rarity")
			var enemy:Dictionary=game.zombies[0].duplicate(true)
			enemy.kind=kind;enemy.id=id;enemy.loadout=[];enemy.loot_dropped=false
			game.world_seed=source_seed^id.hash()
			game._raid_enemy_loot(enemy)
			var bag:Dictionary=game._find_object("raid_bag_%d_%s"%[game.world_seed,id])
			check(bag.get("contents",[]).any(func(e):return e.id==id and e.qty==1 and e.rarity==rarity),id+" actual drop in its bag")
			var count:int=game.world.objects.size()
			game._raid_enemy_loot(enemy)
			check(count==game.world.objects.size(),id+" single payout")
	check(Hunt.roll("boss",10,0).is_empty() and Hunt.roll("zombie",10,0).is_empty() and Hunt.roll("depth_wolf",0,0).is_empty(),"no loot on wrong sources")

func run() -> void:
	thinning()
	game=load("res://main.tscn").instantiate()
	var args:=OS.get_cmdline_user_args()
	game.save_directory_override=args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-depth023-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	check(game.start_profile(1,false,"变种巡猎").is_empty(),"isolated profile")
	game.world_seed=231331;game.raid_tier="no_return";game.raid_depth=10;game.in_raid=true
	for zone:String in ["dam","lab","harbor","hell","heaven"]:check_map(zone)
	loot()
	for player in game.audio.voices+game.audio.music_players:
		player.stop();player.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout
	print("DEPTH_PATROLS_023 ",JSON.stringify({"checks":checks,"errors":errors,"spawn":patrols}))
	quit(int(not errors.is_empty()))
