class_name WeaponFX
extends RefCounted
## Geometry and cached ornament sprites only. Two passes produce actual weapon occlusion.
const Templates=preload("res://scripts/weapon_templates.gd")
const Assets=preload("res://scripts/weapon_assets.gd")
static var _dragon:Array[Texture2D]=[]
static var _diamond_frames:Dictionary={}

static func prepare(entry:Dictionary)->void:
	if Templates.style(entry)!="dragon" or not _dragon.is_empty():return
	var source:Image=Assets._image("res://assets/weapons/dragon31.png")
	if source==null:return
	for index in range(4):
		var piece:Image=source.get_region(Rect2i(index*source.get_width()/4,0,source.get_width()/4,source.get_height()))
		var used:Rect2i=piece.get_used_rect()
		if used.has_area():piece=piece.get_region(used)
		var factor:float=minf(1.0,256.0/maxi(piece.get_width(),piece.get_height()));piece.resize(maxi(1,roundi(piece.get_width()*factor)),maxi(1,roundi(piece.get_height()*factor)),Image.INTERPOLATE_LANCZOS)
		_dragon.append(ImageTexture.create_from_image(piece))

static func paint(canvas:CanvasItem,entry:Dictionary,time:float,front:bool,view:String="side",alpha:float=1.0)->void:
	var skin:Dictionary=Templates.skin(entry)
	if skin.is_empty():return
	var style:String=Templates.style(entry);var tint:Color=Templates.tint(entry)
	alpha*=1.0-clampf(float(skin.get("wear",0)),0,1)*.45
	if style=="dragon":_dragon_orbit(canvas,time,front,view,alpha)
	elif style=="halo":_halo(canvas,time,front,alpha)
	elif style=="diamond":_crystals(canvas,time,front,alpha,view)
	elif style=="toxin":_venom_vapor(canvas,time,front,view,alpha)
	elif style=="wing":_feather_current(canvas,time,front,view,alpha)
	elif style=="sun_crown":_solar_crown(canvas,time,front,view,alpha)
	elif style=="aurora_loom":_aurora_ribbons(canvas,time,front,view,alpha)
	if not front:return
	var series:String=str(skin.get("series",""));var y:float=(-52.0 if series in ["m249_aurora","barrett_sunforge"] else -22.0) if view=="side" else 0.0
	for index in range(8):
		var phase:float=fposmod(time*.29+index*.127,1.0)
		var x:float=lerpf(170,-185,phase) if series in ["m249_aurora","barrett_sunforge"] else lerpf(390,-415,phase)
		var wave:float=sin(phase*TAU*2+time*2)*12
		var position:=Vector2(x,y+wave)
		var brilliance:float=(.55+sin(phase*PI)*.45)*alpha
		if series=="akm_vulcan":
			var points:=PackedVector2Array([position+Vector2(30,6),position+Vector2(-4,-7),position+Vector2(9,-22-8*sin(time*7+index)),position+Vector2(-19,-4),position+Vector2(-30,8)])
			canvas.draw_colored_polygon(points,Color(tint,brilliance*.47));canvas.draw_line(position+Vector2(-17,1),position+Vector2(27,4),Color(tint.lightened(.6),brilliance*.85),3)
		elif series=="scar_prism":
			var blue:Color=tint.lerp(Color("ffd7f4"),.4+.3*sin(time+index))
			canvas.draw_line(position+Vector2(-24,-7),position+Vector2(27,6),Color(blue,brilliance*.85),3)
			canvas.draw_polyline(PackedVector2Array([position+Vector2(-10,0),position+Vector2(0,-13),position+Vector2(11,0),position+Vector2(0,12),position+Vector2(-10,0)]),Color(blue,brilliance*.6),1.8,true)
		elif series == "mp5_venom":
			canvas.draw_line(position+Vector2(-18,-1),position+Vector2(19,3),Color(tint,brilliance*.82),4)
			canvas.draw_circle(position+Vector2(9,2),4,Color(tint.lightened(.60),brilliance*.88))
		elif series == "ksg_starlace":
			_star(canvas,position,7.0+sin(time*4+index)*2.0,Color(tint,brilliance*.89))
			canvas.draw_line(position+Vector2(-13,9),position+Vector2(11,13),Color(tint,brilliance*.58),2)
		elif series=="m249_aurora":
			var beam_tint:=Color.from_hsv(fposmod(phase+time*.16,1.0),.67,1.0) if style=="aurora_loom" else tint
			canvas.draw_line(position-Vector2(12,1),position+Vector2(13,-2),Color(beam_tint,brilliance*.60),2.5,true)
		elif series=="barrett_sunforge":
			canvas.draw_line(position+Vector2(-16,-4),position+Vector2(22,-4),Color(tint,brilliance*.78),2.4)
			canvas.draw_line(position+Vector2(-13,4),position+Vector2(5,4),Color(tint,brilliance*.56),1.6)
		else:
			canvas.draw_line(position+Vector2(-23,2),position+Vector2(27,-3),Color(tint,brilliance*.65),2)
			canvas.draw_line(position+Vector2(-8,0),position+Vector2(8,0),Color("e7f9ff",brilliance),2)
			canvas.draw_line(position+Vector2(0,-8),position+Vector2(0,8),Color(tint,brilliance),2)
		canvas.draw_circle(position,5,Color(tint.lightened(.45),brilliance*.82))
	# The same traveling energy reaches every installed skin-specific component.
	for slot in entry.get("attachments",{}):
		var rect:Rect2=Templates.rect(entry,str(slot),view);var phase:float=fposmod(time*.7+Templates.SLOTS.find(slot)*.113,1)
		var point:Vector2=rect.position+Vector2(rect.size.x*phase,rect.size.y*.48)
		canvas.draw_line(point-Vector2(8,0),point+Vector2(12,0),Color(tint.lightened(.45),alpha*.82),2)

