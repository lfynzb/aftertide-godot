extends SceneTree
const Grid=preload("res://scripts/inventory_grid.gd")
const State=preload("res://scripts/survival.gd")
class MockGame:
 extends Node
 var hud:Node
 var state:SurvivalState
 var moves:int=0
 func move_inventory_item(uid:String,cell:Vector2i,rotated:bool)->bool:
  var ok:bool=state.move_item(uid,cell,rotated)
  if ok:moves+=1
  return ok
 var rotations:int=0
 func rotate_inventory_item(uid:String)->bool:
  rotations+=1;return state.rotate_item(uid)
var state:SurvivalState
var grid:InventoryGrid
var game:MockGame
var host:Control
var checks:int=0
var failures:Array=[]
var directory:String="/tmp/homeward-grid-sections421-"+str(OS.get_process_id())
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(label);push_error(label)
func worn(slot:String,id:String,rows:float,columns:float=0):
 var e:Dictionary=state._entry(id,1,0);e.upgrade=100;e.grid_x=-1;e.grid_y=-1;e.affixes=[{"id":"storage_rows","value":rows,"rarity":6},{"id":"storage_columns","value":columns,"rarity":6}]
 state.inventory.append(e);state.equipped[slot]=e.uid
func physical(id:String,cell:Vector2i,qty:int=1,rotated:bool=false)->Dictionary:
 var e:Dictionary=state._entry(id,qty,0);e.grid_x=cell.x;e.grid_y=cell.y;e.rotated=rotated;state.inventory.append(e);return e
func region_center(section:String,cell:Vector2i)->Vector2:
 return grid.section_rect(section).position+(Vector2(cell)+Vector2.ONE*.5)*grid.cell_size
func configure(mode:String,pixels:float):
 grid.configure_layout(mode,pixels);grid.size=grid.custom_minimum_size
func move_via_input(entry:Dictionary,target:Vector2i,anchor:Vector2i):
 var press=InputEventMouseButton.new();press.pressed=true;press.button_index=MOUSE_BUTTON_LEFT;press.position=grid._cell_position(Vector2i(entry.grid_x,entry.grid_y)+anchor)+Vector2.ONE*grid.cell_size*.5
 grid._gui_input(press)
 var motion=InputEventMouseMotion.new();motion.position=grid._cell_position(target+anchor)+Vector2.ONE*grid.cell_size*.5;grid._gui_input(motion)
 check(grid.dragging and grid.drag_offset==anchor,"input drag preserves grab anchor")
 check(grid._target_cell()==target,"input drag preserves logical destination across bays")
 grid._finish_drag()
