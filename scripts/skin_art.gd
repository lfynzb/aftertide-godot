class_name SkinArt
extends RefCounted
## Shared side-on weapon renderer: collection, gunsmith, inventory and equipment cards.
const LaserSight:=preload("res://scripts/weapon_laser.gd")
const Skins=preload("res://scripts/skins.gd")
static var _atlas:Texture2D
static var _textures:Dictionary={}
static var _wear_keys:Array[String]=[]
const WEAR_CACHE_LIMIT:int=32

static func _skin(entry:Dictionary) -> Dictionary:
	var skin:Dictionary=entry.get("weapon_skin",{}).duplicate(true) if entry.get("weapon_skin",{}) is Dictionary else {}
	if skin.is_empty() and entry.has("series"):skin=entry.duplicate(true)
	if not Skins.series_defs().has(str(skin.get("series",""))):return {}
	var definition:Dictionary=Skins.series_defs()[skin.series]
	if not definition.variants.has(str(skin.get("variant",""))):return {}
	return skin

static func variant_texture(series:String,variant:String) -> Texture2D:
	var key:String=series+":"+variant
	if _textures.has(key):return _textures[key]
	if not Skins.series_defs().has(series) or not Skins.series_defs()[series].variants.has(variant):return null
	if series in ["mp5_venom","ksg_starlace","barrett_sunforge","m249_aurora"]:
		var entry := {"weapon_skin":Skins.preview_skin(series,variant,0.001)}
		var rendered: Texture2D = Assets.prepare(entry,"side").get("texture")
		if rendered!=null:_textures[key]=rendered
		return rendered
	if _atlas==null and ResourceLoader.exists("res://assets/ui/skins30.png"):_atlas=load("res://assets/ui/skins30.png")
	if _atlas==null:return null
	var definition:Dictionary=Skins.series_defs()[series];var hidden:bool=bool(definition.variants[variant].hidden)
	var cell:Vector2i=Vector2i(_atlas.get_width()/2,_atlas.get_height()/2)
	var source:Rect2i=Rect2i(Vector2i(cell.x if hidden else 0,0 if series=="akm_vulcan" else cell.y)+Vector2i(2,2),cell-Vector2i(4,4))
	var picture:Image=_atlas.get_image().get_region(source)
	if not hidden:
		# Recolor only saturated artwork; dark mechanics and silver crystal faces retain their contrast.
		picture.resize(720,roundi(720.0*picture.get_height()/picture.get_width()),Image.INTERPOLATE_LANCZOS)
		picture.convert(Image.FORMAT_RGBA8)
		var bytes:PackedByteArray=picture.get_data()
		var target:Color=Color(str(definition.variants[variant].color))
		var offset:float=target.h-(0.085 if series=="akm_vulcan" else 0.58)
		for position in range(0,bytes.size(),4):
			if bytes[position+3]<20:continue
			var color:Color=Color8(bytes[position],bytes[position+1],bytes[position+2],bytes[position+3])
			if color.s<0.22 or color.v<0.20:continue
			color=Color.from_hsv(fposmod(color.h+offset,1.0),color.s,color.v,color.a)
			bytes[position]=roundi(color.r*255);bytes[position+1]=roundi(color.g*255);bytes[position+2]=roundi(color.b*255)
		picture=Image.create_from_data(picture.get_width(),picture.get_height(),false,Image.FORMAT_RGBA8,bytes)
	var texture:ImageTexture=ImageTexture.create_from_image(picture)
	_textures[key]=texture
	return texture

