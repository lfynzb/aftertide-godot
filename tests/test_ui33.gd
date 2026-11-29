extends SceneTree
## Standalone acceptance script: also runnable outside the packaged game's PCK.
const Catalog=preload("res://scripts/catalog.gd")
const Common=preload("res://scripts/common_collectibles.gd")
var game
var checks:int=0
var failures:int=0
var records:Array=[]
var screenshots:Array=[]
var output_dir:String="/tmp/homeward-ui33"
var save_dir:String=""
var native:bool=false

func _initialize()->void:
	var arguments:PackedStringArray=OS.get_cmdline_user_args()
	for index in arguments.size():
		if arguments[index].begins_with("--output-dir="):output_dir=arguments[index].trim_prefix("--output-dir=")
		elif arguments[index]=="--output-dir" and index+1<arguments.size():output_dir=arguments[index+1]
	native=DisplayServer.get_name()!="headless";call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;records.append({"ok":ok,"label":label})
	if not ok:failures+=1;push_error("UI33 "+label)
func frame()->void:
	if is_instance_valid(game):game.hud.refresh(.2)
	for ignored in range(4):await process_frame
func node(name:String)->Node:return game.hud.modal.find_child(name,true,false)
func click(name:String)->bool:
	var control:Node=node(name)
	if not control is Button or control.disabled:return false
	control.pressed.emit();return true
func click_text(text:String)->bool:
	for control in game.hud.modal.find_children("*","Button",true,false):
		if control.text==text and not control.disabled:control.pressed.emit();return true
	return false
func visible_bounds(control:Control,label:String)->void:
	check(is_instance_valid(control) and control.is_visible_in_tree(),label+" visible")
	if not is_instance_valid(control):return
	var area:Rect2=control.get_global_rect();var viewport:Rect2=root.get_visible_rect()
	check(area.position.x>=viewport.position.x-1 and area.position.y>=viewport.position.y-1 and area.end.x<=viewport.end.x+1 and area.end.y<=viewport.end.y+1,label+" inside viewport")
	var ancestor:Node=control.get_parent()
	while ancestor!=null:
		if ancestor is ScrollContainer:
			check(ancestor.get_global_rect().grow(1).encloses(area),label+" inside scroll viewport")
		ancestor=ancestor.get_parent()
	if control is Label:check(control.get_minimum_size().y<=control.size.y+1,label+" line height fits")
func set_size(dimensions:Vector2i)->void:
	root.size=dimensions;await frame()
	var rect:Rect2=game.hud.modal.get_global_rect()
	check(rect.position.x>=-1 and rect.position.y>=-1 and rect.end.x<=root.get_visible_rect().size.x+1 and rect.end.y<=root.get_visible_rect().size.y+1,"modal bounds %s"%str(dimensions))
func capture(name:String)->void:
	if not native:return
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	root.warp_mouse(Vector2(5,5));await create_timer(.12).timeout;await RenderingServer.frame_post_draw
	var path:String=output_dir+"/33_"+name+"_%dx%d.png"%[root.size.x,root.size.y]
	check(root.get_texture().get_image().save_png(path)==OK,"capture "+name);screenshots.append(path)
func reveal(control:Control)->void:
	var ancestor:Node=control.get_parent()
	while ancestor!=null:
		if ancestor is ScrollContainer:ancestor.ensure_control_visible(control)
		ancestor=ancestor.get_parent()
	await frame()
func stash(id:String)->Dictionary:
	var item:Dictionary=game.state._entry(id,1,int(Catalog.items()[id].get("rarity",0)))
	game.expedition.warehouse.append(item);game.expedition.revision+=1
	return item
func sound_checks(expected:String)->void:
	var label:Label=node("GunsmithSoundSummary")
	check(label!=null,"named actual sound summary exists")
	if label==null:return
	check(label.text=="引怪范围 175 · 本体 500 · 消音 65%","M4A1 actual suppressor summary "+expected)
	visible_bounds(label,"sound summary "+expected)
func pixels_for(record:Dictionary)->void:
	if not native:return
	var grid=game.hud.external_grid
	var rect:Rect2=grid.record_rect(record).grow(-7);rect.position+=grid.global_position
	var image:Image=root.get_texture().get_image();var scale:Vector2=Vector2(image.get_size())/root.get_visible_rect().size
	var crop:Rect2i=Rect2i(rect.position*scale,rect.size*scale).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var colors:Dictionary={}
	for y in range(crop.position.y,crop.end.y):
		for x in range(crop.position.x,crop.end.x):colors[image.get_pixel(x,y).to_rgba32()]=true
	check(colors.size()>=3,"visible non-empty item art "+str(record.item.id)+" (%d palette colors)"%colors.size())

