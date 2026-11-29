extends "res://tests/test_balance06.gd"
func enemy_fixture(gun_id:String="akm")->Dictionary:
	var z:Dictionary=super.enemy_fixture(gun_id)
	var loadout:Array=[]
	for id in [gun_id,"ballistic_helmet","plate_carrier","armored_legs","expedition_pack","assault_rig"]:
		var entry:Dictionary=equipment(id,50);entry.ammo_rarity=5
		if game.state.catalog[id].kind=="gun":entry.ammo=int(GameCatalog.weapon_stats(entry).magazine)
		loadout.append(entry)
	z.loadout=loadout;z.health=150.0*float(game._combat_settings().health)*float(RaidCatalog.combat_profile("elite","no_return").health_mult);z.max_health=z.health
	return z
func outgoing(level:int)->float:
	configure_player(level)
	var enemy:Dictionary=enemy_fixture();var stats:Dictionary=game.state.weapon_stats()
	var damage:float=float(game._weapon_damage_roll(stats,5,0.999).damage)*(1+float(stats.crit_chance)*(float(stats.crit_damage)-1))
	game._sync_enemy_defense(enemy);enemy.shield=enemy.shield_max
	var elapsed:float=0;var ammo:int=int(stats.magazine)
	while enemy.health>0 and elapsed<90:
		game._hit_enemy(enemy,damage,5,"vest",float(stats.get("penetration_bonus",0)));ammo-=1
		if enemy.health<=0:break
		var step:float=float(stats.cooldown)
		if ammo<=0:step+=float(stats.reload);ammo=int(stats.magazine)
		elapsed+=step
		enemy.shield_delay=maxf(0,float(enemy.get("shield_delay",0))-step)
		if enemy.shield_delay<=0:enemy.shield=minf(float(enemy.shield_max),float(enemy.shield)+float(enemy.shield_regen)*step)
		game.effects.clear()
	return snappedf(elapsed,0.01)
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-balance11")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-balance11"
	root.add_child(game);game.set_process(false);game.hud.close_panels();game.session_started=true
	game.game_mode="extraction";game.world.zone_id="heaven";game.raid_tier="no_return";game.in_raid=false
	var metrics:Dictionary={"benchmark":"Heaven no-return elite, all equipment +50, AKM/red ammo vs player standard M4A1 armor at +50/+80/+100, mean crit and accurate fire; no affixes/chips/drugs","levels":{}}
	for level in [50,80,100]:
		metrics.levels[str(level)]={"incoming_one_20s":incoming(level,1,20),"incoming_five_20s":incoming(level,5,20),"incoming_six_20s":incoming(level,6,20),"outgoing_seconds":outgoing(level)}
	check(metrics.levels["100"].outgoing_seconds<metrics.levels["80"].outgoing_seconds and metrics.levels["80"].outgoing_seconds<metrics.levels["50"].outgoing_seconds,"higher-level offense beats the same heavily pressured elite faster")
	check(metrics.levels["100"].outgoing_seconds<30,"top-level standard weapon can break pressure shields and armor")
	check(metrics.levels["100"].incoming_six_20s.health<=0,"concentrated top-tier fire still threatens max-level standard gear")
	var z:Dictionary=enemy_fixture();game._sync_enemy_defense(z);z.shield=100;game.zombies=[z]
	game._hit_enemy(z,10,5);var after:float=z.shield;game._update_enemies(0.1)
	check(z.shield<=after and z.shield_delay>0,"taking damage pauses actual NPC shield regeneration")
	metrics.checks=checks;metrics.failures=failures
	FileAccess.open("/tmp/homeward-balance11/result.json",FileAccess.WRITE).store_string(JSON.stringify(metrics,"\t"))
	print("BALANCE11_METRICS: ",JSON.stringify(metrics))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.audio.sounds.clear();game.queue_free();await create_timer(0.1).timeout
	print("BALANCE11_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