static func skin_texture(series:String,variant:String,wear:float) -> Texture2D:
	if series in ["barrett_sunforge","m249_aurora"]:
		return Assets.prepare({"weapon_skin":Skins.preview_skin(series,variant,wear)},"side").get("texture")
	var base:Texture2D=variant_texture(series,variant)
	if base==null:return null
	# Six cached wear grades keep all image processing out of the drawing loop.
	var grade:int=clampi(ceili((wear-0.07)*5.5),0,5)
	if grade==0:return base
	var key:String="wear:"+series+":"+variant+":"+str(grade)
	if _textures.has(key):
		_wear_keys.erase(key);_wear_keys.append(key)
		return _textures[key]
	var amount:float=grade/5.0
	var source:Image=base.get_image()
	source.convert(Image.FORMAT_RGBA8)
	var blurred:Image=source.duplicate()
	var blur_width:int=roundi(lerpf(210.0,58.0,amount))
	blurred.resize(blur_width,maxi(1,roundi(blur_width*source.get_height()/float(source.get_width()))),Image.INTERPOLATE_BILINEAR)
	blurred.resize(source.get_width(),source.get_height(),Image.INTERPOLATE_BILINEAR)
	var original:PackedByteArray=source.get_data();var soft:PackedByteArray=blurred.get_data()
	for position in range(0,original.size(),4):
		if original[position+3]<5:continue
		var red:float=original[position]/255.0;var green:float=original[position+1]/255.0;var blue:float=original[position+2]/255.0
		var brightest:float=maxf(red,maxf(green,blue));var darkest:float=minf(red,minf(green,blue))
		# Flame, halo and crystal highlights lose definition; black mechanics stay crisp.
		var saturation:float=(brightest-darkest)/maxf(0.001,brightest)
		var effect:float=clampf((brightest-0.29)/0.48,0,1)*maxf(saturation,clampf((brightest-0.67)*3.0,0,1))
		var mix_amount:float=effect*amount*0.94
		var dim:float=1.0-effect*amount*0.36
		for channel in range(3):original[position+channel]=roundi(lerpf(original[position+channel],soft[position+channel],mix_amount)*dim)
		var y:float=(position/4/source.get_width())/float(source.get_height())
		var exterior:bool=y<0.35 or y>0.72
		var fade:float=1.0-effect*amount*(0.65 if exterior else 0.24)
		original[position+3]=roundi(lerpf(original[position+3],soft[position+3],mix_amount)*fade)
	var texture:ImageTexture=ImageTexture.create_from_image(Image.create_from_data(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8,original))
	_cache_derived(key,texture)
	return texture

static func _cache_derived(key:String,texture:Texture2D) -> void:
	_textures[key]=texture;_wear_keys.erase(key);_wear_keys.append(key)
	while _wear_keys.size()>WEAR_CACHE_LIMIT:_textures.erase(_wear_keys.pop_front())

static func _attachment_texture(texture:Texture2D,parts:Dictionary) -> Texture2D:
	var mask:int=(1 if parts.has("magazine") else 0)+(2 if parts.has("stock") else 0)+(4 if parts.has("barrel") else 0)
	if mask==0:return texture
	var key:String="parts:"+str(texture.get_instance_id())+":"+str(mask)
	if _textures.has(key):
		_wear_keys.erase(key);_wear_keys.append(key)
		return _textures[key]
	var picture:Image=texture.get_image();picture.convert(Image.FORMAT_RGBA8)
	var bytes:PackedByteArray=picture.get_data();var width:int=picture.get_width();var height:int=picture.get_height()
	for y in range(height):
		var v:float=float(y)/height
		for x in range(width):
			var u:float=float(x)/width
			# Remove the original component into transparency, never paint a fake backdrop.
			var cut:bool=((mask&1)!=0 and u>0.28 and u<0.535 and v>0.535) or ((mask&2)!=0 and u>0.70 and v>0.30) or ((mask&4)!=0 and u<0.25 and v>0.31 and v<0.56)
			if cut:bytes[(y*width+x)*4+3]=0
	var result:ImageTexture=ImageTexture.create_from_image(Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,bytes))
	_cache_derived(key,result)
	return result

const Assets=preload("res://scripts/weapon_assets.gd")
const Templates=preload("res://scripts/weapon_templates.gd")
const Effects=preload("res://scripts/weapon_fx.gd")

static func prepare(entry:Dictionary,view:String="side")->void:
	Assets.prepare(entry,view)
	if view!="thumb":Effects.prepare(entry)

static func paint(canvas:CanvasItem,area:Rect2,entry:Dictionary,alpha:float=1.0)->void:
	_paint_model(canvas,area,entry,alpha,-1.0)

static func paint_animated(canvas:CanvasItem,area:Rect2,entry:Dictionary,time:float,alpha:float=1.0)->void:
	_paint_model(canvas,area,entry,alpha,time)

## Draw the same side model in a character rig's coordinate frame.
static func paint_in_pose(canvas:CanvasItem,entry:Dictionary,placement:Transform2D)->void:
	_paint_model(canvas,Rect2(),entry,1.0,-1.0,placement)

