extends RefCounted
## Floor plans, in the same world coordinates as the boss tells. Everything painted
## here is flush with the floor; all blocking fixtures come from ForgeRooms.COVER.

# Cut measured along each corner (NW, NE, SE, SW), then the four outward
# extensions (W, N, E, S). Even the widest bevel fits the old 80-unit cut.
const PLANS := {
	"dam_forge_5":[Vector4(18,18,72,72),Vector4(16,0,16,0)],
	"dam_forge_10":[Vector4(66,66,28,28),Vector4(0,15,0,18)],
	"lab_forge_5":[Vector4(80,80,64,64),Vector4(22,0,22,0)],
	"lab_forge_10":[Vector4(24,74,24,74),Vector4(0,0,18,12)],
	"harbor_forge_5":[Vector4(80,24,80,24),Vector4(18,12,0,0)],
	"harbor_forge_10":[Vector4(16,16,16,16),Vector4(25,0,25,0)],
	"hell_forge_5":[Vector4(70,22,22,70),Vector4(21,0,0,10)],
	"hell_forge_10":[Vector4(75,75,75,75),Vector4(0,12,0,20)],
	"heaven_forge_5":[Vector4(26,70,70,26),Vector4(0,0,22,0)],
	"heaven_forge_10":[Vector4(80,80,80,80),Vector4(12,14,12,14)]
}

# The paired intakes, chain hoist, furnaces and mirror bank belong to the far
# wall. Their silhouettes stay behind the fighting floor and cast warnings.
const MOUNTS := {
	"dam_forge_5":[Rect2(645,44,330,170)],
	"dam_forge_10":[Rect2(283,76,190,129),Rect2(1192,76,190,129)],
	"lab_forge_5":[Rect2(235,54,207,158),Rect2(1198,54,207,158)],
	"lab_forge_10":[Rect2(566,71,229,139),Rect2(844,71,229,139)],
	"harbor_forge_5":[Rect2(587,40,400,172)],
	"harbor_forge_10":[Rect2(262,67,230,144),Rect2(1100,67,230,144)],
	"hell_forge_5":[Rect2(386,42,308,174)],
	"hell_forge_10":[Rect2(389,51,270,165),Rect2(981,51,270,165)],
	"heaven_forge_5":[Rect2(251,63,176,144),Rect2(1196,63,176,144)],
	"heaven_forge_10":[Rect2(671,15,298,200)]
}

static func wall_mounts(room:String) -> Array:
	return MOUNTS[room]

static func outline(base:Rect2,room:String,margin:float) -> PackedVector2Array:
	var plan:Array=PLANS[room]
	var sides:Vector4=plan[1]
	var bounds:=base.grow_individual(sides.x,sides.y,sides.z,sides.w).grow(-margin)
	var a:=bounds.position
	var b:=bounds.end
	var cut:Vector4=(plan[0]+Vector4.ONE*(sqrt(2.0)-2.0)*margin).max(Vector4.ONE)
	return PackedVector2Array([
		Vector2(a.x+cut.x,a.y),Vector2(b.x-cut.y,a.y),Vector2(b.x,a.y+cut.y),
		Vector2(b.x,b.y-cut.z),Vector2(b.x-cut.z,b.y),Vector2(a.x+cut.w,b.y),
		Vector2(a.x,b.y-cut.w),Vector2(a.x,a.y+cut.x)
	])

static func contains(base:Rect2,room:String,p:Vector2,radius:float) -> bool:
	var plan:Array=PLANS[room]
	var sides:Vector4=plan[1]
	var bounds:=base.grow_individual(sides.x,sides.y,sides.z,sides.w).grow(-radius)
	if not bounds.has_point(p):return false
	var from_min:=p-bounds.position
	var from_max:=bounds.end-p
	var cut:Vector4=plan[0]+Vector4.ONE*(sqrt(2.0)-2.0)*radius
	return from_min.x+from_min.y>=cut.x and from_max.x+from_min.y>=cut.y and from_max.x+from_max.y>=cut.z and from_min.x+from_max.y>=cut.w

