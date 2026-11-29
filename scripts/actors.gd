extends Node2D
var game: Node
var font: Font
var visual_draw_usec: int = 0
var _warning_layer: Node2D
var _held_art_signatures:Dictionary={}
var _remote_players:Array=[]
var pet_follower:=preload("res://scripts/pet_follower.gd").new()
var _last_player_position := Vector2.INF
var _player_travel := Vector2.ZERO
const WorkshopGear := preload("res://scripts/raid_workshop_gear.gd")
const LaserSight:=preload("res://scripts/weapon_laser.gd")
var _laser_cache_id := ""
var _laser_cache_time := -1000
var _laser_cache_pos := Vector2.INF
var _laser_cache_aim := Vector2.ZERO
var _laser_cache_length := 0.0
var _laser_cache_reach := 0.0
const HeldArt=preload("res://scripts/held_weapon_art.gd")
const HeldAssets=preload("res://scripts/weapon_assets.gd")
const MeleeArt=preload("res://scripts/melee_art.gd")
const MeleeFX=preload("res://scripts/melee_fx.gd")
const DivineArt=preload("res://scripts/operator_weapon_art.gd")
const FieldArt=preload("res://scripts/operator_field_art.gd")
const ElementalArt = preload("res://scripts/elemental_art.gd")
const DepthArt = preload("res://scripts/depth_infected_art.gd")
const InfectedArt=preload("res://scripts/infected_art.gd")
const NightRaid = preload("res://scripts/night_raid.gd")
const BossModel=preload("res://scripts/boss_model_art.gd")
const BossReinforcements=preload("res://scripts/boss_reinforcements.gd")

class WarningLayer extends Node2D:
	var host: Node2D
	func _draw():
		if is_instance_valid(host) and not host.game.is_boss_challenge():
			host._draw_extraction_zone(self)
			host._draw_boss_warnings(self)

func _process(_delta:float)->void:
	if game==null or game.state==null:return
	pet_follower.step(game,_delta)
	var position: Vector2 = game.player_pos
	var movement := position - _last_player_position
	if _last_player_position.is_finite() and movement.length_squared() > 0.0001 and movement.length_squared() < 2500.0:
		_player_travel = movement.normalized()
	elif not game.moving:
		_player_travel = Vector2.ZERO
	_last_player_position = position
	var network=game.get("coop")
	_remote_players=network.combat.remote_entities(_delta) if is_instance_valid(network) and network.active_raid() else []
	for slot in ["weapon","secondary"]:
		var weapon:Dictionary=game.state.get_equipped(slot)
		var signature:String=HeldAssets.model_key(weapon,"top")
		if signature!=str(_held_art_signatures.get(slot,"")) or (not weapon.get("weapon_skin",{}).is_empty() and not HeldAssets._models.has(signature)):
			_held_art_signatures[slot]=signature;HeldArt.prepare(weapon)
	for player in _remote_players:
		var weapon:Dictionary=player.get("gear",{}).get("weapon",{})
		var key:String="peer_%d"%int(player.peer_id);var signature:String=HeldAssets.model_key(weapon,"top")
		if signature!=str(_held_art_signatures.get(key,"")) or (not weapon.get("weapon_skin",{}).is_empty() and not HeldAssets._models.has(signature)):
			_held_art_signatures[key]=signature;HeldArt.prepare(weapon)
	# Room population is bounded to four; remove stale peer signatures on departure.
	for key in _held_art_signatures.keys():
		if str(key).begins_with("peer_") and not _remote_players.any(func(p):return "peer_%d"%int(p.peer_id)==key):_held_art_signatures.erase(key)

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	font=load("res://assets/NotoSansCJKsc-Regular.otf")
	_warning_layer=WarningLayer.new();_warning_layer.host=self;_warning_layer.z_index=16
	add_child(_warning_layer)

func _draw():
	if game==null: return
	var visual_begin := Time.get_ticks_usec()
	if is_instance_valid(_warning_layer):_warning_layer.queue_redraw()
	var view:Rect2=game.world._view_bounds(140)
	draw_set_transform(Vector2.ZERO)
	var challenge: bool = game.is_boss_challenge()
	if not challenge:
		preload("res://scripts/forge_tasks.gd").paint_defense(self,game)
		_draw_raid_markers()
		_draw_boss_territories()
		_draw_base_station_status()
	for corpse in game.corpses:
		if not view.has_point(corpse.pos): continue
		draw_set_transform(corpse.pos,corpse.angle)
		if InfectedArt.paint_corpse(self,str(corpse.kind)):continue
		draw_rect(Rect2(-20,-8,36,16),Color("343d39"))
		draw_rect(Rect2(-8,-5,16,12),Color("67584d"))
		draw_rect(Rect2(12,-5,9,9),Color("788474"))
		draw_rect(Rect2(-20,5,18,4),Color("613f3d"))
	draw_set_transform(Vector2.ZERO)
	for drop in game.drops:
		var p:Vector2=drop.pos
		if not view.has_point(p): continue
		var pulse=sin(game.clock*3)*2
		draw_circle(p,12,Color(0.8,0.7,0.4,0.08))
		draw_rect(Rect2(p+Vector2(-5,-8+pulse),Vector2(10,8)),Color("d5bb85"))
		draw_rect(Rect2(p+Vector2(-3,-6+pulse),Vector2(6,4)),Color("e9d9ab"))
		draw_line(p+Vector2(0,-19+pulse),p+Vector2(0,-14+pulse),Color("e8c979"),2)
	if not challenge:_draw_loot_beacons()
	var sorted:Array=[]
	game.world.combat_visual_focus.clear()
	for z in game.zombies:
		if challenge and game.boss_challenge_run.intangible_boss() and game.boss_challenge_run.is_target(z):continue
		if z.health>0 and view.has_point(z.pos):
			preload("res://scripts/enemy_gait.gd").sample(z,game.clock)
			sorted.append(z)
			if z.kind in ["boss","demon","angel"] and (z.get("alert",0)>0 or z.get("leashing",false)):game.world.combat_visual_focus.append(z.pos)
	sorted.append({"kind":"player","pos":game.player_pos,"facing":game.player_facing})
	if not pet_follower.id.is_empty() and game.in_raid and not challenge and view.has_point(pet_follower.position):
		sorted.append({"kind":"pet","pos":pet_follower.position})
	for player in _remote_players:
		if view.has_point(player.pos):sorted.append(player)
	if game.world.zone_id=="hometown" and game.state.flags.get("family_reunited",false):
		var home:Dictionary=game._object_by_type("family_door")
		if not home.is_empty():
			for index in range(2):
				sorted.append({"kind":"father" if index==0 else "mother","pos":home.pos+Vector2(-24+index*46,36),"facing":Vector2.DOWN,"health":100,"max_health":100,"alert":0})
	sorted.sort_custom(func(a,b):return a.pos.y<b.pos.y)
	for entity in sorted:
		if entity.kind=="pet":pet_follower.paint(self,game.raid_night)
		else:_draw_character(entity)
	draw_set_transform(Vector2.ZERO)
	_draw_remote_operator_effects(view)
	_draw_projectiles()
	for effect in game.effects:
		if not view.has_point(effect.pos) and not view.has_point(effect.get("end",effect.pos)):
			if effect.kind!="elemental_thunder" or not view.intersects(Rect2(effect.pos,Vector2.ZERO).expand(effect.get("end",effect.pos)).grow(8)):continue
		var alpha=clampf(effect.life/maxf(float(effect.max),0.001),0,1)
		var c:Color=effect.get("color",Color.WHITE)
		c.a=alpha
		var visual_from:Vector2=effect.get("visual_from",effect.pos)
		match effect.kind:
			"ghost_disperse":
				preload("res://scripts/raid_ghost.gd").disperse(self,effect.pos,alpha)
			"zombie_fire":
				var outline:PackedVector2Array=effect.get("outline",PackedVector2Array())
				_draw_fire_fan(self,outline,alpha,true)
			"boss_phase":
				draw_arc(effect.pos,35+(1-alpha)*80,0,TAU,40,Color(c,alpha*0.7),3)
				for i in range(12):
					var dir:=Vector2.from_angle(i*TAU/12);draw_line(effect.pos+dir*(25+(1-alpha)*70),effect.pos+dir*(32+(1-alpha)*90),c,2)
			"divine_echo":
				var offset: Vector2 = effect.pos+Vector2(0,-11)
				var reach := lerpf(9.0,36.0,1.0-alpha)
				for side in [-1.0,1.0]:
					var wing: Vector2 = offset+Vector2(float(side)*reach,0)
					draw_line(wing+Vector2(-4,-8),wing+Vector2(4,8),c,3,true)
					draw_line(wing+Vector2(4,-8),wing+Vector2(-4,8),Color("fff1ce",alpha),2,true)
				draw_arc(offset,reach,0.0,TAU,22,Color(c,alpha*.5),2,true)
			"rally":draw_arc(effect.pos,330*(1-alpha),0,TAU,40,Color(c,alpha*0.55),3)
			"tether_hit":
				draw_arc(effect.pos,30,0,TAU,12,c,3)
				for i in range(6):draw_line(effect.pos+Vector2.from_angle(i*TAU/6)*30,effect.pos+Vector2.from_angle((i+2)*TAU/6)*30,Color(c,alpha*0.55),2)
			"tracer":
				if effect.get("forge_pattern","").is_empty():
					_draw_shot_streak(visual_from,effect.end,c,alpha,str(effect.get("family","ar")),bool(effect.get("arrow",false)))
				else:
					_draw_forge_tracer(visual_from,effect,c,alpha)
			"text": draw_string(font,effect.pos+Vector2(-10,-(1-alpha)*30),effect.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,c)
			"blood":
				for i in range(6):
					var p:Vector2=effect.pos+Vector2.from_angle(i*1.05)*(1-alpha)*25
					draw_rect(Rect2(p,Vector2(4,4)),c)
			"slam","boss_slam","brute_slam","scream": InfectedArt.shockwave(self,effect.kind,effect.pos,c,alpha)
			"beam_flash":draw_line(effect.pos,effect.end,c,12)
			"workshop_suppress":
				for section in range(5):
					var start := float(section)*TAU/5.0
					draw_arc(effect.pos,100.0*(1.0-alpha),start,start+.7,10,c,2.5,true)
			"winged_cast":draw_arc(effect.pos,20+(1-alpha)*34,0,TAU,20,c,3)
			"hell_pillar":
				for i in range(5):
					var base:Vector2=effect.pos+Vector2((i-2)*16,0)
					draw_colored_polygon(PackedVector2Array([base+Vector2(-12,8),base+Vector2(0,-(50+i%2*22)*alpha),base+Vector2(14,8)]),c)
			"judgment_flash":
				draw_arc(effect.pos,float(effect.inner_radius),0,TAU,64,c,6)
				draw_arc(effect.pos,float(effect.radius),0,TAU,64,c,8)
			"elemental_fire","elemental_frost","elemental_thunder","elemental_gale","elemental_dark","elemental_dark_blast": ElementalArt.impact(self,effect,alpha)
			"depth_snowburst", "depth_bomb", "depth_blink", "depth_bind", "depth_pumpkin": DepthArt.impact(self,str(effect.kind),effect.pos,c,alpha)
			"shield_hit", "shield_break", "impact", "kill": _draw_combat_effect(effect,alpha)
			"melee_slash", "melee_thrust", "angel_wave", "reaper_soul", "tide_surge", "frost_shards", "ember_cross": MeleeFX.paint(self,effect,alpha)
	if game.build_mode and not game.paused:
		var p:Vector2=game.build_position()
		var valid:bool=game.can_build(p)
		var color=Color("a7d6b4") if valid else Color("e48270")
		draw_rect(Rect2(p-Vector2(24,24),Vector2(48,48)),Color(color,0.2))
		draw_rect(Rect2(p-Vector2(24,24),Vector2(48,48)),color,false,2)
		draw_line(p,p+Vector2.from_angle(game.build_rotation*PI/2)*20,color,3)
		draw_arc(game.player_pos,190,0,TAU,64,Color(0.8,0.9,0.8,0.15),1)
	if not game.paused and not game.build_mode:
		var mouse:Vector2=game.get_global_mouse_position()
		var reticle=Color(0.92,0.9,0.77,0.85)
		for offset in [Vector2(-10,0),Vector2(6,0),Vector2(0,-10),Vector2(0,6)]:
			draw_line(mouse+offset,mouse+offset+Vector2(4 if offset.y==0 else 0,4 if offset.x==0 else 0),reticle,1)
		var hit_timer:float=float(game.get("hit_marker_timer")) if game.get("hit_marker_timer")!=null else 0.0
		if hit_timer>0:
			var hit_color:=Color("e7efda")
			if game.get("hit_marker_critical")==true:hit_color=Color("edc779")
			if game.get("hit_marker_kill")==true:hit_color=Color("ea927a")
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
				draw_line(mouse+corner*4,mouse+corner*8,hit_color,2)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			draw_line(game.player_pos+game.player_facing*30,mouse,Color(0.9,0.8,0.6,0.12),1)
	var incoming_timer:float=float(game.get("damage_feedback_timer")) if game.get("damage_feedback_timer")!=null else 0.0
	if incoming_timer>0:
		var direction:Vector2=game.get("last_hit_direction") if game.get("last_hit_direction") is Vector2 else Vector2.ZERO
		if direction.length_squared()>0.001:
			var tint:=Color("9fdfdf") if game.get("shield_feedback")==true else Color("e69b7a")
			tint.a=clampf(incoming_timer*2.0,0,0.85)
			draw_arc(game.player_pos,33,direction.angle()-0.55,direction.angle()+0.55,12,tint,3)
	# Quiet coastal atmosphere: motes carried on the wind.
	for i in range(22):
		var p=game.player_pos+Vector2(fmod(i*173.0+game.clock*12,1100)-550,fmod(i*97.0+sin(game.clock*0.5+i)*16,800)-400)
		draw_rect(Rect2(p,Vector2(2,2)),Color(0.82,0.89,0.76,0.13))
	if not challenge:_draw_weather30()

	visual_draw_usec = Time.get_ticks_usec() - visual_begin