static func _paint_model(canvas:CanvasItem,area:Rect2,entry:Dictionary,alpha:float,time:float,placement:Variant=null)->void:
	var skin:Dictionary=Templates.skin(entry);var id:String=Templates.weapon_id(entry)
	var data:Dictionary=GameCatalog.items().get(id,{})
	if data.get("kind","")!="gun":return
	var view:String="thumb" if entry.get("_preview_thumbnail",false) else "side"
	var model:Dictionary=Assets.model(entry,view)
	if not skin.is_empty() and model.is_empty():Assets.request(canvas,entry,view)
	canvas.draw_set_transform_matrix(placement if placement is Transform2D else preview_transform(area,entry,time>=0))
	if time>=0 and not skin.is_empty():Effects.paint(canvas,entry,time,false,"side",alpha)
	_paint_mounts(canvas,entry,"side",alpha)
	if model.get("parts",[]).size()>0:_paint_parts(canvas,model,alpha,true)
	var texture:Texture2D=model.get("texture")
	var native_model: Dictionary=GameCatalog.items().get(entry.get("id",""),{})
	if native_model.has("forge_region") and skin.is_empty():
		preload("res://scripts/forge_gear_art.gd").paint_gun(canvas,native_model,alpha)
	elif texture!=null:
		canvas.draw_texture_rect(texture,Rect2(-500,-250,1000,500),false,Color(1,1,1,alpha))
	else:_base_weapon(canvas,id,str(data.get("gun_class","ar")),alpha,entry.get("attachments",{}))
	if model.get("parts",[]).size()>0:_paint_parts(canvas,model,alpha)
	else:_draw_attachments(canvas,entry,id,Templates.tint(entry),alpha)
	if time>=0 and not skin.is_empty():Effects.paint(canvas,entry,time,true,"side",alpha)
	canvas.draw_set_transform(Vector2.ZERO)

static func _paint_mounts(canvas:CanvasItem,entry:Dictionary,view:String,alpha:float=1.0)->void:
	var finish:=Templates.style(entry)
	if finish.is_empty() and Templates.Factory.has_model(Templates.weapon_id(entry)):return
	if Templates.Mounts.SIDE.has(finish):
		var fitted:Dictionary=entry.get("attachments",{})
		if view!="top" and fitted.has("optic"):
			var scope:=Templates.rect(entry,"optic",view)
			var sockets:=Templates.Mounts.sockets(finish,view)
			var saddle:Vector2=sockets[Templates.Mounts.Point.RAIL]
			for sign_value in [-1.0,1.0]:
				var x:=scope.get_center().x+float(sign_value)*scope.size.x*.22
				canvas.draw_line(Vector2(x,scope.end.y-13),Vector2(x,saddle.y+3),Color("454c50",alpha),8)
		return
	# Adapters are behind the receiver and parts. Only the small physical joint is visible.
	if entry.get("attachments",{}).has("stock"):
		var stock:Rect2=Templates.rect(entry,"stock",view)
		var y:float=-24 if view=="top" else -35
		var joint:=Rect2(145,y,stock.position.x+30-145,48 if view=="top" else 42)
		canvas.draw_rect(joint,Color("192731",alpha))
		canvas.draw_rect(Rect2(joint.position+Vector2(0,3),Vector2(joint.size.x,6)),Color("6c818b",alpha*.85))
		for x in [stock.position.x-5,stock.position.x+14]:canvas.draw_line(Vector2(x,y+6),Vector2(x,joint.end.y-3),Color("354b57",alpha),4)
	if view=="side" and entry.get("attachments",{}).has("grip"):
		var grip:Rect2=Templates.rect(entry,"grip",view);var x:float=grip.get_center().x
		canvas.draw_rect(Rect2(x-12,-33,24,grip.position.y+50),Color("17262f",alpha))
		canvas.draw_rect(Rect2(x-9,-31,5,grip.position.y+43),Color("7d949d",alpha))
		canvas.draw_rect(Rect2(x-22,-35,44,10),Color("334b59",alpha))

	if not entry.get("attachments",{}).has("optic"):return
	var rect:Rect2=Templates.rect(entry,"optic",view)
	if view=="top":
		for offset in [-58,48]:
			var at:=Vector2(rect.get_center().x+offset,-36)
			canvas.draw_rect(Rect2(at,Vector2(14,72)),Color("14212b",alpha));canvas.draw_rect(Rect2(at+Vector2(2,0),Vector2(4,72)),Color("9baeb2",alpha*.65))
	else:
		var y:float=rect.position.y+rect.size.y*.54
		for offset in [-48,48]:
			var at:=Vector2(rect.get_center().x+offset,y)
			canvas.draw_rect(Rect2(at,Vector2(14,-37-y)),Color("18262e",alpha));canvas.draw_rect(Rect2(at+Vector2(2,0),Vector2(4,-40-y)),Color("98aeb3",alpha*.74))
		canvas.draw_rect(Rect2(rect.get_center().x-69,-43,150,11),Color("344b57",alpha))

