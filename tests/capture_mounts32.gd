extends SceneTree
const Art=preload("res://scripts/skin_art.gd")
const Assets=preload("res://scripts/weapon_assets.gd")
const PARTS={"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}
class Detail extends Node2D:
	var entry:Dictionary={}
	func _draw():SkinArt.paint(self,Rect2(-645,-270,1170,540),entry)
class Board extends Control:
	var bare:Dictionary={}
	var full:Dictionary={}
	var title:String=""
	var font:Font=preload("res://assets/NotoSansCJKsc-Regular.otf")
	func _ready():
		for i in range(3):
			var clip:=Control.new();clip.position=Vector2(15+i*795,690);clip.size=Vector2(780,530);clip.clip_contents=true;add_child(clip)
			var detail:=Detail.new();detail.entry=full;detail.scale=Vector2.ONE*2.5
			var focus:Vector2=[Vector2(-140,0),Vector2(190,-22),Vector2(-485,-45)][i]
			detail.position=clip.size*.5-(SkinArt.preview_transform(Rect2(-645,-270,1170,540),full)*focus)*2.5
			clip.add_child(detail)
	func _draw():
		draw_rect(Rect2(0,0,2400,1240),Color("101b29"))
		draw_string(font,Vector2(30,42),title+" · 同一固定取景 / 相同机匣位置",HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color("e6edf0"))
		for i in range(2):
			draw_string(font,Vector2(35+i*1200,87),"裸枪" if i==0 else "九槽满配",HORIZONTAL_ALIGNMENT_LEFT,-1,25,Color("deb979"))
			var area:=Rect2(20+i*1200,105,1160,510)
			SkinArt.paint_animated(self,area,bare if i==0 else full,1.1)
		for i in range(3):
			draw_string(font,Vector2(30+i*795,660),["瞄具 / 护木 / 握把 · 原生放大","机匣 / 枪托接合 · 原生放大","枪管 / 枪口接合 · 原生放大"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("a5d2dc"))
			draw_rect(Rect2(15+i*795,690,780,530),Color("324658"),false,2)
func _initialize():call_deferred("run")
func run():
	var stage:String="before"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):stage=arg.trim_prefix("--stage=")
	var out:String="/tmp/homeward-visual32/mounts_"+stage;DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1280,800);root.title="3.2 配件实际挂接复审"
	var preview:=TextureRect.new();preview.size=Vector2(1280,800);preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;root.add_child(preview)
	for series in ["akm_vulcan","scar_prism","awm_dragon"]:
		var definition:Dictionary=SkinCollection.series_defs()[series]
		for variant in ["blue",definition.hidden_variant]:
			var bare:Dictionary={"id":definition.weapon_id,"weapon_skin":SkinCollection.preview_skin(series,variant,.02),"attachments":{},"_preview_slots":true}
			var full:Dictionary=bare.duplicate(true);full.attachments=PARTS.duplicate(true)
			Art.prepare(bare,"side");Art.prepare(full,"side")
			var viewport:=SubViewport.new();viewport.size=Vector2i(2400,1240);viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			var board:=Board.new();board.bare=bare;board.full=full;board.title=definition.variants[variant].name
			root.add_child(viewport);viewport.add_child(board);preview.texture=viewport.get_texture()
			await process_frame;await RenderingServer.frame_post_draw
			viewport.get_texture().get_image().save_png(out+"/"+series+"_"+variant+".png")
			preview.texture=null;viewport.queue_free();await process_frame
	print("MOUNTS32: ",out);quit()
