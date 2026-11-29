extends SceneTree

const Pets:=preload("res://scripts/pet_catalog.gd")
var game
var checks:=0
var errors:Array[String]=[]
var captures:=""

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label);push_error(label)

func ui(id:String)->Control:return game.hud.modal.find_child(id,true,false)

func frames()->void:
	for i in 4:
		game.hud.refresh(.15)
		await process_frame

func capture(label:String)->void:
	if captures.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(captures.path_join(label+".png"))==OK,label)

func run()->void:
	if not OS.get_cmdline_user_args().is_empty():
		captures=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(captures)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("pets025-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	check(game.start_profile(1,false,"伙伴图鉴").is_empty(),"formal save opens")
	game.skip_tutorial()
	var expedition:ExpeditionState=game.expedition
	var native_count:=0
	for id:String in Pets.PETS:
		var art:=Pets.texture(id)
		check(art!=null and art.region.size==Vector2(384,384),"portrait "+id)
		if expedition.owns_pet(id):native_count+=1
	check(Pets.PETS.size()==20 and native_count==0,"all twenty companions require a grant")
	check(not expedition.owns_pet("corgi") and not expedition.equip_pet("corgi"),"racing companion strictly locked")
	var polluted:=expedition.serialize();polluted.pets={"equipped":"corgi","earned":{"corgi":"yes","bad":true}}
	expedition.deserialize(polluted)
	check(expedition.equipped_pet.is_empty() and not expedition.owns_pet("bad") and not expedition.owns_pet("corgi"),"invalid ownership and equipment sanitized")
	var old:=expedition.serialize();old.erase("pets");expedition.deserialize(old)
	check(expedition.equipped_pet.is_empty() and not expedition.owns_pet("wisp") and not expedition.owns_pet("corgi"),"legacy save migration")
	var trial:=old.duplicate(true)
	trial.pets={"equipped":"otter","earned":{"otter":true}}
	expedition.deserialize(trial)
	check(expedition.equipped_pet=="" and not expedition.owns_pet("otter"),"previous trials cannot turn into ownership")
	trial.pets={"equipped":"corgi","earned":{"corgi":true}}
	expedition.deserialize(trial)
	check(expedition.equipped_pet=="corgi" and expedition.racing_achievement_quote("car_m4",ExpeditionState.RACING_CHAMPION).claimed,"earned racing corgi survives migration")
	trial.pets={"equipped":"corgi","earned":{}}
	trial.racing_achievement_claims={"m4_corgi":true}
	expedition.deserialize(trial)
	check(expedition.owns_pet("corgi") and expedition.equipped_pet=="corgi","historical claim alone restores corgi")
	expedition.deserialize(old)
	check(expedition.grant_pet("corgi") and not expedition.grant_pet("corgi"),"first grant idempotent")
	check(not expedition.racing_achievement_quote("car_m4",ExpeditionState.RACING_CHAMPION).claimed,"a code does not claim the racing achievement")
	expedition.deserialize(old)
	check(not expedition.owns_pet("corgi"),"uncommitted grant rolls back")
	game.open_base_panel("home")
	await frames()
	var group:=ui("BaseNavGroup_archive") as Button
	check(group!=null,"collection navigation")
	group.pressed.emit();await frames()
	var tab:=ui("BaseNav_pets") as Button
	check(tab!=null and tab.is_visible_in_tree(),"pets navigation visible")
	tab.pressed.emit();await frames()
	for resolution:Vector2i in [Vector2i(1024,768),Vector2i(1440,810)]:
		root.content_scale_size=resolution;root.size=resolution
		await frames()
		game.open_base_panel("pets")
		await frames()
		var pet:=ui("PetChoice_corgi") as Button
		pet.pressed.emit()
		var action:=ui("PetEquip") as Button
		check(ui("PetSource").text.contains("15 万") and action.disabled,"locked corgi shows acquisition route")
		for node_name in ["PetChoice_corgi","PetPortrait","PetEquip","PetSource"]:
			var node:=ui(node_name)
			check(node!=null and root.get_visible_rect().grow(2).encloses(node.get_global_rect()),"fits "+node_name+" "+str(resolution))
		await capture("corgi-%d-%d"%[resolution.x,resolution.y])
		var dragon:=ui("PetChoice_drake") as Button
		dragon.pressed.emit()
		if not expedition.owns_pet("drake"):
			check(action.disabled and ui("PetSource").text.contains("兑换码") and dragon.get_node("Lock").visible,"unowned dragon previews with code source")
			check(expedition.grant_pet("drake"),"grant received")
			dragon.pressed.emit()
		check(not action.disabled and not dragon.get_node("Lock").visible,"owned card unlocks")
		if expedition.equipped_pet!="drake":action.pressed.emit()
		check(expedition.equipped_pet=="drake" and action.text=="收回伙伴","equip via atlas")
		await capture("dragon-%d-%d"%[resolution.x,resolution.y])
	var copy:=ExpeditionState.new();copy.deserialize(expedition.serialize())
	check(copy.equipped_pet=="drake" and not copy.owns_pet("corgi"),"save round trip")
	var stats:Dictionary=game.state._entry("m4a1",1,1)
	var before:=GameCatalog.weapon_stats(stats)
	var formal_path:String=game.save_path
	check(expedition.grant_pet("otter"),"another owned companion for rollback")
	game.save_path=""
	check(not game.select_companion("otter") and expedition.equipped_pet=="drake","unwritable save rolls back the equip request")
	game.save_path=formal_path
	check(game.select_companion("") and expedition.equipped_pet.is_empty(),"recall")
	check(game.select_companion("drake") and GameCatalog.weapon_stats(stats)==before,"no combat bonus")
	game.deploy_raid("dam","normal",0,"none",false)
	check(game.in_raid and game.world.zone_id=="dam","formal deployment")
	game.hud.close_panels()
	game._sync_world_visibility()
	game.actors.set_process(false)
	var follower=game.actors.pet_follower
	follower.step(game,.016)
	check(follower.id=="drake" and not game.zombies.any(func(z):return z.kind=="pet"),"pure cosmetic field entity")
	var initial:Vector2=follower.position
	for step in 60:
		game.player_pos+=Vector2(2,0)
		follower.step(game,.016)
	check(follower.position.distance_to(initial)>25 and follower.position.distance_to(game.player_pos)<155 and follower.position.distance_to(game.player_pos)>65,"moving player followed")
	game.camera.position=game.player_pos
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game.night_view.refresh(game,0)
	game.actors.queue_redraw();await frames()
	await capture("pet-field-day")
	game.raid_night=true
	game.night_view.refresh(game,0)
	game.actors.queue_redraw();await frames()
	await capture("pet-field-night")
	game.in_raid=false;follower.step(game,.016)
	check(follower.id.is_empty(),"companion vanishes on leaving the field")
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop();voice.stream=null
	game.audio.sounds.clear()
	game.queue_free();await process_frame
	await create_timer(.15).timeout
	print("PETS025 ",JSON.stringify({"checks":checks,"errors":errors}));quit(int(not errors.is_empty()))