static func part_draw_rect(part:Dictionary,view:String="side")->Rect2:
	var rect:Rect2=part.rect;var texture:Texture2D=part.texture;var slot:String=str(part.slot)
	if slot in ["barrel","muzzle","stock","riser"]:return rect
	var factor:float=minf(rect.size.x/texture.get_width(),rect.size.y/texture.get_height());var dimensions:Vector2=texture.get_size()*factor
	var at:Vector2=rect.get_center()-dimensions*.5
	# Hanging components attach at their top socket, never float inside a centered fit box.
	if view!="top" and slot in ["grip","magazine"]:at.y=rect.position.y
	if view!="top" and slot=="optic":at.y=rect.end.y-dimensions.y
	return Rect2(at,dimensions)

static func _paint_parts(canvas:CanvasItem,model:Dictionary,alpha:float=1.0,behind_body:bool=false)->void:
	for part in model.get("parts",[]):
		var rear:bool=str(model.get("view","side"))!="top" and str(part.slot)=="magazine"
		if rear!=behind_body:continue
		canvas.draw_texture_rect(part.texture,part_draw_rect(part,str(model.get("view","side"))),false,Color(1,1,1,alpha))

static func _box(canvas:CanvasItem,rect:Rect2,color:Color,alpha:float=1.0) -> void:
	color.a*=alpha;canvas.draw_rect(rect,color)