static func _venom_vapor(canvas: CanvasItem,time: float,front: bool,view: String,alpha: float) -> void:
	var points := PackedVector2Array()
	var depth := 104.0 if view=="top" else 117.0
	for step in range(17):
		var angle := (0.0 if front else PI)+float(step)*PI/16.0
		var wobble := sin(angle*4.0-time*3.5)*11.0
		points.append(Vector2(cos(angle)*358.0,sin(angle)*(depth+wobble)-16.0).rotated(-0.12))
	var intensity := alpha*(.82 if front else .45)
	canvas.draw_polyline(points,Color("61a638",.20*intensity),23,true)
	canvas.draw_polyline(points,Color("a0ed45",.79*intensity),3.8,true)
	for index in range(12):
		var phase := fposmod(time*.31+index/12.0,1.0)
		var angle := phase*TAU
		if (sin(angle)>=0.0)!=front:continue
		var p := Vector2(cos(angle)*356.0,sin(angle)*depth-16.0).rotated(-0.12)
		p += Vector2(sin(time*1.5+index)*14.0,-sin(phase*PI)*24.0)
		var radius := 4.0+(index%3)*3.0
		canvas.draw_circle(p,radius*1.9,Color("7bdc34",.18*intensity))
		canvas.draw_arc(p,radius,0,TAU,9,Color("d9ff83",.9*intensity),2.2,true)
		if index%3==0:canvas.draw_circle(p+Vector2(-2,-2),2,Color("f2ffd3",intensity))

static func _feather_current(canvas: CanvasItem,time: float,front: bool,view: String,alpha: float) -> void:
	var arc := PackedVector2Array()
	var radius_y := 93.0 if view=="top" else 126.0
	for step in range(19):
		var angle := (0.0 if front else PI)+float(step)*PI/18.0
		arc.append(Vector2(cos(angle)*361.0,sin(angle)*radius_y).rotated(-.19)+Vector2(20,-28))
	var shine := alpha*(.85 if front else .44)
	canvas.draw_polyline(arc,Color("ffafd7",shine*.19),16,true)
	canvas.draw_polyline(arc,Color("ffc6ea",shine*.73),3.1,true)
	for index in range(10):
		var a := time*.82+float(index)*TAU/10.0
		if (sin(a)>=0.0)!=front:continue
		var p := Vector2(cos(a)*358.0,sin(a)*radius_y).rotated(-.19)+Vector2(20,-28)
		if index%2==0:
			var lean := Vector2.from_angle(a+sin(time*2.3+a)*.28)
			var side := lean.orthogonal()
			var feather := PackedVector2Array([p-lean*17.0,p+side*5.0-lean*10.0,p+side*7.0+lean*5.0,p+lean*19.0,p-side*4.0+lean*6.0,p-side*3.0-lean*10.0])
			canvas.draw_colored_polygon(feather,Color("fff0e8",shine*.94))
			canvas.draw_line(p-lean*19.0,p+lean*12.0,Color("e5a1cb",shine),1.8,true)
		else:_star(canvas,p,12.0+3.0*sin(time*3.0+index),Color("ffe3b2" if index%3==0 else "ffc6ee",shine))

