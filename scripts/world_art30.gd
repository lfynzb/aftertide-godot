class_name WorldArt30
extends RefCounted
## Visual-only architecture. Every footprint, doorway and interaction stays in IslandWorld.
const ZONES=["base","dam","lab","harbor","hell","heaven"]
const COLORS={
	"base":["25383d","637374","c8b58a","efc775","9dd8c6"],
	"dam":["2b4143","647b71","aab19a","d5b36d","75c8b7"],
	"lab":["243e4c","7b9ea3","d0ded5","7ad8de","b9edc8"],
	"harbor":["303e47","72858a","b7ab88","eca65b","84c0d6"],
	"hell":["251f28","594c51","a27663","f99b5f","d4a3c8"],
	"heaven":["3b5665","9fbbb9","e6e1c6","f2d78f","a2e5e2"]}
static var _textures:Dictionary={}
static var _loaded:bool=false
static var _palettes:Dictionary={}
static var _props:Dictionary={}
static var _props_loaded:bool=false

static func enabled(zone:String)->bool:return zone in ZONES
static func palette(zone:String)->Array:
	if not _palettes.has(zone):
		var colors:Array=[]
		for value in COLORS.get(zone,COLORS.base):colors.append(Color(value))
		_palettes[zone]=colors
	return _palettes[zone]

static func texture(zone:String,kind:String)->Texture2D:
	if not _loaded:
		var pixels:Image
		if ResourceLoader.exists("res://assets/world30/surfaces.png"):
			var source:Texture2D=load("res://assets/world30/surfaces.png")
			pixels=source.get_image()
		elif FileAccess.file_exists("res://assets/world30/surfaces.png"):pixels=Image.load_from_file("res://assets/world30/surfaces.png")
		if pixels!=null and not pixels.is_empty():
			_loaded=true
			for row in range(6):
				for column in range(3):
					var start:=Vector2i(roundi(pixels.get_width()*column/3.0),roundi(pixels.get_height()*row/6.0))
					var end:=Vector2i(roundi(pixels.get_width()*(column+1)/3.0),roundi(pixels.get_height()*(row+1)/6.0))
					var tile:Image=pixels.get_region(Rect2i(start,end-start))
					# One material square covers256 world units regardless of source resolution.
					tile.resize(256,256,Image.INTERPOLATE_NEAREST)
					_textures[ZONES[row]+"_"+["ground","floor","roof"][column]]=ImageTexture.create_from_image(tile)
	return _textures.get(zone+"_"+kind)

static func material(c:Node2D,zone:String,kind:String,r:Rect2,fallback:Color,tint:Color=Color.WHITE)->void:
	var tex:Texture2D=texture(zone,kind)
	if tex:c.draw_texture_rect(tex,r,true,tint)
	else:c.draw_rect(r,fallback)

static func prop_texture(index:int)->Texture2D:
	if not _props_loaded:
		var pixels:Image
		if ResourceLoader.exists("res://assets/world30/props.png"):
			var source:Texture2D=load("res://assets/world30/props.png");pixels=source.get_image()
		elif FileAccess.file_exists("res://assets/world30/props.png"):pixels=Image.load_from_file("res://assets/world30/props.png")
		if pixels!=null and not pixels.is_empty():
			_props_loaded=true
			for y in range(4):
				for x in range(4):
					var a:=Vector2i(roundi(pixels.get_width()*x/4.0),roundi(pixels.get_height()*y/4.0))
					var b:=Vector2i(roundi(pixels.get_width()*(x+1)/4.0),roundi(pixels.get_height()*(y+1)/4.0))
					var tile:Image=pixels.get_region(Rect2i(a,b-a));var used:Rect2i=tile.get_used_rect()
					if used.has_area():tile=tile.get_region(used)
					_props[y*4+x]=ImageTexture.create_from_image(tile)
	return _props.get(index)

static func prop(c:Node2D,index:int,r:Rect2,tint:Color=Color.WHITE)->bool:
	var tex:Texture2D=prop_texture(index)
	if not tex:return false
	var scale_value:float=minf(r.size.x/tex.get_width(),r.size.y/tex.get_height())
	var size:Vector2=tex.get_size()*scale_value
	c.draw_texture_rect(tex,Rect2(r.get_center()-size/2,size),false,tint)
	return true

