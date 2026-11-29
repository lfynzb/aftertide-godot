extends RefCounted
## Permanent regional foundries. Room IDs survive doorway transitions and determine boss loot seeds.
const ArenaFloor := preload("res://scripts/forge_arena_floor.gd")
const Finale:=preload("res://scripts/forge_finale.gd")
const FIGURES:=preload("res://assets/world_lighthouse/forge_guardians.png")
const FLOOR_ATLAS:=preload("res://assets/world_lighthouse/forge_floors.png")
const FIXTURES:=preload("res://assets/world_lighthouse/forge_fixtures.png")
const WALL_FRAMES:=[Rect2(0,0,406,408),Rect2(407,0,371,408),Rect2(783,0,411,408),Rect2(1197,0,399,408),Rect2(1598,0,385,408)]
const COVER_FRAMES:=[Rect2(5,411,402,370),Rect2(423,411,344,370),Rect2(784,411,399,370),Rect2(1197,411,381,370),Rect2(1601,411,378,370)]
# Separate sprite extents: heavy chains and wings cross an equally spaced grid.
const FRAMES:=[
	Rect2(0,0,407,385), Rect2(418,0,362,385), Rect2(817,0,355,385), Rect2(1204,0,382,385), Rect2(1591,0,392,385),
	Rect2(0,389,405,404), Rect2(406,389,356,404), Rect2(785,389,398,404), Rect2(1184,389,400,404), Rect2(1610,389,325,404)
]
static var _floor_tiles:Dictionary={}
const ROOM_SIZE := Vector2(1640, 1260)
const FLOOR := Rect2(170,160,1300,940)
const ENTRY := Vector2(804,1002)
const RETURN_POINT := Vector2(804,1052)
const THRONE := Vector2(824,443)
const ZONES := ["dam","lab","harbor","hell","heaven"]
const SURFACE_REFERENCE := {"dam":"breaker","lab":"frost","harbor":"charger","hell":"satan","heaven":"michael"}
const OUTER_VITALITY := 1.10
const INNER_VITALITY := 1.15
const OUTER_DAMAGE := 24.0
const INNER_DAMAGE := 31.0
# Name, foundry, surface site, room control and telegraph colour.
const ROOMS := {
	"dam_forge_5":["波塞冬「闸卫」","坝体内部 · 一号调压厅","west_pump","检修柱旁通阀","76b4b2"],
	"dam_forge_10":["波塞冬「沉钟王」","坝体内部 · 沉钟室","control","沉钟泄潮索","92c7b4"],
	"lab_forge_5":["赫尔墨斯「双蛇」","零号样本库 · 风囊间","samples","压差泄流阀","a4c6b7"],
	"lab_forge_10":["赫尔墨斯「百息」","核心机房 · 备用肺阵列","server","备用肺回流管","a4d1ac"],
	"harbor_forge_5":["宙斯「执链者」","赤海号 · 吊链井","ship","绞盘绝缘开关","e3ad67"],
	"harbor_forge_10":["宙斯「百臂」","赤海号 · 压载舱","warehouse_b","压载电轨隔离器","f5c883"],
	"hell_forge_5":["赫淮斯托斯「独眼炉匠」","中央铸炉 · 冷砧作业间","foundry","应急冷砧","d58768"],
	"hell_forge_10":["赫淮斯托斯「铸日者」","中央铸炉 · 日心铸室","reactor","铸槽冷却阀","ecaf65"],
	"heaven_forge_5":["倪克斯「百眼」","裁决高塔 · 百眼镜廊","spire","影墙换相镜","b5a1c6"],
	"heaven_forge_10":["倪克斯「无冕星」","镜背内庭 · 失冠星殿","council","折影校正镜","cdc1e5"]
}
const FIELD_NOTES := {
	"dam_forge_5":["泄压横扫","导压管先震动。绕到检修柱背面躲浪，趁它收回闸臂输出。"],
	"dam_forge_10":["沉钟涨潮","先避开成对泄洪的纵渠，再从两股横潮的断口穿过。沉钟落下后水环向外扩，第一下避开后可以转回钟心。"],
	"lab_forge_5":["双囊对流","风囊从两侧向你当前位置喷流。预警固定后，侧移穿过两股气流的夹角。"],
	"lab_forge_10":["备用肺回流","跟踪供能管和双肺喷口。负压环之后中心会破裂。整轮结束前击中亮灯端，可阻断这次生命回流。"],
	"harbor_forge_5":["吊链落锤","链影锁住地板后离开落点。锤落时，绝缘肩板会短暂展开。"],
	"harbor_forge_10":["电轨换班","交错电轨亮起时换道，三只吊钩落向固定影标。纵轨送电后横闸会再次放电，绝缘货箱可以挡住来袭。"],
	"hell_forge_5":["砧裂","把锤影引到冷砧附近再闪开。锤头嵌入冷砧后，炉甲会延长开裂。"],
	"hell_forge_10":["日心浇铸","避开重锤落点和两侧裂纹，从三股浇流之间通过。长钳合拢后，原先留出的中缝会被第二锤砸中。"],
	"heaven_forge_5":["百眼横照","眼列扫过三条光带。沿换位的影墙躲入暗区，或藏到镜柱后。"],
	"heaven_forge_10":["昨日光路","脚步会留成下一轮光路。棱镜会改变射线方向。星环缺口朝向内庭，随后三束星光在原先的环心交汇。"]
}

