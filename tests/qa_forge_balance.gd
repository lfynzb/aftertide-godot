extends SceneTree
## Compare catalog-backed sustained output under identical weapon, ammo and aim baselines.
const Gear := preload("res://scripts/forge_gear.gd")
const Chapters := preload("res://scripts/forge_chapters.gd")
const Rooms := preload("res://scripts/forge_rooms.gd")
const Elements := preload("res://scripts/elemental.gd")

func _initialize() -> void:
	run.call_deferred()

func add_gear(state: SurvivalState, id: String, slot: String, level: int) -> Dictionary:
	var item := state._entry(id,1,6)
	item.upgrade=level
	item.ammo_rarity=6
	GameCatalog.normalize_enhancement(item)
	state.inventory.append(item)
	state.equipped[slot]=item.uid
	return item

func measure(state: SurvivalState, item: Dictionary) -> Dictionary:
	var stats := state.weapon_stats()
	var raw := float(stats.damage)*float(stats.ammo_damage_mult)+float(stats.get("forge_shot_flat",0))
	var stage := Elements.stage(item)
	var critical := 1.0+float(stats.crit_chance)*(float(stats.crit_damage)-1.0)
	var shot := raw*((1.0-Elements.conversion(stage))*critical+Elements.conversion(stage)+Elements.bonus(stage)+float(stats.get("forge_set_ratio",0)))+float(stats.get("forge_element_flat",0))
	var cycle := float(stats.cooldown)*int(stats.magazine)+float(stats.reload)
	return {"shot":snappedf(shot,.01),"dps":snappedf(shot*int(stats.magazine)/cycle,.01),
		"rounds_60s":snappedf(60*int(stats.magazine)/cycle,.01),"mag":int(stats.magazine)}

func run() -> void:
	for zone: String in Chapters.ZONES:
		var parameters: Dictionary = Gear.REGIONS[zone]
		var rows := []
		for level in [80,100]:
			var state := SurvivalState.new()
			state.progression_mode="extraction"
			var weapon := add_gear(state,parameters.base,"weapon",level)
			if level==100:
				weapon.element=parameters.element
				weapon.element_stage=5
			var old := measure(state,weapon)
			for slot: String in ["helmet","vest","legs"]:
				add_gear(state,Gear.item_id(zone,slot),slot,level)
			var mixed := measure(state,weapon)
			var prototype := weapon.duplicate(true)
			weapon.id=Gear.item_id(zone,"gun")
			var four_piece := measure(state,weapon)
			add_gear(state,Gear.item_id(zone,"melee"),"secondary",level)
			var full_set := measure(state,weapon)
			rows.append({"level":level,"stock":old,"regional_armor":mixed,"four_piece":four_piece,"regional_weapon":full_set,
				"gun_name":GameCatalog.items()[prototype.id].name})
		print(JSON.stringify({"zone":zone,"comparisons":rows}))
	quit()