static func _star(canvas: CanvasItem,p: Vector2,radius: float,color: Color) -> void:
	var corners := PackedVector2Array()
	for index in range(8):
		corners.append(p+Vector2.from_angle(index*PI/4.0)*radius*(1.0 if index%2==0 else .29))
	canvas.draw_colored_polygon(corners,color)

static func muzzle_tint(entry: Dictionary) -> Color:
	match Templates.style(entry):
		"toxin":return Color("bafb55")
		"wing":return Color("ffaddb")
		"sun_crown":return Color("ffe971")
		"aurora_loom":return Color("c7fcff")
	return Color("ffc774")

# Separate near and far strands keep the refracted curtain wrapped around the model.
static func _aurora_ribbons(canvas: CanvasItem,time: float,front: bool,view: String,alpha: float) -> void:
	var depth:=44.0 if view=="top" else 65.0
	for band in range(7):
		var points:=PackedVector2Array()
		var colors:=PackedColorArray()
		for segment in range(17):
			var f:=segment/16.0
			var angle:=PI*f+(0.0 if front else PI)+band*.037
			var y:=sin(angle)*(depth+9.0*sin(angle*3+time*1.6))+band*2.5
			var pos:=Vector2(cos(angle)*222.0,y-9.0).rotated(-.11)
			points.append(pos)
			var hue:=fposmod(float(band)/7.0+time*.13+f*.12,1.0)
			var intensity:=(.26 if front else .50)+.27*pow(maxf(0.0,cos(f*TAU-time*2.1)),4.0)
			colors.append(Color.from_hsv(hue,.68,1.0,alpha*intensity))
		canvas.draw_polyline_colors(points,colors,2.2,true)
	if not front:return
	for index in range(4):
		var phase:=fposmod(time*.48+index*.25,1.0)
		var pos:=Vector2(lerpf(-133,160,phase),-25.0-sin(phase*PI)*depth)
		_star(canvas,pos,3.0+sin(phase*PI)*4,Color.from_hsv(fposmod(phase+time*.13,1.0),.42,1.0,alpha*sin(phase*PI)))

static func paint_aurora_flash(canvas: CanvasItem,tip: float,attack: float,time: float) -> void:
	var progress:=clampf((.25-attack)/.06,0.0,1.0)
	for beam in range(7):
		var y:=(beam-3)*9.0
		var base:=Vector2(tip-4,y*.15)
		var edge:=Vector2(tip-74-progress*88+absf(y)*.5,y*(1.0+progress*.72))
		var color:=Color.from_hsv(fposmod(float(beam)/7.0+time*.34,1.0),.73,1.0,(1.0-progress)*.94)
		canvas.draw_colored_polygon(PackedVector2Array([base,edge+Vector2(7,-3),edge-Vector2(8,0),edge+Vector2(6,3)]),color)

static func _solar_crown(canvas: CanvasItem,time: float,front: bool,view: String,alpha: float) -> void:
	var origin := Vector2(110,1 if view=="top" else -27)
	var rotation := time*.53
	var light := alpha*(.77 if front else .47)
	for index in range(16):
		var angle := rotation+index*TAU/16.0
		if (sin(angle)>0.0)!=front:continue
		var along := Vector2.from_angle(angle)
		var cross := along.orthogonal()
		var root := origin+along*86.0
		var peak := root+along*(20.0 if index%2==0 else 13.0)
		canvas.draw_colored_polygon(PackedVector2Array([root-cross*5,peak,root+cross*5]),Color("e68c37",light*.50))
		canvas.draw_line(root-cross*5,peak,Color("ffe99b",light*.86),1.8,true)
		var before := angle-.10
		var after := angle+.10
		canvas.draw_arc(origin,78.0,before,after,5,Color("f2af55",light*.69),3.6,true)
		canvas.draw_arc(origin,70.0,before,after,5,Color("fff6c5",light*.57),1.2,true)
	# The crest is centered on the receiver; smaller amber flashes travel along the body.
	for index in range(6):
		var phase := fposmod(time*.43+index/6.0,1.0)
		var point := Vector2(lerpf(-402.0,416.0,phase),origin.y+sin(phase*TAU*2.0)*38.0)
		if (point.y>=origin.y)!=front:continue
		_star(canvas,point,7.0+sin(phase*PI)*7.0,Color("fff3ba",light*sin(phase*PI)))