const COVER := {
	"dam_forge_5":[Rect2(515,502,52,78),Rect2(920,577,62,72),Rect2(712,738,56,76)],
	"dam_forge_10":[],
	"lab_forge_5":[],
	"lab_forge_10":[],
	"harbor_forge_5":[],
	"harbor_forge_10":[Rect2(472,490,130,56),Rect2(936,701,146,55),Rect2(696,840,112,52)],
	"hell_forge_5":[],
	"hell_forge_10":[],
	"heaven_forge_5":[Rect2(475,490,52,135),Rect2(1062,648,52,132)],
	"heaven_forge_10":[]
}
const CONTROL_POINTS := [Vector2(596,654),Vector2(1024,589)]
const HIT_RAD := 28.0

static func room_id(zone:String,chapter:int) -> String:
	var room := "%s_forge_%d" % [zone,chapter]
	return room if ROOMS.has(room) else ""

static func boss_id(zone:String,chapter:int) -> String:
	var room := room_id(zone,chapter)
	return room + "_boss" if not room.is_empty() else ""

static func guardian_frame(room:String) -> Rect2:
	if not ROOMS.has(room):return Rect2()
	return FRAMES[ZONES.find(room.get_slice("_",0))+(5 if room.ends_with("_10") else 0)]

static func surface_reference(variant:String) -> String:
	var room := variant.trim_suffix("_boss")
	return SURFACE_REFERENCE[room.get_slice("_",0)] if variant.ends_with("_boss") and ROOMS.has(room) else ""

static func pool_scale(variant:String,tier:String) -> float:
	var reference:=surface_reference(variant)
	if reference.is_empty():return 1.0
	var vitality:=INNER_VITALITY if variant.ends_with("_10_boss") else OUTER_VITALITY
	return vitality*(3.0 if RaidCatalog.supports_boss_rebirth("boss",reference,tier) else 1.0)

static func heavy_armor(variant:String,tier:String,remaining_fraction:float) -> bool:
	return remaining_fraction<=2.0/3.0 and RaidCatalog.supports_boss_rebirth("boss",surface_reference(variant),tier)

static func armor_closed(enemy:Dictionary) -> bool:
	if not enemy.get("forge_layered_armor",false):return false
	if enemy.get("forge_armor_latched",false):return true
	var full:float=enemy.max_health+float(enemy.get("shield_max",0.0))
	var remaining:float=enemy.health+float(enemy.get("shield",0.0))
	return remaining<=full*2.0/3.0

static func base_attack_damage(variant:String) -> float:
	return INNER_DAMAGE if variant.ends_with("_10_boss") else OUTER_DAMAGE

static func profile(variant:String,tier:String="") -> Dictionary:
	var reference:=surface_reference(variant)
	if reference.is_empty():return {}
	var room:=variant.trim_suffix("_boss")
	var spec:Array=ROOMS[room]
	return {"name":spec[0],"color":spec[4],"radius":1540.0,"range":900.0,"health":float(RaidCatalog.BOSS_PROFILES[reference].health)*pool_scale(variant,tier)}

