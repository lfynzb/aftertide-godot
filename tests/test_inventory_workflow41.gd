extends SceneTree
const C=preload("res://scripts/catalog.gd")
class FailingSave:
 extends "res://scripts/save_io.gd"
 func write_json(_path:String,_data:Dictionary)->bool:return false
var game
var checks:int=0
var failures:Array=[]
var directory:String="/tmp/homeward-workflow41-"+str(OS.get_process_id())
var gun_uid:String=""
func _initialize():call_deferred("run")
func check(value:bool,label:String):
 checks+=1
 if not value:failures.append(label);push_error(label)
func frame():
 for i in 4:game.hud.refresh(.25);await process_frame
func item(id:String,tier:int=0)->Dictionary:
 var result:Dictionary=game.state._entry(id,1,tier)
 if C.enhancement_eligible(result):result.upgrade=100;C.normalize_enhancement(result)
 return result
func gear(slot:String,id:String):
 var e:Dictionary=item(id);e.grid_x=-1;e.grid_y=-1;game.state.inventory.append(e);game.state.equipped[slot]=e.uid
 return e
func shot(label:String):
 if DisplayServer.get_name()=="headless":return
 await frame();RenderingServer.force_draw(false)
 game.get_viewport().get_texture().get_image().save_png(directory+"/"+label+".png")
