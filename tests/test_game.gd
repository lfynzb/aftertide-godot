extends SceneTree

# Real-scene regression tests. This file only writes the isolated test save below.
const TEST_SAVE = "/tmp/homebound_campaign_test.json"
var game
var checks: int = 0
var failures: int = 0
var originals: Dictionary = {}
var watchdog: Timer
var finished: bool = false
var gun_uid: String = ""
var marker_uid: String = ""
var marker_layout: Dictionary = {}
var carried_gun: Dictionary = {}
var carried_skills: Dictionary = {}
var island_crate: String = ""
var island_contents: Array = []
var city_crate: String = ""
var city_contents: Array = []
var island_chest: Vector2
var stored_uid: String = ""
var island_killed: String = ""

func _initialize() -> void:
	watchdog=Timer.new()
	watchdog.one_shot=true
	watchdog.autostart=true
	watchdog.wait_time=120
	root.add_child(watchdog)
	watchdog.timeout.connect(func():
		if not finished:
			check(false,"test timed out after a script runtime error")
			_finish())
	call_deferred("_run")

func check(condition: bool,description: String) -> bool:
	checks+=1
	if not condition:
		failures+=1
		push_error("FAIL: "+description)
	return condition

func _run() -> void:
	game=load("res://main.tscn").instantiate()
	if not check(game.get_script()!=null,"main scene script loads"):
		_finish();return
	game.save_path=TEST_SAVE
	game.session_started=true
	root.add_child(game)
	game.set_process(false)
	game.hud.close_panels()
	game.state.set_auto_organize(false) # This regression deliberately validates manual grid persistence.
	if not _prepare_test_save():
		_finish();return
	check(game.world.zone_id=="island" and game.world.is_walkable(game.player_pos,12),"campaign begins on traversable island")
	_test_combat_grid()
	_test_island_changes()
	_test_campaign_gates()
	_test_return_and_persistence()
	_test_legacy_migration()
	_finish()

func _prepare_test_save() -> bool:
	for suffix in ["", ".tmp", ".v1.bak", ".pre03.bak", ".pre04.bak", ".pre05.bak", ".pre06.bak"]:
		var path:String=ProjectSettings.globalize_path(TEST_SAVE+suffix)
		var exists:bool=FileAccess.file_exists(path)
		originals[path]={"exists":exists,"bytes":FileAccess.get_file_as_bytes(path) if exists else PackedByteArray()}
	var probe=FileAccess.open(TEST_SAVE+".tmp",FileAccess.WRITE)
	if not check(probe!=null,"isolated test save directory writable"):
		originals.clear();return false
	probe.store_string("test only");probe.close()
	return true

func _entry(id:String)->Dictionary:
	for item in game.state.inventory:
		if item.id==id:return item
	return {}

func _ensure(id:String,qty:int=1):
	var difference:int=qty-game.state.count_item(id)
	if difference>0:check(game.state.add_item(id,difference),"fixture can add "+id)

func _combat_origin()->Vector2:
	var center:Vector2=game.world.spawn_position
	for y in range(-180,250,24):
		for x in range(-180,250,24):
			var pos:Vector2=center+Vector2(x,y)
			if game.world.is_walkable(pos,20) and game.world.is_walkable(pos+Vector2(50,0),20) and game._line_clear(pos,pos+Vector2(100,0)):return pos
	check(false,"open area exists near spawn")
	return center

func _enemy(pos:Vector2)->Dictionary:
	return {"id":"fixture","pos":pos,"home":pos,"kind":"zombie","health":100.0,"max_health":100.0,"facing":Vector2.LEFT,"cooldown":0.0,"alert":0.0,"stun":0.0,"phase":0.0,"charge_dir":Vector2.ZERO,"path":[],"repath":0.0,"wander":0.0}

