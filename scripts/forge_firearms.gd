extends RefCounted
## Firing patterns divide one round's damage between its contacts.
const DESCRIPTIONS := {
	"dam":"八枚霰弹分成左右两束，瞄准可收紧两束之间的空隙。",
	"lab":"双翼各射出半发威力的弹流，在前方交叉，近身可同时拦住两侧目标。",
	"harbor":"击中目标时可向附近另一名敌人接电。双目标分摊本发伤害，各占七成和三成。",
	"hell":"击中敌人后，弹芯向周围崩出碎片。附近如有其他敌人，三成伤害由最多三名敌人分摊。",
	"heaven":"镜束可穿过第一名敌人命中其身后的第二名。贯穿时前后目标分别承受六成和四成伤害。",
}

static func shotgun_offset(index: int, pellets: int, spread: float) -> float:
	var step := float(index) / maxi(1, pellets - 1) * 2.0 - 1.0
	return signf(step) * lerpf(.24, 1.0, absf(step)) * spread

static func wings(game, direction: Vector2, reach: float, wing: int) -> Dictionary:
	var lateral := direction.orthogonal() * (9.0 if wing == 0 else -9.0)
	var origin: Vector2 = game.player_pos + lateral
	if not game._shot_line_clear(game.player_pos, origin):
		origin = game.player_pos
	var convergence: Vector2 = game.player_pos + direction * minf(96.0, reach * .38)
	var ray := origin.direction_to(convergence)
	return {"origin":origin, "direction":ray}

static func split_impact(game, region: String, first: Dictionary, direction: Vector2, reach: float) -> Array:
	if region not in ["harbor", "hell", "heaven"] or first.enemy == null:
		return []
	var center: Vector2 = first.end
	var primary: Dictionary = first.enemy
	if region == "heaven":
		var remaining := reach - center.distance_to(game.player_pos)
		if remaining <= 1.0:
			return []
		# A hit may snap to a boss's wing or the edge of a body. Continue on the incident ray.
		var start: Vector2 = game.player_pos + direction * (center - game.player_pos).dot(direction)
		var pierced: Dictionary = game._trace_player_pellet(direction, remaining, start, primary)
		if pierced.enemy == null:
			return []
		return [pierced]
	var radius := 104.0 if region == "harbor" else 68.0
	var nearby: Array[Dictionary] = []
	for enemy: Dictionary in game.zombies:
		if is_same(enemy, primary) or enemy.health <= 0.0 or enemy.get("loot_dropped",false) or enemy.get("leashing",false) or preload("res://scripts/raid_ghost.gd").phased(enemy):
			continue
		var point: Vector2 = enemy.pos
		if center.distance_squared_to(point) > radius * radius or game.player_pos.distance_squared_to(point) > reach * reach:
			continue
		if game._shot_line_clear(center, point):
			nearby.append(enemy)
	nearby.sort_custom(func(a: Dictionary, b: Dictionary): return center.distance_squared_to(a.pos) < center.distance_squared_to(b.pos))
	var result := []
	for enemy: Dictionary in nearby.slice(0,1 if region == "harbor" else 3):
		result.append({"enemy":enemy,"end":enemy.pos,"wing":false})
	return result

static func add_hit(groups: Array, trace: Dictionary, share: float) -> void:
	if trace.enemy == null:
		return
	for group: Dictionary in groups:
		if is_same(group.enemy, trace.enemy):
			group.share += share
			group.wing = group.wing or trace.get("wing",false)
			return
	groups.append({"enemy":trace.enemy,"share":share,"wing":trace.get("wing",false)})