static func install_entrance(world,unlock_chapter:int) -> void:
	if not world.forge_room.is_empty() or world.zone_id not in ZONES: return
	for chapter:int in [5,10]:
		if chapter>unlock_chapter: continue
		var room := room_id(world.zone_id,chapter)
		var spec:Array=ROOMS[room]
		var id:=room+"_entrance"
		if not world.get_object(id).is_empty():continue
		for house:Dictionary in world.buildings:
			if house.id != world.zone_id+"_"+str(spec[2]): continue
			var bounds:Rect2=house.rect
			var point:Vector2=world._clear_spawn(Vector2(bounds.get_center().x+56,bounds.end.y+48))
			world._add_object(id,"forge_door",point,str(spec[1]))
			var door:Dictionary=world.get_object(id)
			door.room_id=room
			world.locations.append({"id":id,"label":"FORGE","name":spec[1],"pos":point})
			break
	world.map_revision+=1
	world.queue_redraw()

static func layout(world,room:String) -> void:
	var spec:Array=ROOMS[room]
	world.zone_name=spec[1]
	world.world_size=ROOM_SIZE
	world.spawn_position=ENTRY
	world.camp_position=ENTRY
	world.dock_rect=Rect2()
	world.raid_cover=COVER[room].duplicate()
	world.road_points=[PackedVector2Array([RETURN_POINT,Vector2(804,721),THRONE])]
	world.dungeon_rooms=[FLOOR]
	var id:=room+"_return"
	world._add_object(id,"forge_return",RETURN_POINT,"返回"+"地表")
	world.get_object(id).room_id=room
	world.locations.append({"id":id,"label":"FORGE","name":"返回地表","pos":RETURN_POINT})
	for index in CONTROL_POINTS.size():
		id=room+"_control_"+str(index)
		world._add_object(id,"forge_control",CONTROL_POINTS[index],str(spec[3])+" "+["A","B"][index])
		var lever:Dictionary=world.get_object(id)
		lever.control_id=index
		lever.room_id=room
	id=room+"_boss"
	world._spawns.append({"pos":THRONE,"kind":"boss","boss_variant":id,"spawn_id":id})
	world.locations.append({"id":id,"name":spec[0],"label":"BOSS","pos":THRONE,"variant":id})

static func _chamfer(rect:Rect2,cut:float) -> PackedVector2Array:
	var a:=rect.position
	var b:=rect.end
	return PackedVector2Array([Vector2(a.x+cut,a.y),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),Vector2(b.x,b.y-cut),Vector2(b.x-cut,b.y),Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),Vector2(a.x,a.y+cut)])

static func floor_outline(room:String,margin:float=0.0) -> PackedVector2Array:
	return ArenaFloor.outline(FLOOR,room,margin)

static func walkable(p:Vector2,radius:float,room:String) -> bool:
	return ArenaFloor.contains(FLOOR,room,p,radius)

static func paint_ground(c:Node2D,room:String) -> void:
	var region:=ZONES.find(room.get_slice("_",0))
	var tint:=Color(ROOMS[room][4])
	var metal:=Color("263740").lerp(tint,.19)
	c.draw_rect(Rect2(Vector2.ZERO,ROOM_SIZE),Color("111b21"))
	var perimeter:=floor_outline(room)
	c.draw_colored_polygon(perimeter,metal)
	var texture:=_floor_tile(region)
	if texture:
		var uv:=PackedVector2Array()
		for p:Vector2 in perimeter:uv.append(p/384.0)
		c.draw_polygon(perimeter,PackedColorArray([Color("c5c3b9")]),uv,texture)
	ArenaFloor.paint(c,room,tint,CONTROL_POINTS,_floor_tile(5))
	for margin:int in [0,10,18]:
		var outline:=floor_outline(room,margin)
		outline.append(outline[0])
		c.draw_polyline(outline,[metal.darkened(.42),metal.lightened(.15),metal][[0,10,18].find(margin)],6,true)
	for mount:Rect2 in ArenaFloor.wall_mounts(room):
		c.draw_texture_rect_region(FIXTURES,mount,WALL_FRAMES[region],Color("cfcec2"))

	for b:Rect2 in COVER[room]:
		c.draw_colored_polygon(_chamfer(Rect2(b.position+Vector2(4,6),b.size),6),Color("172321",.53))
		# Long cover is an assembly of two or three real fixtures, all on the collision footprint.
		var count:=ceili(maxf(1.0,b.size.y/(b.size.x*1.12)))
		var spacing:=b.size.y/float(count)
		for station in count:
			var shape:=Vector2(b.size.x+8,minf(b.size.x*.85+22,spacing+37))
			var feet:=Vector2(b.get_center().x,b.position.y+spacing*(station+1)+3)
			c.draw_texture_rect_region(FIXTURES,Rect2(feet-shape*Vector2(.5,1),shape),COVER_FRAMES[region])

