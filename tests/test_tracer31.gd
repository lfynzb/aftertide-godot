extends "res://tests/test_combat30.gd"
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-performance31/tracer")
	game=load("res://main.tscn").instantiate();game.save_directory_override="/tmp/homeward-performance31/tracer";root.add_child(game);game.set_process(false)
	game.start_mode("extraction",false);game.raid_tier="black";game._switch_raid_world("harbor",true);game.in_raid=true;game.hud.close_panels();center=find_clear()
	var z:Dictionary=setup20("brute",150);z.health=5000;z.max_health=5000
	var gun:Dictionary=gun_entry("awm");gun.weapon_skin={"id":"dragon","series":"awm_dragon","variant":"dragon","hidden":true,"wear":.28,"uid":"tracer31"}
	game.state.inventory=[gun];game.state.equipped.weapon=gun.uid;game.player_facing=Vector2.LEFT;game.cooldown=0
	var expected:Vector2=game.player_pos+Vector2(0,-12)+game.HeldWeaponVisual.muzzle_local(gun).rotated(PI)
	var expected_hit:Vector2=z.pos
	game._attack();var fx:Dictionary=tracer()
	check(fx.get("visual_from",Vector2.INF).distance_to(expected)<0.01,"clear distant shot starts at actual heldAWM muzzle")
	check(is_equal_approx(fx.pos.distance_to(game.player_pos),20),"legacy effectpos remains separate from the art anchor")
	check(fx.end==expected_hit and z.health<5000 and gun.ammo==9,"muzzle art does not alter original hit endpoint, actual damage or ammunition")
	z=setup20("brute",28);z.health=5000;z.max_health=5000;game.state.inventory=[gun];game.state.equipped.weapon=gun.uid;game.player_facing=Vector2.LEFT;game.cooldown=0;gun.ammo=10
	game._attack();fx=tracer()
	check((fx.visual_from-game.player_pos).dot(Vector2.LEFT)<=(fx.end-game.player_pos).dot(Vector2.LEFT),"near-target tracer never starts beyond its hit and points backwards")
	check(z.health<5000 and gun.ammo==9,"point-blank enemy still receives the physical hit")
	z=setup20("brute",150);z.health=5000;z.max_health=5000;game.state.inventory=[gun];game.state.equipped.weapon=gun.uid;game.player_facing=Vector2.LEFT;game.cooldown=0;gun.ammo=10
	game.world.structures=[{"type":"wall","pos":game.player_pos+Vector2(-40,0),"rotation":1}]
	game._attack();fx=tracer()
	check(game.world.is_walkable(fx.visual_from,2),"near-wall art anchor is clipped before solid cover")
	check(z.health==5000 and gun.ammo==9 and not game.world.is_walkable(fx.end,2),"near-wall shot still stops at the original physical wall sample and does not hurt target behind it")
	game.world.structures.clear();test_cosmetic_skin30()
	var result:Dictionary={"checks":checks,"failures":failures}
	FileAccess.open("/tmp/homeward-performance31/tracer/result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	for voice in game.audio.voices:voice.stop();voice.stream=null
	for voice in game.audio.music_players:voice.stop();voice.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free();await create_timer(.1).timeout
	print("TRACER31: ",JSON.stringify(result));quit(1 if failures else 0)
func tracer()->Dictionary:
	for effect in game.effects:
		if effect.kind=="tracer":return effect
	return {}
