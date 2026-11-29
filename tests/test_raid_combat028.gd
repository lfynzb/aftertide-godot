extends SceneTree

const Deep := preload("res://scripts/depth_infected.gd")
const Encounter := preload("res://scripts/depth_encounters.gd")
const Guide := preload("res://scripts/field_archive.gd")
const CameraLimits := preload("res://scripts/scope_camera.gd")
var game
var template: Dictionary
var origin := Vector2.ZERO
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition:bool,label:String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		push_error(label)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("aftertide028-combat-"+str(OS.get_process_id()))
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.session_started=true
	game.game_mode="extraction"
	game.raid_tier="no_return"
	game.raid_depth=4
	game.in_raid=true
	game._switch_raid_world("dam",true)
	game.hud.close_panels()
	template=game.zombies[0].duplicate(true)
	origin=find_clear_patch()
	expect(origin!=Vector2.ZERO,"dam has walkable retreat and approach routes")
	if origin!=Vector2.ZERO:
		check_magic()
		check_puppet()
		check_wolf()
		check_depth_knockback()
	check_camera()
	print("RAIDCOMBAT028 ",JSON.stringify({"checks":checks,"errors":failures}))
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))

func find_clear_patch() -> Vector2:
	for x in range(250,int(game.world.world_size.x)-400,24):
		for y in range(250,int(game.world.world_size.y)-250,24):
			var point:=Vector2(x,y)
			if not game.world.is_walkable(point,18.0):continue
			if game.raid_footpaths.corridor(game.world,point-Vector2(155,0),point+Vector2(185,0),18.0):
				return point
	return Vector2.ZERO

func actor(kind:String,offset:Vector2=Vector2.ZERO,suffix:String="") -> Dictionary:
	var result:=template.duplicate(true)
	var position:=origin+offset
	result.merge({"id":kind+suffix,"kind":kind,"pos":position,"spawn_anchor":position,
		"home":position,"last_seen_pos":game.player_pos,"health":500.0,"max_health":500.0,
		"shield":0.0,"shield_max":0.0,"alert":8.0,"stun":0.0,"windup":0.0,"cooldown":2.0,
		"pursuit_return":false,"loot_dropped":false,"biological_schema":2,"normal_loadout_checked":true},true)
	return result

func check_magic() -> void:
	game.player_pos=origin+Vector2(155,0)
	var caster:=actor(Deep.MAGIC,Vector2(-120,0))
	var other:=actor(Deep.MAGIC,Vector2(-90,4),"two")
	var fighter:=actor("runner")
	var reference:=fighter.duplicate(true)
	game.zombies=[reference]
	game._step_enemies(.1)
	var baseline_travel:=origin.distance_to(Vector2(reference.pos))
	game.zombies=[fighter,caster,other]
	game._step_enemies(.1)
	expect(baseline_travel>0.0 and is_equal_approx(origin.distance_to(Vector2(fighter.pos)),baseline_travel*1.35),"two sources give only a 35% movement bonus")
	var baseline_elapsed:=2.0-float(reference.cooldown)
	expect(is_equal_approx(2.0-float(fighter.cooldown),baseline_elapsed*1.35),"two sources give only a 35% attack charge bonus")
	var cat:=actor("depth_bomber")
	var wired:=cat.duplicate(true)
	cat.windup=.5
	wired.windup=.5
	game.zombies=[cat]
	game._step_enemies(.1)
	game.zombies=[wired,caster]
	game._step_enemies(.1)
	expect(is_equal_approx(float(cat.windup),.40) and is_equal_approx(float(wired.windup),.365),"active attack cast advances 35% faster under aura")
	var outsider:=actor("runner",Vector2(565,0),"outside")
	var armed:=actor(RaidCatalog.ACE_KIND,Vector2(30,0))
	var boss:=actor("boss")
	var dead:=actor("runner",Vector2.ZERO,"dead")
	dead.health=0.0
	var ids:=Deep.magic_aura_recipients([caster,other,fighter,outsider,armed,boss,dead])
	expect(ids.size()==1 and ids.has(fighter.id),"buff applies only to nearby living infected allies")
	caster.health=0.0
	other.pursuit_return=true
	expect(Deep.magic_aura_recipients([caster,other,fighter]).is_empty(),"dying or leashing casters stop providing the aura")
	expect(Guide.ids().has(Deep.MAGIC) and Guide.title(Deep.MAGIC)=="魔音" and Guide.group(Deep.MAGIC)=="深层变种","魔音 is correctly entered in the bestiary")
	expect(is_equal_approx(Deep.melee_multiplier(Deep.MAGIC),.50) and is_equal_approx(Deep.melee_multiplier(Encounter.MASTER),.50) and Deep.melee_multiplier("depth_pumpkin")==0.0,"variant physical melee guard is half with the existing pumpkin exception")

