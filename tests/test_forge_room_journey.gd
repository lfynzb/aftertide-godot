extends SceneTree
## Real deployment, hatch, workspace save, death-loot path, ordinary return, and re-entry.
const Rooms:=preload("res://scripts/forge_rooms.gd")
const Archive:=preload("res://scripts/field_archive.gd")
var checks:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func surface_stats(game,variant:String)->Dictionary:
	var found:Dictionary={}
	for mob:Dictionary in game.zombies:
		if mob.get("boss_variant","")==variant:
			found=mob.duplicate(true)
			break
	if found.is_empty():return {}
	var opening_armor:float=game._enemy_armor_rating(found,"vest")
	var hp:float=found.max_health
	var shield:float=found.shield_max
	if RaidCatalog.supports_boss_rebirth("boss",variant,game.raid_tier):
		game._begin_boss_second_form(found)
		hp+=float(found.max_health)
		shield+=float(found.shield_max)
	return {"hp":hp,"shield":shield,"armor":opening_armor,"late_armor":game._enemy_armor_rating(found,"vest")}

func check_vitality(game,id:String,chapter:int,surface:Dictionary)->Dictionary:
	var boss:Dictionary=game._forge_room_boss(id)
	var scale:=1.10 if chapter==5 else 1.15
	check(is_equal_approx(boss.health,surface.hp*scale),id+" full reference life")
	check(is_equal_approx(boss.shield,surface.shield*scale),id+" full reference shields")
	check(is_equal_approx(game._enemy_armor_rating(boss,"vest"),surface.armor),id+" first armor pool")
	print("%s / %s / HP %.0f / shield %.0f / surface %.0f+%.0f / x%.2f" % [id,game.active_raid_depth(),boss.health,boss.shield,surface.hp,surface.shield,scale])
	# Pre-update saves have smaller absolute values and no marker. Recompute once from actual raid templates.
	var snapshot:Dictionary=game._snapshot_zone()
	var old:Dictionary=snapshot.enemies[0]
	old.erase("forge_vitality_schema")
	old.max_health=4200.0
	old.health=2100.0
	old.shield=float(boss.shield_max)*.25/Rooms.pool_scale(boss.boss_variant,game.raid_tier)
	game._restore_zone(snapshot)
	boss=game._forge_room_boss(id)
	check(is_equal_approx(boss.health,surface.hp*scale*.5) and is_equal_approx(boss.shield,surface.shield*scale*.25),id+" preserve legacy wounds")
	check(is_equal_approx(game._enemy_armor_rating(boss,"vest"),surface.late_armor),id+" last armor pool")
	game._restore_zone(game._snapshot_zone())
	boss=game._forge_room_boss(id)
	check(is_equal_approx(boss.health,surface.hp*scale*.5) and is_equal_approx(boss.shield,surface.shield*scale*.25),id+" idempotent vitality upgrade")
	return boss

func exposed_point(game,boss:Dictionary,room:String)->Vector2:
	for mark:Array in Rooms._shapes(boss,room):
		var a:=Vector2(mark[0],mark[1])
		var b:=Vector2(mark[2],mark[3])
		for weight:float in [.5,.35,.65,0.,1.]:
			var point:=a.lerp(b,weight)
			if game.world.is_walkable(point,12) and game._line_clear(boss.pos,point):return point
	return Vector2.INF

func check_two_beat_save(game,boss:Dictionary,room:String)->Dictionary:
	# Advance to the third score using the room's actual interruption mechanism.
	var profile:Dictionary=game._combat_settings()
	for skipped in range(2):
		var lever:Dictionary=game.world.get_object(room+"_control_"+str(int(boss.forge_sequence)%2))
		Rooms.use_control(game,lever)
		game._update_boss(boss,float(boss.forge_timer)+.01,profile)
		game._update_boss(boss,float(boss.forge_cooldown)+.01,profile)
	var first:=exposed_point(game,boss,room)
	check(first.is_finite(),room+" first beat crosses reachable ground")
	if not first.is_finite():return boss
	# A normal bare new-game character would die to a tier-ten blow. Keep the full
	# production damage path, then return HP to its real cap before touching the save.
	game.state.health=1000000.0
	game.hurt_timer=0
	game.player_pos=first
	game._update_boss(boss,float(boss.forge_timer)+.001,profile)
	check(game.state.health<1000000.0 and boss.get("forge_hit",false),room+" first beat really dealt damage")
	game.state.health=game.state.max_health()
	check(boss.get("forge_beat",0)==1 and boss.forge_timer>0,room+" live second beat to persist")
	game._update_boss(boss,.21,profile)
	var expected:=boss.duplicate(true)
	check(game.save_game(false) and game.load_game(),room+" actual disk round-trip during follow-up")
	boss=game._forge_room_boss(room)
	for field:String in ["forge_move","forge_sequence","forge_beat","forge_hit","forge_target","forge_origin","forge_shadow_path"]:
		check(boss.get(field)==expected.get(field),room+" saved "+field)
	check(is_equal_approx(boss.phase_max,expected.phase_max) and is_equal_approx(boss.phase,boss.forge_timer) and boss.boss_action=="forge_cast"
		and is_equal_approx(boss.forge_timer,expected.forge_timer),room+" resumes halfway through the same warning")
	var second:=exposed_point(game,boss,room)
	check(second.is_finite(),room+" follow-up crosses reachable ground")
	if not second.is_finite():return boss
	game.player_pos=second
	game.hurt_timer=0
	var health:float=game.state.health
	var shield:float=game.state.shield
	game._update_boss(boss,float(boss.forge_timer)+.001,profile)
	check(is_equal_approx(game.state.health,health) and is_equal_approx(game.state.shield,shield) and boss.boss_action=="idle",room+" no replay damage after loading")
	# Previous releases have an in-flight binary-pattern cast but no new score fields.
	var legacy:Dictionary=game._snapshot_zone()
	var enemy:Dictionary=legacy.enemies[0]
	for field:String in ["forge_move","forge_beat","forge_hit","forge_origin","phase_max"]:
		enemy.erase(field)
	enemy.forge_timer=.44
	enemy.forge_target=[830.,640.]
	enemy.forge_pattern=1
	enemy.forge_sequence=1
	game._restore_zone(legacy)
	boss=game._forge_room_boss(room)
	check(boss.get("forge_move","")=="" and is_equal_approx(boss.forge_timer,.44) and not Rooms._shapes(boss,room).is_empty(),room+" legacy telegraph remains playable")
	Rooms.use_control(game,game.world.get_object(room+"_control_1"))
	game._update_boss(boss,.45,profile)
	game.player_pos=Vector2(835,660)
	game._update_boss(boss,float(boss.forge_cooldown)+.01,profile)
	check(boss.get("forge_move","")!="" and int(boss.forge_sequence)==2,room+" next cast joins new rotation")
	return boss

