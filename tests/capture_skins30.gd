extends SceneTree
const Art=preload("res://scripts/skin_art.gd")
const Skins=preload("res://scripts/skins.gd")
var checks:int=0
var failures:int=0
var timing:Dictionary={}
class Board extends Control:
	var page:int=0
	var font:Font=preload("res://assets/NotoSansCJKsc-Regular.otf")
	func label_at(text:String,pos:Vector2,size:int=22,color:Color=Color("e9eff3")):
		draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,size),Color("090e17"))
		if page==3:
			var entry:Dictionary={"id":"akm","weapon_skin":Skins.preview_skin("akm_vulcan","halo"),"attachments":{"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}}
			Art.paint(self,Rect2(400,300,220,110),entry)
			entry.rotated=true;Art.paint(self,Rect2(800,250,110,220),entry)
			return
		label_at("SKIN LAB / 皮肤磨损与九槽附件",Vector2(35,45),28)
		if page==2:
			for row in range(2):
				var entry:Dictionary={"id":"akm" if row==0 else "scar_h","weapon_skin":Skins.preview_skin("akm_vulcan" if row==0 else "scar_prism","halo" if row==0 else "diamond"),"attachments":{"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}}
				var rect:Rect2=Rect2(25,80+row*395,1390,375)
				draw_rect(rect,Color("101b29"));draw_rect(rect,Color("263b4a"),false,1)
				label_at("火神 · 九槽满改" if row==0 else "虹谱 · 九槽满改",rect.position+Vector2(16,32),22)
				Art.paint(self,rect.grow(-10),entry)
			return
		if page==0:
			label_at("磨损 0.001 · 光效锋利",Vector2(35,85),22,Color("75d7df"));label_at("磨损 0.999 · 光效模糊、减弱",Vector2(745,85),22,Color("eab66b"))
			var pairs:Array=[["akm_vulcan","orange"],["akm_vulcan","halo"],["scar_prism","blue"],["scar_prism","diamond"]]
			for row in range(pairs.size()):
				for col in range(2):
					var rect:Rect2=Rect2(25+col*710,105+row*190,690,180)
					draw_rect(rect,Color("101b29"));draw_rect(rect,Color("263b4a"),false,1)
					var skin:Dictionary=Skins.preview_skin(pairs[row][0],pairs[row][1],0.001 if col==0 else 0.999)
					Art.paint(self,rect.grow(-7),{"id":Skins.series_defs()[pairs[row][0]].weapon_id,"weapon_skin":skin})
		else:
			var parts:Dictionary={"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"drum_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}
			var index:int=0
			for slot in parts:
				var rect:Rect2=Rect2(25+(index%3)*475,80+int(index/3)*265,455,245)
				label_at(GameCatalog.ATTACHMENT_SLOTS[slot]+" / "+GameCatalog.items()[parts[slot]].name,rect.position+Vector2(10,25),18)
				draw_rect(rect,Color("263b4a"),false,1)
				Art.paint(self,Rect2(rect.position+Vector2(0,30),rect.size-Vector2(0,30)),{"id":"akm","weapon_skin":Skins.preview_skin("akm_vulcan","cyan"),"attachments":{slot:parts[slot]}})
				index+=1
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures+=1;push_error("SKIN_ART30: "+message)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1440,900);root.content_scale_size=Vector2i(1440,900)
	var board:=Board.new();board.size=Vector2(1440,900);root.add_child(board)
	for series in Skins.series_defs():
		for variant in Skins.series_defs()[series].variants:
			var begin:int=Time.get_ticks_usec()
			var fresh:Texture2D=Art.skin_texture(series,variant,0.001)
			var worn:Texture2D=Art.skin_texture(series,variant,0.999)
			timing[series+":"+variant]=(Time.get_ticks_usec()-begin)/1000.0
			check(fresh!=null and worn!=null and fresh!=worn,"distinct textures "+variant)
			check(worn==Art.skin_texture(series,variant,0.95),"cached wear band "+variant)
			var a:PackedByteArray=fresh.get_image().get_data();var b:PackedByteArray=worn.get_image().get_data()
			var changes:int=0;var dark:int=0;var preserved:int=0;var energy_a:int=0;var energy_b:int=0
			for p in range(0,a.size(),4):
				if a[p+3]<80:continue
				var bright:int=maxi(a[p],maxi(a[p+1],a[p+2]))
				if bright<65:
					dark+=1
					if a[p]==b[p] and a[p+1]==b[p+1] and a[p+2]==b[p+2]:preserved+=1
				if bright>190:
					energy_a+=bright*a[p+3];energy_b+=maxi(b[p],maxi(b[p+1],b[p+2]))*b[p+3]
					if abs(int(a[p])-int(b[p]))+abs(int(a[p+1])-int(b[p+1]))+abs(int(a[p+2])-int(b[p+2]))>25:changes+=1
			check(changes>500 and energy_b<energy_a*0.85,"high wear materially softens and fades highlight "+variant)
			check(dark>0 and preserved==dark,"black mechanical details unchanged "+variant)
	for series in Skins.series_defs():
		var variant:String="halo" if series=="akm_vulcan" else "diamond"
		var texture:Texture2D=Art.skin_texture(series,variant,0.001)
		var masked:Image=Art._attachment_texture(texture,{"magazine":"drum_mag","stock":"adaptive_stock","barrel":"match_barrel"}).get_image()
		var original:Image=texture.get_image();var hidden:int=0;var remained:int=0
		for y in range(masked.get_height()):
			for x in range(masked.get_width()):
				if original.get_pixel(x,y).a>0.5 and masked.get_pixel(x,y).a==0:hidden+=1
				elif original.get_pixel(x,y).a>0.5 and masked.get_pixel(x,y)==original.get_pixel(x,y):remained+=1
		check(hidden>3000 and remained>5000,"replacement mask removes old parts into alpha and preserves core "+series)
	for page in range(3):
		board.page=page;board.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://screenshots/30_skin_"+["wear","attachments","fully_modified"][page]+".png")==OK,"screenshot saved")
	var begin:int=Time.get_ticks_usec()
	for index in range(10000):Art.skin_texture("scar_prism","diamond",0.999)
	timing.cached_10000_ms=(Time.get_ticks_usec()-begin)/1000.0
	check(timing.cached_10000_ms<50,"cached render lookup bounded")
	check(Art._wear_keys.size()<=Art.WEAR_CACHE_LIMIT and Art._textures.size()<=48,"texture cache is bounded by sixteen bases plus thirty-two derived images")
	board.page=3;board.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
	var fitted:Image=root.get_texture().get_image();var outside:int=0;var visible:int=0;var backdrop:Color=fitted.get_pixel(0,0)
	for y in range(fitted.get_height()):
		for x in range(fitted.get_width()):
			if fitted.get_pixel(x,y)!=backdrop:
				visible+=1
				if not Rect2(398,298,224,114).has_point(Vector2(x,y)) and not Rect2(798,248,114,224).has_point(Vector2(x,y)):outside+=1
	check(visible>2000 and outside==0,"long barrel plus suppressor fits narrow inventory slots in either rotation")
	var tiny:ImageTexture=ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	for index in range(128):Art._cache_derived("stress:"+str(index),tiny)
	check(Art._wear_keys.size()==32 and Art._textures.size()==48 and not Art._textures.has("stress:0") and Art._textures.has("stress:127"),"LRU evicts excess derived textures while all sixteen base finishes remain")
	var file=FileAccess.open("/tmp/skin-art30-result.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"timing_ms":timing},"\t"));file.close()
	print("SKIN_ART30 ",checks," checks ",failures," failures ",timing)
	board.queue_free();await process_frame;quit(1 if failures else 0)