func run()->void:
	DirAccess.make_dir_recursive_absolute(output_dir);save_dir=output_dir+"/isolated_save_%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(save_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=save_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"新增界面验收")=="","isolated career created")
	var gun:Dictionary=stash("m4a1");var part:Dictionary=stash("suppressor");var gun_uid:String=str(gun.uid);var part_uid:String=str(part.uid)
	var ui=game.hud.base_ui;ui.gunsmith_ui.gun_uid=gun_uid;game.open_base_panel("gunsmith");await frame()
	check(click("GunsmithSlot_muzzle"),"actual muzzle connector selected");await frame()
	check(click("GunsmithPart_"+part_uid),"actual suppressor candidate selected");await frame()
	check(Catalog.weapon_stats(game.expedition._find(game.state,gun_uid)).noise==500 and game.expedition._find(game.state,gun_uid).attachments.is_empty(),"preview does not mutate actual gun")
	var preview:Dictionary=Catalog.weapon_stats(ui.gunsmith_ui.preview.entry)
	check(is_equal_approx(float(preview.noise),175) and is_equal_approx(float(preview.noise_base),500) and is_equal_approx(float(preview.noise_reduction),.65),"preview reads real final/base/reduction stats")
	for dimensions in [Vector2i(1280,800),Vector2i(1024,768)]:
		await set_size(dimensions);sound_checks("preview");await capture("suppressor_preview")
	check(click("GunsmithInstall"),"actual suppressor install action");await frame()
	var actual:Dictionary=Catalog.weapon_stats(game.expedition._find(game.state,gun_uid))
	check(actual.noise==preview.noise and actual.noise_base==preview.noise_base and actual.noise_reduction==preview.noise_reduction,"installed actual stats equal preview")
	check(game.expedition._find(game.state,part_uid).is_empty() and game.expedition._find(game.state,gun_uid).attachments.get("muzzle","")=="suppressor","installation consumes exactly selected attachment")
	for dimensions in [Vector2i(1280,800),Vector2i(1024,768)]:
		await set_size(dimensions);sound_checks("installed");await capture("suppressor_installed")
	# Reach ordinary collection cards through the real all-quality and paging buttons.
	game.open_base_panel("collection");await frame()
	check(click("CollectionQuality_-1"),"all qualities collection filter available");await frame()
	var definitions:Dictionary=Common.definitions();var selected:Array=[]
	check(definitions.size()==32,"32 new everyday collectibles present")
	for quality in range(4):
		var candidates:Array=definitions.keys().filter(func(id):return int(definitions[id].rarity)==quality)
		check(candidates.size()==8,"eight new collectibles quality "+str(quality));selected.append(candidates[0]);selected.append(candidates[1])
		var id:String=str(candidates[0]);var matches:Array=ui._collection_matches();var page:int=int(matches.find(id)/9)
		check(matches.has(id),"new collection searchable "+id)
		while ui.collection_page!=page:
			var forward:bool=ui.collection_page<page
			if not click_text("下一页 ›" if forward else "‹ 上一页"):check(false,"collection pager exists");break
			await frame()
		var card:Control=node("Collection_"+id)
		check(card!=null and int(card.get_meta("quality",-1))==quality,"real collection card "+id)
		if card!=null:
			for dimensions in [Vector2i(1280,800),Vector2i(1024,768)]:
				await set_size(dimensions)
				card = node("Collection_" + id)
				if is_instance_valid(card):
					await reveal(card)
				visible_bounds(card,"collection "+id)
				await capture("collection_quality_%d"%quality)
	# A real opened container uses the same physical grid and art as normal loot.
	var contents:Array=[]
	for id in selected:contents.append({"id":id,"qty":1,"rarity":int(definitions[id].rarity)})
	var box:Dictionary={"id":"ui33_new_collectibles","type":"crate","name":"生活与工程收藏品验收箱","pos":game.player_pos,"contents":contents,"looted":false,"searched":true,"loot_kind":"household"}
	game.world.objects.append(box);game.hud.close_panels();game._loot(box);await frame()
	check(game.hud.panel_name=="loot" and game.hud.external_grid.records.size()==8,"actual loot container displays eight physical new items")
	for record in game.hud.external_grid.current_records():check(str(record.item.id) in selected,"container item uses actual new catalogue entry")
	for dimensions in [Vector2i(1280,800),Vector2i(1024,768)]:
		await set_size(dimensions);visible_bounds(game.hud.external_grid,"external collectible grid");await capture("common_loot_container")
		if native:
			await RenderingServer.frame_post_draw
			for record in game.hud.external_grid.current_records():pixels_for(record)
	var result:Dictionary={"version":str(ProjectSettings.get_setting("application/config/version","")),"checks":checks,"failures":failures,"native":native,"renderer":DisplayServer.get_name(),"output_dir":output_dir,"save_directory":save_dir,"formal_saves_touched":false,"window_sizes":[[1280,800],[1024,768]],"sound":{"preview":preview,"installed":actual},"new_collection_ids":selected,"screenshots":screenshots,"records":records}
	var file=FileAccess.open(output_dir+"/ui33-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
	print("UI33 ",checks," checks, ",failures," failures; ",output_dir+"/ui33-results.json")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures else 0)
