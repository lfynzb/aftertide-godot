class_name WeaponAssets
extends RefCounted
## Bounded texture preparation. Pixel work only runs from prepare(), never from paint().
const Templates=preload("res://scripts/weapon_templates.gd")
const BODY_LIMIT=64
const PART_LIMIT=160
const MODEL_LIMIT=40
static var _images:Dictionary={}
static var _body:Dictionary={}
static var _parts:Dictionary={}
static var _models:Dictionary={}
static var _body_lru:Array[String]=[]
static var _part_lru:Array[String]=[]
static var _model_lru:Array[String]=[]
static var _pending:Dictionary={}
static var _metadata:Dictionary={}
static var _worker:Loader
static var preparation_count:int=0
static var preparation_usec:int=0

class Loader extends RefCounted:
	func prepare_later(owner:WeakRef,entry:Dictionary,view:String,key:String)->void:
		WeaponAssets.prepare(entry,view);WeaponAssets._pending.erase(key)
		var canvas=owner.get_ref()
		if is_instance_valid(canvas):canvas.queue_redraw()

static func stats()->Dictionary:
	return {"body":_body.size(),"parts":_parts.size(),"models":_models.size(),"source_images":_images.size(),"pending":_pending.size(),"body_limit":BODY_LIMIT,"part_limit":PART_LIMIT,"model_limit":MODEL_LIMIT,"preparations":preparation_count,"preparation_usec":preparation_usec}

static func reset_cache()->void:
	_images.clear();_body.clear();_parts.clear();_models.clear();_body_lru.clear();_part_lru.clear();_model_lru.clear();_pending.clear();_metadata.clear();preparation_count=0;preparation_usec=0

static func _touch(cache:Dictionary,lru:Array[String],key:String,value,limit:int)->void:
	cache[key]=value;lru.erase(key);lru.append(key)
	while lru.size()>limit:cache.erase(lru.pop_front())

static func _image(path:String)->Image:
	if _images.has(path):return _images[path]
	var picture:Image
	if ResourceLoader.exists(path):
		var texture=load(path)
		if texture is Texture2D:picture=texture.get_image()
	elif FileAccess.file_exists(path):picture=Image.load_from_file(path)
	if picture!=null:picture.convert(Image.FORMAT_RGBA8);_images[path]=picture
	return picture

static func model_key(entry:Dictionary,view:String="side")->String:
	var appearance:Dictionary=Templates.skin(entry)
	var grade:int=clampi(ceili((float(appearance.get("wear",0.05))-0.07)*5.5),0,5)
	var attachments:Dictionary=entry.get("attachments",{})
	var parts:String=""
	for slot in Templates.SLOTS:parts+=str(attachments.get(slot,""))+":"
	return view+":"+str(appearance.get("series",""))+":"+str(appearance.get("variant",""))+":"+str(grade)+":"+Templates.weapon_id(entry)+":"+parts

static func model(entry:Dictionary,view:String="side")->Dictionary:
	var key:String=model_key(entry,view)
	if not _models.has(key):return {}
	_model_lru.erase(key);_model_lru.append(key)
	return _models[key]

static func request(canvas:CanvasItem,entry:Dictionary,view:String="side")->void:
	var key:String=model_key(entry,view)
	if _models.has(key) or _pending.has(key):return
	if _worker==null:_worker=Loader.new()
	_pending[key]=true;_worker.call_deferred("prepare_later",weakref(canvas),entry.duplicate(true),view,key)

