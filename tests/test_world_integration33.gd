extends SceneTree

var game
var checks:int=0
var failures:int=0
var records:Array=[]
var directory:String=""

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	checks+=1;records.append({"ok":ok,"label":label})
	if not ok:failures+=1;push_error("WORLD33 "+label)

func plain(value):return JSON.parse_string(JSON.stringify(value))

func run():
	directory="/tmp/homeward-world33-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate();game.save_directory_override=directory
	root.add_child(game);game.set_process(false);game.tutorial.set_process(false);await process_frame
	check(game.start_profile(1,false,"3.3世界验证")=="","create isolated career")
	game.expedition.credits=12345678;game.deploy_raid("dam","normal")
	check(game.in_raid and game.world.zone_id=="dam","deploy actual normal dam")
	var ordinary:Array=game.zombies.filter(func(z):return z.kind=="zombie")
	check(ordinary.size()>=2,"ordinary zombie fixtures exist")
	for z in ordinary:check(is_equal_approx(float(z.max_health),75.0),"fresh ordinary zombie has 75 base HP "+str(z.id))
	var guards:Array=game.zombies.filter(func(z):return z.kind=="gunner")
	check(not guards.is_empty() and guards.all(func(z):return is_equal_approx(float(z.max_health),85.0)),"human health unchanged")
	var zone:Dictionary=game._snapshot_zone()
	check(zone.enemies.filter(func(z):return z.kind=="zombie").all(func(z):return int(z.get("zombie_health_schema",0))==33),"new snapshot marks HP adjustment")
	if ordinary.size()>=2:
		var living_id:String=ordinary[0].id;var dead_id:String=ordinary[1].id
		for z in zone.enemies:
			if z.kind=="zombie":
				z.max_health=65.0;z.health=32.5;z.erase("zombie_health_schema")
				if z.id==dead_id:z.health=0.0;z.loot_dropped=true
		game._restore_zone(zone)
		var living:Dictionary=game.zombies.filter(func(z):return z.id==living_id)[0]
		var dead:Dictionary=game.zombies.filter(func(z):return z.id==dead_id)[0]
		check(is_equal_approx(living.max_health,75.0) and is_equal_approx(living.health,37.5),"legacy wound ratio retained during 65 to 75 migration")
		check(dead.health==0 and is_equal_approx(dead.max_health,75.0),"dead legacy zombie stays dead")
		check(game.save_game(false),"publish migrated test raid")
		for iteration in range(3):
			check(game.load_game(),"reload migrated raid %d"%iteration)
			living=game.zombies.filter(func(z):return z.id==living_id)[0]
			check(is_equal_approx(living.max_health,75.0) and is_equal_approx(living.health,37.5),"HP migration is idempotent %d"%iteration)
		check(game.expedition.credits==12345678,"3.3 keeps 3.2 currency unchanged")
	var untouched:Dictionary={"id":"legacy_unsearched33","type":"crate","name":"旧未搜物资箱","pos":game.player_pos,"items":[],"loot_kind":"house","looted":false,"searched":false}
	game.world.objects.append(untouched)
	game._ensure_container_contents(untouched)
	check(not untouched.contents.is_empty(),"untouched old empty crate receives basic salvage")
	check(untouched.contents.all(func(i):return game.state.catalog[i.id].kind=="collectible" and GameCatalog.quality_tier(i)<=3),"legacy filler only white green blue purple collectibles")
	var original=plain(untouched.contents)
	game._ensure_container_contents(untouched)
	check(plain(untouched.contents)==original,"opening untouched crate twice does not reroll")
	check(game.save_game(false),"save basic salvage in same raid")
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	var saved_box:Array=saved.zones[game.world.zone_id].objects.filter(func(o):return o.id=="legacy_unsearched33")
	check(saved_box.size()==1 and saved_box[0].contents==original and not saved_box[0].raid_items.is_empty(),"generated contents and source tuples persist in snapshot")
	for fixture in [
		{"id":"opened33","type":"crate","pos":game.player_pos,"items":[],"loot_kind":"house","contents":[]},
		{"id":"searched33","type":"crate","pos":game.player_pos,"items":[],"loot_kind":"house","searched":true},
		{"id":"looted33","type":"crate","pos":game.player_pos,"items":[],"loot_kind":"house","looted":true},
		{"id":"corpse33","type":"crate","pos":game.player_pos,"items":[],"loot_kind":"house","dynamic_loot":true}]:
		game._ensure_container_contents(fixture)
		check(fixture.contents.is_empty(),"no refill for "+str(fixture.id))
	var fixed:Dictionary={"id":"fixed33","type":"crate","pos":game.player_pos,"items":[["glock17",1,0]],"loot_kind":"weapons"}
	game._ensure_container_contents(fixed)
	check(fixed.contents.size()==1 and fixed.contents[0].id=="glock17","legacy nonempty source remains unchanged")
	# Opening a restored, searched empty real world crate must never create free stock.
	var crates:Array=game.world.objects.filter(func(o):return o.type=="crate" and not o.get("dynamic_loot",false) and o.id!="legacy_unsearched33")
	check(not crates.is_empty(),"real static world crate exists")
	if not crates.is_empty():
		var actual_id:String=crates[0].id;crates[0].contents=[];crates[0].items=[];crates[0].searched=true;crates[0].looted=true
		game.save_game(false);game.load_game()
		var empty:Dictionary=game._find_object(actual_id);game._ensure_container_contents(empty)
		check(empty.contents.is_empty(),"searched empty real crate stays empty through disk restore")
	var result={"version":"3.3.0","checks":checks,"failures":failures,"records":records,"directory":directory,"renderer":DisplayServer.get_name(),"formal_saves_touched":false}
	var output=FileAccess.open("/tmp/world-integration33-results.json",FileAccess.WRITE);output.store_string(JSON.stringify(result));output.close()
	print("WORLD33 ",checks," checks, ",failures," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if failures else 0)