static func paint_muzzle_crown(canvas: CanvasItem,tip: float,attack: float) -> void:
	var elapsed := clampf((.25-attack)/.06,0.0,1.0)
	var center := Vector2(tip-46.0-elapsed*110.0,0)
	var radius := lerpf(29.0,74.0,elapsed)
	var opacity := (1.0-elapsed)*.86
	canvas.draw_arc(center,radius,0,TAU,22,Color("f9a344",opacity*.48),7.0,true)
	canvas.draw_arc(center,radius-4.0,0,TAU,22,Color("fff6b0",opacity),3.0,true)
	for index in range(6):
		var radial := Vector2.from_angle(index*TAU/6.0)
		canvas.draw_line(center+radial*radius,center+radial*(radius+22.0),Color("fbc665",opacity*.85),3.0,true)

static func _halo(canvas:CanvasItem,time:float,front:bool,alpha:float)->void:
	var center:=Vector2(10,-20);var radius:=Vector2(177,103)
	for index in range(32):
		var a:float=time*.55+index*TAU/32;var b:float=a+TAU/32*.72
		if (sin(a)>0)!=front:continue
		var p:=center+Vector2(cos(a)*radius.x,sin(a)*radius.y);var q:=center+Vector2(cos(b)*radius.x,sin(b)*radius.y)
		canvas.draw_line(p,q,Color("fa443f",alpha*.24),10);canvas.draw_line(p,q,Color("ff9b62",alpha*.80),3)
		if index%4==0:canvas.draw_circle(p,6,Color("ffe2a3",alpha*.9))

static func diamond_frame(time:float,view:String="side")->Dictionary:
	# Only the latest frame per view is retained; front/back passes share the same geometry.
	var previous:Dictionary=_diamond_frames.get(view,{})
	if previous.get("time",-INF)==time:return previous
	var frame:Dictionary={"time":time,"rings":[],"gems":[]}
	for ring in range(2):
		var radius:=Vector2(390,112 if view=="top" else 122) if ring==0 else Vector2(285,142)
		var tilt:float=(.11 if ring==0 else -.26)+sin(time*.35)*.045
		for front in [false,true]:
			var points:=PackedVector2Array()
			for index in range(25):
				var a:float=(0 if front else PI)+index*PI/24
				points.append(Vector2(10,-14)+Vector2(cos(a)*radius.x,sin(a)*radius.y).rotated(tilt))
			frame.rings.append({"points":points,"front":front,"index":ring})
		for i in range(3):
			var a:float=time*(.48 if ring==0 else -.37)+i*TAU/3
			var at:=Vector2(10,-14)+Vector2(cos(a)*radius.x,sin(a)*radius.y).rotated(tilt)
			frame.gems.append({"pos":at,"size":5.0,"angle":a,"front":sin(a)>=0,"small":true})
	for index in range(7):
		var a:float=time*.43+index*TAU/7
		var at:=Vector2(cos(a)*334,-17+sin(a)*(104 if view=="top" else 116))
		at.y+=sin(time*1.2+index)*7
		frame.gems.append({"pos":at,"size":15+4*sin(time*.9+index),"angle":sin(time*.4+index)*.22,"front":sin(a)>=0,"small":false})
	_diamond_frames[view]=frame
	return frame

