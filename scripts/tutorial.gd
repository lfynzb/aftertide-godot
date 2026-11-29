extends CanvasLayer
## A disposable training session. Formal state is restored exactly on every exit.
var game: Node
var active: bool=false
var step: int=0
var elapsed: float=0
var events: Dictionary={}
var backup: Dictionary={}
var gun_uid: String=""
var target_uid: String="training_target"
var sale_uid: String=""
var sale_balance: int=0
var growth_before := 0
var first_bag := ""
var origin: Vector2
var extract_time: float=0
var extracting: bool=false
var overlay: Control
var card: PanelContainer
var title_label: Label
var detail_label: Label
var action_button: Button
var chapter_label: Label
var progress_bar: ProgressBar
var exit_dialog: ConfirmationDialog
const Yard=preload("res://scripts/training_yard.gd")
const HarborUI=preload("res://scripts/lighthouse_ui.gd")
enum Lesson {BUY, EQUIP, MOVE, RELOAD, TARGET, NEARBY, LOOT, ARRANGE, OPTIC, ENHANCE, CHIP, HEAL, EXIT, SELL, GROW, GALLERY, PREPARE, FINISH}
const TASKS = [
	["购买第一把步枪","货架已定位到 M4A1。点击「购买入仓」买一把训练枪。","打开步枪货架"],
	["从仓库装备主武器","将刚买的 M4A1 从仓库拖到主武器槽。","查看这把步枪"],
	["离开补给点","关闭面板，按移动键走出起点。按住冲刺键可以加速。","返回场地"],
	["装填弹匣","按 {reload}，将随身子弹装入空弹匣。","返回场地"],
	["命中标靶","按住右键瞄准，用左键命中固定靶。","前往靶场"],
	["一起打开附近的包","在物资框旁按 {inventory}，用「附近物资」的箭头切换一次。","前往训练箱"],
	["拿取战利品","找到潮汐图册，双击、拖入空格或悬停按 {pickup}。","查看附近物资"],
	["拖动一件物品","打开背包，把一件物品拖到空格。拖动时按 R 可旋转。","打开背包"],
	["安装瞄准镜","选中 M4A1，把训练用 4 倍镜拖到枪上。","打开背包"],
	["强化一次武器","教官已将训练枪校准至 +4。在工坊点步枪图标，再点「单次强化」，升至 +5 解锁芯片槽。","打开强化工坊"],
	["装上攻击芯片","把过载芯片拖到训练枪的芯片槽。悬停可查看效果。","打开背包"],
	["处理伤势","按 {heal} 使用训练药品，等待读条结束。","返回场地"],
	["呼叫撤离","走到东边的绿色接应圈，按 {interact} 并留在圈内 5 秒。","标记出口"],
	["出售带出的物资","在结算背包中选中潮汐图册并出售，观察金币变化。","打开行动结算"],
	["提升角色属性","在基础成长选中「生命」，消耗 1 个训练技能点提升。","打开角色成长"],
	["参观收藏室","从「收藏」进入收集物图鉴，选一件展品查看来源。","打开收藏室"],
	["预演一次出击","确认训练配装，按引导选择潮汐水坝、角色、普通难度和无保险。","开始整备"],
	["训练完成","训练结束后，返回原旅程。","返回大厅"],
]
const BASE_CHOICES = ["shop_page","shop_filter","weapon_category_filter","active_offer","purchase_quantities","shop_page_index","workshop_page","workshop_uid","warehouse_filter","warehouse_query","warehouse_selection","warehouse_page","collection_view","collection_filter","collection_quality","collection_page","preview_zone","selected_tiers","deploy_zone","deploy_step","deployment_active","selected_insurance","selected_no_return_depth"]
const SAVED_FIELDS = ["focus_paused","focus_input_grace","active_profile_slot","profile_name","game_mode","session_started","in_raid","raid_elapsed","raid_start_kills","raid_number","raid_report","raid_tier","raid_depth","raid_relay_active","hazard_timer","extraction_point","extraction_points","extraction_target_id","raid_uid","raid_entry_fee","raid_entry_value","raid_entry_value_known","raid_insurance","extraction_progress","extracting","world_seed","save_path","zone_states","kills","quest_stage","raid_five_minutes_warned","build_mode","build_type","build_rotation","active_chest","active_container","nearby_loot_sources","cooldown","reload_timer","reload_uid","hurt_timer","autosave_timer","player_facing","effects","projectiles","moving","sprinting","difficulty"]

