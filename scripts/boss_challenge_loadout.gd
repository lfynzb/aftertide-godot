extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")
const PRESETS := {
	"standard":{"name":"通用射击","weapons":["m4a1","glock17"]},
	"close":{"name":"贴身突破","weapons":["remington870","crowbar"]},
	"precision":{"name":"远距狙击","weapons":["m24","mp5"]},
}
const DEFAULT := "standard"
const WEAPON_SLOTS := ["weapon","secondary"]

static func saved_choice(choice: String) -> String:
	return choice if PRESETS.has(choice) else DEFAULT

static func equip(state, choice: String) -> void:
	var kit: Array = []
	var gear: Dictionary = state.equipped.duplicate()
	for slot in gear:
		gear[slot] = ""
	var preset: Dictionary = PRESETS[saved_choice(choice)]
	for index in WEAPON_SLOTS.size():
		var item: Dictionary = state._entry(str(preset.weapons[index]),1,0)
		item.grid_x = -1
		item.grid_y = -1
		if Catalog.items()[item.id].kind == "gun":
			item.ammo = int(weapon_stats(item).magazine)
			item.preferred_ammo_rarity = 0
		kit.append(item)
		gear[WEAPON_SLOTS[index]] = item.uid
	state.inventory = kit
	state.equipped = gear
	state.active_weapon_slot = "weapon"
	state.challenge_kit = true
	state.health = state.max_health()
	state.stamina = state.max_stamina()
	state.shield = 0.0
	state.shield_recharge_delay = 0.0
	state.buffs = {}

static func weapon_stats(entry: Dictionary) -> Dictionary:
	var stats: Dictionary = Catalog.weapon_stats({"id":str(entry.get("id",""))})
	var kind: String = stats.kind
	var weapon_class := str(stats.get("gun_class",""))
	var interval := float(stats.cooldown)
	var target_dps := 100.0
	if kind == "melee" or weapon_class == "shotgun":
		target_dps = 120.0
	elif weapon_class in ["sniper","bow"]:
		target_dps = 110.0
	var magazine := maxi(1,int(stats.magazine))
	var reload := float(stats.reload) / float(magazine) if kind == "gun" else 0.0
	stats.damage = target_dps * (interval + reload)
	stats.crit_chance = 0.0
	stats.crit_damage = 1.0
	stats.penetration = 0.0
	stats.penetration_bonus = 0.0
	stats.armor_bypass = 0.0
	stats.ammo_rarity = 0
	stats.ammo_damage_mult = 1.0
	return stats
