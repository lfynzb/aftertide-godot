extends SceneTree
const C=preload("res://scripts/catalog.gd")
class FailingSave:
 extends "res://scripts/save_io.gd"
 func write_json(_path:String,_data:Dictionary)->bool:return false
var game
var checks:int=0
var failures:Array=[]
var directory:String="/tmp/homeward-ammo422-"+str(OS.get_process_id())
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(label);push_error(label)
func frame():
 for i in 5:game.hud.refresh(.25);await process_frame
func node(id:String):return game.hud.modal.find_child(id,true,false)
func wear(slot:String,id:String):
 var entry:Dictionary=game.state._entry(id,1,0);entry.grid_x=-1;entry.grid_y=-1;game.state.inventory.append(entry);game.state.equipped[slot]=entry.uid
 return entry
func rounds(id:String,tier:int)->int:
 var total:int=game.state.count_ammo(id,tier)
 for slot in ["weapon","secondary"]:
  var gun:Dictionary=game.state.get_equipped(slot)
  if not gun.is_empty() and C.items()[gun.id].get("ammo_type","")==id and int(gun.get("ammo_rarity",0))==tier:total+=int(gun.ammo)
 return total
func open_ammo():
 game.open_base_panel("loadout");await frame();game.hud.base_ui.quick_page="ammo";game.hud.base_ui._render_loadout_right();await frame()
func screenshot(label:String):
 if DisplayServer.get_name()=="headless":return
 await frame();RenderingServer.force_draw(false);game.get_viewport().get_texture().get_image().save_png(directory+"/"+label+".png")
