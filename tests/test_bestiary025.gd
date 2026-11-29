extends SceneTree

const Archive=preload("res://scripts/field_archive.gd")
const Effects=preload("res://scripts/bestiary_effects.gd")
var game
var checks:=0
var errors:Array[String]=[]
var captures:=""

func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label);push_error(label)
func ui(id:String)->Control:return game.hud.modal.find_child(id,true,false)
func settle(count:int=2)->void:
	for i in count:
		if is_instance_valid(game) and is_instance_valid(game.hud):game.hud.refresh(.15)
		await process_frame
func texts()->String:
	var labels:=PackedStringArray()
	for l:Label in game.hud.modal.find_children("*","Label",true,false):labels.append(l.text)
	return "\n".join(labels)
func capture(label:String)->void:
	if captures.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(captures.path_join(label+".png"))==OK,"capture "+label)

func check_drops(id:String)->void:
	var groups:=Archive.special_drop_groups(id)
	var special:bool=id in Archive.BOSSES or id in Archive.NIGHT or Archive.DepthTrophies.SPECIMENS.has(id)
	check((ui("BestiaryDrops")!=null)==special and (not groups.is_empty())==special,id+" conditional loot dossier")
	if not special:return
	var picker:=ui("BestiaryDropSource") as OptionButton
	check((picker!=null)==(groups.size()>1),id+" contextual sources")
	for index in groups.size():
		if picker:
			picker.select(index)
			picker.item_selected.emit(index)
		var group:Dictionary=groups[index]
		var displayed:Array=game.hud.modal.find_children("BestiaryLoot_*","VBoxContainer",true,false)
		check(group["items"].size()==displayed.size(),id+" correct number of items in "+group.name)
		for item:Dictionary in group["items"]:
			var tile:=ui("BestiaryLoot_"+str(item.id))
			if not tile:check(false,id+" missing tile "+str(item.id));continue
			var art=tile.get_child(0).get_child(0)
			check(art.entry.id==item.id and game.state.catalog.has(item.id),id+" catalogue art "+str(item.id))
		if id=="frost" and group.name=="灰塔研究所":check(ui("BestiaryLoot_lab_zero_dish")!=null and ui("BestiaryLoot_heaven_sunshard")==null,"laboratory regional drops")
		if id=="frost" and group.name=="天穹圣域":check(ui("BestiaryLoot_heaven_sunshard")!=null and ui("BestiaryLoot_lab_zero_dish")==null,"heaven regional drops")
		if id=="michael":
			check((ui("BestiaryLoot_angel_sword")!=null)==(group.name=="挑战首通"),"signature weapon only in first clear rewards")
			if group.name=="挑战首通":check(ui("BestiaryLoot_angel_sword")!=null and ui("BestiaryLoot_angel_sword").get_child(0).get_child(0).entry.upgrade==50,"challenge weapon at +50")
		if id=="night_witch" and group.name=="潮汐水坝 · 夜战":
			check(ui("BestiaryLoot_night_dam_wheel")!=null and ui("BestiaryLoot_night_dam_falls")==null,"night creatures regional grades stop at red")
	if id=="depth_wolf":
		check(ui("BestiaryLoot_trophy_wolf_heart")!=null and ui("BestiaryLoot_trophy_wolf_claw")!=null,"wolves show exactly their own trophies")
		check(groups[0]["items"].size()==2,"wolf trophy count")
	if picker:
		picker.select(0)
		picker.item_selected.emit(0)