static func _floor_tile(index:int) -> Texture2D:
	if _floor_tiles.is_empty():
		var source:=FLOOR_ATLAS.get_image()
		for i in 6:
			_floor_tiles[i]=ImageTexture.create_from_image(source.get_region(Rect2i(Vector2i(i%3,floori(i/3.0))*512,Vector2i(512,512))))
	return _floor_tiles[index]

static func _encode(p:Vector2) -> Array:return [p.x,p.y]
static func _point(p:Array) -> Vector2:return Vector2(float(p[0]),float(p[1]))

static func damage_factor(z:Dictionary) -> float:
	return 1.28 if z.get("forge_exposure",0.0)>0 else 1.0

static func _release_control(game,z:Dictionary,index:int,gun:String) -> String:
	if z.get("forge_timer",0.0)<=0.0:return "机械处于待机，等待下一次预警。"
	if z.get("forge_disabled",false):return "本轮循环已切断。"
	var key:=str(z.get("boss_variant","")).trim_suffix("_boss")
	var spec:Array=ROOMS[key]
	if index!=int(z.get("forge_sequence",1))%2:return "此端没有压力，观察另一端的脉冲灯。"
	z.forge_disabled=true
	z.forge_exposure=2.25
	if game.has_method("forge_note_mechanism"):game.forge_note_mechanism(str(z.id),gun)
	game._effect("shield_break",CONTROL_POINTS[index],Color(spec[4]),.55)
	game.audio.play_sfx("wing_latch",-13)
	return str(spec[3])+"已释放，护面展开。"

static func use_control(game,object:Dictionary) -> String:
	if object.get("room_id","")!=game.world.forge_room:return ""
	for z:Dictionary in game.zombies:
		if str(z.get("boss_variant",""))==game.world.forge_room+"_boss" and z.health>0:
			return _release_control(game,z,int(object.get("control_id",0)),"")
	return "机组已停。"

static func shoot_fixture(game,origin:Vector2,hit_end:Vector2,weapon_id:String) -> bool:
	var room:String=game.world.forge_room
	if room.is_empty() or origin.distance_squared_to(hit_end)<1.0:return false
	for z:Dictionary in game.zombies:
		if z.get("boss_variant","")!=room+"_boss" or z.get("health",0)<=0 or z.get("forge_timer",0.0)<=0 or z.get("forge_disabled",false):continue
		var index:=int(z.forge_sequence)%2
		var at:Vector2=CONTROL_POINTS[index]
		if Geometry2D.get_closest_point_to_segment(at,origin,hit_end).distance_squared_to(at)<=HIT_RAD*HIT_RAD:
			_release_control(game,z,index,weapon_id)
			return true
	return false

# A shape is a line with round ends. Identical lists drive hits, occlusion, and the tell.
static func _strip(a:Vector2,b:Vector2,radius:float) -> Array:
	return [a.x,a.y,b.x,b.y,radius]

static func cast_name(z:Dictionary) -> String:
	var move:=str(z.get("forge_move",""))
	if Finale.SCORES.has(move):return Finale.cast_name(move,int(z.get("forge_beat",0)))
	var room:=str(z.get("boss_variant","")).trim_suffix("_boss")
	var note:Array=FIELD_NOTES.get(room,[])
	return "" if note.is_empty() else str(note[0])

