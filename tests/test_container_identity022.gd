extends SceneTree

const Art = preload("res://scripts/raid_container_art.gd")
const DepthFoes = preload("res://scripts/depth_infected.gd")
const FIELD_NAMES := ["保险柜","武器箱","医疗柜","档案柜","补给箱","技术箱","装具柜",
	"潮汐调度箱","灰塔样本箱","赤港保税箱","熔狱封存箱","天穹圣物匣"]
var game
var checks := 0
var errors: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		errors.append(message)
		push_error(message)

func test_maps() -> void:
	var observed := {}
	var supplies := {}
	for zone: String in ["dam","lab","harbor","hell","heaven"]:
		game._switch_raid_world(zone,true)
		var ids := {}
		var landmarks := 0
		var identity_ok := true
		var names_ok := true
		for object: Dictionary in game.world.objects:
			if object.type!="crate":continue
			var model:=Art.sprite_index(object,zone)
			names_ok = names_ok and model>=0 and model<FIELD_NAMES.size() and object.name==FIELD_NAMES[model]
			identity_ok = identity_ok and not ids.has(object.id) and is_same(object,game._find_object(object.id))
			ids[object.id]=true
			observed[model]=true
			if model>=7:
				landmarks+=1
				identity_ok = identity_ok and object.loot_kind=="signature" and object.loot_table=="signature"
			elif model==4:supplies[object.loot_kind]=true
		check(names_ok,zone+" world names follow drawn models")
		check(ids.size()>10 and identity_ok,zone+" individually addressable contents")
		check(landmarks==3,zone+" three map-specific chests")
	check(observed.size()==FIELD_NAMES.size(),"all seven common and five landmark models visited")
	check(supplies.size()>1,"different loot roles share their matching supply-case label")
	check(Art.display_name({"appearance":"locker"},"base")==Art.display_name({"appearance":"weapons"},"base"),"matching base weapon cabinets")
	check(Art.display_name({"appearance":"medical"},"base")==Art.display_name({"appearance":"fridge"},"base"),"matching base medical cabinets")

func test_bags() -> void:
	var contents_a=[game.state._entry("bandage",2,0)]
	var contents_b=[game.state._entry("ammo_9mm",7,0)]
	var a:Dictionary=game.world.add_loot_bag("qa_bag_a",game.player_pos,contents_a,"天使遗物包")
	var b:Dictionary=game.world.add_loot_bag("qa_bag_b",game.player_pos,contents_b,"武装护卫装备包")
	check(a.name=="战利品包" and b.name==a.name,"new and legacy bag labels")
	check(a.id!=b.id and game.open_nearby_loot(),"Tab opens nearby loot")
	for bag:Dictionary in [a,b]:
		var target:int=game.nearby_loot_sources.find(bag.id)
		check(target>=0,bag.id+" listed")
		if target<0:continue
		game.page_nearby_loot(target-game.nearby_loot_sources.find(game.active_container))
		check(game.active_container==bag.id and game.container_name()==a.name,bag.id+" reachable under the shared name")
		check(game.loot_items()[0].id==bag.contents[0].id,bag.id+" only its own loot is shown")
	var snapshot: Dictionary=game._snapshot_zone()
	for record: Dictionary in snapshot.objects:
		if record.get("dynamic_loot",false):record.name="早期存档遗物名"
	game._switch_raid_world("heaven",true)
	game._restore_zone(snapshot)
	for original:Dictionary in [a,b]:
		var loaded:Dictionary=game._find_object(original.id)
		check(loaded.get("name")=="战利品包" and loaded.contents==original.contents,original.id+" normalizes legacy name while restoring contents")

func test_bestiary() -> void:
	game.in_raid=false
	game._switch_raid_world("base",true)
	game.expedition.monster_kills.depth_pumpkin=2
	game.open_base_panel("bestiary")
	for i in 4:await process_frame
	var texts: Array=[]
	for label:Label in game.hud.modal.find_children("*","Label",true,false):
		texts.append(label.text)
	var screen: String="\n".join(texts)
	check("怪物图鉴" in texts and "南瓜卫士" in texts and "无人生还 4 档起  ·  击败 2" in texts,"dossier retains specimen, habitat and kills")
	check(not ("近战免疫" in screen or "近战减伤" in screen or "免伤" in screen),"dossier omits melee resistance")
	check(DepthFoes.melee_multiplier("depth_pumpkin")==0 and is_equal_approx(DepthFoes.melee_multiplier("depth_frost"),.5) and DepthFoes.melee_multiplier("zombie")==1,"combat modifiers remain active")

func run() -> void:
	game=load("res://main.tscn").instantiate()
	var args:=OS.get_cmdline_user_args()
	game.save_directory_override=args[0] if not args.is_empty() else OS.get_temp_dir().path_join("aftertide-containers-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	check(game.start_profile(1,false,"容器验收").is_empty(),"isolated profile")
	game.raid_tier="black"
	game.in_raid=true
	game.world_seed=31211
	test_maps()
	test_bags()
	await test_bestiary()
	for player in game.audio.voices+game.audio.music_players:
		player.stop()
		player.stream=null
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(.2).timeout
	print("CONTAINER_IDENTITY_022 ",JSON.stringify({"checks":checks,"errors":errors}))
	quit(int(not errors.is_empty()))
