extends SceneTree
const Art=preload("res://scripts/item_art.gd")
const C=preload("res://scripts/catalog.gd")
const Gold=preload("res://scripts/gold_collectibles41.gd")
class Gallery:
 extends Node2D
 var rows:Array=[]
 var title:String=""
 var font=preload("res://assets/NotoSansCJKsc-Regular.otf")
 func _draw():
  draw_rect(Rect2(0,0,1440,900),Color("101d26"))
  draw_string(font,Vector2(35,46),title,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("dce9df"))
  for i in rows.size():
   var item:Dictionary=rows[i];var data:Dictionary=C.items()[item.id]
   var pos:=Vector2(30+(i%5)*280,76+int(i/5)*195)
   draw_rect(Rect2(pos,Vector2(264,182)),Color("1d303b"))
   draw_rect(Rect2(pos,Vector2(264,182)),C.quality_color(item).darkened(.3),false,1)
   Art.paint(self,Rect2(pos+Vector2(65,4),Vector2(134,125)),item,data,font)
   draw_string(font,pos+Vector2(14,148),str(data.name),HORIZONTAL_ALIGNMENT_LEFT,242,17,C.quality_color(item))
   var desc:String=str(data.get("desc",""))
   if data.kind=="collectible":desc="金色 / %d × %d 格 / %d 金币"%[data.size[0],data.size[1],C.item_value(item)]
   draw_string(font,pos+Vector2(14,171),desc,HORIZONTAL_ALIGNMENT_LEFT,242,11,Color("a8b9bb"))
func _initialize():call_deferred("run")
func run():
 DisplayServer.window_set_size(Vector2i(1440,900));root.size=Vector2i(1440,900)
 var gallery:=Gallery.new();root.add_child(gallery)
 var chips:Array=[]
 for id in C.items():
  if C.items()[id].kind=="plugin":chips.append({"id":id,"qty":1,"rarity":5})
 gallery.rows=chips;gallery.title="4.1 科技芯片 / 功能模型";gallery.queue_redraw()
 await create_timer(.35).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://screenshots/41_chip_models.png")
 gallery.rows=[]
 for id in Gold.definitions():gallery.rows.append({"id":id,"qty":1,"rarity":4})
 gallery.title="4.1 金色珍藏 / 五大战区 · 15 件";gallery.queue_redraw()
 await create_timer(.25).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://screenshots/41_gold_models.png")
 gallery.rows=[{"id":"reaper_scythe","qty":1,"rarity":5},{"id":"angel_sword","qty":1,"rarity":5}];gallery.title="4.1 战区专属 / 高阶近战";gallery.queue_redraw()
 await create_timer(.25).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://screenshots/41_relic_melee.png")
 gallery.queue_free();await process_frame;print("ITEM41_GALLERY_OK");quit()