func run()->void:
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=OS.get_temp_dir().path_join("bestiary025-"+str(OS.get_process_id()))
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):game.save_directory_override=arg.trim_prefix("--profile=")
		if arg.begins_with("--capture="):captures=arg.trim_prefix("--capture=")
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	if not captures.is_empty():DirAccess.make_dir_recursive_absolute(captures)
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	check(game.start_profile(1,false,"观察员").is_empty(),"new formal save opens")
	game.skip_tutorial()
	var field_ids:=Archive.ids()
	game.expedition.monster_kills={"depth_pumpkin":2}
	game.open_base_panel("bestiary")
	await settle()
	check(field_ids.size()>=49 and field_ids.size()==game.hud.modal.find_children("BestiaryCard_*","Button",true,false).size(),"all registered species are accessible")
	for id:String in field_ids:
		var card:=ui("BestiaryCard_"+id) as Button
		if not card:check(false,"missing card "+id);continue
		card.pressed.emit()
		await settle(1)
		var radar=ui("BestiaryRadar")
		if not radar:check(false,"missing detail "+id);continue
		var values:=Archive.ratings(id)
		check(radar.values==values and values.size()==5 and values[0]>0 and values[2]>0 and values[4]>0,id+" shared precise stats")
		for axis in 5:check(ui("BestiaryValue_"+str(axis))!=null and is_finite(values[axis]) and values[axis]>=0,id+" axis "+str(axis))
		var content:=texts()
		check(Archive.title(id) in content and "潮汐水坝" in content and ("击败 2 次" if id=="depth_pumpkin" else "尚未击败") in content,id+" correct record and reference")
		check(not ("近战免疫" in content or "近战减伤" in content or "免伤" in content),id+" no hidden melee rates")
		check_drops(id)
		var stage:=ui("BestiaryEffect")
		check((stage!=null)==not Effects.feature(id).is_empty(),id+" only real effects shown")
		if stage:
			var effect=stage.get_child(0)
			for frame in 11:effect._process(.085)
			check(effect.age>=.9 and effect.game!=game,id+" isolated animated stage")
			effect.queue_redraw()
			if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
		var back:=ui("BestiaryBack") as Button
		check(back!=null,id+" return control")
		back.pressed.emit()
		await settle(1)
		check(ui("BestiaryCard_"+id)!=null,id+" return to list")
	var scroll:=ui("HarborPage_bestiary").get_parent() as ScrollContainer
	scroll.scroll_vertical=roundi(scroll.get_v_scroll_bar().max_value*.55)
	await settle(3)
	var old_scroll:=scroll.scroll_vertical
	var scroll_target:String=""
	for card:Button in game.hud.modal.find_children("BestiaryCard_*","Button",true,false):
		if scroll.get_global_rect().has_point(card.get_global_rect().get_center()):scroll_target=card.name;break
	check(old_scroll>0 and not scroll_target.is_empty(),"catalogue scrolls to other rows")
	if not scroll_target.is_empty():
		(ui(scroll_target) as Button).pressed.emit();await settle(3)
		(ui("BestiaryBack") as Button).pressed.emit();await settle(4)
		scroll=ui("HarborPage_bestiary").get_parent() as ScrollContainer
		check(absi(scroll.scroll_vertical-old_scroll)<3 and (ui(scroll_target) as Button).has_focus(),"return restores scroll and focus")
	check(Effects.feature("zombie")=="" and Effects.feature("runner")=="","plain walkers have no made-up effect")
	check(game.expedition.monster_kills=={"depth_pumpkin":2},"viewing all entries does not record real kills")
	for res:Vector2i in [Vector2i(1024,768),Vector2i(1440,810)]:
		root.content_scale_size=res;root.size=res
		await settle(4)
		game.open_base_panel("bestiary");await settle(3)
		(ui("BestiaryGroup_战区首领") as Button).pressed.emit();await settle(3)
		var filtered:int=game.hud.modal.find_children("BestiaryCard_*","Button",true,false).size()
		check(filtered==Archive.BOSSES.size() and ui("BestiaryCard_zombie")==null,"filter "+str(res))
		(ui("BestiaryCard_michael") as Button).pressed.emit();await settle(4)
		for name in ["BestiaryBack","BestiaryEffect","BestiaryRadar","BestiarySpecimen","BestiaryValue_4"]:
			var node:=ui(name)
			check(node!=null and root.get_visible_rect().grow(2).encloses(node.get_global_rect()),"fits "+name+" "+str(res))
		check(not ui("BestiarySpecimen").get_global_rect().intersects(ui("BestiaryRadar").get_global_rect()),"two panels separate "+str(res))
		await capture("michael-%dx%d"%[res.x,res.y])
		var sources:=ui("BestiaryDropSource") as OptionButton
		for i in sources.item_count:
			if sources.get_item_text(i)=="挑战首通":
				sources.select(i)
				sources.item_selected.emit(i)
		var sheet_scroll:=ui("HarborPage_bestiary").get_parent() as ScrollContainer
		await settle(2)
		sheet_scroll.ensure_control_visible(ui("BestiaryLoot_angel_sword"))
		await settle(2)
		check(sheet_scroll.get_global_rect().encloses(ui("BestiaryLoot_angel_sword").get_global_rect()),"special weapon visible "+str(res))
		await capture("michael-drops-%dx%d"%[res.x,res.y])
		(ui("BestiaryBack") as Button).pressed.emit();await settle(3)
		check(ui("BestiaryCard_michael")!=null and ui("BestiaryCard_zombie")==null,"restore current filter "+str(res))
		(ui("BestiaryGroup_全部") as Button).pressed.emit();await settle(3)
		(ui("BestiaryCard_bloom_mender") as Button).pressed.emit();await settle(2)
		var fx=ui("BestiaryEffect").get_child(0)
		for i in 13:fx._process(.09)
		await capture("mender-%dx%d"%[res.x,res.y])
		(ui("BestiaryBack") as Button).pressed.emit();await settle(2)
		(ui("BestiaryCard_depth_wolf") as Button).pressed.emit();await settle(4)
		await capture("wolf-drops-%dx%d"%[res.x,res.y])
		(ui("BestiaryBack") as Button).pressed.emit();await settle(2)
	game.deploy_raid("dam","normal",0,"none",false)
	check(game.in_raid and game.world.zone_id=="dam","reference attack deployment")
	var compared:={}
	for z:Dictionary in game.zombies:
		var id:=Archive.key(z)
		if id.is_empty() or RaidCatalog.is_human(id) or compared.has(id):continue
		compared[id]=true
		var values:=Archive.ratings(id)
		check(is_equal_approx(values[0],float(z.max_health)) and is_equal_approx(values[3],float(z.shield_max)),"ledger matches actual dam spawn "+id)
	check(compared.has("breaker") and compared.size()>=3,"live benchmark includes ordinary foes and chief")
	print("BESTIARY_025 "+JSON.stringify({"checks":checks,"errors":errors,"species":field_ids.size()}))
	game.queue_free();await settle(3);quit(0 if errors.is_empty() else 1)
