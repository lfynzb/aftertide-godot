extends SceneTree

const Ghost=preload("res://scripts/raid_ghost.gd")
const Melee=preload("res://scripts/melee_combat.gd")
const Laser=preload("res://scripts/weapon_laser.gd")
const Archive=preload("res://scripts/field_archive.gd")
var checks:=0
var errors:Array[String]=[]
var game

class CueRecorder:
	var notes:Array[String]=[]
	func play_sfx(name:String,_volume:float)->void:
		notes.append(name)

class Practice:
	var player_pos:=Vector2(0,0)
	var audio:=CueRecorder.new()
	var hits:=0
	func _hurt_target(_decoy:bool,_amount:float,_slot:String,_point:Vector2)->void:hits+=1
	func _enemy_move_toward(z:Dictionary,p:Vector2,_dt:float)->Vector2:return z.pos.direction_to(p)
	func _move(from:Vector2,offset:Vector2,_radius:float)->Vector2:return from+offset

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label);push_error(label)

func _initialize()->void:
	run.call_deferred()

func fixture()->Dictionary:
	return {"kind":"ghost","id":"test_ghost","facing":Vector2.LEFT,"pos":Vector2(28,0),"health":92.0,"alert":8.0,"stun":0.0}

func cycles()->void:
	for fps in [30,60,120]:
		var arena:=Practice.new()
		var unit:=fixture()
		var invalid_hits:=0
		var hit_count:=0
		var exposed:=0.0
		var warning:=0.0
		var dt:=1.0/float(fps)
		for j in range(fps*12):
			var old_hits:=arena.hits
			Ghost.step(arena,unit,dt,true,false,arena.player_pos,77,1)
			if unit.ghost_phase=="solid":exposed+=dt
			if unit.ghost_phase=="rising":warning+=dt
			if arena.hits!=old_hits:
				if Ghost.phased(unit) or warning<.80 or exposed<1.0:invalid_hits+=1
				hit_count+=1
		check(invalid_hits==0 and hit_count>=1,"only strike after reveal + separate attack tell @"+str(fps))
		check(hit_count<=2 and arena.audio.notes.has("ghost_reveal") and arena.audio.notes.has("ghost_strike"),"one strike each cycle with both cues @"+str(fps))
	var arena:=Practice.new()
	var ghost:=fixture()
	ghost.ghost_phase="solid";ghost.ghost_left=2.2;ghost.ghost_swing=0.0;ghost.ghost_swung=false
	Ghost.step(arena,ghost,.01,true,false,Vector2.ZERO,77,1)
	check(ghost.ghost_swing>0,"strike locks to original bearing")
	for j in 45:Ghost.step(arena,ghost,.016,true,false,Vector2(45,80),77,1)
	check(arena.hits==0,"ordinary lateral movement dodges locked swing")

func spawns()->void:
	var groups:=[{"night":false,"rank":0},{"night":false,"rank":2},{"night":false,"rank":3},{"night":true,"rank":0}]
	for g in groups:
		var entries:Array=[]
		for i in 360:entries.append({"spawn_id":"sample_%d"%i,"kind":"zombie"})
		entries.append({"spawn_id":"named","kind":"boss"})
		entries.append({"spawn_id":"named2","kind":"depth_wolf"})
		var clone:=entries.duplicate(true)
		Ghost.promote(entries,705,g.night,g.rank)
		Ghost.promote(clone,705,g.night,g.rank)
		check(entries==clone,"seeded repeat %s"%str(g))
		var count:=entries.filter(func(it):return it.kind=="ghost").size()
		check(count==(3 if g.night else 2 if g.rank>=3 else 0),"eligible encounter %s"%str(g))
		check(entries[-1].kind=="depth_wolf" and entries[-2].kind=="boss","keeps named and depth foes")

func run()->void:
	cycles()
	spawns()
	check(Archive.ids().has("ghost") and Archive.title("ghost")=="幽灵","bestiary data")
	var directory:=OS.get_temp_dir().path_join("aftertide-ghost-check-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=directory
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	check(game.start_profile(1,false,"幽灵验收").is_empty(),"profile")
	game.skip_tutorial();game.hud.close_panels();game.deploy_raid("dam","normal",0,"none",true)
	check(game.in_raid and game.raid_night,"real night raid")
	var start:Vector2=game.player_pos
	var dir:=Vector2.RIGHT
	for i in 16:
		dir=Vector2.from_angle(i*TAU/16)
		if game._line_clear(start,start+dir*120):break
	var ghost:Dictionary=game.zombies[0].duplicate(true)
	ghost.kind="ghost";ghost.pos=start+dir*32;ghost.home=ghost.pos;ghost.spawn_anchor=ghost.pos
	ghost.health=100.0;ghost.max_health=100.0;ghost.shield=0.0
	var other:Dictionary=ghost.duplicate(true);other.kind="zombie";other.id="target_behind";other.pos=start+dir*75
	game.zombies.assign([ghost,other]);game.player_facing=dir
	for phase in ["veil","rising","fading"]:
		ghost.ghost_phase=phase;ghost.ghost_left=.3
		check(is_same(game._trace_player_pellet(dir,110).enemy,other),"bullet passes "+phase)
		check(is_same(Melee._nearest_soul_target(game,start,dir,105),other),"soul passes "+phase)
		check(not Melee._valid_target(ghost),"melee does not consume contact "+phase)
		check(Laser.clear_distance(game,start,dir,108)>58,"laser passes "+phase)
		var hp:float=ghost.health
		game._hit_enemy(ghost,5000);game._hit_enemy(ghost,200,-1,"vest",0,false,true,1,true)
		check(ghost.health==hp,"immune to gun, AOE or melee in "+phase)
		game.effects.clear();game._apply_elemental_effect(other,"thunder",10)
		check(not game.effects.any(func(f):return f.kind=="elemental_thunder" and f.has("end")),"chain skips "+phase)
	ghost.ghost_phase="solid";ghost.ghost_left=2.0;ghost.ghost_swing=0.0;ghost.ghost_swung=false
	check(is_same(game._trace_player_pellet(dir,110).enemy,ghost) and Melee._valid_target(ghost),"solid is hittable")
	check(is_same(Melee._nearest_soul_target(game,start,dir,105),ghost) and Laser.clear_distance(game,start,dir,108)<38,"solid target intercepts")
	game._hit_enemy(ghost,100.0,4,"vest",1,false,true,1,true)
	check(ghost.health<100.0,"solid takes direct damage")
	if ghost.health>0:game._hit_enemy(ghost,9999,4,"vest",1,false,true,1,true)
	game._hit_enemy(ghost,9999)
	check(game.expedition.monster_kills.get("ghost",0)==1 and not game.corpses.any(func(body):return body.kind=="ghost"),"single kill registration and spectral remains")
	check(game.effects.any(func(effect):return effect.kind=="ghost_disperse"),"death visual")
	check(game.audio.sounds.has("ghost_reveal") and game.audio.sounds.has("ghost_strike"),"both cues loaded")
	print("GHOST_022 ",JSON.stringify({"checks":checks,"errors":errors}))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;quit(int(not errors.is_empty()))
