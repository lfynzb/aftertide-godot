extends RefCounted
## Assets and rules shared by night operations and the codex.

const ENEMY_NAMES := {"night_stalker":"潜影兽","night_witch":"烛影女巫","night_blade":"暮刃猎手"}
const ENEMY_COLORS := {"night_stalker":Color("b58af0"),"night_witch":Color("f8a36b"),"night_blade":Color("91d0dc")}
const TREASURES := {
	"night_lantern":["南瓜灯",3,1450,"金属提手上的蜡油还带着余温。"],
	"night_pumpkin":["恐怖南瓜",5,22000,"黑皮裂缝透出余烬，提起来却是凉的。"],
	"night_hat":["暗夜女巫帽",4,4600,"旧布帽内侧钉着一枚月牙扣。"],
	"night_candy":["糖果袋",2,500,"糖纸外留着一点烟熏味。"],
	"night_compass":["蚀夜罗盘",5,29000,"指针在黑暗中沉向地平线。"],
	"night_bell":["无月银铃",4,6900,"深紫晶石代替了原先的钟舌。"]
}
const CREATURE_TIERS := [["night_lantern","night_candy"],["night_hat","night_bell"],["night_compass","night_pumpkin"]]
const REGIONAL_GRADES := [3,4,5]
const DENSITY := .88
const SHOOTING_DISTANCE := 480.0
const Curios=preload("res://scripts/curio_relics.gd")

static func collectible_defs() -> Dictionary:
	var result := {}
	for id: String in TREASURES:
		var data: Array = TREASURES[id]
		result[id] = {"name":data[0],"kind":"collectible","rarity":data[1],"value":data[2],
			"desc":data[3],"zone":"all","hint":"夜间战区物资箱与夜行怪物。","size":[1,1],"night_only":true}
	return result

static func lamp(attachment: String) -> Vector2:
	# Range in world units; the second component is the cone half angle.
	return {"weapon_light":Vector2(390,.25),"wide_light":Vector2(510,.34),
		"spectral_light":Vector2(630,.37),"prism_light":Vector2(750,.42)}.get(attachment,Vector2.ZERO)

static func promote(entry: Dictionary, seed_value: int, depth: int) -> void:
	if entry.kind in ["gunner","elite","boss"]:return
	var roll := posmod((str(entry.spawn_id)+":night:"+str(seed_value)).hash(),100)
	if depth>=6 and roll<8:entry.kind="night_blade"
	elif roll<14:entry.kind="night_witch"
	elif roll<28:entry.kind="night_stalker"

static func rewards(seed_value: int, source: String, depth: int, map_id:String="") -> Array:
	var random := RandomNumberGenerator.new()
	random.seed=seed_value^absi((source+":night_loot").hash())
	var bonus: Array = []
	var chance: float = {"secure":.37,"signature":.48,"boss":.72,"creature":.20,"enemy":0.0}.get(source,.12)
	if random.randf()>=chance:return bonus
	var roll := random.randf()
	var rare := .025+float(depth)*.008
	var pool: Array = CREATURE_TIERS[2 if roll<rare else 1 if roll<.23 else 0]
	var treasure: String = pool[random.randi_range(0,pool.size()-1)]
	var grade:int=TREASURES[treasure][1]
	if Curios.BY_MAP.has(map_id) and grade in REGIONAL_GRADES and random.randf()<.45:
		treasure=Curios.BY_MAP[map_id][REGIONAL_GRADES.find(grade)][0]
	bonus.append({"id":treasure,"qty":1,"rarity":grade})
	return bonus

