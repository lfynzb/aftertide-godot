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
	if not value:failed=true;push_error("UI11 FAIL: "+label)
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
	if not is_instance_valid(game.hud.modal):return
	var outer: Control=game.hud.modal.find_child("MainMenuSheet" if game.hud.panel_name=="intro" else "ModalSheet",true,false)
	var box: Rect2=outer.get_global_rect()
	var screen: Vector2=root.get_visible_rect().size
	check(box.position.x>=-1 and box.position.y>=-1 and box.end.x<=screen.x+1 and box.end.y<=screen.y+1,"window fit "+label+" "+str(box))
func capture(label: String) -> void:
	if not visual:return
	for notification in game.hud.notifications:
		if is_instance_valid(notification.node):notification.node.queue_free()
	game.hud.notifications.clear()
	game.actors.queue_redraw();game.world.queue_redraw()
	game.hud.status_time=0
	if is_instance_valid(game.hud.modal_status_label):game.hud.modal_status_label.visible=false
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/11_"+label+"_%d.png"%root.size.x)
func page(tab: String) -> void:
	game.hud.base_ui.tab=tab
	if game.hud.panel_name!="base":game.open_base_panel(tab)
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
func both_sizes(label: String) -> void:
	for dimensions in [Vector2i(1280,800),Vector2i(1440,900)]:
		if visual:root.size=dimensions
		await frame();bounds(label);await capture(label)

func stored(id: String,rarity: int=0,qty: int=1) -> Dictionary:
	var entry: Dictionary=game.state._entry(id,qty,rarity)
	game.expedition.warehouse.append(entry);game.expedition.revision+=1
	return entry

func click_external(grid: ExternalItemGrid,key: String,drag: bool=false) -> void:
	var record: Dictionary={}
	for candidate in grid.current_records():
		if str(candidate.key)==key:record=candidate;break
	check(not record.is_empty(),"external record visible for click "+key)
	if record.is_empty():return
	var start: Vector2=grid.record_rect(record).position+Vector2(12,12)
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=start
	grid._gui_input(event)
	if drag:
		var motion:=InputEventMouseMotion.new();motion.position=start+Vector2(15,0);grid._gui_input(motion)
	else:
		event.pressed=false;grid._gui_input(event)

func source_key(id: String) -> String:
	for record in game.external_items("loot"):
		if record.item.id==id:return str(record.key)
	return ""

func color_label(name:String,expected:Color) -> bool:
	var node=game.hud.modal.find_child(name,true,false)
	return node!=null and node.get_theme_color("font_color").is_equal_approx(expected)

