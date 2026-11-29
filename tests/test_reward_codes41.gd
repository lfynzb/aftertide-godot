extends SceneTree
const Codes=preload("res://scripts/reward_codes.gd")
class FailingSave:
	extends "res://scripts/save_io.gd"
	var fail:bool=false
	func write_json(path:String,data:Dictionary)->bool:
		if fail:return false
		return super.write_json(path,data)
var checks:int=0
var failures:Array=[]
var game
var folder:String="/tmp/homeward-reward41-"+str(OS.get_process_id())
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error(label)
func run():
	for kind in ["currency","protection"]:
		for amount in [1,10,100,999,10000]:
			var reward:Dictionary=Codes.generate(kind,amount)
			check(reward.ok and reward.code.begins_with("GW41-") and reward.code.length()<180,"formatted code")
			var decoded:Dictionary=Codes.decode(reward.code)
			check(decoded.ok and decoded.kind==kind and decoded.amount==amount,"roundtrip reward")
			check(Codes.generate(kind,amount).code==reward.code,"same command has fixed code")
			check(Codes.decode(reward.code.to_lower().replace("-"," ")).key==reward.key,"canonical duplicate key")
			check(not Codes.decode(reward.code.left(-1)+("A" if reward.code.right(1)!="A" else "B")).ok,"mistyped code rejected")
	check(Codes.decode(Codes.generate("currency",2000000000).code).amount==2000000000,"20亿 no scale conversion")
	for kind in ["currency","protection"]:
		for value in [0,-1,2000000001]:check(not Codes.generate(kind,value).ok,"out-of-range reward rejected")
	for raw in ["get_coin_10000","baohuquan100","GW41-INVALID","GW41-"+"A".repeat(190),"", "GW41-🤔"]:check(not Codes.decode(raw).ok,"invalid plaintext or malformed input")
	for series in SkinCollection.series_defs():
		for variant in SkinCollection.series_defs()[series].variants:
			var code:Dictionary=Codes.generate("skin",0,series,variant)
			var reward:Dictionary=Codes.decode(code.code)
			check(reward.ok and reward.series==series and reward.variant==variant,"every registered skin encodes")
	check(not Codes.generate("skin",0,"akm_vulcan","diamond").ok,"wrong hidden skin rejected")
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1,false,"密语回归")=="","isolated profile")
	var coins:String=Codes.generate("currency",10000).code
	check(not game.generate_reward_code("currency",10000).ok,"generator requires developer authentication")
	check(game.authenticate_test_access("aftertide-dev"),"developer access")
	check(game.generate_reward_code("currency",10000).code==coins,"developer generates deterministic code")
	var balance:int=game.expedition.credits
	check(game.redeem_code(coins).ok and game.expedition.credits==balance+10000,"real main grants exact coins")
	check(not game.redeem_code(coins.to_lower().replace("-"," ")).ok,"alias cannot double redeem")
	check(game.load_game() and not game.redeem_code(coins).ok,"used code survives reload")
	var cards:String=Codes.generate("protection",101).code
	var before_cards:int=game.expedition.material_count(game.state,"protection_card")
	check(game.redeem_code(cards).ok,"protection grant")
	check(game.expedition.material_count(game.state,"protection_card")==before_cards+101,"cards delivered with exact quantity")
	check(game.expedition.warehouse.filter(func(e):return e.id=="protection_card").all(func(e):return e.qty<=50),"warehouse card stacks valid")
	check(game.load_game() and not game.redeem_code(cards).ok,"cards persist and cannot duplicate")
	var skin_code:String=Codes.generate("skin",0,"scar_prism","diamond").code
	var skin_count:int=game.expedition.skins.instances.size()
	check(game.redeem_code(skin_code).ok,"hidden skin redeemed")
	check(game.expedition.skins.instances.size()==skin_count+1 and game.expedition.skins.instances.back().wear<=.5 and game.expedition.skins.instances.back().hidden,"skin wear and hidden variant")
	check(game.load_game() and not game.redeem_code(skin_code).ok,"skin duplicate persists")
	var writer=FailingSave.new();game.save_io=writer
	var rejected:String=Codes.generate("protection",777).code
	var saved_state=game.state.serialize();var saved_bank=game.expedition.serialize();var raw:String=FileAccess.get_file_as_string(game.save_path)
	writer.fail=true;check(not game.redeem_code(rejected).ok,"write failure rejects reward")
	check(game.state.serialize()==saved_state and game.expedition.serialize()==saved_bank,"write failure rolls back inventory/economy/ledger")
	check(FileAccess.get_file_as_string(game.save_path)==raw,"failed grant keeps exact previous file")
	writer.fail=false;check(game.redeem_code(rejected).ok,"failed grant may retry")
	check(game.start_profile(2,false,"独立密语")=="" and game.redeem_code(coins).ok,"per-profile single use")
	game.in_raid=true;check(game.state.modification_locked,"raid lock follows active state")
	check(not game.redeem_code(Codes.generate("currency",111).code).ok,"no battle redemption")
	game.in_raid=false;check(not game.state.modification_locked,"return clears modification lock")
	game.authenticate_test_access("aftertide-dev")
	game.hud.toggle_panel("redemption_codes");await process_frame
	var kind:OptionButton=game.hud.canvas.find_child("RewardCodeKind",true,false)
	var amount:SpinBox=game.hud.canvas.find_child("RewardCodeAmount",true,false)
	var button:Button=game.hud.canvas.find_child("GenerateRewardCode",true,false)
	var output:TextEdit=game.hud.canvas.find_child("RewardCodeOutput",true,false)
	check(kind!=null and amount!=null and button!=null and output!=null,"actual developer generator rendered")
	if kind!=null:
		amount.get_line_edit().text="54321";button.pressed.emit();check(Codes.decode(output.text).amount==54321,"actual amount form")
		kind.select(1);kind.item_selected.emit(1);amount.get_line_edit().text="345";button.pressed.emit();check(Codes.decode(output.text).kind=="protection" and Codes.decode(output.text).amount==345,"actual card form")
		kind.select(2);kind.item_selected.emit(2);button.pressed.emit();check(Codes.decode(output.text).kind=="skin","actual skin form")
	if DisplayServer.get_name()!="headless":
		for size in [Vector2i(1024,720),Vector2i(1440,900)]:
			DisplayServer.window_set_size(size);await create_timer(.2).timeout;RenderingServer.force_draw(false)
			get_root().get_texture().get_image().save_png(folder+"/generator-"+str(size.x)+".png")
	var report={"checks":checks,"failures":failures,"folder":folder,"formal_saves_touched":false}
	FileAccess.open(folder+"/result.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print("REWARD41 ",checks," checks / ",failures.size()," failures | ",folder)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear();game.audio.set_process(false)
	await create_timer(.25).timeout;game.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