static func prepare(entry:Dictionary,view:String="side")->Dictionary:
	var appearance:Dictionary=Templates.skin(entry)
	if not SkinCollection.series_defs().has(str(appearance.get("series",""))):return {}
	var key:String=model_key(entry,view)
	if _models.has(key):_model_lru.erase(key);_model_lru.append(key);return _models[key]
	var started:int=Time.get_ticks_usec();var grade:int=clampi(ceili((float(appearance.get("wear",0.05))-0.07)*5.5),0,5)
	var attachments:Dictionary=entry.get("attachments",{})
	var mask:int=(1 if attachments.has("magazine") and (view!="top" or appearance.get("series")=="m249_aurora") else 0)+(2 if attachments.has("stock") else 0)+(4 if attachments.has("barrel") else 0)
	var body_key:String=view+":"+str(appearance.series)+":"+str(appearance.variant)+":"+str(grade)+":"+str(mask)
	var texture:Texture2D
	if _body.has(body_key):texture=_body[body_key];_body_lru.erase(body_key);_body_lru.append(body_key)
	else:
		var family:=str(appearance.series) in ["barrett_sunforge","m249_aurora"]
		var modular:=family and (attachments.has("stock") or attachments.has("barrel") or attachments.has("magazine"))
		var picture:Image=_assembled_enamel_body(appearance,view,attachments) if modular else _body_source(appearance,view)
		if picture!=null:
			picture=_normalize_body(picture,(192 if family else 160) if view=="thumb" else (1024 if family else 720) if view=="side" else 512)
			if not family:_cut_components(picture,entry,view)
			picture=_finish(picture,entry,grade,false)
			texture=ImageTexture.create_from_image(picture);_touch(_body,_body_lru,body_key,texture,BODY_LIMIT)
	var pieces:Array=[]
	for slot in Templates.ORDER:
		if not attachments.has(slot):continue
		var part:Texture2D=_part_texture(entry,slot,view,grade)
		if part!=null:pieces.append({"slot":slot,"texture":part,"rect":Templates.rect(entry,slot,view)})
	var visual_bounds:Rect2=Templates.bounds(entry,view)
	if texture!=null:
		var used:Rect2i=texture.get_image().get_used_rect()
		var ratio:float=1000.0/texture.get_width()
		visual_bounds=Rect2(Vector2(used.position)*ratio-Vector2(500,250),Vector2(used.size)*ratio)
		for piece in pieces:visual_bounds=visual_bounds.merge(piece.rect)
		visual_bounds=visual_bounds.grow(12)
	var result:Dictionary={"texture":texture,"parts":pieces,"view":view,"style":Templates.style(entry),"tint":Templates.tint(entry),"wear":float(appearance.get("wear",0)),"bounds":visual_bounds}
	_touch(_models,_model_lru,key,result,MODEL_LIMIT)
	preparation_count+=1;preparation_usec+=Time.get_ticks_usec()-started
	return result

# Each optional part sits on an independent transparent layer. Removing it never erases
# engraving or leaves a loose slice of the factory furniture beside the replacement.
static func _enamel_layer(skin:Dictionary,view:String,index:int)->Image:
	var sheet:=_image("res://assets/weapons/%s_parts.webp"%skin.series)
	if sheet==null:return null
	var cell:=Vector2i(sheet.get_width()/2,sheet.get_height()/8)
	var row:=index+(4 if view=="top" else 0)
	return sheet.get_region(Rect2i(cell.x if skin.get("hidden",false) else 0,row*cell.y,cell.x,cell.y))

static func _assembled_enamel_body(skin:Dictionary,view:String,parts:Dictionary)->Image:
	var main:=_enamel_layer(skin,view,3)
	if main==null:return _body_source(skin,view)
	var canvas:=Image.create(main.get_width(),main.get_height(),false,Image.FORMAT_RGBA8)
	var rect:=Rect2i(Vector2i.ZERO,main.get_size())
	for index in range(3):
		if not parts.has(["barrel","stock","magazine"][index]):
			var factory:=_enamel_layer(skin,view,index)
			canvas.blend_rect(factory,rect,Vector2i.ZERO)
	canvas.blend_rect(main,rect,Vector2i.ZERO)
	return canvas