static func ground(c:Node2D,w:Node)->void:
	var p:Array=palette(w.zone_id)
	material(c,w.zone_id,"ground",Rect2(Vector2(128,128),w.world_size-Vector2(256,256)),p[0].lightened(0.18))
	# Broad low-contrast wear marks and drainage channels make the material read at game scale.
	for line in w.road_points:
		if line.size()<3:continue
		c.draw_polyline(line,Color(p[0],0.24),110,false)

static func room(c:Node2D,w:Node,b:Dictionary,show_furniture:bool=true)->void:
	var r:Rect2=b.rect;var p:Array=palette(w.zone_id);var inside:Rect2=r.grow(-12)
	c.draw_rect(Rect2(r.position+Vector2(12,18),r.size),Color(0.025,0.045,0.05,0.48))
	c.draw_rect(r.grow(3),p[0])
	material(c,w.zone_id,"floor",inside,p[1].darkened(0.24),Color(0.86,0.89,0.89))
	# Recessed edges and maintenance channels frame the floor rather than covering its texture.
	c.draw_rect(inside.grow(-3),Color(p[0],0.45),false,5)
	for x in range(int(r.position.x+28),int(r.end.x-20),64):
		c.draw_rect(Rect2(x,r.position.y+20,18,3),Color(p[2],0.18))
	_wall(c,r,p,w.zone_id)
	var profile:String=b.get("profile","")
	var points:Array=[r.position+Vector2(110,85),Vector2(r.end.x-110,r.position.y+85),Vector2(r.position.x+105,r.end.y-78),Vector2(r.end.x-105,r.end.y-78)]
	if show_furniture and not b.has("feature"):
		for i in range(4):
			var type:String="desk"
			if profile in ["medical","farm"]:type="bed" if i<2 else "cabinet"
			elif profile in ["tech","fuel"]:type="server" if i<2 else "console"
			elif profile in ["police","tools"]:type="bench" if i%2==0 else "rack"
			elif profile in ["house","family","relief"]:type="sofa" if i==0 else "desk" if i==1 else "cabinet"
			furniture(c,points[i],type,p,i)
		var center:Vector2=r.get_center()
		if profile in ["tech","medical"]:
			c.draw_rect(Rect2(center-Vector2(38,36),Vector2(76,72)),Color(p[0],0.5))
			c.draw_rect(Rect2(center-Vector2(34,32),Vector2(68,64)),Color(p[4],0.10),false,2)
			c.draw_line(center-Vector2(16,0),center+Vector2(16,0),Color(p[4],0.4),2)
			c.draw_line(center-Vector2(0,16),center+Vector2(0,16),Color(p[4],0.4),2)
		else:
			c.draw_rect(Rect2(center-Vector2(46,30),Vector2(92,60)),Color(p[2],0.09))
	# Stronger interior window light remains translucent and leaves actors readable.
	for y in [r.position.y+56,r.position.y+142]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x+13,y),Vector2(r.position.x+13,y+27),Vector2(r.position.x+83,y+59),Vector2(r.position.x+83,y+20)]),Color(p[4],0.07))

static func _wall(c:Node2D,r:Rect2,p:Array,zone:String="base")->void:
	var walls:Array=[Rect2(r.position,Vector2(r.size.x,12)),Rect2(r.position,Vector2(12,r.size.y)),Rect2(Vector2(r.end.x-12,r.position.y),Vector2(12,r.size.y)),Rect2(Vector2(r.position.x,r.end.y-12),Vector2(r.size.x/2-40,12)),Rect2(Vector2(r.get_center().x+40,r.end.y-12),Vector2(r.size.x/2-40,12))]
	for wall in walls:
		material(c,zone,"roof",wall,p[1],Color(0.8,0.85,0.87));c.draw_rect(Rect2(wall.position,Vector2(wall.size.x,2)),p[2])
	c.draw_rect(Rect2(r.position+Vector2(14,14),Vector2(r.size.x-28,7)),Color(p[0],0.7))
	for x in range(int(r.position.x+24),int(r.end.x-16),48):
		c.draw_rect(Rect2(x,r.position.y+4,3,4),p[0]);c.draw_rect(Rect2(x+1,r.position.y+4,2,1),p[2])
	for y in [r.position.y+54,r.position.y+140]:
		for x in [r.position.x,r.end.x-12]:
			c.draw_rect(Rect2(x,y,12,34),p[0]);c.draw_rect(Rect2(x+3,y+3,6,27),p[4].darkened(0.3));c.draw_rect(Rect2(x+3,y+4,2,24),p[4])
	var door:=Vector2(r.get_center().x,r.end.y)
	c.draw_rect(Rect2(door-Vector2(40,12),Vector2(80,18)),p[0]);c.draw_rect(Rect2(door-Vector2(38,10),Vector2(76,4)),p[2])
	for side in [-1,1]:
		c.draw_rect(Rect2(door+Vector2(side*42-3,-20),Vector2(6,27)),p[1]);c.draw_rect(Rect2(door+Vector2(side*42-2,-18),Vector2(4,13)),p[3])