func run():
 DirAccess.make_dir_recursive_absolute(directory)
 game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game)
 game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
 await frame();game.start_profile(1,false,"物资操作回归");game.hud.close_panels()
 game.state.inventory.clear()
 for slot in game.state.equipped:game.state.equipped[slot]=""
 var gun:Dictionary=gear("weapon","scar_h");gun_uid=gun.uid
 gear("secondary","awm");gear("backpack","cargo_pack");gear("rig","siege_rig")
 gear("helmet","ballistic_helmet");gear("vest","plate_carrier");gear("legs","armored_legs")
 game.expedition.credits=200000000;game.expedition.warehouse.clear()
 for station in game.expedition.station_defs():game.expedition.stations[station]=true
 var chip:Dictionary=item("plugin_damage",5);game.expedition.warehouse.append(chip)
 var previous:float=C.weapon_stats(gun).damage
 check(game.install_chip(gun_uid,chip.uid).ok,"install chip directly from warehouse")
 gun=game.state.get_item(gun_uid)
 check(chip.id in gun.plugins and game.expedition._find(game.state,chip.uid).is_empty(),"warehouse chip consumed exactly once")
 check(C.weapon_stats(gun).damage>previous,"total weapon damage includes installed chip")
 check(WeaponSummary.tooltip(gun).contains("实装总属性") and WeaponSummary.tooltip(gun).contains("芯片 1"),"hover summary contains total stats and chip effects")
 var disk:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
 check(disk.state.inventory.any(func(e):return e.uid==gun_uid and chip.id in e.plugins),"chip install persists to save")
 check(game.remove_chip(gun_uid,0).ok,"remove chip straight to warehouse")
 check(not game.expedition._find(game.state,chip.uid).is_empty() and game.state.get_item(gun_uid).plugins.is_empty(),"remove preserves chip instance without duplicate")
 var writer=game.save_io;game.save_io=FailingSave.new()
 var before:String=JSON.stringify(game.state.serialize());var bank:String=JSON.stringify(game.expedition.serialize())
 check(not game.install_chip(gun_uid,chip.uid).ok,"save failure rejects chip transaction")
 var actual_state:Dictionary=JSON.parse_string(JSON.stringify(game.state.serialize()));var actual_bank:Dictionary=JSON.parse_string(JSON.stringify(game.expedition.serialize()))
 var saved_state:Dictionary=JSON.parse_string(before);var saved_bank:Dictionary=JSON.parse_string(bank)
 for entry in saved_bank.warehouse:entry["raid_found"]=float(entry.get("raid_found",0))
 FileAccess.open(directory+"/rollback.json",FileAccess.WRITE).store_string(JSON.stringify({"expected":{"state":saved_state,"bank":saved_bank},"actual":{"state":actual_state,"bank":actual_bank}}))
 check(actual_state==saved_state and actual_bank==saved_bank,"save failure restores entire inventory and bank")
 game.save_io=writer
 game.in_raid=true
 before=JSON.stringify(game.state.serialize())
 check(not game.install_chip(gun_uid,chip.uid).ok,"raid service denies installing")
 var carried_chip:Dictionary=item("plugin_damage",4);game.state.inventory.append(carried_chip);game.state.auto_sort()
 check(game.state.modification_locked and game.state.install_plugin(gun_uid,carried_chip.uid).contains("行动中"),"state lower-level install is locked in raid")
 check(game.state.remove_mod(gun_uid,"plugin_0").contains("行动中"),"state lower-level removal locked in raid")
 game.in_raid=false;check(not game.state.modification_locked,"return to base unlocks modification")
 game.hud.toggle_panel("inventory");await frame()
 var target:Control=game.hud.equipment_targets.weapon
 check(game.hud.try_external_item_drop(carried_chip.uid,target.get_global_rect().get_center()),"drag chip onto equipped gun handled")
 await frame();gun=game.state.get_item(gun_uid)
 check(gun.plugins.size()==1 and game.state.get_item(carried_chip.uid).is_empty(),"drag installs real chip once")
 var button:Button=game.hud.modal.find_child("ChipSlot_"+gun_uid+"_0",true,false)
 check(is_instance_valid(button),"installed chip slot directly under weapon")
 check(button.get_theme_color("font_color").is_equal_approx(C.quality_color(carried_chip)),"installed chip label uses its quality color")
 button.pressed.emit();await frame()
 check(is_instance_valid(game.hud.chip_picker),"chip slot opens direct inspect and remove picker")
 await shot("chip_picker");game.hud._close_chip_picker()
 check(not game.hud.inventory_grid.get_parent() is ScrollContainer,"backpack has no horizontal or vertical scroll container")
 check(game.get_viewport().get_visible_rect().grow(1).encloses(game.hud.inventory_grid.get_global_rect()) and game.hud.inventory_grid.cell_size>=12.0,"large backpack fits complete viewport")
 await shot("inventory")
 # Warehouse and bag are visible together. Transfer a real ammunition stack both ways.
 var ammo:Dictionary=item("ammo_762",2);ammo.qty=37;game.expedition.warehouse.append(ammo);game.expedition.revision+=1
 game.open_base_panel("warehouse");await frame();game.hud.base_ui._set_warehouse_filter("ammo");await frame()
 var storage=game.hud.base_ui.warehouse_grid
 check(is_instance_valid(game.hud.inventory_grid) and game.hud.inventory_grid.is_visible_in_tree() and storage.is_visible_in_tree(),"warehouse and own backpack visible simultaneously")
 var record:Dictionary=storage.record_for(ammo.uid)
 check(not record.is_empty(),"ammo category contains available reserve")
 var click=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true;click.shift_pressed=true;click.position=storage.record_rect(storage.current_records()[0]).get_center()
 storage._gui_input(click);await frame()
 check(game.state.count_item("ammo_762")==37 and game.expedition.warehouse.all(func(e):return e.id!="ammo_762"),"Shift-click takes exact ammo stack from warehouse")
 var carried:Dictionary={}
 for e in game.state.inventory:
  if e.id=="ammo_762":carried=e
 game.hud._quick_transfer_carried(carried.uid);await frame()
 check(game.state.count_item("ammo_762")==0 and game.expedition.warehouse.any(func(e):return e.id=="ammo_762" and e.qty==37),"Shift-click deposits exact stack without selling")
 var returned_uid:String=""
 for e in game.expedition.warehouse:
  if e.id=="ammo_762":returned_uid=e.uid
 check(game.receive_external_item("warehouse",returned_uid),"retrieve stored ammo through actual transfer")
 await frame()
 for e in game.state.inventory:
  if e.id=="ammo_762":carried=e
 var grid=game.hud.inventory_grid
 check(game.hud.try_external_item_drop(carried.uid,storage.get_global_rect().get_center()),"bag to warehouse drag route")
 await frame();check(game.state.count_item("ammo_762")==0,"drag deposit removes carried stack")
 await shot("warehouse")
 game.open_base_panel("gunsmith");game.hud.base_ui.gunsmith_ui.gun_uid=gun_uid;await frame()
 check(game.hud.modal.find_child("ChipSlots_"+gun_uid,true,false)!=null,"gunsmith shows chip slots under weapon preview")
 await shot("gunsmith")
 # Ordinary inventory reload and save preserve the equipped chips and their summaries.
 check(game.save_game(false) and game.load_game(),"updated loadout reloads successfully")
 check(game.state.get_equipped("weapon").plugins.size()==1,"equipped chip survives reload")
 # The carried-ammo action consumes actual rounds and uses normal raid reload timing.
 var rounds:Dictionary=item("ammo_762n",2);rounds.qty=60;game.state.receive_entry(rounds)
 var round_uid:String=""
 for e in game.state.inventory:
  if e.id=="ammo_762n":round_uid=e.uid
 var ammo_total:int=game.state.count_item("ammo_762n")+int(game.state.get_equipped("weapon").ammo)
 check(game.load_carried_ammo(round_uid,"weapon").ok and int(game.state.get_equipped("weapon").ammo)>0,"base one-click loads carried ammunition")
 check(game.state.count_item("ammo_762n")+int(game.state.get_equipped("weapon").ammo)==ammo_total,"base reload conserves ammunition")
 var red_rounds:Dictionary=item("ammo_762n",5);red_rounds.qty=30;game.state.receive_entry(red_rounds)
 for e in game.state.inventory:
  if e.id=="ammo_762n" and e.rarity==5:round_uid=e.uid
 game.in_raid=true;game.focus_paused=false
 check(game.load_carried_ammo(round_uid,"weapon").ok and game.reload_timer>0 and int(game.state.get_equipped("weapon").ammo)==0,"raid action starts normal timed reload, not instant ammunition")
 ammo_total=game.state.count_item("ammo_762n")+int(game.state.get_equipped("weapon").ammo)
 game._finish_reload();game.in_raid=false;game.reload_timer=0
 check(game.state.count_item("ammo_762n")+int(game.state.get_equipped("weapon").ammo)==ammo_total and int(game.state.get_equipped("weapon").ammo_rarity)==5,"completed reload preserves quantity and uses selected quality")
 # Failed quality changes must preserve the original magazine when no cell can hold refunds.
 var reload_state:Dictionary=game.state.serialize();var reload_bank:Dictionary=game.expedition.serialize()
 var worn_rig:String=str(game.state.equipped.rig);game.state.equipped.rig=""
 for e in game.state.inventory.duplicate():
  if e.uid==worn_rig or not game.state.equipped.values().has(e.uid):game.state.inventory.erase(e)
 var blue:Dictionary=item("ammo_762n",2);blue.qty=1;check(game.state.receive_entry(blue),"full-bag fixture receives compatible selection")
 for e in game.state.inventory:
  if e.id=="ammo_762n":round_uid=e.uid
 for n in 700:
  if not game.state.add_item("dam_badge"):break
 var blocked_before:Dictionary=game.state.serialize();var blocked_bank:Dictionary=game.expedition.serialize()
 var blocked:Dictionary=game.load_carried_ammo(round_uid,"weapon")
 check(not blocked.ok and str(blocked.message).contains("格子不足"),"full bag refuses to discard original magazine on ammo quality change")
 check(game.state.serialize()==blocked_before and game.expedition.serialize()==blocked_bank,"failed ammo refund preserves inventory and economy exactly")
 game.state.deserialize(reload_state,"extraction");game.expedition.deserialize(reload_bank)
 # Storage is not ammunition carried by the player, and incompatible calibers stay rejected.
 var stored_ammo:Dictionary=item("ammo_762n",2);game.expedition.warehouse.append(stored_ammo)
 check(not game.load_carried_ammo(stored_ammo.uid,"weapon").ok,"warehouse ammunition cannot load without retrieval")
 var wrong_ammo:Dictionary=item("ammo_9mm",2);game.state.receive_entry(wrong_ammo)
 check(not game.load_carried_ammo(wrong_ammo.uid,"weapon").ok,"incompatible ammunition action is rejected")
 game.state.deserialize(reload_state,"extraction");game.expedition.deserialize(reload_bank)
 # Stash reserve before the capacity-shrink fixture.
 for e in game.state.inventory.duplicate():
  if e.id=="ammo_762n":game.expedition.store(game.state,e.uid)
 # Stacked legacy chips receive an independent installed UID and retain the remainder.
 var stored_gun:Dictionary=item("akm");game.expedition.warehouse.append(stored_gun)
 var stacked:Dictionary=item("plugin_overclock",4);stacked.qty=2;game.expedition.warehouse.append(stacked)
 check(game.install_chip(stored_gun.uid,stacked.uid).ok,"warehouse weapon installs legacy stack directly")
 var physical:Dictionary=game.expedition._find(game.state,stored_gun.uid)
 check(physical.plugin_instances[0].uid!=stacked.uid and game.expedition._find(game.state,stacked.uid).qty==1,"legacy stack splits distinct installed UID")
 var installed_uid:String=str(physical.plugin_instances[0].uid)
 check(game.remove_chip(stored_gun.uid,0).ok and not game.expedition._find(game.state,installed_uid).is_empty(),"warehouse weapon removal preserves new chip UID")
 # A storage chip cannot silently destroy items when its extra rows are occupied.
 var saved_inventory:Dictionary=game.state.serialize();var saved_economy:Dictionary=game.expedition.serialize()
 var bag:Dictionary=game.state.get_equipped("backpack");var area_before:int=game.state.backpack_grid_size().x*game.state.backpack_grid_size().y
 var expansion:Dictionary=item("plugin_grid",5);game.expedition.warehouse.append(expansion)
 check(game.install_chip(bag.uid,expansion.uid).ok,"storage chip installs directly from warehouse")
 var area_after:int=game.state.backpack_grid_size().x*game.state.backpack_grid_size().y
 check(area_after>area_before,"storage chip provides actual grid area")
 for n in area_before+1:
  var value:Dictionary=item("dam_badge");value.grid_x=-2;value.grid_y=-2;game.state.inventory.append(value)
 game.state.auto_sort()
 var full_before:Dictionary=game.state.serialize();var bank_before:Dictionary=game.expedition.serialize()
 check(not game.remove_chip(bag.uid,0).ok,"full bag refuses capacity shrink")
 check(game.state.serialize()==full_before and game.expedition.serialize()==bank_before,"failed capacity shrink leaves every item and chip intact")
 game.state.deserialize(saved_inventory,"extraction");game.expedition.deserialize(saved_economy)
 # Independent tutorial permits its teaching action without writing a formal save.
 var formal_path:String=game.save_path;var formal_bytes:String=FileAccess.get_file_as_string(formal_path)
 game.tutorial.start();var training_gun:Dictionary=game.state.get_item(game.tutorial.gun_uid);training_gun.upgrade=5;C.normalize_enhancement(training_gun)
 var training_chip:String=""
 for e in game.state.inventory:
  if e.id=="plugin_overclock":training_chip=e.uid
 check(game.install_chip(training_gun.uid,training_chip).ok,"training scene still teaches chip installation")
 check(FileAccess.get_file_as_string(formal_path)==formal_bytes,"training modifications never touch formal save")
 game.tutorial.finish(false,false);await frame()
 if DisplayServer.get_name()!="headless":
  DisplayServer.window_set_size(Vector2i(1024,768));game.hud.toggle_panel("inventory");await frame()
  check(game.hud.inventory_grid.get_global_rect().end.y<=game.get_viewport().get_visible_rect().end.y,"4:3 complete backpack stays on screen")
  await shot("inventory_4x3")
  game.open_base_panel("operator");await frame();await shot("operators_4x3")
 var result:Dictionary={"checks":checks,"failures":failures,"directory":directory,"native":DisplayServer.get_name(),"formal_saves_touched":false}
 FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
 print("INVENTORY_WORKFLOW41 ",checks," checks / ",failures.size()," failures | ",directory)
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.audio.music_cache.clear();game.audio.sounds.clear();await create_timer(.25).timeout
 game.queue_free();await process_frame;quit(1 if failures.size()>0 else 0)
