extends SceneTree
class Gallery:
	extends Control
	var entries:Array=[]
	var font:Font
	func _draw()->void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("101f26"))
		draw_string(font,Vector2(24,28),"归途 1.2.1   /   物品像素图鉴",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("b1d3be"))
		draw_string(font,Vector2(24,49),"型号轮廓 · 独立收藏品图案 · 真实品质色",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("9cafa8"))
		for i in range(entries.size()):
			var item:Dictionary=entries[i];var data:Dictionary=GameCatalog.items()[item.id]
			var origin=Vector2(20+(i%13)*96,66+(i/13)*100)
			var box=Rect2(origin,Vector2(90,94))
			draw_rect(box,Color("1b3035"));draw_rect(box,GameCatalog.quality_color(item).darkened(0.4),false,1)
			ItemArt.paint(self,Rect2(origin+Vector2(5,4),Vector2(80,67)),item,data,font)
			var name:String=str(data.name)
			while font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x>84:name=name.left(name.length()-1)
			draw_string(font,origin+Vector2(4,82),name,HORIZONTAL_ALIGNMENT_LEFT,84,9,Color("dde2d3"))
			draw_string(font,origin+Vector2(4,91),GameCatalog.quality_name(item),HORIZONTAL_ALIGNMENT_LEFT,84,8,GameCatalog.quality_color(item))
var gallery:Gallery
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1280,800)
	gallery=Gallery.new();gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);gallery.font=load("res://assets/NotoSansCJKsc-Regular.otf")
	for id in ["light_pack","hiking_pack","reinforced_pack","military_pack","expedition_pack","light_rig","tactical_rig","assault_rig","compound_bow","survey_pack","cargo_pack","modular_rig","siege_rig"]:gallery.entries.append({"id":id,"rarity":0})
	for id in GameCatalog.collectible_defs():gallery.entries.append({"id":id,"rarity":GameCatalog.collectible_defs()[id].rarity})
	var viewport=SubViewport.new();viewport.size=Vector2i(1280,900);viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport);viewport.add_child(gallery)
	var display=TextureRect.new();display.texture=viewport.get_texture();display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;root.add_child(display)
	await process_frame;await process_frame;await create_timer(0.15).timeout;await RenderingServer.frame_post_draw
	var picture:Image=viewport.get_texture().get_image()
	picture.save_png("res://screenshots/121_item_art_atlas.png")
	var hashes:Dictionary={};var duplicate:Array=[]
	for i in range(gallery.entries.size()):
		var origin=Vector2i(25+(i%13)*96,70+(i/13)*100)
		var crop:Image=picture.get_region(Rect2i(origin,Vector2i(80,67)))
		var hash:int=hash(crop.get_data())
		if hashes.has(hash):duplicate.append([hashes[hash],gallery.entries[i].id])
		hashes[hash]=gallery.entries[i].id
	print("ITEM_ART121: ",gallery.entries.size()," images / ",hashes.size()," distinct icon regions; duplicate=",duplicate)
	quit(0 if duplicate.is_empty() else 1)