static func furniture(c:Node2D,at:Vector2,type:String,p:Array,variant:int=0)->void:
	var sprite:int={"desk":8,"bench":8,"console":8,"bed":10,"server":6,"rack":10,"cabinet":7}.get(type,-1)
	if sprite>=0 and prop(c,sprite,Rect2(at-Vector2(42,44),Vector2(84,84))):return
	c.draw_set_transform(at)
	c.draw_rect(Rect2(-30,-17,66,45),Color(0.02,0.04,0.05,0.30))
	match type:
		"desk","bench","console":
			c.draw_rect(Rect2(-34,-24,68,40),p[0]);c.draw_rect(Rect2(-32,-24,64,34),p[1]);c.draw_rect(Rect2(-32,-24,64,3),p[2])
			c.draw_rect(Rect2(-24,-20,31,19),p[0]);c.draw_rect(Rect2(-21,-18,25,13),p[4].darkened(0.45))
			for i in range(3):c.draw_rect(Rect2(-18,-15+i*3,8+i*4,1),p[4])
			c.draw_rect(Rect2(-20,3,28,5),p[2].darkened(0.25));c.draw_rect(Rect2(18,-12,8,14),p[3].darkened(0.25))
			c.draw_rect(Rect2(-8,23,20,16),p[0]);c.draw_rect(Rect2(-8,20,20,12),p[1]);c.draw_rect(Rect2(-8,30,20,5),p[2].darkened(0.4))
			if type=="bench":
				c.draw_line(Vector2(-25,-11),Vector2(-3,-7),p[2],3);c.draw_rect(Rect2(15,-20,11,13),p[3])
		"bed":
			c.draw_rect(Rect2(-25,-38,50,76),p[0]);c.draw_rect(Rect2(-22,-38,44,70),p[2]);c.draw_rect(Rect2(-18,-32,36,17),p[2].lightened(0.2))
			c.draw_rect(Rect2(-20,-10,40,40),p[4].darkened(0.25));c.draw_rect(Rect2(-20,-10,40,4),p[4]);c.draw_rect(Rect2(-16,0,4,25),Color(p[2],0.3))
			c.draw_line(Vector2(36,-36),Vector2(36,25),p[2],3);c.draw_rect(Rect2(29,-29,13,19),p[4]);c.draw_line(Vector2(35,-10),Vector2(22,9),p[1],1)
		"server","rack","cabinet":
			c.draw_rect(Rect2(-29,-31,58,63),p[0]);c.draw_rect(Rect2(-26,-33,52,60),p[1]);c.draw_rect(Rect2(-26,-33,52,4),p[2])
			for row in range(4):
				c.draw_rect(Rect2(-21,-23+row*12,42,8),p[0]);c.draw_rect(Rect2(-18,-21+row*12,24,2),p[2].darkened(0.4));c.draw_rect(Rect2(14,-21+row*12,3,3),p[3] if (row+variant)%2 else p[4])
			if type=="rack":
				for x in [-15,0,15]:c.draw_line(Vector2(x,-18),Vector2(x,20),p[2],4)
		"sofa":
			c.draw_rect(Rect2(-39,-27,78,53),p[0]);c.draw_rect(Rect2(-36,-26,72,45),p[1]);c.draw_rect(Rect2(-30,-14,27,29),p[2].darkened(0.2));c.draw_rect(Rect2(2,-14,27,29),p[2].darkened(0.27));c.draw_rect(Rect2(-36,-26,72,10),p[1].lightened(0.18))
	c.draw_set_transform(Vector2.ZERO)

