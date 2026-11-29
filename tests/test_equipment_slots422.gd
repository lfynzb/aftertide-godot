extends "res://tests/test_inventory_alignment42.gd"

class FailingSave:
	extends "res://scripts/save_io.gd"
	func write_json(_path:String,_data:Dictionary)->bool:return false

var gun_uid:String=""
var armor_uid:String=""
var pack_uid:String=""
var rig_uid:String=""
var captures:Array=[]

func stash(id:String,tier:int=4)->Dictionary:
	var e:Dictionary=make(id,0,tier);game.expedition.warehouse.append(e);game.expedition.revision+=1;return e

func carried(id:String,tier:int=4)->Dictionary:
	var e:Dictionary=make(id,0,tier);check(game.state.receive_entry(e),"fixture receives "+id);return e

func inspect(uid:String):
	game.hud._select_grid_item(uid);await frame()

func detail_node(name:String)->Control:
	return game.hud.inventory_detail.find_child(name,true,false)

func press(node:Button,label:String):
	check(is_instance_valid(node) and not node.disabled,label+" button available")
	if is_instance_valid(node) and not node.disabled:node.pressed.emit();await frame()

func picker_button(prefix:String)->Button:
	for node in game.hud.canvas.find_children("*","Button",true,false):
		if str(node.name).begins_with(prefix) and node.is_visible_in_tree():return node
	return null

func close_picker():
	game.hud._close_chip_picker();await frame()

func view_bounds(uid:String,label:String,slot_count:int):
	var sheet:Control=game.hud.modal.find_child("ModalSheet",true,false)
	var viewport:Rect2=game.get_viewport().get_visible_rect()
	var inspector_clip:Rect2=game.hud.inventory_detail.get_parent().get_global_rect()
	check(viewport.grow(1).encloses(sheet.get_global_rect()),label+" full modal fits")
	var grid:InventoryGrid=game.hud.inventory_grid
	check(viewport.grow(1).encloses(grid.get_global_rect()),label+" full backpack fits")
	var chips:Control=detail_node("ChipSlots_"+uid)
	check(is_instance_valid(chips) and chips.is_visible_in_tree(),label+" inspector chips visible without expanding details")
	if is_instance_valid(chips):
		check(chips.get_child_count()==slot_count,label+" inspector shows all unlocked slots")
		check(viewport.grow(1).encloses(chips.get_global_rect()),label+" chip row fits viewport")
		check(inspector_clip.grow(1).encloses(chips.get_global_rect()),label+" chip row not clipped by inspector scroll")
	var gun:Dictionary=game.expedition._find(game.state,uid)
	var parts:Control=detail_node("AttachmentSlots_"+uid)
	if game.state.catalog[gun.id].kind=="gun":
		check(is_instance_valid(parts) and parts.is_visible_in_tree(),label+" independent attachments visible")
		if is_instance_valid(parts):
			check(viewport.grow(1).encloses(parts.get_global_rect()),label+" all attachment slots fit viewport")
			check(inspector_clip.grow(1).encloses(parts.get_global_rect()),label+" attachment rows not clipped by inspector scroll")
			for slot in C.attachment_slots(gun):check(is_instance_valid(parts.find_child("AttachmentSlot_"+uid+"_"+slot,true,false)),label+" correct physical slot "+slot)
	else:check(not is_instance_valid(parts),label+" armor never displays gun attachment slots")
	observations.append({"label":label,"viewport":str(viewport),"bag_cell":grid.cell_size,"chip_rect":str(chips.get_global_rect()) if is_instance_valid(chips) else "missing"})

func shoot(label:String):
	if not native:return
	await capture(label);captures.append(directory+"/"+label+".png")