static func _shapes(z:Dictionary,room:String) -> Array:
	if Finale.SCORES.has(z.get("forge_move","")):
		return Finale.shapes(z,CONTROL_POINTS[int(z.forge_sequence)%2])
	# Preserve the original hazard of an active cast loaded from an earlier journey.
	var target:=_point(z.get("forge_target",[820,635]))
	var origin:Vector2=z.pos
	var seq:=int(z.get("forge_sequence",0))
	var cast_type:=int(z.get("forge_pattern",0))
	var shapes:Array=[]
	match room:
		"dam_forge_5":
			shapes.append(_strip(Vector2(208,target.y),Vector2(1428,target.y),55))
		"dam_forge_10":
			var lane:=clampi(floori((target.x-180)/327.0),0,3)
			shapes.append(_strip(Vector2(335+327*lane,234),Vector2(335+327*lane,1020),131))
			if cast_type==1:
				var other:=(lane+2)%4
				shapes.append(_strip(Vector2(335+327*other,234),Vector2(335+327*other,1020),131))
		"lab_forge_5":
			for i:int in [-1,1]:
				var from:=Vector2(820+i*482,404)
				shapes.append(_strip(from,from+from.direction_to(target)*970,40))
		"lab_forge_10":
			var side:=int(z.forge_sequence)%2
			shapes.append(_strip(CONTROL_POINTS[side],origin,49))
			shapes.append(_strip(target,target,85))
		"harbor_forge_5":
			shapes.append(_strip(target,target,109))
			shapes.append(_strip(origin,target,24))
		"harbor_forge_10":
			if cast_type==0:
				var x:=float([391,674,977,1237][clampi(roundi((target.x-391.0)/285),0,3)])
				shapes.append(_strip(Vector2(x,220),Vector2(x,1020),83))
				shapes.append(_strip(Vector2(x+192,220),Vector2(x+192,1020),32))
			else:
				shapes.append(_strip(target,target,104))
				shapes.append(_strip(target+Vector2(136,-112),target+Vector2(136,-112),72))
		"hell_forge_5":
			shapes.append(_strip(target,target,125))
		"hell_forge_10":
			if cast_type==0:
				shapes.append(_strip(origin,origin+origin.direction_to(target)*975,65))
			else:
				for i:int in [-1,1]:
					var across:=origin.direction_to(target).orthogonal()*115.0*i
					shapes.append(_strip(origin+across,target,46))
				shapes.append(_strip(target,target,79))
		"heaven_forge_5":
			for delta_y:int in [-150,0,150]:
				var y:=target.y+delta_y
				shapes.append(_strip(Vector2(212,y),Vector2(1425,y),28))
		"heaven_forge_10":
			var path:Array=z.get("forge_shadow_path",[])
			if path.size()<2:shapes.append(_strip(target,target,68))
			else:
				for i in range(1,path.size()):shapes.append(_strip(_point(path[i-1]),_point(path[i]),47))
	return shapes

static func _opening(z:Dictionary,time:float) -> void:
	z.forge_exposure=maxf(float(z.get("forge_exposure",0)),time)

static func _strike(game,z:Dictionary,room:String) -> void:
	var disabled:bool=z.get("forge_disabled",false)
	var target:=_point(z.get("forge_target",[820,635]))
	if room=="hell_forge_5" and (target.distance_to(CONTROL_POINTS[0])<=133 or target.distance_to(CONTROL_POINTS[1])<=133):
		_opening(z,5)
		game._effect("shield_break",z.pos,Color("87e8d4"),.7)
	if room=="lab_forge_10" and not disabled and z.get("forge_move","")=="":
		z.health=minf(z.max_health,z.health+.035*z.max_health)
	var move:=str(z.get("forge_move",""))
	var finale:=Finale.SCORES.has(move)
	var last_beat:=not finale or not Finale.has_followup(move,int(z.get("forge_beat",0)))
	if last_beat and room in ["dam_forge_5","dam_forge_10","harbor_forge_5"]:_opening(z,2.2)
	z.forge_flash=.5
	if disabled or (finale and z.get("forge_hit",false)):return
	var pos:Vector2=game.player_pos
	for sh:Array in _shapes(z,room):
		var a:=Vector2(sh[0],sh[1])
		var b:=Vector2(sh[2],sh[3])
		var closest:=a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(pos,a,b)
		if closest.distance_to(pos)>float(sh[4])+8:continue
		# Pillars and containers protect against pressure waves, eye beams and deck arcs.
		if room in ["dam_forge_5","harbor_forge_10","heaven_forge_5"] and not game._line_clear(z.pos,pos):continue
		if room=="heaven_forge_5" and pos.distance_to(_shelter(z))<=68:continue
		var power:float=float(game._enemy_combat_profile(z).damage_mult)*game._raid_enemy_damage_scale(z)
		if finale:z.forge_hit=true
		game._hurt_by_enemy(base_attack_damage(str(z.boss_variant))*power,-1,"vest",0,z.pos)
		break

