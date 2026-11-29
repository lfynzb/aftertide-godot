extends SceneTree
## Standalone visual fixture. Also runs as an external /tmp script against the release PCK.
## No game scene, account, save file, or mutable inventory is loaded.
const Art=preload("res://scripts/skin_art.gd")
const Held=preload("res://scripts/held_weapon_art.gd")
const Assets=preload("res://scripts/weapon_assets.gd")
const Templates=preload("res://scripts/weapon_templates.gd")
const Skins=preload("res://scripts/skins.gd")
const Catalog=preload("res://scripts/catalog.gd")
const PARTS={"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}
const TIMES=[0.30,1.10]
var checks:int=0
var failures:Array[String]=[]
var fixtures:Array[Dictionary]=[]
var output_dir:String=""
var paths:Array[String]=[]
var evidence:Dictionary={}
var viewer:TextureRect

class HeldTile extends Node2D:
	const ActualHeld=preload("res://scripts/held_weapon_art.gd")
	var entry:Dictionary={}
	var angle:float=0.0
	var moment:float=0.0
	func _draw()->void:
		ActualHeld.paint(self,-Vector2.from_angle(angle)*22.0,angle,entry,moment,0.0)

class Board extends Control:
	const ActualArt=preload("res://scripts/skin_art.gd")
	var entries:Array[Dictionary]=[]
	var held:bool=false
	var moment:float=0.0
	var transparent:bool=false
	var tiles:Array[Node2D]=[]
	var font:Font=preload("res://assets/NotoSansCJKsc-Regular.otf")
	func dimensions()->Vector2i:return Vector2i(2048,1610) if held else Vector2i(1536,1588)
	func columns()->int:return 8 if held else 2
	func stride()->Vector2i:return Vector2i(250,246) if held else Vector2i(744,244)
	func cell_rect(row:int,col:int)->Rect2i:
		return Rect2i(Vector2i(24,110 if held else 100)+stride()*Vector2i(col,row),stride())
	func art_rect(row:int,col:int)->Rect2i:
		var cell:Rect2i=cell_rect(row,col)
		return Rect2i(cell.position+Vector2i(16,48),cell.size-Vector2i(32,66))
	func initialize_tiles()->void:
		if not held:return
		for row in range(entries.size()):
			for col in range(columns()):
				var tile:=HeldTile.new()
				tile.entry=entries[row].full;tile.angle=col*TAU/8.0;tile.moment=moment
				tile.position=Vector2(art_rect(row,col).get_center());tile.scale=Vector2.ONE*1.7
				add_child(tile);tiles.append(tile)
	func set_frame(value:float,alpha_only:bool)->void:
		moment=value;transparent=alpha_only
		queue_redraw()
		for tile in tiles:tile.moment=moment;tile.queue_redraw()
	func label_at(text:String,at:Vector2,size_px:int=22,color:Color=Color("e9eff3"))->void:
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,color)
	func _draw()->void:
		if not transparent:
			draw_rect(Rect2(Vector2.ZERO,Vector2(dimensions())),Color("090e17"))
			label_at("归途 · 雾岸 / 3.2 实际模型画廊",Vector2(32,42),29)
			label_at(("真实俯视模型 · 8 个朝向" if held else "左：裸枪    /    右：真实九槽满配")+"    t = %.2f s"%moment,Vector2(32,78),21,Color("75d7df"))
		for row in range(entries.size()):
			for col in range(columns()):
				var cell:Rect2i=cell_rect(row,col);var area:Rect2=Rect2(art_rect(row,col))
				if not transparent:
					var card:Rect2=Rect2(cell).grow(-5)
					draw_style_box(_card(),card)
					label_at(str(entries[row].title)+(str(col*45)+"°" if held else " · 裸枪" if col==0 else " · 九槽满配"),Vector2(cell.position)+Vector2(16,33),17 if held else 22,Color("eab66b") if entries[row].hidden else Color("e9eff3"))
				if not held:ActualArt.paint_animated(self,area,entries[row].bare if col==0 else entries[row].full,moment)
	func _card()->StyleBoxFlat:
		var box:=StyleBoxFlat.new();box.bg_color=Color("101b29");box.border_color=Color("263b4a");box.set_border_width_all(1);box.set_corner_radius_all(4);return box

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures.append(message);push_error("GALLERY32: "+message)

