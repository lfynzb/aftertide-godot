extends RefCounted
## Rolls keep their saved grade and magnitude. This table maps them to additive
## combat values; units are shared by the workshop, hover cards and stat details.
const Elemental := preload("res://scripts/elemental.gd")
const ALIASES := {
	"power":"damage", "tempo":"fire_rate", "reach":"range", "loader":"reload",
	"silent":"suppression", "guardian":"armor", "resistance":"armor", "resurgence":"shield_regen",
}
const EFFECTS := {
	"damage":["damage_flat",52.0,"点"], "melee_impact":["damage_flat",72.0,"点"],
	"fire_rate":["cooldown_flat",0.32,"秒"], "melee_tempo":["cooldown_flat",0.70,"秒"],
	"crit_chance":["crit_chance_flat",65.0,"点"], "crit_damage":["crit_damage_flat",82.0,"点"],
	"penetration":["penetration_flat",420.0,"点"],
	"reload":["reload_flat",2.4,"秒"], "magazine":["magazine_flat",42.0,"发"],
	"range":["range_flat",170.0,"点"], "melee_reach":["range_flat",18.0,"点"],
	"vision":["view_flat",85.0,"点"], "melee_vision":["view_flat",85.0,"点"],
	"precision":["accuracy_flat",115.0,"点"], "pellet_spread":["pellet_spread_degrees",5.7,"度"],
	"suppression":["noise_flat",250.0,"点"], "melee_quiet":["noise_flat",95.0,"点"],
	"melee_coverage":["coverage_flat",76.0,"点"], "melee_efficiency":["stamina_cost_flat",7.0,"点"],
	"storage_rows":["grid_rows_add",1.0,"行"], "storage_columns":["grid_columns_add",1.0,"列"],
	"health_cap":["health_cap_add",1.0,"点"], "control_resistance":["control_seconds_flat",1.10,"秒"],
	"damage_reduction":["guard_flat",110.0,"点"], "armor":["armor_rating_flat",750.0,"点"],
	"shield":["shield_add",1.0,"点"], "shield_regen":["shield_regen_add",1.0,"点/秒"],
	"mobility":["move_speed_flat",175.0,"点/秒"], "recovery":["stamina_regen_flat",15.0,"点/秒"],
	"hauler":["capacity_add",1.0,"kg"], "compression":["weight_flat",44.0,"kg"],
}
const FLAT_WEAPON_STATS := [
	"damage_flat", "cooldown_flat", "crit_chance_flat", "crit_damage_flat", "penetration_flat",
	"reload_flat", "magazine_flat", "range_flat", "view_flat", "accuracy_flat", "noise_flat", "pellet_spread_degrees",
	"coverage_flat", "stamina_cost_flat",
]
const FLAT_DEFENSE_STATS := [
	"armor_rating_flat", "guard_flat", "control_seconds_flat", "move_speed_flat", "stamina_regen_flat", "weight_flat", "overload_speed_flat",
]

static func canonical(id: String) -> String:
	return ALIASES.get(id,id)

static func effect(id: String) -> Array:
	if Elemental.RESONANCE_AFFIXES.has(id):return [id,1.0,"层"]
	return EFFECTS.get(canonical(id),[])

static func value(id: String, raw: float, scale: float) -> float:
	if Elemental.RESONANCE_AFFIXES.has(id):return 1.0
	return snappedf(raw*scale*float(effect(id)[1]),0.01)