static func paint(c:CanvasItem,room:String,tint:Color,controls:Array,plate:Texture2D) -> void:
	var ink:=Color("142027",.79)
	var edge:=Color(tint.lerp(Color("dfcdad"),.25),.64)
	# The raised wall is outside the walking floor. Its sill connects the large
	# fixtures to an actual room, without putting props in the dodge lanes.
	c.draw_rect(Rect2(253,132,1134,43),Color("242d30"))
	for x in range(256,1380,76):
		c.draw_rect(Rect2(x,137,68,31),Color("182327"))
		c.draw_line(Vector2(x,137),Vector2(x+67,137),Color(edge,.35),2)
		c.draw_line(Vector2(x+7,161),Vector2(x+27,142),Color(edge,.21),3)
	match room:
		"dam_forge_5":
			# Grated culverts run across the hall behind the service pillars.
			for x:int in [233,1328]:
				_inlay(c,Rect2(x,231,73,757),plate,Color("75908a"))
			for y:int in [350,600,850]:
				c.draw_rect(Rect2(220,y-6,1190,43),Color("0c171b",.72))
				_grate(c,Rect2(220,y,1190,31),ink,edge)
			for x:int in [269,1350]:
				for i in 13:
					var tick:=38 if i%3==0 else 14
					c.draw_line(Vector2(x,354+46*i),Vector2(x+tick,354+46*i),edge,3)
		"dam_forge_10":
			# Broad zinc maintenance decks span a flooded sump. Its channels are
			# covered by flush metal mesh so the whole deck remains traversable.
			c.draw_rect(Rect2(200,225,1243,797),Color("1d424b",.80))
			for gap in 3:
				var gx:=int(498+327*gap)
				_grate(c,Rect2(gx-22,241,44,761),Color("143238"),Color("76928b",.65))
			for lane in 4:
				var x:=335.0+lane*327
				_inlay(c,Rect2(x-134,247,268,747),plate,Color("8f9d91") if lane%2==0 else Color("758980"))
				c.draw_rect(Rect2(x-103,272,206,682),Color("213638",.65))
				c.draw_line(Vector2(x-130,256),Vector2(x-130,982),edge,3)
				c.draw_line(Vector2(x+130,256),Vector2(x+130,982),edge,3)
				for n in 6:
					var y:=316+n*122
					c.draw_line(Vector2(x-130,y),Vector2(x-111,y),edge,3)
					c.draw_line(Vector2(x+111,y),Vector2(x+130,y),edge,3)
				# The number of brass inlays identifies the platform through the water.
				for n in range(lane+1):
					var mark:=Vector2(x+(n-lane*.5)*12,928)
					c.draw_line(mark,mark+Vector2(0,24),edge,5)
		"lab_forge_5":
			for x:int in [338,1302]:
				var nozzle:=Vector2(x,404)
				var dir:float=1.0 if x==338 else -1.0
				var bed:=PackedVector2Array([nozzle+Vector2(-59*dir,-109),nozzle+Vector2(44*dir,-95),nozzle+Vector2(216*dir,22),nozzle+Vector2(251*dir,101),nozzle+Vector2(191*dir,136),nozzle+Vector2(-64*dir,42)])
				c.draw_colored_polygon(bed,Color("1c3138",.64))
				bed.append(bed[0])
				c.draw_polyline(bed,Color(edge,.68),4,true)
				_duct(c,PackedVector2Array([Vector2(x,200),nozzle]),ink,edge)
				_fan(c,nozzle,62,ink,edge)
				for n in 6:
					var lip:=nozzle+Vector2((80+19*n)*dir,12+n*8)
					c.draw_line(lip+Vector2(15*dir,-17),lip+Vector2(-18*dir,24),Color(edge,.65),6,true)
				var direction:=1 if x==338 else -1
				for n in 3:
					var point:=nozzle+Vector2(direction*(96+36*n),40+24*n)
					c.draw_polyline(PackedVector2Array([point+Vector2(-direction*9,-13),point,point+Vector2(-direction*17,2)]),edge,3,true)
		"lab_forge_10":
			for i in 2:
				var direction:float=-1 if i==0 else 1
				var bed_pos:=Vector2(820+direction*279,567)
				var lung:=_ellipse(bed_pos,Vector2(137,249),48)
				c.draw_colored_polygon(lung,Color("243b44",.63))
				lung.append(lung[0])
				c.draw_polyline(lung,Color(edge,.68),6,true)
				var feed:=Vector2(820+direction*135,214)
				var pump:Vector2=controls[i]
				var main_pipe:=PackedVector2Array([feed,feed+Vector2(84*direction,110),Vector2(pump.x,422),pump])
				_duct(c,main_pipe,ink,edge)
				for n in 5:
					var y:=424+n*64
					var start:=Vector2(pump.x,y)
					var fin:=start+Vector2(direction*(124+50*sin((n+1)*PI/6)),4-n*6)
					_duct(c,PackedVector2Array([start,fin,fin+Vector2(20*direction,-24)]),ink,Color(edge,.31))
		"harbor_forge_5":
			# An inset rectangular cargo hatch with chainways from the hoist.
			var hatch:=Rect2(508,385,624,426)
			_inlay(c,hatch,plate,Color("787972"))
			c.draw_rect(hatch.grow(-17),Color("203441",.58))
			c.draw_rect(hatch,ink,false,14)
			c.draw_rect(hatch.grow(-9),edge,false,2)
			for j in range(1,6):
				var x:=hatch.position.x+j*104
				c.draw_line(Vector2(x,399),Vector2(x,797),ink,3)
			# Hatch stiffeners and brass outer guide. This is a sealed deck hatch:
			# the load can drop anywhere across its flush panels.
			for sy in [435,719]:
				for k in 3:
					var p:=Vector2(539+k*198,sy)
					c.draw_line(p,p+Vector2(166,60),Color(edge,.48),5,true)
					c.draw_line(p+Vector2(0,60),p+Vector2(166,0),Color(edge,.48),5,true)
			for x in [530,1110]:
				_duct(c,PackedVector2Array([Vector2(790,208),Vector2(x,322),Vector2(x,394)]),ink,edge)
				for y in [415,781]:_mooring_plate(c,Vector2(x,y),ink,edge)
		"harbor_forge_10":
			for x in [391,674,977,1237]:
				_inlay(c,Rect2(x-45,207,90,818),plate,Color("a0a998"))
				for off in [-38,38]:
					c.draw_line(Vector2(x+off,212),Vector2(x+off,1022),Color("9c8767"),5)
				_grate(c,Rect2(x-16,221,32,805),ink,edge)
				for y in [286,968]:
					var insulator:=Vector2(x,y)
					c.draw_circle(insulator,10,ink)
					c.draw_circle(insulator,6,edge)
		"hell_forge_5":
			# The two strike surfaces are the two live cold-anvil controls.
			for p:Vector2 in controls:
				var quench:=_ellipse(p+Vector2(0,2),Vector2(120,84),40)
				c.draw_colored_polygon(quench,Color("203c46",.72))
				quench.append(quench[0])
				c.draw_polyline(quench,Color("909e94",.68),7,true)
				for a in [0.0,PI]:
					var side:=Vector2.from_angle(a).x
					_grate(c,Rect2(p+Vector2(86*side-13,-29),Vector2(26,58)),ink,Color("81a39e",.7))
				var base:=PackedVector2Array([p+Vector2(-79,-25),p+Vector2(-31,-45),p+Vector2(57,-45),p+Vector2(69,-21),p+Vector2(53,34),p+Vector2(-47,34)])
				c.draw_colored_polygon(base,Color("273239",.63))
				base.append(base[0])
				c.draw_polyline(base,Color("b4c2ba",.56),3,true)
				for k in 5:
					c.draw_line(p+Vector2(-37+k*16,24),p+Vector2(-33+k*16,12),edge,3)
				_duct(c,PackedVector2Array([p+Vector2(0,38),p+Vector2(0,142),p+Vector2(82,224)]),ink,Color("819b9f",.42))
		"hell_forge_10":
			for i in 2:
				var p:Vector2=controls[i]
				var x:=524 if i==0 else 1116
				var target_x:=722 if i==0 else 918
				var trough:=_ellipse(Vector2(x,316),Vector2(91,82),40)
				c.draw_colored_polygon(trough,Color("381d19",.84))
				trough.append(trough[0])
				c.draw_polyline(trough,Color("a97650"),7,true)
				for n in 8:
					var vent:=Vector2(x-52+15*n,270)
					c.draw_line(vent,vent+Vector2(0,91),Color("a25536",.75),6)
				var feed:=PackedVector2Array([Vector2(x,369),Vector2(x,413),p,Vector2(target_x,793),Vector2(target_x,938)])
				c.draw_polyline(feed,Color("211b1e",.88),48,true)
				c.draw_polyline(feed,Color("966b48",.64),34,true)
				c.draw_polyline(feed,ink,24,true)
				c.draw_polyline(feed,Color("ad5b37",.54),13,true)
				c.draw_polyline(feed,Color("cd8e54",.50),3,true)
				_grate(c,Rect2(target_x-52,938,104,36),ink,edge)
		"heaven_forge_5":
			# Two dim banks of prisms flank the moving shadow wall's brass runner.
			# The shallow horizontal engraving echoes the orientation of the scan.
			for y in [340,560,780]:
				for j in 5:
					var x:=305+j*208
					var pane:=PackedVector2Array([Vector2(x+39,y),Vector2(x+190,y),Vector2(x+146,y+90),Vector2(x,y+90)])
					c.draw_colored_polygon(pane,Color("283947",.45))
					c.draw_line(pane[0],pane[1],Color(edge,.61),3,true)
					c.draw_line(pane[0],pane[3],Color(edge,.31),2,true)
			for side in [-1,1]:
				var x:int=820+side*528
				for j in 6:
					var y:=344+j*108
					var lens:=Vector2(x,y)
					c.draw_line(lens,Vector2(x-side*136,y),Color(edge,.33),2)
					c.draw_colored_polygon(PackedVector2Array([lens+Vector2(-19,0),lens+Vector2(0,-11),lens+Vector2(19,0),lens+Vector2(0,11)]),ink)
					c.draw_circle(lens,5,edge)
			var guide:=PackedVector2Array([controls[0]-Vector2(50,0),controls[1]+Vector2(50,0)])
			_duct(c,guide,ink,Color(edge,.53))
		"heaven_forge_10":
			var pole:=Vector2(820,624)
			c.draw_circle(pole,339,Color("172538",.88),true,-1,true)
			for j in 16:
				var radial:=Vector2.from_angle(j*TAU/16.0)
				c.draw_line(pole+radial*210,pole+radial*308,Color("626d81",.48),2,true)
			c.draw_circle(pole,200,Color("30374d",.62),true,-1,true)
			for radius:int in [205,312,337]:
				c.draw_arc(pole,radius,0,TAU,96,Color("342f40",.7),5,true)
				c.draw_arc(pole,radius-3,0,TAU,96,edge,2,true)
			for j in 48:
				var radial:=Vector2.from_angle(j*TAU/48.0)
				c.draw_line(pole+radial*336,pole+radial*(311 if j%4==0 else 326),edge,3 if j%4==0 else 1.5,true)
			var chart:=PackedVector2Array([pole+Vector2(-244,52),pole+Vector2(-85,-124),pole+Vector2(23,-38),pole+Vector2(118,-129),pole+Vector2(225,-38),pole+Vector2(144,101),pole+Vector2(68,139)])
			c.draw_polyline(chart,Color(edge,.60),3,true)
			for star:Vector2 in chart:
				c.draw_circle(star,9,ink)
				c.draw_circle(star,5,edge)