static func _shelter(z:Dictionary) -> Vector2:
	var index:=int(z.get("forge_sequence",0))%2
	var left:Vector2=CONTROL_POINTS[0]-Vector2(50,0)
	var right:Vector2=CONTROL_POINTS[1]+Vector2(50,0)
	var advance:=1.0-float(z.get("forge_timer",0.0))/maxf(.25,float(z.get("phase_max",1.8)))
	return left.lerp(right,smoothstep(.0,.64,advance) if index==1 else 1.0-smoothstep(.0,.64,advance))

static func advance_boss(game,z:Dictionary,delta:float) -> bool:
	var room:=str(z.get("boss_variant","")).trim_suffix("_boss")
	if not ROOMS.has(room):return false
	if z.health<=0:return true
	if armor_closed(z) and not z.get("forge_armor_latched",false):
		z.forge_armor_latched=true
		game._effect("text",z.pos-Vector2(0,74),Color("f4cd87"),1.15,"护面闭锁")
		game.audio.play_sfx("wing_latch",-13)
	z.forge_exposure=maxf(0,float(z.get("forge_exposure",0))-delta)
	z.forge_flash=maxf(0,float(z.get("forge_flash",0))-delta)
	var pos:Vector2=game.player_pos
	var room10:=room.ends_with("_10")
	var active:=float(z.get("forge_timer",0.0))>0
	if room=="heaven_forge_10":
		z.forge_trace_time=float(z.get("forge_trace_time",0))-delta
		if float(z.forge_trace_time)<=0:
			var trail:Array=z.get("forge_path",[])
			trail.append(_encode(pos))
			if trail.size()>13:trail.pop_front()
			z.forge_path=trail
			z.forge_trace_time=.28
	if active:
		z.forge_timer=maxf(0,float(z.forge_timer)-delta)
		z.phase=z.forge_timer
		if z.forge_timer==0:
			_strike(game,z,room)
			var move:=str(z.get("forge_move",""))
			var low:bool=z.health<=.5*z.max_health
			if Finale.SCORES.has(move):
				var beat:=int(z.get("forge_beat",0))
				if not z.get("forge_disabled",false):
					if Finale.has_followup(move,beat):
						z.forge_beat=beat+1
						z.forge_flash=0.0
						_start_warning(game,z,Finale.warning(move,beat+1,low))
						return true
					if room=="lab_forge_10":
						z.health=minf(z.max_health,z.health+.035*z.max_health)
						game._effect("shield_hit",z.pos,Color("92d9a1"),.5)
				z.forge_cooldown=Finale.recovery(move,low)
			else:
				z.forge_cooldown=(2.05 if room10 else 2.55)-(.15 if low else 0.0)
			z.boss_action="idle"
		return true
	z.forge_cooldown=maxf(0,float(z.get("forge_cooldown",1.7))-delta)
	z.facing=Vector2(z.pos).direction_to(pos)
	if z.pos.distance_to(pos)>370 and game.world.forge_room==room:
		var path:Vector2=game._enemy_move_toward(z,pos,delta)
		z.pos=game._move(z.pos,path*(54.0 if room10 else 46.0)*delta,20)
	if z.forge_cooldown>0 or z.pos.distance_to(pos)>800:return true
	z.forge_sequence=int(z.get("forge_sequence",0))+1
	z.forge_pattern=int(z.forge_sequence)%2
	z.forge_disabled=false
	z.forge_target=_encode(pos)
	z.forge_shadow_path=z.get("forge_path",[]).duplicate(true)
	z.boss_action="forge_cast"
	if room10:
		z.forge_move=Finale.next_move(room,int(z.forge_sequence))
		z.forge_beat=0
		z.forge_hit=false
		z.forge_origin=_encode(z.pos)
		_start_warning(game,z,Finale.warning(z.forge_move,0,z.health<=.5*z.max_health))
	else:
		_start_warning(game,z,1.80 if z.health>.5*z.max_health else 1.60)
	return true

static func _start_warning(game,z:Dictionary,seconds:float) -> void:
	z.forge_timer=seconds
	z.phase_max=seconds
	z.phase=seconds
	var room:=str(z.boss_variant).trim_suffix("_boss")
	var cue:="wing_latch"
	if z.get("forge_move","")!="":
		if room=="dam_forge_10":cue="sluice_bell"
		if room=="harbor_forge_10":cue="crane_horn"
	game.audio.play_sfx(cue,-16)

