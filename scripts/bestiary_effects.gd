extends "res://scripts/actors.gd"
## An isolated playback board. Its shots and hazards use the actual battlefield painters.
const Guide=preload("res://scripts/field_archive.gd")
const Deep=preload("res://scripts/depth_infected.gd")
const Enc=preload("res://scripts/depth_encounters.gd")
const Special=preload("res://scripts/raid_special_infected.gd")
const Ghost=preload("res://scripts/raid_ghost.gd")
const Cast=preload("res://scripts/raid_boss_cast.gd")
const EncounterArt=preload("res://scripts/depth_encounter_art.gd")
const NATIVE={"spitter":"酸液投射","screamer":"尖啸","stalker":"突袭","crawler":"扑击","volatile":"爆囊","brute":"重跃",
	"binder":"束缚索","bombardier":"腐爆投射","herald":"疫群号令","flamer":"火焰扇面","demon":"熔翼光波","angel":"圣翼光波",
	"gunner":"枪口射击","elite":"枪口射击",RaidCatalog.ACE_KIND:"枪口射击","ghost":"隐现斩击"}
var species:=""
var age:=0.0
var moving_preview:Dictionary
var stage_actor:Dictionary
var signature
const CYCLE:=3.6

class Space extends RefCounted:
	func is_walkable(_p:Vector2,_r:float)->bool:return true
	func _view_bounds(_margin:float)->Rect2:return Rect2(-1000,-1000,2000,2000)

class Display extends Node:
	var world:=Space.new()
	var player_pos:=Vector2(65,0)
	var projectiles:Array=[]
	var zombies:Array=[]
	var clock:=0.0
	var game_mode:="extraction"
	func forge_fixture_visible(_enemy:Dictionary)->bool:
		return false

static func feature(id:String)->String:
	if Guide.Foundries.FIELD_NOTES.has(id.trim_suffix("_boss")):return Guide.Foundries.FIELD_NOTES[id.trim_suffix("_boss")][0]
	if Guide.BOSSES.has(id):return "首领招式"
	if id==Deep.MAGIC:return "魔音共振"
	if Deep.ATTRIBUTES.has(id):return "变种异能"
	if Special.ATTACKS.has(id):return "投射技能"
	if NightRaid.ENEMY_NAMES.has(id):return "夜战异能"
	if Enc.HINTS.has(id):return {"mist_spitter":"毒雾投射","bloom_mender":"治愈领域","hollow_core":"塌缩引力井","string_keeper":"牵丝唤熊","shield_guard":"光盾偏折"}.get(id,"战区异能")
	return str(NATIVE.get(id,""))

func _ready()->void:
	game=Display.new();add_child(game)
	font=ThemeDB.fallback_font
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_restart()
	set_process(true)

func _restart()->void:
	age=0.0;game.projectiles.clear();game.zombies.clear()
	stage_actor={"id":"preview","kind":species,"pos":Vector2(-54,0),"health":100.0,"max_health":100.0,"alert":1.0,"windup":.7,
		"shot_dir":Vector2.RIGHT,"facing":Vector2.RIGHT,"aim_point":game.player_pos,"boss_action":"idle","phase_max":1.0,"phase":0.0}
	if species in Guide.BOSSES:
		stage_actor.kind="boss";stage_actor.boss_variant=species;stage_actor.pos=Vector2(-55,0)
		stage_actor.boss_action=Guide.Baselines.boss_action(species,200.0,1)
		if Cast.FIELD_PATTERNS.has(species):
			signature=Cast.new()
			signature.begin(species,"",5,0,Vector2.ZERO,game.player_pos,1,210,game.world.is_walkable)
	if species=="flamer":
		var outline:=PackedVector2Array([stage_actor.pos])
		for n in 9:outline.append(stage_actor.pos+Vector2.RIGHT.rotated(lerpf(-.44,.44,n/8.0))*256)
		stage_actor.fire_warning_points=outline
	moving_preview.clear()
	if species == Enc.MASTER:
		moving_preview = {"kind":Enc.BEAR,"pos":Vector2(12,7),"facing":Vector2.RIGHT}
	elif species == Deep.MAGIC:
		moving_preview = {"kind":"runner","pos":Vector2(12,7),"facing":Vector2.RIGHT,"alert":1.0}
	game.zombies.append(stage_actor)

