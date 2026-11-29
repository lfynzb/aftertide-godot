extends RefCounted
## The same quay plan drives collisions, the three points of interest and the training chart.
const SIZE := Vector2(1344, 864)
const QUAY := Rect2(112, 104, 1120, 656)
const SPAWN := Vector2(262, 585)
const CRATE := Vector2(498, 505)
const SATCHEL := Vector2(568, 518)
const STAGING := Vector2(532, 570)
const TARGET := Vector2(794, 238)
const FIRING_LINE := Vector2(794, 436)
const EXIT := Vector2(1090, 610)
const GROUND := preload("res://assets/world_lighthouse/atlas/harbor_ground.webp")
const WATER := preload("res://assets/world_lighthouse/atlas/harbor_water.webp")
const PAINT := Color("d5c49b")
const SIGNAL := Color("95d3bc")

static func paint(c:CanvasItem, font:Font)->void:
	var sea := Rect2(Vector2.ZERO,SIZE)
	c.draw_texture_rect(WATER, sea, true, Color("82939a"))
	c.draw_rect(Rect2(QUAY.position+Vector2(6,14),QUAY.size),Color("142a31"))
	c.draw_texture_rect(GROUND, QUAY, true, Color("abae9a"))
	c.draw_rect(QUAY,Color("4e5143"),false,8)
	c.draw_rect(QUAY.grow(-12),Color("a8a391"),false,2)
	# The two edge beams and their cleats distinguish the pier from the surrounding water.
	for end in [QUAY.position.y+9, QUAY.end.y-9]:
		for x in range(150,1210,105):
			var cleat := Vector2(x,end)
			c.draw_rect(Rect2(cleat-Vector2(7,4),Vector2(14,9)),Color("202f31"))
			c.draw_line(cleat-Vector2(5,2),cleat+Vector2(5,-2),Color("89908a"),2)
	# Floor markings only. They never suggest an obstacle where the player can walk.
	var path := PackedVector2Array([SPAWN+Vector2(0,42),Vector2(532,627),Vector2(532,590),Vector2(924,590),Vector2(978,625),EXIT-Vector2(76,-15)])
	for i in range(1,path.size()):
		c.draw_dashed_line(path[i-1],path[i],Color("c0b595bc"),3,12)
	var bay := Rect2(655,156,281,310)
	c.draw_rect(bay,Color("27332e75"))
	c.draw_rect(bay,PAINT,false,2)
	for y in [300,360,420]:
		c.draw_dashed_line(Vector2(672,y),Vector2(920,y),Color("b5b6a6ab"),2,10)
	c.draw_rect(Rect2(671,166,248,19),Color("313d3b"))
	for x in range(680,916,17):
		c.draw_line(Vector2(x,182),Vector2(x+10,169),Color("b5a76c"),4)
	c.draw_rect(Rect2(452,463,162,97),Color("293c3c99"))
	c.draw_rect(Rect2(452,463,162,97),PAINT,false,2)
	c.draw_arc(EXIT,58,0,TAU,64,Color("223e38"),10,true)
	for i in 4:
		c.draw_arc(EXIT,57,i*PI/2+.12,(i+1)*PI/2-.12,16,SIGNAL,4,true)
	for x in [-10,10]:c.draw_line(EXIT+Vector2(x,-9),EXIT+Vector2(x,13),SIGNAL,4)
	c.draw_line(EXIT+Vector2(-10,2),EXIT+Vector2(10,2),SIGNAL,4)
	for marker in [[Vector2(452,450),"物资转运"],[Vector2(658,145),"校准靶道"],[Vector2(1040,698),"海岸接应"]]:
		c.draw_string(font,marker[0]+Vector2(1,1),str(marker[1]),HORIZONTAL_ALIGNMENT_LEFT,140,16,Color("16282b"))
		c.draw_string(font,marker[0],str(marker[1]),HORIZONTAL_ALIGNMENT_LEFT,140,16,PAINT)

static func draw_target(c:CanvasItem, pos:Vector2)->void:
	c.draw_set_transform(pos)
	c.draw_rect(Rect2(-18,10,36,9),Color("28322e"))
	c.draw_rect(Rect2(-3,-4,6,19),Color("9a8c74"))
	c.draw_circle(Vector2.ZERO,18,Color("44493e"),true,-1,true)
	for ring in [[15,"e1ca97"],[10,"a15542"],[6,"ead48f"],[3,"a6503d"]]:
		c.draw_circle(Vector2.ZERO,float(ring[0]),Color(ring[1]),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

class Plan extends Control:
	func _draw()->void:
		if size.x < 1 or size.y < 1:return
		draw_rect(Rect2(Vector2.ZERO,size),Color("1b333a"))
		var scale_factor := minf(size.x / SIZE.x, size.y / SIZE.y)
		var offset := (size-SIZE*scale_factor)*.5
		draw_set_transform(offset,0,Vector2.ONE*scale_factor)
		var yard:=QUAY
		draw_rect(yard,Color("344a4c"))
		draw_rect(yard,Color("9b9f88"),false,6)
		var path:=PackedVector2Array([SPAWN,STAGING,FIRING_LINE,EXIT])
		draw_polyline(path,Color("d5b778"),6,true)
		for p in [STAGING,FIRING_LINE,EXIT]:
			draw_circle(p,28,Color("21363b"),true,-1,true)
			draw_arc(p,27,0,TAU,32,SIGNAL,5,true)
			draw_circle(p,7,PAINT,true,-1,true)
		draw_set_transform(Vector2.ZERO)