static func roof(c:Node2D,w:Node,b:Dictionary,alpha:float)->void:
	var r:Rect2=b.rect.grow(8);r.position.y-=12
	var p:Array=palette(w.zone_id)
	c.draw_rect(Rect2(r.position+Vector2(16,23),r.size),Color(0.02,0.04,0.05,0.37*alpha))
	c.draw_rect(r.grow(3),Color(p[0],alpha))
	material(c,w.zone_id,"roof",r,p[1],Color(1,1,1,alpha))
	c.draw_rect(r.grow(-4),Color(p[0],alpha*0.7),false,6)
	c.draw_rect(Rect2(r.position+Vector2(2,2),Vector2(r.size.x-4,4)),Color(p[2],alpha))
	c.draw_rect(Rect2(r.position+Vector2(2,r.size.y-9),Vector2(r.size.x-4,9)),Color(p[0],alpha))
	# Recessed skylight banks, heat exchangers and connected ducts break up the silhouette.
	for index in range(2):
		var at:Vector2=r.position+Vector2(45+index*72,42)
		c.draw_rect(Rect2(at+Vector2(5,8),Vector2(58,80)),Color(p[0],alpha*0.7))
		c.draw_rect(Rect2(at,Vector2(54,76)),Color(p[0],alpha));c.draw_rect(Rect2(at+Vector2(3,3),Vector2(48,70)),Color(p[4].darkened(0.45),alpha))
		for x in range(3):c.draw_line(at+Vector2(8+x*15,5),at+Vector2(8+x*15,71),Color(p[2],alpha*0.65),2)
		for y in range(3):c.draw_line(at+Vector2(4,17+y*21),at+Vector2(49,17+y*21),Color(p[1],alpha),3)
		c.draw_line(at+Vector2(7,8),at+Vector2(21,8),Color(p[4],alpha),2)
	var vent:Vector2=r.position+Vector2(r.size.x-75,60)
	c.draw_rect(Rect2(vent-Vector2(27,28),Vector2(56,60)),Color(p[0],alpha));c.draw_rect(Rect2(vent-Vector2(25,30),Vector2(50,52)),Color(p[1],alpha))
	c.draw_circle(vent-Vector2(0,4),19,Color(p[0],alpha));c.draw_arc(vent-Vector2(0,4),18,0,TAU,16,Color(p[2],alpha),2)
	for i in range(4):c.draw_line(vent-Vector2(0,4),vent-Vector2(0,4)+Vector2.from_angle(i*PI/2+0.4)*15,Color(p[2],alpha),5)
	c.draw_rect(Rect2(vent+Vector2(-10,28),Vector2(20,r.size.y-135)),Color(p[0],alpha));c.draw_rect(Rect2(vent+Vector2(-8,27),Vector2(14,r.size.y-135)),Color(p[1],alpha))
	for x in range(int(r.position.x+22),int(r.end.x-12),42):
		c.draw_rect(Rect2(x,r.end.y-14,3,8),Color(p[2],alpha*0.55))
	var badge:=Rect2(r.position+Vector2(18,r.size.y-43),Vector2(r.size.x-36,27))
	c.draw_rect(badge,Color(p[0],alpha*0.95));c.draw_rect(Rect2(badge.position,Vector2(4,27)),Color(p[3],alpha))
	c.draw_string(w._font,badge.position+Vector2(12,19),b.label,HORIZONTAL_ALIGNMENT_LEFT,badge.size.x-18,14,Color(p[2].lightened(0.16),alpha))
	if w.zone_id in ["heaven","hell"]:
		var center:Vector2=r.get_center()+Vector2(10,28)
		c.draw_arc(center,42,0,TAU,32,Color(p[3],alpha*0.65),3)
		for i in range(4):
			var dir:=Vector2.from_angle(i*PI/2+PI/4);c.draw_line(center+dir*25,center+dir*47,Color(p[3],alpha*0.75),3)

static func static_details(c:Node2D,w:Node)->void:
	var p:Array=palette(w.zone_id)
	for b in w.buildings:
		var r:Rect2=b.rect
		# Light pylons and wall conduits leave the doorway clear.
		for side in [-1,1]:
			var at:=Vector2(r.get_center().x+side*(r.size.x*0.5-28),r.end.y+34)
			c.draw_line(at,at+Vector2(18,14),Color(0,0,0,0.2),5)
			c.draw_rect(Rect2(at-Vector2(4,25),Vector2(8,29)),p[0]);c.draw_rect(Rect2(at-Vector2(9,29),Vector2(18,8)),p[1]);c.draw_rect(Rect2(at-Vector2(7,28),Vector2(14,3)),p[3])
		var at := Vector2(r.end.x+4,r.position.y+27)
		c.draw_line(at,at+Vector2(0,46),p[0],5)
		c.draw_line(at+Vector2(0,46),at+Vector2(16,55),p[0],5)
		c.draw_line(at,at+Vector2(0,46),p[2].darkened(0.3),2)
	# Local ground plants/coral/crystal clusters are seeded by coordinates, never gameplay RNG.
	for shrub in w.shrubs:
		var at:Vector2=shrub.pos
		var variant:int=int(shrub.kind)%4
		if w.zone_id=="dam":
			for i in range(4):c.draw_line(at+Vector2((i-2)*4,3),at+Vector2((i-2)*5,-8-i%3*4),Color("73935d"),2)
		elif w.zone_id=="hell":
			c.draw_circle(at,7,Color("3b2933"));c.draw_line(at,at+Vector2(4,-10-variant*2),p[3].darkened(0.25),3);c.draw_rect(Rect2(at+Vector2(2,-10-variant*2),Vector2(4,4)),p[3])
		elif w.zone_id=="heaven":
			c.draw_rect(Rect2(at-Vector2(6,3),Vector2(14,6)),Color("6e9a91"))
			for i in range(3):c.draw_circle(at+Vector2((i-1)*5,-4-i%2*3),3,Color("ebe4c4"))
		elif w.zone_id=="lab" and variant%2==0:
			c.draw_circle(at,8,Color("4a7069"));c.draw_circle(at-Vector2(2,3),5,Color("81ada1"));c.draw_rect(Rect2(at+Vector2(2,-7),Vector2(3,4)),p[4])