func _test_combat_grid():
	game.state.skills.carry=5
	game.state.skills.speed=2
	game.state.skills.recovery=1
	_ensure("hiking_pack")
	game.use_inventory_item(_entry("hiking_pack").uid)
	check(game.state.grid_size()==Vector2i(10,8),"equipped hiking bag defines inventory dimensions")
	game.player_pos=_combat_origin()
	game.player_facing=Vector2.RIGHT
	var target:Dictionary=_enemy(game.player_pos+Vector2(50,0))
	game.zombies=[target]
	game.cooldown=0
	var stamina:float=game.state.stamina
	game._attack()
	check(target.health<100 and game.state.stamina==stamina-8,"melee hits and consumes stamina")
	var after:float=target.health
	game._attack()
	check(target.health==after,"attack cooldown prevents duplicate instant hit")
	_ensure("glock17")
	var gun:Dictionary=_entry("glock17")
	gun.upgrade=10;GameCatalog.normalize_enhancement(gun)
	gun_uid=gun.uid
	game.use_inventory_item(gun_uid)
	gun.ammo=3
	target.pos=game.player_pos+Vector2(50,0);target.health=100
	game.cooldown=0
	game._attack()
	check(target.health<100 and gun.ammo==2,"gun ray hits and consumes one round")
	_ensure("ammo_9mm",20)
	game._reload()
	check(game.reload_timer>0,"reload starts timed action")
	game._finish_reload();game.reload_timer=0
	check(game.state.get_equipped("weapon").ammo==17 and game.state.count_item("ammo_9mm")==5,"reload commits ammo after transactional inventory removal")
	_ensure("suppressor")
	game.install_mod(gun_uid,_entry("suppressor").uid)
	_ensure("plugin_damage")
	game.install_mod(gun_uid,_entry("plugin_damage").uid)
	check(gun.attachments.get("muzzle","")=="suppressor" and "plugin_damage" in gun.plugins,"gun references survive mod transactions")
	_ensure("knife")
	marker_uid=_entry("knife").uid
	var arranged:bool=false
	for y in range(7,-1,-1):
		for x in range(8,-1,-1):
			if game.move_inventory_item(marker_uid,Vector2i(x,y),true):arranged=true;break
		if arranged:break
	check(arranged,"inventory drag places rotated rectangular item")
	marker_layout=_entry("knife").duplicate(true)
	carried_gun=gun.duplicate(true)
	carried_skills=game.state.skills.duplicate(true)
	game._spawn_enemies()
	game.drops.clear();game.effects.clear();game.corpses.clear()

func _first_crate()->Dictionary:
	for object in game.world.objects:
		if object.type=="crate" and not object.get("looted",false):return object
	return {}

func _stand_near(target:Vector2)->Vector2:
	for radius in [24,40,60,80]:
		for i in range(16):
			var candidate:Vector2=target+Vector2.from_angle(TAU*i/16.0)*radius
			if game.world.is_walkable(candidate,12) and game._line_clear(candidate,target):return candidate
	check(false,"searchable point has a reachable interaction position")
	return target

func _take_partial_container()->Dictionary:
	var object:Dictionary=_first_crate()
	check(not object.is_empty(),"district provides searchable containers")
	game.player_pos=_stand_near(object.pos)
	game._loot(object)
	var previous:Array=game.loot_items().duplicate(true)
	check(previous.size()>1,"container exposes individual loot rows")
	game.take_loot_item(0)
	check(game.loot_items()!=previous and not object.get("looted",false),"taking one item leaves partial persistent container")
	game.hud.close_panels()
	return object

func _find_build_site(kind:String)->Vector2:
	game.build_type=kind
	var center:Vector2=game.world.spawn_position
	for y in range(-240,250,48):
		for x in range(-240,250,48):
			var pos:Vector2=((center+Vector2(x,y))/48).floor()*48+Vector2(24,24)
			var stand:Vector2=pos-Vector2(96,0)
			if not game.world.is_walkable(stand,14):continue
			game.player_pos=stand
			if game.can_build(pos):return pos
	check(false,"legal build site near spawn")
	return Vector2.INF

func _test_island_changes():
	var object:Dictionary=_take_partial_container()
	island_crate=object.id
	island_contents=object.contents.duplicate(true)
	var pos:Vector2=_find_build_site("wall")
	var wood:int=game.state.count_item("wood")
	game._place_build(pos)
	check(not game.world.is_walkable(pos,12) and game.state.count_item("wood")==wood-4,"construction deducts wood and creates collision")
	pos=_find_build_site("door");game._place_build(pos)
	check(not game.world.is_walkable(pos,12),"closed door blocks passage")
	game._use_structure(game.world.structures.size()-1)
	check(game.world.is_walkable(pos,12),"door interaction opens passage")
	island_chest=_find_build_site("chest");game._place_build(island_chest)
	game.active_chest=game.world.structures.size()-1
	_ensure("red_dot")
	stored_uid=_entry("red_dot").uid
	game.store_inventory_item(stored_uid)
	check(game.state.get_item(stored_uid).is_empty() and game.storage_items().size()==1,"inventory extraction stores an entire item in chest")
	game.retrieve_storage_item(stored_uid)
	check(not game.state.get_item(stored_uid).is_empty() and game.storage_items().is_empty(),"chest retrieval inserts through grid capacity checks")
	game.store_inventory_item(stored_uid)
	var dead:Dictionary=game.zombies[0]
	island_killed=str(dead.get("id",""))
	game._hit_enemy(dead,10000)
	check(dead.health<=0 and game.kills>0,"real enemy kill records death and total kill count")
	game._add_drop(game.world.spawn_position+Vector2(150,0),"ammo_9mm",11)
	game.hud.close_panels()

