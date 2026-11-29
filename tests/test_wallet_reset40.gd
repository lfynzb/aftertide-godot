extends SceneTree
## Actual main/profile migration, isolated files only. No formal save is inspected.
class FailedMigration:
	extends "res://scripts/save_io.gd"
	func write_json(_path:String,_data:Dictionary)->bool:return false
var game
var checks:int=0
var failures:Array=[]
var folder:String
func _initialize():
	print("WALLET_RESET40_RETIRED: superseded by the explicit fresh three-slot generation; run tests/test_profiles40.gd.")
	quit(0)
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("WALLET_RESET40 "+label)
func raw(path:String,data:Dictionary):
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(data));file.close()
func read(path:String)->Dictionary:return JSON.parse_string(FileAccess.get_file_as_string(path))
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func frame():
	game.hud.refresh(.25)
	for i in range(4):await process_frame
func run():
	folder="/tmp/homeward-wallet-reset40-"+str(OS.get_process_id());DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"钱包旧档夹具")=="","create isolated base fixture")
	game.state.set_auto_organize(false)
	game.state.level=17;game.state.xp=321;game.state.skill_points=11;game.state.skills={"health":2,"stamina":1,"speed":3,"recovery":4};game.state.health=game.state.max_health();game.state.stamina=game.state.max_stamina()
	var stored:Dictionary=game.state._entry("m4a1",1,2);stored.attachments={"optic":"red_dot","muzzle":"suppressor"};stored.ammo=11;stored.ammo_rarity=2;stored.favorite=true
	var sale:Dictionary=game.state._entry("medkit",2,0);game.expedition.warehouse.append_array([stored,sale]);game.expedition.revision+=1
	check(game.expedition.redeem_skin_code(game.state,"AK30-BLUE-VULCAN").ok and game.expedition.redeem_skin_code(game.state,"COIN32-MILLION").ok,"seed skin and previously used coin code")
	check(game.save_game(false),"save current fixture")
	var fixture:Dictionary=read(game.save_path);fixture.expedition.credits=900000000;fixture.expedition.erase("wallet_reset_version");fixture.erase("sale_value_version")
	var legacy_hashes:Dictionary={};var expected:Dictionary={}
	for slot in [1,2,3]:
		var old:Dictionary=fixture.duplicate(true);old.profile.slot=slot;old.profile.name="旧旅程%d"%slot
		expected[slot]=old;raw(game.profiles.legacy_path(slot),old);legacy_hashes[slot]=FileAccess.get_sha256(game.profiles.legacy_path(slot))
		if FileAccess.file_exists(game.profiles.path(slot)):DirAccess.remove_absolute(game.profiles.path(slot))
	game.session_started=false
	var previews:Array=game.profile_slots()
	for slot in [1,2,3]:
		check(previews[slot-1].valid and int(previews[slot-1].coins)==0,"old wallet preview shows zero slot"+str(slot))
		check(int(read(game.profiles.path(slot)).expedition.credits)==900000000,"preview does not rewrite migrated raw money slot"+str(slot))
		check(FileAccess.get_sha256(game.profiles.legacy_path(slot))==legacy_hashes[slot],"preview leaves legacy bytes intact slot"+str(slot))
	var balances:Dictionary={}
	for slot in [1,2,3]:
		check(game.start_profile(slot,true)=="","load old slot"+str(slot));await frame()
		var current:Dictionary=read(game.save_path);var old:Dictionary=expected[slot]
		if slot==1:raw(folder+"/first-loaded-inspection.json",{"old":old,"state":game.state.serialize(),"expedition":game.expedition.serialize()})
		check(game.expedition.credits==0 and int(current.expedition.credits)==0,"first load clears old wallet in memory and disk slot"+str(slot))
		check(int(current.expedition.wallet_reset_version)==ExpeditionState.WALLET_RESET_VERSION and int(current.sale_value_version)==GameCatalog.SALE_VALUE_VERSION,"both migration markers committed slot"+str(slot))
		check(same(current.state,old.state) and same(current.expedition.warehouse,old.expedition.warehouse) and same(current.expedition.skins,old.expedition.skins),"migration changes no gear warehouse skins or skills on disk slot"+str(slot))
		check(same(game.state.inventory,old.state.inventory) and same(game.state.equipped,old.state.equipped) and same(game.state.skills,old.state.skills),"loaded gear and growth preserved slot"+str(slot))
		check(same(game.expedition.warehouse,old.expedition.warehouse) and same(game.expedition.skins.used_codes,old.expedition.skins.used_codes) and game.expedition.skin_inventory().size()==1,"loaded warehouse skins used codes retained slot"+str(slot))
		check(FileAccess.get_sha256(game.save_path+".pre40_workshop.bak")==legacy_hashes[slot],"exact old backup retained slot"+str(slot))
		check(not game.redeem_code("COIN32-MILLION").ok and game.expedition.credits==0,"wallet reset does not regrant used old code slot"+str(slot))
		var reward:Dictionary=game.redeem_code("COIN40-200M");check(reward.ok and game.expedition.credits==200000000,"new code retains full amount after reset slot"+str(slot))
		var price:int=game.expedition.sale_value(game.expedition.warehouse[1]);game.sell_selected_items([str(game.expedition.warehouse[1].uid)])
		balances[slot]=200000000+price;check(game.expedition.credits==balances[slot],"new sale proceeds earned normally slot"+str(slot))
		check(game.save_game(false),"save new post-reset balance slot"+str(slot))
		for repeat in range(3):
			check(game.load_game() and game.expedition.credits==balances[slot],"post-reset repeated load does not clear or divide again slot%d #%d"%[slot,repeat])
		check(not game.redeem_code("COIN40-200M").ok and game.expedition.credits==balances[slot],"new code once after reload slot"+str(slot))
	# A failed migration cannot replace current live state or partially clear disk.
	var failed_path:String=folder+"/failure_old.json";raw(failed_path,fixture)
	var old_path:String=game.save_path;var live:Dictionary=game.state.serialize();var bank:Dictionary=game.expedition.serialize();var writer=game.save_io
	var original_hash:String=FileAccess.get_sha256(failed_path);game.save_path=failed_path;game.save_io=FailedMigration.new()
	check(not game.load_game(),"write failure aborts actual main migration")
	check(FileAccess.get_sha256(failed_path)==original_hash and int(read(failed_path).expedition.credits)==900000000,"failed migration preserves original disk bytes")
	check(same(game.state.serialize(),live) and same(game.expedition.serialize(),bank),"failed migration preserves current player and wallet")
	check(FileAccess.get_sha256(failed_path+".pre40_workshop.bak")==original_hash,"failed migration still leaves exact backup")
	game.save_io=writer;check(game.load_game() and game.expedition.credits==0,"restored writer retries migration once")
	game.save_path=old_path;check(game.load_game() and game.expedition.credits==balances[3],"original migrated slot unaffected by failed other file")
	# Existing current wallet markers are authoritative even if valuation needs migration.
	var valuation:Dictionary=read(old_path);valuation.erase("sale_value_version");valuation.expedition.credits=456789123
	var valuation_path:String=folder+"/value_only.json";raw(valuation_path,valuation);game.save_path=valuation_path
	check(game.load_game() and game.expedition.credits==456789123,"sale-value-only migration never clears a marked wallet")
	for slot in [1,2,3]:check(FileAccess.get_sha256(game.profiles.legacy_path(slot))==legacy_hashes[slot],"3.3 file remains byte-identical after all transactions slot"+str(slot))
	var report={"checks":checks,"failures":failures,"formal_saves_touched":false,"directory":folder,"profile_balances":balances,"wallet_reset_version":ExpeditionState.WALLET_RESET_VERSION,"sale_value_version":GameCatalog.SALE_VALUE_VERSION,"scope":"actual main load/profile copy, atomic write failure, 3 slots, re-redemption and earned-money persistence"}
	raw("/tmp/wallet-reset40-results.json",report);print("WALLET_RESET40 ",checks," checks / ",failures.size()," failures")
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(.15).timeout;quit(1 if failures.size()>0 else 0)