func run():
	directory="/tmp/homeward-slots422-"+str(OS.get_process_id());native=DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame();game.start_profile(1,false,"检视槽位回归");game.hud.close_panels()
	game.state.inventory.clear();game.expedition.warehouse.clear();game.state.set_auto_organize(false)
	for slot in game.state.equipped:game.state.equipped[slot]=""
	gun_uid=wear("weapon","scar_h",100).uid;wear("secondary","awm",100)
	armor_uid=wear("helmet","ballistic_helmet",82).uid
	pack_uid=wear("backpack","cargo_pack",81).uid;rig_uid=wear("rig","tactical_rig",81).uid
	wear("vest","plate_carrier",80);wear("legs","armored_legs",80)
	var pack:Dictionary=game.state.get_item(pack_uid);pack.bag_expansions=1;pack.affixes=[{"id":"storage_rows","value":4.7,"rarity":6}]
	game.expedition.credits=20000000
	var armor_chip:Dictionary=stash("plugin_armor",5)
	var ranged_chip:Dictionary=stash("plugin_damage",5)
	var expansion:Dictionary=stash("plugin_grid_width",5)
	game.user_preferences.values.ui_scale=1.0;game.user_preferences.apply_runtime();root.size=Vector2i(1440,900)
	game.hud.toggle_panel("inventory");await frame();await inspect(armor_uid)
	view_bounds(armor_uid,"armor default",5)
	await press(detail_node("ChipSlot_"+armor_uid+"_0"),"empty armor chip slot")
	check(is_instance_valid(picker_button("InstallChip_"+armor_chip.uid)),"armor picker lists compatible warehouse chip")
	check(not is_instance_valid(picker_button("InstallChip_"+ranged_chip.uid)),"armor picker excludes ranged chip")
	await press(picker_button("InstallChip_"+armor_chip.uid),"install armor chip from inspector")
	check(game.state.get_item(armor_uid).plugins==["plugin_armor"],"inspector installs armor chip exactly once")
	check(game.expedition._find(game.state,armor_chip.uid).is_empty(),"warehouse source consumed once")
	await inspect(armor_uid)
	var installed:Button=detail_node("ChipSlot_"+armor_uid+"_0")
	check(installed.get_theme_color("font_color").is_equal_approx(C.quality_color(armor_chip)),"inspector chip retains installed quality color")
	await shoot("422_armor_slots")
	await press(installed,"installed armor chip")
	var remove:Button=null
	for node in game.hud.chip_picker.find_children("*","Button",true,false):
		if node.text.begins_with("拆下"):remove=node
	await press(remove,"remove armor chip")
	check(game.state.get_item(armor_uid).plugins.is_empty(),"inspector removal clears armor slot")
	check(game.expedition.warehouse.count(armor_chip)==1 or game.expedition.warehouse.filter(func(e):return e.uid==armor_chip.uid).size()==1,"removal restores exactly one original chip UID")
	var drag_chip:Dictionary=carried("plugin_shield",4);await frame();await inspect(armor_uid)
	var chip_target:Button=detail_node("ChipSlot_"+armor_uid+"_0")
	check(game.hud.try_external_item_drop(drag_chip.uid,chip_target.get_global_rect().get_center()),"drag onto inspector chip slot handled")
	await frame();check(game.state.get_item(armor_uid).plugins==["plugin_shield"] and game.state.get_item(drag_chip.uid).is_empty(),"inspector drag installs compatible armor chip")
	var bad_chip:Dictionary=carried("plugin_crit",4);await frame();await inspect(armor_uid)
	var before:Dictionary=game.state.serialize();var bank:Dictionary=game.expedition.serialize()
	game.hud.try_external_item_drop(bad_chip.uid,detail_node("ChipSlot_"+armor_uid+"_1").get_global_rect().get_center());await frame()
	check(game.state.serialize()==before and game.expedition.serialize()==bank,"incompatible chip drop preserves all ownership")
	# Raid slots remain inspectable but locked; direct service cannot bypass it.
	game.in_raid=true;game.hud._dirty=true;await frame();await inspect(armor_uid)
	for i in 5:check(detail_node("ChipSlot_"+armor_uid+"_"+str(i)).disabled,"raid inspector chip slot locked "+str(i))
	before=game.state.serialize();bank=game.expedition.serialize()
	check(not game.install_chip(armor_uid,armor_chip.uid).ok and not game.remove_chip(armor_uid,0).ok,"raid install/remove service denies modifications")
	check(game.state.serialize()==before and game.expedition.serialize()==bank,"raid rejected chip mutation preserves state")
	game.in_raid=false;game.hud._dirty=true;await frame()
	# Storage chips shown in the same inspector grow real cells, not only weight.
	var old_rig:Vector2i=game.state.rig_grid_size()
	await inspect(rig_uid);await press(detail_node("ChipSlot_"+rig_uid+"_0"),"empty rig chip slot")
	await press(picker_button("InstallChip_"+expansion.uid),"install storage expansion from inspector")
	check(game.state.rig_grid_size().x>old_rig.x,"inspector storage chip expands physical columns")
	check(game.hud.inventory_grid.layout_matches_state(),"chip capacity change rebuilds real inventory geometry")
	# Every physical interface is independently selectable and installs the actual instance.
	await inspect(gun_uid);view_bounds(gun_uid,"gun default",5)
	for slot in C.attachment_slots(game.state.get_item(gun_uid)):
		var part_id:String=""
		for id in C.items():
			var data:Dictionary=C.items()[id]
			if data.get("kind","")=="attachment" and data.get("slot","")==slot and C.compatible_attachment(game.state.get_item(gun_uid),id):part_id=id;break
		check(part_id!="","catalog contains compatible "+slot)
		var part:Dictionary=stash(part_id,5);part.favorite=true
		await inspect(gun_uid)
		await press(detail_node("AttachmentSlot_"+gun_uid+"_"+slot),"select "+slot+" slot")
		await press(picker_button("InstallAttachment_"+part.uid),"install "+slot+" warehouse attachment")
		var current:Dictionary=game.state.get_item(gun_uid)
		check(current.attachments.get(slot,"")==part_id and current.attachment_rarities.get(slot,-1)==5,"correct physical interface receives selected quality "+slot)
		check(game.expedition._find(game.state,part.uid).is_empty(),"attachment physical source consumed once "+slot)
		check(current.attachment_favorites.get(slot,false),"attachment favorite retained "+slot)
	await inspect(gun_uid);await shoot("422_weapon_slots")
	await press(detail_node("AttachmentSlot_"+gun_uid+"_optic"),"open installed optic")
	await press(picker_button("RemoveAttachment_optic"),"remove installed optic")
	check(not game.state.get_item(gun_uid).attachments.has("optic"),"slot removal removes only selected attachment")
	check(game.state.get_item(gun_uid).attachments.size()==8,"removal preserves other eight interfaces")
	var mismatch:Dictionary=carried("vertical_grip",4);await frame();await inspect(gun_uid)
	before=game.state.serialize();bank=game.expedition.serialize()
	game.hud.try_external_item_drop(mismatch.uid,detail_node("AttachmentSlot_"+gun_uid+"_optic").get_global_rect().get_center());await frame()
	check(game.state.serialize()==before and game.expedition.serialize()==bank,"wrong-slot attachment drop never installs into another interface")
	var optic:Dictionary=carried("scope_4x",4);await frame();await inspect(gun_uid)
	check(game.hud.try_external_item_drop(optic.uid,detail_node("AttachmentSlot_"+gun_uid+"_optic").get_global_rect().get_center()),"attachment drag onto matching inspector slot handled")
	await frame();check(game.state.get_item(gun_uid).attachments.get("optic","")=="scope_4x" and game.state.get_item(optic.uid).is_empty(),"matching attachment drag installs once")
	var rollback:Dictionary=stash("red_dot",5);var original:String=game.state.get_item(gun_uid).attachments.optic
	await inspect(gun_uid);await press(detail_node("AttachmentSlot_"+gun_uid+"_optic"),"open optic for failing-save trial")
	var writer=game.save_io;game.save_io=FailingSave.new()
	await press(picker_button("InstallAttachment_"+rollback.uid),"attempt attachment replacement with failed save")
	game.save_io=writer
	check(game.state.get_item(gun_uid).attachments.optic==original and not game.expedition._find(game.state,rollback.uid).is_empty(),"failed save restores original attachment and its unconsumed candidate")
	var warehouse_part:Dictionary=stash("suppressor",5)
	game.open_base_panel("warehouse");await frame();await inspect(gun_uid)
	var muzzle:Control=detail_node("AttachmentSlot_"+gun_uid+"_muzzle")
	check(game.hud.try_external_source_drop("warehouse",warehouse_part.uid,muzzle.get_global_rect().get_center(),false),"warehouse attachment drops directly into inspector interface")
	await frame();check(game.state.get_item(gun_uid).attachments.muzzle=="suppressor" and game.expedition._find(game.state,warehouse_part.uid).is_empty(),"warehouse attachment drag transfers one physical instance")
	await inspect(gun_uid);muzzle=detail_node("AttachmentSlot_"+gun_uid+"_muzzle")
	before=game.state.serialize();bank=game.expedition.serialize()
	game.hud.try_external_source_drop("warehouse",ranged_chip.uid,muzzle.get_global_rect().get_center(),false);await frame()
	check(game.state.serialize()==before and game.expedition.serialize()==bank,"warehouse chip dropped on attachment slot does not silently install")
	game.hud.close_panels();game.hud.toggle_panel("inventory");await frame()
	# Both narrow and wide screens keep visible slot rows and the bag inside the modal.
	for dims in [Vector2i(1024,768),Vector2i(1440,900),Vector2i(1920,1080)]:
		for scale in [1.0,1.1]:
			game.user_preferences.values.ui_scale=scale;game.user_preferences.apply_runtime();root.size=dims;await frame()
			await inspect(armor_uid);view_bounds(armor_uid,"armor %s %.1f"%[str(dims),scale],5)
			await inspect(gun_uid);view_bounds(gun_uid,"gun %s %.1f"%[str(dims),scale],5)
	# Model-specific interfaces must never show nonsensical slots.
	for pair in [["glock17",7],["compound_bow",1]]:
		var item:Dictionary=make(pair[0],100);check(game.state.receive_entry(item),"special weapon fixture "+pair[0]);await frame();await inspect(item.uid)
		var rows:Control=detail_node("AttachmentSlots_"+item.uid)
		check(is_instance_valid(rows),"model-specific row exists "+pair[0])
		var count:int=0
		if is_instance_valid(rows):
			for button in rows.find_children("AttachmentSlot_*","Button",true,false):count+=1
		check(count==int(pair[1]),"model-specific slot count "+pair[0])
	var result:Dictionary={"checks":checks,"failures":failures,"observations":observations,"screenshots":captures,"directory":directory,"display":DisplayServer.get_name(),"formal_saves_touched":false,"multiplayer_tested":false}
	FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("EQUIPMENT_SLOTS422 ",checks," checks / ",failures.size()," failures | ",directory)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if not failures.is_empty() else 0)
