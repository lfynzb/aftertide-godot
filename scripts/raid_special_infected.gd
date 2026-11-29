extends RefCounted

const DONORS := {"rock_thrower":"brute", "venom_mage":"spitter", "dart_stalker":"stalker"}
const BACKUP_DONORS := ["zombie", "runner", "crawler"]
const ATTACKS := {
	"rock_thrower":{"range":340.0,"radius":92.0,"windup":1.0,"flight":.56,"cooldown":4.6,"damage":12.0,"style":"rock_throw","color":Color("d5b285")},
	"venom_mage":{"range":410.0,"radius":55.0,"windup":.95,"flight":.68,"cooldown":4.4,"damage":0.0,"style":"venom_lob","color":Color("9fce72")},
	"dart_stalker":{"range":390.0,"windup":.83,"cooldown":3.8,"damage":7.0,"color":Color("cae385")},
}

static func promote_for_depth(spawns: Array, world_seed: int, depth: int) -> void:
	if depth<=0:return
	var count := 1 + floori(float(depth)/4.0)
	for kind: String in DONORS:
		var roll := RandomNumberGenerator.new()
		roll.seed=world_seed^absi(kind.hash())
		var matching: Array = spawns.filter(func(entry: Dictionary): return entry.kind==DONORS[kind])
		var reserves: Array = spawns.filter(func(entry: Dictionary): return entry.kind in BACKUP_DONORS)
		for index in range(count):
			var candidates := reserves if matching.is_empty() else matching
			if candidates.is_empty():break
			var spawn: Dictionary = candidates.pop_at(roll.randi_range(0,candidates.size()-1))
			spawn.kind=kind

static func throw_projectile(enemy: Dictionary, damage_multiplier: float) -> Dictionary:
	var attack: Dictionary = ATTACKS[enemy.kind]
	var origin: Vector2 = enemy.pos
	var shot := {"origin":origin,"damage":float(attack.damage)*damage_multiplier,"source_id":enemy.id,"color":attack.color}
	if enemy.kind=="dart_stalker":
		var speed := 455.0
		var direction: Vector2 = enemy.shot_dir
		shot.merge({"kind":"poison_dart","pos":origin+direction*16.0,"velocity":direction*speed,"life":(float(attack.range)-16.0)/speed,"radius":5.0,"hit_slot":"legs"})
	else:
		shot.merge({"kind":"boss_blast","style":attack.style,"pos":enemy.aim_point,"velocity":Vector2.ZERO,"life":attack.flight,"max":attack.flight,"radius":attack.radius})
	return shot
