extends RefCounted

const Elements = preload("res://scripts/elemental.gd")
const CORES := ["core_fire","core_frost","core_thunder","core_gale","core_dark"]
const CORE_ATLAS = preload("res://assets/ui/aftertide/attunement/gems.png")

static func element(entry:Dictionary)->String:
	var id:=str(entry.get("element",""))
	return id if Elements.ELEMENTS.has(id) else ""

static func color(id:String)->Color:
	return Elements.ELEMENTS[id].color

static func _glyph(canvas:CanvasItem,pos:Vector2,r:float,id:String,ink:Color)->void:
	var thick:=maxf(1.0,r*.20)
	match id:
		"fire":
			canvas.draw_colored_polygon(PackedVector2Array([pos+Vector2(-.72,.35)*r,pos+Vector2(-.63,-.24)*r,pos+Vector2(-.25,.03)*r,pos+Vector2(.03,-1)*r,pos+Vector2(.60,-.26)*r,pos+Vector2(.76,.35)*r,pos+Vector2(.37,.8)*r,pos+Vector2(-.29,.83)*r]),ink)
		"frost":
			for i in 3:
				var axis:=Vector2.from_angle(i*PI/3+PI/6)
				canvas.draw_line(pos-axis*r,pos+axis*r,ink,thick,true)
				for sign_value in [-1.0,1.0]:
					var point:=pos+axis*r*.72*float(sign_value)
					canvas.draw_line(point,point-axis*r*.26*float(sign_value)+axis.orthogonal()*r*.2,ink,thick*.8,true)
		"thunder":
			canvas.draw_colored_polygon(PackedVector2Array([pos+Vector2(.56,-1)*r,pos+Vector2(-.65,.12)*r,pos+Vector2(-.07,.12)*r,pos+Vector2(-.38,1)*r,pos+Vector2(.72,-.23)*r,pos+Vector2(.1,-.23)*r]),ink)
		"gale":
			for i in 3:
				var phase:=i*TAU/3
				var anchor:=pos+Vector2.from_angle(phase)*r*.3
				canvas.draw_arc(anchor,r*.59,phase+.1,phase+2.82,8,ink,thick,true)
		"dark":
			canvas.draw_arc(pos,r*.77,-1.07,3.77,14,ink,thick*1.25,true)
			var tip:=pos+Vector2(.32,-.1)*r
			canvas.draw_colored_polygon(PackedVector2Array([tip-Vector2(0,r*.64),tip+Vector2(r*.35,0),tip+Vector2(0,r*.64),tip-Vector2(r*.35,0)]),ink)

static func frame(canvas:CanvasItem,area:Rect2,id:String,alpha:float=1.0,rank:int=1)->void:
	if minf(area.size.x,area.size.y)<8:return
	var accent:=Color(color(id),alpha)
	var ink:=Color(color(id).lightened(.39),alpha)
	var border:=area.grow(-1.65)
	var notch:=clampf(minf(area.size.x,area.size.y)*.13,3.0,9.0)
	var l:=border.position.x
	var t:=border.position.y
	var r:=border.end.x
	var b:=border.end.y
	var outline:=PackedVector2Array([Vector2(l+notch,t),Vector2(r-notch,t),Vector2(r,t+notch),Vector2(r,b-notch),Vector2(r-notch,b),Vector2(l+notch,b),Vector2(l,b-notch),Vector2(l,t+notch),Vector2(l+notch,t)])
	canvas.draw_polyline(outline,Color(accent.darkened(.69),alpha),3.8+float(rank-1)*.38,true)
	canvas.draw_polyline(outline,Color(accent,alpha*.92),1.8+float(rank-1)*.16,true)
	var corner:=minf(border.size.x*.21,notch*2.9)
	canvas.draw_polyline(PackedVector2Array([Vector2(l+2,t+notch*1.6),Vector2(l+2,t+notch),Vector2(l+notch,t+2),Vector2(l+corner,t+2)]),ink,1.45,true)
	canvas.draw_polyline(PackedVector2Array([Vector2(r-2,b-notch*1.6),Vector2(r-2,b-notch),Vector2(r-notch,b-2),Vector2(r-corner,b-2)]),ink,1.45,true)
	# Keep the stack counter (lower right) and hovered item name (top left) readable.
	if minf(area.size.x,area.size.y)<21:return
	if rank>=2:_decorate_frame(canvas,border,notch,accent,ink,rank)
	var radius:=clampf(minf(area.size.x,area.size.y)*.13,3.2,8.2)
	var center:=Vector2(l+radius+3,b-radius-3)
	var badge:=PackedVector2Array([center+Vector2(-1,-.43)*radius,center+Vector2(-.47,-1)*radius,center+Vector2(.47,-1)*radius,center+Vector2(1,-.43)*radius,center+Vector2(1,.43)*radius,center+Vector2(.47,1)*radius,center+Vector2(-.47,1)*radius,center+Vector2(-1,.43)*radius])
	canvas.draw_colored_polygon(badge,Color("172329",alpha))
	badge.append(badge[0])
	canvas.draw_polyline(badge,accent,1.1,true)
	_glyph(canvas,center,radius*.72,id,ink)

