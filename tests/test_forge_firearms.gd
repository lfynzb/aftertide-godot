extends SceneTree

const Forge = preload("res://scripts/forge_gear.gd")
var game
var shots := 0
var errors := 0
var weapons := {}

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	shots+=1
	if not value:
		errors+=1
		push_error(label)

func targets(offsets: Array) -> Array:
	var group := []
	for offset: Vector2 in offsets:
		var p: Vector2=game.player_pos+offset
		group.append({"kind":"zombie","id":"target_%d"%group.size(),"pos":p,"home":p,"spawn_anchor":p,"health":200000.0,"max_health":200000.0,"normal_loadout_checked":true,"biological_schema":2,"shield":0.0,"innate_armor":0.0})
	return group

func fire(region: String, offsets: Array) -> Dictionary:
	if not weapons.has(region):
		var item: Dictionary=game.state._entry(Forge.item_id(region,"gun"),1,6)
		weapons[region]=item
		game.state.inventory.append(item)
	var gun: Dictionary=weapons[region]
	gun.ammo=5
	gun.ammo_rarity=6
	game.state.equipped.weapon=gun.uid
	game.state.active_weapon_slot="weapon"
	game.cooldown=0.0
	game.reload_timer=0.0
	game.effects.clear()
	game.zombies=targets(offsets)
	game.player_facing=Vector2.RIGHT
	game.rng.seed=311
	game._attack()
	check(gun.ammo==4,region+" consumes one round")
	var hits: Array[float]=[]
	for e:Dictionary in game.zombies:hits.append(200000.0-float(e.health))
	var rays: Array=game.effects.filter(func(e:Dictionary):return e.kind=="tracer")
	check(not rays.is_empty() and rays[0].get("forge_pattern","")==region,region+" shot visual")
	return {"hits":hits,"rays":rays}

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("forge-rounds-%s"%OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.start_mode("extraction",false)
	if game.hud.panel_name=="training_offer":game.hud.answer_training_offer(false)
	game.test_lab.authenticated=true
	game.test_lab.start()
	for region:String in Forge.REGIONS:
		var members:=0
		var element:String=Forge.REGIONS[region].element
		for entry: Dictionary in game.expedition.warehouse:
			var item: Dictionary=game.state.catalog.get(entry.id,{})
			if item.get("forge_region","")!=region or item.get("forge_part","") not in Forge.SET_PARTS:continue
			members+=1
			var rolls:Array=entry.get("affixes",[])
			check(rolls.any(func(r:Dictionary):return r.id=="resonance_"+element),region+" test gear rolls")
		check(members==5,region+" five available specimens")
		var preview={"affixes":[{"id":"resonance_"+element}]}
		var note: String=game.hud.elemental_affix_summary(preview)
		check(note.contains(GameCatalog.Elemental.ELEMENTS[element].name+"共鸣") and note.contains("3 层 +50%") and note.contains("5 层再 +50%"),region+" visible thresholds")
	check(game.start_test_forge_room("dam",5).is_empty(),"test room available")
	game.zombies.clear()
	game.player_pos=Vector2(800,600)
	game.state.equipped.clear()
	var front:=Vector2(65,0)
	var single: Dictionary=fire("dam",[front])
	check(single.rays.size()==8 and single.hits[0]>0,"shotgun two four-pellet banks")
	var fan: Array=[]
	for ray: Dictionary in fire("dam",[]).rays:fan.append((ray.end-game.player_pos).angle())
	check(fan[4]-fan[3]>(fan[1]-fan[0])*2.0,"visible gap between banks")
	single=fire("lab",[front])
	check(single.rays.size()==2 and single.hits[0]>0,"crossed wind streams")
	var wings:Array=fire("lab",[]).rays
	check((wings[0].pos.y-wings[1].pos.y)*(wings[0].end.y-wings[1].end.y)<0,"wing rays intersect")
	for region:String in ["harbor","hell","heaven"]:
		single=fire(region,[front])
		var offsets: Array=[front,Vector2(110,0)] if region=="heaven" else [front,Vector2(74,31),Vector2(80,-42),Vector2(67,54)]
		var spread: Dictionary=fire(region,offsets)
		var expected:=.6 if region=="heaven" else .7
		check(single.hits[0]>0 and is_equal_approx(spread.hits[0]/single.hits[0],expected),region+" primary share")
		check(is_equal_approx(spread.hits.reduce(func(a,b):return a+b,0.0),single.hits[0]),region+" single shot damage budget")
		check(spread.hits.filter(func(v):return v>0).size()==(4 if region=="hell" else 2),region+" actual secondary hits")
	check(fire("heaven",[front,Vector2(110,46)]).hits[1]==0,"offset enemy outside sniper line")
	check(fire("harbor",[front,Vector2(105,126)]).hits[1]==0,"lightning range")
	check(fire("hell",[front,Vector2(120,64)]).hits[1]==0,"shrapnel range")
	game.test_lab.finish_forge_room()
	game.exit_test_sandbox()
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.queue_free()
	await process_frame
	await create_timer(.3).timeout
	print("Forge firearm / sandbox checks %d, failures %d"%[shots,errors])
	quit(1 if errors else 0)