func digest(image:Image)->String:
	var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(image.get_data());return context.finish().hex_encode()

func _initialize()->void:call_deferred("run")

func _prepare_fixtures()->void:
	Assets.reset_cache()
	for series in ["akm_vulcan","scar_prism","awm_dragon"]:
		var definition:Dictionary=Skins.series_defs()[series]
		for variant in ["blue",str(definition.hidden_variant)]:
			var skin:Dictionary=Skins.preview_skin(series,variant,0.02)
			var bare:Dictionary={"id":str(definition.weapon_id),"uid":"gallery_"+series+"_"+variant,"qty":1,"rarity":6,"upgrade":100,"weapon_skin":skin,"attachments":{}}
			var full:Dictionary=bare.duplicate(true);full.uid=str(bare.uid)+"_full";full.attachments=PARTS.duplicate(true)
			for slot in PARTS:check(Catalog.compatible_attachment(full,str(PARTS[slot])),series+" compatible "+str(slot))
			for entry in [bare,full]:
				Art.prepare(entry,"side");Held.prepare(entry)
				for view in ["side","top"]:
					var model:Dictionary=Assets.model(entry,view)
					check(not model.is_empty() and model.get("texture")!=null,series+" "+variant+" "+view+" prepared")
					check(model.get("parts",[]).size()==entry.attachments.size(),series+" "+view+" exact attachment count")
			var title:String=str(definition.variants[variant].name)
			fixtures.append({"series":series,"variant":variant,"hidden":variant==str(definition.hidden_variant),"title":title,"bare":bare,"full":full})
	for view in ["side","top"]:
		for slot in Templates.SLOTS:
			var texture_ids:Dictionary={};var hashes:Dictionary={}
			for fixture in fixtures:
				var model:Dictionary=Assets.model(fixture.full,view)
				for part in model.parts:
					if str(part.slot)!=slot:continue
					var texture:Texture2D=part.texture
					texture_ids[texture.get_instance_id()]=true;hashes[digest(texture.get_image())]=true
			check(texture_ids.size()==6,view+" "+slot+" six independently themed textures")
			check(hashes.size()==6,view+" "+slot+" six distinct actual pixel appearances")
	for fixture in fixtures:
		var side:Texture2D=Assets.model(fixture.full,"side").texture;var top:Texture2D=Assets.model(fixture.full,"top").texture
		check(side!=top and digest(side.get_image())!=digest(top.get_image()),fixture.title+" independent overhead atlas")
	var stats:Dictionary=Assets.stats()
	check(int(stats.models)==24,"six appearances × two attachment states × two actual views prepared")
	check(int(stats.parts)==108,"six appearances × nine attachment slots × two views cached")
	evidence.prepared=stats.duplicate(true)

func _alpha_check(image:Image,board:Board,label:String)->Array[String]:
	var hashes:Array[String]=[]
	for row in range(fixtures.size()):
		for col in range(board.columns()):
			var cell:Rect2i=board.cell_rect(row,col);var area:Rect2i=board.art_rect(row,col)
			var crop:Image=image.get_region(cell);var used:Rect2i=crop.get_used_rect()
			var local:Rect2i=Rect2i(area.position-cell.position,area.size)
			check(used.has_area(),label+" row%d col%d visible alpha"%[row,col])
			check(local.grow(2).encloses(used),label+" row%d col%d alpha remains inside designated panel %s in %s"%[row,col,str(used),str(local)])
			hashes.append(digest(image.get_region(area)))
	var first:Rect2i=board.cell_rect(0,0);var last:Rect2i=board.cell_rect(fixtures.size()-1,board.columns()-1)
	check(first.merge(last).encloses(image.get_used_rect()),label+" no alpha outside gallery cells")
	return hashes

