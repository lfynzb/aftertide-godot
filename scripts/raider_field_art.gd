extends RefCounted
## Body, sleeves, hands and boots share the original three-view painted atlas.
## Points are authored in a 240px cell and mirrored together at the actor's feet.

const ATLAS := preload("res://assets/world_lighthouse/field_raiders.webp")
const Equipment := preload("res://scripts/operator_equipment_art.gd")
const Guns := preload("res://scripts/skin_art.gd")
const ROWS := {"gunner":0, "elite":1, "ace_gunner":2}
const CELL := 240.0
const PIXEL := 0.214
const FRONT_BODY := [Vector2(96,4),Vector2(143,4),Vector2(142,41),Vector2(156,53),Vector2(147,77),Vector2(148,132),Vector2(93,132),Vector2(94,75),Vector2(82,55),Vector2(100,43)]
const SIDE_BODY := [Vector2(94,3),Vector2(151,3),Vector2(150,94),Vector2(98,94),Vector2(92,74),Vector2(94,49)]
const GARMENT := Color("e5ded0")

static func paint(canvas:CanvasItem, entity:Dictionary, gear:Dictionary, clock:float, tint:=Color.WHITE)->Vector2:
	var facing:Vector2=entity.get("facing",Vector2.DOWN)
	if facing.is_zero_approx():facing=Vector2.DOWN
	facing=facing.normalized()
	var mirror := -1.0 if facing.x < -.02 else 1.0
	var col := 1 if absf(facing.x) > .80 else 2 if facing.y < 0 else 0
	var back := col == 2
	var profile := col == 1
	var row:int=ROWS[entity.kind]
	var cell := Vector2(col,row)*CELL
	var phase := float(entity.get("gait_phase",0.0))
	var weight := clampf(float(entity.get("gait_weight",0.0)),0,1)
	var motion:Vector2=entity.get("gait_direction",Vector2.ZERO)
	var pos:Vector2=entity.pos
	var breath := .33*sin(clock*2.35+row)*(1.0-weight)
	var foot_frame := Transform2D(Vector2(mirror*PIXEL,0),Vector2(0,PIXEL),pos+Vector2(-120.0*mirror,-225.0)*PIXEL)
	var sway := Vector2(sin(phase)*2.7*weight,absf(cos(phase))*3.3*weight+breath)
	var frame := foot_frame.translated_local(sway)
	var item:Dictionary=gear.get("weapon",{})
	var armored:Dictionary=gear.get("vest",{})
	var vest_rank:=Equipment.armor_rank(armored)
	var torso_width := (48.0 if profile else 78.0)+vest_rank*1.5
	var pack:Dictionary=gear.get("backpack",{})
	var pack_size := Vector2(49 if profile else 77,81)
	var pack_center := Vector2(94 if profile else 120,90)
	canvas.draw_set_transform_matrix(frame)
	if not back:_item(canvas,pack,pack_center,pack_size,Color("b9b5a4"))
	for leg in 2:
		_leg(canvas,foot_frame,cell,profile,leg,phase,weight,motion*Vector2(mirror,1),gear.get("legs",{}),tint)
	var armed := not item.is_empty()
	var gun := Transform2D.IDENTITY
	var grips := PackedVector2Array()
	if armed:
		var local_dir:=facing*Vector2(mirror,1)
		var id:=str(item.get("id",""))
		var category:=str(GameCatalog.items().get(id,{}).get("gun_class","ar"))
		var kick := smoothstep(0.0,.08,float(entity.get("muzzle_flash",0.0)))
		gun=_gun_pose(local_dir,category,kick,frame)
		var local_gun:=frame.affine_inverse()*gun
		var anchors:=Guns.Templates.Factory.grip_points(id)
		grips=PackedVector2Array([local_gun*anchors[0],local_gun*anchors[1]])
	if back and armed:
		_arms(canvas,frame,cell,profile,row,grips,tint,false)
		Guns.paint_in_pose(canvas,item,gun)
	canvas.draw_set_transform_matrix(frame)
	if armed:
		if profile:
			# The idle profile has the hand across the hip. Use this raider's
			# clear front coat hem under the raised sleeve, so it never leaves an extra arm.
			_rect(canvas,Vector2(0,cell.y),Rect2(92,83,56,49),Rect2(97,83,46,49),tint)
		_patch(canvas,cell,SIDE_BODY if profile else FRONT_BODY,tint)
	else:
		_rect(canvas,cell,Rect2(62,0,119,139),Rect2(62,0,119,139),tint)
	_item(canvas,armored,Vector2(120,78),Vector2(torso_width,66),GARMENT)
	if not back:_item(canvas,gear.get("rig",{}),Vector2(120,99),Vector2(torso_width-3,41),GARMENT)
	if armed and not back:
		_arms(canvas,frame,cell,profile,row,grips,tint,false)
		Guns.paint_in_pose(canvas,item,gun)
		_arms(canvas,frame,cell,profile,row,grips,tint,true)
	canvas.draw_set_transform_matrix(frame)
	if back:_item(canvas,pack,pack_center,pack_size,Color("d3cbb7"))
	var helmet:Dictionary=gear.get("helmet",{})
	if not helmet.is_empty():
		var helmet_size := Vector2(47,35) if profile else Vector2(51,38)
		_item(canvas,helmet,Vector2(122 if profile else 120,20),helmet_size,GARMENT)
	canvas.draw_set_transform(Vector2.ZERO)
	var muzzle:=pos+Vector2(0,-9)
	var flash:=float(entity.get("muzzle_flash",0.0))
	if armed and (flash>.018 or float(entity.get("windup",0))>0):
		var id:=str(item.id)
		var muzzle_mount:=Guns.Templates.rect(item,"muzzle")
		var left:=muzzle_mount.position.x
		if not item.get("attachments",{}).has("muzzle"):
			left=Guns.Templates.Factory.art_bounds(id,"side").position.x if Guns.Templates.Factory.has_model(id) else Guns.visual_bounds(item).position.x+20
		muzzle=gun*Vector2(left,muzzle_mount.get_center().y)
		if flash>.018:
			var ray:=-gun.x.normalized()
			var across:=ray.orthogonal()
			canvas.draw_colored_polygon(PackedVector2Array([muzzle,muzzle+ray*2+across*1.5,muzzle+ray*6.5,muzzle+ray*2-across*1.5]),Color("ffda98"))
	return muzzle

