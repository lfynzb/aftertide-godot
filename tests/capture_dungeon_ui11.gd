extends "res://tests/test_ui_11.gd"
func dungeon_press(phrase:String)->bool:
	for button in game.dungeon.ui.root.find_children("*","Button",true,false):
		if phrase in button.text and not button.disabled:button.pressed.emit();return true
	return false
func dungeon_bounds(label:String)->void:
	var screen:Vector2=root.get_visible_rect().size
	check(game.dungeon.ui.content.get_global_rect().end.x<=screen.x+1,"dungeon content horizontal bounds "+label)
	for button in game.dungeon.ui.root.find_children("*","Button",true,false):
		var rect:Rect2=button.get_global_rect()
		check(rect.position.x>=0 and rect.end.x<=screen.x+1,"dungeon action fits "+button.text)
func dungeon_capture(label:String)->void:
	for dimensions in [Vector2i(1280,800),Vector2i(1440,900)]:
		if visual:root.size=dimensions
		await frame();dungeon_bounds(label);await capture(label)
func run()->void:
	test_dir="/tmp/homeward-dungeon-ui11-%d"%OS.get_process_id();DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	game.start_dungeon(false);await frame()
	check(game.dungeon.ui.root.visible,"dungeon camp is visible")
	await dungeon_capture("dungeon_camp")
	game.dungeon.meta.growth.arsenal=7;game.dungeon.meta.echoes=1500
	game.dungeon.ui.refresh();check(dungeon_press("开始新一轮"),"camp starts draft through real button")
	await frame();check(game.dungeon.phase=="draft" and game.dungeon.kit_choices.size()==3,"draft shows exactly three kits")
	for card in game.dungeon.ui.root.find_children("*","Control",true,false):
		if card.get_script()!=null and "entry" in card and not card.entry.is_empty():check(int(card.entry.rarity)==4,"draft weapon preview quality follows permanent growth")
	await dungeon_capture("dungeon_draft")
	check(dungeon_press("携此深入"),"draft choice enters combat")
	await frame();check(game.dungeon.phase=="combat" and game.dungeon.ui_mode=="","combat closes decision overlay")
	await both_sizes("dungeon_combat_hud")
	game.zombies.clear();game.dungeon.clear_floor();await frame()
	check(game.dungeon.ui_mode=="reward" and game.dungeon.rewards.size()==3,"reward is a separate three-choice screen")
	# Stress the deepest red-chip reward with all six independently rendered affixes.
	var chip:Dictionary=game.state._entry("plugin_damage",1,5)
	GameCatalog.normalize_plugin(chip)
	game.dungeon.rewards[0]={"type":"chip","entry":chip,"name":game.state.catalog[chip.id].name,"desc":"红色芯片 · 六条初始白色随机词条，可在工坊整颗洗练并锁定词条。"}
	game.dungeon.ui.refresh();await frame()
	check(chip.plugin_affixes.size()==6,"red reward shows all six affixes")
	await dungeon_capture("dungeon_rewards")
	check(dungeon_press("打开背包整理"),"reward lets player open bag")
	await frame();check(game.hud.panel_name=="inventory" and not game.dungeon.ui.root.visible,"bag temporarily hides reward overlay")
	await both_sizes("dungeon_reward_inventory")
	game.hud.close_panels();await frame()
	check(game.dungeon.ui.root.visible and game.dungeon.ui_mode=="reward","closing bag restores pending reward")
	check(dungeon_press("选择此奖励"),"reward selection action works")
	await frame();check(game.dungeon.phase=="portal","selected reward unlocks exit")
	game.dungeon.buffs.power=2
	var active:Dictionary=game.state.get_active_weapon()
	var preview:Dictionary=game.hud._preview_weapon_stats(active,game.state.catalog[active.id])
	check(is_equal_approx(float(preview.damage),float(game.player_weapon_stats().damage)),"inventory weapon preview includes current dungeon buffs")
	game.dungeon.open_status();await frame()
	await dungeon_capture("dungeon_status")
	print("DUNGEON_UI11_%s: %d checks"%["FAILED" if failed else "OK",checks])
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame
	quit(1 if failed else 0)
