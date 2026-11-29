extends SceneTree
## Four real main scenes communicate through ENet; files only coordinate test phases.
var game
var directory:String="/tmp/homeward-coop40-game"
var index:int=1
var port:int=27743
var host:bool=false
var checks:int=0
var failures:Array=[]
var started:int=0
var raid_id:String=""
var movement_origins:Dictionary={}
var movement_distances:Dictionary={}
var transitions:Array=[]
var previous_phase:String=""
var details:Dictionary={}
var saw_hit:bool=false
var saw_remote_reload:bool=false
var capture_native:bool=false
var transport_mode:String="direct"
var impaired:bool=false
var reconnect_trial:bool=false
var mixed_save_io:bool=false
var tick_samples:Array=[]
var frame_samples:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("COOP40 GAME: "+label)
func write_record(name:String,data:Dictionary):
	var file=FileAccess.open(directory+"/"+name+".json",FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(data));file.close()
func read_record(name:String)->Dictionary:
	var path:String=directory+"/"+name+".json"
	if not FileAccess.file_exists(path):return {}
	var data=JSON.parse_string(FileAccess.get_file_as_string(path));return data if data is Dictionary else {}
func wait_until(predicate:Callable,timeout:float=25.0)->bool:
	var deadline:int=Time.get_ticks_msec()+int(timeout*1000)
	var previous:int=Time.get_ticks_usec()
	while Time.get_ticks_msec()<deadline:
		await process_frame
		var now:int=Time.get_ticks_usec();var delta:float=clampf((now-previous)/1000000.0,.001,.1);previous=now
		game.clock+=delta
		var tick_started:int=Time.get_ticks_usec();game.coop.tick(delta)
		if game.coop.phase=="raid":tick_samples.append((Time.get_ticks_usec()-tick_started)/1000.0);frame_samples.append(delta*1000)
		if capture_native:
			game.focus_paused=false;game.paused=false;game.camera.position=game.player_pos;game.camera.zoom=Vector2.ONE*1.45;game.lighting.color=Color.WHITE;game.hud.refresh(delta);game.actors.queue_redraw()
		if game.hit_marker_timer>0:saw_hit=true
		if game.reload_timer>0:saw_remote_reload=true
		if game.coop.phase!=previous_phase:
			previous_phase=game.coop.phase;transitions.append({"phase":previous_phase,"ms":Time.get_ticks_msec()-started});print("PEER ",index," PHASE ",previous_phase," ",game.coop.error)
		if predicate.call():return true
	return false
func wait_seconds(seconds:float):
	var deadline:int=Time.get_ticks_msec()+int(seconds*1000)
	await wait_until(func():return Time.get_ticks_msec()>=deadline,seconds+2)
func all_records(prefix:String)->bool:
	for peer in range(1,5):
		if read_record(prefix+str(peer)).is_empty():return false
	return true
func add_item(id:String,equip:bool=false,quantity:int=1):
	check(game.state.add_item(id,quantity),"fixture inserts "+id)
	if equip:
		for entry in game.state.inventory:
			if entry.id==id:game.state.use_item(str(entry.uid));break
