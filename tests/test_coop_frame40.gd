extends SceneTree
var game
var checks:int=0
var failures:Array=[]
func _initialize():call_deferred("run")
func check(value:bool,label:String):
 checks+=1
 if not value:failures.append(label);push_error(label)
func run():
 var path:String="/tmp/homeward-frame40-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(path)
 game=load("res://main.tscn").instantiate();game.save_directory_override=path;root.add_child(game)
 await process_frame
 game.start_profile(1,false,"真实帧循环")
 game.coop_host({"port":27882,"name":"帧循环","secret":"frame40-test"});game.coop_set_ready(true);game.coop_start_raid()
 check(game.coop.phase=="raid","native process starts authority")
 game.hud.toggle_panel("pause")
 var before:float=game.raid_elapsed;var start:int=Time.get_ticks_msec()
 await create_timer(.6).timeout
 var actual:float=(Time.get_ticks_msec()-start)/1000.0;var elapsed:float=game.raid_elapsed-before
 check(elapsed>.4 and elapsed<actual*1.4,"pause menu keeps one authority clock running")
 game.focus_paused=true;before=game.raid_elapsed
 await create_timer(.4).timeout
 check(game.raid_elapsed-before>.25,"losing focus does not pause host")
 check(not game.load_game(),"F9 blocked while in room")
 check(not game._base_ready() and not game._skin_base_allowed(),"raid blocks account commerce")
 game.coop.finish_actor(1,true,"帧循环验证")
 await create_timer(.8).timeout
 check(game.coop.phase=="lobby" and not game.in_raid,"real frame ends fully settled room")
 game.coop_leave()
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.queue_free();await process_frame;await process_frame
 var f=FileAccess.open("/tmp/coop-frame40-results.json",FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures}));f.close()
 print("FRAME40 ",checks," ",failures);quit(0 if failures.is_empty() else 1)
