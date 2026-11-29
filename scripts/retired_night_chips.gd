extends RefCounted
## Replacements retain the existing item instance, ownership and equipped slot.
const REPLACEMENTS := {
	"plugin_night_ranged":"plugin_damage",
	"plugin_night_melee":"plugin_blade",
	"plugin_night_armor":"plugin_armor",
	"plugin_night_storage":"plugin_storage"
}

static func convert_chip(entry: Dictionary) -> bool:
	var old_id := str(entry.get("id",""))
	if not REPLACEMENTS.has(old_id):return false
	entry.id=REPLACEMENTS[old_id]
	entry.legacy_chip_id=old_id
	entry.rarity=5
	entry.erase("dark_chip")
	return true

static func convert_mounts(host: Dictionary) -> bool:
	var ids=host.get("plugins",[])
	if not ids is Array:return false
	var needed:=false
	for id in ids:
		if REPLACEMENTS.has(id):
			needed=true
			break
	if not needed:return false
	var old_instances=host.get("plugin_instances",[])
	var rarities:Dictionary=host.plugin_rarities.duplicate() if host.get("plugin_rarities") is Dictionary else {}
	var favorites:Dictionary=host.plugin_favorites.duplicate() if host.get("plugin_favorites") is Dictionary else {}
	var instances: Array=[]
	# Materialise each slot before renaming. A regular chip with the replacement ID
	# may already occupy another slot with a different quality, lock, or UID.
	for index in ids.size():
		var old_id:=str(ids[index])
		var chip:Dictionary={"id":old_id,"qty":1,"rarity":rarities.get(old_id,0),"favorite":favorites.get(old_id,false)}
		if old_instances is Array and index<old_instances.size() and old_instances[index] is Dictionary:
			var original:Dictionary=old_instances[index]
			if str(original.get("id",""))==old_id:chip.merge(original,true)
		convert_chip(chip)
		instances.append(chip)
		ids[index]=chip.id
	host.plugin_instances=instances
	for id in REPLACEMENTS:
		rarities.erase(id)
		favorites.erase(id)
	for chip: Dictionary in instances:
		rarities[chip.id]=chip.get("rarity",0)
		favorites[chip.id]=chip.get("favorite",false)
	host.plugin_rarities=rarities
	host.plugin_favorites=favorites
	return true