func run():
	started=Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--directory="):directory=arg.trim_prefix("--directory=")
		elif arg.begins_with("--index="):index=int(arg.trim_prefix("--index="))
		elif arg.begins_with("--port="):port=int(arg.trim_prefix("--port="))
		elif arg=="--capture":capture_native=true
		elif arg.begins_with("--transport="):transport_mode=arg.trim_prefix("--transport=")
		elif arg=="--impaired":impaired=true
		elif arg=="--reconnect":reconnect_trial=true
		elif arg=="--mixed-save-io":mixed_save_io=true
	host=index==1;DirAccess.make_dir_recursive_absolute(directory)
	game=load("res://main.tscn").instantiate();game.save_directory_override=directory+"/profile_%d"%index;DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game);game.set_process(false);await process_frame
	if mixed_save_io and not host:
		game.save_io.windows_semantics=true
		game.profiles.save_io.windows_semantics=true
		game.coop.journal.save_io.windows_semantics=true
	details.save_io_backend="windows_recovery" if game.save_io.windows_semantics else "posix_atomic"
	game.start_profile(1,false,"网络队员%d"%index);game.hud.close_panels();game.focus_paused=false;game.paused=false
	check(game.session_started and game.game_mode=="extraction","isolated fresh formal profile")
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	add_item("survey_pack",true);add_item("glock17",true);add_item("ammo_9mm",false,90);add_item("medkit",false,2)
	var gun:Dictionary=game.state.get_active_weapon();gun.ammo=17;gun.ammo_rarity=0
	for station in game.expedition.station_defs():game.expedition.stations[station]=true
	game.expedition.credits=1000000
	game.enhance_item(str(gun.uid))
	gun=game.state.get_active_weapon()
	var enhanced_uid:String=str(gun.uid);var enhanced_cap:int=int(gun.get("workshop_body_cap_nominal",0))
	check(int(gun.get("upgrade",0))==1 and enhanced_cap>0,"paid workshop enhancement commits before joining")
	game.operators.select("medic" if index==2 else "weichong")
	check(game.save_game(false),"fixture saved only in isolated profile")
	var settings:Dictionary={"transport":transport_mode,"address":"127.0.0.1","port":port,"name":"网络队员%d"%index,"secret":"homeward-coop40-test","operator_id":game.operators.selected_id}
	if impaired:game.coop.transport.configure_test_impairment(100,30,.10,4040+index)
	if host:
		game.coop_host(settings);check(await wait_until(func():return game.coop.phase=="lobby",12),"real host listens")
		write_record("host_ready",{"port":port,"room_code":game.coop_snapshot().room_code})
	else:
		if not await wait_until(func():return not read_record("host_ready").is_empty(),15):check(false,"host ready timeout");await finish();return
		settings.room_code=str(read_record("host_ready").get("room_code",""))
		game.coop_join(settings)
	if not await wait_until(func():return game.coop.phase=="lobby" and game.coop.members.size()==4,35):
		check(false,"four peers join actual room: "+game.coop.error);await finish();return
	check(game.coop.members.size()==4,"four distinct authenticated room members")
	game.coop_set_ready(true)
	if host:
		if not await wait_until(func():return game.coop_snapshot().can_start,15):check(false,"all four ready timeout");await finish();return
		game.coop_start_raid()
	if not await wait_until(func():return game.coop.phase=="raid",40):
		check(false,"actual world barrier timeout: "+game.coop.error);await finish();return
	raid_id=game.coop.raid_id
	check(game.in_raid and game.world.zone_id=="dam","all peers entered same actual dam world")
	check(game.coop.actors.size()==4 and game.coop.combat.team_multiplier==2.5,"four actors freeze 2.5 combat scaling")
	if host:check(not game.zombies.is_empty() and game.zombies.all(func(z):return z.get("coop_scale",0)==2.5),"every actual map enemy receives frozen four-player spawn scaling")
	check(game.coop.journal.pending().get("started",false),"local equipment escrow marked started")
	details.raid_id=raid_id;details.peer_id=game.coop.local_peer_id;details.spawn=[game.player_pos.x,game.player_pos.y]
	write_record("raid_ready_%d"%index,{"peer_id":game.coop.local_peer_id,"raid_id":raid_id})
	if capture_native:
		await wait_seconds(.4);capture_image("40_coop_squad")
	if host:
		check(await wait_until(func():return all_records("raid_ready_"),15),"all clients acknowledge real world")
		for id in game.coop.actors:
			movement_origins[id]=game.coop.actors[id].player_pos;movement_distances[id]=0.0
		write_record("movement",{"start":Time.get_ticks_msec()})
	else:check(await wait_until(func():return not read_record("movement").is_empty(),15),"movement phase delivered")
	var move_start:int=Time.get_ticks_msec()
	await wait_until(func():
		var elapsed:float=(Time.get_ticks_msec()-move_start)/1000.0
		var direction:float=1.0 if int(elapsed)%2==0 else -1.0
		game.coop.test_input={"move":[direction,0],"aim":[1,0],"fire":false,"aiming":false,"sprint":false}
		if host:
			for id in game.coop.actors:movement_distances[id]=maxf(movement_distances[id],movement_origins[id].distance_to(game.coop.actors[id].player_pos))
		return elapsed>=10.0
	,13)
	game.coop.test_input={"move":[0,0],"aim":[1,0],"fire":false}
	if host:
		for id in movement_distances:check(float(movement_distances[id])>20,"real input moved canonical actor %d"%id)
		details.movement_distances=movement_distances
	else:check(game.coop._last_snapshot>60,"client receives successive real authority snapshots")
	check(game.state.health>0,"movement trial leaves local actor alive")
	write_record("movement_done_%d"%index,{"peer_id":game.coop.local_peer_id})
	await transactions_and_combat()
	if not game.in_raid or not game.coop.active_raid():
		check(false,"session remained in raid throughout transaction and combat phases");await finish();return
	if host:
		check(await wait_until(func():return all_records("movement_done_"),10),"movement completion barrier")
		var point:Dictionary=game.world.get_extraction_points("normal")[0]
		for z in game.zombies:z.stun=30;z.windup=0;z.phase=0;z.rush_left=0;z.charge_time=0
		game.projectiles.clear()
		for id in game.coop.actors:
			game.coop.with_actor(int(id),func():
				game.player_pos=game._safe_actor_point(point.pos+Vector2((int(id)-1)*12,0),12)
				game.hurt_timer=2.0
			)
		game.coop._send_snapshots();write_record("extract",{"pos":[point.pos.x,point.pos.y]})
	else:check(await wait_until(func():return not read_record("extract").is_empty(),15),"extraction fixture established by authority")
	await wait_seconds(1.2)
	game.coop.request_action("_interact",[])
	check(await wait_until(func():return game.coop.phase=="lobby" and not game.in_raid,25),"five second authority extraction settles and returns to base")
	check(game.coop.journal.pending().is_empty(),"local escrow cleared by actual receipt")
	var disk=JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	check(disk is Dictionary and raid_id in disk.get("coop_journal",{}).get("applied",[]),"receipt persisted once in personal journal")
	var raid_weapon_uid:String="%s_p%d_%s"%[raid_id,game.coop.local_peer_id,enhanced_uid.right(80)]
	check(disk.state.inventory.any(func(item):return str(item.uid)==raid_weapon_uid and int(item.get("workshop_body_cap_nominal",0))==enhanced_cap),"enhanced weapon resale provenance survives namespaced authority and extraction receipt")
	check(disk is Dictionary and disk.get("raid",{}).get("report",{}).get("success",false),"personal saved report confirms extraction")
	check(game.state.count_item("glock17")==1,"carried weapon returned without duplication")
	write_record("completed_%d"%index,{"ok":failures.is_empty()})
	if host:check(await wait_until(func():return all_records("completed_"),12),"all four personal settlements acknowledged")
	await finish()

