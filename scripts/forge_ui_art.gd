extends RefCounted
## Regional industrial fixtures, drawn at the same scale as field containers.
const PALETTE := {
	"dam": Color("76a79b"), "lab": Color("b4cac1"), "harbor": Color("bf8759"),
	"hell": Color("b85c47"), "heaven": Color("bfaa82")
}
const SURFACES := {
	"dam": preload("res://assets/world_lighthouse/atlas/dam_roof.webp"),
	"lab": preload("res://assets/world_lighthouse/atlas/lab_grate.webp"),
	"harbor": preload("res://assets/world_lighthouse/atlas/cargo_red.webp"),
	"hell": preload("res://assets/world_lighthouse/atlas/hell_roof.webp"),
	"heaven": preload("res://assets/world_lighthouse/atlas/heaven_ground.webp")
}
const DARK := Color("242d30")
const BRASS := Color("b49a68")
const WORN := Color("c7bfa6")

static func stroke(c: CanvasItem, p: Vector2, offsets: Array, color: Color, width := 2.0) -> void:
	var points := PackedVector2Array()
	for v: Vector2 in offsets: points.append(p + v)
	c.draw_polyline(points, color, width, true)

static func draw_fixture(c: CanvasItem, p: Vector2, zone: String, role: String, active: bool) -> void:
	var tint: Color = PALETTE.get(zone, WORN)
	var lamp := Color("f3cf80") if active else Color("57656a")
	if role == "clue":
		c.draw_style_box(_shadow(),Rect2(p+Vector2(-11,-4),Vector2(28,17)))
		var sheet:=PackedVector2Array([p+Vector2(-12,-9),p+Vector2(9,-12),p+Vector2(14,6),p+Vector2(-8,10)])
		c.draw_colored_polygon(sheet,Color("cfc3a2"))
		stroke(c,p,[Vector2(-8,-5),Vector2(6,-7)],DARK,1)
		stroke(c,p,[Vector2(-8,-2),Vector2(2,-4)],DARK,1)
		stroke(c,p,[Vector2(-5,3),Vector2(7,1)],DARK,1)
		c.draw_rect(Rect2(p+Vector2(-15,-10),Vector2(5,14)),tint)
		c.draw_arc(p+Vector2(6,3),3,0,TAU,12,Color("914b3f"),1,true)
		return
	var hatch := role in ["door","return"]
	var half := Vector2(34,24) if hatch else Vector2(19,19)
	var back := Rect2(p-half, half*2)
	c.draw_style_box(_shadow(), Rect2(back.position+Vector2(4,8),back.size))
	c.draw_rect(back.grow(2), DARK)
	c.draw_texture_rect_region(SURFACES.get(zone,SURFACES.dam), back, Rect2(12,8,96,72),tint.lightened(.12))
	c.draw_rect(back, Color(DARK,.32))
	c.draw_line(back.position,back.position+Vector2(back.size.x,0),WORN.darkened(.16),2,true)
	c.draw_rect(Rect2(back.position+Vector2(0,back.size.y-4),Vector2(back.size.x,6)),DARK)
	for x in [-1,1]:
		for y in [-1,1]:
			var rivet := p+Vector2(x*(half.x-3),y*(half.y-4))
			c.draw_circle(rivet,2,DARK)
			c.draw_line(rivet-Vector2(1,1),rivet+Vector2(.8,-.5),WORN,1)
	if hatch:
		# Treadplate and hinge shadows give the access point a physical threshold.
		for i in range(-23,24,8):
			c.draw_line(p+Vector2(i,17),p+Vector2(i+4,13),WORN.darkened(.42),1.5)
		for x in [-17,17]:
			c.draw_rect(Rect2(p+Vector2(x-5,-26),Vector2(11,5)),DARK)
			c.draw_line(p+Vector2(x-3,-25),p+Vector2(x+3,-25),WORN,1)
		stroke(c,p,[Vector2(-25,9),Vector2(-25,-14),Vector2(-14,-19),Vector2(17,-19),Vector2(25,-12),Vector2(25,9)],DARK,3)
	if role == "return":
		stroke(c,p,[Vector2(-11,4),Vector2(-2,-6),Vector2(7,4)],lamp,3)
	elif role == "terminal":
		c.draw_rect(Rect2(p+Vector2(-12,-12),Vector2(24,11)),DARK)
		for x in [-8,-3,2,7]:
			c.draw_line(p+Vector2(x,-8),p+Vector2(x+2,-8),lamp,2)
		for x in [-6,0,6]:
			for y in [3,9]:
				c.draw_rect(Rect2(p+Vector2(x-2,y-2),Vector2(4,3)),WORN)
	elif role=="switch" or role=="weak_control":
		var latch := p+Vector2(6,-8) if active else p+Vector2(-7,-3)
		c.draw_arc(p+Vector2(0,3),8,0,TAU,18,DARK,3,true)
		c.draw_line(p+Vector2(0,3),latch,DARK,5,true)
		c.draw_line(latch-Vector2(5,1),latch+Vector2(5,1),lamp,4,true)
	else:
		draw_machine_face(c,p,zone,lamp)
		if role=="defense":
			for x in [-8,0,8]:
				c.draw_line(p+Vector2(x-1,14),p+Vector2(x+1,12),lamp,2)
	var tell := back.position+Vector2(7,6)
	c.draw_rect(Rect2(tell,Vector2(4,7)),DARK)
	c.draw_line(tell+Vector2(2,2),tell+Vector2(2,5),lamp,2)

