extends SceneTree
const Jobs:=preload("res://scripts/raid_contracts.gd")
var checks:=0
var failures:=0
var game
var walked:=0.0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func walk_to(destination:Vector2,reach_distance:float)->bool:
	var grid: AStarGrid2D=game.navigation
	var origins:=Vector2i(Vector2(game.player_pos)/48.0)
	var target:=Vector2i(destination/48.0)
	var choices: Array[PackedVector2Array]=[]
	for dy in range(-2,3):
		for dx in range(-2,3):
			var cell:=target+Vector2i(dx,dy)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
			var p:=grid.get_point_position(cell)
			if p.distance_to(destination)>reach_distance or not game._line_clear(p,destination):continue
			var route:=grid.get_point_path(origins,cell)
			if not route.is_empty():choices.append(route)
	choices.sort_custom(func(a,b):return a.size()<b.size())
	var original:Vector2=game.player_pos
	for route in choices:
		game.player_pos=original
		var length:=0.0
		for point:Vector2 in route:
			for i in range(20):
				var before:Vector2=game.player_pos
				var offset:=point-before
				if offset.length()<1.0:break
				game.player_pos=game._move(before,offset.limit_length(6.0),12)
				length+=before.distance_to(game.player_pos)
		if game.player_pos.distance_to(destination)<=reach_distance:
			walked+=length
			return true
	return false

func reach(key:String)->void:
	var at:Dictionary=game.world.get_object(str(game.world.zone_id)+"_job_"+key)
	check(not at.is_empty(),"live interactable "+key)
	var p:Vector2=at.pos
	var start:=Vector2i(Vector2(game.world.spawn_position)/48)
	var reachable:=false
	for y in range(-1,2):
		for x in range(-1,2):
			var dest:=Vector2i(p/48)+Vector2i(x,y)
			if game.navigation.is_point_solid(dest):continue
			var pt:Vector2=game.navigation.get_point_position(dest)
			if pt.distance_to(p)<84 and game._line_clear(pt,p) and not game.navigation.get_point_path(start,dest).is_empty():reachable=true
	check(reachable,"route from insertion to "+str(at.id))
	game.player_pos=p
	game._update_interaction()
	game._interact()

func launch(zone:String,element:String="",old_plan:String="gate_vest")->void:
	game.expedition.credits=20000000
	game.expedition.no_return_map_ranks[zone]=10
	game.deploy_raid(zone,"no_return",10,"none",element=="dark",element)
	# Resume a layout-3 sortie already accepted in 0.4, including its former plan and pity.
	# Modern deployments intentionally only offer the chapter ledger.
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	var legacy_element: String = Jobs.FILES[zone].element if element.is_empty() else element
	snapshot.raid.contract = {"zone":zone,"stage":0,"element":legacy_element,"blueprint":old_plan,"cargo_uid":""}
	snapshot.raid.layout_version = 3
	snapshot.raid.forge_live = false
	snapshot.expedition.contract_blueprints = {"gate_vest":true}
	snapshot.expedition.contract_pity = {old_plan:4}
	check(game.save_io.write_json(game.save_path,snapshot) and game.load_game(),zone+" resumes old pending contract")
	check(game.in_raid and game.raid_contract_view().get("active",false),zone+" active")
	check(game.world.get_map_data().pois.any(func(p):return p.label=="CONTRACT"),zone+" map marker")
	game.hud.close_panels()

func finish()->void:
	game.raid_relay_active=true
	game._finish_extraction()