func preference_path()->String:
	return game._mode_path("extraction")+".tutorial.json"

func should_offer()->bool:
	if game.has_mode_save("classic") or game.has_mode_save("extraction") or game.has_dungeon_save():return false
	if not FileAccess.file_exists(preference_path()):return true
	var data=JSON.parse_string(FileAccess.get_file_as_string(preference_path()))
	return not data is Dictionary or str(data.get("status","")) not in ["completed","skipped"]

func start()->void:
	if active:return
	if game.in_raid:game.hud.notify("请先结束本次行动，再进入独立训练场。");return
	backup={"operators":game.operators.serialize(),"state":game.state.serialize(),"expedition":game.expedition.serialize(),"zone":game.world.zone_id,"snapshot":game._snapshot_zone(),"panel":game.hud.panel_name,"base_tab":game.hud.base_ui.tab,"enemies":game.zombies.duplicate(true)}
	backup.base_choices={}
	for key in BASE_CHOICES:
		var choice=game.hud.base_ui.get(key)
		backup.base_choices[key]=choice.duplicate(true) if choice is Dictionary or choice is Array else choice
	backup.status=game.raid_status.serialize()
	game.raid_status.restore({})
	backup.talent_view=game.hud.talent_ui.view
	backup.talent_branch=game.hud.talent_ui.selected_branch
	backup.medicine={}
	for key in ["uid","item_id","item_name","rarity","duration","remaining"]:
		backup.medicine[key]=game.medicine_action.get(key)
	for key in SAVED_FIELDS:
		var value=game.get(key)
		backup[key]=value.duplicate(true) if value is Dictionary or value is Array else value
	active=true;step=0;elapsed=0;events.clear();extracting=false;extract_time=0
	game.game_mode="extraction";game.session_started=true;game.in_raid=false;game.world_seed=101;game.zone_states={};game.kills=0
	game.raid_depth=0
	game.raid_insurance={}
	game.state.reset();game.state.set_progression_mode("extraction");game.expedition.reset(game.state)
	game.operators.deserialize({})
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.expedition.warehouse.clear();game.expedition.credits=1500000
	game.state.receive_and_equip({"id":"hiking_pack","qty":1,"rarity":0},"backpack")
	game.state.receive_and_equip({"id":"tactical_rig","qty":1,"rarity":0},"rig")
	game.state.receive_and_equip({"id":"vest","qty":1,"rarity":0},"vest")
	gun_uid="";sale_uid="";first_bag="";game.state.skill_points=1
	for pair in [["ammo_556",90],["bandage",3],["medkit",2],["scope_4x",1],["plugin_overclock",1],["glock17",1]]:
		var id := str(pair[0])
		game.state.add_item(id,int(pair[1]),int(game.state.catalog[id].get("rarity",0)))
	game.state.health=100;game.state.shield=game.state.max_shield();game.state.tick(0,false,false)
	game._switch_raid_world("training",true)
	game.zombies.clear();game.focus_paused=false
	game.hud.close_panels()
	origin=game.player_pos
	var supply:Dictionary=game._find_object("training_supply")
	if not supply.is_empty():supply.contents=[game.state._entry("dam_tide_atlas",1,4)];supply.looted=false
	_build_overlay()
	_refresh()
	action()