static var shadow_style: StyleBoxFlat

static func _shadow() -> StyleBoxFlat:
	if shadow_style == null:
		shadow_style=StyleBoxFlat.new()
		shadow_style.bg_color=Color("10191a88")
		shadow_style.set_corner_radius_all(5)
	return shadow_style

static func draw_machine_face(c: CanvasItem,p: Vector2,zone:String,lamp:Color) -> void:
	match zone:
		"dam":
			c.draw_arc(p,10,0,TAU,20,DARK,5,true)
			c.draw_arc(p-Vector2(0,1),10,0,TAU,20,BRASS,2,true)
			for i in 3:
				c.draw_line(p,p+Vector2.from_angle(i*TAU/3-.6)*9,BRASS,2,true)
			c.draw_circle(p,3,DARK)
		"lab":
			for x in [-6,2,9]:
				c.draw_rect(Rect2(p+Vector2(x-2,-10),Vector2(5,17)),DARK)
				c.draw_line(p+Vector2(x,-4),p+Vector2(x,4),Color("b4d8c8"),2,true)
			c.draw_line(p+Vector2(-11,9),p+Vector2(11,9),BRASS,3)
		"harbor":
			c.draw_line(p-Vector2(7,11),p-Vector2(7,1),WORN,3)
			c.draw_arc(p+Vector2(-3,1),5,-.2,PI,18,BRASS,3,true)
			for x in [4,8,12]:
				c.draw_line(p+Vector2(x,-8),p+Vector2(x,9),DARK,3)
		"hell":
			for x in [-8,0,8]:
				stroke(c,p,[Vector2(x-2,8),Vector2(x+2,0),Vector2(x-1,-8)],DARK,4)
				stroke(c,p,[Vector2(x-1,7),Vector2(x+2,0),Vector2(x,-7)],lamp,1.5)
		"heaven":
			stroke(c,p,[Vector2(0,-12),Vector2(12,5),Vector2(0,11),Vector2(-12,5),Vector2(0,-12)],BRASS,2)
			stroke(c,p,[Vector2(-12,5),Vector2(0,3),Vector2(12,5)],WORN,1)
			c.draw_line(p-Vector2(0,11),p+Vector2(0,10),lamp,1.5)

