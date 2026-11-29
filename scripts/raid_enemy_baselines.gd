extends RefCounted
## Intrinsic stats used by both the spawn/AI loop and its field guide.

const Deep=preload("res://scripts/depth_infected.gd")
const Encounters=preload("res://scripts/depth_encounters.gd")
const Night=preload("res://scripts/night_raid.gd")
const Special=preload("res://scripts/raid_special_infected.gd")
const SCREAMER_RAID_SCREAM_DAMAGE := 6.0
const BRUTE_RAID_LEAP_DAMAGE := 28.0
const VOLATILE_RAID_BLAST_DAMAGE := 27.5
const BODY_HEALTH={"boss":262.5,"runner":55.0,"stalker":48.0,"spitter":60.0,"zombie":75.0,"gunner":85.0,"elite":150.0,"brute":195.0,"rock_thrower":195.0,"venom_mage":85.0,"dart_stalker":70.0,"crawler":35.0,"screamer":42.0,"volatile":38.0,"demon":130.0,"angel":115.0,"binder":65.0,"bombardier":80.0,"herald":75.0,"flamer":90.0,"night_stalker":78.0,"night_witch":105.0,"night_blade":120.0,"ghost":92.0}
const PACE={"zombie":48.0,"runner":87.0,"stalker":122.0,"brute":32.0,"crawler":74.0,"screamer":42.0,"volatile":58.0,"night_stalker":91.0,"night_witch":52.0,"night_blade":68.0,"rock_thrower":32.0,"dart_stalker":67.0,"demon":62.0,"angel":58.0,"binder":54.0,"bombardier":40.0,"herald":46.0,"ghost":77.0}

static func spawn_health(kind:String,variant:String,world_scale:float,tier:String,spawn_tier:String,depth:int)->float:
	var health:=float(BODY_HEALTH.get(kind,75.0))
	if kind==RaidCatalog.ACE_KIND:health=float(BODY_HEALTH.elite)
	if Deep.ATTRIBUTES.has(kind):health=float(Deep.ATTRIBUTES[kind][3])
	elif Encounters.HEALTH.has(kind):health=Encounters.HEALTH[kind]
	health*=world_scale
	if kind=="boss" and not variant.is_empty():health*=float(RaidCatalog.boss_profile(variant,tier).health)
	if not tier.is_empty():
		health*=float(RaidCatalog.combat_profile(kind,tier).health_mult)
		health*=RaidCatalog.enemy_spawn_health_scale(kind,spawn_tier,depth)
	return health

static func pace(kind:String,variant:String="")->float:
	if kind=="boss":return 76.0 if variant=="charger" else 62.0
	if RaidCatalog.is_human(kind):return 76.0
	if Encounters.DEPTHS.has(kind):return 62.0
	if Deep.ATTRIBUTES.has(kind):return float(Deep.ATTRIBUTES[kind][4])
	return float(PACE.get(kind,45.0))

static func sight(kind:String,sprinting:bool,armed_tier:String)->float:
	if RaidCatalog.is_human(kind):
		return (580.0 if RaidCatalog.is_elite_gunner(kind) else 540.0)+(80.0 if armed_tier in ["black","despair","no_return"] else 0.0)
	if Night.ENEMY_NAMES.has(kind) or Deep.NAMES.has(kind) or Encounters.DEPTHS.has(kind) or kind=="ghost":return 495.0
	if Special.ATTACKS.has(kind):return 470.0
	if kind in ["demon","angel","binder","bombardier","herald","brute","stalker","flamer"]:return 450.0
	if kind=="spitter":return 410.0
	return 320.0 if sprinting else 250.0

static func boss_sight(depth:int,bounded:bool)->float:
	return (920.0 if depth>=5 else 795.0) if bounded else (1250.0 if depth>=5 else 1100.0)

static func boss_action(variant:String,distance:float,counter:int)->String:
	if distance<145:return "slam"
	match variant:
		"satan":return "hell_fan" if counter%2==1 else "hell_pillars"
		"michael":return "holy_cross" if counter%2==1 else "judgment_ring"
		"toxic":return "toxic_lob"
		"frost":return "frost_ring"
		"artillery":return "mortar"
		"charger":return "charge"
		"captain":return "captain_burst"
		"inferno":return "flame_cross"
		"sentinel":return "prism_lance"
		"storm":return "storm_marks"
		"seraph":return "dual_barrage" if counter%2==1 else "prism_lance"
	return "charge" if counter%2==0 and distance<340 else "fan"

static func regional_spell(z:Dictionary,target_position:Vector2,power:float,walkable:Callable,reach:float=1.0)->Array:
	var projectiles:=[]
	var variant:=str(z.boss_variant)
	var tint:=Color(RaidCatalog.boss_profile(variant).color)
	match str(z.boss_action):
		"mortar","toxic_lob":
			var target:Vector2=z.get("aim_point",target_position)
			for offset in [Vector2.ZERO,Vector2(-105,55),Vector2(105,55)]:
				var point:Vector2=target+offset
				if walkable.call(point,6):projectiles.append({"pos":point,"velocity":Vector2.ZERO,"life":1.25,"max":1.25,"radius":(72.0 if variant=="toxic" else 86.0)*reach,"color":tint,"kind":"boss_blast","toxic":variant=="toxic","damage":(16 if variant=="toxic" else 26)*power,"source_id":z.get("id","")})
		"flame_cross","prism_lance":
			var angles:Array=[0.0,PI/2,PI,PI*1.5] if z.boss_action=="flame_cross" else [-0.55,0.0,0.55]
			for angle in angles:
				var dir:Vector2=z.get("shot_dir",z.facing).rotated(angle)
				projectiles.append({"kind":"boss_beam","pos":z.pos,"velocity":Vector2.ZERO,"direction":dir,"length":540.0*reach,"radius":26.0 if z.boss_action=="flame_cross" else 19.0,"life":0.9,"max":0.9,"damage":33*power,"color":tint,"source_id":z.get("id","")})
		"storm_marks":
			var target:Vector2=z.get("aim_point",target_position)
			for i in range(4):
				var point:Vector2=target+Vector2.from_angle(i*PI/2)*95
				projectiles.append({"kind":"boss_blast","pos":point,"velocity":Vector2.ZERO,"life":0.7+i*0.22,"max":0.7+i*0.22,"radius":67.0*reach,"damage":25*power,"color":tint,"source_id":z.get("id","")})
	return projectiles
