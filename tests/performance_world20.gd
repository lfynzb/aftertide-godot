extends "res://tests/capture_world20.gd"
class ImmortalGame:
	extends "res://scripts/main.gd"
	func _hurt_player(amount:float,ammo_tier:int=-1,hit_slot:String="vest",penetration_bonus:float=0,source_pos:Vector2=Vector2.INF):
		super._hurt_player(amount,ammo_tier,hit_slot,penetration_bonus,source_pos)
		state.health=state.max_health()
func run():
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-visual20")
	game=ImmortalGame.new();game.save_directory_override="/tmp/homeward-visual20/performance"
	root.add_child(game);game.set_process(false);game.start_mode("extraction",false);game.hud.close_panels()
	await benchmark20()
	await _close_capture()
