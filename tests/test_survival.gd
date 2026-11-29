extends SceneTree

const State = preload("res://scripts/survival.gd")
const Catalog = preload("res://scripts/catalog.gd")
var checks: int = 0
var failures: int = 0

func check(condition: bool,message: String) -> void:
	checks += 1
	if not condition:
		push_error("FAIL: " + message)
		failures += 1

func _initialize() -> void:
	var state = State.new()
	state.reset()
	check(state.get_equipped("weapon").id == "crowbar","start in melee")
	check(state.capacity() == 26.0,"only equipped backpack adds capacity")
	check(state.add_item("light_pack"),"can carry spare empty equipment")
	check(state.capacity() == 26.0,"spare bag cannot create nested capacity")
	check(not state.add_item("wood",1000),"grid limit rejects oversized stack atomically")
	check(state.count_item("wood") == 20,"rejected stack changes nothing")
	state.health = 30.0
	var bandage_uid: String = ""
	for item in state.inventory:
		if item.id == "bandage":
			bandage_uid = item.uid
	state.use_item(bandage_uid)
	check(state.health == 52.0 and state.count_item("bandage") == 2,"medicine consumes one and heals")
	state.add_xp(60)
	check(state.level == 2 and state.skill_points == 1 and state.xp == 0,"XP level threshold")
	state.upgrade_skill("carry")
	check(state.capacity() == 30.0 and state.skill_points == 0,"carry skill applies")
	check(state.craft("bandage").begins_with("制作完成"),"hand craft succeeds")
	check(state.craft("axe").begins_with("请靠近"),"station requirement enforced")
	state.flags.near_workbench = true
	check(state.craft("axe").begins_with("制作完成"),"workbench craft succeeds")
	state.skills.carry = 5
	check(state.add_item("m4a1",1,5),"add red gun")
	var gun: Dictionary = state.inventory.back()
	state.use_item(gun.uid)
	check(state.weapon_stats().magazine == 30,"base magazine")
	state.add_item("extended_mag")
	var magazine: Dictionary = state.inventory.back()
	state.install_attachment(gun.uid,magazine.uid)
	check(state.weapon_stats().magazine == 45,"magazine attachment changes stat")
	check(state.count_item("extended_mag") == 0,"installed attachments leave loose inventory")
	gun.ammo = 40
	state.remove_mod(gun.uid,"magazine")
	check(gun.ammo == 30 and state.count_item("ammo_556") == 10,"removing mag preserves overflow ammo")
	var unmodified_damage: float = float(state.weapon_stats().damage)
	state.add_item("plugin_damage")
	var plugin: Dictionary = state.inventory.back()
	state.install_plugin(gun.uid,plugin.uid)
	check(absf(float(state.weapon_stats().damage) - unmodified_damage*1.16) < 0.001,"plugin modifies damage")
	state.add_item("plugin_damage")
	plugin = state.inventory.back()
	check(state.install_plugin(gun.uid,plugin.uid).begins_with("同类"),"duplicate plugins rejected")
	check(state.count_item("plugin_damage") == 1,"rejected plugin not consumed")
	check(state.plugin_capacity(gun) == 4,"red gun initially four slots")
	gun.expanded=true # Existing pre-3.2 expansions remain valid after the core is retired.
	check(state.plugin_capacity(gun) == 5,"legacy red expansion retains fifth slot")
	var before_weight: float = state.weight()
	var save: Dictionary = state.serialize()
	var restored = State.new()
	restored.deserialize(save)
	check(restored.get_equipped("weapon").id == "m4a1","save restores equipped gun")
	check(restored.get_equipped("weapon").ammo == 30,"save restores ammo")
	check(restored.plugin_capacity(restored.get_equipped("weapon")) == 5,"save restores expansion")
	check(absf(restored.weight()-before_weight)<0.001,"save preserves weight")
	state.inventory.clear()
	check(not restored.inventory.is_empty(),"save data is deeply isolated")
	restored.stamina = 50
	restored.tick(1,true)
	check(restored.stamina == 34,"sprinting spends stamina")
	restored.tick(1,false)
	check(restored.stamina > 34,"rest restores stamina")
	restored.day_time = 23.99
	restored.tick(2,false)
	check(restored.day_time > 24 and restored.flags.day == 2,"time remains cumulative across midnight")
	var restored_gun: Dictionary = restored.get_equipped("weapon")
	check(restored.entry_weight(restored_gun) > float(restored.catalog.m4a1.weight),"individual weapon weight includes ammo and plugin")
	var foods: int = 0
	var guns: int = 0
	for item in Catalog.items().values():
		foods += 1 if item.kind == "food" else 0
		guns += 1 if item.kind == "gun" else 0
	check(foods >= 25 and guns >= 8,"requested catalogue variety")
	_test_grid_inventory()
	print("%s: %d survival systems checks; %d foods, %d guns" % ["PASS" if failures == 0 else "FAIL",checks,foods,guns])
	quit(1 if failures > 0 else 0)