## Chapter exhibit. Survey coordinates come from the same authored layout as the field.
class SurveyInset extends Control:
	const Layout:=preload("res://scripts/raid_atlas_layout.gd")
	const Rooms:=preload("res://scripts/forge_rooms.gd")
	var district: String
	var chapter_info: Dictionary

	func _draw() -> void:
		if not Layout.REGIONS.has(district) or chapter_info.is_empty():return
		var region:Dictionary=Layout.REGIONS[district]
		var extent:Vector2=RaidCatalog.maps()[district].size
		var font:=get_theme_default_font()
		var ink:=Color("51625e")
		var plate:=Rect2(Vector2(6,9),size-Vector2(12,18))
		draw_rect(plate, Color("d5c9a9"))
		draw_rect(plate,Color("a99c78"),false,1)
		var target:Vector2=chapter_info.point
		var room: String=Rooms.room_id(district,int(chapter_info.chapter))
		if chapter_info.kind=="gun" and str(chapter_info.target).is_empty():room=Rooms.room_id(district,5)
		var building: String=str(Rooms.ROOMS[room][2]) if not room.is_empty() else ""
		for site:Array in region.sites:
			if building==site[0]:target=site[2];break
		if target==Vector2.ZERO:
			for guardian:Array in region.guardians:
				if str(guardian[1])==chapter_info.get("target",""):target=guardian[0];break
		if target==Vector2.ZERO:target=extent*.5
		var factor:=minf((plate.size.x-18)/2100.0,(plate.size.y-30)/1200.0)
		if factor<=0:return
		var origin:=plate.get_center()-target*factor+Vector2(0,8)
		var terrain:=plate.grow(-4).grow_side(SIDE_TOP,-19)
		var grid:=Color("b5aa8f")
		for x in range(int(terrain.position.x)+5,int(terrain.end.x),24):
			draw_line(Vector2(x,terrain.position.y),Vector2(x,terrain.end.y),Color(grid,.35))
		for y in range(int(terrain.position.y)+8,int(terrain.end.y),24):
			draw_line(Vector2(terrain.position.x,y),Vector2(terrain.end.x,y),Color(grid,.35))
		for water:Rect2 in region.water:
			var pool:=Rect2(origin+water.position*factor,water.size*factor).intersection(terrain)
			if pool.has_area():draw_rect(pool,Color("9fb5a9"))
		for road:PackedVector2Array in region.roads:
			for i in range(1,road.size()):
				var line:=PackedVector2Array([origin+road[i-1]*factor,origin+road[i]*factor])
				var border:=PackedVector2Array([terrain.position,Vector2(terrain.end.x,terrain.position.y),terrain.end,Vector2(terrain.position.x,terrain.end.y)])
				for segment in Geometry2D.intersect_polyline_with_polygon(line,border):
					draw_polyline(segment,Color("9b9178"),2,true)
		var closest:Dictionary={}
		for site:Array in region.sites:
			var at:Vector2=origin+Vector2(site[2])*factor
			var wh:Vector2=Vector2(site[3])*factor
			var footprint:=Rect2(at-wh*.5,wh).intersection(terrain)
			if not footprint.has_area():continue
			draw_rect(footprint,Color("9caa99"))
			draw_rect(footprint,ink,false,1)
			var left:=at.x+7
			var line_y:=at.y+14
			if terrain.has_point(at) and absf(at.y-(plate.get_center().y+8))>23 and terrain.end.x-left>58 and terrain.end.y-line_y>3:
				draw_string(font,Vector2(left,line_y),str(site[1]),HORIZONTAL_ALIGNMENT_LEFT,int(terrain.end.x-left),11,ink)
			if closest.is_empty() or Vector2(site[2]).distance_squared_to(target)<float(closest.distance):
				closest={"name":site[1],"distance":Vector2(site[2]).distance_squared_to(target)}
		var pin:=origin+target*factor
		var red:=Color("98432e")
		draw_arc(pin,8,0,TAU,24,red,2,true)
		draw_circle(pin,2.5,red,true,-1,true)
		draw_line(pin+Vector2(6,-6),pin+Vector2(15,-15),red,1.5)
		if not closest.is_empty():
			var label:=str(closest.name)
			var label_start:=pin+Vector2(15,-17)
			var width:=minf(terrain.end.x-label_start.x,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+6)
			draw_rect(Rect2(label_start-Vector2(1,12),Vector2(width+2,15)),Color("e7dabc"))
			draw_string(font,label_start,label,HORIZONTAL_ALIGNMENT_LEFT,int(width),12,red)
		draw_string(font,plate.position+Vector2(11,17),"地表入口" if not building.is_empty() else "行动位置",HORIZONTAL_ALIGNMENT_LEFT,-1,13,ink)
		draw_string(font,Vector2(plate.end.x-31,plate.position.y+17),"N↑",HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
