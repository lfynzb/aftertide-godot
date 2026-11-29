extends SceneTree
var game
var checks:int=0
var failures:Array=[]
var folder:String="/tmp/homeward-monkey41-"+str(OS.get_process_id())
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(label);push_error(label)
func activate():
 game.hud.close_panels();game.paused=false;game.focus_paused=false;game.state.health=game.state.max_health();game.operators.cooldown=0
 check(game.operators.activate(),"activate monkey")
func run():
 DirAccess.make_dir_recursive_absolute(folder)
 game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game);game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
 await process_frame
 game.start_profile(1,false,"猴哥测试");check(game.select_operator("monkey"),"third operator selectable")
 game.deploy_raid("dam","normal");activate()
 check(game.operators.player_concealed() and game.operators.decoy_active(),"clone and concealment active")
 check(game.operators.invisibility_remaining==5 and game.operators.decoy_remaining==8 and game.operators.cooldown==28,"specified duration and cooldown")
 check(not game.operators.blocks_sight(game.player_pos+Vector2(100,0),game.player_pos),"monkey does not create smoke geometry")
 check(not game.operators.activate(),"cooldown enforced")
 game.operators.tick(4.9);check(game.operators.player_concealed(),"concealment lasts nearly five seconds")
 game.operators.tick(.11);check(not game.operators.player_concealed() and game.operators.decoy_active(),"clone remains when stealth times out")
 game.operators.tick(3);check(not game.operators.decoy_active(),"clone expires after eight seconds")
 activate();var before=game.operators.decoy_health;game.operators.damage_decoy(20);check(game.operators.decoy_health==before-20,"decoy takes real finite damage")
 game.operators.damage_decoy(10000);check(not game.operators.decoy_active() and game.state.health==game.state.max_health(),"decoy destroyed separately from player")
 for action in [func():game._attack(),func():game._reload(),func():game._interact(),func():game.use_inventory_item("missing"),func():game.drop_inventory_item("missing"),func():game.take_nearby_drop(-1),func():game.receive_external_item("container","missing")]:
  activate();action.call();check(not game.operators.player_concealed(),"gameplay interaction breaks stealth");check(game.operators.decoy_active(),"interaction does not remove decoy")
 activate();var move:=InputEventKey.new();move.pressed=true;move.physical_keycode=KEY_W;game._unhandled_input(move);check(game.operators.player_concealed(),"movement preserves concealment")
 var tab:=InputEventKey.new();tab.pressed=true;tab.physical_keycode=KEY_TAB;game._unhandled_input(tab);check(not game.operators.player_concealed(),"opening backpack is interaction")
 activate();game.operators.tick(1.5);check(game.save_game(false),"active clone saved")
 check(game.load_game() and game.operators.selected_id=="monkey" and is_equal_approx(game.operators.invisibility_remaining,3.5) and is_equal_approx(game.operators.decoy_remaining,6.5),"reload preserves remaining duration and role")
 check(game.operators.cooldown>26 and game.operators.cooldown<27,"reload cannot reset ability cooldown")
 if DisplayServer.get_name()!="headless":
  game.hud.close_panels();game.player_pos=game._move(game.player_pos,Vector2(90,90),12);game.camera.position=game.player_pos-Vector2(45,45);game.camera.zoom=Vector2.ONE*2.2;game.hud.refresh(1)
  game.actors.queue_redraw();game.operators.queue_redraw();await create_timer(.3).timeout;RenderingServer.force_draw(false)
  root.get_texture().get_image().save_png(folder+"/monkey.png")
 game.in_raid=false;game.operators.reset_combat();check(not game.operators.decoy_active() and game.operators.invisibility_remaining==0,"return clears combat effects")
 game.operators.deserialize({"id":"weichong"});check(game.operators.selected_id=="weichong" and game.operators.decoy_remaining==0,"old operator save remains compatible")
 FileAccess.open(folder+"/result.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"folder":folder},"  "))
 print("MONKEY41 ",checks," checks / ",failures.size()," failures | ",folder)
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.audio.music_cache.clear();game.audio.sounds.clear();game.audio.set_process(false);await create_timer(.25).timeout;game.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