static func _gun_pose(direction:Vector2,category:String,kick:float,frame:Transform2D)->Transform2D:
	# A muzzle seen head-on is shorter; retain a sliver of the receiver in that view.
	var lateral:=maxf(.28,direction.x)
	var barrel:=Vector2(lateral,direction.y*.69)
	var down:=Vector2(-direction.y*.38,1.0)
	var scale_px:=.15
	if category in ["sniper","dmr","machinegun"]:scale_px=.177
	elif category=="smg":scale_px=.13
	var shoulder:=Vector2(119,75)
	if direction.y<-.45:shoulder+=Vector2(25,-6)
	var center:=shoulder+Vector2(lateral*38,direction.y*19)-barrel*kick*4.5
	return frame*Transform2D(-barrel*scale_px,down*scale_px,center)

static func _arms(canvas:CanvasItem,frame:Transform2D,cell:Vector2,profile:bool,row:int,grips:PackedVector2Array,tint:Color,hands:bool)->void:
	canvas.draw_set_transform_matrix(frame)
	for arm in [1,0]:
		var origin:=Vector2(112 if profile else (150 if arm==1 else 89),58)
		var end:Vector2=grips[arm]
		var elbow:=origin.lerp(end,.42)+Vector2(-2 if profile else (7 if arm==1 else -7),20)
		var wrist:=end.move_toward(elbow,8.0)
		# Sample one unobstructed front-view sleeve of this rank for each articulated arm.
		var sleeve:=Vector2(0,cell.y)
		var cuff:float=[103.0,121.0,123.0][row]
		var shade:=tint.darkened(.15) if arm==1 else tint
		if hands:
			_strip(canvas,sleeve,Vector2(80,128),Vector2(82,136),wrist,end,6.0,5.8,shade)
		else:
			_strip(canvas,sleeve,Vector2(90,58),Vector2(81,90),origin,elbow,11,9.7,shade)
			_strip(canvas,sleeve,Vector2(80,88),Vector2(80,cuff+2),elbow,wrist,9.5,7.2,shade)
			_strip(canvas,sleeve,Vector2(80,128),Vector2(82,136),wrist,end,6.0,5.8,shade)