func finish(completed:bool=false,mark_finished:bool=true)->void:
	if not active:return
	game.cancel_medicine()
	var path:String=preference_path()
	active=false
	if is_instance_valid(exit_dialog):exit_dialog.queue_free()
	if is_instance_valid(overlay):overlay.queue_free()
	game.hud.close_panels()
	var original_state:Dictionary=backup.state.duplicate(true)
	original_state.auto_organize=false
	game.operators.deserialize(backup.operators)
	game.operators.apply_talent_stats()
	game.state.deserialize(original_state,str(backup.game_mode));game.state.auto_organize=bool(backup.state.get("auto_organize",true))
	game.expedition.deserialize(backup.expedition)
	game.expedition._reserve_warehouse_uids(game.state)
	for key in SAVED_FIELDS:game.set(key,backup[key])
	game.world.raid_tier=game.raid_tier;game.world.raid_depth=int(game.raid_depth) if game.in_raid else 0
	game.world.structures.clear();game.world.generate_zone(str(backup.zone),game.world_seed)
	game._restore_zone(backup.snapshot);game.zombies=backup.enemies.duplicate(true);game.world.sync_boss_markers(game.zombies)
	game.effects=backup.effects.duplicate(true);game.projectiles=backup.projectiles.duplicate(true)
	game._build_navigation();game._update_zone_lighting();game.world.set_player_position(game.player_pos);game._snap_field_camera(game.player_pos)
	for key in backup.base_choices:game.hud.base_ui.set(key,backup.base_choices[key])
	game.hud.talent_ui.view=backup.talent_view
	game.hud.talent_ui.selected_branch=backup.talent_branch
	game.raid_status.restore(backup.status)
	for key in backup.medicine:game.medicine_action.set(key,backup.medicine[key])
	game.hud.base_ui.tab=str(backup.base_tab)
	if mark_finished:
		if not game._write_json_atomic(path,{"version":1,"status":"completed" if completed else "skipped"}):game.hud.notify("教程偏好未能保存，仍可从设置再次进入。")
	if str(backup.panel)=="training_menu":game.hud.toggle_panel("training_menu")
	elif not game.session_started or str(backup.panel)=="intro":game.hud.toggle_panel("intro")
	elif str(backup.panel)!="":game.hud.toggle_panel(str(backup.panel))
	game.focus_input_grace=0.2
	game.hud.notify("训练完成，正式旅程已恢复。" if completed else "已离开训练，原有装备、金币与进度完整保留。")

func record(event:String)->void:
	if active:events[event]=true

func target()->Dictionary:
	var position := Yard.STAGING
	if step == Lesson.TARGET:position = Yard.TARGET
	elif step == Lesson.EXIT:position = Yard.EXIT
	return {"pos":position,"name":str(TASKS[step][0])}