func _draw_character(entity:Dictionary):
	if entity.get("training",false):
		preload("res://scripts/training_yard.gd").draw_target(self,entity.pos)
		return
	var p:Vector2=entity.pos
	var kind:String=entity.kind
	if preload("res://scripts/depth_encounters.gd").FIGURES.has(kind):
		preload("res://scripts/depth_encounter_art.gd").paint(self,entity,game.clock)
		if not entity.get("archive_preview",false) and kind!="puppet_bear":_draw_infected_feedback(entity)
		return
	if kind=="ghost":
		preload("res://scripts/raid_ghost.gd").paint(self,entity,game.clock)
		return
	if NightRaid.ENEMY_NAMES.has(kind):
		NightRaid.paint_enemy(self,entity,game.clock)
		return
	if kind=="challenge_add":
		BossReinforcements.paint_unit(self,entity,game.clock)
		return
	if kind=="boss" and BossModel.paint(self,entity,game.clock):
		return
	if InfectedArt.paint(self,entity,game.clock):
		if kind!="boss":_draw_infected_feedback(entity)
		return
	var is_player=kind=="player"
	var remote:bool=bool(entity.get("remote",false))
	var role := ""
	if is_player and game.game_mode=="extraction":
		role=str(entity.get("operator_id","")) if remote else str(game.operators.selected_id) if is_instance_valid(game.operators) else ""
	var facing:Vector2=entity.get("facing",Vector2.DOWN)
	if role=="monkey" and not remote and game.player_is_concealed():
		FieldArt.paint_monkey_echo(self,p,facing,0.35)
		for i in range(3):
			var phase:float=game.clock*1.3+i*TAU/3.0
			draw_arc(p-Vector2(0,9),23.0,phase,phase+0.66,12,Color("f9dea2",0.46),1.4,true)
		return
	var attack_time:float=float(entity.get("attack_anim",0)) if remote else float(game.attack_anim)
	var reload_time:float=float(entity.get("reload_timer",0)) if remote else float(game.reload_timer)
	var hurt_time:float=maxf(float(entity.get("hurt_timer",0)),float(entity.get("damage_feedback_timer",0))) if remote else maxf(float(game.hurt_timer),float(game.damage_feedback_timer))
	var gear:Dictionary=_visual_equipment(entity)
	if kind!="player" and not RaidCatalog.is_human(kind):gear={}
	var boss=kind=="boss"
	var ace:=kind==RaidCatalog.ACE_KIND
	var gunner=kind=="gunner" or RaidCatalog.is_elite_gunner(kind)
	var elite=RaidCatalog.is_elite_gunner(kind)
	var demon:bool=boss and entity.get("boss_variant","")=="satan"
	var angel:bool=boss and entity.get("boss_variant","")=="michael"
	var family=kind in ["father","mother"]
	var held_weapon:Dictionary=gear.get("weapon",{})
	var held_stats:Dictionary=(GameCatalog.weapon_stats(held_weapon) if remote else game.player_weapon_stats()) if is_player else {}
	var held_angle := facing.angle()
	if is_player and not remote and MeleeArt.Combat.ForgePatterns.DESCRIPTIONS.has(held_stats.get("melee_signature","")):
		# Use the actual stroke clock (including on low frame rates) for the slam/release/catch.
		var owner_peer := int(game.coop.local_peer_id) if game._coop_combat_active() else 0
		attack_time=0.0
		for i in range(game.effects.size()-1,-1,-1):
			var stroke: Dictionary=game.effects[i]
			if stroke.get("weapon_id","")==held_weapon.id and int(stroke.get("source_peer",-1))==owner_peer:
				attack_time=MeleeArt.Combat.ATTACK_TIME*float(stroke.life)/float(stroke.max)
				held_angle=stroke.direction.angle()
				break
	var gunner_muzzle:Vector2=p+Vector2(0,-9)
	var firearm:bool=(is_player and held_stats.get("kind","")=="gun") or gunner
	if str(GameCatalog.items().get(held_weapon.get("id",""),{}).get("gun_class",""))=="bow":firearm=false
	var directional_operator := is_player and FieldArt.FIGURE_COLUMNS.has(role)
	var body_direction := FieldArt.heading(facing) if directional_operator or gunner else Vector2.ZERO
	var behind_body := firearm and (body_direction.y < -0.5 if directional_operator else facing.y < -0.2)
	var handheld_behind := directional_operator and not firearm and body_direction.y < -0.5
	var scale_factor=1.7 if boss else 1.0
	var walk=(bool(entity.get("moving",false)) if remote else game.moving) if is_player else float(entity.get("gait_weight",0))>.001
	var fast:bool=bool(entity.get("sprinting",false)) if remote else game.sprinting
	var stride=sin(game.clock*(13 if is_player and fast else 8))*3 if walk else 0.0
	if not is_player:stride=3.0*sin(float(entity.get("gait_phase",0)))*float(entity.get("gait_weight",0))
	if firearm and is_player and not remote and game.hud.panel_name.is_empty() and (game.in_raid or game.tutorial_active() or game.world.zone_id!="base"):
		_draw_player_laser(held_weapon,p,facing,attack_time,float(held_stats.get("range",0.0)))
	draw_set_transform(p,0,Vector2(1.4,0.55)*scale_factor)
	draw_circle(Vector2(2,3),13,Color(0.03,0.07,0.07,0.32))
	if is_player and not remote and game.in_raid:
		draw_arc(Vector2(0,6),14.0,0.18,PI-.18,14,Color("192624c8"),3.0,true)
		draw_arc(Vector2(0,6),14.0,0.18,PI-.18,14,Color("d6c399b8"),1.3,true)
	draw_set_transform(p,0,Vector2.ONE*scale_factor)
	if demon or angel:_draw_wings(demon,boss)
	var identity:Dictionary=FieldArt.STYLES.get(role,{})
	var coat:Color=identity.get("coat",Color("b98b59")) if is_player else (Color("536d65") if kind=="zombie" else Color("7e6356"))
	if boss: coat=Color("626f68") if entity.get("leashing",false) else Color(RaidCatalog.boss_profile(str(entity.get("boss_variant",""))).color).darkened(0.35)
	if demon:coat=Color("7d463d")
	elif angel:coat=Color("b7bb9d")
	if family:coat=Color("6f8890") if kind=="father" else Color("a4797f")
	var skin:Color=identity.get("skin",Color("dab990")) if is_player or family else Color("91a08a")
	if demon:skin=Color("b7805a")
	elif angel:skin=Color("ded5ac")
	if is_player and hurt_time>0 and int(game.clock*18)%2==0: coat=Color("edaa8a")
	if is_player and behind_body:
		_draw_armed_pose(held_weapon,p,facing.angle(),coat,skin,attack_time,body_direction)
	if handheld_behind:
		_draw_operator_handheld(held_weapon,held_stats,p,held_angle,body_direction,coat,skin,attack_time)
	if directional_operator:
		var figure_tint:=Color("f3aa91") if hurt_time>0 and int(game.clock*18)%2==0 else Color.WHITE
		var reload_pose := 0.0
		if not remote and game.reload_timer>0.0:
			var cycle := maxf(.1,float(held_stats.get("reload",1.4)))
			reload_pose = sin(PI*clampf(game.reload_timer/cycle,0.0,1.0))
		FieldArt.paint_figure(self,role,p,facing,stride,figure_tint,gear,Vector2.ZERO if remote else _player_travel,fast,attack_time,reload_pose,game.clock)
	elif gunner:
		gunner_muzzle=FieldArt.Raider.paint(self,entity,gear,game.clock)
	else:
		# Boots, separated animated trouser legs, pack and coat silhouette.
		draw_rect(Rect2(-7,-1+stride,6,10),Color("273c3e"))
		draw_rect(Rect2(2,-1-stride,6,10),Color("31494a"))
		draw_rect(Rect2(-8,7+stride,7,4),Color("1c2b2d"))
		draw_rect(Rect2(2,7-stride,8,4),Color("1c2b2d"))
		_draw_pack(gear.get("backpack",{}))
		draw_rect(Rect2(-9,-19,18,20),Color("293b38"))
		draw_rect(Rect2(-8,-18,16,18),coat)
		draw_rect(Rect2(-7,-17,5,13),coat.lightened(0.10))
		draw_rect(Rect2(3,-16,4,16),coat.darkened(0.15))
		draw_rect(Rect2(-8,-3,16,3),Color("554b3d"))
		if is_player or gunner:
			_draw_worn_gear(gear,stride,false)
		else:
			draw_rect(Rect2(-6,-10,4,5),Color("694d42"))
			draw_rect(Rect2(4,-5,4,4),Color("533e35"))
		# Square head, dark hairline and face turned toward cursor/target.
		draw_rect(Rect2(-6,-29,13,13),Color("283331"))
		draw_rect(Rect2(-5,-28,11,10),skin)
		draw_rect(Rect2(-6,-30,12,5),Color("343e36") if is_player else Color("485347"))
		var face_offset=2 if facing.x>=0 else -2
		draw_rect(Rect2(face_offset,-24,3,2),Color("393f35"))
		if is_player or gunner:
			_draw_worn_gear(gear,stride,true)
			if elite:
				draw_rect(Rect2(-13,-19,4,6),Color("cbb984"))
				draw_rect(Rect2(9,-19,4,6),Color("cbb984"))
	if demon:
		for side in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(side*4,-29),Vector2(side*10,-40),Vector2(side*11,-29),Vector2(side*7,-25)]),Color("dfb875"))
			draw_rect(Rect2(side*4-1,-24,3,2),Color("ffd084"))
		draw_rect(Rect2(-2,-16,4,9),Color("ed8a50"))
	elif angel:
		draw_arc(Vector2(0,-37),12,0,TAU,16,Color("f1dc8e"),2)
		draw_rect(Rect2(-3,-18,6,10),Color("d9c98b"));draw_rect(Rect2(-5,-15,10,3),Color("faf0bc"))
	if boss:
		var variant:String=str(entity.get("boss_variant",""))
		var tint:=Color(RaidCatalog.boss_profile(variant).color)
		if variant in ["satan","michael"]:
			for side in [-1,1]:draw_rect(Rect2(side*10-4,-21,8,8),Color("553e35") if demon else Color("d9cc99"))
			if variant=="satan":draw_line(Vector2(-10,1),Vector2(-21,12),Color("96583c"),4)
			else:draw_line(Vector2(13,-29),Vector2(13,9),Color("f6e8b0"),3)
		elif variant in ["toxic","frost"]:
			for side in [-1,1]:
				draw_rect(Rect2(side*11-3,-24,7,22),Color("263e40"))
				draw_rect(Rect2(side*11-2,-22,5,16),tint)
				draw_rect(Rect2(side*11-1,-21,2,8),tint.lightened(0.3))
		elif variant=="artillery":
			draw_rect(Rect2(-18,-29,9,34),Color("354845"));draw_rect(Rect2(-18,-29,9,5),tint)
		elif variant=="charger":
			draw_rect(Rect2(-17,-22,34,8),Color("273e3e"));draw_rect(Rect2(-16,-21,10,6),tint);draw_rect(Rect2(7,-21,10,6),tint)
		elif variant in ["sentinel","storm","seraph"]:
			draw_arc(Vector2(0,-30),16,PI,TAU,16,tint,3)
			for side in [-1,1]:
				draw_polyline(PackedVector2Array([Vector2(side*9,-22),Vector2(side*22,-30),Vector2(side*28,-16),Vector2(side*15,-9)]),tint,4)
			if variant=="storm":draw_line(Vector2(-14,-32),Vector2(17,-11),Color("b9c6f2"),3)
		elif variant=="inferno":
			draw_rect(Rect2(-15,-26,8,32),Color("473e35"));draw_rect(Rect2(8,-26,8,32),Color("473e35"))
			for y in [-22,-16,-10]:draw_rect(Rect2(-13,y,4,3),tint);draw_rect(Rect2(10,y,4,3),tint)
		elif variant=="captain":
			draw_rect(Rect2(-10,-33,21,5),tint);draw_rect(Rect2(-3,-37,9,5),Color("34414a"))
		else:
			draw_line(Vector2(12,-27),Vector2(15,8),Color("303e40"),5);draw_rect(Rect2(7,-29,18,9),tint)
		draw_rect(Rect2(-7,-32,15,5),Color("c8a46a"))
		draw_rect(Rect2(-9,-27,18,2),Color("d2b984"))
		draw_rect(Rect2(-8,-13,16,3),Color("c6a669"))
	# A forward-facing rifle rests in two hands; upward aim is drawn behind the torso/head.
	var angle := facing.angle()
	if not firearm and not is_player and not gunner:
		var hand := HeldArt.HANDHELD_OFFSET + facing * 12.0
		draw_line(Vector2(-7.0,-14.0), hand, coat.darkened(0.1), 6)
		draw_rect(Rect2(hand-Vector2(2,2),Vector2(5,5)),skin)
	if is_player:
		var stats:Dictionary=held_stats
		if firearm:
			if not behind_body:_draw_armed_pose(held_weapon,p,angle,coat,skin,attack_time,body_direction)
		elif not handheld_behind:
			_draw_operator_handheld(held_weapon,stats,p,held_angle,body_direction,coat,skin,attack_time)
		draw_set_transform(Vector2.ZERO)
		if reload_time>0:
			draw_arc(p,24,-PI/2,TAU*(1-reload_time/float(stats.get("reload",2)))-PI/2,24,Color("e8bd78"),3)
		if remote:
			draw_arc(p,20,0,TAU,20,Color("82cacb",.55),1.5)
			draw_rect(Rect2(p+Vector2(-20,-47),Vector2(40,3)),Color("233941"))
			draw_rect(Rect2(p+Vector2(-20,-47),Vector2(40*clampf(float(entity.get("health",100))/maxf(1,float(entity.get("max_health",100))),0,1),3)),Color("92d5b0"))
			draw_string(font,p+Vector2(-36,-53),str(entity.get("name","队友")).left(12),HORIZONTAL_ALIGNMENT_CENTER,72,12,Color("b5e1df"))
	else:
		if boss and entity.get("boss_variant","") in ["inferno","sentinel","storm","seraph"]:
			for side in [-1,1]:
				draw_set_transform(p+facing.orthogonal()*side*22+Vector2(0,-10),angle)
				draw_rect(Rect2(-4,-8,18,16),Color("546a6d"));draw_arc(Vector2(15,0),10,0,TAU,12,Color(RaidCatalog.boss_profile(str(entity.boss_variant)).color),3)
		draw_set_transform(Vector2.ZERO)
		if float(entity.get("fury",0))>0:draw_arc(entity.pos,25,PI*1.15,PI*1.85,12,Color("e9a9c8"),3)
		if not boss and kind not in ["demon","angel"] and (entity.health<entity.max_health or entity.alert>0):
			var width=56 if boss else 30
			var hp_y:float=-58 if kind in ["demon","angel"] else -54 if gunner else -38
			draw_rect(Rect2(p+Vector2(-width/2.0,hp_y),Vector2(width,4)),Color("263631"))
			draw_rect(Rect2(p+Vector2(-width/2.0,hp_y),Vector2(width*entity.health/entity.max_health,4)),Color("b77868"))
			if float(entity.get("shield_max",0))>0:
				draw_rect(Rect2(p+Vector2(-width/2.0,hp_y-6),Vector2(width,3)),Color("213b45"))
				draw_rect(Rect2(p+Vector2(-width/2.0,hp_y-6),Vector2(width*clampf(float(entity.get("shield",0))/float(entity.shield_max),0,1),3)),Color("74c5db"))
		if gunner:
			var aim:float=float(entity.get("windup",0))
			if aim>0:
				var shot_direction:Vector2=entity.get("shot_dir",facing)
				var end:Vector2=p+shot_direction*340
				for i in range(1,44):
					var point:Vector2=p+shot_direction*i*8
					if not game.world.is_walkable(point,2): end=point;break
				draw_line(gunner_muzzle,end,Color(1.0,0.65,0.3,0.65) if elite else Color(0.96,0.81,0.48,0.5),2)
				draw_arc(p,25,0,TAU,24,Color("ef9c87") if ace else Color("edc37f"),2)
				draw_circle(end,4,Color("f2ce87"))
			if entity.get("alert",0)>0:
				draw_string(font,p+Vector2(-28,-63 if float(entity.get("shield_max",0))>0 else -57),"王牌枪手" if ace else "精英枪手" if elite else "持枪掠夺者",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("e8c588"))

	if family:
		draw_set_transform(Vector2.ZERO)
		draw_string(font,p+Vector2(-13,-39),"父亲" if kind=="father" else "母亲",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("bce3cd"))