static func _leg(canvas:CanvasItem,frame:Transform2D,cell:Vector2,profile:bool,index:int,phase:float,weight:float,motion:Vector2,protection:Dictionary,tint:Color)->void:
	var side:=1.0 if index==1 else -1.0
	var swing:=sin(phase)*side*weight
	var lift:=maxf(0.0,-cos(phase)*side)*weight
	var bounds:=Rect2(98,129,53,104) if profile else Rect2(67 if index==0 else 120,129,53,104)
	var hip:=Vector2(116 if profile else (103 if index==0 else 137),129)
	var shift:=Vector2((-5.0 if index==0 else 4.0) if profile else 0.0,0)
	var advance:=Vector2(motion.x*22,motion.y*12)*swing+Vector2(0,-12*lift)
	var knee_shift:=shift+advance*.44+Vector2(3*lift,0)
	var foot_shift:=shift+advance
	var hip_shift:=shift*.28
	canvas.draw_set_transform_matrix(frame)
	var shade:=tint.darkened(.19) if profile and index==0 else tint
	# The hanging hands in the standing source overlap the top of the thighs.
	# Use only trouser pixels at the hip seam before the first articulated band.
	var upper_left := 98.0 if profile else (91.0 if index==0 else 120.0)
	var upper_right := 137.0 if profile else (120.0 if index==0 else 149.0)
	var hip_rect := Rect2(upper_left,126,upper_right-upper_left,18)
	_rect(canvas,cell,Rect2(upper_left,145,hip_rect.size.x,12),Rect2(hip_rect.position+hip_shift,hip_rect.size),shade)
	_leg_band(canvas,cell,bounds.position.x,bounds.end.x,144,175,hip_shift,knee_shift,shade)
	_leg_band(canvas,cell,bounds.position.x,bounds.end.x,175,233,knee_shift,foot_shift,shade)
	if not protection.is_empty():
		var knee:=Vector2(hip.x+(2 if profile else side*3),174)+knee_shift
		var slice:=Rect2(float(index)*.5,.2,.5,.7)
		var size:=Vector2(15 if profile else 18,33)
		Equipment._surface(canvas,str(protection.id),Rect2(knee-size*.5,size),false,Color("c2c0b2"),slice)

static func _leg_band(canvas:CanvasItem,cell:Vector2,left:float,right:float,top:float,bottom:float,a:Vector2,b:Vector2,tint:Color)->void:
	var q:=PackedVector2Array([Vector2(left,top),Vector2(right,top),Vector2(right,bottom),Vector2(left,bottom)])
	var vertices:=PackedVector2Array([q[0]+a,q[1]+a,q[2]+b,q[3]+b])
	_mesh(canvas,cell,q,vertices,tint)

static func _strip(canvas:CanvasItem,cell:Vector2,from:Vector2,to:Vector2,start:Vector2,end:Vector2,width_a:float,width_b:float,tint:Color)->void:
	var s:=(to-from).normalized().orthogonal()
	var d:=(end-start).normalized().orthogonal()
	var src:=PackedVector2Array([from+s*width_a,from-s*width_a,to-s*width_b,to+s*width_b])
	var dst:=PackedVector2Array([start+d*width_a,start-d*width_a,end-d*width_b,end+d*width_b])
	_mesh(canvas,cell,src,dst,tint)

static func _rect(canvas:CanvasItem,cell:Vector2,src:Rect2,dst:Rect2,tint:Color)->void:
	canvas.draw_texture_rect_region(ATLAS,dst,Rect2(cell+src.position,src.size),tint)

static func _patch(canvas:CanvasItem,cell:Vector2,points:Array,tint:Color)->void:
	var vertices:=PackedVector2Array(points)
	_mesh(canvas,cell,vertices,vertices,tint)

static func _mesh(canvas:CanvasItem,cell:Vector2,source:PackedVector2Array,vertices:PackedVector2Array,tint:Color)->void:
	var uv:=PackedVector2Array()
	for p in source:uv.append((cell+p)/720.0)
	canvas.draw_polygon(vertices,PackedColorArray([tint]),uv,ATLAS)

static func _item(canvas:CanvasItem,item:Dictionary,center:Vector2,size:Vector2,tint:Color)->void:
	if item.is_empty():return
	Equipment._surface(canvas,str(item.id),Rect2(center-size*.5,size),false,tint)
