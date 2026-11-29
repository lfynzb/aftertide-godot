extends SceneTree
const DIR="/tmp/homeward-balance06"
var game
var checks:int=0
var failures:int=0
var report_only:bool=false
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error("BALANCE06 FAIL: "+label)
func equipment(id:String,level:int)->Dictionary:
	var entry:Dictionary=game.state._entry(id,1,0)
	entry.upgrade=level;entry.rarity=mini(5,int(level/5));entry.progression_version=1
	entry.affixes=[];entry.plugins=[];GameCatalog.normalize_enhancement(entry)
	entry.affixes=[]
	return entry
func configure_player(level:int):
	game.state.inventory.clear();game.state.buffs.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	for pair in [["weapon","m4a1"],["secondary","glock17"],["helmet","ballistic_helmet"],["vest","plate_carrier"],["legs","armored_legs"],["backpack","expedition_pack"],["rig","assault_rig"]]:
		var entry=equipment(pair[1],level)
		entry.grid_x=-1;entry.grid_y=-1;entry.ammo_rarity=5
		if game.state.catalog[entry.id].kind=="gun":entry.ammo=int(GameCatalog.weapon_stats(entry).magazine)
		game.state.inventory.append(entry);game.state.equipped[pair[0]]=entry.uid
	game.state.health=100;game.state.shield=game.state.max_shield();game.hurt_timer=0
	game.state.tick(0,false,false);game.state.active_weapon_slot="weapon"
func enemy_fixture(gun_id:String="akm")->Dictionary:
	var loadout:Array=[]
	for id in [gun_id,"ballistic_helmet","plate_carrier","armored_legs","expedition_pack","assault_rig"]:
		var entry=equipment(id,25)
		entry.ammo_rarity=5
		if game.state.catalog[id].kind=="gun":entry.ammo=GameCatalog.weapon_stats(entry).magazine
		loadout.append(entry)
	var hp:float=150.0*float(game._combat_settings().health)*float(RaidCatalog.combat_profile("elite","black").health_mult)
	return {"id":"benchmark","kind":"elite","health":hp,"max_health":hp,"pos":game.player_pos+Vector2(150,0),"loadout":loadout,"loot_dropped":false,"alert":8.0,"stun":0.0,"cooldown":0.0,"windup":0.0,"home":game.player_pos+Vector2(150,0),"facing":Vector2.LEFT,"shot_dir":Vector2.LEFT,"path":[],"repath":0.0,"wander":0.0,"phase":0.0}
func incoming(level:int,count:int,horizon:float=10)->Dictionary:
	configure_player(level)
	var enemy=enemy_fixture()
	var stats:Dictionary=game._enemy_weapon_stats(enemy)
	var profile:Dictionary=game._enemy_combat_profile(enemy)
	var shot:float=game._enemy_bullet_damage(enemy,0.999)*(1.0+float(stats.crit_chance)*(float(stats.crit_damage)-1.0))
	var interval:float=game._enemy_shot_cooldown(enemy)+float(profile.aim_time)
	var next:float=float(profile.aim_time)
	var bullets:int=0
	var ammo:int=int(stats.magazine)
	var t:float=0
	var dt:float=1.0/120
	while t<horizon and game.state.health>0:
		game.state.tick(dt,false,false);game.hurt_timer=maxf(0,game.hurt_timer-dt)
		t+=dt
		if t+0.0001>=next:
			for n in range(count):
				# Deterministic hit distribution: 18% head, 62% chest, 20% leg.
				var selector:int=(bullets*37+n*17)%100
				var slot:String="helmet" if selector<18 else ("vest" if selector<80 else "legs")
				game._hurt_player(shot,5,slot,float(stats.get("penetration_bonus",0)))
			ammo-=1;bullets+=1
			if ammo<=0:
				ammo=int(stats.magazine)
				next+=maxf(float(profile.reload_time),float(stats.reload))+float(profile.aim_time)
			else:next+=interval
			game.effects.clear()
	return {"level":level,"attackers":count,"time":snappedf(t,0.01),"health":snappedf(game.state.health,0.01),"shield":snappedf(game.state.shield,0.01),"volleys":bullets,"single_shot_before_armor":snappedf(shot*game._combat_settings().damage,0.01)}