func park_actors(point:Vector2):
	for id in game.coop.actors:
		game.coop.with_actor(int(id),func():
			game.player_pos=game._safe_actor_point(point+Vector2(0,(int(id)-1)*18),12);game.player_facing=Vector2.RIGHT;game.hurt_timer=1.5;game.cooldown=0
		)
	game.coop._send_snapshots()

func transactions_and_combat():
	var bag_id:String="coop40_test_shared"
	if host:
		check(await wait_until(func():return all_records("movement_done_"),10),"all peers begin inventory transactions together")
		for z in game.zombies:z.stun=90;z.windup=0;z.phase=0;z.rush_left=0;z.charge_time=0
		game.projectiles.clear()
		var point:Vector2=game.world.spawn_position+Vector2(0,-60);park_actors(point)
		var entry:Dictionary=game.state._entry("stellar_heart",1,5)
		var obj:Dictionary=game.world.add_loot_bag(bag_id,point+Vector2(35,0),[entry],"多人事务测试容器")
		var key:String=game._source_key(obj.contents[0]);game.coop._sync_world(true)
		write_record("loot_fixture",{"id":bag_id,"key":key})
	else:check(await wait_until(func():return not read_record("loot_fixture").is_empty(),12),"shared crate fixture is ready")
	var fixture:Dictionary=read_record("loot_fixture")
	check(await wait_until(func():return not game._find_object(bag_id).is_empty() and game.player_pos.distance_to(game._find_object(bag_id).pos)<140,12),"crate and canonical approach arrive through network")
	game.open_nearby_container(bag_id)
	check(await wait_until(func():return game.active_container==bag_id,8),"actual network open-container intent accepted")
	write_record("opened_%d"%index,{"id":game.coop.local_peer_id})
	if host:
		check(await wait_until(func():return all_records("opened_"),10),"four players open the same authoritative crate")
		write_record("take_go",{"go":true})
	else:check(await wait_until(func():return not read_record("take_go").is_empty(),10),"simultaneous take phase begins")
	game.receive_external_item("loot",str(fixture.key))
	var repeated:Dictionary={"kind":"intent","raid":raid_id,"request":game.coop._action_seq,"op":"receive_external_item","args":["loot",str(fixture.key),[-1,-1],false,""],"container":bag_id}
	if host:game.coop._execute_intent(game.coop.local_peer_id,repeated)
	else:game.coop._send(repeated,1)
	await wait_seconds(1.2);write_record("taken_%d"%index,{"id":game.coop.local_peer_id,"count":game.state.count_item("stellar_heart")})
	if host:
		check(await wait_until(func():return all_records("taken_"),10),"simultaneous take results synchronize")
		var total:int=0;var winner:int=0
		for id in game.coop.actors:
			var count:int=game.coop.actors[id].state.count_item("stellar_heart");total+=count
			if count>0:winner=int(id)
		check(total==1 and game._find_object(bag_id).contents.is_empty(),"one shared physical item has exactly one winner")
		check(game.coop.diagnostics.replays>=4,"all four repeated request IDs are rejected without duplication")
		write_record("transfer",{"winner":winner,"recipient":winner%4+1})
	else:check(await wait_until(func():return not read_record("transfer").is_empty(),10),"authority publishes transaction result")
	var transfer:Dictionary=read_record("transfer")
	check(game.state.count_item("stellar_heart")==int(game.coop.local_peer_id==int(transfer.winner)),"client personal inventory matches unique winner")
	if game.coop.local_peer_id==int(transfer.winner):
		for item in game.state.inventory:
			if item.id=="stellar_heart":game.store_container_item(str(item.uid));break
	check(await wait_until(func():return not game._find_object(bag_id).get("contents",[]).is_empty(),10),"winner returns its physical item through authoritative container transaction")
	if game.coop.local_peer_id==int(transfer.recipient):
		game.receive_external_item("loot",game._source_key(game._find_object(bag_id).contents[0]))
	await wait_seconds(1.2)
	check(game.state.count_item("stellar_heart")==int(game.coop.local_peer_id==int(transfer.recipient)),"second teammate receives returned item once")
	write_record("transfer_done_%d"%index,{"done":true})
	if reconnect_trial:await test_resume()
	if not game.in_raid or not game.coop.active_raid():return
	if host:
		check(await wait_until(func():return all_records("transfer_done_"),10),"bidirectional transfer barrier")
		for id in game.coop.actors:
			game.coop.actors[id].state.health=45;game.coop._send_self(int(id))
		write_record("medicine_go",{"go":true})
	else:check(await wait_until(func():return not read_record("medicine_go").is_empty(),10),"medicine fixture synchronized")
	check(await wait_until(func():return game.state.health<=45,8),"personal wounded HP confirmed by host")
	for item in game.state.inventory:
		if item.id=="medkit":game.use_inventory_item(str(item.uid));break
	check(await wait_until(func():return game.medicine_action.remaining>0,8),"remote medicine action starts on authority")
	check(await wait_until(func():return game.state.count_item("medkit")==1 and game.state.health>45,9),"actual timed medicine consumes one personal item and heals only its owner")
	game.coop.request_action("use_operator_skill",[])
	await wait_seconds(.6)
	check(game.operators.cooldown>0,"own skill cooldown is confirmed from host")
	if index==2:check(game.operators.smoke_remaining>0,"remote medic creates authoritative smoke")
	if capture_native:
		game.hud.close_panels();await wait_seconds(.2);capture_image("40_coop_smoke")
	write_record("medicine_done_%d"%index,{"done":true})
	if not game.in_raid or not game.coop.active_raid():return
	if host:
		check(await wait_until(func():return all_records("medicine_done_"),10),"all personal medicine and skills completed")
		var point:Vector2=game.world.spawn_position+Vector2(0,-60);park_actors(point)
		var target:Dictionary=game.zombies[0];target.kind="zombie";target.pos=point+Vector2(180,18);target.home=target.pos;target.health=1000;target.max_health=1000;target.shield=0;target.shield_max=0;target.loadout=[];target.stun=40;target.leashing=false
		check(game._line_clear(game.coop.actors[2].player_pos,target.pos),"real firing fixture has clear world LOS")
		game.coop.actors[2].state.get_active_weapon().ammo=1;game.coop._send_self(2);game.coop._send_snapshots()
		write_record("fire_go",{"shooter":2})
	else:check(await wait_until(func():return not read_record("fire_go").is_empty(),12),"shared enemy firing trial starts")
	await wait_seconds(.8);saw_hit=false;saw_remote_reload=false
	if game.coop.local_peer_id==2:game.coop.test_input={"move":[0,0],"aim":[1,0],"fire":true,"aiming":true}
	await wait_seconds(4.2);game.coop.test_input={"move":[0,0],"aim":[1,0],"fire":false}
	if game.coop.local_peer_id==2:
		check(saw_hit,"shooter receives server-confirmed actual enemy hit feedback")
		check(saw_remote_reload and game.state.ammo_available(game.state.get_active_weapon())<90,"empty remote magazine automatically reloads from its own reserve")
	else:
		check(game.state.get_active_weapon().ammo==17,"remote firing and auto reload never consume another player's magazine")
		check(not saw_hit,"server hit markers are private to the actual shooter")
	if host:check(game.zombies[0].health<1000,"remote bullets damage the actual shared authority enemy")
	write_record("combat_done_%d"%index,{"done":true})
	if host:check(await wait_until(func():return all_records("combat_done_"),10),"combat completion barrier")