# Paint the unskinned game inventory sprites in the same palette as the harbor workbench.
static func _base_weapon(canvas: CanvasItem, id: String, kind: String, alpha: float, parts: Dictionary = {}) -> void:
	if Templates.Factory.paint(canvas,id,"side",parts,alpha):return
	var finish: Color = {
		"scar_h": Color("a3875d"), "awm": Color("697657"), "aug": Color("737c61"),
		"akm": Color("976649"), "sks": Color("8f6449"), "svd": Color("ad7951"),
		"mosin": Color("79543f"), "remington870": Color("735341"),
		"m249": Color("687253"), "m24": Color("77765e"), "g36c": Color("494f4d"),
		"barrett_m82": Color("61686a"), "p90": Color("5a6256"), "vector": Color("636457"),
	}.get(id, Color("50595b"))
	var steel := Color("59656a")
	var highlight := Color("aab3af")
	var shade := Color("182329")
	if kind == "bow":
		var limbs := PackedVector2Array([Vector2(-134,-207),Vector2(-55,-144),Vector2(-34,-88),Vector2(-2,0),Vector2(-34,88),Vector2(-55,144),Vector2(-134,207)])
		canvas.draw_polyline(limbs, Color(shade, alpha), 35, true)
		canvas.draw_polyline(limbs, Color(steel, alpha), 22, true)
		canvas.draw_line(Vector2(-134,-201), Vector2(-134,201), Color("d6ddce",alpha), 3)
		for y in [-206, 206]:
			canvas.draw_circle(Vector2(-134,y), 32, Color(shade, alpha))
			canvas.draw_arc(Vector2(-134,y), 24, 0, TAU, 24, Color(highlight, alpha), 4, true)
		_surface_metal(canvas, Rect2(-21,-38,42,76), finish, alpha)
		return
	if kind == "pistol":
		_pistol_sprite(canvas, id, steel, shade, alpha)
		return
	var short_body := kind == "smg"
	var long_barrel := kind in ["sniper", "dmr", "shotgun", "machinegun"]
	var front := -253.0 if short_body else -303.0
	var barrel_left := -501.0 if long_barrel else -448.0
	if id in ["mp5", "ksg"]:
		barrel_left = -492.0
	if not parts.has("barrel"):
		_surface_metal(canvas, Rect2(barrel_left, -61, front - barrel_left + 21, 29), steel, alpha)
		if not parts.has("muzzle"):
			var brake_width := 72.0 if id=="barrett_m82" else 26.0
			_surface_metal(canvas, Rect2(barrel_left-5, -66, brake_width, 39), steel.darkened(0.16), alpha)
			if id == "barrett_m82":
				for x in range(-494, -435, 17):
					_box(canvas, Rect2(x, -61, 6, 27), shade, alpha)
	var bullpup := id in ["aug", "p90", "ksg"]
	_surface_metal(canvas, Rect2(front, -94, 177-front, 103), steel, alpha)
	_surface_metal(canvas, Rect2(front+6, -85, -72-front, 81), finish, alpha)
	var vent := Rect2(front+20, -62, -110-front, 7)
	_box(canvas, vent, shade, alpha)
	_box(canvas, Rect2(vent.position + Vector2(0, 9), Vector2(vent.size.x, 2)), finish.lightened(0.22), alpha)
	for x in range(int(front)+23, -82, 30):
		_box(canvas, Rect2(x, -40, 18, 7), finish.darkened(0.6), alpha)
		_box(canvas, Rect2(x, -31, 18, 2), finish.lightened(0.27), alpha)
	_surface_metal(canvas, Rect2(-69, -82, 240, 78), finish if id=="scar_h" else steel, alpha)
	_surface_metal(canvas, Rect2(-57, -68, 144, 30), shade, alpha)
	_box(canvas, Rect2(-48, -64, 118, 5), highlight.darkened(0.37), alpha)
	for x in [-46, 105, 149]:
		canvas.draw_circle(Vector2(x, -22), 6.0, Color(shade, alpha))
		canvas.draw_line(Vector2(x-2,-23), Vector2(x+2,-23), Color(highlight, alpha), 2.0)
	for x in range(int(front)+14, 163, 29):
		_box(canvas, Rect2(x, -100, 19, 8), highlight.darkened(0.23), alpha)
	if not parts.has("stock"):
		_stock_sprite(canvas, id, finish, bullpup, alpha)
	var grip_x := 17.0 if bullpup else 102.0
	var grip_shape := PackedVector2Array([Vector2(grip_x-34,-1),Vector2(grip_x+24,-1),Vector2(grip_x+61,151),Vector2(grip_x+7,166),Vector2(grip_x-10,151)])
	canvas.draw_colored_polygon(grip_shape, Color(shade.lerp(finish,0.22), alpha))
	canvas.draw_line(grip_shape[1], grip_shape[2], Color(finish.lightened(0.15), alpha), 6, true)
	for y in range(42, 145, 16):
		var x := grip_x + y*0.23
		canvas.draw_line(Vector2(x-17,y), Vector2(x+17,y-2), Color(shade,alpha),4.5)
	canvas.draw_polyline(PackedVector2Array([Vector2(grip_x-93,6),Vector2(grip_x-84,60),Vector2(grip_x-24,64),Vector2(grip_x-9,20)]), Color(steel,alpha), 9.0, true)
	if not parts.has("magazine"):
		_magazine_sprite(canvas, id, kind, finish, alpha)
	if not parts.has("optic"):
		_box(canvas, Rect2(front+32,-127,16,34), shade, alpha)
		_box(canvas, Rect2(96,-118,19,25), shade, alpha)
	var seed := absi(id.hash()) % 101
	for index in range(22):
		var x := front+16 + fposmod(seed*9 + index*43.8, 436.0)
		var y := -54.0 + fposmod(seed*0.4 + index*7.9, 35.0)
		canvas.draw_line(Vector2(x,y), Vector2(x+5+index%7,y+1), Color(highlight,alpha*0.24), 1.7)

static func _surface_metal(canvas: CanvasItem, bounds: Rect2, material: Color, alpha: float) -> void:
	_box(canvas, bounds, material.darkened(0.59), alpha)
	var inner := bounds.grow(-2)
	_box(canvas, inner, material, alpha)
	_box(canvas, Rect2(inner.position, Vector2(inner.size.x, inner.size.y*0.19)), material.lightened(0.21), alpha)
	_box(canvas, Rect2(inner.position + Vector2(0, inner.size.y*0.73), Vector2(inner.size.x, inner.size.y*0.27)), material.darkened(0.22), alpha)
	canvas.draw_line(inner.position + Vector2(2, 2), Vector2(inner.end.x-2,inner.position.y+2), Color(material.lightened(0.39), alpha*0.8), 1.7)

