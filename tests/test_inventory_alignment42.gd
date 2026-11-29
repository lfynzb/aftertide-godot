extends SceneTree
const C=preload("res://scripts/catalog.gd")
var game
var checks:int=0
var failures:Array=[]
var observations:Array=[]
var directory:String="/tmp/homeward-inventory42-"+str(OS.get_process_id())
var native:bool=false
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(label);push_error(label)
func frame():
 for i in 6:game.hud.refresh(.2);await process_frame
func make(id:String,level:int=0,tier:int=0)->Dictionary:
 var e:Dictionary=game.state._entry(id,1,tier)
 if C.enhancement_eligible(e):e.upgrade=level;C.normalize_enhancement(e)
 return e
func wear(slot:String,id:String,level:int=25)->Dictionary:
 var e:Dictionary=make(id,level);e.grid_x=-1;e.grid_y=-1;game.state.inventory.append(e);game.state.equipped[slot]=e.uid;return e
func clear_carried():
 for e in game.state.inventory.duplicate():
  if e.uid not in game.state.equipped.values():game.state.inventory.erase(e)
func global_cell(grid:InventoryGrid,cell:Vector2i)->Vector2:
 return grid.get_global_transform()*(grid._cell_position(cell)+Vector2.ONE*grid.cell_size*.5)
func external_cell(grid:ExternalItemGrid,cell:Vector2i)->Vector2:
 return grid.get_global_transform()*(Vector2(cell)*grid.cell_size+Vector2(grid.cell_size*.5,InventoryGrid.HEADER_HEIGHT+grid.cell_size*.5))
func click_external(grid:ExternalItemGrid,key:String,anchor:Vector2i):
 var record:Dictionary=grid.display_record_for(key)
 var press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=grid.record_rect(record).position+(Vector2(anchor)+Vector2.ONE*.5)*grid.cell_size
 grid._gui_input(press);grid._begin_external_drag()
func prepare_bag_drag(uid:String,anchor:Vector2i,target:Vector2i):
 var grid:InventoryGrid=game.hud.inventory_grid;var e:Dictionary=game.state.get_item(uid)
 var press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=grid._cell_position(Vector2i(e.grid_x,e.grid_y)+anchor)+Vector2.ONE*grid.cell_size*.5
 grid._gui_input(press)
 var motion=InputEventMouseMotion.new();motion.position=grid._cell_position(target+anchor)+Vector2.ONE*grid.cell_size*.5;grid._gui_input(motion)
 check(grid.dragging and grid.drag_offset==anchor,"bag press retains grabbed cell")
 check(grid._target_cell()==target,"bag drag preview matches intended placement cell")
func capture(label:String):
 if not native:return
 await frame();RenderingServer.force_draw(false)
 game.get_viewport().get_texture().get_image().save_png(directory+"/"+label+".png")
func bounds(label:String):
 var sheet:Control=game.hud.modal.find_child("ModalSheet",true,false);var r:Rect2=sheet.get_global_rect();var vp:Rect2=game.get_viewport().get_visible_rect()
 observations.append({"label":label,"viewport":str(vp),"sheet":str(r),"cell":game.hud.inventory_grid.cell_size})
 check(vp.grow(1).encloses(r),label+" whole page including header/footer fits viewport")
 var grid:InventoryGrid=game.hud.inventory_grid
 check(vp.grow(1).encloses(grid.get_global_rect()),label+" complete bag and rig clickable bounds visible")
 check(not grid.get_parent() is ScrollContainer,label+" inventory has no two-axis scroll container")
 check(grid.layout_matches_state(),label+" pixel bounds use current capacity")
 var dims:Vector2i=game.state.grid_size()
 var visible:=grid.section_rect("backpack",true)
 for section in ["rig","secure"]:
  var cells:=grid.section_rect(section,true)
  if cells.has_area():visible=visible.merge(cells)
 check(grid.custom_minimum_size.is_equal_approx(visible.end),label+" control dimensions exactly enclose backpack, rig and secure case")
 for cell in [Vector2i(0,0),game.state.backpack_grid_size()-Vector2i.ONE,Vector2i(0,game.state.backpack_grid_size().y),Vector2i(game.state.rig_grid_size().x-1,dims.y-1)]:
  check(grid.cell_at_global(global_cell(grid,cell))==cell,label+" cell center roundtrip "+str(cell))
 for e in game.state.inventory:
  if int(e.get("grid_x",-1))<0:continue
  var rect:Rect2=grid._item_rect(e).grow(-minf(2.,grid.cell_size*.08))
  check(grid._icon_rect(rect).size.x>0 and grid._icon_rect(rect).size.y>0,label+" tiny-cell icon remains positive "+e.uid)
  check(rect.grow(.001).encloses(grid._quantity_rect(rect)),label+" quantity badge never overlaps adjacent cells "+e.uid)