func _draw_infected_feedback(entity: Dictionary) -> void:
	var kind: String = entity.kind
	var position: Vector2 = entity.pos
	var alerted: bool = float(entity.get("alert",0))>0.0
	var winding: bool = float(entity.get("windup",0))>0.0
	var bar_height := -61 if kind in ["rock_thrower","depth_yeti"] else -52 if kind in ["brute","depth_pumpkin"] else -44
	if preload("res://scripts/depth_encounters.gd").FIGURES.has(kind):bar_height=-67 if kind=="hollow_core" else -58
	if kind not in ["demon","angel"] and (alerted or entity.health<entity.max_health):
		var bar := position+Vector2(-15,bar_height)
		var fraction := clampf(float(entity.health)/maxf(1.0,float(entity.max_health)),0.0,1.0)
		draw_rect(Rect2(bar,Vector2(30,3)),Color("293835"))
		draw_rect(Rect2(bar,Vector2(30*fraction,3)),Color("b77868"))
		if float(entity.get("shield_max",0))>0.0:
			var shield := clampf(float(entity.get("shield",0))/float(entity.shield_max),0.0,1.0)
			draw_rect(Rect2(bar-Vector2(0,5),Vector2(30,2)),Color("213b45"))
			draw_rect(Rect2(bar-Vector2(0,5),Vector2(30*shield,2)),Color("74c5db"))
	if float(entity.get("fury",0))>0.0:draw_arc(position,25.0,PI*1.15,PI*1.85,12,Color("e9a9c8"),3.0)
	if not alerted:return
	var label: String = {"spitter":"吐酸者","brute":"大力士","crawler":"伏爬者","screamer":"尖啸者","volatile":"爆囊者","rock_thrower":"投石怪","venom_mage":"毒术师","dart_stalker":"毒镖僵尸"}.get(kind,"")
	if DepthArt.FIGURES.has(kind):label=DepthArt.RULES.NAMES[kind]
	if preload("res://scripts/depth_encounters.gd").NAMES.has(kind):label=preload("res://scripts/depth_encounters.gd").NAMES[kind]
	if not label.is_empty():_combat_label(self,position+Vector2(-24,bar_height-9 if kind in ["brute","rock_thrower"] else bar_height-7),label,Color("dcd8b3"),12)
	var direction: Vector2 = entity.get("shot_dir",entity.get("facing",Vector2.RIGHT))
	if winding:
		match kind:
			"spitter":
				draw_circle(position,31,Color("9bc65d",0.15))
				draw_arc(position,31,-PI/2,TAU*clampf(float(entity.windup)/0.85,0.0,1.0)-PI/2,24,Color("c4e97d"),3)
				draw_line(position-Vector2(0,13),position+direction*54,Color("b7e279",0.65),3)
			"crawler":
				for side in [-1.0,1.0]:
					var claw: Vector2 = direction.orthogonal()*side*6.0
					draw_line(position+claw+direction*9.0,position+claw*.45+direction*24.0,Color("dcc196",.77),1.7,true)
			"screamer":
				var throat := position-Vector2(0,25)
				for i in 3:
					var wave := fposmod(game.clock*2+i/3.0,1.0)
					draw_arc(throat,3+wave*15,-PI*.86,-PI*.14,16,Color("dab9d1",1.0-wave),1.5,true)
			"volatile":
				var pulse := .5+.5*sin(game.clock*16)
				draw_arc(position,34,0,TAU,24,Color("dcac73",.70),1.6,true)
				for i in 6:
					var axis := Vector2.from_angle(i*TAU/6.0+game.clock*.42)
					draw_line(position+axis*30,position+axis*(25-4*pulse),Color("f1b081",.66+.28*pulse),1.7,true)

			"demon","angel":
				var tint := Color("ff9d58",0.5) if kind=="demon" else Color("efe9bc",0.6)
				for lane in [-1,0,1]:
					draw_line(position+direction*25,position+direction.rotated(lane*(0.34 if kind=="demon" else 0.44))*370,tint,2)
	if kind=="stalker" and float(entity.get("rush_left",0))>0.0:
		for trail in range(3):
			draw_line(position-direction*(12+trail*12)-Vector2(0,12),position-direction*(22+trail*12)-Vector2(0,12),Color("a6d0e8",0.30-trail*0.07),3)

func _draw_wings(demon:bool,large:bool)->void:
	for side in [-1,1]:
		if demon:
			var outline:=PackedVector2Array([Vector2(side*6,-18),Vector2(side*18,-34),Vector2(side*34,-29),Vector2(side*29,-17),Vector2(side*31,-6),Vector2(side*21,-12),Vector2(side*14,-3)])
			draw_colored_polygon(outline,Color("3f3334"))
			draw_colored_polygon(PackedVector2Array([Vector2(side*9,-18),Vector2(side*19,-30),Vector2(side*29,-27),Vector2(side*24,-17),Vector2(side*17,-8)]),Color("8f4b39"))
			draw_line(Vector2(side*10,-17),Vector2(side*27,-26),Color("d58953"),2)
			draw_line(Vector2(side*19,-24),Vector2(side*22,-12),Color("c97546"),2)
		else:
			for feather in range(5):
				var root_point:=Vector2(side*(7+feather*2),-18+feather)
				var tip:=Vector2(side*(32-feather*2),-33+feather*7)
				draw_colored_polygon(PackedVector2Array([root_point+Vector2(0,-4),tip,tip+Vector2(-side*3,6),root_point+Vector2(0,6)]),Color("e4dfbd") if feather%2==0 else Color("b9c7b7"))
				draw_line(root_point,tip,Color("f4e9ba"),1)
	if large:draw_arc(Vector2(0,-16),36,PI*0.1,PI*0.9,14,Color("e29958") if demon else Color("ded5a0"),2)