func _emit() -> void:
	if Guide.Foundries.ROOMS.has(species.trim_suffix("_boss")):return
	var e:=stage_actor
	var aim:Vector2=e.facing
	if species in Guide.BOSSES:
		game.projectiles.append_array(Guide.Baselines.regional_spell(e,game.player_pos,1.0,game.world.is_walkable))
	elif Deep.ATTRIBUTES.has(species):Deep.cast(game,e,1.0)
	elif NightRaid.ENEMY_NAMES.has(species):game.projectiles.append_array(NightRaid.cast(e,1.0))
	elif Special.ATTACKS.has(species):game.projectiles.append(Special.throw_projectile(e,1.0))
	elif species==Enc.CORE or species==Enc.MEDIC:
		var healing:=species==Enc.MEDIC
		game.projectiles.append({"kind":Enc.FIELD if healing else Enc.WELL,"pos":Vector2.ZERO,"radius":Enc.FIELD_RADIUS if healing else Enc.PULL_RADIUS,"life":4.0 if healing else 2.0,"pulse":.65})
	elif species==Enc.BLINDER or species in ["spitter","gunner","elite",RaidCatalog.ACE_KIND,"binder"]:
		game.projectiles.append({"kind":{Enc.BLINDER:Enc.TOXIN,"spitter":"acid","binder":"tether"}.get(species,"bullet"),"pos":e.pos,"velocity":aim*190,"radius":6,"life":1.55,"color":Color("a6d45c") if species=="spitter" else Color("c5afd5") if species=="binder" else Color("f1c481")})
	elif species in ["angel","demon"]:
		var holy:=species=="angel"
		for side in [-1,0,1]:game.projectiles.append({"kind":"holy_wave" if holy else "hell_wave","pos":e.pos,"velocity":aim.rotated(side*(.44 if holy else .34))*195,"radius":12,"life":1.7,"color":Color("eae2ae") if holy else Color("ed8954")})
	elif species in ["volatile","bombardier","brute"]:
		var centers:Array=[Vector2.ZERO] if species!="bombardier" else [Vector2.ZERO,Vector2(-90,55),Vector2(90,55)]
		for p:Vector2 in centers:game.projectiles.append({"kind":"boss_blast","pos":p,"radius":95.0 if species=="volatile" else 104.0 if species=="brute" else 58.0,"life":1.1,"max":1.1,"color":Color("ddb182"),"warning_label":false})

func _process(delta:float)->void:
	var before:=age
	age+=minf(delta,.1)
	if age>=CYCLE:_restart();before=0.0
	game.clock+=minf(delta,.1)
	if before<.72 and age>=.72:_emit()
	stage_actor.windup=maxf(0,.72-age)
	stage_actor.phase=maxf(.0,.72-age) if species in Guide.BOSSES else .0
	if species=="charger":
		stage_actor.pos=Vector2(-55+smoothstep(.72,1.4,age)*230,0)
		stage_actor.charge_time=maxf(0.0,1.4-age) if age>.72 else 0.0
	if species in ["depth_wolf","crawler","stalker"]:
		stage_actor.pos = Vector2(-54 + smoothstep(.72,1.04,age)*116.0,0)
	if species == Enc.MASTER:
		moving_preview.pos = Vector2(12+clampf(age-.7,0,1.2)*80,7)
		moving_preview.windup = clampf(2.32-age,0.0,Enc.BEAR_WINDUP) if age>=1.92 else 0.0
		moving_preview.bear_swing = clampf(2.32+Enc.BEAR_SWING_TIME-age,0.0,Enc.BEAR_SWING_TIME) if age>=2.32 else 0.0
	elif species == Deep.MAGIC:
		moving_preview.pos = Vector2(12+fposmod(age,2.4)*24,7)
	if not moving_preview.is_empty():
		preload("res://scripts/enemy_gait.gd").sample(moving_preview,game.clock)
	preload("res://scripts/enemy_gait.gd").sample(stage_actor,game.clock)
	if species=="seraph" and age>=.72 and age<1.53 and (before<.72 or floori((age-.72)/.16)>floori((before-.72)/.16)):
		for side in [-1,1]:
			var heading:=Vector2.RIGHT.rotated((-.3+minf(1.0,(age-.72)/.8)*.6)*side)
			game.projectiles.append({"kind":"boss_energy","pos":stage_actor.pos+Vector2.DOWN*side*20,"velocity":heading*520,"life":1.3,"radius":7,"color":Color(RaidCatalog.boss_profile(species).color)})
	if signature:signature.advance(minf(delta,.1),game.player_pos,game.player_pos,Vector2.INF)
	for shot:Dictionary in game.projectiles:
		shot.life-=minf(delta,.1)
		shot.pos+=Vector2(shot.get("velocity",Vector2.ZERO))*minf(delta,.1)
		if shot.kind==Enc.FIELD:shot.pulse=fposmod(float(shot.pulse)-delta,1.0)
		if shot.kind=="depth_snowball":Deep.track_snowball(shot,game.player_pos,minf(delta,.1))
	game.projectiles=game.projectiles.filter(func(f):return f.life>0)
	queue_redraw()

