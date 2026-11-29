extends SceneTree

const Codes = preload("res://scripts/formal_item_codes.gd")
const Pets = preload("res://scripts/pet_catalog.gd")

class WriteFailure:
	extends "res://scripts/save_io.gd"
	var fail := true
	func write_json(path: String, data: Dictionary) -> bool:
		if fail:return false
		return super.write_json(path,data)

var checks := 0
var failures: Array[String] = []
var game

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:failures.append(label)

func run() -> void:
	var folder:=ProjectSettings.globalize_path("user://pet-code-qa-"+str(OS.get_process_id()))
	var fixtures_path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):folder=arg.trim_prefix("--profile=")
		if arg.begins_with("--fixtures="):fixtures_path=arg.trim_prefix("--fixtures=")
	DirAccess.make_dir_recursive_absolute(folder)
	var entries:=Codes.index()
	var bank:=ExpeditionState.new()
	var serials:=entries.keys().filter(func(s):return s.begins_with("pet."))
	check(serials.size()==20 and serials.size()==Pets.PETS.size(),"20 individual pet codes")
	for id: String in Pets.PETS:
		var row:Dictionary=entries.get("pet."+id,{})
		check(not row.is_empty() and row.kind=="pet" and row.group=="pet" and row.id==id and row.max==1,id+" individual /give registration")
		check(row.get("name","")==Pets.PETS[id][0] and str(row.get("desc","")).contains("兑换码"),id+" name and acquisition")
		check(not bank.owns_pet(id) and not bank.equip_pet(id),id+" starts locked")
		check(bank.grant_pet(id) and not bank.grant_pet(id) and bank.equip_pet(id),id+" unique entitlement")
		var copy:=ExpeditionState.new()
		copy.deserialize(bank.serialize())
		check(copy.owns_pet(id) and copy.equipped_pet==id,id+" saved pet")
	check(not bank.grant_pet("not_a_pet") and not bank.grant_pet(""),"unregistered rewards")
	check(not Codes.decode("FW01.not-a-signature.invalid").ok,"unsigned text rejected")
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.tutorial.set_process(false)
	await process_frame
	game.hud.toggle_panel("settings")
	check(game.hud.modal.find_child("SkinRedeemCode",true,false)==null,"intro has no redeem box")
	check(game.start_profile(1,false,"伙伴验证")=="","official profile created")
	open_form()
	check(game.hud.modal.find_child("RedeemSkinCode",true,false)!=null,"formal settings has redeem action")
	check(submit("FW01.invalid.invalid").contains("校验失败") and game.expedition.skins.used_codes.is_empty(),"reject forged code from settings")
	if not fixtures_path.is_empty():
		var fixtures=JSON.parse_string(FileAccess.get_file_as_string(fixtures_path))
		if fixtures is Dictionary and fixtures.get("pets",{}).size()==20:
			exercise_verified_codes(fixtures)
		else:check(false,"signed fixture file must provide 20 individual pets")
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.music_cache.clear()
	game.audio.sounds.clear()
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("PET_REDEMPTION_025 ",JSON.stringify({"checks":checks,"errors":failures,"signed_fixtures":not fixtures_path.is_empty()}))
	quit(0 if failures.is_empty() else 1)

func open_form() -> void:
	game.hud.close_panels()
	game.hud.panel_name="base"
	game.hud.toggle_panel("settings")

func submit(code: String) -> String:
	var field:=game.hud.modal.find_child("SkinRedeemCode",true,false) as LineEdit
	var button:=game.hud.modal.find_child("RedeemSkinCode",true,false) as Button
	var feedback:=game.hud.modal.find_child("FormalRewardStatus",true,false) as Label
	if field==null or button==null or feedback==null:return "missing redeem form"
	field.text=code
	button.pressed.emit()
	return feedback.text

func exercise_verified_codes(fixtures: Dictionary) -> void:
	var first:String=fixtures.pets.corgi
	var original_warehouse: Array=game.expedition.warehouse.duplicate(true)
	var coins: int=game.expedition.credits
	check(not Codes.decode(fixtures.two).ok and not Codes.decode(fixtures.unknown).ok,"even signed invalid quantities and ids rejected")
	var fields:=first.split(".")
	fields[2]=("A" if fields[2][0]!="A" else "B")+fields[2].substr(1)
	check(submit(".".join(fields)).contains("校验失败"),"signed code with changed signature")
	var io:=WriteFailure.new()
	game.save_io=io
	check(submit(first).contains("存档写入失败"),"refused write reported in formal settings")
	check(not game.expedition.owns_pet("corgi") and game.expedition.skins.used_codes.is_empty(),"ownership and nonce rolled back")
	io.fail=false
	for id: String in Pets.PETS:
		var code: String=fixtures.pets[id]
		check(submit(code).contains("已解锁"+str(Pets.PETS[id][0])) and game.expedition.owns_pet(id),id+" signed award from settings")
		check(submit(code).contains("已在本存档领取"),id+" same code cannot be claimed twice")
	check(game.expedition.skins.used_codes.size()==20,"20 signed codes consumed")
	check(submit(fixtures.another_corgi).contains("仍可使用") and game.expedition.skins.used_codes.size()==20,"different code for owned pet is preserved")
	check(game.expedition.warehouse==original_warehouse and game.expedition.credits==coins,"no duplicate warehouse item or credits")
	check(game.select_companion("corgi") and game.load_game(),"reload after equipping")
	for id: String in Pets.PETS:
		check(game.expedition.owns_pet(id),id+" survives reload")
	check(game.expedition.equipped_pet=="corgi" and not game.redeem_code(first).ok,"equipped pet and replay protection survive reload")
	check(game.start_profile(2,false,"伙伴另档")=="" and game.redeem_code(fixtures.another_corgi).ok,"unconsumed code works on another save")