func _draw_projectiles() -> void:
	var projectiles=game.get("projectiles")
	if not projectiles is Array: return
	for projectile in projectiles:
		var p:Vector2=projectile.get("pos",Vector2.ZERO)
		if p.distance_squared_to(game.player_pos)>1500*1500: continue
		var velocity:Vector2=projectile.get("velocity",Vector2.RIGHT)
		var radius:float=maxf(4.0,float(projectile.get("radius",6.0)))
		var kind:String=str(projectile.get("kind","acid"))
		if kind in ["bloom_field","collapse_well","mist_venom"]:
			preload("res://scripts/depth_encounter_art.gd").field(self,projectile,game.clock)
			continue
		if kind in ["boss_blast","boss_pool","boss_beam","judgment_ring","surge_wave"]:continue
		if kind in ["depth_snowball","depth_ember","depth_ice","depth_blood","depth_shard"]:
			DepthArt.projectile(self,projectile,game.clock)
			continue
		if kind in ["hell_wave","holy_wave"]:
			var tint:Color=projectile.get("color",Color("efd59c"));var angle:float=velocity.angle()
			draw_line(p-velocity.normalized()*25,p,Color(tint,0.28),8)
			draw_arc(p,radius+3,angle-PI/2,angle+PI/2,10,tint,4)
			draw_arc(p,radius-3,angle-PI/2,angle+PI/2,10,Color("fff0c5"),2)
			continue
		if kind=="night_sword":
			NightRaid.paint_blade(self,p,velocity.normalized(),projectile.color)
			continue
		if kind=="arrow":
			var facing:Vector2=velocity.normalized()
			draw_line(p-facing*26,p,Color("d7d5b3"),2)
			draw_line(p-facing*24+facing.orthogonal()*4,p-facing*16,Color("8bad81"),3)
			continue
		if kind=="poison_dart":
			var heading := velocity.normalized()
			var fin := heading.orthogonal()
			var tail := p-heading*18
			draw_line(tail-heading*19,p,Color("99c766",0.35),5)
			draw_line(tail,p,Color("d9ebaa"),3)
			draw_colored_polygon(PackedVector2Array([tail-fin*4,tail+fin*4,tail+heading*6]),Color("6ca494"))
			draw_colored_polygon(PackedVector2Array([p+heading*4,p-heading*4+fin*3,p-heading*4-fin*3]),Color("bdeb73"))
			continue
		if kind in ["tether","boss_energy"]:
			var tint:Color=projectile.color
			draw_line(p-velocity.normalized()*26,p,Color(tint,0.5),5)
			draw_arc(p,radius+4,0,TAU,12,tint,3)
			if kind=="tether":draw_line(p-Vector2(7,7),p+Vector2(7,7),tint,2);draw_line(p+Vector2(-7,7),p+Vector2(7,-7),tint,2)
			else:draw_circle(p,4,Color("f0ead2"))
			continue
		if kind in ["boss_shard","water_shard","ice_shard"]:
			if kind!="boss_shard":
				var tint:Color=projectile.get("color",Color("83c5dc"))
				draw_colored_polygon(PackedVector2Array([p+Vector2(0,-10),p+Vector2(7,0),p+Vector2(0,10),p+Vector2(-7,0)]),tint)
				draw_line(p-velocity.normalized()*22,p,Color(tint,0.5),4)
				continue
			draw_circle(p+Vector2(2,4),9,Color(0.05,0.1,0.1,0.3))
			draw_line(p-velocity.normalized()*16,p,Color("d4a179",0.6),4)
			draw_rect(Rect2(p-Vector2(5,5),Vector2(10,10)),Color("a58869"))
			draw_rect(Rect2(p-Vector2(4,5),Vector2(6,4)),Color("ead3a0"))
			continue
		if kind!="acid":
			var gold:Color=projectile.get("color",Color("ffd486"))
			var tail:Vector2=p-velocity.normalized()*24
			draw_line(tail+Vector2(1,2),p+Vector2(1,2),Color(0.08,0.16,0.15,0.8),6)
			draw_line(tail,p,gold,3)
			draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Color("fff1ba"))
			continue
		var acid:Color=projectile.get("color",Color("c1e881"))
		draw_circle(p+Vector2(2,4),radius+6,Color(0.06,0.19,0.09,0.45))
		draw_arc(p,radius+9,0,TAU,16,Color(0.63,0.85,0.32,0.65),2)
		draw_line(p-velocity.normalized()*18,p,Color(acid,0.48),radius)
		draw_rect(Rect2(p-Vector2(radius,radius),Vector2(radius*2,radius*2)),acid)
		draw_rect(Rect2(p-Vector2(radius*0.6,radius*0.6),Vector2(radius,radius)),Color("eef3bd"))

func _draw_weather30()->void:
	var zone:String=game.world.zone_id
	if zone not in ["base","dam","lab","harbor","hell","heaven"]:return
	var view:Rect2=game.world._view_bounds(20)
	var seconds:float=Time.get_ticks_msec()/1000.0
	# Quiet rain sits below the foreground warning layer. No simulated particles or RNG.
	if zone in ["dam","lab","harbor","base"]:
		var drops:=PackedVector2Array()
		var inside:Rect2=Rect2()
		for b in game.world.buildings:
			if b.rect.has_point(game.player_pos):inside=b.rect;break
		for i in range(80):
			var at:=view.position+Vector2(fmod(i*173.7+seconds*31,view.size.x),fmod(i*113.3+seconds*265,view.size.y))
			if inside.has_area() and inside.has_point(at):continue
			drops.append(at);drops.append(at+Vector2(-3,10+i%4*2))
		if not drops.is_empty():draw_multiline(drops,Color("a5c0d0",0.18),1)
		for i in range(7):
			var at:=view.position+Vector2(fmod(i*193.0+71,view.size.x),fmod(i*137.0+173,view.size.y))
			if inside.has_area() and inside.has_point(at):continue
			var phase:float=fmod(seconds*0.8+i*0.31,1)
			draw_set_transform(at,0,Vector2(1,0.45));draw_arc(Vector2.ZERO,3+phase*8,0,TAU,10,Color("9db9c4",(1-phase)*0.13),1)
			draw_set_transform(Vector2.ZERO)

func _draw_remote_operator_effects(view:Rect2)->void:
	var network=game.get("coop")
	if not is_instance_valid(network) or not network.active_raid():return
	for player in _remote_players:
		var ctx:Dictionary=network.actors.get(int(player.peer_id),{})
		if is_instance_valid(ctx.get("operators")):continue # Its existing Node2D already draws the volume.
		var op:Dictionary=player.get("operator_state",{})
		var blink:float=float(op.get("blink_remaining",0))
		if blink>0:
			var from:Vector2=preload("res://scripts/net/coop_combat.gd").vector(op.get("blink_from",[]))
			var to:Vector2=preload("res://scripts/net/coop_combat.gd").vector(op.get("blink_to",[]))
			if view.grow(230).has_point(to):
				for index in range(8):draw_arc(from.lerp(to,float(index)/7),14,0,TAU,8,Color(.65,.72,.97,blink/.35*(.15+float(index)/12)),2)
		var guard:float=clampf(float(op.get("blink_guard_remaining",0)),0.0,1.0)
		if guard>0.0 and view.has_point(player.pos):
			draw_arc(player.pos,27.0,-PI/2,-PI/2+TAU*guard,32,Color("c4f1ff",0.74),2.8,true)
		var remaining:float=float(op.get("smoke_remaining",0))
		if remaining<=0:continue
		var point:Vector2=preload("res://scripts/net/coop_combat.gd").vector(op.get("smoke_center",[]))
		if not view.grow(175).has_point(point):continue
		var alpha:float=minf(1,remaining/1.2)
		draw_circle(point,165,Color("738d9a",alpha*.20))
		for index in range(16):
			var phase:float=index*2.399963+game.clock*.13
			var center:Vector2=point+Vector2.from_angle(phase)*sqrt((index+.5)/16.0)*122
			var clear:float=clampf(center.distance_to(game.player_pos)/80.0,.3,1)
			draw_circle(center,34+index%4*5,Color("a2b9c4",alpha*.15*clear))
		draw_arc(point,175,game.clock*.2,game.clock*.2+TAU*.7,36,Color("b7d8db",alpha*.35),2)

func _draw_extraction_zone(canvas:Node2D) -> void:
	if game==null:return
	if game.get("game_mode")!="extraction" or not game.get("in_raid"): return
	if game.is_boss_challenge():return
	var points:Array=game.get("extraction_points") if game.get("extraction_points") is Array else []
	if points.is_empty():points=[{"id":"","name":"撤离集结区","pos":game.get("extraction_point")}]
	var tier:String=str(game.get("raid_tier"))
	var locked:bool=tier!="normal" and game.get("raid_relay_active")!=true
	for extraction in points:
		var point:Vector2=extraction.pos
		if point.distance_squared_to(game.player_pos)>1600*1600:continue
		var active:bool=str(extraction.id)==str(game.get("extraction_target_id")) or point.distance_to(game.get("extraction_point"))<1
		var progress:float=clampf(float(game.get("extraction_progress"))/5.0,0.0,1.0) if active else 0.0
		_draw_extraction_point(canvas,point,str(extraction.name),active,locked,progress)

func _draw_extraction_point(canvas:Node2D,point:Vector2,title:String,active:bool,locked:bool,progress:float)->void:
	var pulse:float=sin(game.clock*2.4)*0.025
	canvas.draw_circle(point,95,Color(0.25,0.78,0.76,0.09+pulse))
	canvas.draw_arc(point,95,0,TAU,64,Color("dfb477") if locked else Color(0.45,0.89,0.85,0.85 if active else 0.45),3 if active else 2)
	for i in range(8):
		var angle:float=TAU*i/8.0
		canvas.draw_arc(point,100,angle,angle+0.29,5,Color("a0e1cf"),3)
	if progress>0:
		canvas.draw_arc(point,104,-PI/2,TAU*progress-PI/2,64,Color("e6e9ac"),5)
	var label:String=("离线 · 先激活中继" if locked else "按 E 呼叫接应") if progress<=0 else "正在撤离  %d%%" % roundi(progress*100)
	canvas.draw_rect(Rect2(point+Vector2(-104,-154),Vector2(208,46)),Color(0.05,0.18,0.19,0.9))
	canvas.draw_string(font,point+Vector2(-98,-136),title+(" ◆" if active else ""),HORIZONTAL_ALIGNMENT_CENTER,196,14,Color("c7f0df"))
	canvas.draw_string(font,point+Vector2(-98,-117),label,HORIZONTAL_ALIGNMENT_CENTER,196,12,Color("bad4c8"))
	canvas.draw_line(point+Vector2(-12,2),point+Vector2(0,-10),Color("a0e1cf"),3)
	canvas.draw_line(point+Vector2(0,-10),point+Vector2(12,2),Color("a0e1cf"),3)
	canvas.draw_line(point+Vector2(0,-10),point+Vector2(0,15),Color("a0e1cf"),3)

func _draw_base_station_status() -> void:
	if game.world.zone_id!="base": return
	var expedition=game.get("expedition")
	if expedition==null: return
	var stations=expedition.get("stations")
	if not stations is Dictionary: return
	var positions:Dictionary=game.world.get_base_station_positions()
	for id in positions:
		if not bool(stations.get(id,false)): continue
		var p:Vector2=positions[id]
		draw_rect(Rect2(p-Vector2(38,26),Vector2(76,52)),Color(0.54,0.77,0.58,0.10))
		draw_rect(Rect2(p-Vector2(38,26),Vector2(76,52)),Color("a8c99b"),false,2)
		if WorldArt30.prop(self,10 if id=="med_bench" else 6 if id=="recycler" else 8,Rect2(p-Vector2(37,34),Vector2(74,62))):continue
		draw_rect(Rect2(p-Vector2(29,17),Vector2(58,34)),Color("687e67"))
		draw_rect(Rect2(p-Vector2(30,22),Vector2(60,28)),Color("adac81"))
		match id:
			"weapon_bench":
				draw_rect(Rect2(p+Vector2(-21,-14),Vector2(37,5)),Color("385450"))
				draw_rect(Rect2(p+Vector2(-10,-11),Vector2(5,12)),Color("536348"))
			"armor_bench":
				draw_rect(Rect2(p+Vector2(-13,-17),Vector2(26,21)),Color("5b7164"))
				draw_rect(Rect2(p+Vector2(-4,-20),Vector2(8,6)),Color("adac81"))
				draw_rect(Rect2(p+Vector2(-10,-10),Vector2(20,3)),Color("95a17d"))
			"med_bench":
				draw_rect(Rect2(p+Vector2(-14,-17),Vector2(28,21)),Color("dae0bf"))
				draw_rect(Rect2(p+Vector2(-3,-14),Vector2(6,15)),Color("aa6053"))
				draw_rect(Rect2(p+Vector2(-8,-9),Vector2(16,6)),Color("aa6053"))
			"recycler":
				draw_rect(Rect2(p+Vector2(-17,-16),Vector2(34,22)),Color("5d7873"))
				draw_arc(p+Vector2(0,-6),8,0,TAU,8,Color("d4cf96"),3)
			"construction_bench":
				draw_rect(Rect2(p+Vector2(-18,-17),Vector2(36,22)),Color("3d645c"))
				draw_rect(Rect2(p+Vector2(-9,-13),Vector2(18,14)),Color("b5c78e"))
				for i in range(4):
					draw_line(p+Vector2(-16,-12+i*4),p+Vector2(16,-12+i*4),Color("8bad7e"),1)
				draw_rect(Rect2(p+Vector2(-5,-10),Vector2(10,8)),Color("506e64"))
		draw_rect(Rect2(p+Vector2(28,-28),Vector2(7,7)),Color("d0e1a2"))