static func _paint_strips(c:CanvasItem,z:Dictionary,room:String,tint:Color) -> void:
	if z.get("forge_timer",0.0)<=0 and z.get("forge_flash",0.0)<=0:return
	var hit:=float(z.get("forge_flash",0.0))>0.0
	var progress:=1.0-float(z.get("forge_timer",0.0))/maxf(.25,float(z.get("phase_max",1.0)))
	var color:=tint.lerp(Color("ffbc8b"),.54)
	if room.begins_with("harbor_"):color=Color("e3fc78")
	if room.begins_with("hell_"):color=Color("ff8b60")
	if z.get("forge_disabled",false):color=Color("92e0c9")
	var keyline:=Color("0e1720",.84)
	if int(z.get("forge_beat",0))>0 and progress<.18 and not z.get("forge_disabled",false):
		var previous:=z.duplicate()
		previous.forge_beat-=1
		var afterglow:=Color(tint.lightened(.25),(.18-progress)*1.2)
		for shape:Array in _shapes(previous,room):
			var first:=Vector2(shape[0],shape[1])
			var last:=Vector2(shape[2],shape[3])
			c.draw_circle(first,shape[4],afterglow)
			if first!=last:
				c.draw_line(first,last,afterglow,shape[4]*2,true)
				c.draw_circle(last,shape[4],afterglow)
	for sh:Array in _shapes(z,room):
		var a:=Vector2(sh[0],sh[1])
		var b:=Vector2(sh[2],sh[3])
		var radius:=float(sh[4])
		var inside:=Color(color,.34 if hit else .115+progress*.105)
		if a.is_equal_approx(b):
			c.draw_circle(a,radius,inside)
			c.draw_arc(a,radius,0,TAU,48,keyline,6,true)
			c.draw_arc(a,radius,0,TAU,48,Color(color,.97),3,true)
			c.draw_arc(a,maxf(3,radius*progress),0,TAU,48,Color(color,.51),2,true)
		else:
			var heading:=a.direction_to(b).angle()
			var normal:=a.direction_to(b).orthogonal()*radius
			# Collision includes these end caps. Join short ring and trail segments without bright seams.
			var segment_join:=a.distance_squared_to(b)<75.0*75.0
			for end:int in [0,1]:
				var point:=a if end==0 else b
				var start:=heading+(PI*.5 if end==0 else -PI*.5)
				var fan:=PackedVector2Array([point])
				for j in 13:fan.append(point+Vector2.from_angle(start+PI*j/12.0)*radius)
				c.draw_colored_polygon(fan,inside)
				if not segment_join:
					c.draw_arc(point,radius,start,start+PI,14,keyline,5,true)
					c.draw_arc(point,radius,start,start+PI,14,Color(color,.95),2,true)
			c.draw_colored_polygon(PackedVector2Array([a-normal,b-normal,b+normal,a+normal]),inside)
			for sign_value in [-1,1]:
				c.draw_line(a+normal*sign_value,b+normal*sign_value,keyline,5,true)
				c.draw_line(a+normal*sign_value,b+normal*sign_value,Color(color,.94),2.5,true)
			var length:=a.distance_to(b)
			if length>190 and not z.get("forge_disabled",false):
				var direction:=a.direction_to(b)
				var flank:=direction.orthogonal()*minf(11.0,radius*.42)
				var count:=maxi(2,roundi(length/150.0))
				for i in count:
					var advance:=(i+progress*.82+.08)/float(count)
					var tip:=a.lerp(b,advance)
					var rear:=tip-direction*7
					var chevron:=PackedVector2Array([rear-flank,tip,rear+flank])
					c.draw_polyline(chevron,keyline,4,true)
					c.draw_polyline(chevron,Color(color.lightened(.27),.85),2,true)
			if hit:c.draw_line(a,b,Color(color,.52),5,true)
	var control:Vector2=CONTROL_POINTS[int(z.get("forge_sequence",0))%2]
	c.draw_arc(control,26,0,TAU,28,Color("ffd491"),3,true)
	if Finale.SCORES.has(z.get("forge_move","")) and not z.get("forge_disabled",false):
		Finale.paint_signal(c,z,room,control,progress,color,hit)
	if room=="heaven_forge_5":
		var shelter:=_shelter(z)
		c.draw_circle(shelter,67,Color("1c2439",.8))
		c.draw_arc(shelter,68,0,TAU,32,Color("dbdae5"),2,true)

