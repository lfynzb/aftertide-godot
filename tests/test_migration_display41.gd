extends SceneTree
const Settings=preload("res://scripts/user_settings.gd")
const FIXTURES="res://tests/fixtures/migration41/"
var game
var checks:int=0
var failures:Array=[]
var directory:String="/tmp/homeward-migration-display41-"+str(OS.get_process_id())
var originals:Dictionary={}
var report:Dictionary={}
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(label);push_error(label)
func frame():
 for n in 4:game.hud.refresh(.25);await process_frame
func filename(slot:int)->String:return "extraction_v40_r2"+("" if slot==1 else "_slot%d"%slot)+".json"
func canonical(value):return JSON.parse_string(JSON.stringify(value))
func normalized_items(values:Array,warehouse:bool=false,adapt_progression:bool=false)->Array:
 var result:Array=canonical(values)
 for item in result:
  if adapt_progression:GameCatalog.normalize_enhancement(item)
  item.erase("grid_x");item.erase("grid_y")
  if warehouse:item.raid_found=float(item.get("raid_found",0))
  if GameCatalog.items().get(str(item.get("id","")),{}).get("kind","")=="melee":
   for affix in item.get("affixes",[]):
    var old_id: String=str(affix.id)
    var replacement: String=str(GameCatalog.MELEE_LEGACY_AFFIXES.get(old_id,""))
    # Renamed equivalent melee effects keep their precise stored tier/value.
    if replacement!="" and GameCatalog.affixes()[old_id].stat==GameCatalog.affixes()[replacement].stat:affix.id=replacement
 return canonical(result) if adapt_progression else result
func retained_warehouse(expected:Dictionary)->Array:
 var item_uids:Dictionary={}
 for item in expected.warehouse:item_uids[item.uid]=true
 return game.expedition.warehouse.filter(func(item):
  if item_uids.has(item.uid):return true
  if item.id=="car_m4" and not expected.get("starter_car_claimed",false):return false
  return item.id not in ["car_upgrade_gold","car_upgrade_red"] or expected.get("racing_chip_gift_claimed",false)
 )
func retained_collection(key:String,expected:Dictionary)->Dictionary:
 var records:Dictionary=canonical(game.expedition.serialize()[key])
 if not expected.get("starter_car_claimed",false) and not expected[key].has("car_m4"):
  records.erase("car_m4")
 return records
func preserved(expected:Dictionary,label:String):
 check(game.expedition.credits==int(expected.expedition.credits),label+" coins retained")
 check(game.state.level==int(expected.state.level) and game.state.xp==int(expected.state.xp),label+" level and XP retained")
 var old_growth:Dictionary=expected.state.skills.duplicate()
 if not old_growth.has("carry"):old_growth.carry=0
 check(canonical(game.state.skills)==canonical(old_growth) and game.state.skill_points==int(expected.state.skill_points),label+" growth ranks and points retained")
 check(canonical(game.state.equipped)==expected.state.equipped,label+" equipped instance IDs retained")
 check(normalized_items(game.state.inventory)==normalized_items(expected.state.inventory),label+" carried instances and upgrade/affix/skin data retained")
 check(normalized_items(retained_warehouse(expected.expedition),true)==normalized_items(expected.expedition.warehouse,true,true),label+" warehouse instances retained within current affix bounds")
 var skins:Dictionary=canonical(game.expedition.skins.serialize())
 for key in ["instances","used_codes","selected","next_serial","account_seed"]:check(skins.get(key)==expected.expedition.skins.get(key),label+" skin ledger "+key+" retained")
 var expected_pools: Dictionary = canonical(SkinCollection.new().pools)
 expected_pools.merge(expected.expedition.skins.pools,true)
 check(skins.pools==expected_pools,label+" old skin counters retained and new pools start at zero")
 for key in ["collection_log","collection_discoveries"]:check(retained_collection(key,expected.expedition)==expected.expedition[key],label+" "+key+" retained")
 for key in ["history","ammo_targets"]:check(canonical(game.expedition.serialize().get(key))==expected.expedition.get(key),label+" "+key+" retained")
 check(game.expedition.station_defs().keys().all(func(id):return game.expedition.stations.get(id,false)),label+" all workshop services are available after migration")
