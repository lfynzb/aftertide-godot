class_name HeldWeaponArt
extends RefCounted
const LaserSight:=preload("res://scripts/weapon_laser.gd")
## Independent overhead model. The side-on collection texture is never used for holding a gun.
const Assets=preload("res://scripts/weapon_assets.gd")
const Templates=preload("res://scripts/weapon_templates.gd")
const Effects=preload("res://scripts/weapon_fx.gd")
const POSE_OFFSET := Vector2(0,-12)
const GRIP_DISTANCE := 22.0
const HANDHELD_OFFSET := Vector2(0,-10)
const BOW_TIP := 45.0

static func prepare(entry:Dictionary)->void:
	Assets.prepare(entry,"top");Effects.prepare(entry)

static func muzzle_local(entry:Dictionary)->Vector2:
	return Vector2(GRIP_DISTANCE-_muzzle_x(entry)*Templates.held_length(entry)/1000.0,0)

static func muzzle_world(origin: Vector2,angle: float,entry: Dictionary,attack: float=0.0) -> Vector2:
	return pose_transform(origin,angle,entry,attack)*_muzzle_point(entry)

static func bow_tip_world(position: Vector2,angle: float) -> Vector2:
	return position+HANDHELD_OFFSET+Vector2.from_angle(angle)*BOW_TIP

static func _muzzle_point(entry: Dictionary) -> Vector2:
	var sockets:=Templates.Mounts.sockets(Templates.style(entry),"top")
	var point:Vector2=sockets[Templates.Mounts.Point.TIP] if not sockets.is_empty() else Vector2(-500,0)
	if entry.get("attachments",{}).has("muzzle"):
		var rect:=Templates.rect(entry,"muzzle","top")
		point=Vector2(rect.position.x,rect.get_center().y)
	return point

static func _muzzle_x(entry: Dictionary) -> float:
	return _muzzle_point(entry).x

static func cross_axis_sign(facing_angle: float) -> float:
	# Preserve the authored silhouette on the left, with the same top edge on the right.
	return -1.0 if cos(facing_angle)>.0001 else 1.0

static func aim_transform(origin: Vector2,angle: float,facing_angle: float) -> Transform2D:
	return Transform2D(angle,Vector2(1,cross_axis_sign(facing_angle)),0.0,origin)

static func recoil_distance(attack: float) -> float:
	return sin(clampf(attack/.25,0,1)*PI)*2.2

static func pose_transform(origin:Vector2,angle:float,entry:Dictionary,attack:float=0.0)->Transform2D:
	var model_scale := Templates.held_length(entry)/1000.0
	var grip := origin+Vector2.from_angle(angle)*(GRIP_DISTANCE-recoil_distance(attack))
	var pose:=Transform2D(angle+PI,Vector2(model_scale,model_scale*cross_axis_sign(angle)),0.0,grip)
	return pose.translated_local(Vector2(0,-_muzzle_point(entry).y))

static func paint(canvas:CanvasItem,origin:Vector2,angle:float,entry:Dictionary,time:float,attack:float=0.0)->void:
	canvas.draw_set_transform_matrix(pose_transform(origin,angle,entry,attack))
	var appearance:Dictionary=Templates.skin(entry);var model:Dictionary=Assets.model(entry,"top")
	if not appearance.is_empty():
		if model.is_empty():Assets.request(canvas,entry,"top")
		Effects.paint(canvas,entry,time,false,"top")
	SkinArt._paint_mounts(canvas,entry,"top")
	var texture:Texture2D=model.get("texture")
	if texture!=null:
		canvas.draw_texture_rect(texture,Rect2(-500,-250,1000,500),false)
	else:_plain(canvas,entry)
	var forge_model: Dictionary=GameCatalog.items().get(entry.get("id",""),{})
	if forge_model.has("forge_region") and appearance.is_empty():
		var tint:Color=GameCatalog.ForgeGear.REGIONS[forge_model.forge_region].tint
		canvas.draw_line(Vector2(-275,-31),Vector2(100,-31),tint.darkened(.2),15)
		canvas.draw_line(Vector2(-275,31),Vector2(100,31),tint.darkened(.2),15)
		canvas.draw_circle(Vector2(-120,0),28,Color("433d36"))
		canvas.draw_circle(Vector2(-120,0),16,tint)
	if not model.get("parts",[]).is_empty():SkinArt._paint_parts(canvas,model)
	else:_plain_parts(canvas,entry)
	if not appearance.is_empty():Effects.paint(canvas,entry,time,true,"top")
	# Small quality insert stays distinct from the skin material.
	if not appearance.is_empty() or not Templates.Factory.has_model(Templates.weapon_id(entry)):
		canvas.draw_rect(Rect2(65,27,32,9),GameCatalog.quality_color(entry))
	if attack>.19:
		var muzzle:=_muzzle_point(entry)
		canvas.draw_set_transform_matrix(pose_transform(origin,angle,entry,attack)*Transform2D(0.0,Vector2(0,muzzle.y)))
		var tip := muzzle.x
		var flash := Effects.muzzle_tint(entry)
		var points:=PackedVector2Array([Vector2(tip,0),Vector2(tip-85,-52),Vector2(tip-65,-16),Vector2(tip-170,0),Vector2(tip-66,19),Vector2(tip-89,52)])
		canvas.draw_colored_polygon(points,Color(flash,.82));canvas.draw_line(Vector2(tip,0),Vector2(tip-102,0),flash.lerp(Color.WHITE,.65),24)
		if Templates.style(entry)=="sun_crown":Effects.paint_muzzle_crown(canvas,tip,attack)
		elif Templates.style(entry)=="aurora_loom":Effects.paint_aurora_flash(canvas,tip,attack,time)
	if attack>.05:
		canvas.draw_set_transform_matrix(pose_transform(origin,angle,entry,attack))
		var elapsed:float=.25-attack;canvas.draw_rect(Rect2(40+elapsed*100,-85-elapsed*600,45,16),Color("debd75"))
	canvas.draw_set_transform(Vector2.ZERO)