func run():
 native=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(directory)
 game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
 await frame();game.start_profile(1,false,"格子坐标回归");game.hud.close_panels();game.state.inventory.clear();game.state.set_auto_organize(false)
 for slot in game.state.equipped:game.state.equipped[slot]=""
 var pack:Dictionary=wear("backpack","light_pack");wear("rig","tactical_rig");game.expedition.warehouse.clear();game.expedition.credits=10000000
 game.open_base_panel("warehouse");await frame()
 var old_control:int=game.hud.inventory_grid.get_instance_id();var before:Vector2i=game.state.grid_size()
 var chip:Dictionary=make("plugin_grid",0,5);game.expedition.warehouse.append(chip);game.expedition.revision+=1
 check(game.install_chip(pack.uid,chip.uid).ok,"warehouse expansion fixture installs")
 await frame();var grid:InventoryGrid=game.hud.inventory_grid
 check(game.state.grid_size().y>before.y and grid.get_instance_id()!=old_control,"capacity change rebuilds warehouse bag control")
 check(grid.layout_matches_state(),"expanded warehouse uses new clickable geometry")
 var expanded_corner:Vector2i=game.state.backpack_grid_size()-Vector2i.ONE
 check(Rect2(Vector2.ZERO,grid.custom_minimum_size).encloses(grid.section_rect("backpack",true)) and grid.cell_at_global(global_cell(grid,expanded_corner))==expanded_corner,"expanded backpack lower row stays inside hit region")
 check(game.remove_chip(pack.uid,0).ok,"warehouse shrink fixture removes safely")
 await frame();check(game.state.grid_size()==before and game.hud.inventory_grid.layout_matches_state(),"removing expansion recalculates layout too")
 # A container item keeps the cell the player grabbed, even when source and destination cells differ.
 var gun:Dictionary=make("scar_h",25);game.expedition.warehouse.append(gun);game.expedition.revision+=1;game.hud.rebuild_current_panel();await frame()
 var storage:ExternalItemGrid=game.hud.base_ui.warehouse_grid;grid=game.hud.inventory_grid
 check(storage.cell_size!=grid.cell_size,"fixture crosses grids with different pixel sizes")
 var divider:Vector2=grid.get_global_transform()*Vector2(grid.cell_size,28+game.state.backpack_grid_size().y*grid.cell_size+14)
 var header:Vector2=grid.get_global_transform()*Vector2(grid.cell_size,14)
 for p in [divider,header]:
  check(not game.hud.external_drop_preview(gun,p,false),"non-cell band has no valid placement preview")
  check(not game.hud.try_external_source_drop("warehouse",gun.uid,p,false),"dropping onto header/divider does not auto-take")
  check(game.state.get_item(gun.uid).is_empty() and not game.expedition._find(game.state,gun.uid).is_empty(),"invalid drop keeps warehouse ownership")
 click_external(storage,gun.uid,Vector2i(3,1));check(storage.drag_offset==Vector2i(3,1),"external gun retains lower-right grab anchor")
 var target:=Vector2i(1,1);var point:Vector2=global_cell(grid,target+storage.drag_offset);storage._update_ghost(point)
 check(storage.ghost.valid,"anchored destination preview accepts fitting gun")
 check(storage.ghost.global_position.is_equal_approx(grid.get_global_transform()*grid._cell_position(target)),"external ghost snaps to exact destination origin")
 check(storage.ghost.size.is_equal_approx(Vector2(4,2)*grid.cell_size),"external ghost changes to destination cell size")
 storage._finish_external_drag(point);await frame()
 check(game.state.get_item(gun.uid).get("grid_x",-1)==1 and game.state.get_item(gun.uid).get("grid_y",-1)==1,"actual drop lands exactly at preview cell")
 check(game.expedition.warehouse.all(func(e):return e.uid!=gun.uid),"drag transfers one exact gun instance")
 # Rotation preserves an in-bounds anchor and returns to it after the inverse turn.
 grid=game.hud.inventory_grid;grid.drag_offset=Vector2i(3,1);grid.drag_rotated=false
 grid._rotate_drag_anchor(game.state.get_item(gun.uid));check(grid.drag_rotated and grid.drag_offset==Vector2i(0,3),"clockwise rotation preserves grabbed gun cell")
 grid._rotate_drag_anchor(game.state.get_item(gun.uid));check(not grid.drag_rotated and grid.drag_offset==Vector2i(3,1),"inverse rotation restores exact anchor")
 # Real bag drag moves a medical item from backpack to rig across the section header.
 var med:Dictionary=make("medkit");check(game.state.receive_entry_at(med,Vector2i(5,1),false),"medical drag fixture placed in bag")
 game.hud.rebuild_current_panel();await frame();var rig_target:=Vector2i(2,game.state.backpack_grid_size().y)
 prepare_bag_drag(med.uid,Vector2i(1,1),rig_target);grid=game.hud.inventory_grid
 if native:root.warp_mouse(global_cell(grid,rig_target+grid.drag_offset));await process_frame
 grid._finish_drag();await frame()
 check(game.state.get_item(med.uid).grid_y==rig_target.y and game.state.get_item(med.uid).grid_x==rig_target.x,"medical item crosses divider to exact rig cells")
 grid=game.hud.inventory_grid;grid.pointer=Vector2(grid.cell_size,28+game.state.backpack_grid_size().y*grid.cell_size+14);check(grid._target_cell().x<0,"section label cannot resolve to storage cells")
 # Container deposits reject the header instead of interpreting negative cell as auto-placement.
 game.world.objects.append({"id":"alignment_box","type":"crate","name":"对齐测试物资箱","pos":game.player_pos,"contents":[],"looted":false})
 game.active_container="alignment_box";game.hud.close_panels();game.hud.toggle_panel("loot");await frame()
 var container:ExternalItemGrid=game.hud.external_grid;grid=game.hud.inventory_grid
 var original:Dictionary=game.state.get_item(gun.uid).duplicate(true)
 point=container.get_global_transform()*Vector2(20,14);grid.drag_offset=Vector2i.ZERO
 check(game.hud.try_external_item_drop(gun.uid,point,false),"container header drop is handled as rejection")
 check(game.state.get_item(gun.uid)==original and game.external_items("loot").is_empty(),"header rejection keeps carried ownership and metadata")
 grid.pending_uid=gun.uid;grid.dragging=true;grid.drag_offset=Vector2i(3,1);grid.drag_rotated=false
 target=Vector2i(2,3);point=external_cell(container,target+grid.drag_offset)
 check(container.incoming_cell(point)==target,"bag to differently sized container retains anchor")
 check(game.hud.try_external_item_drop(gun.uid,point,false),"valid anchored container deposit succeeds")
 grid.cancel_drag();await frame();var records:Array=game.external_items("loot")
 check(records.size()==1 and records[0].cell==target and records[0].item.uid==gun.uid,"container owns exactly one instance at preview coordinate")
 container=game.hud.external_grid;grid=game.hud.inventory_grid
 click_external(container,str(records[0].key),Vector2i(3,1));container._rotate_drag_anchor(records[0].item)
 target=Vector2i(0,1);point=global_cell(grid,target+container.drag_offset);container._update_ghost(point)
 check(container.ghost.valid and container.ghost.size.is_equal_approx(Vector2(2,4)*grid.cell_size),"rotated external preview has exact target footprint")
 if native:
  root.warp_mouse(point);await process_frame;await capture("rotated_drag_preview")
 container._finish_external_drag(point);await frame()
 var returned:Dictionary=game.state.get_item(gun.uid)
 check(not returned.is_empty() and returned.rotated and returned.grid_x==target.x and returned.grid_y==target.y,"rotated return lands at same preview origin")
 check(game.external_items("loot").is_empty() and returned.upgrade==original.upgrade,"container roundtrip preserves level and leaves no duplicate")
 game.hud.try_external_item_drop(gun.uid,game.hud.equipment_targets.weapon.get_global_rect().get_center(),true);await frame()
 check(game.state.equipped.weapon==gun.uid,"carried rotated weapon equips by actual card hit")
 # Populate an endgame pack and rig, including the smallest rendered one-cell quantity badges.
 wear("helmet","heavy_helmet",25);wear("vest","tactical_vest",25);wear("legs","armored_legs",25)
 clear_carried();pack=game.state.get_equipped("backpack");pack.id="cargo_pack";pack.upgrade=100;pack.affixes=[{"id":"storage_rows","value":4,"tier":5}];C.normalize_enhancement(pack)
 var rig:Dictionary=game.state.get_equipped("rig");rig.id="siege_rig";rig.upgrade=100;rig.affixes=[{"id":"storage_rows","value":4,"tier":5}];C.normalize_enhancement(rig)
 for id in ["bandage","ammo_9mm","ammo_762n","medkit","dam_badge","stellar_tear","meme_nailong","plugin_grid","protection_card"]:
  var e:Dictionary=make(id,0,4);e.qty=mini(47,int(C.items()[id].get("stack_max",1)));e.favorite=true;check(game.state.receive_entry(e),"populated endgame fixture "+id)
 for dims in [Vector2i(1024,768),Vector2i(1920,1080),Vector2i(1280,800)]:
  for ui in [.85,1.,1.1]:
   game.user_preferences.values.ui_scale=ui;game.user_preferences.apply_runtime();root.size=dims
   game.hud.close_panels();game.hud.toggle_panel("inventory");await frame()
   var label:String="%dx%d_ui%.2f"%[dims.x,dims.y,ui];bounds(label)
   if ui==1.1 and dims.x in [1024,1920]:await capture("inventory_"+label)
 # An open page must recompute its budget when the desktop window aspect changes.
 root.size=Vector2i(1024,768);await frame();var open_id:int=game.hud.inventory_grid.get_instance_id()
 root.size=Vector2i(1920,1080);await frame()
 check(game.hud.inventory_grid.get_instance_id()!=open_id,"resizing an already open backpack rebuilds its pixel budget")
 bounds("live_aspect_resize")
 # Coordinate conversion remains exact if a parent Control is scaled independently.
 grid=game.hud.inventory_grid;var card:Control=grid.get_parent();var old_scale:Vector2=card.scale;card.scale=Vector2(.83,.91)
 var transformed:=Vector2i(2,game.state.backpack_grid_size().y+1)
 check(grid.cell_at_global(global_cell(grid,transformed))==transformed,"inverse transform maps scaled parent coordinates exactly")
 card.scale=old_scale
 # Overflow is preserved in its tray while the remaining page still fits.
 var overflow:Dictionary=make("barrett_m82",25);overflow.grid_x=-2;overflow.grid_y=-2;game.state.inventory.append(overflow)
 game.hud.rebuild_current_panel();await frame();bounds("overflow_tray")
 check(game.state.overflow_items().any(func(e):return e.uid==overflow.uid),"overflow item remains owned")
 await capture("inventory_overflow")
 game.open_base_panel("warehouse");await frame();bounds("warehouse_endgame");await capture("warehouse_endgame")
 # The displayed points include the current item's enhancement and bonuses.
 for slot in ["helmet","vest","legs"]:
  for rank in range(1,5):
   for id in C.items():
    var definition:Dictionary=C.items()[id]
    if definition.get("slot","")==slot and int(definition.get("armor_rank",0))==rank:
     var item:Dictionary={"id":id,"upgrade":25,"rarity":5}
     var summary:String=game.hud._armor_summary(item)
     check(summary.begins_with("当前护甲 %.1f 点"%C.armor_points(item)) and "系列" not in summary and "基础护甲" not in summary,"armor summary uses current points "+id)
 if native:await armor_board()
 var result:Dictionary={"checks":checks,"failures":failures,"native":DisplayServer.get_name(),"directory":directory,"observations":observations,"formal_saves_touched":false,"multiplayer_tested":false}
 FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
 print("INVENTORY_ALIGNMENT42 ",checks," checks / ",failures.size()," failures | ",directory)
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.audio.sounds.clear();game.audio.music_cache.clear();await create_timer(.25).timeout;game.queue_free();await process_frame;quit(1 if failures.size()>0 else 0)