static func _pose_vertex(uv:Vector2,zone:String,large:bool,phase:float,gait:float,cast:float,clock:float)->Vector2:
	var side:=2.0*smoothstep(.37,.63,uv.x)-1.0
	var arm:=smoothstep(.15,.4,absf(uv.x-.5))*(1.0-smoothstep(.73,.95,uv.y))
	var leg:=smoothstep(.55,.98,uv.y)
	var torso:=1.0-smoothstep(.64,.94,uv.y)
	var rise:=sin(cast*PI*.88)
	var motion:=Vector2(side*cos(phase)*leg*1.4*gait+rise*torso*2.0,
		(side*sin(phase)*gait*3.0)*leg + (sin(clock*2.2)*1.15-2.0*rise)*torso)
	match zone:
		"dam":motion+=Vector2(side*rise*4,cos(clock*2.8+uv.y*3)*.6+rise*2)*arm
		"lab":motion+=Vector2(side*(sin(clock*2.1+uv.y*2)*1.5+rise*5),cos(clock*2.1+side)*1.6-rise*3)*arm
		"harbor":motion+=Vector2(side*rise*3.8,(-5.0*rise+sin(clock*3.1+side)*1.1) if large else side*(rise*6.0+sin(phase)*gait))*arm
		"hell":motion+=Vector2(side*(rise*3.6+sin(phase)*gait),-rise*(9+side*3))*arm
		"heaven":motion+=Vector2(side*(rise*5+sin(clock*1.8+uv.y)),sin(clock*2.0+side)*1.5)*arm
	return motion

static func paint_boss(c:Node2D,z:Dictionary,clock:float) -> bool:
	var id:=str(z.get("boss_variant",""))
	var room:=id.trim_suffix("_boss")
	if not id.ends_with("_boss") or not ROOMS.has(room):return false
	var zone:=room.get_slice("_",0)
	var large:=room.ends_with("_10")
	var frame:=guardian_frame(room)
	var height:=123.0 if large else 112.0
	var size:=frame.size*(height/frame.size.y)
	var pos:Vector2=z.pos
	var flip:float=1.0 if Vector2(z.get("facing",Vector2.RIGHT)).x>=0 else -1.0
	var cast:=float(z.get("visual_cast",0.0))
	if z.get("forge_timer",0)>0:cast=1-clampf(z.forge_timer/maxf(.1,float(z.get("phase_max",1.5))),0,1)
	var gait:=float(z.get("gait_weight",0.0))
	var phase:=float(z.get("gait_phase",clock*4))
	var tint:=Color(ROOMS[room][4])
	_paint_strips(c,z,room,tint)
	c.draw_set_transform(pos,0,Vector2(1,.3))
	c.draw_circle(Vector2.ZERO,39,Color("141e23",.52))
	var hover:=sin(clock*1.8)*2+3 if zone=="heaven" else 0.0
	c.draw_set_transform(pos-Vector2(0,hover),0,Vector2(flip,1))
	if armor_closed(z):
		var shield_color:=Color("86cdbd") if z.get("forge_exposure",0.0)>0 else Color("f4cd87")
		for direction in [-1,1]:
			var tip:=Vector2(direction*size.x*.42,-height*.62)
			var plate:=PackedVector2Array([tip+Vector2(direction*-4,7),tip,tip+Vector2(direction*-3,-12)])
			c.draw_polyline(plate,Color(shield_color,.82),2.5,true)
	var mesh:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var ink:=PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE,Color.WHITE])
	if float(z.get("forge_exposure",0.0))>0:
		ink.fill(Color("daffef"))
	var subdivisions:=Vector2i(5,6)
	for y in range(subdivisions.y+1):
		for x in range(subdivisions.x+1):
			var uv:=Vector2(float(x)/subdivisions.x,float(y)/subdivisions.y)
			mesh.append((uv-Vector2(.5,.97))*size+_pose_vertex(uv,zone,large,phase,gait,cast,clock))
			uvs.append((frame.position+uv*frame.size)/Vector2(FIGURES.get_size()))
	for y in subdivisions.y:
		for x in subdivisions.x:
			var i:=y*(subdivisions.x+1)+x
			var j:=i+subdivisions.x+1
			var verts:=PackedVector2Array([mesh[i],mesh[i+1],mesh[j+1],mesh[j]])
			var tex:=PackedVector2Array([uvs[i],uvs[i+1],uvs[j+1],uvs[j]])
			c.draw_primitive(verts,ink,tex,FIGURES)
	c.draw_set_transform(Vector2.ZERO)
	return true