func _carry_unchanged(label:String):
	var item:Dictionary=game.state.get_item(marker_uid)
	check(not item.is_empty() and item.grid_x==marker_layout.grid_x and item.grid_y==marker_layout.grid_y and item.rotated==marker_layout.rotated,label+" preserves item grid and rotation")
	var gun:Dictionary=game.state.get_equipped("weapon")
	check(gun.uid==gun_uid and gun.ammo==carried_gun.ammo and gun.attachments==carried_gun.attachments and gun.plugins==carried_gun.plugins,label+" preserves equipped gun ammo and mods")
	check(game.state.skills==carried_skills and game.state.grid_size()==Vector2i(10,8),label+" preserves skills and backpack")

func _test_campaign_gates():
	var name:String=str(game.world.zone_id)
	game._try_depart()
	check(game.world.zone_id==name and not game.state.flags.get("departed",false),"island travel requires radio clue")
	game._story_event("radio_found","radio",30)
	var xp:int=game.state.xp
	game._story_event("radio_found","radio",30)
	check(game.state.xp==xp,"re-reading story clue grants no duplicate XP")
	game._try_depart()
	check(game.world.zone_id=="island","island travel requires boss key")
	for enemy in game.zombies:
		if enemy.kind=="boss":
			game.player_pos=_stand_near(enemy.pos)
			game._hit_enemy(enemy,10000)
			break
	check(game.state.flags.get("boss_defeated",false) and game.drops.any(func(d):return d.id=="boat_key"),"guardian death creates campaign key")
	for drop in game.drops:
		if drop.id=="boat_key":
			game.player_pos=drop.pos
			break
	game._interact()
	check(game.state.count_item("boat_key")==0 and game.hud.panel_name=="loot","guardian key ground interaction previews without accidental pickup")
	for index in range(game.drops.size()):
		if game.drops[index].id=="boat_key":game.take_nearby_drop(index);break
	check(game.state.count_item("boat_key")==1,"guardian key can be explicitly collected")
	game._try_depart()
	check(game.world.zone_id=="island","island travel requires repair materials")
	_ensure("fuel",2);_ensure("scrap",6);_ensure("electronics",2)
	game._try_depart()
	check(game.world.zone_id=="city" and game.state.flags.get("departed",false),"repaired ferry travels to city")
	_carry_unchanged("island to city")
	check(not game.quest_info().is_empty(),"city has actionable campaign objective")
	var object:Dictionary=_take_partial_container()
	city_crate=object.id;city_contents=object.contents.duplicate(true)
	game.zombies[0].health=0
	game._add_drop(game.world.spawn_position+Vector2(160,0),"cloth",4)
	game._try_homeward()
	check(game.world.zone_id=="city","home road requires archive and hospital clues")
	game._story_event("city_archive","archive",70)
	game._try_homeward()
	check(game.world.zone_id=="city","archive alone does not unlock home road")
	game._story_event("hospital_found","hospital_note",90)
	game.state.remove_item("fuel",game.state.count_item("fuel"))
	game._try_homeward()
	check(game.world.zone_id=="city","home road requires vehicle repair materials")
	_ensure("fuel",2);_ensure("scrap",4)
	game._try_homeward()
	check(game.world.zone_id=="hometown" and game.state.flags.get("road_open",false),"repaired vehicle travels to hometown")
	_carry_unchanged("city to hometown")
	game._try_reunite()
	check(not game.state.flags.get("family_reunited",false),"family door requires neighbor clue")
	game._story_event("neighbor_found","neighbor_note",80)
	for id in ["medkit","bandage","water"]:
		var quantity:int=game.state.count_item(id)
		if quantity>0:game.state.remove_item(id,quantity)
	game._try_reunite()
	check(not game.state.flags.get("family_reunited",false),"reunion requires medicine")
	_ensure("medkit")
	game._try_reunite()
	check(game.state.flags.get("family_reunited",false) and game.state.count_item("medkit")==0,"medicine completes family reunion and is consumed")
	var xp_after:int=game.state.xp
	game._try_reunite()
	check(game.state.xp==xp_after,"repeated reunion does not duplicate reward")
	game.hud.close_panels()
	game.zombies[0].health=0
	game._add_drop(game.world.spawn_position+Vector2(140,0),"wood",3)