func _combat_label(_canvas:Node2D,_p:Vector2,_label:String,_color:Color,_size:int=13)->void:pass

func _draw()->void:
	if not is_instance_valid(game) or stage_actor.is_empty():return
	var room:=species.trim_suffix("_boss")
	if Guide.Foundries.ROOMS.has(room):
		var state:Dictionary={"pos":Guide.Foundries.THRONE,"phase_max":1.55,"forge_target":[864,640],
			"forge_timer":maxf(0,1.55-age),"forge_flash":maxf(0,2.2-age) if age>=1.55 else 0.0,
			"forge_pattern":floori(game.clock/CYCLE)%2,"forge_sequence":floori(game.clock/CYCLE)+1,
			"forge_shadow_path":[[700,670],[760,670],[860,630],[950,700],[1010,685]]}
		draw_set_transform(-Vector2(820,639)*.54,0,Vector2(.54,.54))
		Guide.Foundries._paint_strips(self,state,room,Color(Guide.Foundries.ROOMS[room][4]))
		draw_set_transform(Vector2.ZERO)
		return
	if signature:
		signature.paint(self)
		return
	if species=="charger":BossModel.paint(self,stage_actor,game.clock)
	elif species==Enc.GUARD:
		_draw_combat_effect({"kind":"shield_hit","pos":Vector2.ZERO,"direction":Vector2.RIGHT,"color":Color("91e9e3")},1.0-fposmod(age,1.0))
	elif species==Enc.MASTER:
		EncounterArt.paint(self,stage_actor,game.clock)
		if age>.68:EncounterArt.paint(self,moving_preview,game.clock)
	elif species==Deep.MAGIC:
		var caster:=stage_actor.duplicate()
		caster.alert=0.0
		DepthArt.paint_magic_aura(self,caster.pos,game.clock,120.0)
		DepthArt.paint(self,caster,game.clock)
		InfectedArt.paint(self,moving_preview,game.clock*Deep.MAGIC_PACE)
	elif species=="ghost":
		var e:=stage_actor.duplicate()
		e.pos=Vector2.ZERO;e.ghost_phase="rising" if age<.75 else "solid" if age<2.8 else "fading"
		e.ghost_left=.75-age if age<.75 else CYCLE-age;e.ghost_swing=clampf(1.9-age,0,.64) if age>1.26 else 0.0
		Ghost.paint(self,e,game.clock)
	elif species=="depth_wolf" or species in ["crawler","stalker"]:
		if species=="depth_wolf":DepthArt.paint(self,stage_actor,game.clock)
		else:InfectedArt.paint(self,stage_actor,game.clock)
	elif species=="flamer" and age>=.72 and age<1.35:
		_draw_fire_fan(self,stage_actor.fire_warning_points,1.0,true)
	elif species in ["herald","screamer"] and age>=.72 and age<1.65:
		var progress:=clampf((age-.72)/.93,0,1)
		if species == "screamer":
			InfectedArt.shockwave(self,"scream",Vector2.ZERO,Color("d5a6bb"),1.0-progress)
		else:
			draw_arc(Vector2.ZERO,330.0*progress,0,TAU,48,Color("d5a6bb",1-progress),3,true)
	_draw_boss_warnings(self)
	_draw_projectiles()

func fit(area:Control)->void:
	var large:=species in Guide.BOSSES or species in [Enc.CORE,Enc.MEDIC,"herald"]
	var extent:=Vector2(740,480) if species in Guide.BOSSES else Vector2(400,300) if large else Vector2(360,190)
	var zoom:=minf(area.size.x/extent.x,area.size.y/extent.y)
	scale=Vector2.ONE*zoom
	position=area.size*.5
