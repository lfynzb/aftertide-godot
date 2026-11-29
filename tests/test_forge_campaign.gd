extends SceneTree

const Chapters := preload("res://scripts/forge_chapters.gd")
const Puzzles := preload("res://scripts/forge_puzzles.gd")
const Rooms := preload("res://scripts/forge_rooms.gd")
const Wing := preload("res://scripts/raid_workshop_gear.gd")
const Ghost := preload("res://scripts/raid_ghost.gd")

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _extract() -> void:
	game.hud.close_panels()
	if not game._relay_ready():
		var relay: Dictionary = game._object_by_type("raid_relay")
		check(not relay.is_empty() and _operate(str(relay.id)) and game.raid_relay_active,game.world.zone_id+" activate actual extraction relay")
	game.player_pos = game.extraction_point
	game._interact()
	game._tick_raid(5.1)

func _boss(variant: String) -> Dictionary:
	for target: Dictionary in game.zombies:
		if target.get("boss_variant","")==variant:
			return target
	return {}

# Time between shots and walking between encounters are accelerated. The equipped
# gun, cartridges, hit tests, phase changes, assignments and loot use runtime code.
func _equip(id: String) -> void:
	var current: Dictionary = game.state.get_active_weapon()
	if current.get("id","") == id:
		return
	if not current.is_empty():
		game.store_base_item(str(current.uid))
	var gun: Dictionary = game.test_lab._sample_gear(id,6,{"element":"frost","stage":5,"affixes":{"damage":40}})
	check(game.state.receive_and_equip(gun,"weapon",[]).ok,"equip "+id)
	game.state.select_weapon("weapon")

func _aim(at: Vector2, avoid: Vector2 = Vector2.INF) -> bool:
	for offset in range(16):
		var p := at + Vector2.from_angle(offset * TAU / 16.0) * 45.0
		if not game.world.is_walkable(p,12) or not game._shot_line_clear(p,at):
			continue
		if avoid.is_finite() and Geometry2D.get_closest_point_to_segment(avoid,p,at).distance_to(avoid)<29.0:
			continue
		game.player_pos=p
		game.player_facing=p.direction_to(at)
		return true
	return false

func _fire() -> bool:
	var gun: Dictionary = game.state.get_active_weapon()
	if gun.is_empty():return false
	if int(gun.ammo)<=0:
		if game.state.ammo_available(gun)<=0:
			var ammo_id: String = game.state.catalog[gun.id].ammo_type
			if not game.state.add_item(ammo_id,game.state.magazine_capacity(gun),6):
				return false
		game._reload()
		game._advance_reload_timer(game.reload_timer+.001,false)
		gun=game.state.get_active_weapon()
	var previous := int(gun.ammo)
	game.cooldown=0
	game._attack()
	return previous>0 and int(gun.ammo)==previous-1

func _fight(enemy: Dictionary, until_second_form: bool = false) -> bool:
	if enemy.is_empty():return false
	var profile: Dictionary = game._combat_settings()
	for shot in range(1500):
		if float(enemy.health)<=0.0:return not until_second_form
		if until_second_form and int(enemy.get("boss_form",1))==2:return true
		if enemy.get("boss_rebirth",0.0)>0:
			game._update_boss(enemy,enemy.boss_rebirth+.01,profile)
		if not _aim(enemy.pos):return false
		if Ghost.phased(enemy):
			# The enemy becomes targetable after its normal reveal animation.
			for tick in range(90):
				Ghost.step(game,enemy,.05,true,false,game.player_pos,0.0,1.0)
				if not Ghost.phased(enemy):break
		if not _fire():return false
		# Expired particles and off-screen sound do not need rendering headlessly.
		game.effects.clear()
	return false