static func _body_source(appearance:Dictionary,view:String)->Image:
	var series:String=str(appearance.series);var hidden:bool=bool(appearance.get("hidden",false));var source:Image
	if series in ["mp5_venom","ksg_starlace","barrett_sunforge","m249_aurora"]:
		source=_image("res://assets/weapons/%s.png"%series)
		if source==null:return null
		var cell:=Vector2i(source.get_width()/2,source.get_height()/2)
		return source.get_region(Rect2i(Vector2i(cell.x if hidden else 0,cell.y if view=="top" else 0),cell))
	if view=="top":
		source=_image("res://assets/weapons/held31.png")
		if source==null:return null
		var cell:=Vector2i(source.get_width()/3,source.get_height()/2)
		return source.get_region(Rect2i(Vector2i(cell.x*["akm_vulcan","scar_prism","awm_dragon"].find(series),cell.y if hidden else 0),cell))
	if series=="awm_dragon":
		source=_image("res://assets/ui/awm31.png")
		if source==null:return null
		var cell:=Vector2i(source.get_width()/2,source.get_height())
		return source.get_region(Rect2i(Vector2i(cell.x if hidden else 0,0),cell))
	source=_image("res://assets/ui/skins30.png")
	if source==null:return null
	var cell:=Vector2i(source.get_width()/2,source.get_height()/2)
	return source.get_region(Rect2i(Vector2i(cell.x if hidden else 0,cell.y if series=="scar_prism" else 0),cell))

static func _normalize_body(picture:Image,width:int)->Image:
	var height:int=width/2
	picture.resize(width,maxi(1,roundi(float(width)*picture.get_height()/picture.get_width())),Image.INTERPOLATE_LANCZOS)
	var result:=Image.create(width,height,false,Image.FORMAT_RGBA8);result.fill(Color.TRANSPARENT)
	var offset:int=(picture.get_height()-height)/2
	result.blit_rect(picture,Rect2i(0,maxi(0,offset),width,mini(height,picture.get_height())),Vector2i(0,maxi(0,-offset)))
	return result

static func _cut_components(picture:Image,entry:Dictionary,view:String)->void:
	var parts:Dictionary=entry.get("attachments",{})
	var style:=Templates.style(entry)
	var mounts:=Templates.Mounts
	var sockets:=Templates.Mounts.sockets(style,view)
	if sockets.is_empty():return
	var top:=view=="top"
	if not (parts.has("stock") or parts.has("barrel") or parts.has("magazine") or (top and style in ["prism","diamond"])):return
	var width:=picture.get_width()
	var height:=picture.get_height()
	var data:=picture.get_data()
	var step:=1000.0/width
	var hinge:Vector2=sockets[mounts.Point.HINGE]
	var front:Vector2=sockets[mounts.Point.FRONT]
	var butt:Vector2=sockets[mounts.Point.BUTT]
	var well:Vector2=sockets[mounts.Point.WELL]
	var edges:Vector4=mounts.MAG_EDGES.get(style,Vector4.ZERO)
	var bottom:float=mounts.MAG_BOTTOM.get(style,0)
	var outline:Array=mounts.CURVED_MAGS.get(style,[])
	if not outline.is_empty():bottom=outline.back().x+3
	var swap_mag:=not top and parts.has("magazine") and bottom>well.y
	var swap_stock:=parts.has("stock")
	var swap_barrel:=parts.has("barrel")
	# Two original overhead SCAR cells contain a sliver of the neighbouring sprite.
	var clip_at:=butt.x+13 if top and style in ["prism","diamond"] else 501.0
	for y in range(height):
		var v:float=(y+.5)*step-250.0
		var remove_mag:=swap_mag and v>=well.y and v<bottom
		var mix:=clampf((v-well.y)/maxf(1.0,bottom-well.y),0,1)
		var left:=lerpf(edges.x,edges.z,mix)-4
		var right:=lerpf(edges.y,edges.w,mix)+4
		if remove_mag and not outline.is_empty():
			var span:Vector2=mounts.magazine_span(outline,v)
			left=span.x;right=span.y
		var stock_edge:=hinge.x
		if not top:
			stock_edge+=maxf(0.0,(v-hinge.y-26)*.57)
			if style=="halo" and v>=0:stock_edge=maxf(stock_edge,223+v*.4)
		for x in range(width):
			var idx:=(y*width+x)*4+3
			if data[idx]==0:continue
			var u:float=(x+.5)*step-500.0
			if u>clip_at or (swap_barrel and u<front.x) or (remove_mag and u>left and u<right):
				data[idx]=0
			elif swap_stock and u>stock_edge and (top or v>hinge.y-butt.y*.38):
				data[idx]=0
	picture.set_data(width,height,false,Image.FORMAT_RGBA8,data)