static func _pistol_sprite(canvas: CanvasItem, id: String, steel: Color, shade: Color, alpha: float) -> void:
	var length := 459.0 if id=="m1911" else 407.0 if id=="glock17" else 426.0
	var left := 144.0-length
	var panel := steel.darkened(0.18) if id in ["glock17","usp45"] else steel
	_surface_metal(canvas, Rect2(left,-97,length,82 if id=="usp45" else 68), panel, alpha)
	_surface_metal(canvas, Rect2(left+13,-33,length-8,28), Color("343d40"), alpha)
	_sensor_screw(canvas, Vector2(104,-39), alpha)
	for x in range(28,136,18):
		_box(canvas, Rect2(x,-83,6,40), shade, alpha)
		_box(canvas, Rect2(x+7,-82,2,36), panel.lightened(.35), alpha)
	_box(canvas, Rect2(left+16,-110,24,15), shade, alpha)
	_box(canvas, Rect2(114,-113,29,18), shade, alpha)
	var grip := PackedVector2Array([Vector2(48,-9),Vector2(151,-9),Vector2(114,185),Vector2(8,185),Vector2(-4,168)])
	canvas.draw_colored_polygon(grip, Color("73563e",alpha) if id=="m1911" else Color("303b40",alpha))
	for y in range(34,165,13):
		var x := 45.0-y*.22
		canvas.draw_line(Vector2(x,y), Vector2(x+65,y-2), Color("151f22",alpha*0.63), 4.0)
	canvas.draw_polyline(PackedVector2Array([Vector2(-81,-3),Vector2(-70,45),Vector2(-48,62),Vector2(20,63),Vector2(36,17)]), Color(panel,alpha), 11, true)
	_surface_metal(canvas, Rect2(-2,175,121,15), shade.lightened(.22), alpha)

static func _stock_sprite(canvas: CanvasItem, id: String, finish: Color, bullpup: bool, alpha: float) -> void:
	var join := 154.0
	var tail := 497.0 if id in ["mp5","ksg"] else 478.0
	var end_y := 68.0 if bullpup else 104.0
	var shape := PackedVector2Array([Vector2(join,-62),Vector2(tail-20,-59),Vector2(tail,-48),Vector2(tail,end_y),Vector2(tail-19,end_y+8),Vector2(join+18,36),Vector2(join,16)])
	canvas.draw_colored_polygon(shape, Color(finish.darkened(.12),alpha))
	canvas.draw_polyline(PackedVector2Array([shape[0],shape[1],shape[2]]), Color(finish.lightened(.26),alpha), 6.0,true)
	_surface_metal(canvas, Rect2(tail-21,-49,20,end_y+48), Color("343e43"), alpha)
	if id in ["scar_h","mp5","svd","g36c","p90"]:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(join+45,-29),Vector2(tail-47,-31),Vector2(tail-47,47),Vector2(join+44,17)]), Color("152027",alpha))
		canvas.draw_line(Vector2(join+48,-28), Vector2(tail-48,-29), Color(finish.lightened(.19),alpha),4)
	else:
		canvas.draw_line(Vector2(join+28,-42), Vector2(tail-32,-36), Color(finish.lightened(0.16),alpha), 9)
		for x in range(206, int(tail-45), 38):
			canvas.draw_line(Vector2(x,-16), Vector2(x+28,-14), Color(finish.darkened(.24),alpha*.74), 2.0)

static func _magazine_sprite(canvas: CanvasItem, id: String, kind: String, finish: Color, alpha: float) -> void:
	var steel := Color("445259")
	if id == "p90":
		_surface_metal(canvas, Rect2(-202,-114,308,23), Color("84785b"), alpha)
		return
	if kind == "shotgun" and id != "saiga12":
		_surface_metal(canvas, Rect2(-408,8,280,22), steel, alpha)
		if id == "remington870":
			_surface_metal(canvas, Rect2(-322,-17,139,59), finish, alpha)
		return
	if kind == "machinegun":
		_surface_metal(canvas, Rect2(-155,7,183,150), finish, alpha)
		for y in [32,93,122]:
			_box(canvas, Rect2(-146,y,157,6), finish.darkened(.40),alpha)
		return
	var left := -166.0 if id=="mp5" else -84.0 if id=="akm" else -109.0
	if id == "awm":
		left += 93.0
	var height := 65.0 if kind in ["sniper","dmr"] else 134.0 if id=="ump45" else 159.0
	var curve := -61.0 if id in ["akm","saiga12","mp5","sks"] else -17.0
	var width := 86.0 if kind=="smg" else 101.0
	var shape := PackedVector2Array([Vector2(left,0),Vector2(left+width,0),Vector2(left+width+curve*.32,height*.63),Vector2(left+width+curve,height),Vector2(left+curve,height),Vector2(left+curve*.42,height*.57)])
	canvas.draw_colored_polygon(shape, Color(steel,alpha))
	canvas.draw_line(shape[0],shape[5],Color(steel.lightened(0.37),alpha),4,true)
	canvas.draw_line(shape[4],shape[3],Color(steel.darkened(0.57),alpha),9,true)
	for y in range(17,int(height)-8,17):
		var x := left+curve*pow(y/height,1.6)
		canvas.draw_line(Vector2(x+12,y),Vector2(x+width-12,y-3),Color(steel.darkened(.38),alpha),5.0,true)

