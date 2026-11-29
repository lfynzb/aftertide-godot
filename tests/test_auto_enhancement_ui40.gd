extends SceneTree
## Real main/workshop/save integration; all files live in a process-specific /tmp directory.
const Catalog=preload("res://scripts/catalog.gd")
class FailingSaveIO:
	extends "res://scripts/save_io.gd"
	var fail:bool=false
	func write_json(path:String,data:Dictionary)->bool:
		if fail:return false
		return super.write_json(path,data)

var game
var checks:int=0
var failures:Array=[]
var shots:Array=[]
var folder:String="/tmp/homeward-auto-enhancement-ui40-"+str(OS.get_process_id())
var uid:String=""
var writer=FailingSaveIO.new()

func _initialize():call_deferred("run")
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures.append(label);push_error("AUTO_UI40 "+label)
func frame(count:int=3):
	for i in range(count):game.hud.refresh(.25);await process_frame
func equipped_level()->int:return int(game.state.get_item(uid).get("upgrade",-1))
func money()->int:return int(game.expedition.credits)
func disk()->String:return FileAccess.get_file_as_string(game.save_path)
func differences(before:Dictionary,after:Dictionary)->Array:
	var keys:Array=[]
	for key in before:
		if before[key]!=after.get(key):keys.append(key)
	return keys
func setup_item(level:int=19,id:String="scar_h"):
	game.stop_auto_enhancement("测试重置。",false)
	game.focus_paused=false;game.transitioning=false;game.in_raid=false;game.coop.phase="offline"
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.receive_and_equip({"id":id,"qty":1,"upgrade":level,"progression_version":1},"weapon")
	game.state.receive_and_equip({"id":"light_pack","qty":1,"upgrade":0,"progression_version":1},"backpack")
	game.state.health=game.state.max_health()
	uid=str(game.state.get_equipped("weapon").uid)
	game.expedition.credits=100000000
	for station in game.expedition.station_defs():game.expedition.stations[station]=true
	game.hud.base_ui.workshop_page="equipment";game.hud.base_ui.workshop_uid=uid
	game.open_base_panel("workshop")
	await frame()
func force_roll(success:bool, require_loss:bool=false)->void:
	var rate:float=game.expedition.cost_preview(game.state,uid).success_rate
	for counter in range(10000):
		var random=RandomNumberGenerator.new();random.seed=absi(uid.hash())+(counter+1)*130363+1101
		if (random.randf()<rate)==success and (not require_loss or random.randf()>=0.50):game.expedition._roll_counter=counter;return
	check(false,"find deterministic upgrade roll")
func start()->void:
	game.focus_paused=false
	var result:Dictionary=game.start_auto_enhancement(uid,bool(game.hud.base_ui.upgrade_protection.get(uid,false)))
	check(bool(result.ok),"start accepted in real workshop")
func tick(delta:float=.45):
	game._tick_auto_enhancement(delta);await frame()
