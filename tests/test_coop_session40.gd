extends SceneTree
var game
var failed:Array=[]
var checks:int=0
func check(condition:bool,message:String):
 checks+=1
 if not condition:failed.append(message);push_error(message)
func _initialize():call_deferred("run")
func run():
 var dir:String="/tmp/homeward-session40";DirAccess.make_dir_recursive_absolute(dir)
 game=load("res://main.tscn").instantiate();game.save_directory_override=dir;root.add_child(game)
 await process_frame
 game.start_profile(1,false,"合作验证")
 check(game.session_started,"created profile")
 game.coop_host({"transport":"direct","port":27741,"name":"测试主机","secret":"coop-session-test"})
 check(game.coop.phase=="lobby","host lobby")
 game.coop_set_ready(true)
 check(game.coop_snapshot().can_start,"host ready")
 game.coop_start_raid()
 check(game.coop.phase=="raid","solo host raid begins")
 check(game.coop.actors.size()==1,"actor exists")
 check(game.in_raid,"raid world")
 check(game.coop.combat.team_multiplier==1.0,"one player scaling")
 check(not game.coop.journal.pending().is_empty(),"escrow pending")
 var obj:Dictionary={}
 for object in game.world.objects:
  if object.type=="crate" and not object.get("contents",[]).is_empty():obj=object;break
 check(not obj.is_empty(),"crate generated")
 game.player_pos=obj.pos;game.coop._flush_local();game.open_nearby_container(str(obj.id))
 check(game.active_container==str(obj.id),"open authoritative crate")
 var key:String=game._source_key(obj.contents[0]);var before:int=obj.contents.size()
 game.receive_external_item("loot",key)
 check(obj.contents.size()<before,"loot removed")
 var count:int=game.state.inventory.size();var last:int=game.coop._action_seq
 game.coop._execute_intent(1,{"kind":"intent","raid":game.coop.raid_id,"request":last,"op":"receive_external_item","args":["loot",key,[-1,-1],false,""],"container":str(obj.id)})
 check(game.state.inventory.size()==count,"duplicate action no items")
 game.coop.finish_actor(1,true,"测试撤离")
 check(game.coop._settled_local,"settlement committed")
 game.coop._check_end()
 check(game.coop.phase=="lobby" and not game.in_raid,"return to base")
 game.coop_leave()
 check(game.coop.phase=="offline","leave")
 game.queue_free();await process_frame
 var file=FileAccess.open("/tmp/session40-results.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failed}));file.close()
 print("SESSION40 ",checks," failures ",failed)
 quit(0 if failed.is_empty() else 1)