func _draw_raid_markers() -> void:
	if game.get("game_mode")!="extraction" or not game.get("in_raid"): return
	for object in game.world.objects:
		if object.type!="raid_relay" or object.pos.distance_squared_to(game.player_pos)>1200*1200: continue
		var p:Vector2=object.pos
		var active:bool=bool(game.get("raid_relay_active"))
		var color:=Color("a8dbb1") if active else Color("e7bd79")
		draw_arc(p,40,0,TAU,32,Color(color,0.7),2)
		draw_rect(Rect2(p+Vector2(-100,-112),Vector2(200,25)),Color(0.05,0.16,0.18,0.92))
		draw_string(font,p+Vector2(-93,-94),"中继联络已恢复" if active else "中继台 · 按 E 恢复联络",HORIZONTAL_ALIGNMENT_CENTER,186,13,color)
	for hazard in game.world.raid_hazards:
		var p:Vector2=hazard.pos
		if game.player_pos.distance_to(p)<=float(hazard.radius):
			draw_arc(game.player_pos,24,0,TAU,24,Color("b0d36f"),3)
			draw_string(font,game.player_pos+Vector2(-40,42),"污染暴露 · 离开酸池",HORIZONTAL_ALIGNMENT_LEFT,210,13,Color("d8eaa7"))
			break

func _visual_equipment(entity:Dictionary)->Dictionary:
	var result:Dictionary={}
	if entity.get("remote",false):
		for slot in entity.get("gear",{}):
			var item=entity.gear[slot]
			if item is Dictionary and not str(item.get("id","")).is_empty():result[slot]=item
		return result
	if entity.kind=="player":
		for slot in ["helmet","vest","legs","backpack","rig"]:
			var item:Dictionary=game.state.get_equipped(slot)
			if not item.is_empty():result[slot]=item
		result.weapon=game.combat_weapon()
	else:
		for item in entity.get("loadout",[]):
			var data:Dictionary=game.state.catalog.get(item.get("id",""),{})
			var slot:String=str(data.get("slot",""))
			if slot!="":result[slot]=item
			elif data.get("kind","") in ["gun","melee"] and not result.has("weapon"):result.weapon=item
	return result

func _quality_trim(item:Dictionary)->Color:
	return GameCatalog.quality_color(item).lerp(Color("9da58d"),0.20)

func _draw_pack(item:Dictionary)->void:
	if item.is_empty():return
	var heavy:bool=item.id in ["military_pack","expedition_pack","survey_pack","cargo_pack"]
	var green:=Color("627b69") if heavy else Color("8f805b")
	var width:float=27 if heavy else 23
	draw_rect(Rect2(-width/2-1,-24,width+2,23),Color("243e39"))
	draw_rect(Rect2(-width/2,-23,width,20),green.darkened(0.12))
	draw_rect(Rect2(-width/2+2,-25,width-4,6),green.lightened(0.22))
	for side in [-1,1]:
		draw_rect(Rect2(side*14-3,-17,5,11),green)
		draw_rect(Rect2(side*14-2,-16,3,2),green.lightened(0.3))
		draw_rect(Rect2(side*9-1,-23,2,22),Color("b7b294"))
	draw_rect(Rect2(-3,-25,6,3),_quality_trim(item))
	draw_rect(Rect2(-14,-14,3,10),_quality_trim(item).darkened(0.15))
	if heavy:
		draw_rect(Rect2(-14,-27,28,4),Color("465e52"))
		draw_rect(Rect2(-11,-27,3,4),Color("b6b59b"))
		draw_rect(Rect2(8,-27,3,4),Color("b6b59b"))
	if item.id in ["survey_pack","cargo_pack"]:
		draw_rect(Rect2(-17,-24,4,22),Color("82978b"));draw_rect(Rect2(14,-24,4,22),Color("82978b"))
		draw_rect(Rect2(-13,-30,26,5),Color("9a9973"))

func _draw_worn_gear(gear:Dictionary,stride:float,head_only:bool)->void:
	if head_only:
		if not gear.has("helmet"):return
		var item:Dictionary=gear.helmet
		var cap:bool=item.id=="cap"
		var heavy:bool=item.id=="ballistic_helmet"
		var shade:=Color("7b8060") if cap else Color("4f6d66")
		draw_rect(Rect2(-8,-32,16,8 if cap else 12),Color("263e3b"))
		draw_rect(Rect2(-7,-32,14,7 if cap else 10),shade)
		draw_rect(Rect2(-5,-33,10,3),shade.lightened(0.24))
		draw_rect(Rect2(-9,-26,18,3),Color("9ba58c") if cap else shade.lightened(0.16))
		if heavy:
			draw_rect(Rect2(-9,-24,4,6),Color("324c49"))
			draw_rect(Rect2(6,-24,4,6),Color("324c49"))
			draw_rect(Rect2(-3,-31,6,4),Color("263b3a"))
			draw_rect(Rect2(-2,-30,4,2),Color("8db3ab"))
		draw_rect(Rect2(-7,-27,14,2),_quality_trim(item))
		draw_rect(Rect2(5,-30,3,3),_quality_trim(item))
		return
	if gear.has("legs"):
		var item:Dictionary=gear.legs
		var heavy:bool=item.id=="armored_legs"
		var metal:=Color("6c837a") if heavy else Color("5b6b5e")
		for side in [-1,1]:
			var y:float=stride if side<0 else -stride
			draw_rect(Rect2(side*5-3,-2+y,6,10),Color("263d3a"))
			draw_rect(Rect2(side*5-2,-2+y,4,7),metal)
			draw_rect(Rect2(side*5-2,1+y,4,2),metal.lightened(0.28))
			draw_rect(Rect2(side*5-2,5+y,4,3),_quality_trim(item).darkened(0.10))
	if gear.has("vest"):
		var item:Dictionary=gear.vest
		var heavy:bool=item.id=="plate_carrier"
		var jacket:bool=item.id=="jacket"
		var color:=Color("a28a65") if jacket else (Color("718477") if heavy else Color("576f64"))
		draw_rect(Rect2(-9,-20,18,19),Color("263e38"))
		draw_rect(Rect2(-8,-19,16,17),color)
		draw_rect(Rect2(-6,-18,12,2),color.lightened(0.28))
		draw_rect(Rect2(-2,-17,3,14),color.darkened(0.25))
		if not jacket:
			draw_rect(Rect2(-5,-16,10,9),color.darkened(0.16))
			draw_rect(Rect2(-4,-15,8,2),color.lightened(0.24))
			draw_rect(Rect2(-10,-20,5,5),color)
			draw_rect(Rect2(5,-20,5,5),color)
		if heavy:
			draw_rect(Rect2(-7,-6,14,4),Color("344e48"))
			for i in range(3):draw_rect(Rect2(-6+i*5,-6,3,3),Color("9aa68d"))
		draw_rect(Rect2(4,-13,4,4),_quality_trim(item))
		draw_rect(Rect2(-9,-19,4,3),_quality_trim(item).darkened(0.12))
	if gear.has("rig"):
		var item:Dictionary=gear.rig
		for i in range(3):
			draw_rect(Rect2(-7+i*5,-9,4,7),Color("354e45"))
			draw_rect(Rect2(-7+i*5,-9,4,2),Color("a8a481"))
		draw_rect(Rect2(-7,-3,14,2),_quality_trim(item).darkened(0.25))

func _draw_player_laser(entry:Dictionary,position:Vector2,facing:Vector2,attack:float,shot_range:float)->void:
	var id:=LaserSight.installed_id(entry)
	if not LaserSight.COVERAGE.has(id) or facing.is_zero_approx():return
	var forward:=facing.normalized()
	var pose:=HeldArt.pose_transform(position+HeldArt.POSE_OFFSET,forward.angle(),entry,attack)
	var start:=pose*LaserSight.emitter(entry,"top")
	var reach:=LaserSight.visible_reach(id,shot_range,(start-position).dot(forward))
	if reach<=0.0:return
	var tick:=Time.get_ticks_msec()
	if tick-_laser_cache_time>=40 or _laser_cache_id!=id or absf(_laser_cache_reach-reach)>1.0 or start.distance_squared_to(_laser_cache_pos)>16.0 or _laser_cache_aim.dot(forward)<.9998:
		_laser_cache_length=LaserSight.clear_distance(game,start,forward,reach)
		_laser_cache_reach=reach
		_laser_cache_time=tick
		_laser_cache_id=id
		_laser_cache_pos=start
		_laser_cache_aim=forward
	draw_set_transform(Vector2.ZERO)
	LaserSight.paint(self,start,start+forward*_laser_cache_length,id,game.clock)

func _draw_operator_handheld(item: Dictionary, stats: Dictionary, position: Vector2, angle: float, direction: Vector2, coat: Color, skin: Color, attack: float) -> void:
	if item.is_empty():
		return
	var melee: bool = stats.get("kind", "") == "melee"
	var cross_sign := HeldArt.cross_axis_sign(angle)
	var origin := position + HeldArt.HANDHELD_OFFSET
	var pose := MeleeArt.held_pose(origin, angle, stats, attack) if melee else HeldArt.aim_transform(origin, angle, angle)
	var hand := pose * Vector2(MeleeArt.GRIP_DISTANCE if melee else 27.0, 0.0)
	var span := lerpf(7.0, 3.5, absf(direction.x))
	var shoulder := position + Vector2(direction.x * 3.5 - span * cross_sign, -15.0 + direction.y * 1.6)
	var elbow := shoulder.lerp(hand, 0.48) + Vector2(0.0, 3.2)
	draw_set_transform(Vector2.ZERO)
	draw_polyline(PackedVector2Array([shoulder, elbow, hand]), Color("172b32"), 6.0, true)
	draw_polyline(PackedVector2Array([shoulder, elbow, hand]), coat, 4.0, true)
	draw_set_transform_matrix(pose)
	_draw_weapon(item,attack,not melee,Vector2.ZERO,0.0,float(stats.get("range",0.0)))
	draw_set_transform(Vector2.ZERO)
	draw_circle(hand, 2.7, Color("24353a"))
	draw_circle(hand + Vector2(-0.3, -0.6), 1.8, skin.darkened(0.10))
	draw_set_transform(position)

func _draw_armed_pose(item:Dictionary,position:Vector2,angle:float,coat:Color,skin:Color,attack:float,body_direction:Vector2=Vector2.ZERO)->void:
	if item.get("operator_weapon",false):
		DivineArt.paint_held(self,position,angle,coat,skin,attack,game.operators.divine_muzzle_side)
		return
	var origin := position+HeldArt.POSE_OFFSET
	var hand_pose := HeldArt.aim_transform(origin,angle,angle)
	var long_weapon:bool=str(GameCatalog.items().get(item.get("id",""),{}).get("gun_class","")) in ["sniper","dmr"]
	var recoil := HeldArt.recoil_distance(attack)
	var support := hand_pose*Vector2((35.0 if long_weapon else 29.0)-recoil,-3)
	var trigger := hand_pose*Vector2(14.0-recoil,3)
	var cross_sign := HeldArt.cross_axis_sign(angle)
	var span := lerpf(8.0, 3.5, absf(body_direction.x))
	var shift := Vector2(body_direction.x * 3.5, body_direction.y * 1.6)
	var support_shoulder := position+shift+Vector2(-span*cross_sign,-15)
	var trigger_shoulder := position+shift+Vector2(span*cross_sign,-13)
	draw_set_transform(Vector2.ZERO)
	for arm in [[support_shoulder,support],[trigger_shoulder,trigger]]:
		var start:Vector2=arm[0];var end:Vector2=arm[1];var elbow:Vector2=start.lerp(end,.48)+Vector2(0,5)
		draw_polyline(PackedVector2Array([start,elbow,end]),Color("172b32"),7,true)
		draw_polyline(PackedVector2Array([start,elbow,end]),coat,5,true)
		draw_line(start+Vector2(-1,-1),elbow+Vector2(-1,-1),coat.lightened(.18),2,true)
	_draw_weapon(item,attack,true,origin,angle)
	# Only the gloved knuckles overlap the gun: no hanging or floating hands.
	for point in [support,trigger]:
		draw_circle(point,3.3,Color("24353a"));draw_circle(point+Vector2(-.6,-.7),2.4,skin.darkened(.10))
		draw_line(point+Vector2(-1,-1),point+Vector2(1,-1),skin.lightened(.12),1)
	draw_set_transform(position)