static func _finish(picture:Image,entry:Dictionary,grade:int,part:bool)->Image:
	var appearance:Dictionary=Templates.skin(entry);var hidden:bool=bool(appearance.get("hidden",false));var style:String=Templates.style(entry)
	if style in ["sunforge","sun_crown","aurora","aurora_loom"]:
		return _enamel_finish(picture,entry,style,grade,part)
	var bytes:PackedByteArray=picture.get_data()
	# Untinted hidden models retain their original RGB exactly; skip needless HSV work.
	var special_part := part and style in ["dragon","toxin","wing","sun_crown"]
	if hidden and grade==0 and not special_part:
		for position in range(3,bytes.size(),4):
			if bytes[position]<20:bytes[position]=0
		return Image.create_from_data(picture.get_width(),picture.get_height(),false,Image.FORMAT_RGBA8,bytes)
	var tint:Color=Templates.tint(entry)
	var source_hue := 0.085 if style=="vulcan" else 0.525 if style in ["venom","sunforge"] and not part else 0.60
	var offset:float=tint.h-source_hue
	var soft:PackedByteArray=PackedByteArray()
	if grade>0:
		var blur:Image=picture.duplicate();var w:int=maxi(20,roundi(lerpf(220.0,60.0,grade/5.0)))
		blur.resize(w,maxi(1,roundi(float(w)*picture.get_height()/picture.get_width())),Image.INTERPOLATE_BILINEAR);blur.resize(picture.get_width(),picture.get_height(),Image.INTERPOLATE_BILINEAR);soft=blur.get_data()
	for position in range(0,bytes.size(),4):
		if bytes[position+3]<20:bytes[position+3]=0;continue
		var color:Color=Color8(bytes[position],bytes[position+1],bytes[position+2],bytes[position+3]);var effect:float=clampf((color.v-0.28)*1.6,0,1)*maxf(color.s,clampf((color.v-.65)*2.0,0,1))
		if part and style in ["starlace","wing"]:
			color=_starlace_enamel(color,tint)
		elif not hidden and color.s>0.22 and color.v>0.20:
			color=Color.from_hsv(fposmod(color.h+offset,1),color.s*(0.72 if style=="starlace" else 1.0),color.v,color.a)
		elif part and style=="dragon":
			if color.s>0.25 and color.h>0.42 and color.h<0.77:color=Color.from_hsv(.44,minf(.72,color.s),color.v,color.a)
			elif color.v>.27 and color.s<.40:color=color.lerp(Color("d9b96b",color.a),.43)
		elif part and style in ["toxin","wing","sun_crown"]:
			color=_paint_compact_part(color,tint,style)
		if grade>0:
			var amount:float=grade/5.0*effect*.66
			var blurred:=Color8(soft[position],soft[position+1],soft[position+2],bytes[position+3])
			if part and style in ["starlace","wing"]:blurred=_starlace_enamel(blurred,tint)
			elif not hidden and blurred.s>.22:blurred=Color.from_hsv(fposmod(blurred.h+offset,1),blurred.s,blurred.v,blurred.a)
			elif part and style in ["toxin","wing","sun_crown"]:blurred=_paint_compact_part(blurred,tint,style)
			color=color.lerp(blurred,amount);color.r*=1-grade/5.0*effect*.28;color.g*=1-grade/5.0*effect*.28;color.b*=1-grade/5.0*effect*.28
		bytes[position]=roundi(color.r*255);bytes[position+1]=roundi(color.g*255);bytes[position+2]=roundi(color.b*255)
	return Image.create_from_data(picture.get_width(),picture.get_height(),false,Image.FORMAT_RGBA8,bytes)

