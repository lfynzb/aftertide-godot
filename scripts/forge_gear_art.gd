extends RefCounted
## Tight sprite bounds leave the helmet crowns, spear tips and scythe blades visible.
const ATLAS := preload("res://assets/ui/harbor_gear/chapter-armory.webp")
const REGIONS := ["dam","lab","harbor","hell","heaven"]
const PARTS := ["helmet","vest","legs","melee","gun"]
const FRAMES := [
	[Rect2(29,0,207,250),Rect2(263,12,226,234),Rect2(531,8,183,236),Rect2(739,77,261,124),Rect2(1003,57,258,140)],
	[Rect2(11,254,233,231),Rect2(253,256,250,235),Rect2(526,262,194,218),Rect2(730,325,270,88),Rect2(1003,295,258,162)],
	[Rect2(9,495,224,239),Rect2(250,496,252,233),Rect2(526,504,191,221),Rect2(731,525,263,174),Rect2(1003,522,258,177)],
	[Rect2(18,740,214,237),Rect2(257,739,225,241),Rect2(517,738,207,237),Rect2(726,790,273,148),Rect2(999,786,262,143)],
	[Rect2(12,985,230,262),Rect2(255,985,241,262),Rect2(517,989,207,245),Rect2(727,1023,271,191),Rect2(999,1041,262,138)]
]
const GRIP_Y := [.45,.62,.55,.42,.44]

static func frame(model:Dictionary)->Rect2:
	var row:=REGIONS.find(model.get("forge_region",""))
	var col:=PARTS.find(model.get("forge_part",""))
	return FRAMES[row][col] if row>=0 and col>=0 else Rect2()

static func paint_icon(canvas:CanvasItem,area:Rect2,model:Dictionary,rotated:bool,alpha:float,grid_cell:=0.0)->void:
	var source:=frame(model)
	var part:String=model.forge_part
	if not source.has_area():
		paint_supply(canvas,area,model,alpha)
		return
	if grid_cell>0.0 and model.forge_region=="heaven" and part=="melee":
		canvas.draw_set_transform_matrix(nyx_grid_pose(area,rotated))
		canvas.draw_texture_rect_region(ATLAS,Rect2(-source.size*.5,source.size),source,Color(1,1,1,alpha))
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var upright:bool=area.size.y>area.size.x*1.2 if part in ["gun","melee"] else rotated
	var shown:=Vector2(source.size.y,source.size.x) if upright else source.size
	var scale_factor:=.92*minf(area.size.x/shown.x,area.size.y/shown.y)
	canvas.draw_set_transform(area.get_center(),-PI/2.0 if upright else 0.0,Vector2.ONE*scale_factor)
	canvas.draw_texture_rect_region(ATLAS,Rect2(-source.size*.5,source.size),source,Color(1,1,1,alpha))
	canvas.draw_set_transform(Vector2.ZERO)

static func nyx_grid_pose(bounds:Rect2,rotated:bool)->Transform2D:
	# The head occupies both top columns; the haft rests in the right-hand column below.
	var center:=Vector2(1.2,2.5)
	var angle:=-PI*.5-.13
	if rotated:
		center=Vector2(5.0-center.y,center.x)
		angle+=PI*.5
	var cells:=Vector2(5,2) if rotated else Vector2(2,5)
	var pitch:=bounds.size/cells
	var grid:=Transform2D(Vector2(pitch.x,0),Vector2(0,pitch.y),bounds.position)
	return grid*Transform2D(angle,Vector2(.01885,.0106),0.0,center)

static func paint_gun(canvas:CanvasItem,model:Dictionary,alpha:float)->void:
	var source:=frame(model)
	var shape:=Vector2(930.0,minf(450.0,930.0*source.size.y/source.size.x))
	canvas.draw_texture_rect_region(ATLAS,Rect2(-shape*.5,shape),source,Color(1,1,1,alpha))

static func paint_blade(canvas:CanvasItem,model:Dictionary,reach:float)->void:
	var source:=frame(model)
	var width:=clampf(reach-5.0,58.0,155.0)
	# The hammer face sits at x=.81 of its sprite. Place that face at the wave origin.
	if model.forge_region=="harbor" and reach>0.0:
		width=reach*.46/(.81-.13)
	var dimensions:=source.size*(width/source.size.x)
	var grip:=Vector2(.13,GRIP_Y[REGIONS.find(model.forge_region)])
	canvas.draw_texture_rect_region(ATLAS,Rect2(-dimensions*grip,dimensions),source)

static func paint_supply(canvas:CanvasItem,area:Rect2,model:Dictionary,alpha:float)->void:
	var spec:Dictionary=GameCatalog.ForgeGear.REGIONS[model.forge_region]
	var metal:=Color("736e5d",alpha)
	var light:=Color("d6c7a0",alpha)
	var tint:=Color(Color(spec.tint),alpha)
	var ink:=Color("1d2a30",alpha)
	var scale_factor:=minf(area.size.x,area.size.y)/48.0
	canvas.draw_set_transform(area.get_center(),-.16,Vector2.ONE*scale_factor)
	if model.forge_part=="ammo":
		for i in range(3):
			var center:=Vector2(-10+i*9,4-i*3)
			canvas.draw_rect(Rect2(center+Vector2(-4,-8),Vector2(8,19)),ink)
			canvas.draw_rect(Rect2(center+Vector2(-3,-7),Vector2(6,17)),metal)
			canvas.draw_rect(Rect2(center+Vector2(-3,-5),Vector2(6,6)),tint)
			canvas.draw_colored_polygon(PackedVector2Array([center+Vector2(-3,-8),center+Vector2(0,-16),center+Vector2(3,-8)]),light)
			canvas.draw_line(center+Vector2(-3,9),center+Vector2(3,9),light,2)
	else:
		var poly:=PackedVector2Array([Vector2(-18,-9),Vector2(-7,-16),Vector2(15,-14),Vector2(19,7),Vector2(9,15),Vector2(-14,13)])
		canvas.draw_colored_polygon(poly,metal)
		canvas.draw_polyline(poly+PackedVector2Array([poly[0]]),light,2,true)
		canvas.draw_circle(Vector2.ZERO,10,ink)
		var sides:=REGIONS.find(model.forge_region)+3
		var mark:=PackedVector2Array()
		for i in range(sides+1):mark.append(Vector2.from_angle(i*TAU/sides-PI*.5)*7)
		canvas.draw_polyline(mark,tint,2,true)
	canvas.draw_set_transform(Vector2.ZERO)