static func cast(enemy: Dictionary, power: float) -> Array:
	var kind: String = enemy.kind
	var aim: Vector2 = enemy.shot_dir
	var origin: Vector2 = enemy.pos
	var tint: Color = ENEMY_COLORS[kind]
	if kind=="night_witch":
		return [{"kind":"boss_blast","style":"night_flame","pos":enemy.aim_point,
			"velocity":Vector2.ZERO,"life":.74,"max":.74,"radius":57.0,"damage":15.0*power,
			"color":tint,"source_id":enemy.id}]
	var result := []
	var spread := [-.29,0.0,.29] if kind=="night_blade" else [0.0]
	for angle: float in spread:
		var direction := aim.rotated(angle)
		result.append({"kind":"night_sword","pos":origin+direction*20.0,"velocity":direction*(360.0 if kind=="night_blade" else 425.0),
			"life":1.55,"radius":6.0,"damage":(12.0 if kind=="night_blade" else 15.0)*power,"color":tint,
			"source_id":enemy.id,"tracking":.70 if kind=="night_blade" else 0.0,"aim_heading":direction.angle()})
	return result

static func steer(shot: Dictionary, player: Vector2, delta: float) -> void:
	if float(shot.tracking)<=0.0:return
	shot.tracking=maxf(0.0,float(shot.tracking)-delta)
	var velocity: Vector2 = shot.velocity
	var toward: Vector2 = (player-shot.pos).normalized()
	var angle := wrapf(toward.angle()-float(shot.aim_heading),-PI,PI)
	var target := float(shot.aim_heading)+clampf(angle,-.56,.56)
	shot.velocity=Vector2.from_angle(rotate_toward(velocity.angle(),target,1.20*delta))*velocity.length()

static func paint_blade(canvas: CanvasItem, point: Vector2, direction: Vector2, tint: Color) -> void:
	var side := direction.orthogonal()
	var tail := point-direction*17.0
	canvas.draw_line(tail-direction*29,point,Color(tint,.28),7.0,true)
	canvas.draw_colored_polygon(PackedVector2Array([point+direction*10,point+side*5,tail,point-side*5]),Color("241b35"))
	canvas.draw_polyline(PackedVector2Array([tail,point+side*5,point+direction*10,point-side*5,tail]),tint,1.8,true)
	canvas.draw_line(tail,point+direction*7,Color(tint.lightened(.47),.85),1.5,true)

static func paint_enemy(canvas: Node2D, entity: Dictionary, clock: float) -> void:
	var kind: String = entity.kind
	var point: Vector2 = entity.pos
	var aim: Vector2 = entity.get("facing",Vector2.DOWN)
	var tint: Color = ENEMY_COLORS[kind]
	preload("res://scripts/infected_art.gd").paint(canvas,entity,clock)
	var mirror := -1.0 if aim.x < 0 else 1.0
	if kind=="night_witch":
		for spark in 4:
			var age:=fposmod(clock*(.82+spark*.08)+spark*.27,1)
			var ember:=point+Vector2(mirror*(spark-1.5)*6.0+sin(age*4+spark)*2,-32-age*10)
			canvas.draw_line(ember,ember-Vector2(0,1.9),Color(tint,(1-age)*.78),1.25,true)
	elif kind=="night_blade" and float(entity.get("windup",0.0))>0.0:
		var blade_pos := point+Vector2(aim.x*17.0,-13+aim.y*8.0)
		paint_blade(canvas,blade_pos,aim.rotated(.45),tint)
	elif kind=="night_stalker" and float(entity.get("alert",0.0))>0:
		for wisp in 3:
			var age:=fposmod(clock*1.4+wisp/3.0,1)
			var trace:=point-aim*(5+age*19)-Vector2(0,6+age*3)
			canvas.draw_line(trace,trace-aim*4,Color(tint,sin(PI*age)*.46),1.3,true)
	if float(entity.get("windup",0.0))>0.0:
		var origin := point-Vector2(0,8)
		canvas.draw_arc(origin,17.0,clock*3.0,clock*3.0+PI*1.5,28,Color(tint,.85),2.0,true)
		if kind=="night_witch":
			canvas.draw_arc(entity.aim_point,38.0,0,TAU,30,Color(tint,.77),1.7,true)
		else:
			var warning_end: Vector2 = origin+entity.shot_dir*SHOOTING_DISTANCE
			canvas.draw_line(origin,warning_end,Color(tint,.26),1.6,true)
