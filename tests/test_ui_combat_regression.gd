extends SceneTree
var game: Node
var visual: bool=false
var checks: int=0
var failed: bool=false
var test_dir: String
func _initialize() -> void:
	visual="--visual" in OS.get_cmdline_user_args()
	call_deferred("run")
func check(value: bool,label: String) -> void:
	checks+=1
	if not value:failed=true;push_error("UI05 FAIL: "+label)
func frame() -> void:
	game.hud.refresh(0.3)
	await process_frame
	await process_frame
func texts(phrase: String) -> bool:
	for node in game.hud.modal.find_children("*","Control",true,false):
		if (node is Label or node is Button) and phrase in node.text:return true
	return false
func press(phrase: String) -> bool:
	for node in game.hud.modal.find_children("*","Button",true,false):
		if phrase in node.text and not node.disabled:node.pressed.emit();return true
	return false
func bounds(label: String) -> void:
	var outer: Control=game.hud.modal.find_child("MainMenuSheet" if game.hud.panel_name=="intro" else "ModalSheet",true,false)
	var box: Rect2=outer.get_global_rect()
	var screen: Vector2=root.get_visible_rect().size
	check(box.position.x>=-1 and box.position.y>=-1 and box.end.x<=screen.x+1 and box.end.y<=screen.y+1,"window fit "+label+" "+str(box))
func page(tab: String) -> void:
	game.hud.base_ui.tab=tab
	if game.hud.panel_name!="base":game.open_base_panel(game.hud.base_ui.tab)
	else:game.hud.rebuild_current_panel()
	await frame()
	bounds(tab)
func uid(id: String,tier: int=-1) -> String:
	for item in game.state.inventory:
		if item.id==id and (tier<0 or int(item.rarity)==tier):return item.uid
	return ""
func add(id: String,tier: int=0,qty: int=1) -> String:
	check(game.state.add_item(id,qty,tier),"fixture item fits: "+id)
	return uid(id,tier)
func valuable(tier: int,cells: int=1) -> String:
	for id in RaidCatalog.collectibles():
		var item: Dictionary=RaidCatalog.collectibles()[id]
		if int(item.rarity)==tier and int(item.size[0])*int(item.size[1])==cells:return id
	return ""

var timings: Dictionary={}

func capture(label: String) -> void:
	if not visual:return
	for notification in game.hud.notifications:
		if is_instance_valid(notification.node):notification.node.queue_free()
	game.hud.notifications.clear()
	game.actors.queue_redraw()
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/06_"+label+".png")