func run() -> void:
	test_dir="/tmp/homeward-ui11-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(test_dir)
	game=load("res://main.tscn").instantiate();game.save_directory_override=test_dir
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.set_process_unhandled_input(false)
	await frame()
	check(texts("1.2"),"1.1 main menu version")
	for mode in ["classic","extraction","dungeon"]:
		check(game.hud.modal.find_child("New_"+mode,true,false)!=null,"mode new entry "+mode)
		check(game.hud.modal.find_child("Continue_"+mode,true,false)!=null,"mode continue entry "+mode)
	await both_sizes("main_menu")
	game.start_mode("extraction",false)
	if game.tutorial_active():game.skip_tutorial()
	game.expedition.credits=2000000000
	for id in game.expedition.station_defs():game.expedition.stations[id]=true
	game.buy_loadout("blue_3");await frame()
	var ui=game.hud.base_ui
	await both_sizes("lobby")
	# Every equipped item at +80 has the same seventh-quality cues as the bag.
	for slot in game.state.equipped:
		var equipped:Dictionary=game.state.get_equipped(slot)
		equipped.upgrade=80;GameCatalog.normalize_enhancement(equipped)
	ui.quick_page="detail";game.hud.selected_uid=str(game.state.equipped.weapon)
	await page("loadout")
	for slot in game.hud.equipment_targets:
		var entry:Dictionary=game.state.get_equipped(slot)
		var style:StyleBoxFlat=game.hud.equipment_targets[slot].get_theme_stylebox("panel")
		check(style.border_color.is_equal_approx(GameCatalog.quality_color(entry)),"seventh quality equipment border "+slot)
	check(texts("虹彩至臻") and texts("+80"),"equipped rainbow quality and level are visible")
	var ammo:OptionButton=game.hud.modal.find_child("AmmoQualitySelector",true,false)
	check(ammo!=null and ammo.item_count==7,"ammo has six tiers plus auto, never seventh ammo tier")
	await both_sizes("rainbow_loadout")
	# Seven independently colored chip affixes, paid locks and whole-chip reroll.
	var chip:Dictionary=stored("plugin_damage",6)
	var pool:Array=GameCatalog.plugin_affix_pool(chip)
	var rng=RandomNumberGenerator.new();rng.seed=1101
	for index in range(7):chip.plugin_affixes[index]=GameCatalog.roll_affix_value(pool[index%pool.size()],index,rng)
	ui.chip_uid=str(chip.uid);ui.workshop_page="chips";await page("workshop")
	check(game.hud.modal.find_children("ChipAffix_*","Label",true,false).size()==7,"all seven chip affixes have individual rows")
	for index in range(7):check(color_label("ChipAffix_"+str(index),GameCatalog.affix_quality_color(chip.plugin_affixes[index])),"chip row exact quality color "+str(index))
	await both_sizes("chip_seven_qualities")
	var prior:Dictionary=chip.plugin_affixes[0].duplicate(true)
	var quote:Dictionary=game.expedition.chip_reroll_cost_preview(game.state,chip.uid,[0])
	var before:int=game.expedition.credits
	var lock_button:Button=game.hud.modal.find_child("ChipLock_0",true,false)
	check(lock_button.text.contains("保留此条") and int(quote.lock_fee)==0,"lock choice is explicitly free")
	lock_button.pressed.emit();await frame()
	check(game.expedition.credits==before-int(quote.lock_fee) and 0 in chip.plugin_locks,"explicit chip lock charges only lock fee")
	quote=game.expedition.chip_reroll_cost_preview(game.state,chip.uid,chip.plugin_locks)
	before=game.expedition.credits
	game.hud.modal.find_child("RerollChipAll",true,false).pressed.emit();await frame()
	chip=game.expedition._find(game.state,chip.uid)
	check(game.expedition.credits==before-int(quote.credits),"whole chip reroll charges displayed total")
	check(chip.plugin_affixes[0]==prior,"locked chip affix retains exact quality and value")
	check(texts("维护") and texts("随机"),"chip maintenance and randomness disclosed")
	var action:Control=game.hud.modal.find_child("RerollChipAll",true,false)
	check(action.get_global_rect().end.y<root.get_visible_rect().size.y,"chip wash action remains visibly fixed below the scrolling effects")
	ui.chip_details.get_parent().scroll_vertical=9999;await frame()
	await both_sizes("chip_locks")
	before=game.expedition.credits;game.hud.modal.find_child("ChipLock_0",true,false).pressed.emit();await frame()
	check(game.expedition.credits==before and chip.plugin_locks.is_empty(),"chip unlock is free")
	# High-level enhancement has transparent risk and an opt-in failure protection quote.
	var gear:Dictionary=game.state.get_equipped("weapon");gear.upgrade=79;GameCatalog.normalize_enhancement(gear)
	stored("protection_card",5,100)
	ui.workshop_uid=gear.uid;ui.workshop_page="equipment";await page("workshop")
	check(texts("+79 / 100") and texts("成功率 56%") and texts("50%") and texts("降 1 级或 2 级"),"high-level upgrade exact risk disclosed")
	var protection:CheckButton=game.hud.modal.find_child("EnhancementProtection",true,false)
	check(protection!=null and not protection.button_pressed and protection.text.contains("需 30 张"),"protection defaults off and target requirement shown")
	protection.button_pressed=true;await frame()
	quote=game.expedition.cost_preview(game.state,gear.uid);before=game.expedition.credits
	var cards:int=game.expedition.material_count(game.state,"protection_card")
	game.hud.modal.find_child("EnhanceSelected",true,false).pressed.emit();await frame()
	gear=game.expedition._find(game.state,gear.uid)
	check(game.expedition.credits==before-int(quote.credits),"upgrade actual charge matches displayed quote")
	check(int(gear.upgrade) in [79,80],"protected upgrade cannot lose levels")
	var spent:int=0 if int(gear.upgrade)==80 else int(quote.protection_cards)
	check(game.expedition.material_count(game.state,"protection_card")==cards-spent,"protection cards consumed only on failure")
	check(game.hud.modal.find_child("EnhancementProtection",true,false).button_pressed,"protection preference survives update")
	await both_sizes("upgrade_risk")
	var old_affix:Dictionary=gear.affixes[0].duplicate(true)
	quote=game.expedition.gear_reroll_cost_preview(game.state,gear.uid,[0]);before=game.expedition.credits
	game.hud.modal.find_child("GearLock_0",true,false).pressed.emit();await frame()
	check(0 in gear.affix_locks and game.expedition.credits==before-int(quote.lock_fee),"gear lock shares explicit paid workflow")
	quote=game.expedition.gear_reroll_cost_preview(game.state,gear.uid,gear.affix_locks);before=game.expedition.credits
	game.hud.modal.find_child("RerollGearAll",true,false).pressed.emit();await frame()
	gear=game.expedition._find(game.state,gear.uid)
	check(gear.affixes[0]==old_affix and game.expedition.credits==before-int(quote.credits),"whole gear reroll retains locked affix and charges quote")
	await both_sizes("gear_locks")
	gear.upgrade=100;GameCatalog.normalize_enhancement(gear);game.hud.rebuild_current_panel();await frame()
	check(game.hud.modal.find_child("EnhanceSelected",true,false).disabled and texts("+100"),"level100 cap disables further upgrades")
	var bar:ProgressBar=game.hud.modal.find_child("EnhancementProgress",true,false)
	check(bar.max_value==100 and bar.value==100,"progress bar matches actual level100 cap")
	# Five maps separated into two groups, each with exactly its valid difficulties.
	ui.deploy_map_group="standard";ui.deploy_zone="";await page("deploy")
	check(game.hud.modal.find_children("*","Button",true,false).filter(func(b):return "选择此战场" in b.text).size()==3,"standard map group contains three cards")
	await both_sizes("maps_standard")
	check(press("异境远征"),"beyond-map group is reachable")
	await frame();check(game.hud.modal.find_children("*","Button",true,false).filter(func(b):return "选择此战场" in b.text).size()==2,"beyond group contains two cards")
	await both_sizes("maps_beyond")
	press("选择此战场");await frame();press("确认角色 · 选择难度");await frame()
	check(ui.deploy_zone=="hell" and texts("无人生还") and not texts("普通  ·"),"new map only lists its three high-risk tiers")
	check(press("无人生还"),"new maximum tier selectable")
	await frame();check(texts("90万金币") and texts("最高"),"new map ticket and high-quality chance readable")
	await both_sizes("hell_rules")
	for zone in RaidCatalog.maps():
		for tier in RaidCatalog.available_tiers(zone):
			ui.deploy_zone=zone;ui.selected_tiers[zone]=tier;await page("launch")
			check(texts("入场 "+game.hud._money(RaidCatalog.entry_fee(zone,tier))),"map-specific valid admission "+zone+tier)
	ui.selected_tiers.heaven="normal";ui.deploy_zone="heaven";await page("deploy")
	check(ui._selected_tier("heaven")=="black","old invalid stored map-tier selection is sanitized")
	# Collection is paged and displays shared art; warehouse still bounded at 1000 entries.
	ui.collection_filter="all";ui.collection_page=0;await page("collection")
	check(game.hud.modal.find_children("Collection_*","PanelContainer",true,false).size()<=12,"collection renders at most12 cards")
	var pages:int=ceili(float(RaidCatalog.collectibles().size())/12)
	check(press("下一页"),"collection next page works")
	await frame();check(ui.collection_page==1,"collection pagination changes source records")
	await both_sizes("collection")
	for i in range(1000):stored(["akm","military_pack","plugin_damage","heaven_angelring"][i%4],i%6)
	ui.warehouse_filter="equipment";ui.warehouse_query="";ui.warehouse_page=0
	var start:int=Time.get_ticks_usec();await page("warehouse")
	timings.warehouse_open_including_frames_ms=(Time.get_ticks_usec()-start)/1000.0
	check(game.hud.modal.find_children("*","Control",true,false).size()<160,"large category warehouse retains bounded nodes")
	await both_sizes("warehouse_art")
	ui.workshop_page="equipment";await page("workshop")
	check(game.hud.modal.find_children("*","Button",true,false).filter(func(b):return " ·  仓库" in b.text or " ·  随身" in b.text).size()<=10,"workshop equipment list paginates ten rows")
	# Actual dungeon entry and common HUD behavior; dedicated overlay is root-owned.
	game.show_mode_menu();await frame()
	check(game.hud.modal.find_child("New_dungeon",true,false)!=null,"dungeon entry remains on mode menu")
	game.hud.modal.find_child("New_dungeon",true,false).pressed.emit();await frame()
	check(game.game_mode=="dungeon" and game.has_dungeon_save(),"dungeon new-game callback opens independent save")
	game.hud.refresh(0.3)
	check(not game.hud.vitals.hunger.label.get_parent().visible and not game.hud.vitals.thirst.label.get_parent().visible,"dungeon hides food and water")
	check("地牢成长" in game.hud.build_button.text and "基地账户" not in game.hud.raid_label.text,"dungeon HUD excludes extraction base copy")
	game.hud.toggle_panel("build");await frame()
	check(game.hud.panel_name!="base","dungeon build button never opens extraction workshop")
	await both_sizes("dungeon_entry")
	print("UI11_%s: %d checks; modes, seventh-quality gear, chip and gear locks, upgrade protection, map/tier availability, bounded lists, shared art."%["FAILED" if failed else "OK",checks])
	var report=FileAccess.open("/tmp/homeward-ui11-ui-results.json",FileAccess.WRITE);report.store_string(JSON.stringify({"checks":checks,"passed":not failed,"timings":timings},"\t"));report.close()
	await create_timer(0.5).timeout
	for voice in game.audio.voices:voice.stop();voice.stream=null
	game.queue_free();await process_frame;await process_frame
	quit(1 if failed else 0)