# Preserve the engraved wire and material edges at every wear grade. Only the decorated enamel changes hue.
static func _enamel_finish(picture: Image,entry: Dictionary,style: String,grade: int,part: bool) -> Image:
	var hidden:=style in ["sun_crown","aurora_loom"]
	var tint:=Templates.tint(entry)
	var data:=picture.get_data()
	var width:=picture.get_width()
	var bounds := picture.get_used_rect()
	var age := grade/5.0
	var low_hue := .40 if part else .44
	var high_hue := .76 if part else .62
	var source_hue := .59 if part else .51
	for y in range(bounds.position.y,bounds.end.y):
		# Long machine marks vary by row. A finer grain keeps the inlay glossy while
		# breaking up the flat metal; both layers stay clipped to the factory alpha.
		var brush := float((y*77 ^ (y>>2)*53)&15)-7.0
		for x in range(bounds.position.x,bounds.end.x):
			var index := (y*width+x)*4
			if data[index+3]<12:continue
			var pixel:=Color8(data[index],data[index+1],data[index+2],data[index+3])
			if not hidden and pixel.s>.23 and pixel.h>low_hue and pixel.h<high_hue:
				pixel=Color.from_hsv(fposmod(tint.h+(pixel.h-source_hue)*.53,1.0),clampf(pixel.s*(.75+tint.s*.45),0,1),pixel.v,pixel.a)
			elif part and style=="sun_crown":
				pixel=_paint_compact_part(pixel,tint,style)
			elif part and style=="aurora_loom" and pixel.s>.35 and pixel.v>.28:
				pixel=Color.from_hsv(fposmod(.97+float(x)/width*.84,1.0),.67,pixel.v,pixel.a)
			if grade>0 and pixel.s>.23:
				pixel=Color.from_hsv(pixel.h,pixel.s*(1-.36*age),pixel.v*(1-.14*age),pixel.a)
			var grain := float((x*59 ^ int(x*.23+y*.57)*197 ^ y*101)&15)-7.0
			var steel := 1.0-clampf((pixel.s-.16)*1.7,0.0,1.0)
			var variation := (grain*.0039+brush*.0085)*steel+grain*.0020
			var response := smoothstep(.05,.22,pixel.v) * (1.0-smoothstep(.74,1.0,pixel.v))
			var gain := 1.0+variation*response
			data[index]=roundi(clampf(pixel.r*gain,0.0,1.0)*255)
			data[index+1]=roundi(clampf(pixel.g*gain,0.0,1.0)*255)
			data[index+2]=roundi(clampf(pixel.b*gain,0.0,1.0)*255)
	return Image.create_from_data(width,picture.get_height(),false,Image.FORMAT_RGBA8,data)

# The colored inlay and brushed rails share the body's enamel/steel finish in both views.
static func _starlace_enamel(source:Color,tint:Color) -> Color:
	var light:=source.get_luminance()
	if source.v < .19:return source
	var metal:=Color("232832").lerp(Color("e6ddce"),smoothstep(.09,.88,light))
	var enamel:=tint.darkened(.66).lerp(tint.lightened(.14),smoothstep(.08,.69,light))
	enamel=enamel.lerp(Color("fff5e8"),smoothstep(.70,.97,light))
	var mixed:=metal.lerp(enamel,smoothstep(.18,.39,source.s))
	mixed.a=source.a
	return mixed

static func _paint_compact_part(color: Color,tint: Color,style: String) -> Color:
	if style=="sun_crown" and color.v>.21:
		return Color.from_hsv(lerpf(.081,.135,color.v),lerpf(.72,.34,color.v),minf(1.0,color.v*1.30),color.a)
	if color.s>.30 and color.v>.37:
		return Color.from_hsv(tint.h,maxf(0.61 if style=="toxin" else 0.37,color.s*.8),minf(1.0,color.v*1.24),color.a)
	if style=="wing" and color.v>.22:return color.lerp(Color("e5a1cb" if color.v<.6 else "fff0f6",color.a),.67)
	if style=="toxin" and color.v>.38:return color.lerp(Color("889770",color.a),.32)
	return color

