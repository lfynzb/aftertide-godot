extends Control
## Plays over the shop exhibit after the economy has awarded the draw.
const DURATION := 2.25
var elapsed := 0.0
var reward: Dictionary
var weapon: Dictionary
var title: String
var accent: Color
var rare := false
var font: Font

func configure(draw: Dictionary, entry: Dictionary, label: String, tone: Color, clock: float, ui_font: Font) -> void:
	reward = draw
	weapon = entry
	title = label
	accent = tone
	rare = draw.kind == "skin" or int(draw.item.rarity) == 6
	elapsed = clock
	font = ui_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var fade := 1.0 - smoothstep(DURATION - .35, DURATION, elapsed)
	var reveal := smoothstep(.25,.7,elapsed)
	var center := Vector2(size.x*.5,size.y*.48)
	var radius := minf(size.x*.31,size.y*.43)
	draw_rect(Rect2(Vector2.ZERO,size),Color("101c22",.94*fade))
	for index in range(3):
		var angle := elapsed*(.65+index*.15)+index*2.0
		draw_arc(center,radius*(.76+index*.12),angle,angle+PI*1.38,48,Color(accent,fade*(.52-index*.1)),1.3,true)
	if rare:
		for index in range(24):
			var radial := Vector2.from_angle(index*TAU/24.0 + .07*sin(index*3.4))
			var travel := fposmod(elapsed*(.7+index%4*.15)+index*.618,1.0)
			draw_line(center + radial*radius*(.65+travel),center+radial*radius*(.65+travel+.12),Color(accent,sin(travel*PI)*.62*fade),1.6,true)
	if reveal < .01:return
	var art_size := Vector2(minf(size.x*.76,670.0),size.y*.59)*lerpf(.65,1.0,reveal)
	var area := Rect2(center-art_size*.5,art_size)
	if reward.kind=="skin":
		SkinArt.paint_animated(self,area,weapon,elapsed,reveal*fade)
	else:
		var rect_size:=Vector2.ONE*minf(130.0,art_size.y)
		ItemArt.paint(self,Rect2(center-rect_size*.5,rect_size),reward.item,GameCatalog.items()[reward.item.id],font,reveal*fade)
	draw_string(font,Vector2(0,size.y-17),title,HORIZONTAL_ALIGNMENT_CENTER,size.x,19,Color(accent,reveal*fade))