func _capture(board:Board,viewport:SubViewport,prefix:String)->void:
	var all_hashes:Array=[]
	for index in range(TIMES.size()):
		board.set_frame(float(TIMES[index]),false)
		await process_frame;await RenderingServer.frame_post_draw
		var image:Image=viewport.get_texture().get_image()
		var path:String=output_dir.path_join("32_gallery_"+prefix+"_t"+str(index)+".png")
		check(image.save_png(path)==OK,"saved "+path);paths.append(path)
		board.set_frame(float(TIMES[index]),true)
		await process_frame;await RenderingServer.frame_post_draw
		var alpha:Image=viewport.get_texture().get_image()
		alpha.save_png("/tmp/homeward-gallery32/"+prefix+"_alpha_"+str(index)+".png")
		all_hashes.append(_alpha_check(alpha,board,prefix+" frame"+str(index)))
	for index in range(all_hashes[0].size()):check(all_hashes[0][index]!=all_hashes[1][index],prefix+" actual animation changes pixels for cell "+str(index))
	for row in range(fixtures.size()):
		var row_hashes:Dictionary={}
		for col in range(board.columns()):row_hashes[all_hashes[0][row*board.columns()+col]]=true
		check(row_hashes.size()==board.columns(),prefix+" distinct "+("eight orientations" if board.held else "bare and nine attachments")+" "+fixtures[row].title)
	evidence[prefix+"_frame_hashes"]=all_hashes

func run()->void:
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-gallery32")
	output_dir=ProjectSettings.globalize_path("res://screenshots")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):output_dir=argument.trim_prefix("--output-dir=")
	if DirAccess.make_dir_recursive_absolute(output_dir)!=OK:output_dir="/tmp/homeward-gallery32"
	root.title="3.2 六款武器 · 实际模型对照验证"
	root.size=Vector2i(1280,800)
	root.content_scale_size=Vector2i(1280,800)
	var started:int=Time.get_ticks_usec()
	_prepare_fixtures()
	evidence.prepare_ms=(Time.get_ticks_usec()-started)/1000.0
	viewer=TextureRect.new();viewer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;viewer.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;viewer.size=Vector2(1280,800);root.add_child(viewer)
	for view_mode in ["side","held","held_bare"]:
		var held:bool=view_mode!="side"
		var viewport:=SubViewport.new();viewport.transparent_bg=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var board:=Board.new();board.entries=fixtures.duplicate(true);board.held=held;
		if view_mode=="held_bare":
			for fixture in board.entries:fixture.full=fixture.bare
		board.size=Vector2(board.dimensions());viewport.size=board.dimensions()
		root.add_child(viewport);viewport.add_child(board);board.initialize_tiles();viewer.texture=viewport.get_texture()
		await _capture(board,viewport,view_mode)
		viewer.texture=null;viewport.queue_free();await process_frame
	var final_stats:Dictionary=Assets.stats();evidence.after_draw=final_stats
	check(int(final_stats.preparations)==int(evidence.prepared.preparations),"all draws remain read-only: zero new texture preparations")
	check(int(final_stats.pending)==0,"all draws have zero deferred cache misses")
	check(int(final_stats.body)<=int(final_stats.body_limit) and int(final_stats.parts)<=int(final_stats.part_limit) and int(final_stats.models)<=int(final_stats.model_limit),"all three texture caches remain bounded")
	evidence.elapsed_ms=(Time.get_ticks_usec()-started)/1000.0
	var report:Dictionary={"version":"3.2","checks":checks,"failures":failures.size(),"failure_messages":failures,"screenshots":paths,"frame_times":TIMES,"renderers":["SkinArt.paint_animated","HeldWeaponArt.paint"],"account_io":false,"evidence":evidence}
	var file:=FileAccess.open("/tmp/homeward-gallery32/result.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print("GALLERY32 ",checks," checks, ",failures.size()," failures; /tmp/homeward-gallery32/result.json")
	quit(0 if failures.is_empty() else 1)