static func _crystals(canvas:CanvasItem,time:float,front:bool,alpha:float,view:String="side")->void:
	var frame:Dictionary=diamond_frame(time,view)
	for ring in frame.rings:
		if ring.front!=front:continue
		var color:=Color("b8e7ff") if ring.index==0 else Color("d3befa")
		canvas.draw_polyline(ring.points,Color(color,alpha*(.10 if front else .055)),10,true)
		canvas.draw_polyline(ring.points,Color(color,alpha*(.64 if front else .30)),1.6,true)
	for gem in frame.gems:
		if gem.front!=front:continue
		var p:Vector2=gem.pos;var scale:float=gem.size
		if gem.small:
			canvas.draw_line(p-Vector2(scale*1.8,0),p+Vector2(scale*1.8,0),Color("ebf7ff",alpha*.75),2)
			canvas.draw_line(p-Vector2(0,scale*1.8),p+Vector2(0,scale*1.8),Color("cee2ff",alpha*.65),1.5)
			continue
		var top:Vector2=p+Vector2(0,-scale*1.65).rotated(gem.angle)
		var right:Vector2=p+Vector2(scale,0).rotated(gem.angle)
		var bottom:Vector2=p+Vector2(0,scale*1.2).rotated(gem.angle)
		var left:Vector2=p+Vector2(-scale,0).rotated(gem.angle)
		var opacity:float=alpha*(.82 if front else .40)
		canvas.draw_colored_polygon(PackedVector2Array([top,right,bottom,left]),Color("a8d8f4",opacity*.28))
		canvas.draw_colored_polygon(PackedVector2Array([top,p,left]),Color("e2f5ff",opacity*.80))
		canvas.draw_colored_polygon(PackedVector2Array([p,right,bottom]),Color("ae8ee8",opacity*.56))
		canvas.draw_polyline(PackedVector2Array([top,right,bottom,left,top]),Color("e2f4ff",opacity),1.7,true)
	if front:
		# Three bounded spectral strips sweep the receiver; no full-screen particles or light nodes.
		var x:float=lerpf(-290,220,fposmod(time*.22,1))
		for channel in range(3):
			var offset:float=channel*5
			var color:Color=[Color("9de7ff"),Color("e1c1ff"),Color("fff1e5")][channel]
			canvas.draw_line(Vector2(x+offset-20,-39),Vector2(x+offset+18,22),Color(color,alpha*.30),4)

static func bounds(entry:Dictionary,view:String="side")->Rect2:
	match Templates.style(entry):
		"dragon":return Rect2(-440,-200 if view=="top" else -180,880,360 if view=="top" else 320)
		"halo":return Rect2(-180,-130,380,230)
		"diamond":return Rect2(-450,-195,900,370)
		"toxin":return Rect2(-413,-168,826,316)
		"wing":return Rect2(-435,-228,900,370)
		"sun_crown":return Rect2(-441,-160,905,318)
		"aurora_loom":return Rect2(-424,-133,865,246)
	return Rect2(-448,-70,875,105)

static func _orbit(angle:float,view:String)->Vector2:return Vector2(cos(angle)*350,-20+sin(angle)*(110 if view=="top" else 90))

static func _sprite(canvas:CanvasItem,texture:Texture2D,center:Vector2,width:float,angle:float,alpha:float)->void:
	if texture==null:return
	var height:float=width*texture.get_height()/float(texture.get_width());var horizontal:Vector2=Vector2.from_angle(angle)*width*.5;var vertical:Vector2=horizontal.orthogonal().normalized()*height*.5
	var corners:=PackedVector2Array([center-horizontal-vertical,center+horizontal-vertical,center+horizontal+vertical,center-horizontal+vertical])
	canvas.draw_polygon(corners,PackedColorArray([Color(1,1,1,alpha)]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),texture)

static func _dragon_orbit(canvas:CanvasItem,time:float,front:bool,view:String,alpha:float)->void:
	if _dragon.size()!=4:return
	var head_angle:float=time*.78
	for index in range(17,-1,-1):
		var a:float=head_angle-index*.125;var p:Vector2=_orbit(a,view);p.y+=sin(time*3-index*.4)*8
		if (sin(a)>0)!=front:continue
		var tangent:Vector2=Vector2(-350*sin(a),(110 if view=="top" else 90)*cos(a))
		var rotation:float=tangent.angle()+PI;var size:float=160 if index==0 else 125 if index==17 else 105
		var part:int=0 if index==0 else 2 if index==17 else 1
		var depth:float=.78 if front else .56
		_sprite(canvas,_dragon[part],p,size,rotation,alpha*depth)
		if index in [4,10]:
			for side in [-1,1]:_sprite(canvas,_dragon[3],p+tangent.orthogonal().normalized()*side*38,58,rotation+side*.6,alpha*depth)
		if index==0:canvas.draw_circle(p+tangent.normalized()*17,5,Color("bcffe1",alpha*.8))
