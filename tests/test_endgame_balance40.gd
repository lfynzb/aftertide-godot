extends SceneTree
const Catalog=preload("res://scripts/catalog.gd")
const Raids=preload("res://scripts/raid_catalog.gd")
var game
var checks:int=0
var failures:Array=[]
var metrics:Dictionary={}
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(label);push_error("ENDGAME40 "+label)
func gear(id:String,level:int,quality:int=3)->Dictionary:
 var entry:Dictionary=game.state._entry(id,1,0);entry.upgrade=level;entry.progression_version=1;Catalog.normalize_enhancement(entry);entry.affixes=[]
 var slot:String=Catalog.items()[id].get("slot","")
 var pool:Array=["damage","fire_rate","crit_chance","crit_damage","penetration"] if slot=="weapon" else ["armor","shield","shield_regen","damage_reduction","resistance"] if slot in ["helmet","vest","legs"] else ["shield","shield_regen","damage_reduction","hauler","recovery"]
 for id2 in pool.slice(0,mini(5,int(level/10))):
  var d:Dictionary=Catalog.affixes()[id2];entry.affixes.append({"id":id2,"value":(float(d.min)+float(d.max))*.5*float(Catalog.AFFIX_QUALITY_SCALES[quality]),"rarity":quality})
 entry.grid_x=-1;entry.grid_y=-1;entry.ammo_rarity=5
 if slot=="weapon":entry.ammo=Catalog.weapon_stats(entry).magazine
 return entry