func _mark_gun_target(enemy: Dictionary, spec: Dictionary, tag: String) -> void:
	if int(spec.marks)==0 or enemy.is_empty():return
	if spec.target=="michael":
		check(_fight(enemy,true),tag+" shoot through first form")
		game._update_boss(enemy,1.0,game._combat_settings())
		game._update_boss(enemy,.05,game._combat_settings())
	for mark in range(int(spec.marks)):
		var at: Vector2
		var avoid := Vector2.INF
		if not game.world.forge_room.is_empty():
			game.player_pos=Rooms.THRONE+Vector2(0,100)
			for tick in range(150):
				game.raid_elapsed+=.05
				game._update_boss(enemy,.05,game._combat_settings())
				if enemy.get("forge_timer",0.0)>0 and not enemy.get("forge_disabled",false):break
			at=Rooms.CONTROL_POINTS[int(enemy.get("forge_sequence",0))%2]
		elif spec.target=="michael":
			check(Wing.exposed(enemy),tag+" wing really opens in second form")
			at=Wing.wing_position(enemy)
			avoid=enemy.pos
		else:
			# Each call uses a newly opened bypass window. The trigger itself goes
			# through the same gun ray that hits ordinary enemies.
			game._tick_raid(19.0)
			check(_operate("forge_weak_control") and game.forge_fixture_exposed(enemy),tag+" open bypass")
			at=game.forge_fixture_point(enemy)
			avoid=enemy.pos
		check(_aim(at,avoid) and _fire() and int(game.raid_forge.marks)==mark+1,tag+" hit actual weak point "+str(mark+1))
		if mark==0 and spec.marks==2 and not str(spec.target).is_empty():
			game._tick_raid(3.5)
			check(not game.forge_fixture_exposed(enemy) and _fire() and int(game.raid_forge.marks)==1,tag+" first disabled fixture cannot count again")


func _operate(id: String) -> bool:
	var object: Dictionary = game.world.get_object(id if id.begins_with(game.world.zone_id+"_") else game.world.zone_id+"_"+id)
	if object.is_empty():
		return false
	game.hud.close_panels()
	game.player_pos=object.pos
	game._interact()
	return true

func _interactable_from_spawn(position: Vector2) -> bool:
	var start := Vector2i(game.world.spawn_position/48.0)
	for sy in range(-1,2):
		for sx in range(-1,2):
			var source := start+Vector2i(sx,sy)
			if not game.navigation.region.has_point(source) or game.navigation.is_point_solid(source):
				continue
			var cell := Vector2i(position/48.0)
			for y in range(-2,3):
				for x in range(-2,3):
					var target := cell+Vector2i(x,y)
					var center := Vector2(target)*48.0+Vector2(24,24)
					if center.distance_to(position)>70 or not game._line_clear(center,position):
						continue
					if not game.navigation.region.has_point(target) or game.navigation.is_point_solid(target):
						continue
					if not game.navigation.get_id_path(source,target).is_empty():
						return true
	return false

func _puzzle(tag: String) -> void:
	var task: Dictionary = game.raid_forge
	var solution: String = task.puzzle.answer
	check(Puzzles.generate(task.zone,int(task.chapter),game.world_seed)==task.puzzle,tag+" deterministic evidence")
	for i in range(3):
		check(_operate("forge_clue_"+str(i)),tag+" clue")
	check(game.forge_task_view().clues.size()==3,tag+" clue journal")
	var terminal: Dictionary = game.world.get_object(game.world.zone_id+"_forge_terminal")
	game.player_pos=terminal.pos
	check(game.forge_task_view().can_submit,tag+" physical keypad")
	var wrong := "0"+solution.substr(1) if solution.begins_with("1") else "1"+solution.substr(1)
	for i in range(3):
		game.submit_forge_code(wrong)
	check(int(task.wrong)==3 and not task.done,tag+" alarm and retry")
	check(game.save_game(false) and game.load_game() and game.raid_forge.puzzle.answer==solution,tag+" restored same code")
	game.submit_forge_code(solution)
	check(bool(game.raid_forge.done),tag+" correct")
	game.hud.close_panels()

func _clear_surface(tag: String) -> void:
	for enemy: Dictionary in game.zombies:
		if enemy.kind=="boss" and float(enemy.health)>0:
			check(_fight(enemy),tag+" defeat "+str(enemy.id))
	var progress: Vector2i = game.raid_boss_progress()
	check(progress.y>0 and progress.x==progress.y,tag+" all native bosses cleared")