func run():
 DirAccess.make_dir_recursive_absolute(directory)
 state=State.new();state.auto_organize=false;state.progression_mode="extraction"
 worn("backpack","cargo_pack",6);worn("rig","assault_rig",7,5)
 check(state.backpack_grid_size()==Vector2i(16,20) and state.rig_grid_size()==Vector2i(15,10),"upgraded heavy rig fixture uses all 470 actual storage cells")
 var gun:Dictionary=physical("scar_h",Vector2i(0,0));var med:Dictionary=physical("medkit",Vector2i(5,5),3)
 physical("ammo_9mm",Vector2i(15,19),47);physical("bandage",Vector2i(14,29),5)
 var original:String=JSON.stringify(state.serialize())
 game=MockGame.new();game.state=state;root.add_child(game)
 host=Control.new();host.position=Vector2(17,31);host.scale=Vector2(.83,1.12);root.add_child(host)
 grid=Grid.new();grid.setup(state,game,20);host.add_child(grid);grid.size=grid.custom_minimum_size
 check(grid.section_layout=="stacked","three-argument setup keeps legacy stacked layout")
 check(grid.custom_minimum_size==Vector2(378,656),"stacked extent holds the rig and secure case on one row")
 check(Grid.layout_size(Vector2i(16,20),Vector2i(15,10),20,"split")==Vector2(638,428),"470-cell split grid fits 638 by428 at20px")
 var room:=Vector2(700,450)
 var split_pixels:float=Grid.fitted_cell_size(state.backpack_grid_size(),state.rig_grid_size(),room,"split")
 var stacked_pixels:float=Grid.fitted_cell_size(state.backpack_grid_size(),state.rig_grid_size(),room,"stacked")
 check(split_pixels>=20 and split_pixels>stacked_pixels*1.5,"split expands big-pack cells from13px to21px in the same panel")
 check(Rect2(Vector2.ZERO,room).grow(.001).encloses(Rect2(Vector2.ZERO,Grid.layout_size(state.backpack_grid_size(),state.rig_grid_size(),split_pixels,"split"))),"fit API respects both available width and height")
 for mode in ["stacked","split"]:
  for pixels in [20.0,23.375]:
   configure(mode,pixels)
   check(grid.layout_matches_state(),mode+" layout signature tracks geometry")
   var bag:Rect2=grid.section_rect("backpack");var rig:Rect2=grid.section_rect("rig")
   check(bag.position==Vector2(0,28),mode+" backpack starts below its own header")
   check(rig.position==Vector2(16*pixels+18,28) if mode=="split" else rig.position==Vector2(0,20*pixels+56),mode+" rig starts in the expected visual bay")
   check(not bag.intersects(rig),mode+" storage bays never overlap")
   for section in ["backpack","rig"]:
    var cells:Vector2i=state.backpack_grid_size() if section=="backpack" else state.rig_grid_size()
    var rect:Rect2=grid.section_rect(section);var headed:Rect2=grid.section_rect(section,true)
    var head_point:Vector2=headed.position+Vector2(headed.size.x*.5,14)
    check(grid._point_to_cell(head_point)==Vector2i(-1,-1),mode+" "+section+" title never maps to inventory")
    for y in cells.y:
     for x in cells.x:
      var logical:=Vector2i(x,y+(20 if section=="rig" else 0));var center:Vector2=region_center(section,Vector2i(x,y))
      check(grid._point_to_cell(center)==logical,mode+" inverse local cell "+str(logical))
      check(grid.cell_at_global(grid.get_global_transform()*center)==logical,mode+" transformed cell "+str(logical))
      check(grid._cell_position(logical).is_equal_approx(center-Vector2.ONE*pixels*.5),mode+" draw position matches visible cell "+str(logical))
    check(grid._point_to_cell(rect.end-Vector2(.001,.001))==Vector2i(cells.x-1,cells.y-1+(20 if section=="rig" else 0)),mode+" "+section+" last pixel remains clickable")
    check(grid._point_to_cell(rect.end)==Vector2i(-1,-1),mode+" "+section+" outer edge cannot create a phantom cell")
   var spacer:Vector2=Vector2(bag.end.x+9,bag.position.y+pixels) if mode=="split" else Vector2(pixels,bag.end.y+14)
   check(grid._point_to_cell(spacer)==Vector2i(-1,-1),mode+" empty separator is not a storage address")
   if mode=="split":check(grid._point_to_cell(Vector2(rig.get_center().x,rig.end.y+pixels))==Vector2i(-1,-1),"shorter right-bay bottom blank area is not storage")
   for e in state.inventory:
    if int(e.grid_x)<0:continue
    var which:String="backpack" if int(e.grid_y)<20 else "rig"
    check(grid.section_rect(which).grow(.001).encloses(grid._item_rect(e)),mode+" actual item stays in its bay "+e.uid)
    check(grid._item_at(grid._item_rect(e).get_center())==e.uid,mode+" item hit matches drawing "+e.uid)
 check(JSON.stringify(state.serialize())==original,"switching layouts never mutates saved positions, quantity, rotation or equipment")
 configure("split",22)
 move_via_input(med,Vector2i(2,22),Vector2i(1,1))
 check(game.moves==1 and med.grid_x==2 and med.grid_y==22 and med.qty==3,"backpack to right rig commits original logical row and quantity")
 check(grid._item_rect(med).position.is_equal_approx(grid.section_rect("rig").position+Vector2(2,2)*22),"moved medical item draws in right-hand bay")
 move_via_input(med,Vector2i(6,7),Vector2i(1,1))
 check(game.moves==2 and med.grid_x==6 and med.grid_y==7 and med.qty==3,"right rig to left backpack keeps item instance and quantity")
 grid.pending_uid=med.uid;grid.dragging=true;grid.drag_offset=Vector2i(1,1);grid.drag_rotated=false
 grid.pointer=region_center("rig",Vector2i(2,0));var hovered:Vector2i=grid._point_to_cell(grid.pointer)
 var invalid_preview:Rect2=grid.drop_preview_rect(hovered,Vector2i(2,2),grid.drag_offset)
 check(not state.can_place(med.uid,grid._target_cell(),false),"grabbed multi-row item cannot straddle a bay header")
 check(invalid_preview.position.x>=grid.section_rect("rig").position.x and invalid_preview.position.y<grid.section_rect("rig").position.y,"invalid header preview stays in hovered right bay")
 var before_invalid:String=JSON.stringify(state.serialize());grid._finish_drag()
 check(JSON.stringify(state.serialize())==before_invalid,"invalid cross-header release leaves every instance unchanged")
 grid.drag_offset=Vector2i(3,1);grid.drag_rotated=false;grid._rotate_drag_anchor(gun)
 var rotated_preview:Rect2=grid.drop_preview_rect(Vector2i(4,8),Vector2i(2,4),grid.drag_offset)
 check(grid.drag_offset==Vector2i(0,3) and rotated_preview.size==Vector2(44,88),"rotated long gun keeps grabbed cell and correct footprint")
 grid._rotate_drag_anchor(gun);check(grid.drag_offset==Vector2i(3,1) and not grid.drag_rotated,"inverse rotation restores exact grab anchor")
 # A short backpack beside a taller rig leaves blank space below the backpack.
 var bag:Dictionary=state.get_equipped("backpack");bag.id="light_pack";bag.affixes=[]
 configure("split",20)
 check(grid.custom_minimum_size==Vector2(556,228),"short bag uses taller rig height and includes secure case width")
 check(grid._point_to_cell(Vector2(20,grid.section_rect("backpack").end.y+20))==Vector2i(-1,-1),"blank area below shorter left bay cannot take items")
 var signature:Array=grid.layout_signature.duplicate(true);grid.section_layout="stacked"
 check(not grid.layout_matches_state() and signature[0]=="split","changing arrangement invalidates layout signature")
 configure("stacked",20);check(grid.layout_matches_state(),"reconfiguration records the current arrangement")
 # The case remains present when the rig is removed. Other game modes have neither bay.
 state.equipped.rig=""
 for mode in ["stacked","split"]:
  configure(mode,20)
  var expected:=Vector2(238,148) if mode=="split" else Vector2(160,236)
  check(grid.custom_minimum_size==expected and not grid.section_rect("rig").has_area() and grid.section_rect("secure").has_area(),mode+" no-rig footprint still contains the secure case")
 state.progression_mode="classic"
 configure("split",20)
 check(grid.custom_minimum_size==Vector2(160,148) and not grid.section_rect("secure").has_area(),"classic inventory keeps its single-bay footprint")
 var report:Dictionary={"checks":checks,"failures":failures,"directory":directory,"split_cell_size":split_pixels,"stacked_cell_size":stacked_pixels,"formal_saves_touched":false,"multiplayer_tested":false}
 FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
 print("INVENTORY_SECTIONS421 ",checks," checks / ",failures.size()," failures | ",directory)
 grid.queue_free();host.queue_free();game.queue_free();await process_frame;quit(1 if failures.size()>0 else 0)
