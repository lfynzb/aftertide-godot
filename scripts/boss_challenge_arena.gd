extends Node2D

const Materials = preload("res://scripts/world_art30.gd")
const THEMES := {
	"dam": [Color("293a43"),Color("6daebb"),Color("345360"),6],
	"lab": [Color("27353e"),Color("80bcd1"),Color("3a4e60"),8],
	"harbor": [Color("393237"),Color("c5a366"),Color("61423b"),5],
	"hell": [Color("392725"),Color("d38657"),Color("642f27"),13],
	"heaven": [Color("3e4145"),Color("d6bc82"),Color("5e6268"),15],
}
const COURTS := {
	"dam":preload("res://assets/ui/harbor_atlas/floor_dam.webp"),
	"lab":preload("res://assets/ui/harbor_atlas/floor_lab.webp"),
	"harbor":preload("res://assets/ui/harbor_atlas/floor_harbor.webp"),
	"hell":preload("res://assets/ui/harbor_atlas/floor_hell.webp"),
	"heaven":preload("res://assets/ui/harbor_atlas/floor_heaven.webp"),
}
const COVER := {
	"dam": [Rect2(-313,-126,88,44),Rect2(219,15,80,46),Rect2(-101,273,84,40)],
	"lab": [Rect2(-302,-46,54,94),Rect2(210,-178,60,86),Rect2(80,257,80,42)],
	"harbor": [Rect2(-323,91,112,43),Rect2(178,-202,101,42),Rect2(223,129,86,48)],
	"hell": [Rect2(-283,-187,70,58),Rect2(204,20,70,49),Rect2(-108,259,69,62)],
	"heaven": [Rect2(-322,-64,75,68),Rect2(232,-101,75,68),Rect2(45,260,72,62)],
}

var zone := "dam"
var radius := 490.0
var broken := {}

func _ready() -> void:
	z_index=-18
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED

func configure(map_id: String,center: Vector2,arena_radius: float) -> void:
	zone=map_id
	position=center
	radius=arena_radius
	broken.clear()
	show()
	queue_redraw()

func cover_hit_fraction(start: Vector2,end: Vector2,clearance: float) -> float:
	var first := INF
	var covers: Array = COVER[zone]
	for index in range(covers.size()):
		if broken.has(index):continue
		var cover: Rect2 = covers[index]
		first=minf(first,_segment_entry(start-position,end-position,cover.grow(clearance)))
	return first

static func _segment_entry(start: Vector2,end: Vector2,box: Rect2) -> float:
	var entry := 0.0
	var exit := 1.0
	var direction := end-start
	for axis in range(2):
		if is_zero_approx(direction[axis]):
			if start[axis]<box.position[axis] or start[axis]>box.end[axis]:return INF
			continue
		var near := (box.position[axis]-start[axis])/direction[axis]
		var far := (box.end[axis]-start[axis])/direction[axis]
		entry=maxf(entry,minf(near,far))
		exit=minf(exit,maxf(near,far))
		if entry>exit:return INF
	return entry

func break_struck_cover(attacks: Array) -> Array[Vector2]:
	var destroyed: Array[Vector2] = []
	if attacks.is_empty():return destroyed
	var covers: Array = COVER[zone]
	for index in range(covers.size()):
		if broken.has(index):continue
		var cover: Rect2 = covers[index]
		var world_box := Rect2(cover.position+position,cover.size)
		for attack: Dictionary in attacks:
			if not _heavy_hits(attack,world_box):continue
			broken[index]=true
			destroyed.append(world_box.get_center())
			break
	if not destroyed.is_empty():queue_redraw()
	return destroyed

static func _heavy_hits(attack: Dictionary,cover: Rect2) -> bool:
	var width := float(attack.width)
	if attack.kind=="beam":
		return is_finite(_segment_entry(attack.from,attack.to,cover.grow(width)))
	var origin: Vector2 = attack.position
	var nearest := origin.clamp(cover.position,cover.end)
	var corners := [cover.position,cover.end,Vector2(cover.position.x,cover.end.y),Vector2(cover.end.x,cover.position.y)]
	if attack.kind=="blast":
		if nearest.distance_squared_to(origin)>width*width:return false
		var inner := float(attack.get("inner_radius",0.0))
		return corners.any(func(point: Vector2) -> bool:return point.distance_squared_to(origin)>=inner*inner)
	if attack.kind!="ring":return false
	var outer := float(attack.radius)+width
	var inner := maxf(0.0,float(attack.previous_radius)-width)
	if nearest.distance_squared_to(origin)>outer*outer:return false
	for corner: Vector2 in corners:
		var offset := corner-origin
		if offset.length_squared()>=inner*inner and absf(wrapf(offset.angle()-float(attack.gap),-PI,PI))>=float(attack.half_gap):
			return true
	return false