static func _decorate_frame(canvas:CanvasItem,border:Rect2,notch:float,accent:Color,ink:Color,rank:int)->void:
	var center:=border.get_center()
	var length:=minf(border.size.x*.27,notch*(.7+rank*.28))
	var crest:=Vector2(center.x,border.position.y+2)
	for index in rank:
		var bead:=crest+Vector2((index-(rank-1)*.5)*minf(notch,5.0),rank*.50)
		_diamond(canvas,bead,Vector2.DOWN,3.7,1.15,ink)
	if rank<3:return
	for corner:Vector2 in [Vector2(border.end.x,border.position.y),border.position,Vector2(border.position.x,border.end.y),border.end]:
		var inward:Vector2=(center-corner).sign()
		var tip:=corner+inward*2.8
		canvas.draw_polyline(PackedVector2Array([tip+Vector2(0,length*inward.y),tip+Vector2(0,notch*inward.y),tip+Vector2(notch*inward.x,0),tip+Vector2(length*inward.x,0)]),Color(ink,ink.a*.72),1.3,true)
		if rank>=4:_diamond(canvas,tip+inward*notch*.49,inward.normalized(),notch*1.55,notch*.30,ink)
	if rank<5:return
	var wing:=Vector2(minf(border.size.x*.3,notch*3.2),0)
	for edge:Vector2 in [Vector2(center.x,border.position.y+1.6),Vector2(center.x,border.end.y-1.6)]:
		canvas.draw_line(edge-wing,edge+wing,Color(accent,accent.a*.41),3.1,true)
		canvas.draw_line(edge-wing*.61,edge+wing*.61,ink,1.35,true)

static func _diamond(canvas:CanvasItem,p:Vector2,axis:Vector2,length:float,width:float,tint:Color)->void:
	var tip:=p+axis*length*.52
	var foot:=p-axis*length*.48
	var flank:=axis.orthogonal()*width
	canvas.draw_colored_polygon(PackedVector2Array([tip,p+flank,foot,p-flank]),tint)
	canvas.draw_colored_polygon(PackedVector2Array([tip,p+flank,foot]),tint.lightened(.43))

static func _flame(canvas:CanvasItem,p:Vector2,age:float,tint:Color)->void:
	for i in 5:
		var s:=i-2
		var base:=p+Vector2(s*(2+age*3),2)
		var lift:float=(16+7*cos(s*1.7))*(.55+.45*sin(PI*age))+age*12
		var axis:=Vector2(signf(s)*age*7+sin(i*2.8+age*6)*2,-lift)
		var flank:=Vector2(3+3*tint.a,0)
		var outside:=PackedVector2Array([base-flank,base+axis*.40-flank*.76,base+axis*.52-flank*.24,base+axis,base+axis*.44+flank*.32,base+axis*.35+flank*.94,base+flank,base+Vector2(0,3)])
		canvas.draw_colored_polygon(outside,Color("df6039",tint.a*.86))
		canvas.draw_colored_polygon(PackedVector2Array([base-flank*.60,base+axis*.55,base+flank*.46,base+Vector2(0,1)]),Color("ffd494",tint.a))
	for i in 4:
		var ray:=Vector2(sin(i*2.1)*14,-17-i*3)
		var at:=p+ray*(.45+age*1.1)
		canvas.draw_line(at,at+Vector2(1,-3),Color(tint,tint.a*.82),1.5,true)

static func _frost(canvas:CanvasItem,p:Vector2,age:float,tint:Color)->void:
	for i in 6:
		var axis:=Vector2.from_angle(-1.3+i*TAU/6)
		var length:=7+sin(i*3.2+1.6)*3.4
		_diamond(canvas,p+axis*(2+age*17),axis,length+5,2.6,tint)
		var at:=p+axis*(12+age*21)
		canvas.draw_line(at-axis.orthogonal()*2,at+axis.orthogonal()*2,tint,1,true)
	canvas.draw_arc(p,3+age*12,.12,TAU-.2,12,Color(tint,tint.a*.62),1.3,true)