func _cut_treatment(number: int, tag: String) -> void:
	var medic: Dictionary = {}
	for enemy: Dictionary in game.zombies:
		if str(enemy.id).begins_with("forge_wave_%d_"%number) and enemy.kind==game.Encounters.MEDIC:
			medic=enemy
			break
	if medic.is_empty():
		check(false,tag+" wave has a healer")
		return
	var before := int(game.raid_forge.marks)
	check(before==number-2,tag+" idle or unrelated healer gives no credit")
	for tick in range(140):
		game._tick_raid(.05)
		game._update_enemies(.05)
		var live_field: bool = game.projectiles.any(func(p):return p.kind==game.Encounters.FIELD and p.get("source_id","")==medic.id)
		if (number==2 and medic.windup>0) or (number==3 and live_field):
			break
	check(_operate("forge_defense_0") and int(game.raid_forge.marks)==before+1,tag+" interrupt a real cast or field")
	check(float(medic.windup)<=0 and not game.projectiles.any(func(p):return p.kind==game.Encounters.FIELD and p.get("source_id","")==medic.id),tag+" treatment actually stopped")

func _defend(tag: String) -> void:
	check(_operate("forge_defense"),tag+" starts")
	for number in range(1,4):
		check(int(game.raid_forge.round)==number,tag+" wave begins")
		check(game.zombies.any(func(z):return str(z.id).begins_with("forge_wave_%d_"%number) and z.health>0),tag+" spawns defenders")
		check(_operate("forge_defense_0"),tag+" works the console")
		if game.raid_forge.zone=="lab" and int(game.raid_forge.chapter)==8 and number>=2:
			_cut_treatment(number,tag)
		for enemy: Dictionary in game.zombies.duplicate():
			if str(enemy.id).begins_with("forge_wave_%d_"%number):
				check(_fight(enemy),tag+" defeat "+str(enemy.id))
		game.player_pos=game.world.get_object(game.world.zone_id+"_forge_defense_0").pos
		game._tick_raid(15.1)
	check(bool(game.raid_forge.done),tag+" defense complete")
	