func boot(folder:String):
 if is_instance_valid(game):
  for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
  game.audio.sounds.clear();game.audio.music_cache.clear();await create_timer(.25).timeout
  game.queue_free();await process_frame
 DirAccess.make_dir_recursive_absolute(folder)
 game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game)
 game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
 await frame()
func save_file(path:String,text:String):
 var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(text);f.close()
func capture(label:String):
 if DisplayServer.get_name()=="headless":return
 await frame();RenderingServer.force_draw(false)
 game.get_viewport().get_texture().get_image().save_png(directory+"/"+label+".png")
func run():
 DirAccess.make_dir_recursive_absolute(directory)
 for slot in [1,2,3]:
  var raw:String=FileAccess.get_file_as_string(FIXTURES+filename(slot));originals[slot]=raw;save_file(directory+"/"+filename(slot),raw)
 await boot(directory)
 for slot in [1,2,3]:
  var data:Dictionary=JSON.parse_string(originals[slot])
  check(game.start_profile(slot,true)=="","old release slot %d starts"%slot)
  preserved(data,"slot%d"%slot)
  check(FileAccess.get_file_as_string(game.save_path+".pre41.bak")==originals[slot],"slot%d byte-exact original backup"%slot)
  check(game.save_game(false),"slot%d save upgraded format"%slot)
  check(int(JSON.parse_string(FileAccess.get_file_as_string(game.save_path)).get("content_version",0))>=41,"slot%d persisted compatible content marker"%slot)
 await boot(directory)
 for slot in [1,2,3]:
  check(game.start_profile(slot,true)=="","restart continues slot%d"%slot)
  preserved(JSON.parse_string(originals[slot]),"restart%d"%slot)
  check(FileAccess.get_file_as_string(game.save_path+".pre41.bak")==originals[slot],"restart preserves first backup%d"%slot)
 # Missing historical wallet marker must never erase existing money or conceal it in slot UI.
 var absent_dir:String=directory+"/no_wallet_marker";DirAccess.make_dir_recursive_absolute(absent_dir)
 var without_marker:Dictionary=JSON.parse_string(originals[1]);without_marker.expedition.erase("wallet_reset_version")
 without_marker.expedition.collection_log={"stellar_tear":{"count":7,"first_raid":2,"tier":"topsecret"},"meme_nailong":{"count":3,"first_raid":11,"tier":"despair"}}
 without_marker.expedition.collection_discoveries={"stellar_tear":{"count":9,"first_raid":2,"tier":"topsecret"},"meme_nailong":{"count":4,"first_raid":11,"tier":"despair"}}
 save_file(absent_dir+"/"+filename(1),JSON.stringify(without_marker))
 await boot(absent_dir)
 check(int(game.profiles.slots()[0].coins)==int(without_marker.expedition.credits),"profile card shows old unmarked wallet")
 check(game.start_profile(1,true)=="","unmarked wallet loads")
 check(game.expedition.credits==int(without_marker.expedition.credits),"unmarked wallet is not reset")
 check(game.save_game(false) and game.load_game() and game.expedition.credits==int(without_marker.expedition.credits),"unmarked wallet migration idempotent")
 check(retained_collection("collection_log",without_marker.expedition)==canonical(without_marker.expedition.collection_log),"nonempty red and rainbow extraction counts survive reload")
 check(retained_collection("collection_discoveries",without_marker.expedition)==canonical(without_marker.expedition.collection_discoveries),"nonempty red and rainbow discovery counts survive reload")
 # An old content schema directly in the current directory still runs its migrations.
 # It is outside the cross-version import policy for a separate directory.
 var early_dir:String=directory+"/early40";DirAccess.make_dir_recursive_absolute(early_dir)
 save_file(early_dir+"/extraction_v40.json",originals[2])
 save_file(early_dir+"/"+filename(2),originals[2]);save_file(early_dir+"/extraction_v40_slot2.json",originals[1])
 save_file(early_dir+"/"+filename(3),"invalid-current-must-not-overwrite");save_file(early_dir+"/extraction_v40_slot3.json",originals[1])
 await boot(early_dir)
 var rows:Array=game.profiles.slots()
 check(not rows[0].exists and not FileAccess.file_exists(early_dir+"/"+filename(1)),"0.3 does not automatically import early 4.0")
 check(FileAccess.get_file_as_string(early_dir+"/extraction_v40.json")==originals[2],"early 4.0 source kept byte-exact")
 check(FileAccess.get_file_as_string(early_dir+"/"+filename(2))==originals[2],"existing valid current slot never overwritten")
 check(not rows[2].valid and FileAccess.get_file_as_string(early_dir+"/"+filename(3))=="invalid-current-must-not-overwrite","invalid current slot never silently overwritten")
 var only33:String=directory+"/only33";DirAccess.make_dir_recursive_absolute(only33);save_file(only33+"/extraction.json",originals[1])
 await boot(only33);check(not game.profiles.slots()[0].exists,"3.3 file not automatically imported")
 await boot(directory);check(game.start_profile(1,true)=="","return to migrated career for settings")
 var before:Dictionary=canonical(game.state.serialize());var bank:Dictionary=canonical(game.expedition.serialize())
 game.hud.toggle_panel("settings");await frame()
 var aspect:OptionButton=game.hud.modal.find_child("Setting_aspect",true,false)
 var resolution:OptionButton=game.hud.modal.find_child("Setting_resolution",true,false)
 check(aspect.item_count==4,"four desktop aspect ratio families")
 for i in aspect.item_count:
  var ratio:String=aspect.get_item_text(i);aspect.select(i);aspect.item_selected.emit(i)
  check(resolution.item_count==Settings.RESOLUTIONS[ratio].size(),ratio+" resolution list follows ratio")
  for n in resolution.item_count:check(resolution.get_item_metadata(n) in Settings.RESOLUTIONS[ratio],ratio+" item is configured size")
 aspect.select(0);aspect.item_selected.emit(0)
 var fourk:int=-1
 for i in resolution.item_count:
  if resolution.get_item_metadata(i)==Vector2i(3840,2160):fourk=i
 check(fourk>=0,"16:9 includes 3840x2160 4K")
 resolution.select(fourk);resolution.item_selected.emit(fourk)
 check(game.hud.settings_draft.window_size==Vector2i(3840,2160),"4K selection updates draft")
 check(canonical(game.state.serialize())==before and canonical(game.expedition.serialize())==bank,"editing display controls has no economic effects")
 var applied:String=game.apply_user_settings(game.hud.settings_draft)
 check(applied.contains("已应用") and game.user_preferences.values.window_size==Vector2i(3840,2160),"4K request is saved independent of monitor limits")
 var persisted:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.user_preferences.settings_path()))
 check(game.user_preferences.normalize(persisted).window_size==Vector2i(3840,2160),"4K survives preferences reload normalization")
 check(canonical(game.state.serialize())==before and canonical(game.expedition.serialize())==bank,"applying display settings leaves progress and wallet unchanged")
 check(game.get_window().content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"render viewport expands with desktop aspect ratio")
 for size in [Vector2i(1024,768),Vector2i(1920,1080)]:
  var request:Dictionary=game.settings_snapshot();request.window_size=size;request.ui_scale=1.0;game.apply_user_settings(request)
  game.hud.close_panels();game.hud.toggle_panel("inventory");await frame()
  check(game.hud.inventory_grid.get_global_rect().end.y<=game.get_viewport().get_visible_rect().end.y,"backpack fits "+str(size))
  await capture("migration_inventory_%dx%d"%[size.x,size.y])
  game.hud.close_panels();game.hud.toggle_panel("settings");await frame();await capture("settings_%dx%d"%[size.x,size.y])
 report={"checks":checks,"failures":failures,"directory":directory,"display":DisplayServer.get_name(),"formal_saves_touched":false,"multiplayer_tested":false,"legacy_fixture_source":"synthetic three slots created by previous shipped 4.0 PCK","physical_4k_render_verified":false}
 FileAccess.open(directory+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
 print("MIGRATION_DISPLAY41 ",checks," checks / ",failures.size()," failures | ",directory)
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.audio.music_cache.clear();game.audio.sounds.clear();await create_timer(.25).timeout
 game.queue_free();await process_frame;quit(1 if failures.size()>0 else 0)