func _draw_weapon(item:Dictionary,attack:float,is_gun:bool,held_origin:Vector2=Vector2.ZERO,held_angle:float=0.0,melee_reach:float=0.0)->void:
	var id:String=str(item.get("id",""))
	if id=="":return
	if is_gun:
		var weapon_class:String=str(GameCatalog.items().get(id,{}).get("gun_class","ar"))
		if weapon_class=="bow" or id=="compound_bow":
			draw_polyline(PackedVector2Array([Vector2(24,-25),Vector2(36,-15),Vector2(31,0),Vector2(36,15),Vector2(24,25)]),Color("748f73"),4)
			draw_line(Vector2(24,-25),Vector2(17 if attack>0.1 else 24,0),Color("d3d4b0"),1)
			draw_line(Vector2(24,25),Vector2(17 if attack>0.1 else 24,0),Color("d3d4b0"),1)
			draw_line(Vector2(11,0),Vector2(HeldArt.BOW_TIP,0),Color("b0bea2"),2)
			for y in [-24,24]:draw_arc(Vector2(24,y),4,0,TAU,8,Color("2e4341"),2)
			return
		HeldArt.paint(self,held_origin,held_angle,item,game.clock,attack)

	else:
		# The same scythe sprite travels along the active orbit until the catch.
		if id=="forge_heaven_melee" and attack>0.0:
			var phase := 1.0-clampf(attack/MeleeArt.Combat.ATTACK_TIME,0.0,1.0)
			var flight := MeleeArt.Combat.ForgePatterns.window({"signature":"forge_dark"},0)
			if phase>=flight.x and phase<flight.y:return
		MeleeArt.paint_held(self,id,game.clock,melee_reach,GameCatalog.LightsaberModes.mode(item))

func _draw_loot_beacons()->void:
	for object in game.world.objects:
		if not object.get("dynamic_loot",false) or object.get("looted",false):continue
		var p:Vector2=object.pos
		if p.distance_squared_to(game.player_pos)>1200*1200:continue
		var pulse:float=0.55+sin(game.clock*3+p.x)*0.18
		draw_circle(p+Vector2(0,-2),20,Color(0.72,0.78,0.52,0.07))
		draw_arc(p+Vector2(0,6),17,0,TAU,16,Color(0.84,0.76,0.48,0.42),1)
		draw_line(p+Vector2(0,-20),p+Vector2(0,-34),Color(0.90,0.83,0.57,pulse),2)
		draw_rect(Rect2(p+Vector2(-2,-37),Vector2(4,4)),Color("f2ddb0"))

func _draw_forge_tracer(origin: Vector2, effect: Dictionary, color: Color, fade: float) -> void:
	var end: Vector2=effect.end
	var axis := origin.direction_to(end)
	if axis.is_zero_approx():return
	var side:=axis.orthogonal()
	var head:=origin.lerp(end,1.0-pow(fade,3))
	var tail:=head-axis*minf(origin.distance_to(head),32.0)
	var secondary: bool = effect.get("secondary_ray",false)
	match str(effect.forge_pattern):
		"dam":
			draw_line(tail,head,Color(color,fade*.86),2.5,true)
			draw_line(head,head-axis*minf(5.0,origin.distance_to(head)),Color("deffff",fade),2.0,true)
		"lab":
			draw_line(origin,head,Color(color,fade*.18),2.5,true)
			draw_polyline(PackedVector2Array([tail,head-side*1.6,tail.lerp(head,.35)]),Color(color,fade),1.8,true)
		"harbor":
			if secondary:
				var bolts:=PackedVector2Array([origin,origin.lerp(end,.28)+side*4,origin.lerp(end,.46)-side*6,origin.lerp(end,.72)+side*5,end])
				draw_polyline(bolts,Color(color,fade*.34),6,true)
				draw_polyline(bolts,Color("fff2b3",fade),2,true)
			else:_draw_shot_streak(origin,end,color,fade,"machinegun",false)
		"hell":
			if secondary:
				var shard:=end.lerp(origin,fade)
				draw_line(origin,shard,Color(color,fade*.42),3,true)
				draw_circle(shard,2,Color("ffddb0",fade))
			else:_draw_shot_streak(origin,end,color,fade,"ar",false)
		"heaven":
			draw_line(origin,end,Color(color,fade*.28),5.0,true)
			draw_line(origin,end,Color("eddcfb",fade*.9),1.5,true)
			if secondary:draw_arc(origin,3.0+(1.0-fade)*8,0,TAU,18,Color(color,fade),2.0,true)

func _draw_shot_streak(origin: Vector2, stop: Vector2, color: Color, fade: float, family: String, arrow: bool) -> void:
	var segment := stop-origin
	var length := segment.length()
	if length < 1.0:
		return
	var axis := segment/length
	var head := origin.lerp(stop,1.0-pow(fade,3))
	if arrow:
		var shaft := head-axis*minf(18.0,origin.distance_to(head))
		draw_line(shaft,head,Color("b5a781",fade),2.0,true)
		draw_line(shaft,shaft-axis.rotated(.45)*5,Color("ebe5cf",fade),1.4,true)
		return
	var heavy := family in ["sniper","dmr","machinegun"]
	var width := 2.8 if heavy else 1.0 if family=="shotgun" else 1.8
	var wake := head-axis*minf(origin.distance_to(head),length*.36 if heavy else 47.0)
	draw_line(origin,stop,Color(color,fade*.18),width,true)
	draw_line(wake,head,Color(color,fade*.32),width*2.6,true)
	draw_line(wake.lerp(head,.31),head,Color("fff5d8",fade*.92),width,true)
	if fade>.58:
		var side := axis.orthogonal()*width*2.1
		var flash := origin+axis*minf(length,12.0 if heavy else 7.0)*fade
		draw_colored_polygon(PackedVector2Array([origin-side,flash,origin+side]),Color(color,fade*.8))

func _draw_combat_effect(effect:Dictionary,alpha:float)->void:
	var p:Vector2=effect.pos
	var color:Color=effect.get("color",Color("b9e9e3"))
	var age:float=1.0-alpha
	var direction:Vector2=effect.get("direction",Vector2.RIGHT)
	if direction.length_squared()<0.01:direction=Vector2.RIGHT
	var angle:float=direction.angle()
	match str(effect.kind):
		"shield_hit":
			draw_arc(p,18+age*13,angle-1.05,angle+1.05,12,Color(color,alpha*0.9),3)
			draw_arc(p,22+age*13,angle-0.75,angle+0.75,8,Color("d4f6ee",alpha*0.5),1)
		"shield_break":
			for i in range(8):
				var a:float=i*TAU/8+0.2
				var point:Vector2=p+Vector2.from_angle(a)*(15+age*42)
				draw_line(point,point+Vector2.from_angle(a+0.7)*8,Color(color,alpha),3)
				draw_rect(Rect2(point+Vector2(3,-2),Vector2(3,3)),Color("e3fff1",alpha))
			draw_arc(p,22+age*28,0,TAU,20,Color(color,alpha*0.4),2)
		"impact":
			for i in range(4):
				var ray:=Vector2.from_angle(angle+PI+(i-1.5)*0.55)
				draw_line(p+ray*age*16,p+ray*(age*16+5),Color(color,alpha),2)
			draw_rect(Rect2(p-Vector2(2,2),Vector2(4,4)),Color("f5e5bb",alpha))
		"kill":
			for side in [-1,1]:
				draw_line(p+Vector2(-6,side*6)*(1+age),p+Vector2(6,-side*6)*(1+age),Color(color,alpha),2)
			draw_arc(p,12+age*18,0,TAU,16,Color(color,alpha*0.3),1)

func _draw_boss_territories()->void:
	for boss in game.zombies:
		if boss.kind!="boss" or boss.health<=0:continue
		var home:Vector2=boss.get("home",boss.pos)
		var radius:float=game._boss_leash_range(boss)
		var distance:float=home.distance_to(game.player_pos)
		if absf(distance-radius)>110 and not boss.get("leashing",false):continue
		for i in range(36):
			var angle:float=i*TAU/36
			draw_arc(home,radius,angle,angle+0.10,4,Color(0.84,0.68,0.40,0.42),2)
		if boss.get("leashing",false):
			draw_arc(home,25,0,TAU,20,Color("91b2a3",0.7),2)
			draw_line(home+Vector2(-7,0),home+Vector2(7,0),Color("91b2a3"),2)
			draw_line(home+Vector2(0,-7),home+Vector2(0,7),Color("91b2a3"),2)

func _draw_fire_fan(canvas:Node2D,outline:PackedVector2Array,alpha:float,active:bool)->void:
	if outline.size()<3:return
	var origin:Vector2=outline[0]
	# Draw each clipped wedge separately: a wall can collapse one wedge to zero area.
	for index in range(1,outline.size()-1):
		if absf((outline[index]-origin).cross(outline[index+1]-origin))<1.0:continue
		canvas.draw_colored_polygon(PackedVector2Array([origin,outline[index],outline[index+1]]),Color("fba34b",alpha*(0.36 if active else 0.12)))
	canvas.draw_polyline(outline,Color("ffbc64",alpha*(0.85 if active else 0.95)),3 if active else 2)
	canvas.draw_line(outline[-1],origin,Color("ffbc64",alpha*0.85),2)
	if active:
		for index in range(1,outline.size()):
			var tip:Vector2=outline[index]
			var side:Vector2=origin.direction_to(tip).orthogonal()
			var tongue:float=0.80+0.12*sin(game.clock*15.0+index*1.7)
			if origin.distance_squared_to(tip)<900:continue
			canvas.draw_colored_polygon(PackedVector2Array([origin.lerp(tip,0.13)-side*2,origin.lerp(tip,0.46)-side*8,origin.lerp(tip,tongue),origin.lerp(tip,0.57)+side*7,origin.lerp(tip,0.2)+side*3]),Color("ff7938",alpha*0.80))
			canvas.draw_colored_polygon(PackedVector2Array([origin.lerp(tip,0.18)-side*2,origin.lerp(tip,0.46)-side*4,origin.lerp(tip,tongue*0.8),origin.lerp(tip,0.43)+side*4]),Color("ffda87",alpha*0.90))