static func ambient(c:Node2D,w:Node,view:Rect2,seconds:float)->void:
	var p:Array=palette(w.zone_id)
	for b in w.buildings:
		var r:Rect2=b.rect
		if not view.intersects(r.grow(80)):continue
		for side in [-1,1]:
			var at:=Vector2(r.get_center().x+side*(r.size.x*0.5-28),r.end.y+10)
			for ring in range(3):c.draw_circle(at,22+ring*12,Color(p[3],0.035-0.008*ring))
		if b.get("profile","") in ["tech","tools","fuel"]:
			var at:=r.position+Vector2(r.size.x-38,-12)
			for i in range(3):
				var phase:float=fmod(seconds*0.25+i*0.33,1.0)
				c.draw_circle(at+Vector2(phase*15,-phase*36),5+phase*8,Color(p[2],(1-phase)*0.08))
	var origin:Vector2=(view.position/256).floor()*256
	for y in range(5):
		for x in range(7):
			var at:Vector2=origin+Vector2(x*256+71,y*256+109)
			var phase:float=seconds*0.5+(x*17+y*11)
			at+=Vector2(sin(phase)*24,-fmod(seconds*12+x*23+y*17,110))
			if not view.has_point(at):continue
			if w.zone_id=="hell":c.draw_rect(Rect2(at,Vector2(2,4)),Color(p[3],0.45))
			elif w.zone_id=="heaven":c.draw_rect(Rect2(at,Vector2(3,2)),Color(p[2],0.5));c.draw_line(at-Vector2(3,0),at+Vector2(5,0),Color(p[3],0.18),1)
			elif w.zone_id=="dam":c.draw_rect(Rect2(at,Vector2(3,2)),Color("bad7a4",0.22))

static func base(c:Node2D,w:Node)->void:
	var r:=Rect2(260,200,1080,760);var p:Array=palette("base")
	material(c,"base","floor",r.grow(-12),p[1].darkened(0.25))
	_wall(c,r,p,"base")
	# Four raised workshop islands remain at the original interactive hub positions.
	for area in [Rect2(300,298,260,212),Rect2(1010,290,280,220),Rect2(300,620,260,210),Rect2(1035,620,255,200)]:
		c.draw_rect(area,Color(p[0],0.62));c.draw_rect(area.grow(-5),Color(p[2],0.27),false,2)
	for pair in [[650,6],[800,10],[950,6]]:
		var at:=Vector2(pair[0],282)
		if not prop(c,pair[1],Rect2(at-Vector2(49,42),Vector2(98,84))):furniture(c,at,"server",p)
		c.draw_line(at+Vector2(0,40),at+Vector2(0,53),p[0],5);c.draw_line(at+Vector2(0,53),Vector2(800,335),p[0],5)
		c.draw_rect(Rect2(at+Vector2(-23,43),Vector2(46,3)),Color(p[3],0.65))
	furniture(c,Vector2(665,405),"console",p);furniture(c,Vector2(938,405),"console",p)
	for at in [Vector2(332,560),Vector2(1268,560)]:furniture(c,at,"cabinet",p)
	for y in [530,590,650,710,770,890]:
		c.draw_rect(Rect2(783,y,5,24),p[3].darkened(0.15));c.draw_rect(Rect2(812,y,5,24),p[3].darkened(0.15))
	for x in [330,550,1025,1210]:
		c.draw_rect(Rect2(x,226,110,11),p[0]);c.draw_rect(Rect2(x+4,228,102,5),p[3]);c.draw_rect(Rect2(x+4,239,102,20),Color(p[3],0.06))
	for y in range(258,930,24):
		c.draw_rect(Rect2(280,y,8,12),p[1]);c.draw_rect(Rect2(1312,y,8,12),p[1])
	c.draw_rect(Rect2(685,363,232,70),p[0]);c.draw_rect(Rect2(687,365,228,2),p[3])
	c.draw_string(w._font,Vector2(713,398),"信标避难所",HORIZONTAL_ALIGNMENT_LEFT,220,24,p[2].lightened(0.16))
	c.draw_string(w._font,Vector2(715,418),"AFTERTIDE / OPERATIONS",HORIZONTAL_ALIGNMENT_LEFT,220,10,p[4])
	for label in [[Vector2(350,287),"01  仓储"],[Vector2(1070,280),"02  工坊"],[Vector2(350,603),"03  休息"],[Vector2(1080,603),"04  交易"]]:c.draw_string(w._font,label[0],label[1],HORIZONTAL_ALIGNMENT_LEFT,180,15,p[2])