func _process(delta:float)->void:
	if not active:return
	if is_instance_valid(overlay):overlay.visible=not game.hud.is_panel_open()
	if is_instance_valid(exit_dialog) and exit_dialog.visible:return
	if game.focus_paused:return
	elapsed+=delta
	if elapsed<0.25:return
	var gun:Dictionary=game.state.get_item(gun_uid)
	var done := false
	match step:
		Lesson.BUY:
			for item: Dictionary in game.expedition.warehouse:
				if item.id == "m4a1":
					gun_uid = str(item.uid)
					item.ammo = 0
					done = true
					break
		Lesson.EQUIP:done=not gun_uid.is_empty() and str(game.state.equipped.weapon)==gun_uid
		Lesson.MOVE:done=not game.hud.is_panel_open() and game.player_pos.distance_to(origin)>=85
		Lesson.RELOAD:done=int(gun.get("ammo",0))>0
		Lesson.TARGET:
			for z in game.zombies:
				if str(z.id)==target_uid:done=float(z.health)<float(z.max_health)
		Lesson.NEARBY:
			if game.hud.panel_name=="loot" and game.nearby_loot_sources.size()>=2:
				if first_bag.is_empty():first_bag=game.active_container
				done=game.active_container!=first_bag or events.has("page_bag")
		Lesson.LOOT:
			for item in game.state.inventory:
				if str(item.id)=="dam_tide_atlas":sale_uid=str(item.uid);done=true
		Lesson.ARRANGE:done=events.has("organize")
		Lesson.OPTIC:done=not gun.get("attachments",{}).is_empty()
		Lesson.ENHANCE:done=int(gun.get("upgrade",0))>=5
		Lesson.CHIP:done=not gun.get("plugins",[]).is_empty()
		Lesson.HEAL:done=game.state.health>55
		Lesson.EXIT:
			if extracting:
				var point:Vector2=game._find_object("training_exit").get("pos",Yard.EXIT)
				if game.player_pos.distance_to(point)>95 or game.hud.is_panel_open():extracting=false;extract_time=0
				else:
					extract_time+=delta
					game.interaction_hint="训练撤离中 %.1f / 5 秒"%extract_time
					done=extract_time>=5
		Lesson.SELL:done=not sale_uid.is_empty() and game.state.get_item(sale_uid).is_empty() and game.expedition.credits>sale_balance
		Lesson.GROW:done=game.state.growth_level()>growth_before
		Lesson.GALLERY:done=events.has("view_exhibit")
		Lesson.PREPARE:done=events.has("deploy_preview")
	if done:advance()

func advance()->void:
	if not active or step>=TASKS.size()-1:return
	step+=1
	elapsed=0
	match step:
		Lesson.EQUIP:
			if gun_uid.is_empty():
				var spare: Dictionary = game.state._entry("m4a1",1,0)
				spare.ammo=0
				game.expedition.warehouse.append(spare)
				gun_uid=str(spare.uid)
		Lesson.MOVE:
			game.hud.close_panels()
			origin=game.player_pos
		Lesson.TARGET:_place_target()
		Lesson.NEARBY:
			game.zombies.clear()
			action()
		Lesson.ARRANGE:events.erase("organize")
		Lesson.ENHANCE:
			var gun: Dictionary=game.state.get_item(gun_uid)
			if not gun.is_empty():gun.upgrade=maxi(4,int(gun.get("upgrade",0)))
		Lesson.HEAL:game.state.health=55
		Lesson.SELL:
			sale_balance=game.expedition.credits
			game.raid_report={"success":true,"map":"dam","tier":"normal","kills":0,"duration":0,"carried_value":game.state.carried_value(),"new_collections":[]}
			game.hud.close_panels()
			game.hud.toggle_panel("settlement")
		Lesson.GROW:growth_before=game.state.growth_level()
	_refresh()
	if step==Lesson.FINISH:
		game.hud.close_panels()
	elif step not in [Lesson.MOVE, Lesson.TARGET, Lesson.NEARBY, Lesson.LOOT, Lesson.SELL]:
		action()
	if game.hud.is_panel_open():game.hud.rebuild_current_panel()

func interact()->bool:
	if step!=Lesson.EXIT or extracting or game.player_pos.distance_to(Yard.EXIT)>95:return false
	extracting=true
	extract_time=0
	return true

func _place_target()->void:
	game.zombies=[{"id":target_uid,"kind":"zombie","pos":Yard.TARGET,"home":Yard.TARGET,"health":10000.0,"max_health":10000.0,"facing":Vector2.DOWN,"stun":0.0,"cooldown":0.0,"alert":0.0,"phase":0.0,"windup":0.0,"shield":0.0,"shield_max":0.0,"loadout":[],"training":true}]
	game.hud.close_panels();game.player_pos=game._safe_point(Yard.FIRING_LINE);game._snap_field_camera(game.player_pos)
	game._effect("text",Yard.TARGET-Vector2(0,35),Color("75d7df"),30,"训练靶 · 向这里射击")