func run()->void:
	var folder:="/tmp/aftertide-forge-interior-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	var game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	await process_frame
	game.start_mode("extraction",false)
	if game.hud.panel_name=="training_offer":game.hud.answer_training_offer(false)
	game.expedition.credits=15000000
	# An ordinary post-chapter trip has no contract selected; every banked station remains accessible.
	for zone:String in Rooms.ZONES:
		game.expedition.forge_progress[zone]=10
		game.expedition.no_return_map_ranks[zone]=10
		game.deploy_raid(zone,"no_return",10)
		check(game.in_raid and game.raid_forge.is_empty() and game.forge_live,zone+" post-story free deployment")
		var uid:String=game.raid_uid
		var elapsed:float=241
		game.raid_elapsed=elapsed
		var surface:Vector2i=game.raid_boss_progress()
		var reference:=surface_stats(game,Rooms.surface_reference(Rooms.boss_id(zone,10)))
		check(not reference.is_empty(),zone+" native primary is present")
		for chapter:int in [5,10]:
			var id:=Rooms.room_id(zone,chapter)
			var door:Dictionary=game.world.get_object(id+"_entrance")
			if door.is_empty():
				check(false,id+" missing door")
				continue
			game.player_pos=door.pos
			game.hud.close_panels()
			game._interact()
			check(game.world.forge_room==id,id+" walk through real hatch")
			var entry_cell:=Vector2i(game.world.spawn_position/game.GRID)
			for point:Vector2 in [Rooms.THRONE,Rooms.CONTROL_POINTS[0],Rooms.CONTROL_POINTS[1],Rooms.RETURN_POINT]:
				var target_cell:=Vector2i(point/game.GRID)
				check(not game.navigation.get_id_path(entry_cell,target_cell).is_empty(),id+" reachable on live navigation grid "+str(point))
			if game.world.forge_room!=id:continue
			check(game.raid_uid==uid and is_equal_approx(game.raid_elapsed,elapsed),id+" timer and same raid")
			check(game._nearest_extraction().is_empty() and game.raid_boss_progress()==surface,id+" no extraction or surface boss credit")
			var boss:Dictionary=game._forge_room_boss(id)
			check(not boss.is_empty() and game.zombies.size()==1,id+" one guardian")
			if boss.is_empty():continue
			boss=check_vitality(game,id,chapter,reference)
			game.player_pos=Vector2(835,660)
			boss.forge_cooldown=0.0
			game._update_boss(boss,.05,game._combat_settings())
			check(boss.get("forge_timer",0)>0,id+" real attack windup")
			var available:float=boss.health
			var remaining:float=boss.forge_timer
			check(game.save_game(false) and game.load_game(),id+" save & resume inside")
			boss=game._forge_room_boss(id)
			check(not boss.is_empty() and is_equal_approx(boss.get("forge_timer",-9),remaining) and is_equal_approx(boss.health,available),id+" phase and vitality persisted")
			if chapter==10:boss=check_two_beat_save(game,boss,id)
			game._hit_enemy(boss,available*1000.0,6)
			check(boss.get("loot_dropped",false),id+" kill opens a bag")
			var bags:Array=game.world.objects.filter(func(o):return o.get("dynamic_loot",false))
			check(bags.size()==1 and (bags[0].contents as Array).size()>0 and Archive.key(boss)==id+"_boss",id+" registered and native loot present")
			if bags.is_empty():continue
			var bag:String=bags[0].id
			bags[0].contents=[]
			game.world.mark_looted(bag)
			game.player_pos=Rooms.RETURN_POINT
			game._interact()
			check(game.world.forge_room.is_empty() and game.in_raid and game.raid_elapsed==elapsed,id+" back to original raid")
			door=game.world.get_object(id+"_entrance")
			game.player_pos=door.pos
			game._interact()
			var old_boss:Dictionary=game._forge_room_boss(id)
			var old_bag:Dictionary=game.world.get_object(bag)
			check(old_boss.get("loot_dropped",false) and old_boss.health<=0 and old_bag.get("looted",false) and old_bag.get("contents",[1]).is_empty(),id+" no respawn or refill")
			game.player_pos=Rooms.RETURN_POINT
			game._interact()
		game.raid_relay_active=true
		game._finish_extraction()
		check(not game.in_raid and game.raid_report.success,zone+" one ordinary settlement")
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	print("Forge journey checks %d, failures %d"%[checks,failed])
	quit(1 if failed else 0)