func run():
 DirAccess.make_dir_recursive_absolute(directory)
 game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game)
 game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
 await frame();game.start_profile(1,false,"直接购弹回归");game.hud.close_panels();game.state.inventory.clear()
 for slot in game.state.equipped:game.state.equipped[slot]=""
 wear("weapon","scar_h");var awm:Dictionary=wear("secondary","awm");wear("backpack","cargo_pack");wear("rig","assault_rig")
 awm.ammo=2;awm.ammo_rarity=5;awm.preferred_ammo_rarity=-1
 game.expedition.credits=10000000
 var stock:Dictionary=game.state._entry("ammo_762n",101,0);game.expedition.warehouse=[stock];game.state.auto_sort()
 await open_ammo()
 check(is_instance_valid(node("AmmoGunCard_weapon")) and is_instance_valid(node("AmmoGunCard_secondary")),"each equipped gun has a purchase card")
 check(node("BuyAmmoTier_secondary")==null,"removed manual ammunition grade choice")
 check(node("NeededAmmoType")==null,"unrelated caliber picker removed")
 check(node("AmmoAdvancedToggle")==null and node("AmmoAdvancedSettings")==null and node("BuyAutomaticAmmo")==null,"resupply only shows manual purchases")
 var qty:SpinBox=node("BuyAmmoQuantity_weapon");qty.get_line_edit().text="137";qty.apply();await frame()
 check(node("AmmoStock_weapon").text.contains("36"),"typed quantity updates quote immediately")
 var bank_before:Dictionary=game.expedition.serialize().duplicate(true);var before:int=rounds("ammo_762n",0)
 var quote:Dictionary=game.deployment_ammo_quote("weapon",game.state.equipped.weapon,137)
 node("BuyAmmo_weapon").pressed.emit();await frame()
 check(rounds("ammo_762n",0)-before==137,"purchase means exactly 137 new rounds including loaded rounds")
 check(game.expedition.credits==int(bank_before.credits)-int(quote.credits),"actual deduction equals quote")
 check(game.expedition.warehouse.is_empty() and quote.from_stock==101 and quote.purchase==36,"issued stock before buying missing rounds")
 check(game.state.get_equipped("weapon").ammo>0,"compatible magazine loaded by purchase")
 check(int(node("BuyAmmoQuantity_weapon").value)==137,"quantity survives successful purchase refresh")
 qty=node("BuyAmmoQuantity_secondary");qty.get_line_edit().text="77";qty.apply();await frame()
 before=rounds("ammo_338",5);node("BuyAmmo_secondary").pressed.emit();await frame()
 check(rounds("ammo_338",5)-before==77,"secondary gun uses its own caliber and selected red grade")
 check(int(node("BuyAmmoQuantity_weapon").value)==137 and int(node("BuyAmmoQuantity_secondary").value)==77,"two gun quantities are independent")
 for dims in [Vector2i(1440,900),Vector2i(1024,768),Vector2i(1920,1080)]:
  for scale in [1.0,1.1]:
   game.user_preferences.values.ui_scale=scale;game.user_preferences.apply_runtime();root.size=dims;await frame()
   for slot in ["weapon","secondary"]:
    var card:Control=node("AmmoGunCard_"+slot);var buy:Button=node("BuyAmmo_"+slot)
    var clip:Control=card.get_parent().get_parent()
    check(clip.get_global_rect().grow(1).encloses(buy.get_global_rect()),"both buy buttons visible without scroll %s %.1f %s"%[dims,scale,slot])
   if dims==Vector2i(1440,900) and scale==1.0:await screenshot("ammo422")
 game.open_base_panel("deploy");await frame();game.hud.base_ui._go_deploy_step(0);await frame()
 for dims in [Vector2i(1440,900),Vector2i(1024,768),Vector2i(1920,1080)]:
  for scale in [1.0,1.1]:
   game.user_preferences.values.ui_scale=scale;game.user_preferences.apply_runtime();root.size=dims;await frame()
   for slot in ["weapon","secondary"]:
    var card:Control=node("AmmoGunCard_"+slot);var buy:Button=node("BuyAmmo_"+slot);var clip:Control=card.get_parent().get_parent()
    check(clip.get_global_rect().grow(1).encloses(buy.get_global_rect()),"deployment buy button visible %s %.1f %s"%[dims,scale,slot])
 game.user_preferences.values.ui_scale=1.0;game.user_preferences.apply_runtime();root.size=Vector2i(1440,900);await open_ammo()
 check(node("AmmoTarget_weapon")==null and node("SaveAmmoTarget_weapon")==null,"switching views cannot restore the removed automatic controls")
 # A purchase must not survive a failed save, including manual positions and UID allocation.
 game.state.auto_organize=false;game.reload_timer=1.5;var revision:int=game.expedition.revision
 var state_before:Dictionary=game.state.serialize().duplicate(true);bank_before=game.expedition.serialize().duplicate(true)
 var writer=game.save_io;game.save_io=FailingSave.new()
 game.supply_deployment_ammo("secondary",awm.uid,37);await frame()
 check(game.state.serialize()==state_before,"failed save restores exact state including manual cells and next UID")
 check(game.expedition.serialize()==bank_before and game.expedition.revision==revision,"failed save restores exact wallet and revision")
 check(is_equal_approx(game.reload_timer,1.5),"failed save restores reload timer")
 game.save_io=writer
 game.expedition.credits=0;await open_ammo()
 check(node("BuyAmmo_weapon").disabled and node("BuyAmmo_secondary").disabled,"unaffordable purchases disabled")
 state_before=game.state.serialize().duplicate(true);bank_before=game.expedition.serialize().duplicate(true)
 game.supply_deployment_ammo("secondary",awm.uid,77);await frame()
 check(game.state.serialize()==state_before and game.expedition.serialize()==bank_before,"insufficient funds do not change rounds or wallet")
 # No free cells and full magazines: transaction must fail without partial purchase.
 game.expedition.credits=10000000
 for slot in ["weapon","secondary"]:
  var gun:Dictionary=game.state.get_equipped(slot);gun.ammo=int(C.weapon_stats(gun).magazine)
 var plan:Array=[]
 for entry in game.state.inventory:
  if entry.uid in game.state.equipped.values():plan.append(entry)
 game.state.inventory=plan
 var bag:Vector2i=game.state.backpack_grid_size();var rig:Vector2i=game.state.rig_grid_size()
 for section in [0,1]:
  var dims:Vector2i=bag if section==0 else rig
  for y in dims.y:
   for x in dims.x:
    var e:Dictionary=game.state._entry("bandage",1,0);e.grid_x=x;e.grid_y=y+(0 if section==0 else bag.y);game.state.inventory.append(e)
 state_before=game.state.serialize().duplicate(true);bank_before=game.expedition.serialize().duplicate(true)
 game.supply_deployment_ammo("secondary",awm.uid,77);await frame()
 check(game.state.serialize()==state_before and game.expedition.serialize()==bank_before,"full bag rejects entire purchase")
 game.in_raid=true;game.supply_deployment_ammo("secondary",awm.uid,1)
 check(game.state.serialize()==state_before and game.expedition.serialize()==bank_before,"raid cannot purchase ammunition")
 game.in_raid=false
 game.hud.base_ui.ammo_purchase_drafts["other_profile_uid"]={"rarity":5,"qty":999}
 game.hud.base_ui.account_key="previous_profile"
 game.hud._rebuild_panel();await frame()
 check(not game.hud.base_ui.ammo_purchase_drafts.has("other_profile_uid"),"account change clears manual purchase drafts")
 var report:Dictionary={"checks":checks,"failures":failures,"directory":directory,"native":DisplayServer.get_name()!="headless","formal_saves_touched":false}
 FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
 print("AMMO_UI422 ",checks," checks / ",failures.size()," failures | ",directory)
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.audio.music_cache.clear();game.audio.sounds.clear();writer=null;await create_timer(.25).timeout
 game.queue_free();await process_frame;await process_frame;quit(1 if not failures.is_empty() else 0)