func action()->void:
	match step:
		Lesson.BUY:
			var base = game.hud.base_ui
			base.shop_page="buy";base.shop_filter="weapon";base.weapon_category_filter="all"
			base.active_offer="m4a1";base.purchase_quantities["m4a1"]=1
			base.shop_page_index=maxi(0, base._filtered_offer_ids().find("m4a1")) / base.SHOP_PAGE_SIZE
			game.open_base_panel("shop")
		Lesson.EQUIP:
			game.open_base_panel("warehouse")
			game.hud.base_ui.focus_warehouse_item(gun_uid)
		Lesson.MOVE,Lesson.RELOAD,Lesson.HEAL:game.hud.close_panels()
		Lesson.TARGET:
			game.hud.close_panels();game.player_pos=game._safe_point(Yard.FIRING_LINE);game._snap_field_camera(game.player_pos)
		Lesson.NEARBY,Lesson.LOOT:
			game.hud.close_panels();game.player_pos=game._safe_point(Yard.STAGING);game._snap_field_camera(game.player_pos)
			if step==Lesson.LOOT:game.open_nearby_loot()
		Lesson.ARRANGE,Lesson.OPTIC,Lesson.CHIP:
			_open_inventory();game.hud.selected_uid=gun_uid;game.hud.rebuild_current_panel()
		Lesson.ENHANCE:
			game.hud.base_ui.workshop_page="equipment";game.hud.base_ui.workshop_uid=gun_uid;game.open_base_panel("workshop")
		Lesson.EXIT:
			game.hud.close_panels();game._effect("text",Yard.EXIT-Vector2(0,44),Color("e59b64"),30,"E · 训练撤离出口")
		Lesson.SELL:game.hud.close_panels();game.hud.toggle_panel("settlement")
		Lesson.GROW:
			game.hud.talent_ui.view="shared";game.hud.talent_ui.selected_branch="health";game.open_base_panel("growth")
		Lesson.GALLERY:game.open_base_panel("collection")
		Lesson.PREPARE:
			game.hud.base_ui.preview_zone="dam"
			game.hud.base_ui.selected_tiers["dam"]="normal"
			game.open_base_panel("deploy")
		Lesson.FINISH:finish(true)

func _open_inventory()->void:
	if game.hud.panel_name!="inventory":game.hud.toggle_panel("inventory")

func _chapter() -> String:
	if step<=Lesson.EQUIP:return "物资整备"
	if step<=Lesson.TARGET:return "靶道校准"
	if step<=Lesson.CHIP:return "战地搜集"
	if step<=Lesson.SELL:return "撤离接应"
	return "返回灯塔"

func _instruction() -> String:
	var line := str(TASKS[step][1])
	for action_id in ["inventory","reload","heal","interact","pickup"]:
		var token := "{"+str(action_id)+"}"
		if token in line:line=line.replace(token,game.binding_label(action_id))
	return line

func _progress(parent:Node)->ProgressBar:
	var bar:=ProgressBar.new()
	bar.max_value=TASKS.size()
	bar.show_percentage=false
	bar.custom_minimum_size.y=4
	bar.add_theme_stylebox_override("background",HarborUI.panel_style(Color("293e45"),Color.TRANSPARENT,0))
	bar.add_theme_stylebox_override("fill",HarborUI.panel_style(Color("dab477"),Color.TRANSPARENT,0))
	bar.value=step+1
	parent.add_child(bar)
	return bar

func _leave_button(parent: Node)->void:
	var leave:Button=game.hud._button("退出训练",request_exit)
	leave.name="TrainingLeave"
	leave.custom_minimum_size=Vector2(76,30)
	parent.add_child(leave)

func request_exit()->void:
	if not active:return
	if not is_instance_valid(exit_dialog):
		exit_dialog=ConfirmationDialog.new()
		exit_dialog.name="TrainingExitConfirmation"
		exit_dialog.title="退出本次训练？"
		exit_dialog.dialog_text="已练习的步骤将结束，回到原来的旅程。"
		exit_dialog.ok_button_text="退出训练"
		exit_dialog.cancel_button_text="继续练习"
		exit_dialog.exclusive=true
		add_child(exit_dialog)
		exit_dialog.confirmed.connect(finish.bind(false))
		exit_dialog.canceled.connect(exit_dialog.hide)
	exit_dialog.popup_centered()