static func _part_source(style:String,slot:String,view:String)->Image:
	if _metadata.is_empty():
		for candidate in ["res://assets/weapons/attachments31.json","res://assets/weapons/attachments31_regions.json"]:
			if FileAccess.file_exists(candidate):
				var parsed=JSON.parse_string(FileAccess.get_file_as_string(candidate))
				if parsed is Dictionary:_metadata=parsed;break
	var source_style:String="prism" if style in ["toxin","venom","wing","starlace","sunforge","sun_crown","aurora","aurora_loom"] else ("star" if style=="dragon" and not ResourceLoader.exists("res://assets/weapons/attachments_dragon31.png") else style)
	var metadata:Dictionary=_metadata.get(style,_metadata.get(source_style,{}))
	var path:String=str(metadata.get("path","res://assets/weapons/attachments_"+source_style+"31.png"));var source:Image=_image(path)
	if source==null:return null
	var coords=metadata.get(view,{}).get(slot,[])
	var region:Rect2i
	if coords is Array and coords.size()==4:region=Rect2i(int(coords[0]),int(coords[1]),int(coords[2]),int(coords[3]))
	else:
		var index:int=Templates.SLOTS.find(slot)+(9 if view=="top" else 0);var dims:=Vector2i(source.get_width()/3,source.get_height()/6)
		region=Rect2i(Vector2i(index%3*dims.x,index/3*dims.y),dims)
	var piece:Image=source.get_region(region)
	var used:Rect2i=piece.get_used_rect()
	return piece.get_region(used) if used.has_area() else piece

static func _part_texture(entry:Dictionary,slot:String,view:String,grade:int)->Texture2D:
	var appearance:Dictionary=Templates.skin(entry);var style:String=Templates.style(entry)
	var key:String=style+":"+str(appearance.get("variant",""))+":"+str(grade)+":"+view+":"+slot
	if _parts.has(key):_part_lru.erase(key);_part_lru.append(key);return _parts[key]
	# KSG capacity pieces fit to the built-in tube assembly instead of hanging a box below it.
	var source_slot := "barrel" if slot=="magazine" and Templates.weapon_id(entry)=="ksg" else slot
	var piece:Image
	var enamel:=style in ["sunforge","sun_crown","aurora","aurora_loom"]
	var original_piece:=enamel and (slot in ["stock","barrel"] or (slot=="magazine" and (view!="top" or style in ["aurora","aurora_loom"])))
	if original_piece:
		var layer:=_enamel_layer(appearance,view,{"barrel":0,"stock":1,"magazine":2}[slot])
		if layer!=null:
			var bounds:=layer.get_used_rect()
			if bounds.has_area():piece=layer.get_region(bounds)
		if piece==null:piece=_part_source(style,source_slot,view)
	else:
		piece=_part_source(style,source_slot,view)
	if piece==null:return null
	var factor:float=minf(1.0,(336.0 if original_piece else 192.0)/maxi(piece.get_width(),piece.get_height()));piece.resize(maxi(1,roundi(piece.get_width()*factor)),maxi(1,roundi(piece.get_height()*factor)),Image.INTERPOLATE_LANCZOS)
	piece=_finish(piece,entry,grade,not original_piece)
	if style=="dragon":piece=_dragon_engraving(piece,slot)
	var texture:Texture2D=ImageTexture.create_from_image(piece);_touch(_parts,_part_lru,key,texture,PART_LIMIT);return texture

static func _dragon_engraving(piece:Image,slot:String)->Image:
	var dragon:Image=_image("res://assets/weapons/dragon31.png")
	if dragon==null:return piece
	var part:int=0 if slot in ["optic","muzzle"] else 1 if slot in ["stock","barrel","magazine"] else 3
	var segment:Image=dragon.get_region(Rect2i(part*dragon.get_width()/4,0,dragon.get_width()/4,dragon.get_height()));var used:Rect2i=segment.get_used_rect()
	if used.has_area():segment=segment.get_region(used)
	var width:int=maxi(1,roundi(piece.get_width()*.58));var height:int=maxi(1,roundi(float(width)*segment.get_height()/segment.get_width()));segment.resize(width,height,Image.INTERPOLATE_LANCZOS)
	var at:=Vector2i((piece.get_width()-width)/2,(piece.get_height()-height)/2);var original:Image=piece.duplicate();piece.blend_rect(segment,Rect2i(Vector2i.ZERO,segment.get_size()),at)
	var bytes:PackedByteArray=piece.get_data();var mask:PackedByteArray=original.get_data()
	for i in range(3,bytes.size(),4):bytes[i]=mini(bytes[i],mask[i])
	return Image.create_from_data(piece.get_width(),piece.get_height(),false,Image.FORMAT_RGBA8,bytes)