static func _inlay(c:CanvasItem,bounds:Rect2,texture:Texture2D,shade:Color) -> void:
	var polygon:=PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])
	var uvs:=PackedVector2Array()
	for p:Vector2 in polygon:uvs.append(p/146.0)
	c.draw_polygon(polygon,PackedColorArray([shade]),uvs,texture)

static func _ellipse(center:Vector2,radii:Vector2,steps:int) -> PackedVector2Array:
	var pts:=PackedVector2Array()
	for i in steps:
		pts.append(center+Vector2.from_angle(TAU*i/steps)*radii)
	return pts

static func _grate(c:CanvasItem,r:Rect2,ink:Color,edge:Color) -> void:
	c.draw_rect(r,ink)
	c.draw_rect(r,edge,false,2)
	if r.size.x>r.size.y:
		for x in range(int(r.position.x)+8,int(r.end.x)-3,12):
			c.draw_line(Vector2(x,r.position.y+3),Vector2(x,r.end.y-3),edge,3)
	else:
		for y in range(int(r.position.y)+8,int(r.end.y)-3,17):
			c.draw_line(Vector2(r.position.x+3,y),Vector2(r.end.x-3,y),edge,3)

static func _duct(c:CanvasItem,route:PackedVector2Array,ink:Color,edge:Color) -> void:
	c.draw_polyline(route,ink,15,true)
	c.draw_polyline(route,edge,7,true)
	c.draw_polyline(route,ink,2,true)

static func _mooring_plate(c:CanvasItem,p:Vector2,ink:Color,edge:Color) -> void:
	c.draw_rect(Rect2(p-Vector2(20,13),Vector2(40,26)),ink)
	c.draw_arc(p,9,0,TAU,20,edge,3,true)

static func _fan(c:CanvasItem,p:Vector2,r:float,ink:Color,edge:Color) -> void:
	c.draw_circle(p,r,ink)
	c.draw_arc(p,r,0,TAU,48,edge,4,true)
	for j in 8:
		var arm:=Vector2.from_angle(j*TAU/8)
		var blade:=PackedVector2Array([p+arm*12,p+arm*(r-8),p+arm.rotated(.32)*(r-10),p+arm.rotated(.6)*18])
		c.draw_colored_polygon(blade,edge)
	c.draw_circle(p,10,ink)