func _build_overlay()->void:
	layer=20
	overlay=Control.new()
	overlay.name="TrainingOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	card=PanelContainer.new()
	card.position=Vector2(20,18)
	card.custom_minimum_size.x=clampf(get_viewport().get_visible_rect().size.x*.24,252,330)
	overlay.add_child(card)
	card.add_theme_stylebox_override("panel",HarborUI.round_edges(HarborUI.panel_style(Color("13282bef"),HarborUI.BRASS,11),5))
	var column:VBoxContainer=game.hud._vbox(card,6)
	var top:HBoxContainer=game.hud._hbox(column,7)
	chapter_label=game.hud._label("",12,HarborUI.AMBER)
	chapter_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(chapter_label)
	_leave_button(top)
	title_label=game.hud._label("",20,HarborUI.PAPER)
	column.add_child(title_label)
	detail_label=game.hud._paragraph("",14,HarborUI.MUTED)
	column.add_child(detail_label)
	progress_bar=_progress(column)
	action_button=game.hud._button("",action,true)
	action_button.name="TrainingCurrentAction"
	column.add_child(action_button)

func _refresh()->void:
	if not is_instance_valid(title_label):return
	chapter_label.text="%s   %02d / %02d"%[_chapter(),step+1,TASKS.size()]
	title_label.text=str(TASKS[step][0])
	detail_label.text=_instruction()
	progress_bar.value=step+1
	action_button.text=str(TASKS[step][2])
	action_button.visible=step not in [Lesson.MOVE,Lesson.RELOAD,Lesson.TARGET,Lesson.HEAL,Lesson.EXIT]

func decorate_panel(parent:Node)->void:
	var box:=PanelContainer.new()
	box.name="TrainingInstructions"
	box.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("20383c"),HarborUI.BRASS,7))
	parent.add_child(box)
	var col:VBoxContainer=game.hud._vbox(box,4)
	var row:HBoxContainer=game.hud._hbox(col,8)
	var heading:Label=game.hud._label("%02d / %02d   %s"%[step+1,TASKS.size(),str(TASKS[step][0])],15,HarborUI.PAPER)
	row.add_child(heading)
	var detail:Label=game.hud._paragraph(_instruction(),13,HarborUI.MUTED)
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(detail)
	_leave_button(row)
	_progress(col)

func allows_route(route:String)->bool:
	match step:
		Lesson.BUY:return route=="shop"
		Lesson.EQUIP:return route=="warehouse"
		Lesson.ENHANCE:return route=="workshop"
		Lesson.GROW:return route=="growth"
		Lesson.GALLERY:return route=="collection"
		Lesson.PREPARE:return route in ["deploy","loadout","operator","insurance","launch"]
	return false

func allows_panel(panel:String)->bool:
	match panel:
		"base":return allows_route(str(game.hud.base_ui.tab))
		"loot":return step in [Lesson.NEARBY,Lesson.LOOT]
		"inventory":return step in [Lesson.ARRANGE,Lesson.OPTIC,Lesson.CHIP,Lesson.HEAL]
		"settlement":return step==Lesson.SELL
	return false