func armor_board():
 game.hud.close_panels()
 var panel:PanelContainer=game.hud._panel(game.hud.canvas);panel.position=Vector2(35,35);panel.size=game.get_viewport().get_visible_rect().size-Vector2(70,70)
 var col=game.hud._vbox(panel,10);col.add_child(game.hud._label("4.2 护甲型号 · 四个系列 / 头胸腿独立轮廓",24,game.hud.PAPER))
 var cards=GridContainer.new();cards.columns=4;cards.add_theme_constant_override("h_separation",14);cards.add_theme_constant_override("v_separation",12);col.add_child(cards)
 for slot in ["helmet","vest","legs"]:
  for rank in range(1,5):
   for id in C.items():
    var data:Dictionary=C.items()[id]
    if data.get("slot","")!=slot or int(data.get("armor_rank",0))!=rank:continue
    var card=game.hud._panel(cards);card.custom_minimum_size=Vector2(285,195);var lines=game.hud._vbox(card,5)
    lines.add_child(game.hud._label(str(data.name),17,game.hud.PAPER))
    var icon=GameHUD.ItemIcon.new();icon.setup(game.state,game);icon.entry={"id":id,"rarity":0,"upgrade":0};icon.custom_minimum_size=Vector2(240,110);lines.add_child(icon)
    lines.add_child(game.hud._label("%s系列 · 型号 %s · 防护 %.0f%%"%[data.armor_series_name,["I","II","III","IV"][rank-1],float(data.armor)*100],12,game.hud.MINT))
 await capture("armor_12_models");panel.queue_free();await process_frame