static func _metal(canvas:CanvasItem,rect:Rect2,main:Color)->void:
	canvas.draw_rect(rect.grow(5),Color("111b22"));canvas.draw_rect(rect,main)
	canvas.draw_rect(Rect2(rect.position,Vector2(rect.size.x,rect.size.y*.21)),main.lightened(.27))
	canvas.draw_rect(Rect2(rect.position+Vector2(0,rect.size.y*.76),Vector2(rect.size.x,rect.size.y*.24)),main.darkened(.3))

static func _plain(canvas:CanvasItem,entry:Dictionary)->void:
	var id:String=Templates.weapon_id(entry);var category:String=str(GameCatalog.items().get(id,{}).get("gun_class","ar"));var parts:Dictionary=entry.get("attachments",{})
	if Templates.Factory.paint(canvas,id,"top",parts):return
	var metal:=Color("657d85");var dark:=Color("1b2b36");var furniture:=Color("9b704b") if id in ["akm","mosin","sks","svd","remington870"] else Color("4e645e")
	if category=="pistol":
		_metal(canvas,Rect2(-425,-70,610,140),dark);_metal(canvas,Rect2(-430,-44,570,88),metal)
		for x in range(-10,160,27):canvas.draw_line(Vector2(x,-69),Vector2(x,69),Color("273b45"),8)
		canvas.draw_rect(Rect2(-370,-15,40,30),Color("14202a"));canvas.draw_rect(Rect2(-100,-22,115,44),Color("b4c4c7"))
		canvas.draw_rect(Rect2(145,-62,30,124),Color("121e26"));return
	if not parts.has("stock"):
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(125,-45),Vector2(420,-74),Vector2(485,-54),Vector2(485,54),Vector2(420,74),Vector2(125,45)]),dark)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(145,-30),Vector2(424,-57),Vector2(463,-43),Vector2(463,43),Vector2(424,57),Vector2(145,30)]),furniture)
		_metal(canvas,Rect2(467,-65,24,130),dark)
	if not parts.has("barrel"):_metal(canvas,Rect2(-492,-19,310,38),metal)
	_metal(canvas,Rect2(-220,-58,410,116),dark);_metal(canvas,Rect2(-210,-42,385,84),metal)
	_metal(canvas,Rect2(-360,-45,210,90),furniture)
	for x in range(-350,-165,30):canvas.draw_line(Vector2(x,-44),Vector2(x,44),dark,8)
	_metal(canvas,Rect2(-135,-31,270,62),dark)
	for x in range(-125,125,28):canvas.draw_rect(Rect2(x,-27,15,54),Color("80929a"))
	_metal(canvas,Rect2(-55,-21,120,42),Color("2a3e4a"));canvas.draw_rect(Rect2(38,-16,24,32),Color("b2c1c6"))
	canvas.draw_line(Vector2(45,0),Vector2(45,78),Color("384f5d"),12);canvas.draw_circle(Vector2(45,78),13,Color("a4b4b6"))
	for x in [-190,115]:canvas.draw_circle(Vector2(x,0),7,Color("182932"));canvas.draw_circle(Vector2(x-2,-2),3,Color("c5d5d7"))
	if category=="machinegun":_metal(canvas,Rect2(-70,-110,130,220),Color("5b6955"))
	elif category=="shotgun":canvas.draw_line(Vector2(-420,31),Vector2(-155,31),Color("aebfb9"),10)
	if id in ["p90","aug"]:_metal(canvas,Rect2(90,-70,255,140),furniture)

static func _plain_parts(canvas:CanvasItem,entry:Dictionary)->void:
	for slot in Templates.ORDER:
		if not entry.get("attachments",{}).has(slot):continue
		var rect:Rect2=Templates.rect(entry,slot,"top");var color:=Color("607f89")
		var prism := GameCatalog.attachment_tier(str(entry.attachments[slot]))==GameCatalog.PRISM_ATTACHMENT_TIER
		if slot=="optic":
			_metal(canvas,rect,Color("233945"));canvas.draw_rect(Rect2(rect.position+Vector2(4,8),Vector2(10,rect.size.y-16)),Color("8acbd7"))
		elif slot=="magazine" and entry.attachments[slot]=="drum_mag":
			for side in [-1,1]:canvas.draw_circle(rect.get_center()+Vector2(0,side*48),48,Color("263d48"));canvas.draw_arc(rect.get_center()+Vector2(0,side*48),38,0,TAU,12,color,7)
		else:_metal(canvas,rect,color.darkened(.18))
		if slot=="laser":canvas.draw_circle(rect.position+Vector2(0,rect.size.y*.5),6,LaserSight.COLORS.get(LaserSight.installed_id(entry),Color.WHITE))
		if slot=="light":canvas.draw_line(rect.position,rect.position+Vector2(0,rect.size.y),Color("ffe3aa"),8)
		if prism:
			var stripe := Vector2(rect.size.x*.38,0)
			var center := rect.get_center()
			canvas.draw_line(center-stripe,center,Color("91efd6"),8)
			canvas.draw_line(center,center+stripe,Color("d3b3f0"),8)