func player(level:int,quality:int=3):
 game.state.inventory.clear();game.state.buffs.clear();game.state.set_progression_mode("extraction");game.state.skills.health=20
 for slot in game.state.equipped:game.state.equipped[slot]=""
 for pair in [["weapon","scar_h"],["secondary","awm"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
  var entry:Dictionary=gear(pair[1],level,quality);game.state.inventory.append(entry);game.state.equipped[pair[0]]=entry.uid
 game.state.health=300;game.state.shield=game.state.max_shield();game.hurt_timer=0;game.state.shield_recharge_delay=0;game.state.active_weapon_slot="weapon"
func enemy(kind:String="elite",level:int=50)->Dictionary:
 var loadout:Array=[]
 if Raids.is_human(kind):
  for id in ["akm","ballistic_helmet","plate_carrier","armored_legs","expedition_pack","assault_rig"]:
   var entry:Dictionary=gear(id,level,0);entry.affixes=[];loadout.append(entry)
 var hp:float=float({"boss":262.5,"elite":150,"angel":115,"demon":130,"zombie":75,"brute":195}.get(kind,75))*float(game._combat_settings().health)*float(Raids.combat_profile(kind,game.raid_tier).health_mult)
 hp*=Raids.biological_health_multiplier(kind)
 if kind=="boss":hp*=1.15
 var z:Dictionary={"id":"balance40","kind":kind,"health":hp,"max_health":hp,"pos":game.player_pos+Vector2(150,0),"home":game.player_pos,"territory_radius":700,"boss_variant":"michael","loadout":loadout,"loot_dropped":false,"alert":8.0,"stun":0.0,"cooldown":0.0,"windup":0.0,"facing":Vector2.LEFT,"shot_dir":Vector2.LEFT,"path":[],"repath":0.0,"wander":0.0,"phase":0.0,"normal_loadout_checked":true}
 game._sync_enemy_defense(z);z.shield=z.shield_max;return z
func step_player(dt:float):
 game.state.tick(dt,false,false);game.hurt_timer=maxf(0,game.hurt_timer-dt);game.effects.clear()
func incoming(level:int,count:int=1,quality:int=3,kind:String="elite",cover:bool=false)->Dictionary:
 player(level,quality);var z:Dictionary=enemy(kind)
 var stats:Dictionary=game._enemy_weapon_stats(z);var profile:Dictionary=game._enemy_combat_profile(z)
 var human:bool=Raids.is_human(kind)
 var shot:float=game._enemy_bullet_damage(z,.999)*(1.0+float(stats.crit_chance)*(float(stats.crit_damage)-1.0)) if human else 35*float(profile.damage_mult)*1.12 if kind=="boss" else float(Raids.innate_profile(kind,game.raid_tier).melee)*float(profile.damage_mult)
 var interval:float=game._enemy_shot_cooldown(z)+float(profile.aim_time) if human else .8 if kind!="boss" else 1.4
 var next:float=float(profile.aim_time);var ammo:int=int(stats.magazine);var t:float=0;var shots:int=0;var dt:float=1.0/60
 while t<60 and game.state.health>0:
  step_player(dt);t+=dt
  if t+0.00001<next:continue
  next+=interval
  if not cover or fmod(t,6)<2:
   for n in range(count):
    game._hurt_player(shot,5 if human else -1,"helmet" if (shots*37+n*17)%100<18 else "vest",float(stats.get("penetration_bonus",0)) if human else 0);shots+=1
  ammo-=1
  if human and ammo<=0:next+=maxf(float(profile.reload_time),float(stats.reload));ammo=int(stats.magazine)
 return {"time":snappedf(t,.01),"health":snappedf(game.state.health,.01),"shield":snappedf(game.state.shield,.01),"shots":shots,"raw_hit":snappedf(shot*game._combat_settings().damage,.01),"cover":cover}
func outgoing(level:int,quality:int=3,kind:String="elite",enemy_level:int=50,template:Dictionary={})->float:
 player(level,quality);var z:Dictionary=enemy(kind,enemy_level) if template.is_empty() else template.duplicate(true);var stats:Dictionary=game.state.weapon_stats()
 var shot:float=float(game._weapon_damage_roll(stats,5,.999).damage)*(1.0+float(stats.crit_chance)*(float(stats.crit_damage)-1.0))
 var elapsed:float=0;var ammo:int=int(stats.magazine)
 while z.health>0 and elapsed<90:
  game._hit_enemy(z,shot,5,"vest",float(stats.penetration_bonus));ammo-=1
  if z.health<=0:break
  var dt:float=float(stats.cooldown)
  if ammo<=0:dt+=float(stats.reload);ammo=int(stats.magazine)
  elapsed+=dt;z.shield_delay=maxf(0,float(z.get("shield_delay",0))-dt)
  if z.shield_delay<=0:z.shield=minf(float(z.shield_max),float(z.shield)+float(z.shield_regen)*dt)
  game.effects.clear()
 return snappedf(elapsed,.01)
func test_recharge():
 player(50);game.state.absorb_damage(100)
 var depleted:float=game.state.shield
 check(is_equal_approx(game.state.shield_recharge_delay,2.4),"positive hit starts recharge cooldown")
 game.state.tick(1,false,false);check(is_equal_approx(game.state.shield,depleted),"no shield recovery during sustained damage window")
 var remaining:float=game.state.shield_recharge_delay;game.state.absorb_damage(0)
 check(is_equal_approx(game.state.shield_recharge_delay,remaining),"zero damage does not extend delay")
 var saved:Dictionary=game.state.serialize();game.state.deserialize(saved,"extraction")
 check(is_equal_approx(game.state.shield_recharge_delay,remaining) and is_equal_approx(game.state.shield,depleted),"save load preserves depleted shield and remaining delay")
 game.state.tick(1.5,false,false)
 check(is_equal_approx(game.state.shield,depleted+game.state.shield_regen()*.1),"long frame only recharges after remaining cooldown")
 var old:Dictionary=saved.duplicate(true);old.erase("shield_recharge_delay");game.state.deserialize(old,"extraction")
 check(game.state.shield_recharge_delay==0,"legacy state without cooldown still loads")
 player(50);game._hurt_player(10,5);var after_bullet:float=game.state.shield
 game._hurt_player(100,-1)
 check(game.state.shield<after_bullet,"gunfire no longer grants biological damage immunity")
 var after_contact:float=game.state.shield;game._hurt_player(100,-1)
 check(is_equal_approx(game.state.shield,after_contact),"same-frame overlapping contact still respects short grace")
 step_player(.46);game._hurt_player(100,-1)
 check(game.state.shield<after_contact,"continued melee contact damages again after grace")
 var high:Dictionary=enemy("elite",100)
 var armor:Dictionary=high.loadout[2].duplicate(true);game._enemy_armor_protection(armor,5,.2)
 check(high.loadout[2]==armor,"NPC mitigation never edits physical equipment or drop level")
func clear_arena()->Vector2:
 for y in range(500,3000,80):
  for x in range(500,4000,80):
   var point:Vector2=Vector2(x,y);var clear:bool=true
   for dy in range(-240,241,60):
    for dx in range(-240,361,60):
     if not game.world.is_walkable(point+Vector2(dx,dy),24):clear=false;break
    if not clear:break
   if clear:return point
 return Vector2(500,500)
func advance_projectiles(seconds:float):
 for i in range(ceili(seconds/.02)):
  game.hurt_timer=maxf(0,game.hurt_timer-.02);game._tick_projectiles(.02)
func test_actual_bosses():
 var actual:Dictionary={}
 for zone in ["hell","heaven"]:
  game.raid_tier="no_return";game.world_seed=42;game._switch_raid_world(zone,true);game.in_raid=false
  var variant:String="satan" if zone=="hell" else "michael";var boss:Dictionary={}
  for z in game.zombies:
   if z.kind=="boss" and z.boss_variant==variant:boss=z;break
  check(not boss.is_empty(),zone+" natural unique boss spawned")
  if boss.is_empty():continue
  game.player_pos=boss.home+Vector2(120,0)
  var purple_ttk:float=outgoing(50,3,"boss",50,boss)
  var red_ttk:float=outgoing(50,5,"boss",50,boss)
  check(purple_ttk>10 and purple_ttk<90 and red_ttk<=purple_ttk,variant+" natural defenses can be defeated at +50")
  actual[variant]={"health":boss.max_health,"shield":boss.shield_max,"purple50_ttk":purple_ttk,"red50_ttk":red_ttk}
  var old:Dictionary=game._snapshot_zone()
  var legacy_life:Dictionary={};var dead_id:String=""
  for e in old.enemies:
   if e.kind=="boss":e.boss_health_schema=2;e.max_health/=10.0*float(Raids.boss_pressure_adjustment(game.raid_tier).health);e.health=e.max_health*.41
   elif not Raids.is_human(str(e.kind)):
    e.erase("biological_health_schema");e.max_health/=5.0;e.health=e.max_health*.37
    if dead_id=="":dead_id=e.id;e.health=0
   legacy_life[e.id]={"health":e.health,"max":e.max_health,"mult":Raids.biological_health_multiplier(str(e.kind))*(float(Raids.boss_pressure_adjustment(game.raid_tier).health) if e.kind=="boss" else 1.0)}
  game._restore_zone(old)
  for z in game.zombies:
   var old_life:Dictionary=legacy_life[z.id]
   check(is_equal_approx(z.max_health,float(old_life.max)*float(old_life.mult)),"exact boss10/bio5/human1 old-life migration "+zone+str(z.id))
   check(is_equal_approx(z.health,float(old_life.health)*float(old_life.mult)),"wounds and dead state migrate proportionally "+zone+str(z.id))
  var dead:Array=game.zombies.filter(func(z):return z.id==dead_id)
  check(dead.size()==1 and dead[0].health==0,"dead biological enemy never revives "+zone)
  var upgraded:Dictionary=game._snapshot_zone();game._restore_zone(upgraded)
  for z in game.zombies:
   var e:Dictionary=upgraded.enemies.filter(func(v):return v.id==z.id)[0]
   check(is_equal_approx(e.max_health,z.max_health) and is_equal_approx(e.health,z.health),"enemy health migration applied only once "+zone+str(z.id))
 game._switch_raid_world("harbor",true);game.world.structures.clear();var arena:Vector2=clear_arena()
 for variant in ["satan","michael"]:
  game.world.zone_id="hell" if variant=="satan" else "heaven";game.raid_tier="no_return";player(50)
  game.player_pos=arena+Vector2(260,0);game.operators.reset_combat();game.projectiles.clear();var z:Dictionary=enemy("boss")
  z.pos=arena;z.home=arena;z.boss_variant=variant;z.attack_counter=0;z.territory_radius=900;game.zombies=[z]
  game._update_boss(z,.01,game._combat_settings())
  check(z.phase>=.75 and game.projectiles.is_empty(),variant+" maintains readable pre-cast warning")
  var warning:float=z.phase;game._update_boss(z,warning+.01,game._combat_settings())
  check(not game.projectiles.is_empty(),variant+" creates real damaging projectiles")
  var shots:Array=game.projectiles.duplicate(true);var shield:float=game.state.shield
  advance_projectiles(1.25)
  check(game.state.shield<shield and game.state.health>0,variant+" real skill damages +50 shield without oneshot")
  actual[variant].skill_damage=snappedf(shield-game.state.shield,.01);actual[variant].warning=warning
  player(50);game.player_pos=arena+Vector2.from_angle(.14)*260 if variant=="satan" else arena+Vector2(170,170)
  game.projectiles=shots.duplicate(true);shield=game.state.shield;advance_projectiles(1.25)
  check(is_equal_approx(game.state.shield,shield),variant+" visible gap or diagonal dodge avoids real skill")
 metrics.natural_bosses=actual
func validate_metrics():
 for map in ["dam","lab","harbor","hell","heaven"]:
  var rows:Dictionary=metrics[map]
  check(rows["100"].elite_ttk<rows["80"].elite_ttk and rows["80"].elite_ttk<rows["50"].elite_ttk,map+" offense continues improving beyond +50")
  check(rows["100"].one_elite.time>=rows["80"].one_elite.time and rows["80"].one_elite.time>rows["50"].one_elite.time,map+" higher armor still grants more survival")
  check(rows["50"].elite_ttk<20,map+" +50 can defeat armored elite without excessive TTK")
 var final:Dictionary=metrics.heaven
 check(final["50"].one_elite.time>5 and final["50"].one_elite.time<20,"final enemy pressures +50 without immediate kill")
 check(final["100"].three_elites.health<=0 and final["100"].three_elites.time>5,"concentrated endgame fire can defeat full +100")
 check(final.extra.purple50_cover.health>0 and final.extra.purple50_cover.time>=60,"taking cover allows a +50 player to recover and win repeated trades")
 check(final.extra.purple50_max_armor_ttk<45 and final.extra.purple50_max_armor_ttk>final["50"].elite_ttk,"extreme +100 NPC armor remains tougher but killable at +50")
 check(final.extra.red50_ttk<final["50"].elite_ttk and final.extra.red50_one.time>final["50"].one_elite.time,"better affixes still improve both damage and survival")
 for tier in ["normal","confidential","black","despair","no_return"]:
  var index:int=["normal","confidential","black","despair","no_return"].find(tier)
  for kind in ["elite","boss","demon","angel","zombie"]:
   var old:float=float([1.0,1.10,1.25,1.45,1.65][index])*(1.2 if kind=="elite" else 1.1 if kind=="boss" else 1)
   check(float(Raids.combat_profile(kind,tier).damage_mult)>=old,"damage was not reduced "+kind+tier)
 test_recharge();test_actual_bosses()
func run():
 var directory:String="/tmp/homeward-endgame40-"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(directory)
 game=load("res://main.tscn").instantiate();game.save_directory_override=directory;root.add_child(game);game.set_process(false);game.hud.close_panels();game.session_started=true;game.game_mode="extraction";game.in_raid=false
 for map in ["dam","lab","harbor","hell","heaven"]:
  game.world.zone_id=map;game.raid_tier="no_return" if map in ["hell","heaven"] else "black"
  var rows:Dictionary={}
  for level in [25,50,80,100]:
   rows[str(level)]={"one_elite":incoming(level),"three_elites":incoming(level,3),"elite_ttk":outgoing(level),"boss_ttk":outgoing(level,3,"boss")}
  metrics[map]=rows
 game.world.zone_id="heaven";game.raid_tier="no_return"
 metrics.heaven.extra={"red50_one":incoming(50,1,5),"red50_ttk":outgoing(50,5),"purple50_cover":incoming(50,1,3,"elite",true),"purple50_boss":incoming(50,1,3,"boss"),"purple50_angel":incoming(50,3,3,"angel"),"purple50_demon":incoming(50,3,3,"demon"),"purple50_max_armor_ttk":outgoing(50,3,"elite",100)}
 validate_metrics()
 print("ENDGAME40_METRICS ",JSON.stringify(metrics))
 var report:Dictionary={"checks":checks,"failures":failures,"metrics":metrics,"benchmark":"300 HP; SCAR-H/red ammo; 5 purple/red midpoint affixes at +50; no chips, no drugs; real hit/shield pipeline, accurate fire, stationary upper-bound incoming; cover rhythm 2s exposed/4s cover"}
 FileAccess.open(directory+"/results.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "));print("ENDGAME40_RESULT ",directory)
 for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
 game.queue_free();await process_frame;await process_frame;quit(0 if failures.is_empty() else 1)
