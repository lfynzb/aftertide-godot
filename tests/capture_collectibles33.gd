extends SceneTree
## Actual shared inventory/catalogue renderer. No game/account loaded.
const Common=preload("res://scripts/common_collectibles.gd")
const Catalog=preload("res://scripts/catalog.gd")
const Art=preload("res://scripts/item_art.gd")
var checks:int=0
var failures:Array=[]
var paths:Array=[]
class Board extends Control:
	const Common=preload("res://scripts/common_collectibles.gd")
	const Catalog=preload("res://scripts/catalog.gd")
	const Art=preload("res://scripts/item_art.gd")
	var font:Font=preload("res://assets/NotoSansCJKsc-Regular.otf")
	var alpha_only:bool=false
	var rotated:bool=false
	func dimensions()->Vector2i:return Vector2i(1600,1030)
	func card(index:int)->Rect2:return Rect2(24+(index%8)*194,94+int(index/8)*228,184,216)
	func art_rect(index:int)->Rect2:return Rect2(card(index).position+Vector2(26,26),Vector2(132,122))
	func _draw():
		if not alpha_only:
			draw_rect(Rect2(Vector2.ZERO,dimensions()),Color("090e17"))
			draw_string(font,Vector2(28,42),"归途 · 雾岸 3.3 / 日常遗物与精密器物",HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("e9eff3"))
			draw_string(font,Vector2(28,74),"白 / 绿 / 蓝 / 紫各 8 件　·　真实背包、仓库、图鉴共用像素图标",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("75d7df"))
		var ids:Array=Common.definitions().keys()
		for i in range(ids.size()):
			var id:String=str(ids[i]);var data:Dictionary=Catalog.items()[id];var entry:Dictionary={"id":id,"rarity":data.rarity,"qty":1,"rotated":rotated}
			if not alpha_only:
				draw_rect(card(i),Color("101b29"));Art.quality_frame(self,card(i),entry)
				draw_string(font,card(i).position+Vector2(8,173),data.name,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Catalog.quality_color(entry))
				draw_string(font,card(i).position+Vector2(8,200),"%d × %d格　·　%d金币"%[data.size[0],data.size[1],Catalog.item_value(entry)],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("a8b8c1"))
			Art.paint(self,art_rect(i),entry,data,font)
		if not alpha_only:draw_string(font,Vector2(28,1020),"原创代码像素轮廓 / 新生成容器基础补足 / 既有金红彩抽取不变",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("a8b8c1"))
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("ART33 "+label)
func hash_image(image:Image)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(image.get_data());return h.finish().hex_encode()
func run():
	root.title="3.3 新增藏品 · 实际共享图标验证";root.size=Vector2i(1280,824)
	var viewport:=SubViewport.new();viewport.transparent_bg=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var board:=Board.new();board.size=Vector2(board.dimensions());viewport.size=board.dimensions();root.add_child(viewport);viewport.add_child(board)
	var viewer:=TextureRect.new();viewer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;viewer.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;viewer.size=Vector2(1280,824);viewer.texture=viewport.get_texture();root.add_child(viewer)
	DirAccess.make_dir_recursive_absolute("/tmp/homeward33-art")
	var output_dir:String=ProjectSettings.globalize_path("res://screenshots")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):output_dir=argument.trim_prefix("--output-dir=")
	check(DirAccess.make_dir_recursive_absolute(output_dir)==OK,"output directory exists")
	var digests:Dictionary={};var normal_hashes:Array=[]
	for rotated in [false,true]:
		board.rotated=rotated;board.alpha_only=false;board.queue_redraw()
		await process_frame;await RenderingServer.frame_post_draw
		var image:Image=viewport.get_texture().get_image();var path:String=output_dir.path_join("33_common_collectibles"+("_rotated" if rotated else "")+".png")
		check(image.save_png(path)==OK,"saved "+path);paths.append(path)
		board.alpha_only=true;board.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
		image=viewport.get_texture().get_image();image.save_png("/tmp/homeward33-art/alpha"+("_rotated" if rotated else "")+".png")
		for i in range(32):
			var patch:Image=image.get_region(Rect2i(board.card(i)));var used:Rect2i=patch.get_used_rect();var digest:String=hash_image(patch)
			check(used.has_area(),"item "+str(i)+" visible "+str(rotated))
			var allowed:Rect2=board.art_rect(i);allowed.position-=board.card(i).position
			check(Rect2i(allowed).encloses(used),"item "+str(i)+" all alpha inside paint rectangle "+str(rotated))
			if not rotated:normal_hashes.append(digest);digests[digest]=true
			else:check(digest!=normal_hashes[i],"rotation changes actual pixels "+str(i))
	check(digests.size()==32,"32 distinguishable actual icon images")
	var report:Dictionary={"version":"3.3","checks":checks,"failures":failures,"screenshots":paths,"unique_icons":digests.size(),"renderer":"ItemArt.paint","account_io":false}
	var f:=FileAccess.open("/tmp/homeward33-art/result.json",FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print("ART33 ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
