extends SceneTree
var game: Node
var results: Dictionary={}
func _initialize():call_deferred("run")
func run():
	game=load("res://main.tscn").instantiate()
	game.save_directory_override="/tmp/homeward-ui10-profile-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.save_directory_override)
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.hud.close_panels()
	var start: int=Time.get_ticks_usec()
	var offers: Dictionary=game.expedition.shop_offers()
	results.offer_count=offers.size();results.offers_ms=(Time.get_ticks_usec()-start)/1000.0
	print("PROFILE offers ",results)
	game.hud.base_ui.tab="shop";game.hud.base_ui.shop_page="buy"
	for filter in ["all","ammo","equipment","weapon","all"]:
		game.hud.base_ui.shop_filter=filter
		start=Time.get_ticks_usec()
		if game.hud.panel_name!="base":game.open_base_panel("shop")
		else:game.hud._rebuild_panel()
		var elapsed: float=(Time.get_ticks_usec()-start)/1000.0
		results["open_"+filter+"_ms"]=elapsed
		print("PROFILE shop ",filter," ",elapsed," ms nodes ",game.hud.modal.find_children("*","Control",true,false).size())
		await process_frame
	for i in range(1000):
		var item: Dictionary=game.state.inventory[0].duplicate(true);item.uid="profile_%d"%i
		game.expedition.warehouse.append(item)
	game.hud.base_ui.tab="warehouse"
	start=Time.get_ticks_usec()
	game.hud._rebuild_panel()
	results.warehouse_1000_open_ms=(Time.get_ticks_usec()-start)/1000.0
	results.warehouse_controls=game.hud.modal.find_children("*","Control",true,false).size()
	await process_frame
	start=Time.get_ticks_usec()
	game.hud.base_ui._set_warehouse_query("glock")
	results.warehouse_search_ms=(Time.get_ticks_usec()-start)/1000.0
	game.hud.base_ui.tab="shop"
	game.hud._rebuild_panel()
	await process_frame
	start=Time.get_ticks_usec()
	for i in range(100):game.hud._state_signature()
	results.signature_1000_rows_ms=(Time.get_ticks_usec()-start)/100000.0
	print("PROFILE signature 1000 warehouse entries ",results.signature_1000_rows_ms," ms each")
	start=Time.get_ticks_usec()
	game.hud.base_ui._set_shop_filter("ammo")
	results.local_filter_ms=(Time.get_ticks_usec()-start)/1000.0
	await process_frame
	var modal_id: int=game.hud.modal.get_instance_id()
	start=Time.get_ticks_usec()
	game.buy_base_item("glock17",1)
	game.hud.refresh(0.3)
	results.purchase_with_1000_warehouse_ms=(Time.get_ticks_usec()-start)/1000.0
	results.purchase_preserved_modal=game.hud.modal.get_instance_id()==modal_id
	var file=FileAccess.open("/tmp/homeward-ui10-profile-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"\t"));file.close()
	print("PROFILE_DONE ",results)
	for voice in game.audio.voices+game.audio.music_players:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame;await create_timer(0.2).timeout
	quit()