static func _thunder(canvas:CanvasItem,p:Vector2,q:Vector2,age:float,tint:Color)->void:
	var delta:=q-p
	if delta.length_squared()<9:
		for i in 5:
			var axis:=Vector2.from_angle(i*TAU/5+.4)
			var points:=PackedVector2Array([p,p+axis*4+axis.orthogonal()*2,p+axis*8-axis.orthogonal()*2,p+axis*(12+age*10)])
			canvas.draw_polyline(points,tint,2,true)
		return
	var along:=delta.normalized()
	var side:=along.orthogonal()
	var n:=clampi(ceili(delta.length()/16.0),4,20)
	var points:=PackedVector2Array([p])
	# Stable over the life of each strike. The branch moves with the strike's endpoints.
	var salt:=fposmod(p.x*.154+p.y*.117+q.x*.049,TAU)
	for i in range(1,n):
		var t:=float(i)/n
		var noise:=sin(i*6.85+salt)*.39+cos(i*3.19+salt)*.61
		points.append(p.lerp(q,t)+side*noise*(3+minf(delta.length()*.045,9))*sin(t*PI))
	points.append(q)
	canvas.draw_polyline(points,Color(tint,tint.a*.18),6,true)
	canvas.draw_polyline(points,tint,2.4,true)
	canvas.draw_polyline(points,Color("fff6c0",tint.a),1,true)
	var branch:Vector2=points[maxi(1,floori(n*.62))]
	canvas.draw_polyline(PackedVector2Array([branch,branch+along*3+side*5,branch-along+side*7,branch+along*3+side*11]),Color(tint,tint.a*.78),1.35,true)
	canvas.draw_circle(q,2.5+2*tint.a,Color("fff8d9",tint.a),true,-1,true)

static func _gale(canvas:CanvasItem,p:Vector2,axis:Vector2,age:float,tint:Color)->void:
	var side:=axis.orthogonal()
	for i in 3:
		var center:=p+axis*(age*16+(i-1)*7)
		var points:=PackedVector2Array()
		for j in 14:
			var t:=float(j)/13
			var a:=i*1.53+age*3.4+t*PI*1.54
			points.append(center+side*cos(a)*(9+i*4+age*3)+axis*(sin(a)*5+(t-.5)*11))
		canvas.draw_polyline(points,Color(tint,tint.a*(.97-i*.12)),2.1 if i==0 else 1.45,true)
	for i in 3:
		var leaf:=p+axis*(6+age*27)+side*((i-1)*8+sin(age*5+i)*3)
		_diamond(canvas,leaf,axis.rotated(-.74+i*.40),4.5,1.35,Color(tint,tint.a*.86))

static func _dark(canvas:CanvasItem,p:Vector2,age:float,tint:Color)->void:
	var radius:=5+9*sin(age*PI)
	canvas.draw_circle(p,radius+3,Color("a16ccd",tint.a*.21),true,-1,true)
	canvas.draw_circle(p,radius,Color("1a132b",tint.a*.9),true,-1,true)
	canvas.draw_arc(p,radius+.6,-.6+age*2.8,3.4+age*2.8,18,tint,2.2,true)
	canvas.draw_arc(p,radius+2.8,3.6+age*3.3,4.95+age*3.3,8,Color("f2cef5",tint.a*.84),1,true)
	for i in 5:
		var axis:=Vector2.from_angle(i*TAU/5+age*.8)
		var at:=p+axis*(24-age*14)
		_diamond(canvas,at,axis.rotated(.5),6,1.6,Color(tint,tint.a*.9))

static func impact(canvas:CanvasItem,effect:Dictionary,fade:float)->void:
	var id:=str(effect.kind).trim_prefix("elemental_")
	if id=="dark_blast":
		var point:Vector2=effect.pos
		var reach:=Elements.DARK_BLAST_RADIUS*ease(1.0-fade,.42)
		canvas.draw_circle(point,reach,Color(color("dark"),fade*.12),true,-1,true)
		canvas.draw_arc(point,reach,0,TAU,48,Color(color("dark"),fade),maxf(1.0,4.0*fade),true)
		for index in 9:
			var axis:=Vector2.from_angle(float(index)*TAU/9)
			_diamond(canvas,point+axis*reach*.85,axis,12.0*fade,3.0*fade,Color(color("dark"),fade))
		return
	if not Elements.ELEMENTS.has(id) or fade<=0:return
	var origin:Vector2=effect.pos
	var finish:Vector2=effect.get("end",origin)
	var tint:=Color(color(id),fade)
	var age:=1.0-fade
	match id:
		"fire":_flame(canvas,origin,age,tint)
		"frost":_frost(canvas,origin,age,tint)
		"thunder":_thunder(canvas,origin,finish,age,tint)
		"gale":
			var axis:Vector2=effect.get("direction",origin.direction_to(finish))
			_gale(canvas,origin,Vector2.RIGHT if axis.is_zero_approx() else axis.normalized(),age,tint)
		"dark":_dark(canvas,origin,age,tint)