func test_resume():
	if host:
		check(await wait_until(func():return all_records("transfer_done_"),10),"reconnect starts after inventory transactions commit")
		write_record("resume_go",{"go":true})
	else:check(await wait_until(func():return not read_record("resume_go").is_empty(),10),"resume phase starts")
	if index==4:
		var original_id:int=game.coop.local_peer_id;var token:String=game.coop.resume_token
		game.state.add_item("stellar_tear",1,5)
		write_record("resume_identity",{"peer_id":original_id})
		game.coop.transport._peer.disconnect_peer(1,false)
		check(await wait_until(func():return game.coop.phase=="disconnected",12),"real ENet peer interruption activates session reconnect")
		check(await wait_until(func():return game.coop.phase=="raid",25),"actual reconnect handshake restores shared raid")
		check(game.coop.local_peer_id==original_id and game.coop.resume_token==token and game.coop.raid_id==raid_id,"resume preserves original participant and journal token")
		check(game.state.count_item("stellar_tear")==0 and game.coop.actors.size()==4,"resume discards injected client inventory and does not spawn a fifth actor")
		write_record("resume_done",{"id":original_id})
	else:
		check(await wait_until(func():return not read_record("resume_done").is_empty(),35),"team continues through real client reconnection")
		if host:
			var id:int=int(read_record("resume_done").id)
			check(game.coop.actors.size()==4 and game.coop.actors[id].state.count_item("stellar_tear")==0 and game.coop.members[id].connected,"authority retains original inventory and fixed party during reconnect")

