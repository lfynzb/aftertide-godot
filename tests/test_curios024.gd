extends SceneTree
const Curios=preload("res://scripts/curio_relics.gd")
const Night=preload("res://scripts/night_raid.gd")
const Codes=preload("res://scripts/formal_item_codes.gd")
const Models=preload("res://scripts/container_relics.gd")
var checks:=0
var errors:Array[String]=[]

func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors.append(label)
		push_error(label)

func verify_pools()->void:
	var rng:=RandomNumberGenerator.new()
	var stream:=RandomNumberGenerator.new()
	var rows:=Curios.definitions()
	var catalog:=GameCatalog.collectible_defs()
	check(rows.size()==32,"32 new collections")
	var sprites:Dictionary={}
	for id:String in rows:
		var item:Dictionary=catalog[id]
		sprites[item.curio_sprite]=true
		check(Codes.index().has(id) and int(Codes.index()[id].quality)==int(item.rarity),id+" fixed-quality code")
		check(GameCatalog.sale_value({"id":id,"qty":1,"rarity":item.rarity})==int(item.value),id+" actual sale price equals codex")
	check(sprites.size()==32 and ResourceLoader.exists("res://assets/ui/aftertide/curio_relics.webp"),"distinct illustrations")
	for map:String in Curios.BY_MAP:
		var obs:Dictionary={}
		var same:=true
		for seed_value in 1200:
			var local:=Night.rewards(seed_value,"boss",9,map)
			var prior:=Night.rewards(seed_value,"boss",9)
			if local.size()!=prior.size():same=false
			if not local.is_empty():
				var reward:Dictionary=local[0]
				if reward.rarity!=prior[0].rarity or catalog[reward.id].zone not in [map,"all"]:same=false
				obs[reward.id]=true
		check(same,map+" night draw preserves original chance and assigned grade")
		for tier in 3:check(obs.has(Curios.BY_MAP[map][tier][0]),map+" night tier "+str(tier))
		check(Curios.BY_MAP[map][2][0] not in RaidCatalog.maps()[map].red_ids,map+" daytime regional red excludes night")
		for source:String in ["secure","signature","boss"]:
			var day_ids:Dictionary={}
			var night_ids:Dictionary={}
			stream.seed=absi(hash(map+source))
			var threshold:=RaidCatalog.rainbow_collectible_drop_chance(map,"no_return",source,10)
			if source!="signature":threshold/=RaidCatalog.loot_retention(map)
			var valid:=true
			var hits:=0
			for i in 600000:
				var previous:=stream.state
				if stream.randf()>=threshold:continue
				for night:bool in [true,false]:
					rng.state=previous
					var picks:=RaidCatalog.rainbow_collection_loot(map,"no_return",source,rng,10,night)
					if picks.size()!=1:valid=false;break
					var id:String=picks[0].id
					if catalog[id].zone not in ["all",map]:valid=false
					if not night and catalog[id].get("night_only",false):valid=false
					var records:=night_ids if night else day_ids
					records[id]=true
				hits+=1
				if hits>=260:break
			check(hits==260 and valid,map+source+" eligible day/night wins stay single")
			check(night_ids.has(Curios.BY_MAP[map][3][0]),map+source+" map-specific night iridescent")
			if source!="signature":
				for row:Array in Curios.NIGHT_GLOBAL:check(night_ids.has(row[0]),map+source+" night "+str(row[1]))
				for row:Array in Curios.GLOBAL:
					if row[2]==6:check(day_ids.has(row[0]),map+source+" all-day "+str(row[1]))
	for model:int in Models.MODELS:
		var odds:=Vector2(.03,.01)
		check(Models.item_for_roll(model,odds,.009)[2]==6, "preserves rainbow budget")
		check(Models.item_for_roll(model,odds,.0205)[0]==Models.MODELS[model].red[0],"native red")
		check(Models.item_for_roll(model,odds,.0325)[0]=="red_jiangxiang_cask","all crates red cask")
		check(Models.item_for_roll(model,odds,.0355)[0]=="red_landscape_scroll","all crates red scroll")
		check(Models.item_for_roll(model,odds,.041).is_empty(),"preserves miss probability")
	for witness:Array in [["heaven","office","cabinet",1608044086240194271,"red_jiangxiang_cask"],["heaven","office","cabinet",-4897204309153894419,"red_landscape_scroll"],["hell","signature","signature",9021498722254440342,"night_hell_hourglass"],["heaven","secure","secure",-3245417002724990008,"night_ruin_lotus"]]:
		rng.state=witness[3]
		var drops:=RaidCatalog.roll_loot([],witness[1],witness[0],"no_return",rng,10,true,witness[2])
		check(drops.any(func(row):return str(row[0] if row is Array else row.id)==witness[4]),"actual chest "+str(witness[4]))

func run()->void:
	verify_pools()
	var game=load("res://main.tscn").instantiate()
	var folder:=OS.get_temp_dir().path_join("aftertide-curios024-"+str(OS.get_process_id()))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):folder=arg.trim_prefix("--profile=")
	DirAccess.make_dir_recursive_absolute(folder)
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1,false,"藏品验收").is_empty(),"isolated save")
	game.hud.close_panels()
	game.state.receive_and_equip({"id":"cargo_pack","qty":1,"rarity":0},"backpack")
	game.deploy_raid("dam","normal")
	game.hud.close_panels()
	var bag:Dictionary=game.world.add_loot_bag("curio_test",game.player_pos,[{"id":"red_jiangxiang_cask","qty":1,"rarity":5},{"id":"red_landscape_scroll","qty":1,"rarity":5}],"红藏验收")
	game.active_container=bag.id
	var items:Array=game.external_items("loot")
	check(items.size()==2,"both large relics visible in the same loot bag")
	for r:Dictionary in items:
		check(game.receive_external_item("loot",r.key),"large-item pickup "+str(r.item.id))
		check(not game.receive_external_item("loot",r.key),"stale pickup cannot duplicate")
	game.raid_relay_active=true
	game.player_pos=game.extraction_point
	game.extracting=true
	game._tick_raid(5.1)
	check(not game.in_raid,"successful extraction")
	for row:Array in [["red_jiangxiang_cask",Vector2i(4,4)],["red_landscape_scroll",Vector2i(2,6)]]:
		var found=game.state.inventory.filter(func(entry):return entry.id==row[0])
		check(found.size()==1 and game.state.item_cell_count(found[0])==row[1].x*row[1].y and game.state._size_for(found[0],false)==row[1],"preserved exact footprint")
		check(game.expedition.collection_log.has(row[0]),"collection unlocked "+str(row[0]))
		if not found.is_empty():
			game.expedition.store(game.state,found[0].uid)
			check(game.expedition.warehouse.any(func(entry):return entry.id==row[0]),"large-item warehouse transfer")
	print("CURIO_RELICS_024 "+JSON.stringify({"checks":checks,"errors":errors}))
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	await create_timer(.25).timeout
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