func _draw_boss_warnings(canvas:Node2D)->void:
	if game==null:return
	var view:Rect2=game.world._view_bounds(200)
	for entity in game.zombies:
		# Keep warnings visible when a ranged attacker is just outside the camera.
		var warning_view := view.grow(720) if entity.kind in ["boss","rock_thrower","venom_mage","dart_stalker"] or DepthArt.FIGURES.has(entity.kind) else view
		if entity.health<=0 or not warning_view.has_point(entity.pos):continue
		if DepthArt.FIGURES.has(entity.kind) and float(entity.get("windup",0))>0:
			DepthArt.paint_charge(canvas,entity)
		elif entity.kind=="boss":_draw_boss_status(entity,canvas)
		elif entity.kind=="stalker" and entity.get("alert",0)>0:
			_combat_label(canvas,entity.pos+Vector2(-26,-55),"疾行猎手",Color("bddce9"),12)
			if float(entity.get("windup",0))>0:
				var dir:Vector2=entity.get("shot_dir",Vector2.RIGHT)
				canvas.draw_line(entity.pos,entity.pos+dir*180,Color("a6d6ea",0.65),3)
				canvas.draw_arc(entity.pos+dir*180,26,0,TAU,20,Color("a6d6ea",0.6),2)
		elif entity.kind=="brute" and (float(entity.get("windup",0))>0 or float(entity.get("leap_left",0))>0):
			var target:Vector2=entity.get("leap_target",entity.get("aim_point",entity.pos)) if float(entity.get("leap_left",0))>0 else entity.get("aim_point",entity.pos)
			canvas.draw_circle(target,104,Color(0.86,0.49,0.24,0.12));canvas.draw_arc(target,104,0,TAU,40,Color("e7b478"),3)
			canvas.draw_line(entity.pos,target,Color(0.89,0.68,0.43,0.55),2)
			_combat_label(canvas,target+Vector2(-70,-116),"重跃已锁定 · 离开落点",Color("efc69a"))
		elif entity.kind in ["rock_thrower","venom_mage"] and float(entity.get("windup",0))>0:
			var rock: bool = entity.kind=="rock_thrower"
			var target: Vector2 = entity.get("aim_point",entity.pos)
			var radius := float(entity.get("warning_radius",92.0 if rock else 55.0))
			var tint := Color("e8bb86") if rock else Color("bddc82")
			_draw_ranged_landing(canvas,target,radius,tint)
			_combat_label(canvas,target+Vector2(-30,-radius-8),"投石落点" if rock else "毒液落点",tint,12)
		elif entity.kind=="dart_stalker" and float(entity.get("windup",0))>0:
			var direction: Vector2 = entity.get("shot_dir",entity.get("facing",Vector2.RIGHT))
			var end: Vector2 = entity.pos+direction*float(entity.get("warning_range",390.0))
			canvas.draw_dashed_line(entity.pos+direction*16,end,Color("bad886",0.7),2,13)
		elif entity.kind=="flamer" and entity.get("alert",0)>0:
			_combat_label(canvas,entity.pos+Vector2(-38,-61),"灼焰感染者",Color("ffc37a"),12)
			if float(entity.get("windup",0))>0:
				_draw_fire_fan(canvas,entity.get("fire_warning_points",PackedVector2Array()),0.8,false)
				_combat_label(canvas,entity.pos+Vector2(-78,-85),"喷火蓄势 · 向侧面躲避",Color("ffcc8f"))
		elif entity.kind in ["binder","bombardier","herald"] and entity.get("alert",0)>0:
			var name:String={"binder":"缚索者","bombardier":"腐爆投手","herald":"疫群号令者"}[entity.kind]
			_combat_label(canvas,entity.pos+Vector2(-28,-57),name,Color("dbc0d4"),12)
			if float(entity.get("windup",0))>0:
				if entity.kind=="binder":canvas.draw_line(entity.pos,entity.pos+entity.get("shot_dir",Vector2.RIGHT)*460,Color(0.78,0.65,0.86,0.65),3)
				elif entity.kind=="bombardier":
					for offset in [Vector2.ZERO,Vector2(-90,55),Vector2(90,55)]:canvas.draw_arc(entity.get("aim_point",entity.pos)+offset,58,0,TAU,24,Color("adc785"),2)
				else:
					canvas.draw_arc(entity.pos,330,0,TAU,40,Color(0.84,0.62,0.76,0.55),2)
					_combat_label(canvas,entity.pos+Vector2(-72,-80),"集群激励 · 优先击杀",Color("e2afcf"))
		elif entity.kind in ["demon","angel"] and (entity.get("alert",0)>0 or entity.health<entity.max_health):
			_combat_label(canvas,entity.pos+Vector2(-25,-72),"熔翼恶魔" if entity.kind=="demon" else "光翼天使",Color("f0be80") if entity.kind=="demon" else Color("e2ddb8"),12)
			canvas.draw_rect(Rect2(entity.pos+Vector2(-15,-58),Vector2(30,4)),Color("263631"))
			canvas.draw_rect(Rect2(entity.pos+Vector2(-15,-58),Vector2(30*clampf(float(entity.health)/float(entity.max_health),0,1),4)),Color("b77868"))
	for shot in game.projectiles:
		if shot.get("kind","") not in ["boss_blast","boss_pool","boss_beam","judgment_ring","surge_wave"]:continue
		if not view.grow(maxf(float(shot.get("radius",0)),float(shot.get("length",0)))).has_point(shot.pos):continue
		if shot.get("kind","")=="surge_wave":
			_draw_surge30(canvas,shot.pos,float(shot.radius),float(shot.gap_angle),float(shot.gap_half),Color(shot.color),float(shot.get("delay",0))<=0)
			continue
		if shot.get("kind","")=="judgment_ring":
			_draw_judgment_ring(canvas,shot.pos,float(shot.inner_radius),float(shot.radius),Color(shot.color),1-float(shot.life)/float(shot.max))
			continue
		if shot.get("kind","")=="boss_beam":
			var color:Color=shot.get("color",Color("e3ad78"))
			var end:Vector2=shot.pos+shot.direction*float(shot.length)
			var side:Vector2=shot.direction.orthogonal()*float(shot.radius)
			canvas.draw_colored_polygon(PackedVector2Array([shot.pos-side,shot.pos+side,end+side,end-side]),Color(color,0.13))
			canvas.draw_line(shot.pos-side,end-side,Color(color,0.8),2);canvas.draw_line(shot.pos+side,end+side,Color(color,0.8),2)
			canvas.draw_string(font,shot.pos.lerp(end,0.55)+Vector2(-36,-16),"光束即将扫过",HORIZONTAL_ALIGNMENT_LEFT,170,13,color)
			continue
		if shot.get("kind","")=="boss_pool":
			if shot.get("style","")=="zombie_fire":
				var fade:float=minf(1.0,float(shot.life))
				canvas.draw_circle(shot.pos,float(shot.radius),Color(0.94,0.30,0.08,0.25*fade))
				canvas.draw_arc(shot.pos,float(shot.radius),0,TAU,24,Color("f4a14c",0.75*fade),2)
				for ember in range(5):
					var base:Vector2=shot.pos+Vector2.from_angle(ember*TAU/5.0)*(12.0+ember*3.0)
					var rise:float=12.0+5.0*sin(game.clock*9.0+ember)
					canvas.draw_colored_polygon(PackedVector2Array([base+Vector2(-5,3),base+Vector2(2,-rise),base+Vector2(6,3)]),Color("ffac55",fade*0.82))
					canvas.draw_colored_polygon(PackedVector2Array([base+Vector2(-2,3),base+Vector2(1,-rise*0.6),base+Vector2(3,3)]),Color("ffe4a1",fade*0.9))
				if shot.get("warning_label",true):canvas.draw_string(font,shot.pos+Vector2(-45,-float(shot.radius)-7),"燃烧地面 · 绕行",HORIZONTAL_ALIGNMENT_LEFT,150,12,Color("ffd18d",fade))
				continue
			if shot.get("style","")=="venom_corrosion":
				var radius := float(shot.radius)
				var fade := minf(1.0,float(shot.life))
				canvas.draw_circle(shot.pos,radius,Color("628d46",0.24*fade))
				canvas.draw_arc(shot.pos,radius,0,TAU,28,Color("a8d773",0.85*fade),2)
				for index in range(5):
					var offset := Vector2.from_angle(index*TAU/5.0)*radius*0.62
					var bubble := fposmod(game.clock*0.9+index*0.27,1.0)
					canvas.draw_arc(shot.pos+offset-Vector2(0,5*bubble),2+bubble*4,0,TAU,10,Color("bddb83",fade*(1.0-bubble)*0.72),1)
				if shot.get("warning_label",true):
					_combat_label(canvas,shot.pos+Vector2(-39,-radius-7),"护甲腐蚀 · 绕行",Color("d9e6a0",fade),12)
				continue
			canvas.draw_circle(shot.pos,float(shot.radius),Color(0.50,0.67,0.23,0.24))
			canvas.draw_arc(shot.pos,float(shot.radius),0,TAU,24,Color("a9ce6c",0.7),2)
			canvas.draw_string(font,shot.pos+Vector2(-45,-float(shot.radius)-7),"残留毒液 · 绕行",HORIZONTAL_ALIGNMENT_LEFT,150,12,Color("d3e495"))
			continue
		var color:Color=shot.get("color",Color("e3a168"))
		var radius:float=float(shot.radius)
		var style: String = shot.get("style","")
		if style in ["depth_bind","depth_pumpkin","depth_snowburst","depth_bomb","depth_blink"]:
			DepthArt.blast_warning(canvas,shot,game.clock)
			continue
		if style in ["rock_throw","venom_lob"]:
			var progress := clampf(1.0-float(shot.life)/maxf(0.01,float(shot.get("max",1.25))),0.0,1.0)
			_draw_ranged_landing(canvas,shot.pos,radius,color,progress)
			var origin: Vector2 = shot.get("origin",shot.pos)
			var air := origin.lerp(shot.pos,progress)-Vector2(0,sin(PI*progress)*62.0)
			if style=="rock_throw":
				canvas.draw_colored_polygon(PackedVector2Array([air+Vector2(-12,2),air+Vector2(-9,-8),air+Vector2(3,-11),air+Vector2(11,-5),air+Vector2(13,4),air+Vector2(4,10),air+Vector2(-6,8)]),Color("877c65"))
				canvas.draw_colored_polygon(PackedVector2Array([air+Vector2(-12,2),air+Vector2(-9,-8),air+Vector2(3,-11),air+Vector2(7,-7),air+Vector2(1,-2)]),Color("c6ba9c"))
			else:
				canvas.draw_circle(air,9,Color("4f7544",0.65))
				canvas.draw_circle(air,6,color)
				canvas.draw_rect(Rect2(air-Vector2(3,4),Vector2(4,4)),Color("e7efad"))
			if shot.get("warning_label",true):
				_combat_label(canvas,shot.pos+Vector2(-30,-radius-8),"投石落点" if style=="rock_throw" else "毒液落点",color,12)
			continue
		canvas.draw_circle(shot.pos,radius,Color(color,0.13))
		canvas.draw_arc(shot.pos,radius,0,TAU,32,Color(color,0.9),3)
		canvas.draw_arc(shot.pos,radius-6,-PI/2,-PI/2+TAU*(1-float(shot.life)/float(shot.get("max",1.25))),32,color,4)
		if shot.get("warning_label",true):_combat_label(canvas,shot.pos+Vector2(-45,-radius-10),"熔火柱 · 立即离开" if shot.get("style","")=="hell_pillar" else "即将落地",color,12)

func _draw_ranged_landing(canvas: Node2D, point: Vector2, radius: float, tint: Color, progress: float=0.0) -> void:
	canvas.draw_circle(point,radius,Color(tint,0.10+progress*0.09))
	canvas.draw_arc(point,radius,0,TAU,32,Color(tint,0.82),2)
	for cross: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
		canvas.draw_line(point-cross*8,point+cross*8,Color(tint,0.85),2)
	if progress>0.0:
		canvas.draw_arc(point,radius-5.0,-PI/2,-PI/2+TAU*progress,24,tint,3)

func _combat_label(canvas:Node2D,p:Vector2,label:String,color:Color,size:int=13)->void:
	var width:float=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	canvas.draw_rect(Rect2(p+Vector2(-4,-size-1),Vector2(width+8,size+6)),Color(0.055,0.08,0.08,0.78))
	canvas.draw_string(font,p,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _draw_surge30(canvas:Node2D,p:Vector2,radius:float,gap:float,half:float,color:Color,active:bool)->void:
	var start:float=gap+half;var end:float=gap+TAU-half
	canvas.draw_arc(p,radius,start,end,64,Color(color,0.15 if not active else 0.28),16 if active else 3)
	canvas.draw_arc(p,radius,start,end,64,Color(color,0.70),3)
	if active:
		canvas.draw_arc(p,maxf(1,radius-7),start,end,64,Color("f4e7c9",0.7),2)
		for i in range(16):
			var angle:float=lerpf(start,end,(i+0.5)/16.0);var dir:=Vector2.from_angle(angle)
			canvas.draw_line(p+dir*(radius-13),p+dir*(radius+5),Color(color,0.4),2)
	for angle in [gap-half,gap+half]:canvas.draw_line(p+Vector2.from_angle(angle)*25,p+Vector2.from_angle(angle)*460,Color("92d6ac",0.55),2)

func _draw_judgment_ring(canvas:Node2D,p:Vector2,inner:float,outer:float,color:Color,progress:float)->void:
	for index in range(48):
		var a:float=TAU*index/48;var b:float=TAU*(index+1)/48
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2.from_angle(a)*inner,p+Vector2.from_angle(a)*outer,p+Vector2.from_angle(b)*outer,p+Vector2.from_angle(b)*inner]),Color(color,0.10))
	canvas.draw_arc(p,outer,0,TAU,64,Color(color,0.80),3);canvas.draw_arc(p,inner,0,TAU,48,Color("9ed6b0"),3)
	canvas.draw_arc(p,outer-6,-PI/2,-PI/2+TAU*clampf(progress,0,1),64,color,4)
	_combat_label(canvas,p+Vector2(-76,inner-22),"安全内圈 · 靠近或撤出外环",Color("bfe7bd"),14)

