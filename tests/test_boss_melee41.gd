extends "res://tests/test_endgame_balance40.gd"
var folder:String="/tmp/homeward-boss41-"+str(OS.get_process_id())
func run():
 DirAccess.make_dir_recursive_absolute(folder)
 game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game);game.set_process(false);await process_frame
 game.start_mode("extraction",false);game.hud.close_panels();game.game_mode="extraction";game.paused=false;game.focus_paused=false
 for tier in ["normal","confidential","black","despair","no_return"]:
  var index:int=["normal","confidential","black","despair","no_return"].find(tier)
  var tuning:Dictionary=Raids.boss_pressure_adjustment(tier);var stats:Dictionary=Raids.combat_profile("boss",tier)
  check(is_equal_approx(stats.health_mult,float([1.15,1.35,1.65,1.75,1.85][index])*float(tuning.health)),tier+" exact new boss health factor")
  check(is_equal_approx(stats.boss_cooldown_mult,float([1,1,1,.78,.58][index])*float(tuning.cooldown)),tier+" exact new boss cooldown factor")
  check(is_equal_approx(stats.damage_mult,float([1,1.10,1.25,1.45,1.65][index])*1.1*float([1,1.05,1.15,1.25,1.40][index])*float(tuning.damage)),tier+" exact new boss damage factor")
  game.raid_tier=tier
  check(game._boss_warning(1.2,.75)>=.75 and game._boss_warning(1.5,1.0)>=1.0,tier+" readable warning floors")
  game._switch_raid_world("heaven",true)
  var saved:Dictionary=game._snapshot_zone();var expected:Dictionary={};var dead_set:bool=false
  for e in saved.enemies:
   if e.kind!="boss":continue
   expected[e.id]=e.max_health
   check(e.boss_health_schema==41,"new schema recorded")
   e.boss_health_schema=40;e.erase("boss_pressure_health");e.max_health/=float(tuning.health);e.health=e.max_health*.42
   if not dead_set:e.health=0;dead_set=true
  game._restore_zone(saved)
  for z in game.zombies:
   if z.kind!="boss":continue
   check(is_equal_approx(z.max_health,expected[z.id]),tier+" old 4.0 max HP upgraded exactly once")
   check(z.health==0 or is_equal_approx(z.health/z.max_health,.42),tier+" old wound fraction/death preserved")
  saved=game._snapshot_zone();game._restore_zone(saved)
  for z in game.zombies:
   if z.kind=="boss":check(is_equal_approx(z.max_health,expected[z.id]),tier+" second reload never multiplies again")
 # Natural final Boss +50 timing, live warning/damage/dodge and older schemas.
 test_actual_bosses()
 test_melee()
 var report:Dictionary={"checks":checks,"failures":failures,"natural_bosses":metrics.get("natural_bosses",{})}
 FileAccess.open(folder+"/results.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "));print("BOSS_MELEE41 ",checks," checks / ",failures.size()," failures ",folder)
 game.audio.set_process(false)
 for v in game.audio.voices+game.audio.music_players:v.stop();v.stream=null
 game.audio.music_cache.clear();game.audio.sounds.clear()
 # Let the headless audio mixer release playback resources before destroying nodes.
 await create_timer(.25).timeout
 game.queue_free();await process_frame;game=null;await create_timer(.25).timeout;quit(1 if not failures.is_empty() else 0)
func test_melee():
 game._switch_raid_world("harbor",true);game.raid_tier="normal";game.world.structures.clear();var arena:Vector2=clear_arena();game.operators.select("medic")
 for id in ["reaper_scythe","angel_sword"]:
  check(Catalog.items().has(id),id+" exists")
  if not Catalog.items().has(id):continue
  game.player_pos=arena;game.player_facing=Vector2.RIGHT;game.focus_paused=false;game.state.health=300;game.state.stamina=100;game.cooldown=0;game.reload_timer=0
  var item:Dictionary=game.state._entry(id,1,5);game.state.inventory=[item];game.state.equipped.weapon=item.uid;game.state.active_weapon_slot="weapon";game.zombies=[]
  for i in range(9):
   var z:Dictionary=enemy("zombie");z.pos=arena+Vector2.from_angle((i-4)*.17)*90;z.home=z.pos;z.health=100000;z.shield=0;game.zombies.append(z)
  var behind:Dictionary=enemy("zombie");behind.pos=arena-Vector2(80,0);behind.health=100000;behind.shield=0;game.zombies.append(behind)
  game._attack()
  var hits:int=game.zombies.filter(func(z):return z.health<100000).size()
  check(hits==int(Catalog.items()[id].melee_targets),id+" wide attack hits declared crowd limit")
  check(behind.health==100000,id+" does not hit behind arc")
  game.cooldown=0;game.state.stamina=100;game.world.structures.append({"type":"wall","pos":arena+Vector2(40,0),"rotation":1,"opened":false})
  var guarded:Dictionary=enemy("zombie");guarded.pos=arena+Vector2(85,0);guarded.health=100000;guarded.shield=0;game.zombies=[guarded];game._attack()
  check(guarded.health==100000,id+" wall blocks area melee")
  game.world.structures.clear()