func outgoing(level:int)->float:
	configure_player(level)
	var enemy=enemy_fixture()
	var stats:Dictionary=game.state.weapon_stats()
	var damage:float=float(game._weapon_damage_roll(stats,5,0.999).damage)*(1.0+float(stats.crit_chance)*(float(stats.crit_damage)-1.0))
	game._sync_enemy_defense(enemy);enemy.shield=enemy.shield_max
	var t:float=0
	var ammo:int=int(stats.magazine)
	while enemy.health>0 and t<60:
		game._hit_enemy(enemy,damage,5,"vest",float(stats.get("penetration_bonus",0)))
		ammo-=1
		if enemy.health<=0:break
		if ammo<=0:t+=float(stats.reload);ammo=int(stats.magazine)
		else:t+=float(stats.cooldown)
		enemy.shield=minf(float(enemy.shield_max),float(enemy.shield)+float(enemy.shield_regen)*float(stats.cooldown))
		game.effects.clear()
	return t
func run():
	report_only="--report" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(DIR)
	game=load("res://main.tscn").instantiate();game.save_directory_override=DIR
	root.add_child(game);game.set_process(false);game.hud.close_panels()
	game.game_mode="extraction";game.session_started=true;game.world.zone_id="harbor";game.raid_tier="black";game.in_raid=false
	var r25=incoming(25,1,30)
	var r50_1=incoming(50,1)
	var r50_9=incoming(50,9)
	var r50_10=incoming(50,10)
	var ttk25=outgoing(25)
	var ttk50=outgoing(50)
	var metrics={"incoming_25_single":r25,"incoming_50_single":r50_1,"incoming_50_nine":r50_9,"incoming_50_ten":r50_10,"outgoing_ttk25":ttk25,"outgoing_ttk50":ttk50,"benchmark":"10s sustained accurate fire, black-harbor elite AKM +25, red ammo, standard armor; no chips/affixes/drugs; mean crit damage"}
	print("BALANCE06_METRICS: ",JSON.stringify(metrics))
	var output=FileAccess.open("/tmp/homeward06-balance.json",FileAccess.WRITE);output.store_string(JSON.stringify(metrics,"\t"));output.close()
	if not report_only:
		check(float(r25.time)/maxf(0.01,ttk25)>0.5 and float(r25.time)/maxf(0.01,ttk25)<2.0,"full +25 duels the toughest elite within comparable kill times")
		check(r50_9.health>0,"full +50 survives nine hardest gunmen for ten seconds")
		check(r50_10.health<=0,"ten accurate elite gunmen can defeat baseline +50 in the ten-second benchmark")
		check(ttk50<ttk25*0.65,"post-red enhancement continues improving attack power")
		check(float(r50_1.health)==100 and float(r50_1.shield)>300,"single elite barely threatens full +50")
	test_damage_pipeline()
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free()
	print("BALANCE06_RESULT: %d checks, %d failures"%[checks,failures])
	await create_timer(0.1).timeout
	quit(1 if failures else 0)
func test_damage_pipeline():
	configure_player(0)
	game.state.shield=0
	var hp:float=game.state.health
	for i in range(10):game._hurt_player(1,0,"vest")
	var one_hit:float=float(game._combat_settings().damage)*(1.0-game.state.armor_for_slot("vest",0))
	check(is_equal_approx(game.state.health,hp-one_hit*10),"all ten simultaneous bullets deal damage; no global bullet immunity")
	var normal:Dictionary=game._weapon_damage_roll({"damage":20,"crit_chance":0.25,"crit_damage":2.0},0,0.9)
	var critical:Dictionary=game._weapon_damage_roll({"damage":20,"crit_chance":0.25,"crit_damage":2.0},0,0.1)
	check(not normal.critical and critical.critical and critical.damage==normal.damage*2,"critical chance and critical damage are applied by real combat")
	configure_player(25);game.state.shield=10;game.state.health=100
	var spill:float=game.state.absorb_damage(14)
	check(spill==4 and game.state.shield==0,"shield absorbs first and excess damage spills to health")
	configure_player(50);game.state.shield=37
	var serialized:Dictionary=game.state.serialize()
	game.state.shield=game.state.max_shield();game.state.deserialize(serialized)
	check(is_equal_approx(game.state.shield,37),"save/load does not refill depleted shields")