static func _sensor_screw(canvas: CanvasItem, point: Vector2, alpha: float) -> void:
	canvas.draw_circle(point, 6, Color("202b2f", alpha))
	canvas.draw_line(point-Vector2(2,0), point+Vector2(2,0), Color("a5a89a",alpha), 2)

static func _wear(canvas:CanvasItem,skin:Dictionary,alpha:float) -> void:
	var wear:float=clampf(float(skin.get("wear",0)),0,1)
	var random:=RandomNumberGenerator.new();random.seed=absi((str(skin.get("uid",skin.get("variant","")))+":wear").hash())
	for index in range(roundi(wear*48)):
		var point:Vector2=Vector2(random.randf_range(-260,150),random.randf_range(-62,1))
		var end:Vector2=point+Vector2(random.randf_range(4,18),random.randf_range(-3,3))
		canvas.draw_line(point,end,Color("a4aaad",alpha*(0.25+wear*0.30)),random.randf_range(1.5,3.4))

static func visual_bounds(entry:Dictionary,animated:bool=false)->Rect2:
	# Gunsmith keeps one camera frame while components change; collection cards still auto-fit.
	if entry.get("_preview_slots",false):return Rect2(-645,-270,1170,540)
	var model:Dictionary=Assets.model(entry,"thumb" if entry.get("_preview_thumbnail",false) else "side")
	var box:Rect2=model.get("bounds",Templates.bounds(entry))
	if animated:
		var effects:Rect2=Effects.bounds(entry,"side")
		if effects.has_area():box=box.merge(effects)
	return box

static func preview_transform(area:Rect2,entry:Dictionary,animated:bool=false)->Transform2D:
	var box:Rect2=visual_bounds(entry,animated)
	var angle:float=PI/2 if bool(entry.get("rotated",false)) else 0.0
	var extent:Vector2=Vector2(box.size.y,box.size.x) if angle!=0 else box.size
	var factor:float=minf(area.size.x/maxf(extent.x,.001),area.size.y/maxf(extent.y,.001))*.94
	return Transform2D(angle,Vector2.ONE*factor,0.0,area.get_center()-box.get_center().rotated(angle)*factor)

static func attachment_anchors(area:Rect2,entry:Dictionary,animated:bool=true)->Dictionary:
	var transform:Transform2D=preview_transform(area,entry,animated)
	var result:Dictionary={}
	for slot in Templates.SLOTS:result[slot]=transform*Templates.rect(entry,slot).get_center()
	return result

static func _anchors() -> Dictionary:
	return {"optic":Vector2(0,-99),"riser":Vector2(0,-43),"grip":Vector2(-210,90),"muzzle":Vector2(-487,-23),"barrel":Vector2(-365,-23),"stock":Vector2(365,15),"magazine":Vector2(-35,140),"light":Vector2(-235,-4),"laser":Vector2(-160,-39)}

static func _metal_panel(canvas:CanvasItem,rect:Rect2,alpha:float,accent:Color=Color("748d96")) -> void:
	_box(canvas,rect,Color("111a20"),alpha)
	_box(canvas,Rect2(rect.position+Vector2(2,2),rect.size-Vector2(4,4)),Color("34464e"),alpha)
	_box(canvas,Rect2(rect.position+Vector2(3,3),Vector2(rect.size.x-6,rect.size.y*0.23)),accent.lerp(Color("b4c4ca"),0.3),alpha)
	_box(canvas,Rect2(rect.position+Vector2(3,rect.size.y*0.65),Vector2(rect.size.x-6,rect.size.y*0.25)),Color("1b2c34"),alpha)
	canvas.draw_line(rect.position+Vector2(3,2),Vector2(rect.end.x-3,rect.position.y+2),Color("b4c8ce",alpha*0.65),1.5)
	if rect.size.x>44 and rect.size.y>18:
		for point in [rect.position+Vector2(9,rect.size.y*0.52),Vector2(rect.end.x-9,rect.position.y+rect.size.y*0.52)]:
			canvas.draw_circle(point,3.8,Color("0b1219",alpha));canvas.draw_circle(point+Vector2(-0.7,-0.7),1.6,Color("a8bcc1",alpha))

