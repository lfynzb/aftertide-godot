extends SceneTree
var game
var checks:int=0
var failures:int=0
var records:Array=[]
var directory:String=""
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1;records.append({"ok":ok,"label":label})
 if not ok:failures+=1;push_error("INTEGRATION32 "+label)
func plain(value):return JSON.parse_string(JSON.stringify(value))
func save_json(path:String,data):
 var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(data));f.close()
func stash(id:String,qty:int=1)->Dictionary:
 var item:Dictionary=game.state._entry(id,qty,0);game.state.inventory.append(item);game.state.auto_sort();return item
func run():
 directory="/tmp/homeward32-integration-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(directory)
 game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game);game.set_process(false);game.tutorial.set_process(false);await process_frame
 check(game.start_profile(1,false, "经济继承")=="","create isolated 3.2 profile")
 check(game.expedition.credits==30000,"new career 30000 coins")
 game.save_game(false)
 var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));raw.version=12;raw.game_version="3.1.0";raw.erase("currency_version");raw.expedition.erase("currency_version");raw.expedition.credits=987654321
 raw.expedition.history=[{"raid_id":"old_history","net_value":123459,"carried_value":900000,"entry_fee":80000,"kills":8}]
 raw.state.day_time=23.8
 var core:Dictionary=game.state._entry("bandage",2,2);core.id="tech_core";core.grid_x=-2;core.grid_y=-2;raw.expedition.warehouse.append(core)
 raw.state.inventory[0].audit_value={"value":0.18,"qty":7,"damage":42}
 save_json(game.save_path,raw);var original:String=FileAccess.get_file_as_string(game.save_path)
 check(game.profiles.slots()[0].coins==98765432,"old profile preview scales coins without writing")
 check(FileAccess.get_file_as_string(game.save_path)==original,"profile preview leaves old bytes alone")
 check(game.load_game(),"3.1 save migrates")
 check(FileAccess.get_file_as_string(game.save_path+".pre32.bak")==original,"pre32 backup byte identical")
 check(game.expedition.credits==98765432,"old balance divided exactly once")
 check(game.expedition.history[0].net_value==12345 and game.expedition.history[0].entry_fee==8000 and game.expedition.history[0].kills==8,"history money scales but counters do not")
 check(plain(game.state.inventory[0].audit_value)==plain(raw.state.inventory[0].audit_value),"affix/stat-like value data not currency-scaled")
 var converted:Dictionary=game.expedition._find(game.state,str(core.uid))
 check(converted.id=="plugin_grid" and converted.qty==2 and converted.rarity==2,"old expansion core converted with UID quantity and rarity")
 var current:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
 check(current.version==13 and current.currency_version==32,"migration publishes current schema and currency marker")
 for index in range(3):check(game.load_game() and game.expedition.credits==98765432,"repeated load never divides again %d"%index)
 var actual_path:String=game.save_path;var balance:int=game.expedition.credits
 for label in ["backup","publish"]:
  var target:String=directory+"/blocked_"+label+".json";save_json(target,raw);var bytes:String=FileAccess.get_file_as_string(target)
  var blocker:String=target+(".pre32.bak.tmp" if label=="backup" else ".tmp");DirAccess.make_dir_recursive_absolute(blocker)
  game.save_path=target
  check(not game.load_game() and game.expedition.credits==balance,"failed "+label+" refuses migration without live state changes")
  check(FileAccess.get_file_as_string(target)==bytes,"failed "+label+" preserves source file")
  DirAccess.remove_absolute(blocker)
 game.save_path=actual_path
 for hour in [0.0,2.5,12.0,20.5,23.99]:
  game.state.day_time=hour;game._process(0)
  check(game.lighting.color==Color.WHITE,"daytime visibility independent of clock %.2f"%hour)
 check(game.redemption_codes().is_empty(),"redemption catalog password gated")
 game.authenticate_test_access("aftertide-dev")
 check(game.redemption_codes().size()==SkinCollection.variant_count()+SkinCollection.currency_codes().size() and game.skin_redemption_codes().size()==SkinCollection.variant_count(),"separate currency and skin catalog compatibility")
 var baseline:int=game.expedition.credits
 for code in SkinCollection.currency_codes():
  var reward:Dictionary=game.redeem_code(code);var amount:int=int(SkinCollection.currency_codes()[code].credits)
  check(reward.ok and game.expedition.credits==baseline+amount,"currency code grants new-denomination face value "+code)
  baseline=game.expedition.credits
  check(not game.redeem_code(code).ok and game.expedition.credits==baseline,"code once per career "+code)
 game.save_game(false);check(game.load_game() and game.expedition.credits==baseline,"currency ledger and money survive reload")
 check(game.start_profile(2,false,"事务回滚")=="","create second profile")
 DirAccess.make_dir_recursive_absolute(game.save_path+".tmp")
 check(not game.redeem_code("COIN32-MILLION").ok and game.expedition.credits==30000 and not game.expedition.skins.used_codes.has("COIN32-MILLION"),"failed redemption save rolls back balance and used ledger")
 DirAccess.remove_absolute(game.save_path+".tmp")
 check(game.redeem_code("COIN32-MILLION").ok,"same code independently usable in second career")
 var bank:Dictionary=plain(game.expedition.serialize());var state_before:Dictionary=plain(game.state.serialize());game.save_game(false)
 var formal:String=FileAccess.get_file_as_string(game.save_path)
 game.authenticate_test_access("aftertide-dev");game.open_test_sandbox();formal=FileAccess.get_file_as_string(game.save_path)
 check(game.test_sandbox_active() and game.expedition.skin_inventory().size()==SkinCollection.variant_count(),"sandbox unlocks all registered finishes immediately")
 for series in SkinCollection.series_defs():
  var instances:Array=game.expedition.skin_inventory(series)
  check(instances.size()==8 and instances.filter(func(item):return item.hidden).size()==1,"sandbox seven normal one hidden "+series)
  var weapon_id:String=SkinCollection.series_defs()[series].weapon_id
  var weapons:Array=game.expedition.warehouse.filter(func(item):return item.id==weapon_id and not GameCatalog.weapon_skin(item).is_empty())
  check(weapons.size()==1 and weapons[0].upgrade==100 and weapons[0].attachments.size()==9 and GameCatalog.weapon_skin(weapons[0]).hidden,"sandbox full theme-ready weapon "+weapon_id)
 game.redeem_code("COIN32-BILLION");game.draw_skins("scar_prism",10);game.save_game(false)
 check(FileAccess.get_file_as_string(game.save_path)==formal,"test codes draws and saves never publish formal data")
 game.exit_test_sandbox()
 check(plain(game.expedition.serialize())==bank and plain(game.state.serialize())==state_before,"sandbox restores exact formal collection and money")
 # A dynamic enemy pack has the same persistent bidirectional transfer API as a static crate.
 game.open_base_panel("home");game.hud.close_panels()
 var bag:Dictionary=game.world.add_loot_bag("transfer32",game.player_pos+Vector2(35,0),[],"双向测试包")
 game.active_container=bag.id;game.hud.toggle_panel("loot")
 var gun:Dictionary=stash("akm");gun.attachments={"optic":"red_dot","muzzle":"suppressor"};gun.weapon_skin=SkinCollection.preview_skin("akm_vulcan","halo",.143);gun.ammo=7;gun.ammo_rarity=3
 var uid:String=str(gun.uid);var signature:Dictionary=plain(gun)
 check(game.can_store_container_item(uid,Vector2i(2,1),true,0),"rotated carried weapon can enter enemy pack")
 check(game.store_container_item(uid,Vector2i(2,1),true,0) and game.state.get_item(uid).is_empty(),"put in pack removes only carried instance")
 check(bag.contents.size()==1 and bag.contents[0].uid==uid and bag.contents[0].container_cell==[2,1] and bag.contents[0].rotated,"container stores UID rotation and target cell")
 var rows:Array=game.external_items("loot")
 check(rows.size()==1 and rows[0].cell==Vector2i(2,1) and rows[0].page==0,"UI gets persistent coordinates")
 var another:Dictionary=stash("glock17")
 check(not game.can_store_container_item(another.uid,Vector2i(2,1),false,0),"overlapping deposit rejected")
 var before_failed:Dictionary=plain(game.state.serialize());var old_contents:Array=plain(bag.contents)
 DirAccess.make_dir_recursive_absolute(game.save_path+".tmp")
 check(not game.store_container_item(another.uid,Vector2i(6,8),false,0),"failed save rejects container deposit")
 check(plain(game.state.serialize())==before_failed and plain(bag.contents)==old_contents,"deposit failure restores both sides exactly")
 DirAccess.remove_absolute(game.save_path+".tmp")
 var return_before:Dictionary=plain(game.state.serialize());var return_contents:Array=plain(bag.contents)
 DirAccess.make_dir_recursive_absolute(game.save_path+".tmp")
 check(not game.receive_external_item("loot",rows[0].key,Vector2i(-1,-1),false),"failed save rejects taking stored item back")
 check(plain(game.state.serialize())==return_before and plain(bag.contents)==return_contents,"failed take restores both source and bag without duplication")
 DirAccess.remove_absolute(game.save_path+".tmp")
 DirAccess.make_dir_recursive_absolute(game.save_path+".tmp");game.take_all_loot()
 check(plain(game.state.serialize())==return_before,"failed bulk pickup restores whole inventory")
 check(plain(bag.contents)==return_contents,"failed bulk pickup preserves every source item")
 DirAccess.remove_absolute(game.save_path+".tmp")
 check(game.receive_external_item("loot",rows[0].key,Vector2i(-1,-1),false),"stored weapon can come back")
 var restored:Dictionary=game.state.get_item(uid)
 check(not restored.is_empty() and plain(restored.attachments)==signature.attachments and plain(restored.weapon_skin)==signature.weapon_skin and restored.ammo==7 and restored.ammo_rarity==3,"roundtrip preserves full weapon attributes and UID")
 check(bag.contents.is_empty() and bag.looted,"empty pack remains a valid empty container")
 game.hud.close_panels();game._loot(bag);check(game.hud.panel_name=="loot" and bag.contents.is_empty(),"empty pack can reopen without generating new loot")
 var ammo:Dictionary=stash("ammo_9mm",19);var ammo_uid:String=ammo.uid
 check(game.store_container_item(ammo_uid,Vector2i(0,0),false,0),"whole ammo stack deposits")
 var ammo_row:Dictionary=game.external_items("loot")[0]
 check(game.receive_external_item("loot",ammo_row.key) and game.state.get_item(ammo_uid).qty==19,"whole stack comes back with quantity and UID intact")
 game.active_container=game.GROUND_LOOT
 check(not game.can_store_container_item(uid),"ground pseudo-container rejects deposit")
 game.active_container=bag.id;game.player_pos+=Vector2(200,0)
 check(not game.can_store_container_item(uid),"distant container rejects deposit")
 game.player_pos-=Vector2(200,0)
 check(game.store_container_item(uid,Vector2i(1,1),false,1),"deposit supports second page")
 game.save_game(false);check(game.load_game(),"container transaction survives reload")
 bag=game._find_object("transfer32");game.active_container=bag.id
 check(bag.contents.size()==1 and bag.contents[0].uid==uid and bag.contents[0].container_page==1,"enemy pack placement persists across full scene restore")
 # Values compare full carried equipment plus supplies, not just items tagged as found.
 game.open_base_panel("home");game.expedition.credits=10000000
 var entry_value:int=game.state.carried_value();game.deploy_raid("dam","normal")
 check(game.in_raid and game.raid_entry_value==entry_value and game.raid_entry_value_known,"deployment captures full actual carried value")
 var raid_id:String=game.raid_uid;game.save_game(false);game.load_game()
 check(game.raid_entry_value==entry_value and game.raid_uid==raid_id,"entry baseline persists through in-raid reload")
 var before_out:int=game.state.carried_value();game._finish_extraction()
 check(game.raid_report.net_value==before_out-entry_value and game.expedition.history[0].net_value==before_out-entry_value,"unchanged loadout extraction does not claim profit")
 game.deploy_raid("lab","normal");entry_value=game.raid_entry_value;var fee:int=game.raid_entry_fee
 var valuables:Dictionary=stash("glock17");var out:int=game.state.carried_value();game._finish_extraction()
 check(game.raid_report.net_value==out-entry_value-fee and game.raid_report.entry_fee==800,"net extracted value subtracts entry goods and fee")
 game.deploy_raid("dam","normal");entry_value=game.raid_entry_value;stash("glock17");game.return_after_death()
 check(game.raid_report.net_value==-entry_value and game.raid_report.carried_value==0,"death charges entry stake, not phantom lost looted profit")
 # Empty post-filter loot must stay empty, including when reopening searched containers.
 game.deploy_raid("dam","normal")
 var empty_box:Dictionary={"id":"empty_filter_fixture","type":"crate","pos":game.player_pos,"items":[],"loot_kind":"medical","looted":false}
 game._ensure_container_contents(empty_box)
 check(empty_box.contents.is_empty(),"empty filtered raid crate does not refill classic food and water")
 var held:Dictionary=game.state.get_equipped("weapon");var held_uid:String=str(held.uid)
 var deposit:Dictionary=game.world.add_loot_bag("equipped_transfer32",game.player_pos+Vector2(35,0),[],"装备互换包")
 game.active_container=deposit.id
 check(game.store_container_item(held_uid,Vector2i(0,0)) and game.state.get_equipped("weapon").is_empty(),"equipped weapon can be dragged directly into container")
 var held_row:Dictionary=game.external_items("loot")[0]
 check(game.receive_external_item("loot",held_row.key,Vector2i(-1,-1),false,"weapon") and game.state.get_equipped("weapon").uid==held_uid,"container weapon can be equipped directly on return")
 game.save_game(false)
 # Player deposits in a real NPC corpse bag must not be rewritten by NPC restrictions on load.
 var enemy:Dictionary=game.zombies[0];enemy.kind="gunner";enemy.health=0;enemy.loot_dropped=true
 var actual_bag_id:String="raid_bag_%d_%s"%[game.world_seed,str(enemy.id)]
 var npc_gun:Dictionary=game.state._entry("awm",1,5);npc_gun.upgrade=25;GameCatalog.normalize_enhancement(npc_gun)
 var corpse_bag:Dictionary=game.world.add_loot_bag(actual_bag_id,game.player_pos+Vector2(40,0),[npc_gun],"NPC与玩家混合物资")
 game.active_container=actual_bag_id
 var own:Dictionary=stash("scar_h");own.upgrade=100;GameCatalog.normalize_enhancement(own);own.attachments={"optic":"scope_8x"};own.weapon_skin=SkinCollection.preview_skin("scar_prism","diamond",.1)
 var own_uid:String=own.uid
 check(game.store_container_item(own_uid),"player top-tier gun deposits into actual NPC corpse bag")
 var own_ammo:Dictionary=stash("ammo_338",17);own_ammo.rarity=5;var own_ammo_uid:String=own_ammo.uid
 check(game.store_container_item(own_ammo_uid),"player ammo deposits into actual NPC corpse bag")
 check(game.load_game(),"mixed NPC bag reloads")
 corpse_bag=game._find_object(actual_bag_id)
 var own_after:Array=corpse_bag.contents.filter(func(item):return str(item.get("uid",""))==own_uid)
 var ammo_after:Array=corpse_bag.contents.filter(func(item):return str(item.get("uid",""))==own_ammo_uid)
 check(own_after.size()==1 and own_after[0].id=="scar_h" and own_after[0].upgrade==100 and own_after[0].rarity==6 and own_after[0].weapon_skin.variant=="diamond" and own_after[0].attachments.optic=="scope_8x","NPC restrictions never downgrade player-stored top gun")
 check(ammo_after.size()==1 and ammo_after[0].id=="ammo_338" and ammo_after[0].rarity==5 and ammo_after[0].qty==17,"NPC ammo conversion never rewrites player deposit")
 check(corpse_bag.contents.filter(func(item):return str(item.get("uid",""))==npc_gun.uid).all(func(item):return GameCatalog.items()[item.id].weapon_category!="elite"),"actual NPC generated high-tier gun corrected separately")
 game.save_game(false)
 var old_raid:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.save_path));old_raid.raid.erase("entry_value");old_raid.raid.erase("entry_value_known")
 save_json(game.save_path,old_raid)
 check(game.load_game() and not game.raid_entry_value_known,"legacy underway raid marks missing entry baseline unknown")
 game._finish_extraction()
 check(not game.raid_report.entry_value_known and not game.expedition.history[0].entry_value_known,"unknown historical baseline never fabricates net profit")
 var report:Dictionary={"version":"3.2.0","checks":checks,"failures":failures,"renderer":DisplayServer.get_name(),"directory":directory,"records":records,"formal_saves_touched":false}
 save_json("/tmp/integration32-results.json",report);print("INTEGRATION32 ",checks," checks, ",failures," failures")
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.queue_free();await process_frame;await process_frame;await create_timer(.2).timeout;quit(1 if failures else 0)