func _draw() -> void:
	var theme: Array = THEMES[zone]
	var floor_ink: Color = theme[0]
	var edge: Color = theme[1]
	var metal: Color = theme[2]
	var tile: Texture2D = Materials.texture(zone,"floor")
	var outer := Rect2(-3000,-3000,6000,6000)
	draw_rect(outer,floor_ink.darkened(.66))
	if tile!=null:draw_texture_rect(tile,outer,true,Color(floor_ink.lerp(Color.WHITE,.18),.31))
	for x in range(-2800,2801,112):
		draw_line(Vector2(x,-2100),Vector2(x,2100),Color(edge,.045),2.0)
	for y in range(-2100,2101,112):
		draw_line(Vector2(-2800,y),Vector2(2800,y),Color(edge,.045),2.0)
	draw_circle(Vector2.ZERO,radius+34,floor_ink.darkened(.37),true,-1,true)
	draw_circle(Vector2.ZERO,radius+19,metal.darkened(.35),true,-1,true)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for index in range(96):
		var at := Vector2.from_angle(TAU*index/96.0)*radius
		points.append(at)
		uv.append((at/ radius + Vector2.ONE)*.5)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,COURTS[zone])
	draw_circle(Vector2.ZERO,radius,Color("13283f",.51) if zone=="heaven" else Color("141d25",.14),true,-1,true)
	draw_arc(Vector2.ZERO,radius-23,0,TAU,100,Color(edge,.20),2,true)
	draw_arc(Vector2.ZERO,radius-2,0,TAU,100,Color(edge,.80),3,true)
	draw_arc(Vector2.ZERO,radius+15,0,TAU,100,Color(edge,.22),3,true)
	for index in range(16):
		var direction := Vector2.from_angle(TAU*index/16.0)
		var cross := direction.orthogonal()
		var at := direction*(radius+25)
		draw_line(at-cross*15,at+cross*15,Color(edge,.52),4,true)
		if index%2==0:
			draw_line(at,at+direction*22,Color(edge,.15),11,true)
			Materials.prop(self,int(theme[3]),Rect2(at+direction*32-Vector2(42,38),Vector2(84,76)),Color(.56,.61,.65,.80))
	for direction in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		var mark: Vector2 = direction*(radius-55)
		var inward: Vector2 = -direction
		draw_line(mark+inward.rotated(-.48)*17,mark,Color(edge,.29),2,true)
		draw_line(mark,mark+inward.rotated(.48)*17,Color(edge,.29),2,true)
	_draw_markings(edge)
	_draw_cover(edge,metal)

func _draw_cover(edge: Color,metal: Color) -> void:
	var covers: Array = COVER[zone]
	var roof: Texture2D = Materials.texture(zone,"roof")
	for index in range(covers.size()):
		var cover: Rect2 = covers[index]
		if broken.has(index):
			var rubble := cover.grow(-8)
			draw_rect(rubble,Color(metal,.25))
			for piece in range(12):
				var offset := Vector2(fmod(piece*37.0,rubble.size.x),fmod(piece*29.0,rubble.size.y))
				draw_rect(Rect2(rubble.position+offset,Vector2(3+piece%8,3+piece%4)),Color(edge,.17+piece%3*.12))
			continue
		draw_rect(Rect2(cover.position+Vector2(4,8),cover.size),Color(.01,.02,.03,.56))
		draw_rect(cover,metal.darkened(.42))
		var surface := Rect2(cover.position,cover.size-Vector2(0,7))
		if roof!=null:draw_texture_rect(roof,surface,false,metal.lerp(Color.WHITE,.64))
		else:draw_rect(surface,metal)
		draw_rect(cover,Color(edge,.74),false,2)
		draw_line(cover.position+Vector2(6,5),Vector2(cover.end.x-6,cover.position.y+5),Color(edge,.75),3)
		draw_line(Vector2(cover.position.x+4,cover.end.y-8),cover.end-Vector2(4,8),Color(edge,.42),1)
		for bolt in [cover.position+Vector2(8,10),Vector2(cover.end.x-8,cover.position.y+10)]:
			draw_rect(Rect2(bolt,Vector2(3,4)),edge)

func _draw_markings(edge: Color) -> void:
	var ink := Color(edge,.18)
	match zone:
		"dam":
			for offset in [-238,238]:
				draw_line(Vector2(offset,-337),Vector2(offset,337),Color(edge,.12),15)
				for y in range(-330,331,28):
					draw_line(Vector2(offset-9,y),Vector2(offset+9,y),ink,1)
		"lab":
			for size in [88,164,235]:
				draw_rect(Rect2(-size,-size,size*2,size*2),ink,false,2)
		"harbor":
			for x in [-290,290]:
				for y in range(-268,271,48):
					draw_rect(Rect2(x,y,6,24),ink)
			draw_arc(Vector2.ZERO,88,0,TAU,44,ink,3)
		"hell":
			for size in [88,180,305]:
				draw_arc(Vector2.ZERO,size,0,TAU,8,ink,2)
		"heaven":
			for size in [84,156,276]:
				draw_arc(Vector2.ZERO,size,0,TAU,64,ink,2,true)
			for offset in [-214,214]:
				draw_line(Vector2(-300,offset),Vector2(300,offset),Color(edge,.11),2,true)