func _test_return_and_persistence():
	var kills:int=game.kills
	game.change_zone("city","city_exit")
	_carry_unchanged("hometown to city")
	check(_equivalent(game._find_object(city_crate).get("contents",[]),city_contents),"returning to city preserves partially searched container")
	check(game.zombies[0].health<=0 and game.drops.any(func(d):return d.id=="cloth" and d.qty==4),"city dead enemies and drops persist")
	game.change_zone("island","boat")
	_carry_unchanged("city to island")
	check(_equivalent(game._find_object(island_crate).get("contents",[]),island_contents),"island partial container never refills")
	var stored_found:bool=false
	for structure in game.world.structures:
		if structure.type=="chest" and structure.pos==island_chest:
			for entry in structure.get("storage",[]):
				if entry.uid==stored_uid:stored_found=true
	check(stored_found and game.world.structures.size()>=3,"return preserves player construction and stored item IDs")
	var dead_found:bool=false
	for enemy in game.zombies:
		if str(enemy.get("id",""))==island_killed and enemy.health<=0:dead_found=true
	check(dead_found and game.kills==kills,"return preserves killed enemies and global kill count")
	var fuel:int=game.state.count_item("fuel")
	game._try_depart()
	check(game.world.zone_id=="city" and game.state.count_item("fuel")==fuel,"repaired ferry can be reused without repayment")
	game._try_homeward()
	check(game.world.zone_id=="hometown" and game.state.count_item("fuel")==fuel,"repaired road can be reused without repayment")
	game.save_game(false)
	var data=JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(data is Dictionary and int(data.version)==6 and data.zones.size()==3,"version 6 save includes all three region states")
	var survivor:Dictionary=game.state.serialize()
	game.zone_states.clear();game.state.reset();game.kills=0
	game.load_game()
	check(game.world.zone_id=="hometown" and _equivalent(game.state.serialize(),survivor) and game.kills==kills,"campaign save restores active region and exact survivor state")
	check(game.zombies[0].health<=0 and game.drops.any(func(d):return d.id=="wood" and d.qty==3),"save restores hometown dead enemies and loot")
	game.change_zone("city")
	check(_equivalent(game._find_object(city_crate).get("contents",[]),city_contents),"loaded save retains inactive city contents")
	game.change_zone("island")
	check(_equivalent(game._find_object(island_crate).get("contents",[]),island_contents) and game.world.structures.size()>=3,"loaded save retains inactive island containers and bases")
	_carry_unchanged("three-region save roundtrip")

func _test_legacy_migration():
	var legacy_state:Dictionary=game.state.serialize()
	legacy_state.version=1
	for item in legacy_state.inventory:
		item.erase("grid_x");item.erase("grid_y");item.erase("rotated")
	legacy_state.level=7;legacy_state.xp=41
	var source:Dictionary={"version":1,"state":legacy_state,"player":[670,1820],"kills":23,"structures":[],"objects":[],"enemies":[],"drops":[],"corpses":[]}
	var bytes:String=JSON.stringify(source)
	var file=FileAccess.open(TEST_SAVE,FileAccess.WRITE)
	file.store_string(bytes);file.close()
	DirAccess.remove_absolute(TEST_SAVE+".v1.bak")
	game.load_game()
	check(game.world.zone_id=="island" and game.world.is_walkable(game.player_pos,12),"legacy island migrates to valid location in expanded geography")
	check(game.state.level==7 and game.state.xp==41 and game.kills==23,"legacy migration preserves XP level and kills")
	check(game.state.get_equipped("weapon").uid==gun_uid and game.state.get_equipped("weapon").ammo==17 and game.state.grid_size()==Vector2i(10,8),"legacy migration retains gun ammo and equipped backpack")
	check(game.state.count_item("knife")==1 and game.state.get_item(marker_uid).grid_x>=0,"legacy inventory receives new grid layout without losing item")
	check(FileAccess.file_exists(TEST_SAVE+".v1.bak") and FileAccess.get_file_as_string(TEST_SAVE+".v1.bak")==bytes,"legacy source is backed up byte for byte")

func _finish():
	if finished:return
	finished=true
	for path in originals:
		var old:Dictionary=originals[path]
		if old.exists:
			var file=FileAccess.open(path,FileAccess.WRITE)
			if file:file.store_buffer(old.bytes);file.close()
			else:check(false,"restore isolated test save")
		elif FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	watchdog.stop();watchdog.queue_free()
	if is_instance_valid(game):
		if game.get("audio")!=null:
			for voice in game.audio.voices:voice.stop();voice.stream=null
			game.audio.sounds.clear()
		game.queue_free()
	print("%s: %d campaign/grid real-scene checks; isolated test save restored"%["PASS" if failures==0 else "FAIL",checks])
	await create_timer(0.25).timeout
	quit(1 if failures>0 else 0)

func _equivalent(a,b)->bool:
	if (a is int or a is float) and (b is int or b is float):return is_equal_approx(float(a),float(b))
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size():return false
		for key in a:
			if not b.has(key) or not _equivalent(a[key],b[key]):return false
		return true
	if a is Array and b is Array:
		if a.size()!=b.size():return false
		for i in range(a.size()):
			if not _equivalent(a[i],b[i]):return false
		return true
	return a==b