func _draw_forge_fixture(canvas: Node2D, enemy: Dictionary) -> void:
	if not game.forge_fixture_visible(enemy):
		return
	var point: Vector2 = game.forge_fixture_point(enemy)
	var exposed: bool = game.forge_fixture_exposed(enemy)
	var outline := Color("e6b875") if exposed else Color("52635f")
	var node := PackedVector2Array([point+Vector2(-10,0),point+Vector2(0,-8),point+Vector2(10,0),point+Vector2(0,8),point+Vector2(-10,0)])
	canvas.draw_line(enemy.pos+Vector2(0,-18),point,Color("273236"),3,true)
	canvas.draw_colored_polygon(node,Color("363d3b"))
	canvas.draw_polyline(node,outline,2,true)
	if exposed:
		canvas.draw_line(point-Vector2(3,0),point+Vector2(3,0),Color("fff1c0"),2,true)
		canvas.draw_string_outline(font,point+Vector2(-40,-13),game.forge_mechanism_name(),HORIZONTAL_ALIGNMENT_CENTER,80,11,2,Color("192528"))
		canvas.draw_string(font,point+Vector2(-40,-13),game.forge_mechanism_name(),HORIZONTAL_ALIGNMENT_CENTER,80,11,outline)

func _draw_boss_status(entity:Dictionary,canvas:Node2D)->void:
	_draw_forge_fixture(canvas,entity)
	var p:Vector2=entity.pos
	var variant:String=str(entity.get("boss_variant",""))
	var identity:Dictionary=RaidCatalog.boss_profile(variant)
	var header:Vector2=p+Vector2(0,BossModel.archive_bounds(variant).position.y+55)
	var second_form: bool = int(entity.get("boss_form",1))==2
	_combat_label(canvas,header+Vector2(-50,-77),str(identity.name)+(" · 第二阶段" if second_form else ""),Color(identity.color))
	if second_form and variant=="michael" and game._bounded_raid_pursuit():
		if WorkshopGear.exposed(entity):
			var hinge := WorkshopGear.wing_position(entity)
			var copper := Color("ffc078")
			var pulse := 2.0*sin(game.clock*8.0)
			canvas.draw_line(p+Vector2(0,-23),hinge,copper,2,true)
			for side in range(4):
				var start := float(side)*PI*.5+.1
				canvas.draw_arc(hinge,WorkshopGear.WING_RADIUS+3.0+pulse,start,start+1.1,8,copper,2.5,true)
			canvas.draw_circle(hinge,3.0,Color("fff0cb"))
			_combat_label(canvas,hinge+Vector2(15,-8),"翼甲铰点",copper,12)
		elif float(entity.get("wing_breach",0.0))>0.0:
			_combat_label(canvas,header+Vector2(-39,-99),"破甲  %.1f 秒"%float(entity.wing_breach),Color("ffd591"),14)
	if second_form:
		var halo := Color("f89163") if variant=="satan" else Color("f6e59d")
		var time := float(game.clock)
		var orbit := 33.0+2.0*sin(time*4.0)
		for index in range(3):
			var angle := time*0.72+index*TAU/3.0
			canvas.draw_arc(p+Vector2(0,6),orbit,angle,angle+1.13,14,Color(halo,0.66),2.0)
		var rebirth := float(entity.get("boss_rebirth",0.0))
		if rebirth>0.0:
			var progress := 1.0-clampf(rebirth/0.9,0.0,1.0)
			canvas.draw_circle(p,30.0+progress*112.0,Color(halo,(1.0-progress)*0.22))
			canvas.draw_arc(p,30.0+progress*112.0,0,TAU,48,Color(halo,1.0-progress*0.7),3.5)
			_combat_label(canvas,header+Vector2(-34,-101),"第二阶段觉醒",halo,15)
	if entity.health<entity.max_health or entity.get("alert",0)>0 or entity.get("leashing",false):
		canvas.draw_rect(Rect2(header+Vector2(-30,-66),Vector2(60,5)),Color("263631"))
		canvas.draw_rect(Rect2(header+Vector2(-30,-66),Vector2(60*clampf(float(entity.health)/maxf(1,float(entity.max_health)),0,1),5)),Color("b1c4b1") if entity.get("leashing",false) else Color("d6a172"))
		if float(entity.get("shield_max",0))>0:
			canvas.draw_rect(Rect2(header+Vector2(-30,-72),Vector2(60,3)),Color("213b45"))
			canvas.draw_rect(Rect2(header+Vector2(-30,-72),Vector2(60*clampf(float(entity.get("shield",0))/float(entity.shield_max),0,1),3)),Color("74c5db"))
	if entity.get("leashing",false):
		canvas.draw_arc(p,40,0,TAU,24,Color("a3bdb2",0.6),2)
		_combat_label(canvas,header+Vector2(-111,-100),"回巢中 · 暂不受伤，归位恢复",Color("c3d6c9"))
		return
	if entity.has("raid_cast") and entity.raid_cast.active():
		entity.raid_cast.paint(canvas)
		_combat_label(canvas,header+Vector2(-40,-101),entity.raid_cast.attack_name(),Color(identity.color),14)
		return
	var phase:float=float(entity.get("phase",0))
	var action:String=str(entity.get("boss_action","idle"))
	if entity.get("dungeon_invulnerable",false):
		canvas.draw_arc(p,45,0,TAU,28,Color("b4dce7"),3)
		canvas.draw_string(font,p+Vector2(-75,-100),"机制护罩 · 寻找破绽",HORIZONTAL_ALIGNMENT_LEFT,220,13,Color("c5e3ed"))
	if phase<=0 and float(entity.get("charge_time",0))<=0 and int(entity.get("burst_left",0))<=0:return
	var direction:Vector2=entity.get("shot_dir",entity.get("facing",Vector2.DOWN))
	var angle:float=direction.angle()
	var progress:float=1.0-clampf(phase/maxf(0.01,float(entity.get("phase_max",1))),0,1)
	var color:=Color(identity.color)
	var label:String=""
	var reach:=float(entity.get("cast_reach",1.0))
	match action:
		"surge_ring":
			_draw_surge30(canvas,p,60+progress*50,angle+PI/2,PI/4,color,false)
			canvas.draw_arc(p,460*reach,angle+PI/2-PI/4,angle+PI/2+PI/4,24,Color("a8e5be",0.7),3)
			label="二连共振 · 进入绿扇区" if int(entity.get("boss_stage",1))==3 else "共振潮汐 · 进入绿扇区"
		"hell_fan":
			for index in range(7):
				var ray:Vector2=direction.rotated(-0.84+index*0.28)
				canvas.draw_line(p+ray*30,p+ray*702*reach,Color(color,0.6),3)
			canvas.draw_arc(p,702*reach,angle-0.84,angle+0.84,24,Color(color,0.40),2)
			label="熔狱扇波 · 横移穿过间隙"
		"hell_pillars":
			var target:Vector2=entity.get("aim_point",game.player_pos)
			for index in range(3):canvas.draw_arc(target+Vector2((index-1)*105,0),64*reach,0,TAU,28,Color(color,0.85),3)
			label="火柱追踪 · 保持移动" if phase>0.75 else "火柱已锁定 · 离开圆圈"
		"holy_cross":
			for index in range(4):
				var ray:Vector2=direction.rotated(index*PI/2)
				canvas.draw_line(p+ray*28,p+ray*610*reach,Color(color,0.75),4)
			label="交叉光波 · 斜向离开光路"
		"judgment_ring":
			_draw_judgment_ring(canvas,p,145*reach,320*reach,color,progress)
			label="裁决之环 · 进入绿圈或撤远"
		"slam":
			canvas.draw_circle(p,158*reach,Color(0.8,0.32,0.17,0.11))
			canvas.draw_arc(p,158*reach,0,TAU,48,Color(color,0.8),3)
			canvas.draw_arc(p,151*reach,-PI/2,-PI/2+TAU*progress,48,Color("f4c183"),4)
			label="震地蓄力 · 离开红圈"
		"flame_cross","prism_lance":
			var angles:Array=[0.0,PI/2,PI,PI*1.5] if action=="flame_cross" else [-0.55,0.0,0.55]
			for offset in angles:
				var ray:Vector2=direction.rotated(offset)
				canvas.draw_line(p+ray*30,p+ray*540*reach,Color(color,0.55),3)
			label="十字焚烧 · 移入斜角" if action=="flame_cross" else "棱镜光束 · 穿过空隙"
		"storm_marks":
			var target:Vector2=entity.get("aim_point",game.player_pos)
			for i in range(4):canvas.draw_arc(target+Vector2.from_angle(i*PI/2)*95,67*reach,0,TAU,24,Color(color,0.7),2)
			label="连锁雷击 · 远离落点"
		"dual_barrage":
			for side in [-1,1]:
				canvas.draw_line(p+direction.orthogonal()*side*20,p+direction.rotated(side*0.30)*600*reach,Color(color,0.6),2)
			label="双核能量扫射 · 绕侧掩护"
		"mortar","toxic_lob":
			var target:Vector2=entity.get("aim_point",game.player_pos)
			for offset in [Vector2.ZERO,Vector2(-105,55),Vector2(105,55)]:
				canvas.draw_arc(target+offset,(72 if action=="toxic_lob" else 86)*reach,0,TAU,28,Color(color,0.65),2)
			canvas.draw_line(p,target,Color(color,0.22),1)
			label="毒液抛射 · 离开绿圈" if action=="toxic_lob" else "炮击锁定 · 离开落点"
		"frost_ring":
			canvas.draw_arc(p,340*reach,0,TAU,48,Color(color,0.3),2)
			for i in range(8):
				var ray:Vector2=Vector2.from_angle(angle+TAU*i/8)
				canvas.draw_line(p+ray*40,p+ray*(100+progress*240)*reach,Color(color,0.55),2)
			label="冰晶放射 · 从间隙穿过"
		"fan","captain_burst":
			var cone:=PackedVector2Array([p])
			for i in range(13):cone.append(p+Vector2.from_angle(angle-0.46+i*0.92/12)*430*reach)
			canvas.draw_colored_polygon(cone,Color(0.83,0.49,0.22,0.08))
			canvas.draw_arc(p,430*reach,angle-0.46,angle+0.46,18,Color(color,0.65),2)
			var rays:int=7 if action=="captain_burst" else (5 if game.game_mode=="extraction" else 3)
			for i in range(rays):
				var ray:Vector2=direction.rotated(-0.46+i*0.92/maxi(1,rays-1))
				canvas.draw_line(p+ray*35,p+ray*minf(430,70+progress*360)*reach,Color(color,0.44),2)
			label="水压扇射 · 横向闪避" if variant=="breaker" else ("舰长齐射 · 横向闪避" if variant=="captain" else "碎石扇射 · 横向闪避")
		"charge":
			var side:Vector2=direction.orthogonal()*25
			var end:Vector2=p+direction*(225 if phase>0 else 70)*reach
			canvas.draw_colored_polygon(PackedVector2Array([p-side,p+side,end+side,end-side]),Color(0.84,0.34,0.20,0.14))
			canvas.draw_line(p-side,end-side,Color(color,0.8),2);canvas.draw_line(p+side,end+side,Color(color,0.8),2)
			canvas.draw_line(end-direction*15-side*0.5,end,Color("efc18b"),3)
			canvas.draw_line(end-direction*15+side*0.5,end,Color("efc18b"),3)
			label="冲锋蓄力 · 让开路线" if phase>0 else "冲锋"
	if label!="":_combat_label(canvas,header+Vector2(-78,-100),label,Color("efd2a6"))