func run()->void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir()+"/aftertide-contracts-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false)
	game.tutorial.set_process(false)
	await process_frame
	game.start_mode("extraction",false)
	if game.hud.panel_name=="training_offer":game.hud.answer_training_offer(false)
	check(game.first_voyage_available() and game.start_first_voyage(),"first real sortie")
	if not game.in_raid:quit(1);return
	for step:String in ["start","finish"]:
		var station:Dictionary=game.world.get_object("dam_job_"+step)
		check(walk_to(station.pos,32.0),"walk from previous position to "+step)
		game._interact()
	check(game.raid_contract_view().completed,"first voyage has physical wheel after walking")
	check(game.state.count_item("dam_tide_atlas")==1,"first wheel contains a physical tradeable atlas")
	var origin:Vector2=game.player_pos
	var exit:Dictionary=game.extraction_points[0]
	for other:Dictionary in game.extraction_points:
		if origin.distance_to(other.pos)<origin.distance_to(exit.pos):exit=other
	check(walk_to(exit.pos,64),"walk to exit")
	var traversal:=walked/float(game.player_movement_speed())+5.0
	print("FIRST_VOYAGE_ROUTE %.0f world units; %.1fs movement+5s extraction, excluding combat/looting" % [walked,traversal])
	check(traversal<480.0,"walking budget")
	game._interact()
	for i in 51:game._tick_raid(.1)
	check(game.raid_report.get("contract",{}).get("delivered",false) and game.raid_report.contract.cores==0 and not game.raid_report.contract.has("blueprint"),"ordinary sortie settles without rare economy")
	check(game.raid_report.featured_item.get("id","")=="dam_tide_atlas" and game.state.count_item("dam_tide_atlas")==1,"real first-voyage atlas survives and appears at settlement")
	for zone: String in Jobs.FILES:
		launch(zone,"dark" if zone=="heaven" else "","isolation_vest" if zone=="lab" else "")
		if not game.in_raid:
			print("launch blocked ",game.game_mode," ",game.world.zone_id," ",game.hud.panel_name," ",game.hud.status_text)
			quit(1);return
		check(not game.raid_contract.has("blueprint"),"obsolete target is discarded on load")
		reach("start")
		match zone:
			"dam":
				check(game.world.is_walkable(Jobs.BRIDGES.dam.get_center()),"lowered sluice opens shortcut")
			"lab":
				check(game.raid_contract_view().carrying,"sample occupies inventory")
				Jobs.tick(game,101.0)
				reach("finish")
				check(game.raid_contract.stage==1,"expired sample must be repacked")
				reach("branch")
			"harbor":
				var old:=Jobs.cover_bounds(game.raid_contract)
				reach(Jobs.available(game.raid_contract)[1])
				check(game.raid_contract.stage==1,"wrong shipment keeps the order open")
				reach(Jobs.available(game.raid_contract)[0])
				check(Jobs.cover_bounds(game.raid_contract)!=old,"crane moves solid cargo")
			"hell":
				reach("alt")
				check(Jobs.hot_lane(game.raid_contract,Jobs.CHILLS[0]) and not Jobs.hot_lane(game.raid_contract,Jobs.CHILLS[1]),"only selected furnace lane cooled")
			"heaven":
				reach("branch")
				check(game.world.is_walkable(Jobs.BRIDGES.heaven.get_center()),"mirror bridge crosses gorge")
		reach("finish")
		if zone=="dam":check(game.state.count_item("dam_tide_atlas")==1,"ordinary subsequent wheel turn-ins have no extra atlas")
		check(game.raid_contract_view().completed,zone+" carries objective")
		check(game.save_game(false) and game.load_game(),zone+" midrun save")
		check(game.raid_contract_view().completed and game.world.raid_layout_version==3,zone+" cargo restored")
		var core_id:String=Jobs.ELEMENTS.ELEMENTS[game.raid_contract.element].core
		var before:int=game.expedition.material_count(game.state,core_id)
		if zone=="dam":
			var original:String=game.save_path
			game.save_path=game.save_directory_override
			finish()
			check(game.in_raid and game.raid_contract_view().carrying and game.expedition.material_count(game.state,core_id)==before,"failed save restores cargo and reward")
			game.save_path=original
		finish()
		check(game.raid_report.contract.delivered and game.expedition.material_count(game.state,core_id)==before+3,zone+" three targeted cores")
		check(not game.raid_report.contract.has("blueprint") and not game.expedition.serialize().has("contract_pity"),zone+" former guaranteed plan cannot be granted")
		check(game.state.count_item(Jobs.item_id(zone))==0,zone+" cargo handed over")
		check(game.load_game() and game.expedition.material_count(game.state,core_id)==before+3,zone+" no duplicate award on reload")
	launch("dam")
	reach("start")
	reach("finish")
	var total:int=game.expedition.material_count(game.state,"core_gale")
	game.abandon_raid()
	check(not game.raid_report.contract.delivered and game.state.count_item(Jobs.item_id("dam"))==0,"lost mission cargo on retreat")
	check(game.expedition.material_count(game.state,"core_gale")==total,"no payout after loss")
	game.hud.close_panels()
	game.expedition.credits=20000000
	for level in [0,3,4,6,7,10]:
		check(Jobs.offer("dam","no_return",level,false,game.expedition).cores==(1 if level<=3 else 2 if level<=6 else 3),"reward boundary %d"%level)
	check(not Jobs.offer("lab","normal",0,false,game.expedition).has("blueprint_options"),"offer omits discontinued plans")
	game.queue_free()
	await process_frame
	print("RAID_CONTRACTS04 %d checks / %d failures"%[checks,failures])
	quit(1 if failures else 0)