static func _draw_attachments(canvas:CanvasItem,entry:Dictionary,_weapon_id:String,tint:Color,alpha:float) -> void:
	# Plain and skinned guns use exactly the same component rectangles and mount coordinates.
	var parts:Dictionary=entry.get("attachments",{})
	for slot in Templates.ORDER:
		if not parts.has(slot):continue
		var id:String=str(parts[slot]);var r:Rect2=Templates.rect(entry,slot,"side")
		var dark:=Color("17232d");var metal:=Color("607e89");var edge:=Color("bad8df")
		var grade := GameCatalog.attachment_tier(id)
		var accent:Color=tint if grade>=2 else Color("81aab5")
		if grade==GameCatalog.PRISM_ATTACHMENT_TIER:
			metal=Color("538a8d");edge=Color("ddc5f6");accent=Color("9debdc")
		if slot=="stock":
			var points:=PackedVector2Array([r.position+Vector2(0,r.size.y*.18),r.position+Vector2(r.size.x*.73,0),Vector2(r.end.x,r.position.y+8),r.end-Vector2(0,8),r.position+Vector2(r.size.x*.70,r.size.y*.77),r.position+Vector2(0,r.size.y*.46)])
			canvas.draw_colored_polygon(points,Color(dark,alpha));canvas.draw_polyline(PackedVector2Array([points[0],points[1],points[2],points[3],points[4],points[5],points[0]]),Color(metal,alpha),3,true)
			_metal_panel(canvas,Rect2(r.end-Vector2(20,r.size.y-9),Vector2(17,r.size.y-18)),alpha,metal)
			canvas.draw_line(r.position+Vector2(20,r.size.y*.27),r.position+Vector2(r.size.x*.69,r.size.y*.20),Color(accent,alpha*.7),5)
		elif slot=="magazine" and id=="drum_mag":
			for side in [.30,.70]:
				var center:Vector2=r.position+Vector2(r.size.x*side,r.size.y*.60);var radius:float=minf(r.size.x*.3,r.size.y*.36)
				canvas.draw_circle(center,radius,Color(dark,alpha));canvas.draw_circle(center,radius*.84,Color(metal,alpha));canvas.draw_arc(center,radius*.66,0,TAU,20,Color(edge,alpha*.6),3);canvas.draw_circle(center,radius*.23,Color(dark,alpha))
			_metal_panel(canvas,Rect2(r.position+Vector2(r.size.x*.32,0),Vector2(r.size.x*.36,r.size.y*.35)),alpha,metal)
		else:
			_metal_panel(canvas,r.grow(-2),alpha,metal)
			match str(slot):
				"optic":
					for side in [0.0,1.0]:canvas.draw_rect(Rect2(r.position+Vector2(5+(r.size.x-18)*side,9),Vector2(9,r.size.y-18)),Color("8bc5d7",alpha))
					canvas.draw_rect(Rect2(r.get_center()-Vector2(24,10),Vector2(48,20)),Color("213b48",alpha));canvas.draw_rect(Rect2(r.get_center()-Vector2(13,3),Vector2(26,6)),Color(accent,alpha))
				"barrel","muzzle":
					for x in range(int(r.position.x+12),int(r.end.x-8),20):canvas.draw_line(Vector2(x,r.position.y+5),Vector2(x,r.end.y-5),Color(dark,alpha),3)
					canvas.draw_line(r.position+Vector2(3,6),r.position+Vector2(3,r.size.y-6),Color(edge,alpha),3)
				"magazine","grip":
					for y in range(int(r.position.y+18),int(r.end.y-12),24):canvas.draw_line(Vector2(r.position.x+8,y),Vector2(r.end.x-8,y),Color(dark,alpha),5)
				"riser":
					for x in range(int(r.position.x+14),int(r.end.x-9),22):canvas.draw_rect(Rect2(x,r.position.y+4,8,8),Color(edge,alpha))
				"light":canvas.draw_rect(Rect2(r.position+Vector2(4,7),Vector2(9,r.size.y-14)),Color("fff1ba",alpha))
				"laser":canvas.draw_circle(r.position+Vector2(8,r.size.y*.5),5,Color(LaserSight.COLORS.get(id,Color.WHITE),alpha))
