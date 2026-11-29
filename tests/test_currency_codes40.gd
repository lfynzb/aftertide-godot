extends SceneTree
## Real main/settings/profile flow; only /tmp careers are created.
const NEW_CODES:Dictionary={"COIN40-200M":200000000,"COIN40-300M":300000000,"COIN40-500M":500000000,"COIN40-800M":800000000}
const OLD_CODES:Dictionary={"COIN32-MILLION":1000000,"COIN32-TENMILLION":10000000,"COIN32-HUNDREDMILLION":100000000,"COIN32-BILLION":1000000000}
class FailedSave:
	extends "res://scripts/save_io.gd"
	func write_json(_path:String,_data:Dictionary)->bool:return false
var game
var checks:int=0
var failures:Array=[]
var screenshots:Array=[]
var output_dir:String="/tmp/homeward-currency-codes40"
func _initialize():
	var args=OS.get_cmdline_user_args()
	for i in args.size():
		if args[i]=="--output-dir" and i+1<args.size():output_dir=args[i+1]
	call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("CURRENCY_CODES40 "+label)
func frame():
	game.hud.refresh(.25)
	for i in range(4):await process_frame
func node(name:String):return game.hud.modal.find_child(name,true,false)
func click(name:String)->bool:
	var control=node(name)
	if not control is BaseButton or control.disabled:return false
	control.pressed.emit();return true
func settings():
	game.hud.close_panels();game.hud.toggle_panel("settings");await frame()
func snapshot_file()->Dictionary:return JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
func capture(label:String):
	if DisplayServer.get_name()=="headless":return
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	await frame();root.warp_mouse(Vector2(5,5));await create_timer(.08).timeout;await RenderingServer.frame_post_draw
	var path:String=output_dir+"/40_"+label+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"screenshot "+label);screenshots.append(path)
func run():
	DirAccess.make_dir_recursive_absolute(output_dir)
	var save_dir:String=output_dir+"/isolated_"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(save_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=save_dir;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	var definitions:Dictionary=SkinCollection.currency_codes()
	check(definitions.size()==8 and SkinCollection.codes_defs().size()==32,"eight currency and twenty-four skin codes")
	for code in OLD_CODES:check(int(definitions[code].credits)==OLD_CODES[code],"old amount unchanged "+code)
	for code in NEW_CODES:check(definitions[code].kind=="currency" and int(definitions[code].credits)==NEW_CODES[code],"new native units "+code)
	# A legacy skin ledger gains new codes without changing old used flags.
	var legacy=SkinCollection.new();legacy.used_codes["COIN32-MILLION"]=true
	var stored:Dictionary=legacy.serialize()
	for code in NEW_CODES:stored.codes.erase(code)
	var migrated=SkinCollection.new();migrated.deserialize(stored)
	check(migrated.used_codes.get("COIN32-MILLION",false),"legacy used ledger retained")
	for code in NEW_CODES:check(migrated.codes.has(code) and not migrated.used_codes.get(code,false),"legacy profile receives unused new code "+code)
	var totals:Dictionary={}
	for slot in [1,2,3]:
		check(game.start_profile(slot,false,"金币验收%d"%slot)=="","create isolated slot "+str(slot));await settings()
		var initial:int=game.expedition.credits;var granted:int=0
		if slot==3:
			var writer=game.save_io;var before:String=FileAccess.get_file_as_string(game.save_path);game.save_io=FailedSave.new()
			var rejected:Dictionary=game.redeem_code("COIN40-800M")
			check(not rejected.ok and game.expedition.credits==initial and not game.expedition.skins.used_codes.get("COIN40-800M",false),"failed save rolls back balance and usage")
			check(FileAccess.get_file_as_string(game.save_path)==before,"failed save leaves bytes untouched");game.save_io=writer
		for code in NEW_CODES:
			node("SkinRedeemCode").text="  "+str(code).to_lower()+"  "
			check(click("RedeemSkinCode"),"actual settings button slot%d %s"%[slot,code]);await frame();granted+=int(NEW_CODES[code])
			check(game.expedition.credits==initial+granted,"exact undivided award slot%d %s"%[slot,code])
			var disk:Dictionary=snapshot_file();check(int(disk.currency_version)==32 and int(disk.expedition.credits)==initial+granted and disk.expedition.skins.used_codes.get(code,false),"reward and used marker saved together slot%d %s"%[slot,code])
			check(not game.redeem_code(code).ok and game.expedition.credits==initial+granted,"repeat rejected slot%d %s"%[slot,code])
		if slot==1:
			for code in OLD_CODES:
				check(game.redeem_code(code).ok,"old reward still usable "+code);granted+=int(OLD_CODES[code])
			check(game.expedition.credits>2147483647 and game.expedition.credits==initial+granted,"combined balance exceeds signed32 without truncation")
		check(game.load_game() and game.expedition.credits==initial+granted,"save load keeps full amount slot"+str(slot));totals[slot]=game.expedition.credits
		for code in NEW_CODES:check(not game.redeem_code(code).ok,"repeat after load rejected slot%d %s"%[slot,code])
	check(game.start_profile(1,true)=="" and game.expedition.credits==totals[1],"other profiles did not change first balance")
	# Existing authenticated directory and temporary sandbox read the same catalog.
	game.hud.close_panels();game.hud.toggle_panel("coin_editor");await frame()
	check(node("OpenRedemptionCodes")==null,"code directory remains password protected")
	node("TestPassword").text="aftertide-dev";check(click("AuthenticateTest"),"existing test authentication button");await frame()
	check(click("OpenRedemptionCodes"),"open independent code directory");await frame()
	check(game.hud.modal.find_children("RedemptionCode_*","LineEdit",true,false).size()==8,"directory renders all eight currency codes")
	for code in NEW_CODES:check(node("CopyCode_"+code)!=null,"new code has copy control "+code)
	root.size=Vector2i(1280,800);await frame();await capture("currency_codes_formal")
	game.hud.close_panels();game.hud.toggle_panel("coin_editor");await frame();check(click("OpenTestSandbox"),"open actual temporary test mode");await frame()
	check(game.test_sandbox_active(),"temporary sandbox active")
	game.hud.close_panels();game.hud.toggle_panel("coin_editor");await frame();check(click("OpenRedemptionCodes"),"test mode directory opens");await frame()
	for code in NEW_CODES:check(node("CopyCode_"+code)!=null and game.redemption_codes().any(func(row):return row.code==code and row.used),"test directory uses formal profile code ledger "+code)
	root.size=Vector2i(1024,768);await frame();await capture("currency_codes_test")
	game.exit_test_sandbox();await frame();check(game.expedition.credits==totals[1],"test directory does not alter formal money")
	var result={"checks":checks,"failures":failures,"new_codes":NEW_CODES,"existing_codes":OLD_CODES,"profile_totals":totals,"native":DisplayServer.get_name()!="headless","screenshots":screenshots,"formal_saves_touched":false,"save_directory":save_dir}
	var file=FileAccess.open(output_dir+"/currency-codes40-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
	print("CURRENCY_CODES40 ",checks," checks / ",failures.size()," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures.size()>0 else 0)