func run() -> void:
	test_dir="/tmp/homeward-ui06-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=test_dir
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame()
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	check(not version.is_empty() and texts(version),"current main menu version")
	bounds("main menu")
	await capture("main_menu")
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=2000000000
	game.hud.base_ui.tab="shop"
	var start: int=Time.get_ticks_usec()
	game.open_base_panel(game.hud.base_ui.tab);game.hud.refresh(0.3)
	timings.open_shop_ms=(Time.get_ticks_usec()-start)/1000.0
	await frame()
	var ui=game.hud.base_ui
	var offers: Dictionary=ui._offers()
	check(ui.purchase_buttons.size()<=ui.SHOP_PAGE_SIZE,"shop renders at most one page")
	check(game.hud.modal.find_children("*","Control",true,false).size()<350,"shop node count bounded")
	bounds("shop all")
	await capture("shop_all")
	var modal_id: int=game.hud.modal.get_instance_id()
	var all_ids: Array=ui._filtered_offer_ids()
	var seen: Dictionary={}
	for index in range(ceili(float(all_ids.size())/ui.SHOP_PAGE_SIZE)):
		ui._set_shop_page(index)
		await frame()
		check(game.hud.modal.get_instance_id()==modal_id,"pagination preserves surrounding modal")
		for id in ui.purchase_buttons:seen[id]=true
	check(seen.size()==all_ids.size(),"every catalogue offer is reachable through pages")
	for id in GameCatalog.items():
		var data: Dictionary=GameCatalog.items()[id]
		if data.kind in ["plugin","attachment"] or data.get("shop_disabled",false) or data.get("medicine_loot_only",false):
			check(not offers.has(id),"loot-exclusive model stays out of the shop "+id)
		elif data.kind in ["gun","melee","equipment"]:
			check(offers.has(id),"shop offers model "+id)
			check(int(offers.get(id,{}).get("rarity",-1))==0,"model starts at white quality "+id)
	var gun_page: int=all_ids.find("glock17")/ui.SHOP_PAGE_SIZE
	ui._set_shop_page(gun_page)
	await frame()
	var quantity: SpinBox=game.hud.modal.find_child("PurchaseCount_glock17",true,false)
	quantity.value=3
	var button_id: int=ui.purchase_buttons.glock17.get_instance_id()
	ui.shop_list.get_parent().scroll_vertical=95
	await frame()
	var scroll_before: int=ui.shop_list.get_parent().scroll_vertical
	var count_before: int=game.expedition.warehouse.size()
	var coins: int=game.expedition.credits
	start=Time.get_ticks_usec()
	ui.purchase_buttons.glock17.pressed.emit()
	game.hud.refresh(0.3)
	timings.buy_refresh_ms=(Time.get_ticks_usec()-start)/1000.0
	await frame()
	check(game.expedition.warehouse.size()==count_before+3,"quantity purchase adds requested models")
	check(game.expedition.credits==coins-3*int(offers.glock17.price),"purchase charges quantity total")
	check(ui.purchase_buttons.glock17.get_instance_id()==button_id and game.hud.modal.get_instance_id()==modal_id,"purchase preserves row and modal nodes")
	check(int(quantity.value)==3,"purchase does not reset quantity")
	check(ui.shop_list.get_parent().scroll_vertical==scroll_before,"purchase keeps scroll position")
	var gun_uid: String=str(game.expedition.warehouse.back().uid)
	check(int(game.expedition.warehouse.back().upgrade)==0,"bought model is +0")
	start=Time.get_ticks_usec()
	ui._set_shop_filter("ammo")
	timings.local_filter_ms=(Time.get_ticks_usec()-start)/1000.0
	await frame()
	check(game.hud.modal.get_instance_id()==modal_id,"category switch preserves modal")
	for tier in range(6):check(ui._offers().has("ammo_9mm" if tier==0 else "ammo_9mm_r%d"%tier),"six ammunition tiers retained")
	await capture("shop_ammo")
	ui._set_shop_filter("all");ui._set_shop_page(gun_page)
	await frame()
	quantity=game.hud.modal.find_child("PurchaseCount_glock17",true,false)
	check(int(quantity.value)==3 and ui.shop_list.get_parent().scroll_vertical==scroll_before,"returning to page preserves quantity and scroll")
	if "--market-only" in OS.get_cmdline_user_args():
		for voice in game.audio.voices + game.audio.music_players:
			voice.stop()
			voice.stream = null
		game.audio.music_cache.clear()
		game.queue_free()
		await process_frame
		await process_frame
		print("MENU_MARKET_REGRESSION %s, %d checks" % ["FAILED" if failed else "OK", checks])
		quit(1 if failed else 0)
		return
	game.build_base_station("weapon_bench")
	game.build_base_station("armor_bench")
	game.build_base_station("recycler")
	game.retrieve_base_item(gun_uid);game.equip_weapon_slot(gun_uid,"weapon")
	ui.workshop_page="equipment";ui.workshop_uid=gun_uid
	await page("workshop")
	for level in range(1,51):
		game.enhance_item(gun_uid)
		var gun: Dictionary=game.expedition._find(game.state,gun_uid)
		if level%5==0:
			check(int(gun.upgrade)==level and int(gun.rarity)==mini(5,level/5),"five-level quality stage +%d"%level)
		if level%10==0:check(gun.affixes.size()==level/10,"ten-level affix unlock +%d"%level)
		if level==25:
			await frame()
			check(texts("+25 / 100") and not texts("已达强化上限"),"red quality continues beyond +25")
			await capture("workshop_red25")
	await frame()
	check(texts("+50 / 100") and texts("成功率"),"workshop displays high-level progression past50")
	check(texts("攻击词条池：") and texts("暴击率") and texts("射速"),"attack pool explicitly explains combat stats")
	var progress: ProgressBar=game.hud.modal.find_child("EnhancementProgress",true,false)
	check(progress.value==50 and progress.max_value==100,"progress bar matches new cap")
	var final_gun: Dictionary=game.expedition._find(game.state,gun_uid)
	check(final_gun.affixes.size()==5,"five maximum random affixes")
	final_gun.upgrade=100;GameCatalog.normalize_enhancement(final_gun)
	coins=game.expedition.credits
	game.enhance_item(gun_uid)
	check(game.expedition.credits==coins,"max-level click cannot spend money")
	bounds("attack workshop")
	await capture("workshop_max50")
	game.retrieve_base_item(gun_uid)
	game.equip_weapon_slot(gun_uid,"weapon")
	var vest_uid: String=add("vest",0)
	game.use_inventory_item(vest_uid)
	for i in range(30):game.enhance_item(vest_uid)
	ui.workshop_uid=vest_uid
	await page("workshop")
	check(texts("防御词条池：") and texts("护盾容量"),"armor uses defense affix pool")
	await capture("workshop_defense")
	add("plugin_shield");add("plugin_crit")
	game.hud.close_panels();game.hud.selected_uid=vest_uid;game.hud.toggle_panel("inventory")
	await frame()
	check(texts("护甲芯片"),"armor has defense chip controls")
	check(texts("对白弹") and texts("对红弹") and texts("护盾回复"),"armor detail shows actual defense and shield effects")
	check(texts("＋ 屏障储能芯片") and not texts("＋ 弱点分析芯片"),"armor hides attack-only chips")
	var maximum: float=game.state.max_shield()
	check(press("＋ 屏障储能芯片"),"defense chip can be installed through UI")
	await frame()
	check(game.state.max_shield()>maximum,"installed defense chip increases real shield capacity")
	game.hud._select_grid_item(gun_uid)
	await frame()
	check(texts("＋ 弱点分析芯片") and not texts("＋ 屏障储能芯片"),"weapon shows compatible attack chip")
	check(press("＋ 弱点分析芯片"),"attack chip install UI works")
	await frame()
	var actual: Dictionary=game.state.weapon_stats()
	var shown: Dictionary=game.hud._preview_weapon_stats(game.state.get_item(gun_uid),game.state.catalog.glock17)
	check(is_equal_approx(float(actual.crit_chance),float(shown.crit_chance)) and is_equal_approx(float(actual.damage),float(shown.damage)),"detail stats match shared actual combat calculation")
	check(texts("暴击率") and texts("攻速"),"detail exposes critical and firing-rate information")
	bounds("equipment and shield stats")
	await capture("character_attack")
	game.state.shield=game.state.max_shield()*0.55
	game.hud.close_panels()
	game.deploy_raid("dam","normal")
	await frame()
	check(game.hud.vitals.shield.label.get_parent().visible,"shield bar visible in extraction")
	check(is_equal_approx(game.hud.vitals.shield.bar.max_value,game.state.max_shield()),"shield bar maximum matches equipped gear")
	check(game.hud.vitals.shield.bar.value>0,"shield bar shows current shield")
	check("暴击" in game.hud.crit_label.text,"combat HUD has critical stats")
	await capture("combat_hud")
	print("UI06_%s: %d checks, pagination and preserved UI state, all models, +50 progression, attack/defense chips, shield and critical stats; timings=%s" % ["FAILED" if failed else "OK",checks,str(timings)])
	quit(1 if failed else 0)