func stop_button()->Button:return game.hud.base_ui.enhancement_auto
func screenshot(size:Vector2i):
	DisplayServer.window_set_size(size)
	await frame(8)
	game.focus_paused=false
	if not game.auto_enhancement.active:start()
	await frame(4)
	var button:Button=stop_button();var viewport:Rect2=game.get_viewport().get_visible_rect()
	var rect:Rect2=button.get_global_rect()
	check(button.is_visible_in_tree() and not button.disabled and viewport.encloses(rect),"Stop entirely visible at "+str(size)+" rect="+str(rect)+" viewport="+str(viewport))
	RenderingServer.force_draw(false)
	var path:String=folder+"/workshop-"+str(size.x)+"x"+str(size.y)+".png"
	var result:int=game.get_viewport().get_texture().get_image().save_png(path)
	check(result==OK,"native screenshot "+str(size));shots.append({"path":path,"window":str(size),"viewport":str(viewport),"stop_rect":str(rect)})

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false)
	await frame()
	check(game.start_profile(1,false,"自动强化 UI 回归")=="","isolated real profile starts")
	game.save_io=writer
	await setup_item()
	# LaunchServices activates a fresh macOS window asynchronously. Let that
	# initial focus transition settle before exercising the Start button.
	if DisplayServer.get_name()!="headless":
		await create_timer(.6).timeout
		root.grab_focus()
		await create_timer(.3).timeout
		game.focus_paused=false
		await frame()
	var base=game.hud.base_ui
	var expected:int=int(game.expedition.cost_preview(game.state,uid).credits)
	check(expected==363336,"SCAR +19 current price is exactly 363336; got "+str(expected))
	check(base.enhancement_quote.text.contains(game.hud._money(expected)),"next-cost label matches real price")
	var initial_money:int=money();var first_button:Button=stop_button();var first_button_id:int=first_button.get_instance_id()
	first_button.pressed.emit();await frame()
	check(game.auto_enhancement.active and money()==initial_money,"Start button does not charge immediately")
	check(stop_button().get_instance_id()==first_button_id and stop_button().text=="停止自动强化" and not stop_button().disabled,"same button becomes enabled Stop")
	await tick(.44);check(money()==initial_money and equipped_level()==19,"no charge before 0.45 seconds")
	await tick(.01)
	check(equipped_level()==20 and money()==initial_money-expected,"single actual SCAR transaction uses displayed exact price")
	check(stop_button().get_instance_id()==first_button_id,"Stop button survives price/level detail refresh")
	check(base.enhancement_status.text.contains("已执行 1 次") and base.enhancement_status.text.contains(game.hud._money(expected)),"progress shows committed attempts and actual paid amount")
	check(int(JSON.parse_string(disk()).expedition.credits)==money(),"each automatic attempt is saved to isolated disk")
	var before:int=money();stop_button().pressed.emit();await frame();await tick(10.0)
	check(not game.auto_enhancement.active and money()==before and stop_button().text=="开始自动强化","persistent Stop immediately prevents next attempt")
	check(stop_button().get_instance_id()==first_button_id,"Stop does not recreate its own button")

	await setup_item(0)
	var quote:int=game.expedition.cost_preview(game.state,uid).credits
	game.expedition.credits=quote;game.hud.rebuild_current_panel();await frame();start();await tick()
	check(money()==0 and not game.auto_enhancement.active and game.auto_enhancement.snapshot().attempts==1,"exactly one affordable attempt then stops")
	check(stop_button().disabled and stop_button().text=="开始自动强化" and base.enhancement_quote.text.contains("金币不足"),"zero balance leaves accurate stopped action and quote")

	await setup_item(80)
	force_roll(false,true);var previous_level:int=equipped_level();var previous_fee:int=game.expedition.cost_preview(game.state,uid).credits
	start();await tick()
	check(game.auto_enhancement.active and equipped_level() in [78,79],"unprotected failure drops one or two and automatic enhancement continues")
	var lower_fee:int=game.expedition.cost_preview(game.state,uid).credits
	check(lower_fee<previous_fee and base.enhancement_quote.text.contains(game.hud._money(lower_fee)),"failure immediately lowers displayed next fee")
	force_roll(true);before=money();await tick()
	check(money()==before-lower_fee,"next attempt pays actual downgraded-level fee")
	check(game.auto_enhancement.snapshot().failures==1 and game.auto_enhancement.snapshot().successes==1,"real failed and successful attempts counted separately")

	await setup_item(50)
	base.upgrade_protection[uid]=true
	game.expedition.warehouse.append(game.state._entry("protection_card",6,5))
	game.hud.rebuild_current_panel();await frame();force_roll(false);start();await frame()
	var protection=game.hud.modal.find_child("EnhancementProtection",true,false)
	check(is_instance_valid(protection) and protection.disabled,"protection cannot change during running sequence")
	await tick()
	check(equipped_level()==50 and not game.auto_enhancement.active and game.auto_enhancement.snapshot().cards_spent==6,"protected failure spends six cards and stops when cards exhausted")

	await setup_item(0);start();await frame()
	var backpack=game.hud.modal.find_child("WorkshopEquipped_背包",true,false)
	before=money();backpack.pressed.emit();await frame();await tick()
	check(not game.auto_enhancement.active and money()==before and base.workshop_uid!=uid,"selecting different equipped item stops without spending")
	await setup_item(0);start();before=money();game.hud.close_panels();await tick()
	check(not game.auto_enhancement.active and money()==before,"closing workshop stops before next attempt")
	await setup_item(0);start();game._on_focus_exited();await frame()
	check(not game.auto_enhancement.active and stop_button().text=="开始自动强化","focus-exit immediately stops and refreshes button")
	game._on_focus_entered();await tick()
	check(not game.auto_enhancement.active,"focus reentry does not resume automatically")
	await setup_item(0);start();base.navigate("collection");await tick()
	check(not game.auto_enhancement.active and base.tab=="collection","navigation to other base page stops")
	await setup_item(0);start();before=money();game.coop.phase="loading";await tick(0)
	check(not game.auto_enhancement.active and money()==before,"co-op loading invalidates before timer is due");game.coop.phase="offline"
	await setup_item(0);start();before=money();game.in_raid=true;await tick(0)
	check(not game.auto_enhancement.active and money()==before,"entering raid immediately invalidates scheduler");game.in_raid=false
	await setup_item(0);start();before=money();game.state.equipped.weapon="";await tick(0)
	check(not game.auto_enhancement.active and money()==before,"unequipped fixed UID cannot be charged")

	await setup_item(80)
	game.state.receive_and_equip({"id":"akm","qty":1,"upgrade":17,"progression_version":1},"secondary")
	game.state.active_weapon_slot="secondary";game.state.flags["auto_ui_sentinel"]="unchanged"
	var collectible:String=str(preload("res://scripts/raid_catalog.gd").collectibles().keys()[0])
	game.expedition.ammo_targets.weapon=77;game.expedition.collection_log[collectible]={"count":2,"first_raid":1,"tier":"normal"};game.expedition.pending_coins=37
	force_roll(false)
	check(game.save_game(false),"rollback fixture committed before forced disk failure")
	var old_disk:String=disk();var old_state:Dictionary=game.state.serialize();var old_economy:Dictionary=game.expedition.serialize()
	var state_id:int=game.state.get_instance_id();var economy_id:int=game.expedition.get_instance_id()
	writer.fail=true;start();await tick();writer.fail=false
	var state_diff:Array=differences(old_state,game.state.serialize());var economy_diff:Array=differences(old_economy,game.expedition.serialize())
	check(state_diff.is_empty(),"save-failure rolls back full state; changed keys="+str(state_diff))
	check(economy_diff.is_empty(),"save-failure rolls back full economy; changed keys="+str(economy_diff))
	check(disk()==old_disk,"failed save leaves exact disk bytes unchanged")
	check(state_id==game.state.get_instance_id() and economy_id==game.expedition.get_instance_id() and game.hud.state==game.state and base.state==game.state,"rollback preserves state identity and UI bindings")
	check(not game.auto_enhancement.active and game.auto_enhancement.snapshot().attempts==0 and game.auto_enhancement.snapshot().credits_spent==0,"unsaved attempt not counted or charged")
	writer.fail=true;game.enhance_item(uid,false);await frame();writer.fail=false
	check(differences(old_state,game.state.serialize()).is_empty() and differences(old_economy,game.expedition.serialize()).is_empty(),"single enhancement uses same full rollback on disk failure")
	check(disk()==old_disk,"failed single enhancement preserves exact disk bytes")

	await setup_item(99);force_roll(true);start();await tick()
	check(equipped_level()==100 and not game.auto_enhancement.active and stop_button().disabled,"maximum level stops and disables restarting")
	if DisplayServer.get_name()=="headless":
		await setup_item(0);start();game.set_process(true)
		await create_timer(1.2).timeout;game.set_process(false)
		var actual_attempts:int=game.auto_enhancement.snapshot().attempts
		check(actual_attempts>=2 and actual_attempts<=3,"production _process drives approximately two timed attempts in 1.2 seconds; got "+str(actual_attempts))
		game.stop_auto_enhancement();before=money();game.set_process(true)
		await create_timer(.6).timeout;game.set_process(false)
		check(money()==before and not game.auto_enhancement.active,"production _process never spends after Stop")
	await setup_item(0);start();await tick()
	check(game.start_profile(2,false,"独立的新旅程")=="","actual profile switch succeeds")
	check(not game.auto_enhancement.active and game.auto_enhancement.snapshot().attempts==0 and game.auto_enhancement.snapshot().uid=="","profile switch clears previous target and spend report")
	await setup_item(82)
	if DisplayServer.get_name()!="headless":
		for size in [Vector2i(1024,720),Vector2i(1280,800),Vector2i(1920,1080)]:await screenshot(size)
	var result:Dictionary={"checks":checks,"failures":failures,"directory":folder,"screenshots":shots,"formal_saves_touched":false,"display":DisplayServer.get_name()}
	var out=FileAccess.open(folder+"/results.json",FileAccess.WRITE);out.store_string(JSON.stringify(result,"  "));out.close()
	print("AUTO_ENHANCEMENT_UI40 ",checks," checks / ",failures.size()," failures | ",folder)
	game.stop_auto_enhancement("测试结束。",false)
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear();game.queue_free();await process_frame;game=null
	# Allow the dummy audio mixer to release playback before destroying the engine.
	await create_timer(.25).timeout
	quit(1 if failures.size()>0 else 0)