func _empty_state():
	var state = State.new()
	state.reset()
	state.auto_organize=false
	state.inventory.clear()
	state.equipped = {"weapon":"","helmet":"","vest":"","backpack":""}
	state.skills.carry = 5
	return state

func _valid_grid(state) -> bool:
	var occupied: Dictionary = {}
	var bounds: Vector2i = state.grid_size()
	for entry in state.inventory:
		if entry.uid in state.equipped.values():
			if entry.grid_x != -1 or entry.grid_y != -1: return false
			continue
		if entry.grid_x < 0: continue
		var size: Vector2i = state.item_size(entry)
		if entry.grid_x+size.x > bounds.x or entry.grid_y+size.y > bounds.y: return false
		for y in range(entry.grid_y,entry.grid_y+size.y):
			for x in range(entry.grid_x,entry.grid_x+size.x):
				var key := Vector2i(x,y)
				if occupied.has(key): return false
				occupied[key] = true
	return true

func _test_grid_inventory() -> void:
	var starter = State.new()
	starter.reset()
	check(starter.grid_size()==Vector2i(8,6),"starter bag provides 8 by 6 grid")
	check(_valid_grid(starter) and starter.overflow_items().is_empty(),"starter items fit; equipment lives outside grid")
	var grid = _empty_state()
	check(grid.grid_size()==Vector2i(6,5),"unequipped bag has only 6 by 5 base grid")
	grid.add_item("crowbar")
	var bar:Dictionary = grid.inventory.back()
	check(grid.item_size(bar)==Vector2i(1,3),"crowbar has meaningful rectangular footprint")
	check(grid.move_item(bar.uid,Vector2i(5,0),false),"drag can move to legal edge position")
	check(not grid.rotate_item(bar.uid) and not bar.rotated and bar.grid_x==5,"rotation rejects out of bounds atomically")
	check(grid.move_item(bar.uid,Vector2i(1,1),false) and grid.rotate_item(bar.uid),"rotation succeeds with enough room")
	check(grid.item_size(bar)==Vector2i(3,1),"rotation swaps footprint dimensions")
	grid.add_item("knife")
	var knife:Dictionary = grid.inventory.back()
	check(not grid.move_item(knife.uid,Vector2i(1,1),false),"drag cannot overlap an existing item")
	check(not grid.move_item(knife.uid,Vector2i(-1,0),false),"drag cannot move outside grid")
	grid.use_item(bar.uid)
	check(bar.grid_x==-1 and bar.grid_y==-1 and not grid.can_place(bar.uid,Vector2i.ZERO,false),"equipped weapon cannot simultaneously occupy bag")
	check(grid.unequip("weapon").begins_with("已卸下") and bar.grid_x>=0,"unequip places old weapon back in free cells")
	grid.add_item("light_pack")
	grid.use_item(grid.inventory.back().uid)
	check(grid.grid_size()==Vector2i(8,6),"equipping bag expands cells")
	grid.add_item("hiking_pack")
	grid.use_item(grid.inventory.back().uid)
	check(grid.grid_size()==Vector2i(10,8) and _valid_grid(grid),"larger bag swaps old bag into inventory")
	var original:Dictionary = grid.serialize()
	var copy = State.new()
	copy.deserialize(original)
	check(copy.serialize().inventory==original.inventory,"serialization preserves manual positions and rotations")
	check(copy.grid_size()==grid.grid_size() and _valid_grid(copy),"load preserves equipment and legal grid")
	var count_before:int = grid.inventory.size()
	check(grid.auto_sort() and _valid_grid(grid) and grid.inventory.size()==count_before,"auto sort preserves every entry and legal geometry")
	var stacks = _empty_state()
	check(stacks.add_item("ammo_9mm",125),"large ammo pickup is accepted when enough cells")
	var quantities:Array=[]
	for entry in stacks.inventory: quantities.append(entry.qty)
	check(quantities==[60,60,5] and stacks.count_item("ammo_9mm")==125,"ammo splits at max 60 without loss")
	stacks.add_item("ammo_9mm",56)
	check(stacks.count_item("ammo_9mm")==181 and stacks.inventory.size()==4,"new ammo fills partial stacks before adding cells")
	stacks.add_item("apple",12)
	var food_stacks:Array=[]
	for entry in stacks.inventory:
		if entry.id=="apple": food_stacks.append(entry.qty)
	check(food_stacks==[5,5,2],"food uses five-item stacks")
	var full = _empty_state()
	full.add_item("plugin_grid",29)
	var before:Dictionary = full.serialize()
	check(not full.add_item("ammo_9mm",61) and full.serialize()==before,"grid shortage rejects split pickup atomically")
	check(full.add_item("ammo_9mm",60),"one ammo stack fits the final free cell")
	check(not full.add_item("ammo_9mm",1) and full.count_item("ammo_9mm")==60,"full stack cannot exceed its cap in a full bag")
	var craft_state = _empty_state()
	craft_state.add_item("plugin_grid",26)
	craft_state.add_item("wood",3)
	craft_state.add_item("scrap",6)
	craft_state.flags.near_workbench = true
	before = craft_state.serialize()
	check(not craft_state.craft("axe").begins_with("制作完成") and craft_state.serialize()==before,"crafting failure for output space consumes no ingredients")
	var bag = _empty_state()
	bag.add_item("military_pack")
	bag.use_item(bag.inventory.back().uid)
	bag.add_item("light_pack")
	var small_uid:String = bag.inventory.back().uid
	bag.add_item("plugin_grid",50)
	before = bag.serialize()
	check(bag.grid_size()==Vector2i(12,10),"military bag provides 12 by 10 cells")
	check(bag.use_item(small_uid).begins_with("更换失败") and bag.serialize()==before,"shrinking bag with excess items rejected atomically")
	check(bag.unequip("backpack").begins_with("卸下失败") and bag.serialize()==before,"unequipping bag cannot strand items")
	var manual = _empty_state()
	manual.add_item("military_pack")
	manual.use_item(manual.inventory.back().uid)
	manual.add_item("knife")
	var manual_knife:Dictionary=manual.inventory.back()
	manual.move_item(manual_knife.uid,Vector2i(10,8),false)
	manual.add_item("light_pack")
	var manual_small:String=manual.inventory.back().uid
	before=manual.serialize()
	check(manual.use_item(manual_small).begins_with("已装备") and _valid_grid(manual),"bag replacement replans against the new grid even in manual mode")
	manual.move_item(manual_knife.uid,Vector2i(7,3),false)
	manual.add_item("glock17")
	manual.use_item(manual.inventory.back().uid)
	check(manual_knife.grid_x==7 and manual_knife.grid_y==3,"ordinary equip preserves unrelated manual arrangement")
	var transfer = _empty_state()
	transfer.add_item("glock17",1,1)
	var gun:Dictionary = transfer.inventory.back()
	var uid:String = gun.uid
	gun.attachments={"muzzle":"suppressor"}
	gun.plugins=["plugin_damage"]
	gun.ammo=14
	transfer.move_item(uid,Vector2i(2,2),true)
	var extracted:Dictionary = transfer.extract_entry(uid)
	check(transfer.inventory.is_empty() and extracted.ammo==14,"extraction preserves modified instance and removes original")
	check(transfer.insert_entry(extracted),"stored modified instance can be inserted into grid")
	check(transfer.get_item(uid).plugins==["plugin_damage"] and transfer.get_item(uid).ammo==14 and transfer.get_item(uid).rotated,"insertion preserves plugin ammo rotation and identity")
	check(not transfer.insert_entry(extracted) and transfer.inventory.size()==1,"duplicate unique ID cannot be inserted")
	transfer.use_item(uid)
	check(transfer.extract_entry(uid).is_empty(),"equipped item extraction rejected")
	transfer.add_item("boat_key")
	check(transfer.extract_entry(transfer.inventory.back().uid).is_empty(),"quest item extraction rejected")
	var detachment = _empty_state()
	detachment.add_item("glock17")
	var equipped_gun:Dictionary = detachment.inventory.back()
	detachment.use_item(equipped_gun.uid)
	equipped_gun.attachments={"muzzle":"suppressor"}
	detachment.add_item("plugin_grid",30)
	before=detachment.serialize()
	check(detachment.remove_mod(equipped_gun.uid,"muzzle").begins_with("格子不足") and detachment.serialize()==before,"full bag cannot silently lose detached gun parts")
	var migration = _empty_state()
	var legacy:Dictionary = migration.serialize()
	legacy.version=1
	legacy.inventory=[{"id":"ammo_9mm","qty":125,"uid":"item_1"},{"id":"knife","qty":1,"uid":"item_1","grid_x":999,"grid_y":999,"attachments":false,"plugins":false}]
	legacy.equipped={"weapon":"item_1","backpack":"missing"}
	migration.deserialize(legacy)
	check(migration.count_item("ammo_9mm")==125 and migration.count_item("knife")==1,"legacy oversized stacks split without losing quantity")
	var ids:Dictionary={}
	for entry in migration.inventory: ids[entry.uid]=true
	check(ids.size()==migration.inventory.size() and _valid_grid(migration),"duplicate IDs and corrupt positions repaired")
	check(migration.get_equipped("weapon").is_empty(),"corrupt equipment link cannot equip ammunition")
	legacy.inventory=[]
	legacy.equipped={}
	for i in range(32): legacy.inventory.append({"id":"plugin_grid","qty":1,"uid":"legacy_%d"%i})
	migration.deserialize(legacy)
	check(migration.count_item("plugin_grid")==32 and migration.overflow_items().size()==2,"legacy overfull grid preserves excess in explicit overflow tray")
	check(_valid_grid(migration),"legacy overflow never overlaps regular grid")
	before=migration.serialize()
	check(not migration.auto_sort() and migration.serialize()==before,"failed auto-sort preserves layout and overflow")
	migration.remove_item("plugin_grid",3)
	check(migration.auto_sort() and migration.overflow_items().is_empty(),"overflow can return to grid once space is available")