func run() -> void:
	var folder := OS.get_temp_dir().path_join("aftertide-forge-campaign-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.start_profile(1,false,"神铸站验收").is_empty(),"formal save")
	game.expedition.credits=20000000
	for zone: String in Chapters.ZONES:
		check(game.expedition.forge_available(zone)==0,zone+" base no-return gate closed")
		_equip("scar_h")
		game.deploy_raid(zone,"no_return",0)
		_clear_surface(zone+" base")
		_extract()
		check(not game.in_raid and game.expedition.forge_available(zone)==1,zone+" base clear opens chapter one")
		for number in range(1,11):
			var tag := "%s %d"%[zone,number]
			var spec := Chapters.entry(zone,number)
			check(game.select_forge_chapter(zone,number),tag+" select")
			_equip(str(spec.gun) if spec.kind=="gun" else "scar_h")
			game.deploy_raid(zone,"no_return",number,"none",spec.night)
			check(game.in_raid and int(game.raid_forge.get("chapter",0))==number,tag+" deployment")
			if not game.in_raid:
				continue
			for object: Dictionary in game.world.objects:
				if str(object.type).begins_with("forge_"):
					check(_interactable_from_spawn(object.pos),tag+" reachable "+str(object.id))
			match str(spec.kind):
				"puzzle":
					_puzzle(tag)
				"defense":
					_defend(tag)
				"gun":
					var variant: String = spec.target
					if variant.is_empty():
						variant=Rooms.boss_id(zone,5)
						check(_operate(Rooms.room_id(zone,5)+"_entrance"),tag+" return to open outer room")
					var target := _boss(variant)
					check(not target.is_empty(),tag+" designated target")
					_mark_gun_target(target,spec,tag)
					check(_fight(target),tag+" shoot the designated target")
					check(bool(game.raid_forge.done),tag+" credited to the actual gun")
					if not game.world.forge_room.is_empty():
						_operate(game.world.forge_room+"_return")
				"boss":
					var id := Rooms.room_id(zone,number)
					if number==10:
						check(_operate(id+"_entrance") and game.world.forge_room.is_empty(),tag+" room requires surface clear")
						_clear_surface(tag)
					check(_operate(id+"_entrance") and game.world.forge_room==id,tag+" entry")
					check(_fight(game._forge_room_boss(id)),tag+" shoot down the guardian")
					check(_operate(id+"_return") and game.world.forge_room.is_empty(),tag+" return to surface")
			if number<10:
				_clear_surface(tag)
			_extract()
			check(not game.in_raid and game.raid_report.get("forge",{}).get("done",false),tag+" formal chapter settlement")
			check(game.expedition.forge_completed(zone)==number,tag+" progression")
			if not game.in_raid and game.raid_report.get("forge",{}).get("done",false):
				print("CLEARED ",tag," ",spec.title)
			if game.expedition.forge_completed(zone)==number:
				check(not game.expedition.complete_forge_chapter(zone,number),tag+" no duplicate grant")
	check(game.expedition.forge_locks==5,"five keys")
	game.state.secure_case_level=4
	check(game.upgrade_secure_case() and game.state.secure_grid_size()==Vector2i(5,6) and game.expedition.forge_locks==3,"two keys add a row")
	check(game.upgrade_secure_case() and game.state.secure_grid_size()==Vector2i(6,6) and game.expedition.forge_locks==0,"three keys add a column")
	var saved_rewards: Array = game.expedition.forge_pending.duplicate(true)
	var old_ledger: Dictionary = game.expedition.serialize()
	old_ledger.forge.pending.append_array([{}, {"id":"retired_manufacturing_plan","qty":1}, {"id":"protection_card","qty":0}])
	game.expedition.deserialize(old_ledger)
	check(game.expedition.forge_pending == saved_rewards,"restore only deliverable items without changing outstanding physical rewards")
	check(game.claim_forge_rewards().is_empty() and game.expedition.forge_pending.is_empty(),"claims all rewards")
	var totals := {}
	for entry: Dictionary in game.expedition.warehouse:
		totals[entry.id]=int(totals.get(entry.id,0))+int(entry.qty)
	check(int(totals.get("protection_card",0))==630*5,"fixed card total")
	check(int(totals.get("awaken_stone",0))==15,"fixed stone total")
	for zone: String in Chapters.ZONES:
		var region: Dictionary = Chapters.REGIONS[zone]
		check(int(totals.get("core_"+str(region.element),0))==125,zone+" fixed core total")
		check(int(totals.get(Chapters.item_id(zone,"ammo"),0))==27*int(region.batch),zone+" fixed special ammo total")
		for slot in Chapters.ITEM_AT.values():
			check(int(totals.get(Chapters.item_id(zone,slot),0)) >= 1,zone+" chapter still provides finished "+str(slot))
	check(game.save_game(false) and game.load_game() and game.state.secure_grid_size()==Vector2i(6,6),"complete journey survives load")
	var tide_record: Dictionary = game.state._entry("dam_tidal_seal",1,5)
	game.expedition.warehouse.append(tide_record)
	check(game.expedition.forge_tribute_batches(tide_record,"dam")==2,"same-region red for two batches")
	check(game.expedition.forge_tribute_batches(tide_record,"lab")==0,"reject other-region treasure")
	tide_record.favorite=true
	check(not game.exchange_black_market("forge_dam_ammo",tide_record.uid).is_empty(),"locked tribute stays in warehouse")
	tide_record.favorite=false
	check(game.exchange_black_market("forge_dam_ammo",tide_record.uid).is_empty(),"trade red for dedicated ammunition")
	var before: Dictionary = game.expedition.serialize()
	game.test_lab.authenticated=true
	game.test_lab.start()
	check(game.test_sandbox_active() and game.expedition.forge_locks==5 and game.state.secure_grid_size()==Vector2i(5,5),"test expansion stock")
	for zone: String in Chapters.ZONES:
		check(game.forge_map_view(zone).available==1,zone+" test quest starts at chapter one")
		var scoped: Array = game.expedition.warehouse.filter(func(item):return item.id==Chapters.item_id(zone,"gun") or item.id==Chapters.item_id(zone,"melee"))
		check(scoped.size()==2 and scoped.all(func(item):return item.element_stage==5 and item.upgrade==100),zone+" test graduate weapons")
	check(game.select_forge_chapter("dam",10) and game.forge_map_view("dam").available==10,"test can select any chapter")
	game.test_lab.finish()
	check(game.expedition.serialize().forge==before.forge and game.state.secure_grid_size()==Vector2i(6,6),"test state never leaks to the formal save")

	for node in game.audio.voices+game.audio.music_players:
		node.stop()
		node.stream=null
	print("Forge campaign · %d checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