static func launch(c:Node2D,p:Vector2,colors:Array)->void:
	# A service-ready launch vehicle: segmented metal, recessed optics and exposed pipework.
	c.draw_rect(Rect2(p+Vector2(-21,-93),Vector2(50,151)),Color("172b35",0.65))
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-19,-87),p+Vector2(-12,-115),p+Vector2(0,-133),p+Vector2(14,-110),p+Vector2(21,-87)]),Color("607787"))
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-17,-88),p+Vector2(0,-128),p+Vector2(4,-88)]),Color("c6d1d4"))
	c.draw_line(p+Vector2(-1,-126),p+Vector2(-11,-101),Color("f0e9d0"),2)
	c.draw_rect(Rect2(p+Vector2(-19,-87),Vector2(40,129)),Color("3d5666"))
	c.draw_rect(Rect2(p+Vector2(-16,-86),Vector2(29,127)),Color("91a6b1"))
	c.draw_rect(Rect2(p+Vector2(-12,-86),Vector2(9,127)),Color("d0d9d7"))
	c.draw_rect(Rect2(p+Vector2(12,-86),Vector2(6,127)),Color("607d8e"))
	for y in [-84,-51,-18,17,39]:
		c.draw_rect(Rect2(p+Vector2(-20,y),Vector2(42,5)),Color("2c4554"));c.draw_rect(Rect2(p+Vector2(-17,y),Vector2(30,2)),Color("bec9c7"))
		for x in [-14,12]:c.draw_rect(Rect2(p+Vector2(x,y+3),Vector2(2,2)),Color("e9dcb8"))
	c.draw_rect(Rect2(p+Vector2(-7,-71),Vector2(14,14)),Color("1c333d"));c.draw_rect(Rect2(p+Vector2(-5,-69),Vector2(10,8)),Color("65b6c8"));c.draw_rect(Rect2(p+Vector2(-4,-68),Vector2(7,2)),Color("c0edeb"))
	for side in [-1,1]:
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(side*18,-5),p+Vector2(side*45,36),p+Vector2(side*47,52),p+Vector2(side*19,39)]),Color("3e5c6e"))
		c.draw_line(p+Vector2(side*20,-2),p+Vector2(side*45,43),Color("aabfc6"),3)
		c.draw_line(p+Vector2(side*31,23),p+Vector2(side*38,35),colors[3],3)
		c.draw_line(p+Vector2(side*22,-39),p+Vector2(side*59,-39),Color("283e48"),7)
		c.draw_line(p+Vector2(side*59,-39),p+Vector2(side*59,65),Color("536a74"),6)
		c.draw_line(p+Vector2(side*59,65),p+Vector2(side*85,65),Color("7f969b"),4)
	for x in [-13,0,13]:
		c.draw_rect(Rect2(p+Vector2(x-5,42),Vector2(10,15)),Color("233846"));c.draw_rect(Rect2(p+Vector2(x-6,53),Vector2(12,5)),Color("9caeaf"));c.draw_rect(Rect2(p+Vector2(x-3,48),Vector2(6,6)),Color("bb814e"))
	c.draw_rect(Rect2(p+Vector2(-13,-6),Vector2(17,12)),Color("d2bc8f"));c.draw_rect(Rect2(p+Vector2(-10,-3),Vector2(11,2)),Color("486172"))
