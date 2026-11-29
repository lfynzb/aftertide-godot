extends SceneTree
## Actual offline UI + disk recovery; never opens an ENet socket or writes formal saves.
const Journal=preload("res://scripts/net/coop_journal.gd")
var game
var checks:int=0
var failures:Array=[]
var folder:String="/tmp/homeward-coop-disabled40-"+str(OS.get_process_id())
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("COOP_DISABLED40 "+label)
func frame():
	for i in range(3):game.hud.refresh(.25);await process_frame
func same(a,b)->bool:return JSON.stringify(a)==JSON.stringify(b)
func disk()->Dictionary:return JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
func file_bytes()->String:return FileAccess.get_file_as_string(game.save_path)
func no_transport(label:String):
	check(not game.coop.active() and game.coop.transport._peer==null and game.coop.transport._mode=="",label+" no peer or room")
	check(game.coop.transport.stats().sent==0 and game.coop.transport.stats().received==0,label+" no packets")
func run():
	DirAccess.make_dir_recursive_absolute(folder)
	check(not bool(ProjectSettings.get_setting("gameplay/multiplayer_enabled",true)),"shipping feature flag defaults off")
	game=load("res://main.tscn").instantiate();game.save_directory_override=folder;root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false);game.tutorial.set_process(false);await frame()
	check(game.start_profile(1,false,"关闭多人验收")=="","new isolated existing generation career")
	check("v40_r2" in game.save_path,"no new wipe or save namespace")
	check(not game.coop_available() and not game.hud.coop_ui.available(),"main and UI see disabled feature")
	game.open_base_panel("home");await frame()
	var nav=game.hud.modal.find_child("BaseNav_coop",true,false)
	check(nav is Button and nav.disabled and (nav.text.contains("暂停") or nav.text.contains("维护")),"lobby coop navigation visibly disabled")
	game.open_base_panel("deploy");await frame()
	for name in ["CoopCreateEntry","CoopJoinEntry"]:
		var entry=game.hud.modal.find_child(name,true,false)
		check(entry is Button and entry.disabled,"map entry disabled "+name)
	var solo=game.hud.modal.find_child("CoopSolo",true,false)
	check(solo is Button and not solo.disabled,"solo map entry remains available")
	game.hud.coop_ui.open("join");await frame()
	check(game.hud.base_ui.tab=="deploy" and game.hud.status_text.contains("维护"),"programmatic UI open stays on solo map")
	game.open_base_panel("coop");await frame()
	check(game.hud.modal.find_child("CoopConnect",true,false)==null and game.hud.modal.find_child("CoopBackSolo",true,false)!=null,"direct page has maintenance and solo return only")
	game.hud.modal.find_child("CoopBackSolo",true,false).pressed.emit();await frame()
	check(game.hud.base_ui.tab=="deploy","maintenance page returns to solo")
	var before:Dictionary=game.state.serialize();var bank:Dictionary=game.expedition.serialize();var raw:String=file_bytes()
	for mode in ["direct","relay"]:
		var config:Dictionary={"transport":mode,"address":"127.0.0.1","port":27340,"name":"disabled","secret":"disabled-feature","room_code":"disabled"}
		game.coop_host(config);no_transport(mode+" host")
		game.coop_join(config);no_transport(mode+" join")
		game.coop.connect_room(config,true);no_transport(mode+" session")
		check(game.coop._connect_transport(true)==ERR_UNAVAILABLE and game.coop._connect_transport(false)==ERR_UNAVAILABLE,mode+" raw connection helper blocked")
	game.coop_start_raid();no_transport("direct launch")
	check(not game.coop_snapshot().can_start and not game.coop_snapshot().enabled,"snapshot never advertises ready launch")
	check(same(game.state.serialize(),before) and same(game.expedition.serialize(),bank) and file_bytes()==raw,"rejected connection preserves career and save bytes")
	var old_revision:int=game.coop.revision
	for i in range(100):game.hud.coop_ui.poll(.25);game.coop.tick(.25)
	check(game.coop.revision==old_revision and not game.hud.coop_ui.team_card.visible and not game.hud.coop_ui.transition_card.visible,"disabled idle path has no matchmaking or modal work")
	check(not game.coop.transport.is_processing() and not game.hud.coop_ui.active() and not game.hud.coop_ui.preparation_locked() and game.hud.coop_ui._elapsed==0,"disabled HUD guards skip snapshots and transport has no frame polling")
	# A pre-start escrow from the previous build still restores gear and its fee.
	game.expedition.credits=250000;check(game.save_game(false),"baseline saved for pending recovery")
	var original:Dictionary=disk();var journal=Journal.new()
	var result:Dictionary=journal.prepare("disabled_prestart",game.save_path,original,original.state,2500)
	check(result.ok and disk().state.inventory.is_empty(),"prior-version prepared escrow fixture")
	check(game.load_game(),"disabled build still recovers pre-start pending")
	check(game.expedition.credits==250000 and game.state.inventory.size()==original.state.inventory.size(),"pre-start refund and carried gear restored")
	check(disk().coop_journal.pending.is_empty() and "disabled_prestart" in disk().coop_journal.aborted,"pre-start recovery committed and deduplicated")
	check(game.load_game() and game.expedition.credits==250000,"repeat loading never repeats pre-start refund")
	no_transport("pending recovery")
	# An already-started interrupted action uses the existing loss rule.
	check(game.start_profile(2,false,"已开始旧行动")=="","second isolated career")
	game.expedition.credits=500000
	game.expedition.warehouse.append(game.state._entry("scar_h",1,5))
	var warehouse:Array=game.expedition.warehouse.duplicate(true)
	check(game.save_game(false),"started-action baseline saved")
	original=disk();journal=Journal.new();result=journal.prepare("disabled_started",game.save_path,original,original.state,4000)
	check(result.ok and journal.mark_started("disabled_started",str(result.get("token",""))).ok,"old started escrow fixture")
	check(game.load_game(),"disabled build settles started interrupted action locally")
	check(game.expedition.credits==496000 and game.expedition.warehouse.size()==warehouse.size() and game.expedition.warehouse.map(func(e):return [e.uid,e.id,e.qty])==warehouse.map(func(e):return [e.uid,e.id,e.qty]),"started action retains account and warehouse; no duplicated fee refund")
	check(game.state.inventory.is_empty(),"failed raid returns without rescue gear")
	check(disk().coop_journal.pending.is_empty() and "disabled_started" in disk().coop_journal.applied,"started action recovery committed once")
	check(game.load_game() and game.expedition.credits==496000 and game.state.inventory.is_empty(),"repeat started recovery preserves empty inventory and credits")
	no_transport("started recovery")
	# Existing local career continues into and out of an ordinary single-player map.
	check(game.start_profile(1,true)=="","continue existing career after update")
	game.hud.close_panels();game.deploy_raid("dam","normal")
	check(game.in_raid and game.world.zone_id=="dam" and not game.zombies.is_empty(),"single-player deploy still builds a live map")
	check(not game.coop.active() and game.coop.transport._peer==null,"solo deployment does not use a socket")
	check(game.save_game(false) and game.load_game() and game.in_raid,"solo raid save and reload remain available")
	game._finish_extraction()
	check(not game.in_raid and game.world.zone_id=="base" and game.raid_report.get("success",false),"single-player extraction returns and settles normally")
	no_transport("solo end")
	var out={"checks":checks,"failures":failures,"directory":folder,"formal_saves_touched":false,"network_sockets_created":0,"save_namespace":"v40_r2","started_recovery":"failed raid clears carried gear, warehouse/account retained"}
	var f=FileAccess.open(folder+"/results.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "));f.close()
	print("COOP_DISABLED40 ",checks," checks / ",failures.size()," failures | ",folder)
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.audio.music_cache.clear();game.audio.sounds.clear()
	journal=null;game.queue_free();await process_frame;game=null
	# Headless frames can finish before the dummy audio mixer releases WAV playback.
	await create_timer(.25).timeout
	quit(0 if failures.is_empty() else 1)