func check_puppet() -> void:
	var master:=actor(Encounter.MASTER)
	master.bear_called=true
	game.zombies=[master]
	game.player_pos=origin+Vector2(145,0)
	var gap:=origin.distance_to(Vector2(game.player_pos))
	game._step_enemies(.16)
	expect(Vector2(master.pos).distance_to(Vector2(game.player_pos))>gap+3.0,"puppeteer backs away while its bear is active")
	master.pos=origin-Vector2(110,0)
	var before:Vector2=master.pos
	game._step_enemies(.12)
	expect(Vector2(master.pos).is_equal_approx(before),"puppeteer holds position at optimal distance")

func check_wolf() -> void:
	game.player_pos=origin+Vector2(48,0)
	game.player_facing=Vector2.RIGHT
	var wolf:=actor("depth_wolf")
	game.zombies=[wolf]
	game._hit_enemy(wolf,5.0,-1,"vest",0.0,false,false,1.0,true)
	expect(Vector2(wolf.pos).is_equal_approx(origin),"ordinary strike doesn't displace a wolf")
	game.operator_shield_knockback(game.player_pos,95.0)
	expect(Vector2(wolf.pos).is_equal_approx(origin),"guardian shockwave doesn't displace a wolf")
	game._apply_elemental_effect(wolf,"gale",1.0)
	expect(Vector2(wolf.pos).distance_to(origin)>30.0,"elemental wind still displaces a wolf")
	var other:=actor("runner")
	game.zombies=[other]
	game._hit_enemy(other,5.0,-1,"vest",0.0,false,false,1.0,true)
	expect(Vector2(other.pos).distance_to(origin)>15.0,"regular infected still get displaced")

func check_depth_knockback() -> void:
	game.player_pos=origin+Vector2(48,0)
	var other:=actor("runner")
	game.zombies=[other]
	for depth:int in range(5,11):
		game.raid_depth=depth
		other.pos=origin
		game._hit_enemy(other,5.0,-1,"vest",0.0,false,false,1.0,true)
		expect(is_equal_approx(Vector2(other.pos).distance_to(origin),maxf(0.0,17.0-4.0*(depth-5))),"flat knockback deduction at depth "+str(depth))
	other.pos=origin
	game._apply_elemental_effect(other,"gale",1.0)
	expect(is_equal_approx(Vector2(other.pos).distance_to(origin),18.0),"stronger wind displacement loses the same 20 points at depth ten")
	game.raid_depth=4

func check_camera() -> void:
	for viewport:Vector2 in [Vector2(1280,960),Vector2(1920,1080),Vector2(3440,1440),Vector2(3840,2160)]:
		var zoom:=Vector2(1.3,1.3)
		var field:=Vector2(3000,1700)
		var bound:Vector2=(viewport*.5/zoom).min(field*.5)
		expect(CameraLimits.clamp_to_field(Vector2.ZERO,viewport,zoom,field).is_equal_approx(bound),"top-left viewport stays within field at "+str(viewport))
		expect(CameraLimits.clamp_to_field(field,viewport,zoom,field).is_equal_approx(field-bound),"bottom-right viewport stays within field at "+str(viewport))
		expect(CameraLimits.clamp_to_field(field*.5,viewport,zoom,field).is_equal_approx(field*.5),"interior viewport centers normally at "+str(viewport))
	game.zombies=[]
	game.focus_paused=true
	game.player_pos=Vector2(36,36)
	game.camera.position=Vector2.ZERO
	game._process(.10)
	var expected:Vector2=game._field_camera_center(game.player_pos)
	expect(Vector2(game.camera.position).is_equal_approx(expected) and expected.x>game.player_pos.x,"live camera holds at the edge while the player moves off centre")
	game.player_pos=game.world.world_size*.50
	game._process(1.0)
	expect(Vector2(game.camera.position).distance_to(Vector2(game.player_pos))<.5,"camera smoothly recentres inland")
	game.in_raid=false
	expect(Vector2(game._field_camera_center(Vector2.ZERO)).is_equal_approx(Vector2(128,128)+game.get_viewport_rect().size/(2.0*game.camera.zoom)),"camera boundary remains active during raid transitions")