func finish():
	details.checks=checks;details.failures=failures;details.index=index;details.transitions=transitions;details.elapsed_ms=Time.get_ticks_msec()-started
	details.tick_cpu_ms=sample_summary(tick_samples);details.process_interval_ms=sample_summary(frame_samples)
	if game!=null:details.phase=game.coop.phase;details.error=game.coop.error;details.diagnostics=game.coop.diagnostics.duplicate(true);details.network=game.coop.transport.stats();details.transport_mode=transport_mode;details.impaired=impaired;details.reconnect_trial=reconnect_trial
	write_record("result_%d"%index,details)
	print("COOP40_GAME_PEER ",index," CHECKS ",checks," FAILURES ",failures)
	if game!=null:
		game.coop_leave()
		for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
		game.queue_free();await process_frame;await process_frame
		await create_timer(.25).timeout
	quit(0 if failures.is_empty() else 1)

func sample_summary(samples:Array)->Dictionary:
	if samples.is_empty():return {}
	var values:Array=samples.duplicate();values.sort()
	return {"samples":values.size(),"p50":values[int((values.size()-1)*.5)],"p95":values[int((values.size()-1)*.95)],"p99":values[int((values.size()-1)*.99)],"max":values[-1]}

func capture_image(name:String):
	# Keep the test's networking loop alive; waiting indefinitely for a background
	# macOS window to present would suspend this fixture's manual session tick.
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(directory+"/"+name+".png")