func _allows_button(button:BaseButton)->bool:
	var id:=str(button.name)
	if id in ["TrainingLeave","TrainingCurrentAction"]:return true
	match step:
		Lesson.BUY:return id=="InspectOffer_m4a1" or button==game.hud.base_ui.purchase_buttons.get("m4a1")
		Lesson.EQUIP:return id in ["WarehouseWorn_weapon","EquipExternal_weapon"] or button.get_parent().name=="WarehouseWorn_weapon"
		Lesson.NEARBY,Lesson.LOOT:return button.get_parent().name=="NearbyLootPages" or (step==Lesson.LOOT and id=="TakeExternalItem")
		Lesson.OPTIC:return id in ["SelectWeaponArt_weapon","AttachmentSlot_"+gun_uid+"_optic"] or id.begins_with("InstallAttachment_")
		Lesson.ENHANCE:return id in ["WorkshopEquipped_主武器","EnhanceSelected"]
		Lesson.CHIP:return id in ["SelectWeaponArt_weapon","ChipSlot_"+gun_uid+"_0"] or id.begins_with("InstallChip_")
		Lesson.SELL:return id=="SellSingle_"+sale_uid
		Lesson.GROW:return id in ["GrowthNode_health","Growth_health"]
		Lesson.PREPARE:return id in ["LoadoutContinue","MapPreview_dam","ConfirmDestination","Operator_"+str(game.operators.selected_id),"ConfirmOperator","DeploymentTier_normal","ConfirmDeploymentTier","SelectInsurance_none","ConfirmRaidInsurance","ConfirmRaidDeployment"]
	return false

func guide_panel(modal:Control)->void:
	var nav:=modal.find_child("HarborNavigation",true,false) as Control
	if nav:nav.get_parent().hide()
	for field in modal.find_children("*","SpinBox",true,false):
		field.editable=false
		field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for node in modal.find_children("*","BaseButton",true,false):
		var button:=node as BaseButton
		if not _allows_button(button):
			button.disabled=true
			button.focus_mode=Control.FOCUS_NONE

func _input(event:InputEvent)->void:
	if not active or (is_instance_valid(exit_dialog) and exit_dialog.visible):return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			request_exit()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			var focus:=get_viewport().gui_get_focus_owner()
			if focus is BaseButton and _allows_button(focus):return
		if step in [Lesson.NEARBY,Lesson.LOOT] and game.key_matches(event,"inventory"):
			if game.hud.panel_name=="loot":game.hud.close_panels()
			else:game.open_nearby_loot()
			get_viewport().set_input_as_handled()
			return
		var permitted:Array=[]
		match step:
			Lesson.RELOAD:permitted=["reload"]
			Lesson.TARGET:permitted=["reload"]
			Lesson.NEARBY:permitted=["inventory"]
			Lesson.LOOT:permitted=["pickup","inventory"]
			Lesson.ARRANGE:permitted=["rotate_item","inventory"]
			Lesson.OPTIC,Lesson.CHIP:permitted=["inventory"]
			Lesson.HEAL:permitted=["heal"]
			Lesson.EXIT:permitted=["interact"]
		for id in permitted:
			if game.key_matches(event,id):return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and game.hud.is_panel_open():
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return
		var control:=get_viewport().gui_get_hovered_control()
		while is_instance_valid(control):
			if control is BaseButton:
				if not _allows_button(control):get_viewport().set_input_as_handled()
				return
			if control is ExternalItemGrid:
				if step not in [Lesson.EQUIP,Lesson.LOOT]:get_viewport().set_input_as_handled()
				return
			if control is InventoryGrid:
				if step not in [Lesson.ARRANGE,Lesson.OPTIC,Lesson.CHIP,Lesson.SELL]:get_viewport().set_input_as_handled()
				return
			var id:=str(control.name)
			if step==Lesson.GALLERY and id.begins_with("Collection_"):return
			if step==Lesson.EQUIP and id=="WarehouseWorn_weapon":return
			if step in [Lesson.OPTIC,Lesson.CHIP] and id=="GearSlot_weapon":return
			if control is ScrollBar:return
			control=control.get_parent_control()
		get_viewport().set_input_as_handled()

func allows_install(target_uid_value:String,part_uid:String)->bool:
	if target_uid_value!=gun_uid:return false
	var id:=str(game.state.get_item(part_uid).get("id",""))
	return (step==Lesson.OPTIC and id=="scope_4x") or (step==Lesson.CHIP and id=="plugin_overclock")
