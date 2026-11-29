class_name BaseUI
extends RefCounted

const HarborUI = preload("res://scripts/lighthouse_ui.gd")
const Stationery := preload("res://scripts/harbor_stationery.gd")
const ScenicSelector := preload("res://scripts/scenic_selector.gd")
const OperatorPortrait = preload("res://scripts/operator_portrait.gd")
const BossChallenge = preload("res://scripts/boss_challenge_ui.gd")
const DeploymentVisual = preload("res://scripts/deployment_visual.gd")
const MenuUI = preload("res://scripts/menu_ui.gd")
const RaidInsurance = preload("res://scripts/raid_insurance.gd")
const CarCollectionUI = preload("res://scripts/car_collection_ui.gd")
const RacingMode = preload("res://scripts/racing_mode.gd")
const AffixAutomationUI = preload("res://scripts/affix_automation_ui.gd")
const Dispatch := preload("res://scripts/port_dispatch_ui.gd")
var black_market := preload("res://scripts/black_market_ui.gd").new()
var forge_ui := preload("res://scripts/forge_archive_ui.gd").new()
const CHALLENGE_ROUTE := ["挑战", "challenges", "boss_challenge", [["首领挑战", "boss_challenge"]]]
const NAV_GROUPS := [
	["养成", "development", "growth", [["角色成长", "growth"], ["角色觉醒", "awakening"], ["元素觉醒", "elemental"], ["保险箱", "secure_storage"], ["强化工坊", "workshop"]]],
	["收藏", "archive", "skins", [["皮肤收藏", "skins"], ["收集物图鉴", "collection"], ["宠物图鉴", "pets"], ["怪物图鉴", "bestiary"], ["成就陈列室", "achievements"]]],
	["商店", "market", "shop", [["补给/出售", "shop"], ["黑市", "black_market"], ["枪械皮肤卡池", "skin_pool"]]],
]
# label, description, English index caption and illustrated specimen
const WAREHOUSE_CATEGORIES := [
	["all", "全部", "全部仓储物资", "ALL ITEMS", "military_pack"],
	["weapon", "枪械装备", "枪械", "FIREARMS", "akm"],
	["melee", "近战武器", "近战武器", "MELEE", "fire_axe"],
	["equipment", "战术防具", "护甲、背包和弹挂", "EQUIPMENT", "ballistic_helmet"],
	["ammo", "弹药补给", "各口径弹药", "AMMUNITION", "ammo_556"],
	["supply", "医疗消耗", "药品及补给", "MEDICAL", "trauma_kit"],
	["chip", "芯片", "攻击、防具与收纳芯片", "CHIPS", "plugin_damage"],
	["attachment", "枪械配件", "瞄具、枪口等武器配件", "ATTACHMENTS", "scope_8x"],
	["mod", "强化用品", "强化与扩容材料", "UPGRADES", "secure_case_core"],
	["collectible", "收藏品", "收藏品与其他物资", "COLLECTIBLES", "gold_ceremonial_goblet"],
	["favorite", "已锁定", "标记收藏锁定的物资", "LOCKED", ""],
]
const DEFAULT_SALE_CATEGORIES := {"valuable":true,"weapon":false,"equipment":false,"ammo":false,"supply":false,"mod":false,"other":false}
const DEFAULT_SALE_QUALITIES := [true, true, true, true, true, false, false]

class MarketShelf extends Button:
	var entry: Dictionary
	var definition: Dictionary
	var item_name: String
	var price_text: String

	var lift := 0.0
	var motion: Tween

	func _ready() -> void:
		for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			event.connect(_highlight, CONNECT_DEFERRED)

	func _highlight() -> void:
		if motion: motion.kill()
		motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_method(func(v: float): lift = v; queue_redraw(), lift, 1.0 if is_hovered() or has_focus() else 0.0, .15)

	func _draw() -> void:
		var face := get_theme_default_font()
		var tint := GameCatalog.quality_color(entry)
		var footer := size.y-40.0
		var box := Rect2(12,6-lift*3,maxf(0,size.x-24),maxf(0,footer-9))
		ItemArt.paint(self,box,entry,definition,face)
		draw_colored_polygon(PackedVector2Array([Vector2(2,footer+5),Vector2(11,footer),Vector2(size.x-2,footer),Vector2(size.x-2,size.y-2),Vector2(2,size.y-2)]),Color("0c191c",.83))
		draw_line(Vector2(11,footer),Vector2(34+lift*21,footer),tint,2,true)
		draw_string(face,Vector2(10,size.y-22),item_name,HORIZONTAL_ALIGNMENT_LEFT,size.x-20,15,HarborUI.PAPER)
		draw_string(face,Vector2(10,size.y-5),price_text,HORIZONTAL_ALIGNMENT_LEFT,size.x-20,12,HarborUI.AMBER)

class WarehouseCategory extends Button:
	var title: String
	var caption: String
	var specimen: Dictionary
	var item_data: Dictionary
	var group_count: int

	func _draw() -> void:
		var face := get_theme_default_font()
		var accent := Color("ffda9c") if button_pressed else Color("f4e8ce")
		var sub := Color("e2cda8") if button_pressed else Color("a8bab4")
		var count_text := str(group_count)
		var count_width := maxf(14,face.get_string_size(count_text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
		var title_px := 16 if size.x >= 165 else 14
		var title_width := face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_px).x
		var copy_right := 11.0 + maxf(title_width, face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)
		var art_right := size.x - count_width - 14.0
		var art_width := maxf(0.0,art_right - copy_right - 5.0)
		var area := Rect2(copy_right+5, 1, art_width, size.y-2)
		if area.size.x > 8.0:
			if specimen.is_empty():
				var radius := minf(area.size.x*.22,area.size.y*.20)
				var center := area.get_center()
				var ink := Color(sub,.70)
				draw_arc(center-Vector2(0,radius*.36),radius*.63,PI,TAU,14,ink,2,true)
				draw_rect(Rect2(center+Vector2(-radius,-radius*.35),Vector2(radius*2,radius*1.55)),ink,true)
				draw_line(center,center+Vector2(0,radius*.62),Color("364746"),1.8,true)
			else:
				ItemArt.paint(self,area,specimen,item_data,face,.94 if button_pressed or is_hovered() else .78)
		var baseline := size.y*.5+1
		draw_string(face,Vector2(10,baseline),title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_px,accent)
		draw_string(face,Vector2(11,baseline+13),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,10,sub)
		draw_string(face,Vector2(size.x-count_width-9,baseline+5),count_text,HORIZONTAL_ALIGNMENT_RIGHT,count_width,15,accent)

class BulkSaleOverlay extends Control:
	func _input(event: InputEvent) -> void:
		if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			dismiss()

	func dismiss() -> void:
		hide()
		queue_free()

var hud
var game: Node
var state: SurvivalState
var skin_ui:SkinUI
var gunsmith_ui:GunsmithUI
var boss_challenge := BossChallenge.new()
var car_collection := CarCollectionUI.new()
var pet_collection := preload("res://scripts/pet_collection_ui.gd").new()
var field_archive := preload("res://scripts/field_archive_ui.gd").new()
var racing := RacingMode.new()
var elemental_ui := preload("res://scripts/elemental_ui.gd").new()
var affix_automation := AffixAutomationUI.new()
var affix_editor_view: Dictionary = {}
var account_key:String=""
var navigation_buttons:Dictionary={}
var tab: String = "home"
var workshop_uid: String = ""
var checked: Dictionary = {}
var sale_summary: Label
var sale_button: Button
var difficulty_draft: Dictionary = {}
var difficulty_labels: Dictionary = {}
var difficulty_sliders: Dictionary = {}
var workshop_page: String = "equipment"
var shop_page: String = "buy"
var shop_filter: String = "all"
var weapon_category_filter:String="all"
var weapon_category_buttons:Dictionary={}
var melee_category_filter := "all"
var melee_category_buttons: Dictionary = {}
var weapon_category_row: HBoxContainer
var melee_category_row: HBoxContainer
var preview_zone:String="dam"
var show_deployment_survey := false
var deployment_night := false
var settlement_details := false
var settlement_key := ""
var workshop_pity: Label
var workshop_rate: Label
var sale_categories: Dictionary = DEFAULT_SALE_CATEGORIES.duplicate()
var sale_qualities: Array = DEFAULT_SALE_QUALITIES.duplicate()
var collection_filter: String = "all"
var collection_quality: int=-2
var collection_view: String="cards"
var selected_tiers: Dictionary = {"dam":"normal", "lab":"normal", "harbor":"normal","hell":"black","heaven":"black"}
var selected_no_return_depth := 0
var deployment_difficulty_controls: Dictionary = {}
var deploy_map_group:String="standard"
var collection_page:int=0
var exhibit_id := ""
var exhibit_body: VBoxContainer
var upgrade_protection:Dictionary={}
var purchase_quantities: Dictionary = {}
var purchase_prices: Dictionary = {}
var purchase_buttons: Dictionary = {}
var shop_ammo_grades: Dictionary = {}
var shop_ammo_quality: OptionButton
const SHOP_PAGE_SIZE: int=8
var shop_page_index: int=0
var shop_list: VBoxContainer
var order_forms: VBoxContainer
var order_controls: VBoxContainer
var order_preview: GameHUD.ItemIcon
var order_name: Label
var order_description: Label
var order_unit: Label
var active_offer := ""
var shelf_buttons := {}
var shop_pager: Label
var shop_previous: Button
var shop_next: Button
var shop_filter_buttons: Dictionary={}
var shop_scroll_positions: Dictionary={}
var shop_visible_key: String=""
var offers_cache: Dictionary={}
var filtered_offers_cache: Dictionary={}
var balance_label: Label
var rendered_key: String=""
var warehouse_query: String = ""
var warehouse_search: LineEdit
var warehouse_pending_uid := ""
var warehouse_equipped_hash := 0
var warehouse_filter: String = "all"
var warehouse_melee_filter: String = "all"
var warehouse_page: int = 0
var warehouse_rows: Array = []
var warehouse_by_uid: Dictionary = {}
var warehouse_cache_key: String = ""
var warehouse_pager: Label
var warehouse_previous: Button
var warehouse_next: Button
var warehouse_heading: Label
var warehouse_selection: String = ""
var warehouse_render_revision: int = -1
var warehouse_grid: ExternalItemGrid
var warehouse_category_buttons: Dictionary = {}
var warehouse_melee_row: HBoxContainer
var warehouse_melee_buttons: Dictionary = {}
var warehouse_grid_fit: Vector2
var warehouse_display_key: String=""
var warehouse_counts: Dictionary={}
var warehouse_multi: bool=false
var warehouse_sale_label: Label
var warehouse_sale_button: Button
var deploy_zone: String=""
var ammo_purchase_drafts:Dictionary={}
var ammo_grade_drafts:Dictionary={}
var chip_host_uid: String = ""
var chip_slot: int = -1
var chip_details: VBoxContainer
var chip_footer: VBoxContainer
var workshop_equipped_list: VBoxContainer
var chip_sockets: Dictionary = {}
var chip_mounts: Array = []
var chip_layout_signature: Array = []
var workshop_host: VBoxContainer
var workshop_layout_signature: Array = []
var workshop_expand: Button
var enhancement_single:Button
var enhancement_auto:Button
var enhancement_quote:Label
var enhancement_status:Label
var history_page: int=0
var loadout_inventory_hash: int=0
var loadout_credits: int=0
var loadout_stock_revision: int=-1
var deployment_active: bool=false
var deploy_step: int=0
var selected_insurance := "none"
var selected_slot: String="weapon"
var quick_page: String="detail"
var loadout_folded := false
var quick_offer_page: int=0
var loadout_right: VBoxContainer
var loadout_gear: VBoxContainer
var loadout_active_slot: String=""
var loadout_workspace_height:float=480.0
var settlement_checked: Dictionary={}
var settlement_multi: bool=false
var settlement_sale_label: Label
var settlement_sale_button: Button



func setup(owner_hud) -> void:
	hud = owner_hud
	game = hud.game
	state = hud.state
	skin_ui=SkinUI.new();skin_ui.setup(hud)
	gunsmith_ui=GunsmithUI.new();gunsmith_ui.setup(hud)
	affix_automation.setup(hud)

func navigate(destination: String) -> void:
	if destination!="workshop":game.stop_auto_enhancement("已离开强化页面。",false)
	set_route(destination)
	hud.rebuild_current_panel()

func set_route(destination: String) -> void:
	if destination=="forge":destination="forge_tasks"
	if destination=="test_forge_rooms" and not game.test_sandbox_active():destination="home"
	match destination:
		"blueprints":
			workshop_page = "equipment"
			destination = "workshop"
		"forge_workshop":
			destination = "black_market"
		"gunsmith", "workshop_chip":
			workshop_page = "gunsmith" if destination == "gunsmith" else "chips"
			destination = "workshop"
	tab=destination
	if destination=="collection":reset_collection_filters()
	if destination=="bestiary":field_archive.reset()
	if destination=="car_collection":car_collection.reset()
	if destination=="racing":racing.reset()
	deployment_active = destination in ["deploy","loadout","insurance","launch"]
	if destination in ["deploy","loadout"]:
		deploy_zone=""
		deploy_step=0
		selected_no_return_depth=0
		selected_insurance="none"
		deployment_night=false
		tab="loadout"
		if destination == "deploy":
			for id:String in RaidCatalog.maps():
				var info:Dictionary=game.forge_map_view(id)
				if int(info.get("selected",0))>0:
					preview_zone=id
					break

func reset_collection_filters() -> void:
	collection_filter="all";collection_quality=-2;collection_page=0;collection_view="cards"

func _set_collection_quality(quality:int) -> void:
	collection_quality=quality;collection_page=0
	if _collection_matches().is_empty():collection_filter="all"
	hud.rebuild_current_panel()

func render(parent: Node) -> void:
	_remember_shop_scroll()
	var context:String=str(game.active_profile_slot)+":"+str(game.expedition.skins.account_seed)
	if context!=account_key:
		forge_ui.zone="dam"
		forge_ui.chapter=1
		ammo_purchase_drafts.clear()
		settlement_key = ""
		ammo_grade_drafts.clear()
		shop_ammo_grades.clear()
		affix_automation.reset()
		elemental_ui.reset()
		sale_categories=DEFAULT_SALE_CATEGORIES.duplicate()
		sale_qualities=DEFAULT_SALE_QUALITIES.duplicate()
		account_key=context;checked.clear();settlement_checked.clear();warehouse_cache_key="";warehouse_display_key="";warehouse_page=0;hud.selected_uid="";skin_ui.skin_uid="";skin_ui.gun_uid="";skin_ui.last_rewards=[];gunsmith_ui.gun_uid="";gunsmith_ui.candidate_uid=""
		chip_host_uid = ""
		chip_slot = -1
		selected_no_return_depth = 0
		selected_insurance = "none"
		car_collection.reset()
		pet_collection.reset()
		field_archive.reset()
		racing.reset()
	if tab == "facilities":
		tab = "workshop"
		workshop_page = "equipment"
	rendered_key=_render_key()
	if tab=="boss_challenge_result":
		if boss_challenge.render_result(parent,hud):return
		tab="boss_challenge"
	_render_navigation(parent)
	var page: VBoxContainer
	if tab in ["home", "loadout", "warehouse", "deploy", "operator", "insurance", "launch", "workshop", "shop", "black_market", "growth", "awakening", "elemental", "secure_storage", "car_collection", "pets", "racing", "garage", "forge_tasks"]:
		page = hud._vbox(parent, 10)
	else:
		page = hud._scroll(parent, 0)
	page.name = "HarborPage_" + tab
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if tab == "deploy":
		deployment_active = true
	if deployment_active and tab in ["deploy", "operator", "loadout", "insurance", "launch"] and not hud.coop_ui.active():
		if not RaidCatalog.maps().has(preview_zone):
			preview_zone = "dam"
		var artwork_zone := deploy_zone if not deploy_zone.is_empty() else preview_zone
		page = DeploymentVisual.workspace(page, hud, artwork_zone, tab == "loadout", deployment_night and tab!="loadout")
		if tab not in ["loadout","insurance"]:
			var phase := 0 if tab == "deploy" and deploy_zone.is_empty() else 1 if tab=="operator" else 3 if tab=="launch" else 2
			_dispatch_header(page, phase)
	match tab:
		"home":_hub(page)
		"forge_tasks":forge_ui.archive(page,self)
		"test_forge_rooms":forge_ui.practice_rooms(page,self)
		"boss_challenge":boss_challenge.render(page,hud)
		"garage":Dispatch.garage(page,self)
		"racing":
			_garage_return(page)
			racing.render(page,hud)
		"coop":hud.coop_ui.render(page)
		"loadout":_loadout(page)
		"insurance":_insurance(page)
		"launch":_launch(page)
		"operator":_operator_selection(page)
		"history":_history(page)
		"warehouse":_warehouse(page)
		"deploy":_deploy(page)
		"workshop":_workshop_tabs(page)
		"shop":_shop_tabs(page)
		"black_market":black_market.render(page,self)
		"collection":_collection(page)
		"car_collection":
			_garage_return(page)
			car_collection.render(page,hud)
		"pets":pet_collection.render(page,hud)
		"achievements":field_archive.render_trophies(page,hud)
		"bestiary":field_archive.render_bestiary(page,hud)
		"trade":_trade(page)
		"skins":skin_ui.render_collection(page)
		"skin_pool":skin_ui.render_pool(page)
		"gunsmith":gunsmith_ui.render(page)
		"growth":hud.talent_ui.render(page,hud)
		"awakening":hud.talent_ui.render_awakening(page,hud)
		"elemental":elemental_ui.render(page,hud)
		"secure_storage":preload("res://scripts/secure_storage_ui.gd").render(page,hud)

func _garage_return(parent: Node) -> void:
	var back := HarborUI.button(hud,"← 港口车库",_activate_route.bind("garage"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(back)

func _render_navigation(parent: Node) -> void:
	navigation_buttons.clear()
	var frame := _card(parent)
	var rule := HarborUI.panel_style(HarborUI.INK, HarborUI.LINE, 3)
	rule.set_border_width_all(0)
	rule.border_width_bottom = 1
	frame.add_theme_stylebox_override("panel", rule)
	var navigation: HBoxContainer = hud._hbox(frame, 5)
	navigation.name = "HarborNavigation"
	var width: float = hud.get_viewport().get_visible_rect().size.x
	var compact := width < 1060
	var menus := HarborUI.NavigationMenus.new()
	menus.name = "HarborNavigationMenus"
	hud.modal.add_child(menus)
	menus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_nav_button(navigation, ["大厅","home"],compact)
	_add_nav_group(navigation,menus,CHALLENGE_ROUTE,compact)
	_add_nav_button(navigation, ["仓库", "warehouse"], compact)
	for group in NAV_GROUPS:
		_add_nav_group(navigation, menus, group, compact)
	_add_nav_button(navigation, ["战绩", "history"], compact)
	if game.coop_available():
		_add_nav_button(navigation, ["组队", "coop"], compact)
	_add_nav_button(navigation, ["设置", "settings"], compact)
	var divider := VSeparator.new()
	navigation.add_child(divider)
	balance_label = hud._label(hud._money(game.expedition.credits), 13 if compact else 15, HarborUI.AMBER)
	navigation.add_child(balance_label)

func _add_nav_group(parent: HBoxContainer, menus: HarborUI.NavigationMenus, group: Array, compact: bool) -> void:
	var routes: Array = group[3]
	var selected: bool = routes.any(func(route): return route[1] == tab)
	var trigger := Button.new()
	trigger.name = "BaseNavGroup_" + str(group[1])
	trigger.text = str(group[0]) + " ▾"
	_style_nav_button(trigger, group[2], selected, compact)
	parent.add_child(trigger)
	HarborUI.animate_choice(trigger, "visual", 1.085 if compact else 1.09)
	var menu := PanelContainer.new()
	menu.name = "BaseNavMenu_" + str(group[1])
	menu.custom_minimum_size.x = 168
	var style := HarborUI.round_edges(HarborUI.shell_style(5), 7)
	style.bg_color = Color("101c27", 0.99)
	style.border_color = HarborUI.BRASS
	menu.add_theme_stylebox_override("panel", style)
	var columns: VBoxContainer = hud._vbox(menu, 2)
	var first_available: Button
	for route in routes:
		var row := _add_nav_button(columns, route, compact)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.pressed.connect(menus.dismiss, CONNECT_DEFERRED)
		if first_available == null and not row.disabled:
			first_available = row
	trigger.disabled = first_available == null
	menus.bind_group(trigger, menu, first_available)

func _add_nav_button(parent: Container, route: Array, compact: bool) -> Button:
	var destination: String = route[1]
	var selected := destination == tab or (destination == "home" and tab in ["deploy","operator","loadout","insurance","launch","forge_tasks","test_forge_rooms","garage","car_collection","racing"])
	var title: String = route[0]
	var button: Button = hud._button(title, _activate_route.bind(destination))
	button.name = "BaseNav_" + destination
	_style_nav_button(button, destination, selected, compact)
	button.disabled = _route_disabled(destination)
	parent.add_child(button)
	if parent is VBoxContainer:
		HarborUI.animate_choice(button, "column", 1.20)
	else:
		HarborUI.animate_choice(button, "visual", 1.08 if compact else 1.09)
	navigation_buttons[destination] = button
	return button

func _style_nav_button(button: Button, icon_name: String, selected: bool, compact: bool) -> void:
	HarborUI.style_button(button, selected, true)
	button.icon = HarborUI.icon("warehouse" if icon_name == "secure_storage" else "awakening" if icon_name == "elemental" else icon_name)
	button.add_theme_constant_override("icon_max_width", 15 if compact else 17)
	button.custom_minimum_size.y = 40
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13 if compact else 15)

func _route_disabled(destination: String) -> bool:
	var coop_ui: CoopUI = hud.coop_ui
	if destination == "coop":
		return not game.coop_available() or game.test_sandbox_active()
	return destination != "settings" and coop_ui != null and (coop_ui.preparation_locked() or (game.in_raid and coop_ui.active()))

func _activate_route(destination: String) -> void:
	if _route_disabled(destination):
		return
	match destination:
		"settings": hud.toggle_panel("settings")
		_: navigate(destination)

func _section(parent:Node,_code:String,title:String,subtitle:String="") -> void:
	var row=hud._hbox(parent,12)
	row.add_child(HarborUI.heading(hud._label(title,26,HarborUI.PAPER)))
	if not subtitle.is_empty():
		var note=hud._paragraph(subtitle,12,Color("8194a8"));note.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(note)

func _card(parent: Node, accent: Color = HarborUI.LINE) -> PanelContainer:
	var card: PanelContainer = hud._panel(parent)
	card.add_theme_stylebox_override("panel", HarborUI.panel_style(HarborUI.INK, accent))
	return card

func _stat(parent:Node,title:String,value:String,accent:Color=Color("75d7df")) -> void:
	var cell=_card(parent);cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var col=hud._vbox(cell,3);col.add_child(hud._label(title,11,Color("8194a8")));col.add_child(hud._label(value,20,accent))

func _scene(parent:Node,zone:String,height:int=200) -> MapEmblem:
	var image=MapEmblem.new();image.zone=zone;image.custom_minimum_size=Vector2(160,height);image.size_flags_horizontal=Control.SIZE_EXPAND_FILL;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;image.clip_contents=true
	parent.add_child(image);return image

func _hub(parent: Node) -> void:
	var hero := Control.new()
	hero.name = "LighthouseHarborHero"
	hero.custom_minimum_size.y = 320
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.clip_contents = true
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(hero)
	HarborUI.scene(hero, true, 0.48, "res://assets/ui/harbor_atlas/shelter-desk.jpg")
	var weather := HarborUI.WindowRain.new()
	hero.add_child(weather)
	weather.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", HarborUI.panel_style(Color.TRANSPARENT, HarborUI.BRASS, 0))
	hero.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + edge, 28)
	hero.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hero_copy: VBoxContainer = hud._vbox(inset, 12)
	var upper_space: Control = hud._spacer(hero_copy, 0)
	upper_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper_space.size_flags_stretch_ratio = 1.35
	hero_copy.add_child(hud._label("归港　／　行动准备", 14, Color("e4bd7d")))
	var heading: Label = HarborUI.heading(hud._label("灯塔避难所", 54, HarborUI.PAPER))
	heading.add_theme_color_override("font_shadow_color", HarborUI.INK)
	heading.add_theme_constant_override("shadow_offset_y", 2)
	hero_copy.add_child(heading)
	var dispatch: VBoxContainer = hud._vbox(hero_copy, 12)
	dispatch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dispatch.custom_minimum_size.x = 326
	_render_readiness(dispatch)
	var actions: HBoxContainer = hud._hbox(dispatch, 10)
	var first_voyage: bool = game.first_voyage_available()
	var deploy := HarborUI.button(hud, "首航 · 潮汐水坝  →" if first_voyage else "行动部署   →", _confirm_first_voyage if first_voyage else _activate_route.bind("deploy"), true)
	deploy.name = "BeginDeployment"
	deploy.custom_minimum_size = Vector2(185, 46)
	deploy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy.add_theme_font_size_override("font_size", 20)
	deploy.disabled = _route_disabled("deploy")
	actions.add_child(deploy)
	HarborUI.animate_choice(deploy, "visual", 1.085)
	var challenge := HarborUI.button(hud, "自行整备" if first_voyage else "首领挑战", _custom_first_deployment if first_voyage else _activate_route.bind("boss_challenge"))
	challenge.name = "OpenBossChallenge"
	challenge.custom_minimum_size.x = 112
	challenge.disabled = _route_disabled("boss_challenge")
	actions.add_child(challenge)
	HarborUI.animate_choice(challenge)
	if not first_voyage:
		var hint: Dictionary = game.learning_hint()
		if not hint.is_empty():
			var lesson := HarborUI.button(hud, str(hint.text)+"  →", game.open_learning_hint)
			lesson.name = "PortLearningHint"
			lesson.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lesson.custom_minimum_size.x = 300
			dispatch.add_child(lesson)
	if game.test_sandbox_active():
		var coins := HarborUI.button(hud, "测试金币", func(): hud.toggle_panel("coin_editor"))
		coins.size_flags_horizontal = Control.SIZE_SHRINK_END
		dispatch.add_child(coins)
	var lower_space: Control = hud._spacer(hero_copy, 0)
	lower_space.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var destinations: HBoxContainer = hud._hbox(hero_copy, 12)
	destinations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_harbor_destination(destinations, "HarborWarehouse", "仓库", "穿戴与物资交接", "warehouse", "res://assets/ui/aftertide/outfitter.jpg")
	_harbor_destination(destinations, "HarborMissionDesk", "神铸站任务", "查看章节与首通奖励", "forge_tasks", "res://assets/ui/aftertide/beacon.jpg")
	_harbor_destination(destinations, "HarborGarageDoor", "港口车库", "车模、赛道与单车成就", "garage", "res://assets/ui/racing_venues/garage.webp")
	if game.test_sandbox_active():
		_harbor_destination(destinations, "HarborTestForgeRooms", "任务首领直达", "选择战区与首领，直接进房", "test_forge_rooms", "res://assets/ui/deployment/heaven.webp")

func _harbor_destination(row: HBoxContainer, key: String, title: String, detail: String, destination: String, illustration: String) -> void:
	var tile := HarborUI.button(hud, "", _activate_route.bind(destination))
	tile.name = key
	tile.accessibility_name = title
	tile.accessibility_description = detail
	tile.custom_minimum_size = Vector2(148, 82)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.disabled = _route_disabled(destination)
	tile.clip_contents = true
	row.add_child(tile)
	var canvas := Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.clip_contents = true
	tile.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.offset_left = 3
	canvas.offset_right = -3
	canvas.offset_top = 3
	canvas.offset_bottom = -3
	HarborUI.scene(canvas, true, .53, illustration)
	var caption := VBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(caption)
	caption.position = Vector2(14, 26)
	caption.add_theme_constant_override("separation",0)
	for label: Label in [hud._label(title, 19, HarborUI.PAPER),hud._label(detail,12,Color("e2dacc"))]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_constant_override("outline_size",3)
		label.add_theme_color_override("font_outline_color",Color("152223"))
		caption.add_child(label)
	HarborUI.animate_choice(tile, "visual", 1.035)

func _custom_first_deployment() -> void:
	game.skip_first_voyage()
	_activate_route("deploy")

func _confirm_first_voyage() -> void:
	if not game.first_voyage_available() or hud.modal.find_child("FirstVoyageDispatch",true,false):
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "FirstVoyageDispatch"
	dialog.title = "首航出发"
	dialog.dialog_text = "医生 · 水坝白天 · 普通难度\n使用起始手枪与仓内补给，入场 0 金币。\n第一次失败可返还起始手枪一次。"
	dialog.ok_button_text = "确认出发"
	dialog.cancel_button_text = "返回"
	hud.modal.add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		game.start_first_voyage()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func _render_readiness(parent: Node) -> void:
	var strip := _card(parent, HarborUI.LINE)
	strip.name = "HarborReadiness"
	strip.add_theme_stylebox_override("panel", HarborUI.round_edges(HarborUI.panel_style(Color("132625e6"), HarborUI.LINE, 10), 5))
	var row: HBoxContainer = hud._hbox(strip, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var labels: VBoxContainer = hud._vbox(row, 3)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var health: Label = hud._label("生命  %.0f / %.0f" % [state.health, state.max_health()], 15, HarborUI.PAPER)
	health.name = "HarborHealth"
	labels.add_child(health)
	var ready: Dictionary = game.loadout_readiness()
	var status: Label = hud._label("整备就绪" if ready.ready else str(ready.issues[0]), 12, HarborUI.MUTED if ready.ready else HarborUI.AMBER)
	status.clip_text = true
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.mouse_filter = Control.MOUSE_FILTER_STOP
	status.tooltip_text = "\n".join(ready.issues)
	labels.add_child(status)
	for slot in ["weapon", "secondary"]:
		var equipped: Dictionary = state.get_equipped(slot)
		if not equipped.is_empty():
			var art := _item_art(row, equipped, Vector2(65, 31))
			art.tooltip_text = str(state.catalog[equipped.id].name)
			art.mouse_filter = Control.MOUSE_FILTER_PASS

func _go_deploy_step(step: int) -> void:
	deployment_active=true;deploy_step=step
	if step==0:tab="loadout"
	elif step==1:deploy_zone="";tab="deploy"
	elif step==2:tab="operator"
	elif step==3:tab="deploy"
	elif step==4:tab="insurance"
	else:tab="launch"
	hud.rebuild_current_panel()

func _operator_selection(parent: Node) -> void:
	var workspace: Vector2 = hud._workspace_content_size()
	var selected_id: String = game.operators.selected_id
	var open_air: Control = hud._spacer(parent, 0)
	open_air.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var roster: HBoxContainer = hud._hbox(parent, 8)
	roster.name = "OperatorRoster"
	var height := clampf(workspace.y * .48, 154, 365)
	for id: String in OperatorPortrait.OPERATORS + OperatorPortrait.ADDITIONAL_OPERATORS:
		var definition: Dictionary = game.operators.DEFINITIONS[id]
		var pick: Button = hud._button(str(definition.name), game.select_operator.bind(id))
		pick.name = "Operator_" + id
		pick.tooltip_text = str(definition.skill_name)
		pick.custom_minimum_size.y = height
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.clip_contents = true
		pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeploymentVisual.choice_style(pick, id == selected_id, height - 40.0)
		var plate: StyleBoxFlat = pick.get_theme_stylebox("normal").duplicate()
		plate.bg_color = Color("233c41b8") if id == selected_id else Color("172b3280")
		plate.border_color = Color("e4bd7d") if id == selected_id else Color("92acaa6a")
		plate.border_width_bottom = 3 if id == selected_id else 1
		pick.add_theme_stylebox_override("normal", plate)
		roster.add_child(pick)
		var thumbnail: TextureRect = OperatorPortrait.new(id, true)
		thumbnail.name = "OperatorPortrait_" + id
		pick.add_child(thumbnail)
		thumbnail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		thumbnail.offset_left = 8.0
		thumbnail.offset_right = -8.0
		thumbnail.offset_top = 8.0
		thumbnail.offset_bottom = -35.0
		HarborUI.animate_choice(pick, "row", 1.28, thumbnail)
	var detail := _deployment_card(parent)
	var description: VBoxContainer = hud._vbox(detail, 7)
	var skill: Dictionary = game.operators.info(selected_id)
	var rank: int = game.operators.talent_level(selected_id)
	var heading: HBoxContainer = hud._hbox(description, 12)
	heading.add_child(hud._label("%s  ·  %s" % [skill.name, skill.skill_name], 20, HarborUI.PAPER))
	heading.add_child(hud._label("技能 %d / 4 · 冷却 %.0f 秒" % [rank + 1, float(skill.cooldown_total)], 13, HarborUI.MUTED))
	heading.add_child(HarborUI.info_button(hud, str(skill.skill_name), func(contents): contents.add_child(hud._paragraph(str(skill.description), 15, hud.PAPER))))
	description.add_child(hud._paragraph(str(game.operators.DEFINITIONS[selected_id].description), 15, HarborUI.PAPER))
	var gap: Control = hud._spacer(parent, 0)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var actions: HBoxContainer = hud._hbox(parent, 12)
	actions.add_child(hud._button("← 返回地图", func(): _go_deploy_step(1)))
	var confirm := HarborUI.button(hud, "确认角色 · 选择难度 →", _go_deploy_step.bind(3), true)
	confirm.name = "ConfirmOperator"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.custom_minimum_size.y = 42
	actions.add_child(confirm)

func _history(parent: Node) -> void:
	var records: Array = game.expedition.history
	var book := Stationery.inset(parent,hud,10)
	book.get_parent().name="ActionJournalArtwork"
	var mast:HBoxContainer=hud._hbox(book,10)
	mast.add_child(HarborUI.heading(hud._label("行动战绩",32,Stationery.INK)))
	mast.add_spacer(false)
	Stationery.stamp(mast,hud,"港务归档",Stationery.APPROVED)
	if records.is_empty():
		_empty_history(book)
		return

	var wins := 0
	var earnings := 0
	for record in records:
		wins += int(record.get("success", false))
		if record.get("entry_value_known", false):
			earnings += int(record.get("net_value", 0))
	var summary: HBoxContainer = hud._hbox(book, 16)
	summary.add_child(hud._label("撤离 %d / %d" % [wins, records.size()], 16, Stationery.APPROVED))
	summary.add_child(hud._label("累计净收益  " + hud._money(earnings), 16, Stationery.INK))
	var legend := HarborUI.info_button(hud, "净收益", func(body):
		body.add_child(hud._paragraph("净收益 = 带出估值＋金币保险返还 − 带入估值 − 入场费 − 保费。旧局资料缺失时不计入累计。", 15, hud.PAPER))
	)
	summary.add_child(legend)

	var pages := maxi(1, ceili(float(records.size()) / 7))
	history_page = clampi(history_page, 0, pages - 1)
	var sheet := _card(book)
	Stationery.sheet(sheet,6)
	var table: VBoxContainer = hud._vbox(sheet, 2)
	var headings: HBoxContainer = hud._hbox(table, 12)
	_history_columns(headings, ["日期", "行动区域", "档位", "用时", "结果", "净收益"], Stationery.PENCIL)
	headings.add_child(hud._label("详情", 13, Stationery.PENCIL))
	for index in range(history_page * 7, mini(records.size(), (history_page + 1) * 7)):
		var report: Dictionary = records[index]
		var success := bool(report.get("success", false))
		var outcome := "成功撤离" if success else "撤离失败"
		var zone := str(report.get("map_name", report.get("map_id", "行动区")))
		var date := str(report.get("ended_at", "")).replace("T", " ").substr(5, 11)
		var seconds := int(report.get("duration", 0))
		var known := bool(report.get("entry_value_known", false))
		var net := int(report.get("net_value", 0))
		var value: String = ("+" if net > 0 else "") + hud._money(net) if known else "未记录"
		var panel := _card(table, Color("2e4247"))
		var line := HarborUI.panel_style(Color("e7ddc5") if index % 2 == 0 else Stationery.PAPER, Stationery.RULE, 4)
		line.set_border_width_all(0)
		line.border_width_bottom = 1
		panel.add_theme_stylebox_override("panel", line)
		var row: HBoxContainer = hud._hbox(panel, 12)
		_history_columns(row, [date, zone, report.get("tier_name", report.get("tier", "")), "%02d:%02d" % [seconds / 60, seconds % 60], outcome, value], Stationery.APPROVED if success else Stationery.SEAL)
		row.add_child(HarborUI.info_button(hud, outcome + " · " + zone, _history_detail.bind(report)))
	var pager: HBoxContainer = hud._hbox(book, 10)
	pager.add_child(hud._button("上一页", func(): history_page = maxi(0, history_page - 1);hud.rebuild_current_panel()))
	pager.add_child(hud._label("%d / %d 页 · 最近 %d 次" % [history_page + 1, pages, records.size()], 13, Stationery.PENCIL))
	pager.add_child(hud._button("下一页", func(): history_page = mini(pages - 1, history_page + 1);hud.rebuild_current_panel()))

func _history_columns(row: HBoxContainer, values: Array, accent: Color) -> void:
	for index in range(values.size()):
		var value: Label = hud._label(str(values[index]), 14, accent if index >= 4 else Stationery.INK)
		value.custom_minimum_size.x = [72, 105, 43, 43, 70, 80][index]
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if index == 1:
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)

func _history_detail(parent: Node, report: Dictionary) -> void:
	var zone := str(report.get("map_id", report.get("map", "dam")))
	_scene(parent, zone, 140)
	parent.add_child(hud._label(str(report.get("operator_name", "医生")), 19, HarborUI.PAPER))
	parent.add_child(hud._label("击败 %d" % int(report.get("kills", 0)), 14, hud.MUTED))
	var known := bool(report.get("entry_value_known", false))
	var entry_value: String = hud._money(int(report.get("entry_value", 0))) if known else "未记录"
	parent.add_child(hud._label("带入 %s  ·  带出 %s  ·  门票 %s" % [entry_value, hud._money(int(report.get("carried_value", 0))), hud._money(int(report.get("entry_fee", 0)))], 14, HarborUI.PAPER))
	if int(report.get("insurance_premium",0))>0:
		parent.add_child(hud._paragraph("保费 %s · 保险返还 %s"%[hud._money(int(report.insurance_premium)),hud._money(int(report.get("insurance_payout",0)))],13,HarborUI.MUTED))
	var reason := str(report.get("reason", ""))
	if not reason.is_empty():
		parent.add_child(hud._paragraph(reason, 14, hud.MUTED))

func _empty_history(parent: Node) -> void:
	var card := _card(parent,HarborUI.LINE)
	card.name="EmptyHistory"
	Stationery.sheet(card,16)
	var row: HBoxContainer = hud._hbox(card,16)
	var text_column: VBoxContainer = hud._vbox(row,10)
	text_column.custom_minimum_size.x=224
	text_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text_column.alignment=BoxContainer.ALIGNMENT_CENTER
	var icon := TextureRect.new()
	icon.texture=HarborUI.icon("history")
	icon.modulate=Stationery.PENCIL
	icon.custom_minimum_size=Vector2(30,30)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text_column.add_child(icon)
	text_column.add_child(hud._label("暂无行动记录",23,Stationery.INK))
	text_column.add_child(hud._paragraph("完成一次行动后，战绩会显示在这里。",14,Stationery.PENCIL))

func _loadout(parent: Node) -> void:
	loadout_stock_revision=game.expedition.revision
	loadout_inventory_hash=state.inventory.hash();loadout_credits=game.expedition.credits;loadout_active_slot=state.active_weapon_slot
	var workspace:Vector2=hud._workspace_content_size()
	if deployment_active:
		workspace -= Vector2(18, 18)
	const LoadoutTheme = preload("res://scripts/lighthouse_ui.gd")
	var narrow := workspace.x < 1160
	var right_width: float = 0 if narrow and loadout_folded else clampf(workspace.x * 0.205, 234, 380)
	var gear_width: float = clampf(workspace.x * 0.173, 224, 280)
	var bag_width: float = maxf(260.0,workspace.x-gear_width-right_width-24.0)
	loadout_workspace_height = maxf(280.0, workspace.y - 142.0 - (48.0 if deployment_active else 0.0))
	var fitted: Dictionary = hud._bag_layout(loadout_workspace_height - 54, bag_width - 6)
	if workspace.x >= 1100 and right_width > 0:
		var unused: float = clampf(bag_width - float(fitted.size.x) - 12, 0, maxf(0.0, 390 - right_width))
		right_width += unused
		bag_width -= unused
	if quick_page == "detail" and state.get_item(hud.selected_uid).is_empty():
		hud.selected_uid = str(state.equipped.get(selected_slot, ""))
	var presets=hud._hbox(parent,8)
	var kits := HarborUI.button(hud,"一键配装",_open_presets)
	kits.name="OpenLoadoutPresets"
	kits.icon=HarborUI.icon("loadout")
	presets.add_child(kits)
	if narrow:
		var fold:Button=hud._button("展开检视" if loadout_folded else "收起检视",func():
			loadout_folded=not loadout_folded
			hud.rebuild_current_panel())
		fold.name="ToggleLoadoutInspector"
		presets.add_child(fold)
	var columns=hud._hbox(parent,12)
	columns.name = "HarborLoadout"
	loadout_gear=hud._vbox(columns,6);loadout_gear.custom_minimum_size.x=gear_width
	_render_loadout_gear()
	var bag=hud._vbox(columns,6);bag.custom_minimum_size.x=bag_width;bag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hud.carry_heading(bag, "随身携行")
	hud._bag_grid(bag, loadout_workspace_height - 54, bag_width - 6, false)
	var status = hud._hbox(bag, 8)
	var readout = hud._label("%.1f / %.0f kg · 空余 %d 格" % [state.weight(), state.capacity(), hud._available_cells()-state.occupied_cells()], 11, LoadoutTheme.MUTED)
	readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(readout)
	hud._auto_organize_control(status)
	loadout_right=hud._vbox(columns,6);loadout_right.custom_minimum_size.x=right_width
	loadout_right.visible=not narrow or not loadout_folded
	if loadout_right.visible:_render_loadout_right()
	if deployment_active:
		var foot=hud._hbox(parent,10)
		foot.add_child(hud._button("← 返回大厅",func():navigate("home")))
		var next=hud._button("整备完成 · 选择地图 →",func():_go_deploy_step(1),true)
		next.name="LoadoutContinue"
		next.size_flags_horizontal=Control.SIZE_EXPAND_FILL;foot.add_child(next)

func _open_presets() -> void:
	var sheet := _order_sheet("LoadoutPresetGallery","选择套装",640)
	if sheet.is_empty():return
	var body: VBoxContainer=sheet.content
	var close: Callable=sheet.close
	for key: String in game.expedition.loadout_presets():
		var preset: Dictionary=game.expedition.loadout_presets()[key]
		var strip := _card(body,Color(GameCatalog.RARITY_COLORS[int(preset.rarity)]))
		var line: HBoxContainer=hud._hbox(strip,8)
		for id: String in [preset.weapons[0],preset.armor[0],preset.armor[1],preset.armor[3]]:
			_item_art(line,{"id":id,"rarity":preset.rarity,"qty":1},Vector2(42,40))
		var pick := HarborUI.button(hud,str(preset.name),func():
			close.call()
			_confirm_preset(key))
		pick.name="Preset_"+key
		pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(pick)

func _confirm_preset(key: String) -> void:
	var quote: Dictionary=game.loadout_quote(key)
	var sheet := _order_sheet("LoadoutPresetConfirmation",str(quote.get("name","配装详情")),510)
	if sheet.is_empty():return
	var body: VBoxContainer=sheet.content
	var close: Callable=sheet.close
	var gallery:=GridContainer.new()
	gallery.columns=4
	body.add_child(gallery)
	for part: Dictionary in quote.items:
		var cell: VBoxContainer=hud._vbox(gallery,3)
		_item_art(cell,{"id":part.item_id,"rarity":part.rarity,"qty":part.qty},Vector2(66,42))
		cell.add_child(hud._label(str(state.catalog[part.item_id].name),11,HarborUI.PAPER))
	body.add_child(hud._paragraph("原装备与物资入仓；副武器和保险箱保留。",13,HarborUI.MUTED))
	if not quote.ok:body.add_child(hud._paragraph(str(quote.message),13,HarborUI.AMBER))
	var actions: HBoxContainer=hud._hbox(body,10)
	actions.add_child(HarborUI.button(hud,"取消",close))
	var confirm:=HarborUI.button(hud,"确认购买 · "+hud._money(int(quote.credits)),func():
		close.call()
		game.buy_loadout(key),true)
	confirm.disabled=not quote.ok
	confirm.name="ConfirmLoadoutPurchase"
	actions.add_child(confirm)

func _render_loadout_gear() -> void:
	for node in loadout_gear.get_children():loadout_gear.remove_child(node);node.queue_free()
	hud.carry_heading(loadout_gear, "穿戴装备")
	hud._equipment_panel(loadout_gear,true,int(loadout_workspace_height))

func select_loadout_slot(slot: String) -> void:
	selected_slot = slot
	quick_offer_page = 0
	hud.selected_uid = str(state.equipped.get(slot, ""))
	hud.selected_external_key = ""
	quick_page = "shop" if hud.selected_uid.is_empty() else "detail"
	if is_instance_valid(hud.inventory_grid):
		hud.inventory_grid.selected_uid = hud.selected_uid
		hud.inventory_grid.queue_redraw()
	_inspect_loadout()

func show_ammo_for(slot: String) -> void:
	selected_slot = slot
	quick_page = "ammo"
	_inspect_loadout()

func on_loadout_item_selected(uid: String) -> void:
	hud.selected_uid=uid;quick_page="detail";_inspect_loadout()

func _inspect_loadout() -> void:
	if loadout_folded and hud._workspace_content_size().x<1160:
		loadout_folded=false
		hud.rebuild_current_panel()
	else:_render_loadout_right()

func _render_loadout_right() -> void:
	if not is_instance_valid(loadout_right) or loadout_right.is_queued_for_deletion():return
	const LoadoutTheme = preload("res://scripts/lighthouse_ui.gd")
	for node in loadout_right.get_children():loadout_right.remove_child(node);node.queue_free()
	hud.inventory_detail=null
	var tabs=hud._hbox(loadout_right,5)
	for choice in [["详情","detail"],["补弹药","ammo"],["仓库装备","shop"]]:
		var key: String=choice[1]
		var button=hud._button(choice[0],func():quick_page=key;_render_loadout_right(),quick_page==key)
		button.name = "LoadoutRoute_" + key
		LoadoutTheme.style_button(button, quick_page == key, true)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",12);button.custom_minimum_size.y=32;tabs.add_child(button)
	var content=hud._scroll(loadout_right,int(loadout_workspace_height-42.0))
	match quick_page:
		"ammo":_loadout_ammo(content)
		"detail":hud.inventory_detail=content;hud._populate_inventory_detail()
		_:_slot_shop(content)

func _slot_shop(parent: Node) -> void:
	var slot_id: String="weapon" if selected_slot=="secondary" else selected_slot
	var gear: Array=[]
	for item: Dictionary in game.expedition.warehouse:
		if state.catalog.get(item.id,{}).get("slot","")==slot_id:
			gear.append(item)
	gear.sort_custom(func(a,b):return GameCatalog.item_value(a)>GameCatalog.item_value(b))
	var pages:=maxi(1,ceili(gear.size()/5.0))
	quick_offer_page=clampi(quick_offer_page,0,pages-1)
	if gear.is_empty():
		parent.add_child(hud._paragraph("仓库里还没有这个部位的装备。",14,HarborUI.MUTED))
		parent.add_child(HarborUI.button(hud,"前往补给店",func():navigate("shop")))
		return
	for item: Dictionary in gear.slice(quick_offer_page*5,(quick_offer_page+1)*5):
		var row: HBoxContainer=hud._hbox(parent,6)
		_item_art(row,item,Vector2(44,36))
		var equip:=HarborUI.button(hud,"%s +%d"%[state.catalog[item.id].name,int(item.get("upgrade",0))],game.receive_external_item.bind("warehouse",item.uid,Vector2i(-1,-1),false,selected_slot))
		equip.name="EquipWarehouse_"+str(item.uid)
		equip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(equip)
	if pages>1:
		var pager: HBoxContainer=hud._hbox(parent,6)
		pager.add_child(hud._button("‹",func():quick_offer_page-=1;_render_loadout_right()))
		pager.add_child(hud._label("%d / %d"%[quick_offer_page+1,pages],12,HarborUI.MUTED))
		pager.add_child(hud._button("›",func():quick_offer_page+=1;_render_loadout_right()))

func _loadout_ammo(parent: Node) -> void:
	parent.add_child(hud._label("补充弹药",16,hud.MINT))
	parent.add_child(hud._paragraph("按所选品质取仓、补购。换弹优先使用随身最高品质。",11,hud.MUTED))
	var gun_count:int=0
	var ordered_slots := ["weapon", "secondary"]
	if selected_slot == "secondary":
		ordered_slots.reverse()
	for slot in ordered_slots:
		var gun:Dictionary=state.get_equipped(slot)
		if gun.is_empty() or state.catalog[gun.id].get("kind","")!="gun":continue
		gun_count+=1
		_ammo_gun_card(parent,slot,gun)
	if gun_count==0:
		parent.add_child(hud._paragraph("先在左侧装备枪械，就会显示它的对应弹药。",13,hud.MUTED))

func _ammo_quality_picker(control_name:String, grade:int, warehouse:bool)->OptionButton:
	var picker:=OptionButton.new()
	picker.name=control_name
	picker.accessibility_name="弹药补给品质" if warehouse else "弹药购买品质"
	picker.tooltip_text=picker.accessibility_name
	picker.fit_to_longest_item=false
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var first:=-1 if warehouse else 0
	var last:=GameCatalog.RAINBOW_AMMO_TIER if warehouse else GameCatalog.SHOP_AMMO_MAX_QUALITY
	for tier in range(first,last+1):
		var title:="自动 · 优先高品" if tier<0 else str(GameCatalog.RARITY_NAMES[tier])
		if tier==GameCatalog.RAINBOW_AMMO_TIER:title="虹彩 · 仅取仓"
		picker.add_item(title)
		picker.set_item_metadata(tier-first,tier)
	picker.select(clampi(grade,first,last)-first)
	HarborUI.style_button(picker)
	return picker

func _ammo_gun_card(parent:Node,slot:String,gun:Dictionary,compact:bool=false)->void:
	var uid:String=str(gun.uid)
	var ammo_id:String=str(state.catalog[gun.id].ammo_type)
	var card:PanelContainer=hud._panel(parent);card.name="AmmoGunCard_"+slot
	var body:VBoxContainer=hud._vbox(card,5)
	if not compact:body.add_child(hud._label(str(state.catalog[gun.id].name),14,GameCatalog.quality_color(gun)))
	var self_loading:=GameCatalog.ForgeGear.uses_internal_magazine(state.catalog[gun.id])
	var caliber:String=state.catalog[ammo_id].name
	body.add_child(hud._label("可选强化弹 · "+caliber if self_loading else caliber,12,HarborUI.PAPER))
	var options:HBoxContainer=hud._hbox(body,5)
	var quality:=_ammo_quality_picker("SupplyAmmoQuality_"+slot,int(ammo_grade_drafts.get(uid,-1)),true)
	options.add_child(quality)
	var quantity:=SpinBox.new()
	quantity.name="BuyAmmoQuantity_"+slot
	quantity.min_value=1;quantity.max_value=9999;quantity.step=1
	quantity.value=int(ammo_purchase_drafts.get(uid,60))
	quantity.suffix="发";quantity.update_on_text_changed=true
	quantity.custom_minimum_size.x=76
	options.add_child(quantity)
	var stock:Label=hud._paragraph("",12,HarborUI.MUTED)
	stock.name="AmmoStock_"+slot
	body.add_child(stock)
	var buy:=HarborUI.button(hud,"取用强化弹" if self_loading else "补充",func():
		game.supply_deployment_ammo(slot,uid,int(quantity.value),int(quality.get_item_metadata(quality.selected))),true)
	buy.name="BuyAmmo_"+slot
	body.add_child(buy)
	var update:=func():
		ammo_purchase_drafts[uid]=int(quantity.value)
		ammo_grade_drafts[uid]=int(quality.get_item_metadata(quality.selected))
		var quote: Dictionary=game.deployment_ammo_quote(slot,uid,int(quantity.value),ammo_grade_drafts[uid])
		stock.text="仓库 %d 发"%int(quote.from_stock)
		if quote.ok and int(quote.purchase)>0:
			stock.text+="　补购%s %d 发"%[str(GameCatalog.RARITY_NAMES[int(quote.grade)]).left(2),int(quote.purchase)]
		buy.text="确认补充 · "+hud._money(int(quote.get("credits",0)))
		buy.disabled=not quote.ok
		if not quote.ok:stock.text=str(quote.message)
	quantity.value_changed.connect(func(_v:float):update.call())
	quality.item_selected.connect(func(_index:int):update.call())
	update.call()

func _warehouse(parent: Node) -> void:
	var workspace:Vector2=hud._workspace_content_size()
	var rail_width := clampf(workspace.x * .145, 132.0, 202.0)
	var storage_width := clampf((workspace.x-rail_width-24.0)*.48, 262.0, 660.0)
	var bag_width := workspace.x - rail_width - storage_width - 24.0
	var body_height := maxf(360, workspace.y - 92.0)
	var row: HBoxContainer = hud._hbox(parent,12)
	row.name="WarehouseWorktable"
	row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var index: VBoxContainer = hud._vbox(row, 8)
	index.custom_minimum_size.x=rail_width
	_render_warehouse_categories(index)
	var storage: VBoxContainer = hud._vbox(row,6)
	storage.custom_minimum_size.x=storage_width
	warehouse_heading=HarborUI.heading(hud._label("",19,HarborUI.PAPER))
	storage.add_child(warehouse_heading)
	_render_warehouse_melee_filters(storage)
	var search_row: HBoxContainer = hud._hbox(storage,6)
	warehouse_search = LineEdit.new()
	warehouse_search.name = "WarehouseSearch"
	warehouse_search.placeholder_text = "搜索名称 / 型号"
	warehouse_search.text = warehouse_query
	warehouse_search.clear_button_enabled = true
	warehouse_search.custom_minimum_size.y = 34
	warehouse_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.add_child(warehouse_search)
	warehouse_search.text_changed.connect(_set_warehouse_query)
	var organize := HarborUI.button(hud, "一键整理", _sort_warehouse)
	organize.name = "WarehouseSort"
	organize.tooltip_text = "按品质从高到低排列，再把同类物品排在一起。"
	search_row.add_child(organize)
	warehouse_grid_fit=Vector2(storage_width-4,body_height-182.0)
	warehouse_grid=ExternalItemGrid.new();warehouse_grid.configure(state,game,"warehouse",Vector2i(12,10),_warehouse_cell_size())
	warehouse_grid.checked=checked;warehouse_grid.multi_select=warehouse_multi
	warehouse_grid.record_selected.connect(func(key:String):hud.selected_external_key="";hud._select_grid_item(key);_refresh_warehouse_selection())
	warehouse_grid.record_toggled.connect(_toggle_warehouse_sale)
	storage.add_child(warehouse_grid)
	var pager=hud._hbox(storage,7)
	warehouse_previous=hud._button("‹",func():_set_warehouse_page(warehouse_page-1));warehouse_previous.tooltip_text="上一页";pager.add_child(warehouse_previous)
	warehouse_pager=hud._label("",12,hud.MUTED);warehouse_pager.size_flags_horizontal=Control.SIZE_EXPAND_FILL;warehouse_pager.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;pager.add_child(warehouse_pager)
	warehouse_next=hud._button("›",func():_set_warehouse_page(warehouse_page+1));warehouse_next.tooltip_text="下一页";pager.add_child(warehouse_next)
	var sale_row=hud._hbox(storage,4)
	var multi=hud._button("多选",func():warehouse_multi=not warehouse_multi;warehouse_grid.multi_select=warehouse_multi;hud.notify("点击格子勾选，点击出售才会交易。"),warehouse_multi)
	multi.toggle_mode=true;multi.button_pressed=warehouse_multi
	multi.add_theme_stylebox_override("pressed",hud._style(Color("253849"),Color("eab66b"),3))
	multi.add_theme_color_override("font_pressed_color",hud.PAPER)
	sale_row.add_child(multi)
	var sale_scope: Button = hud._button("一键出售", _open_bulk_sale.bind(true), true)
	sale_scope.name = "WarehouseSaleScope"
	sale_row.add_child(sale_scope)
	sale_row.add_child(hud._button("清空",func():checked.clear();_update_warehouse_sale()))
	warehouse_sale_button=hud._button("出售勾选",func():_sell_warehouse_checked(),true);sale_row.add_child(warehouse_sale_button)
	for button in sale_row.get_children():button.add_theme_font_size_override("font_size",12);button.custom_minimum_size.y=30
	warehouse_sale_label=hud._label("",12,hud.ORANGE);storage.add_child(warehouse_sale_label)
	var bag=hud._vbox(row,6);bag.custom_minimum_size.x=bag_width;bag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var operator_row: HBoxContainer = hud._hbox(bag,8)
	var portrait := OperatorPortrait.new(game.operators.selected_id)
	portrait.custom_minimum_size = Vector2(30,30)
	operator_row.add_child(portrait)
	operator_row.add_child(HarborUI.heading(hud._label("随身携行",19,HarborUI.PAPER)))
	operator_row.add_child(hud._label(str(game.operators.info().name),13,HarborUI.MUTED))
	_warehouse_equipment_strip(bag)
	hud._bag_grid(bag,body_height-119.0,bag_width-8.0,false)
	var transfer=hud._hbox(bag,6)
	transfer.add_child(hud._button("随身物资入库",func():game.store_all_base()))
	transfer.add_child(HarborUI.info_button(hud, "转移物品", func(content): content.add_child(hud._paragraph("拖动格子里的物品可在仓库与随身物品间转移。Shift + 点击或双击取出一组弹药、药品，选中物品也可按数量转移。", 14, HarborUI.PAPER))))
	var details: VBoxContainer = hud._vbox(index, 4)
	details.size_flags_vertical=Control.SIZE_EXPAND_FILL
	details.add_child(HarborUI.heading(hud._label("物资检视",15,HarborUI.MUTED)))
	hud.inventory_detail=hud._scroll(details, 40)
	warehouse_display_key=""
	_render_warehouse_rows();_refresh_warehouse_detail()

func _warehouse_equipment_strip(parent: VBoxContainer) -> void:
	var row: HBoxContainer = hud._hbox(parent, 3)
	row.name = "WarehouseWornEquipment"
	hud.equipment_targets.clear()
	warehouse_equipped_hash = state.equipped.hash()
	for spec in [["weapon","主"], ["secondary","副"], ["helmet","头"], ["vest","胸"], ["legs","腿"], ["backpack","包"], ["rig","挂"]]:
		var slot := str(spec[0])
		var item := state.get_equipped(slot)
		var uid := str(item.get("uid", ""))
		var worn: Button = hud._button(str(spec[1]) if uid.is_empty() else "", hud._select_grid_item.bind(uid))
		worn.name = "WarehouseWorn_" + slot
		worn.custom_minimum_size = Vector2(24, 34)
		worn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if uid.is_empty():worn.tooltip_text = "空槽"
		else:hud.item_hover.bind(worn,state.get_item.bind(uid),"拖到仓库或背包可卸下。")
		hud.equipment_targets[slot] = worn
		row.add_child(worn)
		if uid.is_empty():
			continue
		var icon := GameHUD.ItemIcon.new()
		icon.setup(state, game)
		icon.entry = item
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		worn.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 3
		icon.offset_right = -3
		worn.gui_input.connect(func(event: InputEvent): hud._gear_drag_input(event, uid))

func _render_warehouse_categories(parent: Node) -> void:
	warehouse_category_buttons.clear()
	parent.add_child(HarborUI.heading(hud._label("仓库目录", 20, HarborUI.PAPER)))
	var available: float = hud._workspace_content_size().y - 225.0
	var gap := 3.0
	var row_height := clampf(floorf((available - 10 - gap * (WAREHOUSE_CATEGORIES.size()-1)) / WAREHOUSE_CATEGORIES.size()), 34, 42)
	var rail := ScrollContainer.new()
	rail.name = "WarehouseCategoryScroll"
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.follow_focus = true
	rail.custom_minimum_size.y = minf(maxf(160.0,available), (row_height+gap)*WAREHOUSE_CATEGORIES.size()-gap+10)
	parent.add_child(rail)
	var categories: VBoxContainer = hud._vbox(rail,int(gap))
	categories.name = "WarehouseCategories"
	categories.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	var normal := HarborUI.round_edges(HarborUI.panel_style(Color("203532f2"), Color("52635b"), 0), 3)
	var hover := HarborUI.round_edges(HarborUI.panel_style(Color("314743"), Color("8a9a86"), 0), 3)
	var active := HarborUI.round_edges(HarborUI.panel_style(Color("4e4637"), Color("c79b65"), 0), 3)
	active.border_width_left = 3
	var focus := HarborUI.round_edges(HarborUI.panel_style(Color.TRANSPARENT, HarborUI.PAPER, 0), 3)
	for option in WAREHOUSE_CATEGORIES:
		var key: String = option[0]
		var button := WarehouseCategory.new()
		button.name = "WarehouseCategory_" + key
		button.title = option[1]
		button.caption = option[3]
		var item_id: String = option[4]
		if not item_id.is_empty():
			button.specimen = {"id":item_id,"qty":1}
			button.item_data = state.catalog[item_id]
		button.pressed.connect(_set_warehouse_filter.bind(key))
		button.toggle_mode = true
		button.button_group = group
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.clip_contents = true
		button.custom_minimum_size.y = row_height
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", active)
		button.add_theme_stylebox_override("hover_pressed", active)
		button.add_theme_stylebox_override("focus", focus)
		categories.add_child(button)
		HarborUI.animate_choice(button, "column", 1.20)
		warehouse_category_buttons[key] = button

func _update_warehouse_categories() -> void:
	for option in WAREHOUSE_CATEGORIES:
		var key: String = option[0]
		var button: WarehouseCategory = warehouse_category_buttons.get(key)
		if not is_instance_valid(button): continue
		button.group_count = warehouse_counts.get(key, 0)
		button.set_pressed_no_signal(warehouse_filter == key)
		button.tooltip_text = "%s · %d 组" % [option[2],button.group_count]
		button.accessibility_name = "%s，%d 组" % [option[1],button.group_count]
		button.queue_redraw()

func _render_warehouse_melee_filters(parent: Node) -> void:
	warehouse_melee_buttons.clear()
	warehouse_melee_row = hud._hbox(parent, 3)
	warehouse_melee_row.name = "WarehouseMeleeFilters"
	var group := ButtonGroup.new()
	for key: String in ["all"] + GameCatalog.MELEE_SUBTYPES.keys():
		var name: String = GameCatalog.MELEE_SUBTYPES.get(key, "全部")
		var button: Button = hud._button(name, _set_warehouse_melee_filter.bind(key))
		button.name = "WarehouseMelee_" + key
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 24
		button.add_theme_font_size_override("font_size", 12)
		HarborUI.style_button(button, false, true)
		button.add_theme_stylebox_override("pressed", HarborUI.round_edges(HarborUI.panel_style(Color("dca25f", 0.17), Color.TRANSPARENT, 4)))
		button.add_theme_stylebox_override("hover_pressed", HarborUI.round_edges(HarborUI.panel_style(Color("dca25f", 0.27), Color.TRANSPARENT, 4)))
		button.add_theme_color_override("font_pressed_color", HarborUI.AMBER)
		button.add_theme_color_override("font_hover_pressed_color", HarborUI.AMBER)
		warehouse_melee_row.add_child(button)
		HarborUI.animate_choice(button)
		warehouse_melee_buttons[key] = button
	warehouse_melee_row.visible = warehouse_filter == "melee"

func _warehouse_cell_size() -> float:
	var reserved: float = warehouse_melee_row.get_combined_minimum_size().y + 6.0 if warehouse_filter == "melee" else 0.0
	return minf(warehouse_grid_fit.x/12.0, maxf(14.0,(warehouse_grid_fit.y-reserved-InventoryGrid.HEADER_HEIGHT)/10.0))

func _warehouse_revision() -> int:
	return int(game.expedition.get("revision"))

func _warehouse_model() -> void:
	var key: String = str(game.expedition.get_instance_id())+":"+str(_warehouse_revision())+":"+str(game.expedition.warehouse.size())+":"+warehouse_query+":"+warehouse_filter
	if warehouse_filter == "melee": key += ":" + warehouse_melee_filter
	if key == warehouse_cache_key:return
	warehouse_cache_key = key
	warehouse_rows.clear()
	warehouse_by_uid.clear()
	warehouse_counts.clear()
	var query: String = warehouse_query.strip_edges().to_lower()
	for entry in game.expedition.warehouse:
		warehouse_by_uid[str(entry.uid)] = entry
		var data: Dictionary = state.catalog.get(entry.id,{})
		if not query.is_empty() and query not in (str(data.get("name",""))+" "+str(entry.id)).to_lower():continue
		warehouse_counts["all"] = int(warehouse_counts.get("all",0)) + 1
		var kind: String = str(data.get("kind",""))
		var box: String=_warehouse_box(kind,str(entry.id))
		warehouse_counts[box]=int(warehouse_counts.get(box,0))+1
		var favorite := bool(entry.get("favorite",false))
		if favorite:warehouse_counts["favorite"]=int(warehouse_counts.get("favorite",0))+1
		if warehouse_filter!="all" and warehouse_filter!=box and not (warehouse_filter=="favorite" and favorite): continue
		if warehouse_filter=="melee" and warehouse_melee_filter!="all" and data.get("melee_subtype","")!=warehouse_melee_filter:continue
		warehouse_rows.append(entry)

func warehouse_item(uid: String) -> Dictionary:
	_warehouse_model()
	return warehouse_by_uid.get(uid,{})

func focus_warehouse_item(uid: String) -> void:
	var entry := warehouse_item(uid)
	if entry.is_empty():
		return
	var data: Dictionary = state.catalog.get(entry.id, {})
	var category := _warehouse_box(str(data.get("kind", "")),str(entry.id))
	if warehouse_filter != "all" and (warehouse_filter != "favorite" or not bool(entry.get("favorite", false))):
		warehouse_filter = category
	if warehouse_filter == "melee" and warehouse_melee_filter != str(data.get("melee_subtype", "")):
		warehouse_melee_filter = "all"
	var query := warehouse_query.strip_edges().to_lower()
	if not query.is_empty() and query not in (str(data.get("name", "")) + " " + str(entry.id)).to_lower():
		warehouse_query = ""
		if is_instance_valid(warehouse_search):
			warehouse_search.text = ""
	warehouse_pending_uid = uid
	hud.selected_uid = uid


func _warehouse_box(kind: String, item_id: String="") -> String:
	if item_id==ExpeditionState.SECURE_CASE_CORE:return "mod"
	if kind=="gun":return "weapon"
	if kind=="melee":return "melee"
	if kind=="equipment":return "equipment"
	if kind=="ammo":return "ammo"
	if kind=="medicine":return "supply"
	if kind=="attachment":return "attachment"
	if kind=="plugin":return "chip"
	if kind=="upgrade":return "mod"
	return "collectible"

func _sort_warehouse() -> void:
	warehouse_page = 0
	game.sort_base_warehouse()
	_render_warehouse_rows()

func _set_warehouse_query(value: String) -> void:
	warehouse_query=value;warehouse_page=0;_render_warehouse_rows()

func _set_warehouse_filter(value: String) -> void:
	warehouse_filter=value;warehouse_page=0;_render_warehouse_rows()

func _set_warehouse_melee_filter(value: String) -> void:
	warehouse_melee_filter=value;warehouse_page=0;_render_warehouse_rows()

func _set_warehouse_page(value: int) -> void:
	warehouse_page=clampi(value,0,maxi(0,warehouse_grid.pages.size()-1))
	warehouse_grid.page=warehouse_page;warehouse_grid.queue_redraw();_warehouse_pager()

func _warehouse_pager() -> void:
	warehouse_pager.text="%d / %d 页 · %d 组"%[warehouse_page+1,maxi(1,warehouse_grid.pages.size()),warehouse_rows.size()]
	warehouse_previous.disabled=warehouse_page<=0
	warehouse_next.disabled=warehouse_page>=warehouse_grid.pages.size()-1

func _render_warehouse_rows() -> void:
	_warehouse_model()
	if warehouse_display_key!=warehouse_cache_key:
		var records: Array=[]
		for entry in warehouse_rows:records.append({"key":str(entry.uid),"item":entry})
		warehouse_grid.set_records(records,warehouse_page)
		warehouse_display_key=warehouse_cache_key
	if not warehouse_pending_uid.is_empty():
		for page_index in range(warehouse_grid.pages.size()):
			if warehouse_grid.pages[page_index].any(func(record): return str(record.key) == warehouse_pending_uid):
				warehouse_grid.page = page_index
				break
		warehouse_pending_uid = ""
	warehouse_page=warehouse_grid.page
	warehouse_heading.text="分类仓库   ·   %d 组"%game.expedition.warehouse.size()
	_update_warehouse_categories()
	warehouse_melee_row.visible = warehouse_filter == "melee"
	if warehouse_melee_row.visible:
		for key in warehouse_melee_buttons: warehouse_melee_buttons[key].set_pressed_no_signal(key == warehouse_melee_filter)
	var pixels := _warehouse_cell_size()
	if not is_equal_approx(warehouse_grid.cell_size, pixels):
		warehouse_grid.cell_size = pixels
		warehouse_grid.custom_minimum_size = Vector2(warehouse_grid.dimensions)*pixels+Vector2(0,InventoryGrid.HEADER_HEIGHT)
	for option in WAREHOUSE_CATEGORIES:
		if option[0]==warehouse_filter:
			warehouse_grid.heading=option[1]
			warehouse_grid.queue_redraw()
			break
	_warehouse_pager();_refresh_warehouse_selection();_update_warehouse_sale()
	warehouse_render_revision=_warehouse_revision();rendered_key=_render_key()

func _refresh_warehouse_selection() -> void:
	warehouse_selection=hud.selected_uid
	if is_instance_valid(warehouse_grid):warehouse_grid.selected_key=hud.selected_uid;warehouse_grid.queue_redraw()

func _sale_allowed(entry: Dictionary) -> bool:
	return not entry.is_empty() and str(entry.get("uid","")) not in state.equipped.values() and not bool(entry.get("favorite",false))

func _sale_group(entry:Dictionary) -> String:
	var kind:String=str(state.catalog.get(entry.get("id",""),{}).get("kind",""))
	if kind=="collectible":return "valuable"
	if kind in ["gun","melee"]:return "weapon"
	if kind=="equipment":return "equipment"
	if kind=="ammo":return "ammo"
	if kind=="medicine":return "supply"
	if kind in ["attachment","plugin","upgrade"]:return "mod"
	return "other"

func _bulk_sale_allowed(entry:Dictionary) -> bool:
	return _sale_allowed(entry) and bool(sale_categories.get(_sale_group(entry),false)) and bool(sale_qualities[GameCatalog.quality_tier(entry)])

func _sale_category_controls(parent:Node, columns: int = 0, changed: Callable = Callable()) -> void:
	var row: Container
	if columns > 0:
		var grid := GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override("h_separation", 5)
		grid.add_theme_constant_override("v_separation", 5)
		parent.add_child(grid)
		row = grid
	else:
		row = hud._hbox(parent, 8)
		row.add_child(hud._label("类别",12,hud.MUTED))
	for option in [["valuable","藏品"],["weapon","武器"],["equipment","装具"],["ammo","弹药"],["supply","药品"],["mod","配件 / 芯片"],["other","其他"]]:
		var key: String = option[0]
		var choice := Button.new()
		choice.name = "SaleCategory_" + key
		choice.text = option[1]
		choice.toggle_mode = true
		choice.button_pressed = bool(sale_categories[key])
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size.y = 28
		choice.add_theme_font_size_override("font_size",12)
		HarborUI.style_button(choice)
		choice.add_theme_stylebox_override("pressed", HarborUI.panel_style(Color("3f3327"), HarborUI.AMBER, 4))
		choice.add_theme_stylebox_override("hover_pressed", HarborUI.panel_style(Color("504234"), HarborUI.AMBER, 4))
		choice.add_theme_color_override("font_pressed_color", HarborUI.AMBER)
		choice.add_theme_color_override("font_hover_pressed_color", HarborUI.AMBER)
		choice.toggled.connect(func(enabled: bool):
			sale_categories[key] = enabled
			if changed.is_valid(): changed.call())
		row.add_child(choice)

func _sale_quality_controls(parent: Node, changed: Callable = Callable()) -> void:
	var row: HBoxContainer = hud._hbox(parent, 5)
	row.add_child(hud._label("品质",12,hud.MUTED))
	var labels := ["白", "绿", "蓝", "紫", "金", "红", "彩"]
	for tier in range(labels.size()):
		var color := Color(GameCatalog.RARITY_COLORS[tier])
		var choice := Button.new()
		choice.text = labels[tier]
		choice.add_theme_font_size_override("font_size", 14)
		HarborUI.style_button(choice)
		choice.name = "SaleQuality_%d" % tier
		choice.toggle_mode = true
		choice.button_pressed = bool(sale_qualities[tier])
		choice.tooltip_text = GameCatalog.RARITY_NAMES[tier]
		choice.custom_minimum_size.y = 30
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_theme_stylebox_override("normal", HarborUI.panel_style(HarborUI.INK, HarborUI.LINE, 4))
		choice.add_theme_stylebox_override("hover", HarborUI.panel_style(HarborUI.PANEL, color, 4))
		choice.add_theme_stylebox_override("pressed", HarborUI.panel_style(Color(color, 0.23), color, 4))
		choice.add_theme_stylebox_override("hover_pressed", HarborUI.panel_style(Color(color, 0.34), color, 4))
		choice.add_theme_color_override("font_color", HarborUI.MUTED)
		choice.add_theme_color_override("font_pressed_color", color)
		choice.add_theme_color_override("font_hover_pressed_color", color)
		choice.toggled.connect(func(enabled: bool):
			sale_qualities[tier] = enabled
			if changed.is_valid(): changed.call())
		row.add_child(choice)

func _order_sheet(name: String, heading: String, minimum_width: float, show_close: bool = true) -> Dictionary:
	if is_instance_valid(hud.modal.get_node_or_null(name)):
		return {}
	var overlay := BulkSaleOverlay.new()
	overlay.name = name
	overlay.z_index = 24
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.modal.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.04, 0.055, 0.76)
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			overlay.dismiss())
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HarborUI.shell_style(18))
	card.custom_minimum_size.x = minimum_width
	center.add_child(card)
	var content: VBoxContainer = hud._vbox(card, 9)
	var header: HBoxContainer = hud._hbox(content, 8)
	var title: Label = hud._label(heading, 20, HarborUI.PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if show_close:
		var close: Button = hud._button("关闭", overlay.dismiss)
		header.add_child(close)
		close.grab_focus()
	return {"content":content,"close":overlay.dismiss}

func _open_bulk_sale(warehouse: bool) -> void:
	var sheet := _order_sheet("BulkSaleSheet","仓库一键出售" if warehouse else "战利品一键出售",526)
	if not sheet.is_empty():
		_bulk_sale_sheet(sheet.content,warehouse,sheet.close)

func warehouse_stack_actions(parent: VBoxContainer, entry: Dictionary, kind: String) -> void:
	var uid := str(entry.uid)
	var unit := "发" if kind=="ammo" else "份"
	var quote: Dictionary = game.expedition.warehouse_quantity_quote(uid)
	if not quote.get("ok",false):
		return
	parent.add_child(hud._paragraph("每组最多 %d %s · 同品质共 %d %s" % [int(quote.stack_limit),unit,int(quote.available),unit],12,HarborUI.MUTED))
	var take := HarborUI.button(hud,"取出一组 · %d%s" % [int(quote.default_quantity),unit],func():game.withdraw_warehouse_quantity(uid),true)
	take.name = "WithdrawWarehouseStack"
	take.disabled = int(quote.default_quantity)<=0
	parent.add_child(take)
	var custom := HarborUI.button(hud,"按数量取出…",_open_warehouse_quantity.bind(entry,unit,false))
	custom.name = "WithdrawWarehouseQuantity"
	custom.disabled = int(quote.available)<=0
	parent.add_child(custom)
	var sale := HarborUI.button(hud,"出售同类…",_open_warehouse_quantity.bind(entry,unit,true))
	sale.name = "SellWarehouseQuantity"
	sale.disabled = int(quote.sellable)<=0
	if sale.disabled:
		sale.tooltip_text = "仓库内没有可出售的同品质库存。"
	parent.add_child(sale)
	for button: Button in [take,custom,sale]:
		button.add_theme_font_size_override("font_size",13)

func _open_warehouse_quantity(entry: Dictionary, unit: String, selling: bool) -> void:
	var uid := str(entry.uid)
	var quote: Dictionary = game.expedition.warehouse_quantity_quote(uid)
	var available := int(quote.get("sellable" if selling else "available",0))
	if available<=0:
		return
	var sheet := _order_sheet("WarehouseQuantitySheet","出售同类物品" if selling else "按数量取出",312)
	if sheet.is_empty():
		return
	var body: VBoxContainer = sheet.content
	var close: Callable = sheet.close
	var grade := GameCatalog.quality_tier(entry)
	var title: String = str(state.catalog[entry.id].name)
	body.add_child(hud._quality_text(title+" · "+GameCatalog.quality_name(entry),15,entry,true))
	body.add_child(hud._label("%s %d %s" % ["同品质可出售" if selling else "同品质可取出",available,unit],13,HarborUI.MUTED))
	var controls: HBoxContainer = hud._hbox(body,6)
	var count := SpinBox.new()
	count.name = "WarehouseQuantity"
	count.min_value = 1
	count.max_value = available
	count.step = 1
	count.value = clampi(int(quote.default_quantity),1,available)
	count.suffix = unit
	count.update_on_text_changed = true
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(count)
	controls.add_child(HarborUI.button(hud,"全部",func():count.value=available))
	var summary: Label = hud._label("",14,HarborUI.AMBER)
	body.add_child(summary)
	var confirm := HarborUI.button(hud,"确认出售" if selling else "确认取出",func():
		var quantity := int(count.value)
		close.call()
		if selling:game.sell_warehouse_quantity(uid,quantity)
		else:game.withdraw_warehouse_quantity(uid,quantity)
	,true)
	confirm.name = "ConfirmWarehouseQuantity"
	body.add_child(confirm)
	var update := func(_quantity: float):
		var quantity := int(count.value)
		var value: int = game.expedition.sale_value({"id":entry.id,"rarity":grade,"qty":quantity}) if selling else 0
		summary.text = ("预计获得 "+hud._money(value)) if selling else "取出 %d %s" % [quantity,unit]
	count.value_changed.connect(update)
	update.call(count.value)
	count.get_line_edit().grab_focus()
	count.get_line_edit().select_all()

func _bulk_sale_sheet(parent: Node, warehouse: bool, close: Callable) -> void:
	parent.add_child(hud._paragraph("默认选择白至金色藏品。穿戴与收藏锁定物品保留。",14,HarborUI.PAPER))
	var quote: Label = hud._label("",15,HarborUI.AMBER)
	quote.name = "BulkSaleQuote"
	quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bulk: Button = hud._button("确认出售", func():
		var uids := _bulk_sale_entries(warehouse).map(func(entry): return str(entry.uid))
		if uids.is_empty(): return
		close.call()
		game.sell_selected_items(uids)
	,true)
	bulk.name = "WarehouseBulkSale" if warehouse else "SettlementBulkSale"
	var update := func():
		var entries := _bulk_sale_entries(warehouse)
		var total := 0
		for entry in entries:
			total += game.expedition.sale_value(entry)
		quote.text = "%d 组物资 · %s" % [entries.size(), hud._money(total)]
		bulk.disabled = entries.is_empty()
	parent.add_child(hud._label("类别",12,hud.MUTED))
	_sale_category_controls(parent, 4, update)
	_sale_quality_controls(parent, update)
	var divider := HSeparator.new()
	parent.add_child(divider)
	var actions: HBoxContainer = hud._hbox(parent, 8)
	actions.add_child(quote)
	if warehouse:
		actions.add_child(hud._button("按范围勾选", func():
			_select_warehouse_bulk()
			close.call()
		))
	actions.add_child(bulk)
	update.call()

func _warehouse_bulk_uids() -> Array:
	return _bulk_sale_entries(true).map(func(entry): return str(entry.uid))

func _bulk_sale_entries(warehouse: bool) -> Array:
	var entries: Array = game.expedition.warehouse if warehouse else state.inventory
	return entries.filter(_bulk_sale_allowed)

func _select_warehouse_bulk() -> void:
	checked.clear()
	for uid in _warehouse_bulk_uids():checked[uid]=true
	_update_warehouse_sale()

func _toggle_warehouse_sale(uid: String) -> void:
	var entry: Dictionary=warehouse_item(uid)
	if not _sale_allowed(entry):hud.notify("收藏锁定与已装备物品不能出售。");return
	checked[uid]=not bool(checked.get(uid,false));_update_warehouse_sale()

func _warehouse_sale_items() -> Array:
	var result: Array=[]
	for key in checked:
		if bool(checked[key]) and _sale_allowed(warehouse_item(str(key))):result.append(str(key))
	return result

func _update_warehouse_sale() -> void:
	var uids: Array=_warehouse_sale_items()
	var value: int=0
	for uid in uids:value+=game.expedition.sale_value(warehouse_item(uid))
	if is_instance_valid(warehouse_sale_label):warehouse_sale_label.text="已选 %d 组 · %s"%[uids.size(),hud._money(value)]
	if is_instance_valid(warehouse_sale_button):warehouse_sale_button.disabled=uids.is_empty()
	if is_instance_valid(warehouse_grid):warehouse_grid.queue_redraw()

func _sell_warehouse_checked() -> void:
	game.sell_selected_items(_warehouse_sale_items());checked.clear()

func _refresh_warehouse_detail() -> void:
	if not is_instance_valid(hud.inventory_detail):return
	var scroll: int=hud.inventory_detail.get_parent().scroll_vertical
	for child in hud.inventory_detail.get_children():
		hud.inventory_detail.remove_child(child)
		child.queue_free()
	hud._populate_inventory_detail()
	hud.inventory_detail.get_parent().set_deferred("scroll_vertical",scroll)
	_refresh_warehouse_selection()

func _selected_tier(zone:String) -> String:
	var choices:Array=RaidCatalog.available_tiers(zone)
	var selected:String=str(selected_tiers.get(zone,choices[0]))
	if selected not in choices:selected=str(choices[0]);selected_tiers[zone]=selected
	return selected

func _deploy(parent: Node) -> void:
	if hud.coop_ui.active():
		hud.coop_ui.render(parent);return
	if deploy_zone=="":
		_render_destinations(parent)
		return

	var row: HBoxContainer = hud._hbox(parent,12)
	var tier_list := _deployment_brief(row,deploy_zone)
	tier_list.get_parent().name = "DeploymentTierRail"
	tier_list.add_child(hud._label("选择难度",15,HarborUI.MUTED))
	deployment_difficulty_controls = {"tiers":{},"ranks":{},"motion":null}
	for key: String in RaidCatalog.available_tiers(deploy_zone):
		var entry: Dictionary = RaidCatalog.tiers()[key]
		var caption := "%s  ·  %s入场  ·  %d分钟" % [entry.name,hud._money(RaidCatalog.entry_fee(deploy_zone,key)),int(entry.time_limit)/60]
		var tier_button: Button = hud._button(caption, _select_deployment_tier.bind(key))
		tier_button.name = "DeploymentTier_" + key
		tier_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tier_button.custom_minimum_size.y = 35
		HarborUI.animate_choice(tier_button,"column",1.15)
		tier_list.add_child(tier_button)
		deployment_difficulty_controls.tiers[key] = tier_button
	var actions: HBoxContainer = hud._hbox(tier_list,7)
	actions.add_child(HarborUI.button(hud,"返回角色",_go_deploy_step.bind(2)))
	var confirm := HarborUI.button(hud,"选择行动保险 →",_go_deploy_step.bind(4),true)
	confirm.name = "ConfirmDeploymentTier"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(confirm)
	deployment_difficulty_controls.confirm = confirm
	_add_no_return_depths(row)
	_refresh_deployment_difficulty()
	_show_rank_reveal(_selected_tier(deploy_zone)=="no_return",false)

func _select_deployment_tier(tier: String) -> void:
	var animate := (tier=="no_return") != (_selected_tier(deploy_zone)=="no_return")
	selected_tiers[deploy_zone] = tier
	_refresh_deployment_difficulty()
	if animate and is_instance_valid(deployment_difficulty_controls.get("reveal")):
		_show_rank_reveal(tier=="no_return",true)

func _selected_raid_depth(tier: String) -> int:
	return selected_no_return_depth if tier=="no_return" and game.expedition.can_deploy_no_return_rank(selected_no_return_depth,deploy_zone) else 0

func _add_no_return_depths(main_row: HBoxContainer) -> void:
	var width := clampf(hud._workspace_content_size().x*.42,326.0,530.0)
	var reveal := Control.new()
	reveal.name = "NoReturnRankReveal"
	reveal.clip_contents = true
	reveal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_row.add_child(reveal)
	deployment_difficulty_controls.reveal = reveal
	deployment_difficulty_controls.width = width

	var centered: VBoxContainer = hud._vbox(reveal)
	centered.alignment = BoxContainer.ALIGNMENT_CENTER
	centered.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	centered.offset_right = width
	var card := _deployment_card(centered)
	card.name = "NoReturnRankPanel"
	var contents: VBoxContainer = hud._vbox(card,8)
	contents.add_child(HarborUI.heading(hud._label("无人生还 · 进阶档位",22,HarborUI.PAPER)))
	var standard: HBoxContainer = hud._hbox(contents,10)
	var standard_button: Button = hud._button("标准",_select_no_return_depth.bind(0))
	standard_button.name = "NoReturnDepth_0"
	standard_button.custom_minimum_size = Vector2(86,34)
	standard.add_child(standard_button)
	deployment_difficulty_controls.ranks[0] = standard_button
	deployment_difficulty_controls.note = hud._paragraph("",13,HarborUI.MUTED)
	deployment_difficulty_controls.note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	standard.add_child(deployment_difficulty_controls.note)
	const RANKS_PER_ROW := 5
	var ranks: HBoxContainer
	for depth in range(1,RaidCatalog.MAX_NO_RETURN_DEPTH+1):
		if (depth-1)%RANKS_PER_ROW==0:
			ranks = hud._hbox(contents,6)
		var button: Button = hud._button("%d 档"%depth,_select_no_return_depth.bind(depth))
		button.name = "NoReturnDepth_%d"%depth
		button.custom_minimum_size.y = 40
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HarborUI.animate_choice(button,"row",1.42)
		ranks.add_child(button)
		deployment_difficulty_controls.ranks[depth] = button
	var profile: VBoxContainer = hud._vbox(contents,3)
	deployment_difficulty_controls.profile = profile
	profile.add_child(hud._label("相对标准难度的血量 / 伤害",12,HarborUI.MUTED))
	var comparisons: Dictionary = {}
	for kind: String in ["gunner","zombie","boss"]:
		var comparison: Label = hud._label("",13,HarborUI.PAPER)
		profile.add_child(comparison)
		comparisons[kind] = comparison
	deployment_difficulty_controls.comparisons = comparisons
	var armor: Label = hud._label("",13,HarborUI.PAPER)
	armor.name = "NoReturnArmorBonus"
	profile.add_child(armor)
	deployment_difficulty_controls.armor = armor
	var penetration: Label = hud._label("",13,HarborUI.PAPER)
	penetration.name = "NoReturnEnemyPenetration"
	profile.add_child(penetration)
	deployment_difficulty_controls.penetration = penetration
	deployment_difficulty_controls.effect = hud._paragraph("",13,HarborUI.AMBER)
	profile.add_child(deployment_difficulty_controls.effect)

func _refresh_deployment_difficulty() -> void:
	var confirm: Button = deployment_difficulty_controls.get("confirm")
	if not is_instance_valid(confirm):
		hud.rebuild_current_panel()
		return
	var tier := _selected_tier(deploy_zone)
	var selected := _selected_raid_depth(tier)
	for key: String in deployment_difficulty_controls.tiers:
		DeploymentVisual.choice_style(deployment_difficulty_controls.tiers[key],key==tier)
	confirm.text = "确认 %d 档 · 选择保险 →"%selected if selected>0 else "确认难度 · 选择保险 →"
	var unlocked: int = game.expedition.no_return_rank(deploy_zone)
	deployment_difficulty_controls.note.text = "单局击败全部首领并撤离后解锁 1 档。" if unlocked==0 else "已开放至 %d 档 · 全首领撤离解锁下一档"%unlocked
	for depth: int in deployment_difficulty_controls.ranks:
		var button: Button = deployment_difficulty_controls.ranks[depth]
		button.disabled = not game.expedition.can_deploy_no_return_rank(depth,deploy_zone)
		button.tooltip_text = "标准难度单局全首领撤离后解锁。" if depth==1 and button.disabled else "%d 档单局全首领撤离后解锁。"%(depth-1) if button.disabled else ""
		DeploymentVisual.choice_style(button,depth==selected,5.0,6.0)
		button.add_theme_color_override("font_disabled_color",HarborUI.MUTED)
		button.add_theme_stylebox_override("disabled",HarborUI.round_edges(HarborUI.panel_style(Color("17232b"),HarborUI.LINE,6),6))
	deployment_difficulty_controls.profile.visible = selected>0
	var armor: Label = deployment_difficulty_controls.armor
	armor.visible = selected>0
	if armor.visible:
		armor.text="额外护甲（点）  感染类 +%d  ·  人类 +%d  ·  首领 +%d" % [
			RaidCatalog.enemy_bonus_armor_points("zombie",selected),
			RaidCatalog.enemy_bonus_armor_points("gunner",selected),
			RaidCatalog.enemy_bonus_armor_points("boss",selected),
		]
		var penetration: Label = deployment_difficulty_controls.penetration
		penetration.text="敌人穿甲 %d 点"%int(RaidCatalog.enemy_armor_penetration(tier,selected))
		var reduction := RaidCatalog.depth_damage_reduction(selected)
		if reduction>0:penetration.text+="   ·   通用减伤 %d%%"%roundi(reduction*100.0)
	if selected>0:
		var labels := {"gunner":"人类","zombie":"感染类","boss":"战区首领"}
		for kind: String in labels:
			deployment_difficulty_controls.comparisons[kind].text = "%s    ×%s / ×%s" % [labels[kind],String.num(RaidCatalog.enemy_depth_health(kind,selected),2),String.num(RaidCatalog.enemy_depth_damage(kind,selected),2)]
		var effect: Label = deployment_difficulty_controls.effect
		var rainbow := RaidCatalog.rainbow_collection_clear_chance(deploy_zone,tier,selected)
		var previous_rainbow := RaidCatalog.rainbow_collection_clear_chance(deploy_zone,tier,selected-1)
		effect.text = "彩色藏品清图约 %s%% · 比上一级高 %s 个百分点"%[String.num(rainbow*100.0,2),String.num((rainbow-previous_rainbow)*100.0,2)]
		if selected > 5:
			var bonus := RaidCatalog.rainbow_route_depth_bonus(deploy_zone,tier,selected)
			effect.text = "彩色藏品清图约 %s%% · 高档加成 %s 个百分点"%[String.num(rainbow*100,2),String.num(bonus*100,2)]
		effect.visible = true
	rendered_key = _render_key()

func _show_rank_reveal(opened: bool, animate: bool) -> void:
	var reveal: Control = deployment_difficulty_controls.reveal
	var prior: Tween = deployment_difficulty_controls.motion
	if prior != null and prior.is_valid():
		prior.kill()
	var width: float = float(deployment_difficulty_controls.width) if opened else 0.0
	if not animate:
		reveal.visible = opened
		reveal.custom_minimum_size.x = width
		reveal.modulate.a = 1.0 if opened else 0.0
		return
	reveal.show()
	var motion := reveal.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	deployment_difficulty_controls.motion = motion
	motion.tween_property(reveal,"custom_minimum_size:x",width,.24)
	motion.tween_property(reveal,"modulate:a",1.0 if opened else 0.0,.18)
	if not opened:
		motion.finished.connect(reveal.hide)

func _select_no_return_depth(depth: int) -> void:
	if not game.expedition.can_deploy_no_return_rank(depth,deploy_zone):
		return
	selected_no_return_depth = depth
	_refresh_deployment_difficulty()

func _deployment_card(parent: Node) -> PanelContainer:
	var card: PanelContainer = hud._panel(parent)
	card.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("111e28", .90), Color(HarborUI.BRASS, .73), 13))
	return card

func _deployment_brief(row: HBoxContainer, zone: String) -> VBoxContainer:
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var card := _deployment_card(row)
	card.custom_minimum_size.x = clampf(hud._workspace_content_size().x * .34, 282, 446)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var content: VBoxContainer = hud._vbox(card, 8)
	content.add_child(HarborUI.heading(hud._paragraph(str(RaidCatalog.maps()[zone].name), 26, HarborUI.PAPER)))
	return content

func _dispatch_header(parent: Node, phase: int, title := "出击部署") -> void:
	var header: HBoxContainer = hud._hbox(parent, 12)
	header.add_child(HarborUI.heading(hud._label(title, 29, HarborUI.PAPER)))
	header.add_spacer(false)
	var steps := ["选图","干员","风险与保险","出击确认"]
	for i in steps.size():
		if i>0: header.add_child(hud._label("／",13,HarborUI.MUTED))
		header.add_child(hud._label(("◆ " if i==phase else "") + steps[i],14,Color("e4bd7d") if i==phase else HarborUI.PAPER))

func _render_destinations(parent: Node) -> void:
	var field: HBoxContainer = hud._hbox(parent, 16)
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var brief: VBoxContainer = hud._vbox(field, 7)
	brief.custom_minimum_size.x = clampf(hud._workspace_content_size().x * .34, 300, 454)
	brief.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brief.add_child(hud._label("目的地", 13, Color("e4bd7d")))
	brief.add_child(HarborUI.heading(hud._label(str(RaidCatalog.maps()[preview_zone].name), 37, HarborUI.PAPER)))
	brief.add_child(hud._paragraph(_map_summary(preview_zone), 15, HarborUI.PAPER))
	var annex: Dictionary = preload("res://scripts/raid_east_annex.gd").DATA[preview_zone]
	brief.add_child(hud._paragraph("东区　%s　·　%s"%[annex.name,annex.task], 15, Color("e4bd7d")))
	var modes: HBoxContainer = hud._hbox(brief,8)
	var survey := HarborUI.button(hud, "收起测绘图" if show_deployment_survey else "展开测绘图", _toggle_deployment_survey)
	survey.name = "ToggleDistrictSurvey"
	modes.add_child(survey)
	if hud.coop_ui.available(): modes.add_child(HarborUI.button(hud, "多人合作", hud.coop_ui.open))
	var scenic := Control.new()
	scenic.mouse_filter = Control.MOUSE_FILTER_STOP
	scenic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_child(scenic)
	scenic.gui_input.connect(_swipe_deployment_time)
	_render_time_picker(brief)
	var paper := Dispatch.Chart.new()
	paper.name = "DistrictSurvey"
	paper.zone = preview_zone
	paper.visible = show_deployment_survey
	paper.offer = {}
	var archive: Dictionary = game.forge_map_view(preview_zone)
	var chapter := int(archive.get("selected", 0))
	if chapter > 0:
		var record: Dictionary = preload("res://scripts/forge_chapters.gd").entry(preview_zone, chapter)
		if record.point != Vector2.ZERO:
			paper.offer = {"points":[record.point], "title":record.location}
			paper.pinned = true
	scenic.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var taskbar: HBoxContainer = hud._hbox(parent, 10)
	taskbar.alignment = BoxContainer.ALIGNMENT_BEGIN
	var file := HarborUI.button(hud, "任务案卷　·　" + (str(archive.chapters[chapter-1].title) if chapter>0 else "普通行动"), forge_ui.focus.bind(self,preview_zone,chapter))
	file.name = "ForgeDistrictFile"
	taskbar.add_child(file)
	if chapter > 0:
		taskbar.add_child(HarborUI.button(hud,"改为普通行动",forge_ui._clear.bind(self,preview_zone)))
	taskbar.add_spacer(false)
	taskbar.add_child(HarborUI.button(hud, "← 返回配装",_go_deploy_step.bind(0)))
	parent.add_child(HSeparator.new())
	var rail: HBoxContainer = hud._hbox(parent, 4)
	for destination: String in RaidCatalog.maps():
		var button := HarborUI.button(hud, str(RaidCatalog.maps()[destination].name), _preview_destination.bind(destination))
		button.name = "MapPreview_" + destination
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = "%s　·　%d 名地表首领"%[RaidCatalog.maps()[destination].name, RaidCatalog.maps()[destination].boss_count]
		DeploymentVisual.choice_style(button, destination == preview_zone, 5, 4)
		rail.add_child(button)
	var choose := HarborUI.button(hud, "选择干员　→", _confirm_destination, true)
	choose.name = "ConfirmDestination"
	choose.custom_minimum_size.y = 44
	rail.add_child(choose)

func _toggle_deployment_survey() -> void:
	show_deployment_survey = not show_deployment_survey
	hud.rebuild_current_panel()
	if hud.modal:
		var toggle := hud.modal.find_child("ToggleDistrictSurvey",true,false) as Button
		if toggle: toggle.grab_focus()

func trace_workshop_source(element: String) -> void:
	for source:String in preload("res://scripts/forge_chapters.gd").ZONES:
		var area:Dictionary=preload("res://scripts/forge_chapters.gd").REGIONS[source]
		if area.element==element:
			forge_ui.focus(self,source)
			return

func _launch_contract(zone: String,tier: String,depth: int) -> void:
	game.deploy_raid(zone,tier,depth,selected_insurance,deployment_night)
	deployment_active = not game.in_raid

func _render_time_picker(parent: VBoxContainer) -> void:
	var periods: HBoxContainer = hud._hbox(parent,8)
	periods.name="DeploymentDayNight"
	for choice: bool in [false,true]:
		var label := "☾  黑夜" if choice else "☀  白天"
		var cycle := HarborUI.button(hud,label,_pick_deployment_time.bind(choice),deployment_night==choice)
		cycle.name="DeploymentNight" if choice else "DeploymentDay"
		cycle.tooltip_text="也可在地图插画上向右拖动切换黑夜，向左拖动切回白天。"
		cycle.custom_minimum_size.y=38
		cycle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		HarborUI.animate_choice(cycle,"row",1.17)
		periods.add_child(cycle)
	if deployment_night:
		parent.add_child(hud._paragraph("能见度下降 · 建议安装战术灯",13,HarborUI.AMBER))

func _swipe_deployment_time(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and absf(event.relative.x) >= 5.0:
		_pick_deployment_time(event.relative.x>0.0)

func _pick_deployment_time(night: bool) -> void:
	if deployment_night==night or game.tutorial_active():return
	deployment_night=night
	hud.rebuild_current_panel()

func focus_route_selection(key: int, backwards: bool) -> bool:
	if key not in [KEY_TAB, KEY_DOWN, KEY_UP, KEY_LEFT, KEY_RIGHT]: return false
	var id: String
	if tab == "racing" and not racing.choosing_vehicle:
		id = "RacingVenue_" + racing.selected_track
	elif tab == "deploy" and deploy_zone == "":
		id = "MapPreview_" + preview_zone
	else: return false
	var selected := hud.modal.find_child(id,true,false) as Button
	if not is_instance_valid(selected): return false
	var owner := selected.get_viewport().gui_get_focus_owner()
	if owner == null or not hud.modal.is_ancestor_of(owner):
		selected.grab_focus()
	elif key == KEY_TAB:
		var target := owner.find_prev_valid_focus() if backwards else owner.find_next_valid_focus()
		if target: target.grab_focus()
	else: return false
	return true

func _preview_destination(destination: String) -> void:
	if destination == preview_zone: return
	preview_zone = destination
	hud.rebuild_current_panel()

func _confirm_destination() -> void:
	deploy_zone = preview_zone
	var active:Dictionary=game.forge_map_view(deploy_zone)
	selected_no_return_depth=int(active.get("selected",0))
	if selected_no_return_depth>0:
		selected_tiers[deploy_zone]="no_return"
		if active.chapters[selected_no_return_depth-1].night:deployment_night=true
	_go_deploy_step(2)

func _map_summary(zone:String) -> String:
	return {"dam":"沿坝顶穿过三闸，或沿泵站检修路绕向南码头。","lab":"双冷却塔与玻璃温室夹着隔离庭院，可穿楼走捷径或沿外围绕行。","harbor":"从货轮吊机横穿货柜巷到海关仓。铁路外圈可以避开主堆场。","hell":"中央铸炉被熔沟围住，可从桥上横穿，也可沿教堂与墓地外环绕行。","heaven":"沿白石主庭直抵星盘，或穿过云桥与回廊进入庭心。"}.get(zone,"")

func _insurance(parent: Node) -> void:
	var scroll: VBoxContainer = hud._scroll(parent,0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var space: Control = hud._spacer(scroll,0)
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body: VBoxContainer = hud._vbox(scroll,12)
	body.name = "InsuranceSelection"
	body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var available: float = hud._workspace_content_size().x
	body.custom_minimum_size.x = clampf(available - 34.0, 0.0, 1140.0)
	_dispatch_header(body,2,"行动保险")
	var quote_note: Label = hud._label("带入估值 %s · 确认出击时扣费" % hud._money(state.carried_value()),14,HarborUI.PAPER)
	quote_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(quote_note)

	var columns := 4 if available>=1170 else 2
	var index := 0
	var cards: HBoxContainer
	if not RaidInsurance.quote(state,selected_insurance).valid:
		selected_insurance = "none"
	for key: String in RaidInsurance.PLANS:
		if index % columns == 0:
			cards = hud._hbox(body,12)
		index += 1
		var plan: Dictionary = RaidInsurance.PLANS[key]
		var quote: Dictionary = RaidInsurance.quote(state,key)
		var selected := key == selected_insurance
		var card: PanelContainer = hud._panel(cards)
		card.name = "InsuranceCard_"+key
		card.custom_minimum_size.y = 168 if columns==4 else 150
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		MenuUI.style_choice_card(card,selected)
		var contents: VBoxContainer = hud._vbox(card,6)
		contents.add_child(HarborUI.heading(hud._label(str(plan.name),20,HarborUI.AMBER if selected else HarborUI.PAPER)))
		var subtitle := "免费" if key=="none" else "%d%% · %s"%[int(plan.cost),hud._money(int(quote.premium))]
		contents.add_child(hud._label(subtitle,14,HarborUI.AMBER))
		var description: Label = hud._paragraph(str(plan.description),13,HarborUI.PAPER)
		description.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(description)
		var pick := HarborUI.button(hud,"已选择" if selected else ("选择" if quote.valid else "无可投保装备"),func():selected_insurance=key;hud.rebuild_current_panel(),selected)
		pick.name = "SelectInsurance_"+key
		pick.disabled = not quote.valid
		pick.mouse_filter = Control.MOUSE_FILTER_PASS
		contents.add_child(pick)
		HarborUI.animate_choice(card,"row",1.34)

	var actions: HBoxContainer = hud._hbox(body,8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_child(HarborUI.button(hud,"← 返回难度",_go_deploy_step.bind(3)))
	var confirm := HarborUI.button(hud,"确认保险 · 继续 →",_go_deploy_step.bind(5),true)
	confirm.name = "ConfirmRaidInsurance"
	confirm.custom_minimum_size = Vector2(208,44)
	actions.add_child(confirm)
	var lower: Control = hud._spacer(scroll,0)
	lower.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _launch(parent: Node) -> void:
	if hud.coop_ui.active():hud.coop_ui.render(parent);return
	var tier_id:String=_selected_tier(deploy_zone);var tier:Dictionary=RaidCatalog.tiers()[tier_id]
	var depth := _selected_raid_depth(tier_id)
	var fee:int=RaidCatalog.entry_fee(deploy_zone,tier_id)
	var policy := RaidInsurance.quote(state,selected_insurance)
	var total := fee+int(policy.premium)
	var checklist := _deployment_brief(hud._hbox(parent, 14), deploy_zone)
	checklist.add_child(hud._label(RaidCatalog.tier_label(tier_id,depth) + (" · 黑夜" if deployment_night else " · 白天") + " · " + str(game.operators.info().name), 16, HarborUI.AMBER))
	checklist.add_child(hud._paragraph("撤离前先启动中继，再守住撤离点 5 秒。" if tier.relay_required else "抵达撤离点并守住 5 秒即可撤离。",14,HarborUI.PAPER))
	var ready:Dictionary=game.loadout_readiness()
	checklist.add_child(hud._paragraph("入场 %s  ·  %d 分钟" % [hud._money(fee), int(tier.time_limit) / 60], 14, HarborUI.MUTED))
	for entry in ready.weapons:
		var prefix := "主武器" if entry.slot == "weapon" else "副武器"
		var reserve:= "内置弹药不限量" if entry.get("self_loading",false) else "备弹 %d"%entry.reserve
		checklist.add_child(hud._paragraph("%s  %s  ·  弹匣 %d/%d  ·  %s" % [prefix, entry.name, entry.ammo, entry.magazine, reserve], 13, HarborUI.PAPER))
	if not ready.issues.is_empty():checklist.add_child(hud._paragraph("整备提醒："+" · ".join(ready.issues),13,hud.ORANGE))
	var insurance_name := str(RaidInsurance.PLANS[selected_insurance].name)
	checklist.add_child(hud._paragraph("%s · 保费 %s"%[insurance_name,hud._money(int(policy.premium))],13,hud.PAPER))
	forge_ui.card(checklist,self,deploy_zone,true)
	var actions=hud._hbox(checklist,8);actions.add_child(HarborUI.button(hud,"返回保险",_go_deploy_step.bind(4)))
	var deploy:=HarborUI.button(hud,"确认出击 · "+hud._money(total),_launch_contract.bind(deploy_zone,tier_id,depth),true)
	deploy.name = "ConfirmRaidDeployment"
	var tracked:=int(game.forge_selected.get("chapter",0)) if game.forge_selected.get("zone","")==deploy_zone else 0
	var conflict:String=game._forge_deployment_problem(deploy_zone,tracked,tier_id,depth,deployment_night) if tracked>0 else ""
	if not conflict.is_empty():
		checklist.add_child(hud._paragraph(conflict,14,HarborUI.AMBER))
		checklist.add_child(HarborUI.button(hud,"返回配装",_go_deploy_step.bind(0)))
	deploy.disabled=not conflict.is_empty() or not policy.valid or game.expedition.credits<total;deploy.size_flags_horizontal=Control.SIZE_EXPAND_FILL;deploy.custom_minimum_size.y=44;actions.add_child(deploy)

func _owned_material(id: String) -> int:
	var result: int = state.count_item(id)
	for item in game.expedition.warehouse:
		if item.id == id: result += int(item.qty)
	return result

func cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	if int(cost.get("credits", 0)) > 0: parts.append("需要 %s · 账户 %s" % [hud._money(int(cost.credits)),hud._money(game.expedition.credits)])
	var materials: Dictionary = cost.get("materials", {})
	for id in materials:
		parts.append("%s %d / %d" % [state.catalog.get(id, {}).get("name", id), _owned_material(id), int(materials[id])])
	return "  ·  ".join(parts) if not parts.is_empty() else "免费"

func _workshop_tabs(parent: Node) -> void:
	var tools_row: HBoxContainer = hud._hbox(parent, 12)
	tools_row.add_child(HarborUI.heading(hud._label("强化工坊", 24, HarborUI.PAPER)))
	for mode in [["装备与芯片", "equipment"], ["武器改造", "gunsmith"]]:
		var view: String = mode[1]
		var active := workshop_page == view or (view == "equipment" and workshop_page == "chips")
		var button := HarborUI.button(hud, mode[0], func():
			game.stop_auto_enhancement("已切换工坊。", false)
			workshop_page = view
			hud.rebuild_current_panel()
		)
		HarborUI.style_button(button,active,true)
		tools_row.add_child(button)
	if workshop_page == "gunsmith":
		gunsmith_ui.render(hud._scroll(parent,0))
	else:
		_chip_workshop(parent)

func inspect_installed_chip(host_uid: String, index: int) -> void:
	chip_host_uid = host_uid
	chip_slot = index
	workshop_page = "chips"
	game.open_base_panel("workshop")

func _item_art(parent: Node, entry: Dictionary, dimensions: Vector2) -> GameHUD.ItemIcon:
	var art := GameHUD.ItemIcon.new()
	art.setup(state, game)
	art.entry = entry
	art.custom_minimum_size = dimensions
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

func _chip_workshop(parent: Node) -> void:
	if workshop_page == "equipment":
		var items := _all_equipment()
		if not items.is_empty() and items.all(func(item): return str(item.uid) != workshop_uid):
			workshop_uid = str(items[0].uid)
	var columns: HBoxContainer = hud._hbox(parent, 20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = hud._vbox(columns, 10)
	left.custom_minimum_size.x = clampf(hud._workspace_content_size().x * 0.36, 320, 490)
	hud.carry_heading(left, "装备与芯片")
	workshop_equipped_list = hud._scroll(left, 0)
	_render_workshop_equipped()

	var right := _card(columns)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var detail_column: VBoxContainer = hud._vbox(right, 12)
	if workshop_page == "equipment":
		_workshop(detail_column)
		return
	chip_details = hud._scroll(detail_column, 0)
	chip_footer = hud._vbox(detail_column, 7)
	if [chip_host_uid, chip_slot] not in chip_mounts and not chip_mounts.is_empty():
		chip_host_uid = str(chip_mounts[0][0])
		chip_slot = int(chip_mounts[0][1])
	_chip_detail()

func _render_workshop_equipped() -> void:
	for child in workshop_equipped_list.get_children():
		workshop_equipped_list.remove_child(child)
		child.queue_free()
	chip_sockets.clear()
	chip_mounts.clear()
	chip_layout_signature = _chip_layout_key()
	var equipment_slots := {"weapon":"主武器","secondary":"副武器","helmet":"头盔","vest":"护甲","legs":"护腿","rig":"弹挂","backpack":"背包"}
	for slot: String in equipment_slots:
		var host: Dictionary = state.get_equipped(slot)
		if host.is_empty():
			continue
		var uid: String = str(host.get("uid", ""))
		var installed: Array = game.expedition.installed_equipment_chips(state, uid)
		var frame := _card(workshop_equipped_list)
		var card: VBoxContainer = hud._vbox(frame, 5)
		var header: HBoxContainer = hud._hbox(card, 10)
		header.add_child(hud._label(equipment_slots[slot], 12, HarborUI.MUTED))
		var caption: String = str(state.catalog.get(host.get("id", ""), {}).get("name", "未装备"))
		var title: Label = hud._paragraph(caption, 16, ItemArt.display_color(host))
		header.add_child(title)
		var overview: HBoxContainer = hud._hbox(card, 5)
		var gear_button := HarborUI.button(hud, "", _select_workshop_gear.bind(uid), workshop_page == "equipment" and workshop_uid == uid)
		gear_button.name = "WorkshopEquipped_" + str(equipment_slots[slot])
		gear_button.accessibility_name = caption
		gear_button.custom_minimum_size = Vector2(64, 45)
		overview.add_child(gear_button)
		var host_icon := _item_art(gear_button,host,Vector2.ZERO)
		host_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hud.item_hover.bind(gear_button, state.get_item.bind(uid))
		var sockets: HBoxContainer = hud._hbox(overview, 5)
		sockets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for index in range(maxi(installed.size(), state.plugin_capacity(host))):
			var chip: Dictionary = installed[index] if index < installed.size() else {}
			var button := HarborUI.button(hud, "＋" if chip.is_empty() else "", _select_chip_mount.bind(uid, index))
			button.name = "InstalledChip_" + slot + "_" + str(index)
			button.custom_minimum_size = Vector2(36, 45)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.disabled = chip.is_empty()
			sockets.add_child(button)
			if chip.is_empty():
				button.tooltip_text = "空槽"
				continue
			var art := _item_art(button, chip, Vector2.ZERO)
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.offset_left = 3
			art.offset_right = -3
			art.offset_top = 3
			art.offset_bottom = -3
			hud.item_hover.bind(button,hud.mounted_module.bind(uid,"plugin",index))
			var mount := [uid, index]
			chip_mounts.append(mount)
			chip_sockets[mount] = {"button": button, "chip": chip}

func _select_workshop_gear(uid: String) -> void:
	if workshop_page == "equipment" and workshop_uid == uid:
		return
	game.stop_auto_enhancement("已切换装备。", false)
	workshop_page = "equipment"
	workshop_uid = uid
	rendered_key = ""
	hud.rebuild_current_panel()

func _select_chip_mount(host_uid: String, index: int) -> void:
	if workshop_page != "chips":
		game.stop_auto_enhancement("已选择芯片。", false)
		inspect_installed_chip(host_uid, index)
		return
	chip_host_uid = host_uid
	chip_slot = index
	_chip_detail()

func _chip_layout_key() -> Array:
	var layout := []
	for slot: String in state.equipped:
		var host: Dictionary = state.get_equipped(slot)
		if host.is_empty():
			continue
		var ids := []
		for chip: Dictionary in game.expedition.installed_equipment_chips(state,str(host.uid)):
			ids.append([chip.get("uid",""),chip.id,chip.get("rarity",0)])
		layout.append([slot,host.uid,host.get("rarity",0),state.plugin_capacity(host),ids])
	return layout

func _refresh_chip_workshop() -> bool:
	if chip_layout_signature != _chip_layout_key():
		return false
	var active := [chip_host_uid,chip_slot]
	var previous: Dictionary = chip_sockets.get(active,{}).get("chip",{})
	for mount: Array in chip_mounts:
		chip_sockets[mount].chip = game.expedition._installed_equipment_chip(state,str(mount[0]),int(mount[1]))
	if not _refresh_affix_view() and previous != chip_sockets.get(active,{}).get("chip",{}):
		_chip_detail(true)
	return true

func _chip_detail(preserve_scroll: bool = false) -> void:
	var scroller: ScrollContainer = chip_details.get_parent()
	var position := scroller.scroll_vertical if preserve_scroll else 0
	for box in [chip_details, chip_footer]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var picked: Dictionary = {}
	for mount in chip_mounts:
		var record: Dictionary = chip_sockets[mount]
		var button: Button = record.button
		var selected: bool = mount == [chip_host_uid, chip_slot]
		HarborUI.style_button(button, selected, true)
		var outline := HarborUI.panel_style(HarborUI.PANEL, ItemArt.display_color(record.chip), 2, selected)
		if selected:
			outline.bg_color = Color("3b322a")
		else:
			outline.border_color = outline.border_color.darkened(0.42)
		button.add_theme_stylebox_override("normal", outline)
		if selected:
			picked = record.chip
	if picked.is_empty():
		chip_details.add_child(hud._paragraph("先给穿戴中的武器、防具、弹挂或背包装上芯片。", 16, HarborUI.MUTED))
		chip_details.add_child(HarborUI.button(hud,"查看仓库芯片",func():
			warehouse_filter="chip"
			warehouse_page=0
			game.open_base_panel("warehouse")
		))
		return
	var header: HBoxContainer = hud._hbox(chip_details, 10)
	_item_art(header, picked, Vector2(102, 86))
	var names: VBoxContainer = hud._vbox(header, 4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(hud._quality_text(state.catalog[picked.id].name, 21, picked))
	names.add_child(hud._label("%s · %d 条词条" % [GameCatalog.quality_name(picked), picked.plugin_affixes.size()], 12, HarborUI.MUTED))
	_affix_editor(chip_details, picked, true, chip_footer)
	scroller.set_deferred("scroll_vertical",position)

func _affix_editor(parent: Node, entry: Dictionary, is_chip: bool, action_parent: Node = null) -> void:
	var footer: Node = parent if action_parent == null else action_parent
	var target_uid := chip_host_uid if is_chip else str(entry.get("uid", ""))
	var chip_index := chip_slot if is_chip else -1
	var affixes: Array = entry.get("plugin_affixes" if is_chip else "affixes", [])
	affix_editor_view.clear()
	var heading: HBoxContainer = hud._hbox(parent, 6)
	var title: Label = hud._label("当前词条", 15, HarborUI.PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var help := HarborUI.info_button(hud, "词条范围与洗练规则", _affix_help.bind(entry, is_chip))
	help.name = "AffixHelp"
	heading.add_child(help)
	var rows: Array = []
	for index in range(affixes.size()):
		var strip: PanelContainer = hud._panel(parent)
		var row: HBoxContainer = hud._hbox(strip, 9)
		var value: Label = hud._paragraph("", 14, HarborUI.PAPER)
		value.name = ("ChipAffix_" if is_chip else "GearAffix_") + str(index)
		row.add_child(value)
		var button := HarborUI.button(hud, "保留", _toggle_affix_lock.bind(target_uid, chip_index, index))
		button.name = ("ChipLock_" if is_chip else "GearLock_") + str(index)
		button.custom_minimum_size.y = 30
		button.add_theme_font_size_override("font_size", 12)
		row.add_child(button)
		rows.append({"label": value, "strip": strip, "lock": button})
	if affixes.is_empty():
		parent.add_child(hud._paragraph("每提升 10 级解锁一条，最多 5 条。", 13, HarborUI.MUTED))
		return
	var actions: HBoxContainer = hud._hbox(footer, 8)
	var cost_label: Label = hud._paragraph("", 13, HarborUI.AMBER)
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actions.add_child(cost_label)
	var reroll := HarborUI.button(hud, "洗练芯片" if is_chip else "洗练装备词条", _request_affix_reroll.bind(target_uid, chip_index), is_chip)
	reroll.name = "RerollChipAll" if is_chip else "RerollGearAll"
	actions.add_child(reroll)
	var automatic := HarborUI.button(hud, "自动洗练…", _open_auto_affix.bind(target_uid, chip_index))
	automatic.name = "OpenAutoAffix"
	actions.add_child(automatic)
	var progress: HBoxContainer = hud._hbox(footer, 8)
	var status_label: Label = hud._paragraph("", 13, hud.MINT)
	status_label.name = "WorkbenchAutoAffixStatus"
	progress.add_child(status_label)
	var stop := HarborUI.button(hud, "停止", func(): game.stop_auto_affix())
	stop.name = "WorkbenchAutoAffixStop"
	progress.add_child(stop)
	affix_editor_view = {
		"identity": [target_uid, chip_index, str(entry.get("uid", ""))], "rows": rows,
		"cost": cost_label, "reroll": reroll, "automatic": automatic, "progress": progress,
		"status": status_label, "stop": stop, "entry": {},
	}
	_refresh_affix_view()

func _affix_reroll_entry(uid: String, chip_index: int) -> Dictionary:
	return game.expedition._installed_equipment_chip(state, uid, chip_index) if chip_index >= 0 else game.expedition._find(state, uid)

func _affix_quote(uid: String, chip_index: int, locks: Array) -> Dictionary:
	if chip_index >= 0:
		return game.expedition.chip_reroll_cost_preview(state, uid, chip_index, locks)
	return game.expedition.gear_reroll_cost_preview(state, uid, locks)

func _toggle_affix_lock(uid: String, chip_index: int, index: int) -> void:
	var status: Dictionary = game.auto_affix_status(uid, chip_index)
	if status.get("status", "") == "running" or (AffixAutomationUI.busy(status) and index in status.get("matched", [])):
		return
	var entry := _affix_reroll_entry(uid, chip_index)
	var is_chip := chip_index >= 0
	var affixes: Array = entry.get("plugin_affixes" if is_chip else "affixes", [])
	if index < 0 or index >= affixes.size():
		return
	var locks := GameCatalog.valid_lock_indices(entry.get("plugin_locks" if is_chip else "affix_locks", []), affixes.size())
	if index in locks:
		locks.erase(index)
	else:
		locks.append(index)
	if is_chip:
		game.set_chip_locks(uid, chip_index, locks)
	else:
		game.set_gear_locks(uid, locks)
	_refresh_affix_view()

func _open_auto_affix(uid: String, chip_index: int) -> void:
	if not _refresh_affix_view() or affix_editor_view.identity.slice(0, 2) != [uid, chip_index]:
		return
	var sheet := _order_sheet("AutoAffixSheet", "自动洗练", minf(548, hud.get_viewport().get_visible_rect().size.x - 44))
	if sheet.is_empty():
		return
	var entry: Dictionary = affix_editor_view.entry
	var affixes: Array = entry.get("plugin_affixes" if chip_index >= 0 else "affixes", [])
	var locks := GameCatalog.valid_lock_indices(entry.get("plugin_locks" if chip_index >= 0 else "affix_locks", []), affixes.size())
	affix_automation.open(sheet, uid, chip_index, entry, game.auto_affix_status(uid, chip_index), _affix_quote(uid, chip_index, locks))

func refresh_affix_automation() -> void:
	if hud.panel_name != "base" or tab != "workshop":
		return
	if is_instance_valid(balance_label):
		balance_label.text = hud._money(game.expedition.credits)
	if workshop_page == "equipment":
		_refresh_enhancement_actions()
	_refresh_affix_view()

func _refresh_affix_view() -> bool:
	if affix_editor_view.is_empty():
		return false
	var reroll: Button = affix_editor_view.reroll
	if not is_instance_valid(reroll) or not reroll.is_visible_in_tree() or not is_instance_valid(hud.modal) or not hud.modal.is_ancestor_of(reroll):
		return false
	var identity: Array = affix_editor_view.identity
	var uid: String = identity[0]
	var chip_index: int = identity[1]
	if (workshop_page == "chips" and [uid, chip_index] != [chip_host_uid, chip_slot]) or (workshop_page == "equipment" and [uid, chip_index] != [workshop_uid, -1]):
		return false
	var entry := _affix_reroll_entry(uid, chip_index)
	var is_chip := chip_index >= 0
	var affixes: Array = entry.get("plugin_affixes" if is_chip else "affixes", [])
	if entry.is_empty() or str(entry.get("uid", "")) != identity[2] or affixes.size() != affix_editor_view.rows.size():
		return false
	var locks := GameCatalog.valid_lock_indices(entry.get("plugin_locks" if is_chip else "affix_locks", []), affixes.size())
	var status: Dictionary = game.auto_affix_status(uid, chip_index)
	var busy := AffixAutomationUI.busy(status)
	var running: bool = status.get("status", "") == "running"
	var matched: Array = status.get("matched", [])
	var enhancement: bool = game.auto_enhancement.active
	if affix_editor_view.entry != entry:
		var effect_scale := GameCatalog.affix_effect_scale(entry)
		for index in range(affixes.size()):
			var row: Dictionary = affix_editor_view.rows[index]
			_refresh_affix_row(row, affixes[index], effect_scale)
			row.lock.text = "已保留" if index in locks else "保留"
			HarborUI.style_button(row.lock, index in locks, true)
		affix_editor_view.entry = entry.duplicate(true)
	for index in range(affixes.size()):
		affix_editor_view.rows[index].lock.disabled = enhancement or running or (busy and index in matched)
	var quote := _affix_quote(uid, chip_index, locks)
	var fee := int(quote.get("credits", 0))
	var cost: Label = affix_editor_view.cost
	cost.text = "本次 %s · 保留 %d/%d" % [hud._money(fee), locks.size(), affixes.size()]
	if locks.size() >= affixes.size():
		cost.text += " · 全部已保留"
	elif fee > game.expedition.credits:
		cost.text += " · 金币不足"
	reroll.disabled = busy or enhancement or bool(quote.get("max", true)) or fee > game.expedition.credits
	affix_editor_view.automatic.disabled = enhancement
	affix_editor_view.automatic.text = "查看自动洗练" if busy else "自动洗练…"
	affix_editor_view.status.text = affix_automation.summary(status)
	affix_editor_view.status.tooltip_text = str(status.get("message", ""))
	affix_editor_view.status.mouse_filter = Control.MOUSE_FILTER_PASS
	affix_editor_view.progress.visible = not affix_editor_view.status.text.is_empty()
	affix_editor_view.stop.visible = busy
	affix_automation.refresh(uid, chip_index, entry, status, quote)
	return true

func _refresh_affix_row(row: Dictionary, affix: Dictionary, effect_scale: float) -> void:
	var tint := GameCatalog.affix_quality_color(affix)
	row.strip.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("192b39"), tint.darkened(0.6), 4, true))
	var value: Label = row.label
	value.text = hud._affix_text(affix, effect_scale)
	value.add_theme_color_override("font_color", tint)
	var rainbow := GameCatalog.affix_quality(affix) == 6
	if value.has_meta("quality_entry"):
		value.set_meta("quality_entry", {"rarity": 6 if rainbow else 0})
	elif rainbow:
		hud._highlight_rainbow_affix(value, affix)

func _request_affix_reroll(uid: String, chip_index: int) -> void:
	var entry := _affix_reroll_entry(uid, chip_index)
	if entry.is_empty() or AffixAutomationUI.busy(game.auto_affix_status(uid, chip_index)):
		return
	var is_chip := chip_index >= 0
	var affixes: Array = entry.get("plugin_affixes" if is_chip else "affixes", [])
	var locks := GameCatalog.valid_lock_indices(entry.get("plugin_locks" if is_chip else "affix_locks", []), affixes.size())
	var reroll: Callable = game.reroll_chip.bind(uid, chip_index, locks) if is_chip else game.reroll_item_all.bind(uid, locks)
	var protected: Array = game.affix_reroll_protected(entry, is_chip)
	if not protected.is_empty():
		var expected := entry.duplicate(true)
		var fee := int(_affix_quote(uid, chip_index, locks).get("credits", 0))
		_confirm_affix_reroll(protected, GameCatalog.affix_effect_scale(entry), fee, func():
			if _affix_reroll_entry(uid, chip_index) != expected or game.affix_reroll_protected(expected, is_chip) != protected:
				hud.notify("词条或保留状态已更新，请重新选择洗练。")
				return
			if not AffixAutomationUI.busy(game.auto_affix_status(uid, chip_index)):
				reroll.call())
		return
	reroll.call()

func _confirm_affix_reroll(protected: Array, effect_scale: float, fee: int, reroll: Callable) -> void:
	var sheet := _order_sheet("AffixRerollConfirmation", "洗练确认", 430, false)
	if sheet.is_empty():return
	var body: VBoxContainer = sheet.content
	var dismiss: Callable = sheet.close
	body.add_child(hud._paragraph("未锁定高阶词条，确认洗练？", 18, HarborUI.PAPER))
	body.add_child(hud._paragraph("将覆盖 %d 条 · 本次 %s" % [protected.size(), hud._money(fee)], 13, HarborUI.AMBER))
	for item: Dictionary in protected:
		var affix: Dictionary = item.get("affix", {})
		var tint := GameCatalog.affix_quality_color(affix)
		var strip: PanelContainer = hud._panel(body)
		strip.add_theme_stylebox_override("panel", HarborUI.panel_style(Color("192b39"), tint.darkened(0.6), 7, true))
		var line: Label = hud._paragraph("%d 号槽 · %s" % [int(item.get("index", 0)) + 1, hud._affix_text(affix, effect_scale)], 13, tint)
		hud._highlight_rainbow_affix(line, affix)
		strip.add_child(line)
	var actions: HBoxContainer = hud._hbox(body, 10)
	var cancel := HarborUI.button(hud, "取消", dismiss, true)
	cancel.name = "CancelAffixReroll"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(cancel)
	var confirm := HarborUI.button(hud, "确认洗练", func():
		if not body.is_visible_in_tree():return
		dismiss.call()
		reroll.call())
	confirm.name = "ConfirmAffixReroll"
	actions.add_child(confirm)
	for button in [cancel, confirm]:
		var neighbor: Button = confirm if button == cancel else cancel
		button.focus_next = button.get_path_to(neighbor)
		button.focus_previous = button.get_path_to(neighbor)
		for side in ["left", "right", "top", "bottom"]:
			button.set("focus_neighbor_" + side, button.get_path_to(neighbor))
	cancel.grab_focus()

func _affix_help(parent: Node, entry: Dictionary, is_chip: bool) -> void:
	parent.add_child(hud._paragraph("每次重洗未保留词条的属性与品质，保留费用计入本次总价。下方为实战生效范围。", 14, HarborUI.PAPER))
	var pool: Array = GameCatalog.plugin_affix_pool(entry) if is_chip else GameCatalog.affix_pool(entry)
	var effect_scale := GameCatalog.affix_effect_scale(entry)
	if "melee_reach" in pool:
		parent.add_child(hud._paragraph("近战距离按固定点数增加，上限由武器型号决定。", 12, HarborUI.MUTED))
	elif is_chip and GameCatalog.plugin_group(entry)=="storage":
		parent.add_child(hud._paragraph("相同属性的点数相加，额外行列合计后取整。", 12, HarborUI.MUTED))
	var tier_row: HBoxContainer = hud._hbox(parent, 8)
	tier_row.add_child(hud._label("属性范围", 14, HarborUI.AMBER))
	var picker := OptionButton.new()
	HarborUI.style_button(picker)
	tier_row.add_child(picker)
	for quality in range(GameCatalog.AFFIX_QUALITY_WEIGHTS.size()):
		var chance := ("%.2f" % GameCatalog.AFFIX_QUALITY_WEIGHTS[quality]).trim_suffix("0").trim_suffix("0").trim_suffix(".")
		picker.add_item("%s · %s%%" % [GameCatalog.RARITY_NAMES[quality], chance])
	var table := GridContainer.new()
	table.columns = 2
	table.add_theme_constant_override("h_separation", 18)
	table.add_theme_constant_override("v_separation", 6)
	parent.add_child(table)
	picker.item_selected.connect(_affix_range_rows.bind(table, pool, effect_scale))
	_affix_range_rows(0, table, pool, effect_scale)

func _affix_range_rows(quality: int, table: GridContainer, pool: Array, effect_scale: float) -> void:
	for child in table.get_children():
		table.remove_child(child)
		child.queue_free()
	var scale: float = GameCatalog.AFFIX_QUALITY_SCALES[quality]
	for id in pool:
		var affix: Dictionary = GameCatalog.affixes().get(id, {})
		if affix.is_empty():
			continue
		var name: Label = hud._label(str(affix.name), 13, HarborUI.PAPER)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table.add_child(name)
		var low: float = snappedf(float(affix.min) * scale, 0.001)
		var high: float = snappedf(float(affix.max) * scale, 0.001)
		var unit := GameCatalog.affix_unit(str(id))
		var sign_text := "−" if affix.get("negative", false) else "+"
		if unit in ["行", "列"]:
			low = maxf(1, roundf(low))
			high = maxf(1, roundf(high))
		var value_scale := GameCatalog.affix_display_scale(str(id),effect_scale)
		low=snappedf(low*value_scale,0.01)
		high=snappedf(high*value_scale,0.01)
		var low_text := sign_text + String.num(low,2) + " " + unit
		var high_text := sign_text + String.num(high,2) + " " + unit
		var interval := low_text if is_equal_approx(low, high) else low_text + " ～ " + high_text
		if unit=="层":interval="+1 层"
		var quality_entry := {"rarity":quality}
		var ranged_value: Label = hud._label(interval,13,GameCatalog.affix_quality_color(quality_entry))
		table.add_child(ranged_value)
		hud._highlight_rainbow_affix(ranged_value,quality_entry)

func _all_equipment() -> Array:
	var result:Array=[]
	for slot in ["weapon","secondary","helmet","vest","rig","legs","backpack"]:
		var item:Dictionary=state.get_equipped(slot)
		if not item.is_empty():result.append(item)
	return result

func _workshop(parent: Node) -> void:
	var right: VBoxContainer = parent
	workshop_host=hud._vbox(right,12);workshop_host.size_flags_vertical=Control.SIZE_EXPAND_FILL
	# These controls live outside the rebuilt item body so a Stop click survives a tick.
	var footer: VBoxContainer = hud._vbox(_card(right),6)
	var actions: HBoxContainer = hud._hbox(footer,10)
	enhancement_quote=hud._label("",15,HarborUI.AMBER);enhancement_quote.name="EnhancementNextCost"
	enhancement_quote.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(enhancement_quote)
	enhancement_single=HarborUI.button(hud,"单次强化",func():game.enhance_item(workshop_uid,bool(upgrade_protection.get(workshop_uid,false))))
	enhancement_single.name="EnhanceSelected";actions.add_child(enhancement_single)
	enhancement_auto=HarborUI.button(hud,"开始自动强化",func():
		if game.auto_enhancement.active:game.stop_auto_enhancement()
		else:game.start_auto_enhancement(workshop_uid,bool(upgrade_protection.get(workshop_uid,false)))
	,true)
	enhancement_auto.name="EnhanceAuto";actions.add_child(enhancement_auto)
	enhancement_status=hud._paragraph("",13,hud.MINT);enhancement_status.name="EnhancementAutoStatus";footer.add_child(enhancement_status)
	_refresh_workshop()

func _refresh_workshop() -> void:
	var scroll:int=0
	var old_scroll=workshop_host.find_child("WorkshopDetailScroll",true,false)
	if is_instance_valid(old_scroll):scroll=old_scroll.scroll_vertical
	for node in workshop_host.get_children():workshop_host.remove_child(node);node.queue_free()
	workshop_expand = null
	var items:Array=_all_equipment();var selected:Dictionary={}
	for item in items:
		if str(item.uid)==workshop_uid:selected=item
	if selected.is_empty() and not items.is_empty():selected=items[0];workshop_uid=selected.uid
	workshop_layout_signature = _workshop_detail_layout(items)
	if selected.is_empty():
		workshop_host.add_child(hud._paragraph("穿戴装备后即可强化。",18,hud.MUTED));_refresh_enhancement_actions();return
	_render_equipped_detail(workshop_host,selected)
	_refresh_enhancement_actions()
	var new_scroll=workshop_host.find_child("WorkshopDetailScroll",true,false)
	if is_instance_valid(new_scroll):new_scroll.set_deferred("scroll_vertical",scroll)

func _workshop_detail_layout(items: Array) -> Array:
	var selected: Dictionary = {}
	var equipped: Array = []
	for item: Dictionary in items:
		equipped.append([item.uid, item.id, item.get("upgrade", 0), GameCatalog.quality_tier(item)])
		if str(item.uid) == workshop_uid:
			selected = item.duplicate(true)
			selected.erase("affixes")
			selected.erase("affix_locks")
	return [equipped, selected, game.expedition.stations.hash(), _owned_material("protection_card"), game.auto_enhancement.active]

func _update_workshop_expansion() -> void:
	if not is_instance_valid(workshop_expand):
		return
	var quote: Dictionary = game.expedition.expansion_cost_preview(state, workshop_uid)
	workshop_expand.disabled = bool(quote.get("max", false)) or game.auto_enhancement.active
	workshop_expand.text = "扩容已达上限" if quote.get("max", false) else "+1 行 · " + cost_text(quote)

func _render_equipped_detail(panel:VBoxContainer,selected:Dictionary) -> void:
	var data: Dictionary = state.catalog.get(selected.id, {})
	var uid: String = selected.uid
	var hero=_card(panel,GameCatalog.quality_color(selected).darkened(0.35));var hero_row=hud._hbox(hero,16)
	if data.kind == "gun":
		var art := WeaponPreview.new()
		art.configure(hud,selected,false,false)
		art.workbench=true
		art.custom_minimum_size=Vector2(clampf(hud._workspace_content_size().x*.19,152,320),clampf(hud._workspace_content_size().y*.19,86,160))
		art.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		hero_row.add_child(art)
	else:
		_item_art(hero_row,selected,Vector2(142,88))
	var heading=hud._vbox(hero_row,4);heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var title: HBoxContainer = hud._hbox(heading, 6)
	var name: Label = hud._quality_text(str(data.get("name",selected.id)), 22, selected)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(name)
	var help := HarborUI.info_button(hud, "强化详情", _enhancement_help.bind(selected), "详情")
	help.name = "EnhancementHelp"
	title.add_child(help)
	heading.add_child(hud._label("强化等级 +%d / 100"%int(selected.get("upgrade",0)),13,hud.MUTED))
	var progress=ProgressBar.new()
	progress.name="EnhancementProgress"
	progress.max_value=100
	progress.value=int(selected.get("upgrade",0))
	progress.show_percentage=false
	progress.custom_minimum_size.y=6
	progress.add_theme_stylebox_override("background",hud._style(Color("22383b"),Color("22383b"),0))
	var tint: Color=GameCatalog.quality_color(selected)
	progress.add_theme_stylebox_override("fill",hud._style(tint,tint,0))
	panel.add_child(progress)
	workshop_rate = null
	workshop_pity = null
	var cost: Dictionary=game.expedition.cost_preview(state,uid)
	if not bool(cost.max):
		var risk: HBoxContainer = hud._hbox(panel, 10)
		var success: Label = hud._label("成功率 %.0f%%" % (float(cost.success_rate)*100), 14, HarborUI.AMBER)
		success.name="EnhancementSuccessRate"
		workshop_rate=success
		success.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		risk.add_child(success)
		var toggle := CheckButton.new()
		toggle.name="EnhancementProtection"
		toggle.text="强化保护 · 每次 %d 张 / 持有 %d 张"%[int(cost.protection_cards),int(cost.protection_available)]
		toggle.button_pressed=bool(upgrade_protection.get(uid,false))
		toggle.disabled=game.auto_enhancement.active
		toggle.toggled.connect(func(value:bool):upgrade_protection[uid]=value;_refresh_enhancement_actions())
		risk.add_child(toggle)
		if int(selected.get("upgrade",0))>=50:
			workshop_pity=hud._label("",13,HarborUI.AMBER)
			workshop_pity.name="WorkshopProtectionPity"
			panel.add_child(workshop_pity)
	var content: VBoxContainer = hud._scroll(panel, 0)
	content.get_parent().name="WorkshopDetailScroll"
	_affix_editor(content,selected,false)
	if data.get("slot", "") == "backpack":
		var expand_row: HBoxContainer = hud._hbox(content, 8)
		expand_row.add_child(hud._label("背包扩容", 16, HarborUI.MUTED))
		expand_row.add_child(HarborUI.info_button(hud, "储物容量", func(root): root.add_child(hud._paragraph(hud._storage_summary_text(selected), 14, HarborUI.PAPER))))
		workshop_expand = HarborUI.button(hud, "", func(): game.expand_backpack(uid))
		expand_row.add_child(workshop_expand)
		_update_workshop_expansion()

	if game.auto_enhancement.active:
		for control in content.find_children("*","BaseButton",true,false):control.disabled=true

func _enhancement_help(parent: Node, entry: Dictionary) -> void:
	var cost: Dictionary = game.expedition.cost_preview(state, str(entry.uid))
	var model:Dictionary=state.catalog.get(entry.id,{})
	if model.get("slot", "") in ["helmet", "vest", "legs"]:
		parent.add_child(hud._paragraph(hud._armor_summary(entry), 13, HarborUI.PAPER))
		parent.add_child(hud._paragraph("护盾受击后基础等待 %.1f 秒，当前配装 %.2f 秒。+25 后提升护盾容量和回复，并减少穿透后的剩余伤害。" % [SurvivalState.SHIELD_RECHARGE_DELAY,state.shield_recharge_wait()], 13, HarborUI.MUTED))
	else:
		var bonus := GameCatalog.enhancement_description(entry)
		parent.add_child(hud._paragraph("强化与词条加成  /  "+bonus if not bonus.is_empty() else "尚无强化加成。", 15, HarborUI.PAPER))
	var set_note:String=hud.gear_bonus_summary(entry,model)
	if not set_note.is_empty():parent.add_child(hud._paragraph(set_note,13,HarborUI.AMBER))
	parent.add_child(hud._paragraph("+0 白 · +5 绿 · +10 蓝 · +15 紫 · +20 金 · +25 红 · +80 彩。最高 +100。前 +50 每 10 级解锁一条词条。", 13, HarborUI.MUTED))
	if bool(cost.weapon):
		var multiplier: int = game.expedition.enhancement_weapon_multiplier(str(entry.id))
		parent.add_child(hud._paragraph("入门武器 ×2，进阶 ×3，高阶 ×4。此武器为同级标准胸甲费用的 %d 倍。" % multiplier, 13, HarborUI.MUTED))
		parent.add_child(hud._paragraph("成功率以本次报价为准。武器与芯片的词条按原始属性的一半结算。", 13, HarborUI.MUTED))
	if bool(cost.risk):
		var failure := "保持 %.0f%%／降 1 级 %.0f%%" % [float(cost.retain_chance)*100, float(cost.drop_one_chance)*100]
		parent.add_child(hud._paragraph("失败仍扣本次金币。未开启保护时，失败结果为%s。" % failure, 13, HarborUI.MUTED))
	parent.add_child(hud._paragraph("勾选保护每次消耗 %d 张，失败保留等级。+50 起，同一目标等级连续两次保护失败后，下次保护强化必成。" % int(cost.protection_cards), 13, HarborUI.MUTED))
	parent.add_child(hud._paragraph("自动强化每 0.45 秒执行一次，按当时等级计费。点击停止、金币不足或离开强化工坊时结束。", 13, HarborUI.MUTED))

func _refresh_enhancement_actions()->void:
	if not is_instance_valid(enhancement_auto):return
	var entry:Dictionary=state.get_item(workshop_uid)
	var quote:Dictionary=game.expedition.cost_preview(state,workshop_uid)
	var report:Dictionary=game.auto_enhancement.snapshot()
	var running:bool=bool(report.active)
	var level:int=int(entry.get("upgrade",0));var fee:int=int(quote.get("credits",0))
	var ready:bool=not entry.is_empty() and bool(quote.get("eligible",false)) and not bool(quote.get("max",true))
	var protected:bool=bool(upgrade_protection.get(workshop_uid,false))
	if is_instance_valid(workshop_rate):
		var rate:float=float(quote.get("protected_success_rate",quote.get("success_rate",0))) if protected else float(quote.get("success_rate",0))
		workshop_rate.text="成功率 %.0f%%" % (rate*100)
	if is_instance_valid(workshop_pity):
		workshop_pity.text = "保护强化 · 下次必成" if quote.get("pity_ready",false) else "保护强化 · 连续失败 %d / 2 次" % int(quote.get("pity_failures",0))
	var funded:bool=game.expedition.credits>=fee
	var cards:bool=not protected or int(quote.get("protection_available",0))>=int(quote.get("protection_cards",0))
	enhancement_quote.text="已达到 +100 上限" if level>=100 else "下一次 +%d → +%d · %s"%[level,level+1,hud._money(fee)]
	if entry.is_empty():enhancement_quote.text="请先穿戴要强化的装备"
	elif not funded:enhancement_quote.text+=" · 金币不足"
	elif not cards:enhancement_quote.text+=" · 保护卡不足"
	enhancement_single.disabled=running or not ready or not funded or not cards
	enhancement_auto.disabled=false if running else not ready or not funded or not cards
	enhancement_auto.text="停止自动强化" if running else "开始自动强化"
	if str(report.uid)==workshop_uid and (running or int(report.attempts)>0 or not str(report.reason).is_empty()):
		enhancement_status.text="%s · 已执行 %d 次 / 成功 %d / 失败 %d\n累计花费 %s · 保护卡 %d 张"%["自动强化中" if running else "已停止",int(report.attempts),int(report.successes),int(report.failures),hud._money(int(report.credits_spent)),int(report.cards_spent)]
		if not running and not str(report.reason).is_empty():enhancement_status.text+="\n"+str(report.reason)
	else:enhancement_status.text=""
	enhancement_status.visible = not enhancement_status.text.is_empty()
	if is_instance_valid(balance_label):balance_label.text=hud._money(game.expedition.credits)

func _trade(parent: Node) -> void:
	_section(parent,"LIQUIDATION","出售随身物资")
	parent.add_child(hud._paragraph("默认批量勾选白至金色藏品。穿戴与收藏锁定物品保留。",15,hud.MUTED))
	_trade_list(parent, 350)

func _trade_list(parent: Node, height: int) -> void:
	_sale_category_controls(parent)
	_sale_quality_controls(parent)
	trade_checks.clear()
	var top=hud._hbox(parent,10);top.add_child(hud._button("按范围勾选",func():_select_all_trade(true)));top.add_child(hud._button("清空选择",func():_select_all_trade(false)))
	sale_summary=hud._label("",17,hud.ORANGE);sale_summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(sale_summary)
	sale_button=hud._button("出售勾选物品",func():_sell_checked(),true);top.add_child(sale_button)
	var list=hud._scroll(parent,height)
	for item in state.inventory:
		var uid:String=item.uid;var data:Dictionary=state.catalog.get(item.id,{})
		var protected:bool=uid in state.equipped.values() or bool(item.get("favorite",false))
		var card=_card(list);var row=hud._hbox(card,12)
		var icon=GameHUD.ItemIcon.new();icon.setup(state,game);icon.entry=item;icon.custom_minimum_size=Vector2(64,42);row.add_child(icon)
		var check:=CheckBox.new();check.name="Sale_"+uid
		check.text="%s ×%d%s"%[data.get("name",item.id),item.qty,"  +%d"%item.get("upgrade",0) if int(item.get("upgrade",0))>0 else ""]
		check.add_theme_font_size_override("font_size",15);check.size_flags_horizontal=Control.SIZE_EXPAND_FILL;check.custom_minimum_size.y=36
		check.disabled=protected;check.button_pressed=bool(checked.get(uid,false)) and not protected
		check.toggled.connect(func(value:bool):checked[uid]=value;_update_trade_summary());row.add_child(check);trade_checks[uid]=check
		row.add_child(hud._label("收藏锁定，保留" if bool(item.get("favorite",false)) else "已装备，保留" if protected else hud._money(game.expedition.sale_value(item)),14,hud.MUTED if protected else hud.ORANGE))
	_update_trade_summary()

var trade_checks: Dictionary = {}

func _select_all_trade(value: bool) -> void:
	for uid in trade_checks:
		var check: CheckBox = trade_checks[uid]
		if not is_instance_valid(check) or check.disabled: continue
		var selected:bool=value and _bulk_sale_allowed(state.get_item(str(uid)))
		checked[uid] = selected
		check.set_pressed_no_signal(selected)
	_update_trade_summary()

func _update_trade_summary() -> void:
	var count: int = 0
	var price: int = 0
	for item in state.inventory:
		if bool(checked.get(item.uid,false)) and item.uid not in state.equipped.values() and not bool(item.get("favorite",false)):
			count += 1
			price += game.expedition.sale_value(item)
	if is_instance_valid(sale_summary): sale_summary.text = "已选 %d 组  /  合计 %s" % [count,hud._money(price)]
	if is_instance_valid(sale_button): sale_button.disabled = count == 0

func _sell_checked() -> void:
	var uids: Array = []
	for item in state.inventory:
		if bool(checked.get(item.uid,false)) and item.uid not in state.equipped.values() and not bool(item.get("favorite",false)): uids.append(item.uid)
	game.sell_selected_items(uids)
	checked.clear()

func render_settlement(parent: Node) -> void:
	var report: Dictionary=game.raid_report
	var success: bool=bool(report.get("success",false))
	var workspace:Vector2=hud._workspace_content_size()
	var title=hud._hbox(parent,12)
	var outcome: VBoxContainer = hud._vbox(title, 4)
	outcome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outcome.add_child(HarborUI.heading(hud._label("撤离成功" if success else "撤离失败",32,HarborUI.AMBER if success else Color("ff9885"))))
	var zone: String=str(RaidCatalog.maps().get(report.get("map","dam"),{}).get("name","行动区域"))
	var tier := RaidCatalog.tier_label(str(report.get("tier","normal")),int(report.get("depth",0)))
	outcome.add_child(hud._paragraph("%s · %s · 击败 %d · %02d:%02d"%[zone,tier,int(report.get("kills",0)),int(float(report.get("duration",0))/60),int(fmod(float(report.get("duration",0)),60))],12,hud.MUTED))
	if report.get("tier", "") == "no_return" and int(report.get("bosses_total", 0)) > 0:
		outcome.add_child(hud._label("战区首领 %d / %d" % [int(report.get("bosses_defeated", 0)), int(report.bosses_total)], 12, hud.MUTED))
	if report.has("no_return_unlocked_rank"):
		outcome.add_child(hud._label("已解锁无人生还第 %d 档" % int(report.no_return_unlocked_rank), 13, hud.MINT))
	var known: bool = bool(report.get("entry_value_known",report.has("entry_value")))
	var brought: int = int(report.get("entry_value",0))
	var carried: int = int(report.get("carried_value",0))
	var fee: int = int(report.get("entry_fee",0))
	var net: int = int(report.get("net_value",carried-brought-fee))
	var result: PanelContainer = _card(title)
	result.add_theme_stylebox_override("panel", HarborUI.panel_style(HarborUI.PANEL, HarborUI.BRASS, 8))
	result.tooltip_text = "带出估值加上保险返还，再扣除带入估值、入场费和保费。保留的物品在出售时入账。"
	var summary: HBoxContainer = hud._hbox(result, 12)
	summary.add_child(hud._label("净收益", 13, hud.MUTED))
	var gain_color: Color = hud.MUTED if not known else hud.MINT if net>=0 else Color("e08b78")
	var gain: Label = hud._label(("+" if net>0 else "")+hud._money(net) if known else "旧局未记录",21,gain_color)
	gain.name = "SettlementNetProfit"
	summary.add_child(gain)

	if not success:
		var row=hud._hbox(parent,18)
		var aftermath=_card(row,Color("755744"));aftermath.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var scene=hud._vbox(aftermath,12);_scene(scene,str(report.get("map","dam")),260)
		scene.add_child(hud._label("SIGNAL LOST / 行动信号中断",19,Color("d99576")))
		var recovery=hud._vbox(row,14);recovery.custom_minimum_size.x=420;recovery.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_section(recovery,"DEBRIEF","重整旗鼓")
		recovery.add_child(hud._paragraph(str(report.get("reason","未能成功撤离")),24,hud.PAPER))
		forge_ui.receipt(recovery,self,report)
		var secure_groups := int(report.get("secure_groups",0))
		var insured_equipped := int(report.get("insurance_equipped",0))
		var insured_stored := int(report.get("insurance_recovered",0))-insured_equipped
		if report.get("starter_pistol_returned",false):
			recovery.add_child(hud._paragraph("首航接应已将起始手枪送回仓库。",17,hud.MINT))
		if int(report.get("lost",0))>0:
			recovery.add_child(hud._paragraph("遗失物资估值 "+hud._money(int(report.lost)),16,Color("e49a81")))
		if secure_groups>0:
			recovery.add_child(hud._paragraph("保险箱保留 %d 组物资。"%secure_groups,17,hud.MINT))
		if int(report.get("insurance_payout",0))>0:
			recovery.add_child(hud._paragraph("金币保险已返还 %s。"%hud._money(int(report.insurance_payout)),17,hud.MINT))
		if insured_equipped>0:
			recovery.add_child(hud._paragraph("保险已将 %d 件装备恢复到原装备栏。"%insured_equipped,17,hud.MINT))
		if secure_groups>0 or insured_equipped>0:
			recovery.add_child(hud._button("查看配装" if insured_equipped>0 else "查看保险箱",func():game.open_base_panel("loadout")))
		if insured_stored>0:
			recovery.add_child(hud._paragraph("保险已找回 %d 件装备，已存入仓库。"%insured_stored,17,hud.MINT))
			recovery.add_child(hud._button("查看仓库",func():game.open_base_panel("warehouse")))
		elif secure_groups==0 and insured_equipped==0 and int(report.get("insurance_payout",0))==0 and not report.get("starter_pistol_returned",false):
			recovery.add_child(hud._paragraph("这次行动没有带回物资。",17,hud.MUTED))
		var return_actions:=HFlowContainer.new()
		recovery.add_child(return_actions)
		return_actions.add_child(hud._button("重新整备",func():game.open_base_panel("deploy"),true))
		return_actions.add_child(hud._button("返回大厅",func():game.open_base_panel("home")))
		return
	var report_key := str(report.get("raid",0)) + ":" + str(game.active_profile_slot) + ":" + str(game.expedition.skins.account_seed)
	if settlement_key != report_key:
		settlement_key = report_key
		settlement_details = false
		settlement_checked.clear()
	if not settlement_details and not game.tutorial_active():
		title.hide()
		gain.name = "SettlementDetailNetProfit"
		Dispatch.settlement(parent,self,report)
		return
	if not game.tutorial_active():
		var collapse := HarborUI.button(hud,"← 港务交接单",show_settlement_details.bind(false))
		collapse.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		parent.add_child(collapse)
	var detail_width:float=230.0 if workspace.x>=1100 else 210.0
	var manifest_width := clampf(workspace.x * 0.18, 148.0, 226.0)
	var bag_width:float=maxf(230.0,workspace.x-manifest_width-detail_width-32.0)
	# Reserve the final transaction row and sheet margins at every display scale.
	var body_height:float=maxf(260.0,workspace.y-202.0)
	var columns=hud._hbox(parent,12)
	var manifest: PanelContainer = _card(columns)
	manifest.custom_minimum_size.x = manifest_width
	manifest.add_theme_stylebox_override("panel", HarborUI.panel_style(HarborUI.REGISTER, HarborUI.BRASS, 13))
	var form: VBoxContainer = hud._vbox(manifest, 9)
	var operator_id := str(report.get("operator_id",game.operators.selected_id))
	var portrait := OperatorPortrait.new(operator_id,true)
	portrait.custom_minimum_size.y = minf(174,body_height*.4)
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form.add_child(portrait)
	form.add_child(HarborUI.heading(hud._label(str(game.operators.info(operator_id).name),23,HarborUI.PAPER)))
	form.add_child(HSeparator.new())
	form.add_child(hud._paragraph(zone,16,HarborUI.REGISTER_TEXT))
	form.add_child(hud._label(tier,13,HarborUI.MUTED))
	form.add_child(hud._label("带出估值",12,HarborUI.MUTED))
	form.add_child(hud._label(hud._money(carried),18,HarborUI.AMBER))
	var bag=hud._vbox(columns,6);bag.custom_minimum_size.x=bag_width;bag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bag.add_child(hud._label("带回物资 · 点击选售",16,hud.MINT))
	hud._bag_grid(bag,body_height-70.0,bag_width-8.0,false)
	hud.inventory_grid.multi_select=settlement_multi;hud.inventory_grid.checked=settlement_checked
	hud.inventory_grid.item_toggled.connect(_toggle_settlement_sale)
	var selection=hud._hbox(bag,6)
	var multi=hud._button("多选",func():settlement_multi=not settlement_multi;hud.inventory_grid.multi_select=settlement_multi)
	multi.toggle_mode=true;multi.button_pressed=settlement_multi;selection.add_child(multi)
	selection.add_child(hud._button("清空勾选",func():settlement_checked.clear();_update_settlement_sale()))
	settlement_sale_button=hud._button("出售勾选",func():_sell_settlement(false),true);selection.add_child(settlement_sale_button)
	settlement_sale_label=hud._paragraph("",12,hud.ORANGE);bag.add_child(settlement_sale_label)
	var details=hud._vbox(columns,6);details.custom_minimum_size.x=detail_width
	details.add_child(hud._label("物品详情 / 单件出售",16,hud.MINT))
	hud.inventory_detail=hud._scroll(details,int(body_height));hud._populate_inventory_detail()
	var actions=hud._hbox(parent,10)
	var quick_sale: Button = hud._button("批量出售…", _open_bulk_sale.bind(false))
	quick_sale.name = "SettlementSaleScope"
	actions.add_child(quick_sale)
	actions.add_child(hud._button("存入仓库",func():game.store_all_base(),true))
	actions.add_child(hud._button("进入分类仓库",func():game.open_base_panel("warehouse")))
	actions.add_child(hud._button("返回大厅",func():game.open_base_panel("home")))
	_update_settlement_sale()

func show_settlement_details(expanded: bool) -> void:
	settlement_details=expanded
	hud.rebuild_current_panel()

func _settlement_uids(all_items: bool=false) -> Array:
	if all_items:return _bulk_sale_entries(false).map(func(entry): return str(entry.uid))
	var result: Array=[]
	for entry in state.inventory:
		if settlement_checked.get(entry.uid,false) and _sale_allowed(entry):result.append(str(entry.uid))
	return result

func _toggle_settlement_sale(uid: String) -> void:
	var entry: Dictionary=state.get_item(uid)
	if not _sale_allowed(entry):hud.notify("已装备或收藏锁定物品不能出售。");return
	settlement_checked[uid]=not bool(settlement_checked.get(uid,false));_update_settlement_sale()

func _update_settlement_sale() -> void:
	var count: int=0
	var value: int=0
	for entry in state.inventory:
		if settlement_checked.get(entry.uid,false) and _sale_allowed(entry):
			count+=1
			value+=game.expedition.sale_value(entry)
	if is_instance_valid(settlement_sale_label):settlement_sale_label.text="勾选 %d 组 · %s · 收藏 / 穿戴保护"%[count,hud._money(value)]
	if is_instance_valid(settlement_sale_button):settlement_sale_button.disabled=count==0
	if is_instance_valid(hud.inventory_grid):hud.inventory_grid.queue_redraw()

func _sell_settlement(all_items: bool) -> void:
	game.sell_selected_items(_settlement_uids(all_items));settlement_checked.clear()

func render_settlement_detail(parent: Node) -> void:
	if not is_instance_valid(parent):return
	var entry: Dictionary=state.get_item(hud.selected_uid)
	if entry.is_empty():
		_scene(parent,str(game.raid_report.get("map","dam")),160)
		parent.add_child(hud._label("EXTRACTED / 平安归来",21,Color("75d7df")))
		parent.add_child(hud._paragraph("点击背包物资查看售价，或勾选多件统一出售。穿戴与收藏锁定物品自动保护。",15,hud.MUTED));return
	var data: Dictionary=state.catalog.get(entry.id,{})
	var price: int=game.expedition.sale_value(entry)
	parent.add_child(hud._quality_text(str(data.get("name",entry.id)),23,entry,true))
	parent.add_child(hud._label(GameCatalog.quality_name(entry)+" · ×%d"%int(entry.qty),14,GameCatalog.quality_color(entry)))
	var per_cell := int(float(price)/maxi(1, state.item_size(entry).x*state.item_size(entry).y))
	parent.add_child(hud._paragraph("售价 "+hud._money(price)+" · 每格 "+hud._money(per_cell),16,hud.ORANGE))
	parent.add_child(hud._paragraph(hud.item_description(entry,data),14,hud.MUTED))
	var set_note:String=hud.gear_bonus_summary(entry,data)
	if not set_note.is_empty():parent.add_child(hud._paragraph(set_note,13,HarborUI.AMBER))
	if data.get("kind","")=="gun":
		var profile:Dictionary=GameCatalog.weapon_profile(entry)
		parent.add_child(hud._paragraph("%s型号 · %s\n持续 %.1f DPS（含换弹）"%[profile.category_name,profile.role,profile.sustain_dps],14,hud.ORANGE))
	var uid: String=str(entry.uid)
	var single=hud._button("出售此物 · "+hud._money(price),func():game.sell_selected_items([uid]),true)
	single.name="SellSingle_"+uid;single.disabled=not _sale_allowed(entry);parent.add_child(single)
	if not _sale_allowed(entry):parent.add_child(hud._paragraph("已装备或收藏锁定：请先卸下或解锁后出售。",13,hud.ORANGE))
	else:parent.add_child(hud._button("加入 / 移出出售勾选",func():_toggle_settlement_sale(uid)))
	parent.add_child(hud._button("取消收藏锁定" if bool(entry.get("favorite",false)) else "收藏锁定 · 保留此物",func():game.toggle_item_favorite(uid)))

func render_difficulty(parent: Node) -> void:
	if game.game_mode == "extraction":
		parent.add_child(hud._label("搜打撤使用固定行动档位", 25, hud.MINT))
		parent.add_child(hud._paragraph("常规战场开放普通、机密、绝密；炼狱与天穹开放绝密、绝望、无人生还。各档敌人强度、掉落机会与撤离条件固定，在出击前选择。",18,hud.PAPER))
		for tier in RaidCatalog.tiers().values():
			parent.add_child(hud._paragraph("%s  /  %d 分钟  /  入场费随地图变化，出击页可查看" % [tier.name,int(tier.time_limit)/60],17,hud.ORANGE))
		parent.add_child(hud._button("返回游戏",hud.close_panels,true))
		return
	_section(parent,"ENVIRONMENT","生存环境","经典故事模式专用")
	if difficulty_draft.is_empty(): difficulty_draft = game.difficulty.duplicate(true)
	parent.add_child(hud._paragraph("调整感染者强度。生命、伤害与速度立即生效；远程比例立即生效；数量在重新进入地图或下次出击时应用。", 15, hud.MUTED))
	var presets = hud._hbox(parent, 10)
	for entry in [["轻松探索", {"health":0.65,"damage":0.5,"speed":0.75,"density":0.6,"ranged":0.05}], ["标准生存", {"health":1.0,"damage":1.0,"speed":1.0,"density":1.0,"ranged":0.15}], ["艰难求生", {"health":1.6,"damage":1.5,"speed":1.2,"density":1.5,"ranged":0.3}]]:
		var settings: Dictionary = entry[1]
		presets.add_child(hud._button(entry[0],func(): _difficulty_preset(settings)))
	difficulty_labels.clear()
	difficulty_sliders.clear()
	for entry in [["health","感染者生命",0.5,3.0,0.05],["damage","感染者伤害",0.5,3.0,0.05],["speed","感染者速度",0.5,1.8,0.05],["density","感染者数量",0.5,2.0,0.1],["ranged","远程感染者比例",0.0,0.5,0.05]]:
		var card=_card(parent)
		var row = hud._hbox(card,18)
		var label = hud._label(entry[1],16,hud.PAPER)
		label.custom_minimum_size.x = 180
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = entry[2]
		slider.max_value = entry[3]
		slider.step = entry[4]
		slider.value = float(difficulty_draft.get(entry[0],1.0))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 35
		row.add_child(slider)
		var value = hud._label("",16,hud.MINT)
		value.custom_minimum_size.x = 80
		row.add_child(value)
		var key: String = entry[0]
		difficulty_labels[key] = value
		difficulty_sliders[key] = slider
		slider.value_changed.connect(func(number: float): difficulty_draft[key]=number; _difficulty_label(key))
		_difficulty_label(key)
	var bottom = hud._hbox(parent,12)
	bottom.add_child(hud._button("应用难度设置",func(): game.set_difficulty(difficulty_draft.duplicate(true)),true))
	bottom.add_child(hud._button("返回游戏",hud.close_panels))

func _difficulty_label(key: String) -> void:
	if not difficulty_labels.has(key): return
	difficulty_labels[key].text = "%d%%" % int(float(difficulty_draft[key])*100) if key == "ranged" else "%.2f ×" % float(difficulty_draft[key])

func _difficulty_preset(settings: Dictionary) -> void:
	if game.game_mode == "extraction": return
	difficulty_draft = settings.duplicate(true)
	for key in difficulty_sliders:
		difficulty_sliders[key].set_value_no_signal(float(settings[key]))
		_difficulty_label(key)

func _shop_tabs(parent: Node) -> void:
	var tabs = hud._hbox(parent, 12)
	tabs.add_child(HarborUI.heading(hud._label("物资采购" if shop_page == "buy" else "物资出售",23,HarborUI.PAPER)))
	for entry in [["购买", "buy"], ["出售", "sell"]]:
		var key: String = entry[1]
		var button := HarborUI.button(hud, entry[0], func(): shop_page = key; hud.rebuild_current_panel())
		HarborUI.style_button(button, shop_page == key, true)
		tabs.add_child(button)
		HarborUI.animate_choice(button, "visual", 1.10)
	tabs.add_child(HarborUI.button(hud,"黑市",navigate.bind("black_market")))
	tabs.add_child(HarborUI.info_button(hud, "补给/出售", _shop_help))
	if shop_page == "sell": _trade(parent)
	else: _shop(parent)

func _shop_help(parent: Node) -> void:
	parent.add_child(hud._paragraph("新购武器与装具为白色 +0，商店供应白至红六档弹药。彩色弹药可在黑市按口径兑换，也会从弹药箱和战区首领掉落。",14,HarborUI.PAPER))
	parent.add_child(hud._paragraph("配件和科技芯片可在行动中获得。入门、进阶与高阶是枪械型号的档次，与武器的品质和强化等级分开计算。", 14, HarborUI.MUTED))

func _shop(parent: Node) -> void:
	var controls = hud._hbox(parent,7)
	shop_filter_buttons.clear()
	for entry in [["全部", "all"], ["枪械", "weapon"], ["近战", "melee"], ["装具", "equipment"], ["弹药", "ammo"], ["医疗 / 增益", "supply"]]:
		var key: String=entry[1]
		var button: Button = hud._button(entry[0],func():_set_shop_filter(key))
		button.name = "ShopFilter_" + key
		controls.add_child(button)
		HarborUI.animate_choice(button, "visual", 1.10)
		shop_filter_buttons[key]=button
	weapon_category_buttons.clear()
	weapon_category_row=hud._hbox(parent,8)
	weapon_category_row.add_child(hud._label("枪械档次",12,hud.MUTED))
	for option in [["all","全部型号"],["entry","入门"],["advanced","进阶"],["elite","高阶"]]:
		var key: String = option[0]
		var pick: Button = hud._button(option[1],func():_set_weapon_category(key))
		pick.name = "WeaponCategory_" + key
		weapon_category_row.add_child(pick)
		HarborUI.animate_choice(pick, "visual", 1.10)
		weapon_category_buttons[key] = pick
	melee_category_buttons.clear()
	melee_category_row = hud._hbox(parent,8)
	melee_category_row.add_child(hud._label("近战分类",12,hud.MUTED))
	for key: String in ["all"] + GameCatalog.MELEE_SUBTYPES.keys():
		var pick: Button = hud._button(GameCatalog.MELEE_SUBTYPES.get(key,"全部近战"),func():_set_melee_category(key))
		pick.name = "MeleeCategory_" + key
		melee_category_row.add_child(pick)
		HarborUI.animate_choice(pick, "visual", 1.10)
		melee_category_buttons[key] = pick
	var counter: HBoxContainer = hud._hbox(parent,18)
	counter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var shelf_column: VBoxContainer = hud._vbox(counter,8)
	shelf_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_column.size_flags_stretch_ratio = 2.5
	shop_list = hud._scroll(shelf_column,0)
	shop_list.get_parent().name = "ShopItemsScroll"
	var footer := _card(shelf_column)
	footer.name = "ShopPagination"
	var pages: HBoxContainer = hud._hbox(footer, 10)
	shop_previous = HarborUI.button(hud, "‹  上一页", func(): _set_shop_page(shop_page_index - 1))
	shop_previous.name = "ShopPreviousPage"
	shop_previous.custom_minimum_size = Vector2(90, 34)
	pages.add_child(shop_previous)
	shop_pager = hud._label("", 15, HarborUI.PAPER)
	shop_pager.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(shop_pager)
	shop_next = HarborUI.button(hud, "下一页  ›", func(): _set_shop_page(shop_page_index + 1), true)
	shop_next.name = "ShopNextPage"
	shop_next.custom_minimum_size = Vector2(90, 34)
	pages.add_child(shop_next)
	var paper := _card(counter)
	paper.custom_minimum_size.x=clampf(hud._workspace_content_size().x*.23,215,340)
	paper.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	paper.add_theme_stylebox_override("panel",HarborUI.panel_style(Color("102728",.94),HarborUI.BRASS,16))
	order_forms=hud._vbox(paper,7)
	order_forms.add_child(HarborUI.heading(hud._label("港湾补给单",24,HarborUI.PAPER)))
	order_preview=_item_art(order_forms,{},Vector2(100,110))
	order_preview.show_quality_frame=false
	order_name=hud._paragraph("",17,HarborUI.PAPER)
	order_forms.add_child(order_name)
	order_description=hud._paragraph("",12,HarborUI.REGISTER_TEXT)
	order_forms.add_child(order_description)
	order_unit=hud._label("",13,HarborUI.MUTED)
	order_forms.add_child(order_unit)
	shop_ammo_quality=_ammo_quality_picker("ShopAmmoQuality",0,false)
	order_forms.add_child(shop_ammo_quality)
	shop_ammo_quality.item_selected.connect(_change_shop_ammo_grade)
	order_controls=hud._vbox(order_forms,5)
	_render_shop_rows()

func _offers() -> Dictionary:
	if offers_cache.is_empty():offers_cache=game.expedition.shop_offers()
	return offers_cache

func _display_shop_offer(id:String)->Dictionary:
	var offer:Dictionary=_offers()[id]
	if offer.category=="ammo":
		return _offers()[ExpeditionState.ammo_offer_id(id,int(shop_ammo_grades.get(id,0)))]
	return offer

func _change_shop_ammo_grade(index:int)->void:
	if not shelf_buttons.has(active_offer):return
	shop_ammo_grades[active_offer]=int(shop_ammo_quality.get_item_metadata(index))
	var offer:=_display_shop_offer(active_offer)
	var card:MarketShelf=shelf_buttons[active_offer]
	card.entry.rarity=offer.rarity
	card.item_name=str(offer.name)
	card.price_text=hud._money(offer.price)
	card.accessibility_name=card.item_name
	card.queue_redraw()
	_select_offer(active_offer)
	_purchase_total(active_offer)

func _filtered_offer_ids() -> Array:
	var filter_key: String = _offer_filter_key()
	if filtered_offers_cache.has(filter_key):return filtered_offers_cache[filter_key]
	var ids: Array=[]
	var offers: Dictionary=_offers()
	for id in offers:
		var definition: Dictionary = state.catalog.get(offers[id].item_id,{})
		var kind: String = str(definition.get("kind", ""))
		if kind=="ammo" and id!=offers[id].item_id:continue
		if kind != "material" and _shop_matches(kind):
			if weapon_category_filter!="all" and str(definition.get("weapon_category", ""))!=weapon_category_filter:continue
			if melee_category_filter!="all" and str(definition.get("melee_subtype", ""))!=melee_category_filter:continue
			ids.append(id)
	filtered_offers_cache[filter_key]=ids
	return ids

func _remember_shop_scroll() -> void:
	if is_instance_valid(shop_list) and shop_visible_key!="":
		shop_scroll_positions[shop_visible_key]=shop_list.get_parent().scroll_vertical

func _offer_filter_key() -> String:
	return "%s:%s:%s" % [shop_filter, weapon_category_filter, melee_category_filter]

func _set_shop_filter(key: String) -> void:
	_remember_shop_scroll()
	shop_filter=key
	if key!="weapon":weapon_category_filter="all"
	if key!="melee":melee_category_filter="all"
	shop_page_index=0
	_render_shop_rows()

func _set_weapon_category(key:String) -> void:
	_remember_shop_scroll();weapon_category_filter=key
	if key!="all":shop_filter="weapon";melee_category_filter="all"
	shop_page_index=0;_render_shop_rows()

func _set_melee_category(key: String) -> void:
	_remember_shop_scroll()
	shop_filter = "melee"
	weapon_category_filter = "all"
	melee_category_filter = key
	shop_page_index = 0
	_render_shop_rows()

func _set_shop_page(index: int) -> void:
	_remember_shop_scroll()
	shop_page_index=clampi(index,0,maxi(0,ceili(float(_filtered_offer_ids().size())/SHOP_PAGE_SIZE)-1))
	_render_shop_rows()

func _render_shop_rows() -> void:
	if not is_instance_valid(shop_list):return
	for child in shop_list.get_children():
		shop_list.remove_child(child)
		child.queue_free()
	for old in order_controls.get_children():
		order_controls.remove_child(old)
		old.queue_free()
	shelf_buttons.clear()
	purchase_prices.clear()
	purchase_buttons.clear()
	var ids: Array=_filtered_offer_ids()
	var pages: int=maxi(1,ceili(float(ids.size())/SHOP_PAGE_SIZE))
	shop_page_index=clampi(shop_page_index,0,pages-1)
	shop_visible_key = _offer_filter_key() + ":" + str(shop_page_index)
	shop_pager.text="第 %d / %d 页 · %d 款" % [shop_page_index+1,pages,ids.size()]
	shop_previous.disabled=shop_page_index<=0
	shop_next.disabled=shop_page_index>=pages-1
	for key in shop_filter_buttons:
		HarborUI.style_button(shop_filter_buttons[key], key == shop_filter, true)
	weapon_category_row.visible = shop_filter in ["all", "weapon"]
	melee_category_row.visible = shop_filter == "melee"
	for key in weapon_category_buttons:
		HarborUI.style_button(weapon_category_buttons[key], key == weapon_category_filter, true)
	for key in melee_category_buttons:
		HarborUI.style_button(melee_category_buttons[key], key == melee_category_filter, true)
	var shelves := GridContainer.new()
	shelves.name="MarketShelves"
	var available: Vector2 = hud._workspace_content_size()
	shelves.columns=4 if available.x>=1160 else 3 if available.x>=935 else 2 if available.x>=690 else 1
	shelves.add_theme_constant_override("h_separation",12)
	shelves.add_theme_constant_override("v_separation",10)
	shop_list.add_child(shelves)
	var choice:=ButtonGroup.new()
	var normal:=HarborUI.round_edges(HarborUI.panel_style(HarborUI.PANEL,HarborUI.LINE,5))
	var selected_style:=HarborUI.round_edges(HarborUI.panel_style(Color("283735"),HarborUI.AMBER,5,true))
	for index in range(shop_page_index*SHOP_PAGE_SIZE,mini(ids.size(),(shop_page_index+1)*SHOP_PAGE_SIZE)):
		var id: String=str(ids[index])
		var offer:=_display_shop_offer(id)
		var card:=MarketShelf.new()
		card.entry={"id":offer.item_id,"qty":offer.qty,"rarity":offer.rarity,"upgrade":0}
		card.definition=state.catalog[offer.item_id]
		card.item_name=str(offer.name)
		card.price_text=hud._money(offer.price)
		hud.item_hover.bind(card,func(): return card.entry)
		card.accessibility_name=card.item_name
		card.name="InspectOffer_"+id
		card.toggle_mode=true
		card.button_group=choice
		card.add_theme_stylebox_override("normal",normal)
		for role in ["pressed","hover","hover_pressed"]:card.add_theme_stylebox_override(role,selected_style)
		card.pressed.connect(_select_offer.bind(id))
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.custom_minimum_size=Vector2(144,clampf((available.y-210)*.47,126,215) if shelves.columns>=3 else 128)
		shelf_buttons[id]=card
		shelves.add_child(card)
		var order: VBoxContainer=hud._vbox(order_controls,8)
		order.name="Order_"+id
		order.hide()
		var checkout: HBoxContainer = hud._hbox(order,8)
		var qty_label:Label=hud._label("购买份数",13,HarborUI.PAPER)
		qty_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		checkout.add_child(qty_label)
		var count=SpinBox.new()
		count.name="PurchaseCount_"+id
		count.min_value=1;count.max_value=99;count.step=1
		count.value=int(purchase_quantities.get(id,1))
		count.custom_minimum_size=Vector2(82,36)
		count.tooltip_text="购买份数，每份 %d 件；单次最多 99 份。" % int(offer.qty)
		checkout.add_child(count)
		var price=hud._label("",18,HarborUI.AMBER)
		order.add_child(price)
		purchase_prices[id]=price
		var offer_id: String=id
		var buy := HarborUI.button(hud,"购买入仓",func(): game.buy_base_item(_display_shop_offer(offer_id).id,int(purchase_quantities.get(offer_id,1))),true)
		order.add_child(buy)
		purchase_buttons[id]=buy
		count.value_changed.connect(func(value: float):purchase_quantities[offer_id]=int(value);_purchase_total(offer_id))
		_purchase_total(id)
	order_forms.get_parent().visible=not shelf_buttons.is_empty()
	if not shelf_buttons.is_empty():
		_select_offer(active_offer if shelf_buttons.has(active_offer) else str(shelf_buttons.keys()[0]))
	shop_list.get_parent().set_deferred("scroll_vertical",int(shop_scroll_positions.get(shop_visible_key,0)))
	rendered_key=_render_key()

func _select_offer(id: String) -> void:
	if shelf_buttons.has(active_offer):
		order_controls.get_node("Order_"+active_offer).hide()
	active_offer=id
	var selected: MarketShelf=shelf_buttons[id]
	selected.set_pressed_no_signal(true)
	order_controls.get_node("Order_"+id).show()
	order_preview.entry=selected.entry
	order_preview.queue_redraw()
	order_name.text=selected.item_name
	var item: Dictionary=selected.entry
	var data: Dictionary=selected.definition
	shop_ammo_quality.visible=data.kind=="ammo"
	if shop_ammo_quality.visible:shop_ammo_quality.select(int(item.rarity))
	var summary: String=hud.item_description(item,data)
	if data.kind=="gun":
		var profile:=GameCatalog.weapon_profile(item)
		summary="%s · %s   持续 %.0f DPS"%[profile.category_name,profile.role,profile.sustain_dps]
	elif data.kind=="medicine":
		summary=GameCatalog.medicine_effect_text(data)+" · 使用 %.1f 秒"%GameCatalog.medicine_use_seconds(item)
	order_description.text=summary
	order_unit.text=("购买品质  ·  每盒 %d 发"%int(item.qty)) if data.kind=="ammo" else ("%s  ·  每份 %d 件"%[GameCatalog.quality_name(item),int(item.qty)])

func _render_key() -> String:
	return tab+":"+shop_page+":"+_offer_filter_key()+":"+str(shop_page_index)+":"+workshop_page+":deploy="+str(deployment_active)+":"+str(deploy_step)+":"+deploy_zone+":"+str(selected_tiers.get(deploy_zone,""))+":"+str(selected_no_return_depth)+":"+str(game.expedition.no_return_rank(deploy_zone))+":"+selected_insurance+":"+str(deployment_night)

func refresh_visible_state() -> bool:
	if tab=="workshop" and rendered_key==_render_key():
		if is_instance_valid(balance_label):balance_label.text=hud._money(game.expedition.credits)
		if workshop_page=="equipment" and is_instance_valid(workshop_host):
			if chip_layout_signature != _chip_layout_key():
				_render_workshop_equipped()
			if workshop_layout_signature == _workshop_detail_layout(_all_equipment()) and _refresh_affix_view():
				_refresh_enhancement_actions()
				_update_workshop_expansion()
			else:
				_refresh_workshop()
			return true
		if workshop_page=="chips" and is_instance_valid(chip_details):
			return _refresh_chip_workshop()
	if tab=="loadout" and rendered_key==_render_key() and is_instance_valid(hud.inventory_grid):
		# Selecting an item must not re-run purchase planning or reset quantity controls.
		if loadout_inventory_hash==state.inventory.hash() and loadout_credits==game.expedition.credits and loadout_stock_revision==game.expedition.revision:
			if loadout_active_slot!=state.active_weapon_slot:loadout_active_slot=state.active_weapon_slot;_render_loadout_gear()
			return true
		return false
	if tab=="warehouse" and rendered_key==_render_key() and is_instance_valid(warehouse_grid):
		if warehouse_equipped_hash != state.equipped.hash():return false
		if is_instance_valid(hud.inventory_grid) and not hud.inventory_grid.layout_matches_state():return false
		if is_instance_valid(hud.inventory_grid):hud.inventory_grid.queue_redraw()
		if is_instance_valid(balance_label):balance_label.text=hud._money(game.expedition.credits)
		if warehouse_render_revision!=_warehouse_revision() or game.expedition.warehouse.size()!=warehouse_by_uid.size():
			_render_warehouse_rows()
		_refresh_warehouse_detail()
		return true
	if tab!="shop" or shop_page!="buy" or rendered_key!=_render_key() or not is_instance_valid(shop_list):return false
	if is_instance_valid(balance_label):balance_label.text=hud._money(game.expedition.credits)
	for id in purchase_buttons:_purchase_total(str(id))
	return true

func _shop_matches(kind: String) -> bool:
	match shop_filter:
		"weapon": return kind=="gun"
		"melee": return kind=="melee"
		"equipment": return kind=="equipment"
		"ammo": return kind=="ammo"
		"supply": return kind=="medicine"
		"mod": return kind in ["attachment","plugin","upgrade"]
	return true

func _purchase_total(id: String) -> void:
	var offer:=_display_shop_offer(id)
	var total: int=int(offer.price)*int(purchase_quantities.get(id,1))
	if is_instance_valid(purchase_prices.get(id)):
		purchase_prices[id].text="合计 " + hud._money(total)
	if is_instance_valid(purchase_buttons.get(id)):
		purchase_buttons[id].disabled=total>game.expedition.credits

func _collection_discoveries(id:String) -> int:
	var discoveries=game.expedition.get("collection_discoveries")
	return maxi(0,int(discoveries.get(id,{}).get("count",0))) if discoveries is Dictionary else 0

func _collection_count(id:String) -> int:
	return maxi(0,int(game.expedition.collection_log.get(id,{}).get("count",0)))

func _collection_matches() -> Array:
	var matches:Array=[]
	for id in RaidCatalog.collectibles():
		var definition:Dictionary=RaidCatalog.collectibles()[id]
		if definition.get("car_model",false):continue
		if collection_filter=="global" and definition.zone!="all":continue
		if collection_filter not in ["all","global"] and definition.zone!=collection_filter:continue
		if collection_quality==-2 and int(definition.rarity)<5:continue
		if collection_quality>=0 and int(definition.rarity)!=collection_quality:continue
		matches.append(id)
	if collection_view=="cards":
		matches.sort_custom(func(a,b):return int(RaidCatalog.collectibles()[a].rarity)>int(RaidCatalog.collectibles()[b].rarity))
	if collection_view=="counts":
		matches.sort_custom(func(a,b):
			if _collection_discoveries(a)!=_collection_discoveries(b):return _collection_discoveries(a)>_collection_discoveries(b)
			if _collection_count(a)!=_collection_count(b):return _collection_count(a)>_collection_count(b)
			return str(a)<str(b)
		)
	return matches

func _collection(parent: Node) -> void:
	if collection_filter not in ["all","global"] and not RaidCatalog.maps().has(collection_filter):collection_filter="all"
	_section(parent,"RELIC ARCHIVE","收集物图鉴","")
	var count:int=0
	var total:=0
	var catalogue := RaidCatalog.collectibles()
	for id in catalogue:
		if catalogue[id].get("car_model",false):continue
		total+=1
		if _collection_count(id)>0:count+=1
	parent.add_child(hud._paragraph("永久收藏  %d / %d  ·  成功带出才点亮；仅发现不解锁。"%[count,total],15,hud.MINT))
	var filters=hud._hbox(parent,7)
	for entry in [["全部","all"],["潮汐水坝","dam"],["灰塔研究所","lab"],["赤港货运区","harbor"],["炼狱","hell"],["天穹","heaven"],["全图珍藏","global"]]:
		var key:String=entry[1]
		filters.add_child(hud._button(entry[0],func():collection_filter=key;collection_page=0;hud.rebuild_current_panel(),collection_filter==key))
	var options:=HFlowContainer.new()
	options.add_theme_constant_override("h_separation",7)
	parent.add_child(options)
	for entry in [["红 / 彩",-2],["全部品质",-1],["紫色",3],["金色",4],["红色",5],["彩色",6]]:
		var quality:int=entry[1]
		var filter=hud._button(entry[0],func():_set_collection_quality(quality),collection_quality==quality)
		filter.name="CollectionQuality_%d"%quality;options.add_child(filter)
	var spacer=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;options.add_child(spacer)
	for entry in [["图鉴卡片","cards"],["发现 / 带出记录","counts"]]:
		var view:String=entry[1]
		var button=hud._button(entry[0],func():collection_view=view;collection_page=0;hud.rebuild_current_panel(),collection_view==view)
		button.name="CollectionView_"+view;options.add_child(button)
	options.add_child(HarborUI.info_button(hud, "发现与带出", func(body): body.add_child(hud._paragraph("战区内首次发现和撤离带出分别记录。曾经成功带出的藏品会永久点亮。",14,HarborUI.PAPER))))
	var spread: HBoxContainer = hud._hbox(parent,12)
	spread.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var list: VBoxContainer = hud._scroll(spread,int(maxf(230,hud._workspace_content_size().y-274)))
	exhibit_body=null
	var matches:Array=_collection_matches()
	var page_size:int=9 if collection_view=="cards" else 8
	collection_page=clampi(collection_page,0,maxi(0,ceili(float(matches.size())/page_size)-1))
	if matches.is_empty():list.add_child(hud._paragraph("这个地图与品质组合暂无藏品。可切换地图或品质查看。",17,hud.MUTED))
	elif collection_view=="counts":_collection_count_rows(list,matches.slice(collection_page*page_size,(collection_page+1)*page_size))
	else:
		var plate: PanelContainer = _card(spread,HarborUI.BRASS)
		plate.custom_minimum_size.x=clampf(hud._workspace_content_size().x*.37,232,520)
		exhibit_body=hud._vbox(plate,8)
		var grid=GridContainer.new();grid.columns=3 if hud._workspace_content_size().x>1100 else 2
		grid.add_theme_constant_override("h_separation",12);grid.add_theme_constant_override("v_separation",12)
		grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_child(grid)
		var visible_items := matches.slice(collection_page*page_size,(collection_page+1)*page_size)
		for id in visible_items:_collection_card(grid,str(id))
		_show_exhibit(exhibit_id if exhibit_id in visible_items else str(visible_items[0]))
	var pages=hud._hbox(parent,10)
	pages.add_child(hud._button("‹ 上一页",func():collection_page=maxi(0,collection_page-1);hud.rebuild_current_panel()))
	pages.add_child(hud._label("第 %d / %d 页 · 共 %d 种"%[collection_page+1,maxi(1,ceili(float(matches.size())/page_size)),matches.size()],13,hud.MUTED))
	pages.add_child(hud._button("下一页 ›",func():collection_page=mini(maxi(0,ceili(float(matches.size())/page_size)-1),collection_page+1);hud.rebuild_current_panel()))

func _collection_card(parent:Node,id:String) -> void:
	var data:Dictionary=RaidCatalog.collectibles()[id];var obtained:bool=_collection_count(id)>0
	var quality_entry:Dictionary={"id":id,"rarity":int(data.rarity)};var color:Color=GameCatalog.quality_color(quality_entry)
	var card=_card(parent,color.darkened(0.45));card.name="Collection_"+id;card.set_meta("unlocked",obtained);card.set_meta("quality",int(data.rarity));card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if int(data.rarity) == 6:
		hud._rainbow_frame(card,0)
	card.tooltip_text=str(data.desc)+"\n来源："+str(data.hint)
	card.focus_mode=Control.FOCUS_ALL
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed):
			_show_exhibit(id)
			if game.tutorial_active():game.tutorial.record("view_exhibit")
			card.accept_event())
	var col=hud._vbox(card,5)
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var icon=GameHUD.ItemIcon.new();icon.setup(state,game);icon.entry=quality_entry;icon.custom_minimum_size=Vector2(110,90);icon.show_quality_frame=false;icon.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not obtained:icon.modulate=Color(0.72,0.79,0.85,0.8)
	col.add_child(icon)
	var name_label=hud._quality_text(str(data.name),17,quality_entry,true);name_label.name="CollectionName_"+id;col.add_child(name_label)
	col.add_child(hud._label("已点亮 / EXTRACTED" if obtained else "未带出 / 未点亮",11,Color("75d7df") if obtained else hud.MUTED))
	col.add_child(hud._label("发现 %d 次 · 累计带出 %d 件"%[_collection_discoveries(id),_collection_count(id)],12,hud.PAPER if obtained else hud.MUTED))
	var zone_name:String=str(RaidCatalog.maps().get(data.zone,{}).get("name","全图极罕见"));var dims:Array=data.get("size",[1,1]);var value:int=GameCatalog.item_value({"id":id,"qty":1,"rarity":int(data.rarity)})
	col.add_child(hud._label(hud._money(value),20,Color("eab66b")))
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.tooltip_text+="  ·  %s  ·  %d×%d 格"%[zone_name,dims[0],dims[1]]

func _show_exhibit(id: String) -> void:
	if not is_instance_valid(exhibit_body):return
	exhibit_id=id
	for node in exhibit_body.get_children():
		exhibit_body.remove_child(node)
		node.queue_free()
	var data: Dictionary=RaidCatalog.collectibles()[id]
	var item := {"id":id,"rarity":int(data.rarity),"qty":1}
	var display:=Control.new()
	display.name="ArchiveGlassCase"
	display.custom_minimum_size.y=clampf(hud._workspace_content_size().y*.32,148,295)
	display.clip_contents=true
	exhibit_body.add_child(display)
	HarborUI.scene(display,false,.56,"res://assets/ui/harbor_gear/salvage-exhibit.webp")
	var icon:=_item_art(display,item,Vector2.ZERO)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.anchor_left=.15
	icon.anchor_right=.85
	icon.anchor_top=.09
	icon.anchor_bottom=.83
	icon.show_quality_frame=false
	var label:=Stationery.inset(exhibit_body,hud,5)
	label.add_child(HarborUI.heading(hud._paragraph(str(data.name),22,Stationery.INK)))
	var zone:String=RaidCatalog.maps().get(data.zone,{}).get("name","全图珍藏")
	var dims:Array=data.get("size",[1,1])
	label.add_child(hud._label("%s  ·  %d×%d 格"%[GameCatalog.quality_name(item),dims[0],dims[1]],14,Stationery.PENCIL))
	label.add_child(hud._paragraph(str(data.desc),14,Stationery.INK))
	label.add_child(hud._paragraph(zone+"  ·  "+str(data.hint),13,Stationery.PENCIL))
	Stationery.stamp(label,hud,"发现 %d 次 · 累计带出 %d 件"%[_collection_discoveries(id),_collection_count(id)],Stationery.APPROVED)

func _collection_count_rows(parent:Node,ids:Array) -> void:
	var heading=hud._hbox(parent,12)
	for column in [["藏品 / 来源",400],["品质",100],["发现次数",110],["累计带出件数",145],["收藏状态",120]]:
		var label=hud._label(column[0],14,hud.MINT);label.custom_minimum_size.x=column[1];heading.add_child(label)
	for id in ids:
		var data:Dictionary=RaidCatalog.collectibles()[id];var entry:Dictionary={"id":id,"rarity":int(data.rarity)}
		var row=hud._hbox(parent,12);row.name="CollectionCount_"+str(id)
		var info=hud._vbox(row,3);info.custom_minimum_size.x=400
		info.add_child(hud._quality_text(str(data.name),17,entry))
		info.add_child(hud._label(str(RaidCatalog.maps().get(data.zone,{}).get("name","全图珍藏")),11,hud.MUTED))
		for column in [[GameCatalog.quality_name(entry),100],["%d 次"%_collection_discoveries(id),110],["%d 件"%_collection_count(id),145],["已点亮" if _collection_count(id)>0 else "未带出",120]]:
			var label=hud._label(column[0],14,hud.PAPER if _collection_count(id)>0 else hud.MUTED);label.custom_minimum_size.x=column[1];row.add_child(label)

class MapEmblem:
	extends Control
	var zone:String="dam"
	var keyart:Texture2D
	var atlas:Texture2D
	func _ready():
		if zone=="base" and ResourceLoader.exists("res://assets/ui/menu_keyart_20.png"):keyart=load("res://assets/ui/menu_keyart_20.png")
		if ResourceLoader.exists("res://assets/ui/map_atlas_20.png"):atlas=load("res://assets/ui/map_atlas_20.png")
		queue_redraw()
	func _p(points:Array,color:Color):draw_colored_polygon(PackedVector2Array(points),color)
	func _block(p:Vector2,w:float,d:float,h:float,color:Color):
		var a=p+Vector2(0,-h);var b=p+Vector2(w,-h-w*0.35);var c=p+Vector2(w+d,d*0.35-w*0.35-h);var e=p+Vector2(d,d*0.35-h)
		_p([a,e,e+Vector2(0,h),p],color.darkened(0.35))
		_p([e,c,c+Vector2(0,h),e+Vector2(0,h)],color.darkened(0.6))
		_p([a,b,c,e],color)
		draw_polyline(PackedVector2Array([a,b,c,e,a]),color.lightened(0.25),1)
		for x in range(10,int(d),18):draw_line(a+Vector2(x,x*0.35+8),a+Vector2(x,x*0.35+h-4),color.lightened(0.1),2)
	func _marker(p:Vector2,label:String,color:Color):
		draw_circle(p,12,Color(0.02,0.04,0.07,0.9));draw_arc(p,12,0,TAU,24,color,1.5)
		draw_string(ThemeDB.fallback_font,p+Vector2(-4,5),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
	func _draw():
		if size.x<=0 or size.y<=0:return
		draw_set_transform(Vector2.ZERO,0,size/Vector2(640,300))
		if atlas!=null and zone in ["dam","lab","harbor","hell","heaven","shelter"]:
			var index:int=["dam","lab","harbor","hell","heaven","shelter"].find(zone)
			var cell:Vector2=atlas.get_size()/Vector2(3,2)
			var crop:Vector2=cell-Vector2(4,4);var ratio:float=size.x/size.y
			if crop.x/crop.y>ratio:crop.x=crop.y*ratio
			else:crop.y=crop.x/ratio
			var origin:Vector2=Vector2(index%3,int(index/3))*cell+(cell-crop)*Vector2(0.5,0.42)
			draw_texture_rect_region(atlas,Rect2(0,0,640,300),Rect2(origin,crop))
			draw_rect(Rect2(0,0,640,300),Color(0.015,0.035,0.065,0.04))
			draw_rect(Rect2(0,0,640,300),Color("314858"),false,1);draw_set_transform(Vector2.ZERO);return
		draw_rect(Rect2(0,0,640,300),Color("0b1421"))
		for n in range(12):
			var y:float=25+n*26;draw_line(Vector2(0,y),Vector2(640,y-120),Color("142332"),1)
		for n in range(16):draw_line(Vector2(n*50-180,0),Vector2(n*50+100,300),Color("142332"),1)
		match zone:
			"base":
				if keyart!=null:
					var texture_size:Vector2=keyart.get_size();var region_height:float=minf(texture_size.y,texture_size.x*size.y/size.x)
					draw_texture_rect_region(keyart,Rect2(0,0,640,300),Rect2(0,(texture_size.y-region_height)*0.55,texture_size.x,region_height))
				draw_rect(Rect2(0,0,640,300),Color(0.01,0.04,0.07,0.12))
				draw_rect(Rect2(0,254,640,46),Color(0.025,0.05,0.08,0.8))
				draw_string(ThemeDB.fallback_font,Vector2(24,282),"LIGHTHOUSE / SAFE SECTOR",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("eab66b"))
			"dam":
				_p([Vector2(0,30),Vector2(255,0),Vector2(365,300),Vector2(0,300)],Color("143943"))
				for n in range(25):
					var y:float=n*15;draw_line(Vector2(8,y),Vector2(250+y*0.2,y-20),Color("28515a"),1)
				_p([Vector2(140,35),Vector2(190,20),Vector2(410,250),Vector2(370,270)],Color("273c46"))
				_p([Vector2(145,24),Vector2(190,12),Vector2(410,236),Vector2(369,253)],Color("a0aaa4"))
				for n in range(8):
					var p:Vector2=Vector2(170+n*26,47+n*26);draw_line(p,p+Vector2(-43,34),Color("6c7c81"),10);draw_line(p+Vector2(-45,35),p+Vector2(-76,83),Color("5c9a9f"),4)
				_block(Vector2(390,118),70,70,49,Color("647780"));_block(Vector2(470,210),70,45,27,Color("4a6873"))
				for n in range(3):_block(Vector2(415+n*50,65),20,23,37,Color("3c5863"))
				_marker(Vector2(270,138),"A",Color("eab66b"));_marker(Vector2(470,132),"B",Color("75d7df"))
			"lab":
				_p([Vector2(80,80),Vector2(390,10),Vector2(620,205),Vector2(280,300)],Color("253742"))
				for n in range(5):draw_line(Vector2(110+n*60,70-n*8),Vector2(330+n*60,265-n*8),Color("45565a"),4)
				draw_circle(Vector2(330,165),58,Color("203e37"));draw_arc(Vector2(330,165),42,0,TAU,30,Color("5b8066"),3)
				_block(Vector2(103,134),110,65,46,Color("627680"));_block(Vector2(310,83),140,50,62,Color("859692"));_block(Vector2(375,252),120,55,48,Color("536e7a"))
				for n in range(5):draw_rect(Rect2(335+n*19,40-n*6,9,9),Color("b2c6b4"))
				for p in [Vector2(272,219),Vector2(340,200),Vector2(334,131)]:draw_circle(p,13,Color(0.35,0.62,0.40,0.14));draw_circle(p,4,Color("729b6b"))
				_marker(Vector2(370,67),"A",Color("eab66b"));_marker(Vector2(338,173),"!",Color("8faf78"))
			"harbor":
				draw_rect(Rect2(0,160,640,140),Color("163442"))
				for n in range(12):draw_line(Vector2(n*56,195+n%3*19),Vector2(n*56+48,188+n%3*19),Color("2a4b58"),2)
				_p([Vector2(0,40),Vector2(530,0),Vector2(640,162),Vector2(42,205)],Color("35444a"))
				for n in range(12):_block(Vector2(45+(n%6)*71,90+int(n/6)*60),42,28,22,Color("8f6452") if n%3==0 else Color("4a7181") if n%3==1 else Color("8d895f"))
				for x in [150,420]:
					draw_line(Vector2(x,175),Vector2(x,27),Color("c1a36f"),6);draw_line(Vector2(x+70,160),Vector2(x+70,30),Color("9a805c"),6)
					draw_line(Vector2(x-30,28),Vector2(x+120,12),Color("d0ac70"),7);draw_line(Vector2(x+110,15),Vector2(x+110,95),Color("7e8d8e"),2)
					draw_line(Vector2(x,140),Vector2(x+70,35),Color("8d7b5c"),3)
				_p([Vector2(360,236),Vector2(560,212),Vector2(608,241),Vector2(578,264),Vector2(389,282)],Color("6a7477"))
				_block(Vector2(430,261),85,28,18,Color("a0a3a0"));_marker(Vector2(275,144),"A",Color("eab66b"))
			"hell":
				_p([Vector2(0,90),Vector2(135,15),Vector2(290,55),Vector2(385,0),Vector2(640,120),Vector2(640,300),Vector2(0,300)],Color("2b272e"))
				for i in range(5):
					var x:float=30+i*142;_p([Vector2(x,90),Vector2(x+55,133),Vector2(x+15,205),Vector2(x+90,300),Vector2(x+58,300),Vector2(x-5,207),Vector2(x+35,135)],Color("a84935"))
					draw_polyline(PackedVector2Array([Vector2(x+8,90),Vector2(x+45,135),Vector2(x+6,207),Vector2(x+75,300)]),Color("ee9e53"),4)
				for x in [115,420]:_block(Vector2(x,214),70,52,86,Color("55404a"));_block(Vector2(x+20,126),18,30,50,Color("71615c"))
				_p([Vector2(220,225),Vector2(285,105),Vector2(355,100),Vector2(420,220)],Color("35232c"))
				draw_arc(Vector2(320,196),70,PI,TAU,20,Color("95533e"),14)
				_p([Vector2(270,140),Vector2(243,58),Vector2(294,118)],Color("a47b60"));_p([Vector2(350,117),Vector2(397,53),Vector2(373,143)],Color("a47b60"))
				draw_circle(Vector2(320,174),26,Color("cb7644"));draw_circle(Vector2(320,174),19,Color("33242b"));_marker(Vector2(320,174),"S",Color("ffc27b"))
			"heaven":
				draw_rect(Rect2(0,0,640,300),Color("22374c"))
				for n in range(13):draw_circle(Vector2(n*58-20,240+(n%3)*18),64,Color("425a6a"));draw_circle(Vector2(n*58+10,278+(n%2)*10),65,Color("617780"))
				_p([Vector2(70,165),Vector2(315,80),Vector2(585,177),Vector2(334,262)],Color("80908c"))
				_p([Vector2(70,165),Vector2(334,262),Vector2(322,287),Vector2(130,228)],Color("526a73"))
				for x in [125,450]:_block(Vector2(x,172),25,35,100,Color("d7d8bd"));_block(Vector2(x-7,70),40,35,15,Color("a4b8b6"))
				_block(Vector2(264,199),60,65,110,Color("c8d3c9"));_block(Vector2(280,91),30,32,40,Color("ede1bb"))
				draw_arc(Vector2(321,75),45,0,TAU,48,Color("e9c989"),3);draw_arc(Vector2(321,75),56,PI*0.15,PI*0.8,24,Color("8bd6df"),2)
				for x in [-1,1]:_p([Vector2(321+x*18,100),Vector2(321+x*102,61),Vector2(321+x*70,126),Vector2(321+x*24,142)],Color("9bbdcb"))
				_marker(Vector2(321,174),"M",Color("f1d69a"))
		if zone!="base":
			draw_rect(Rect2(0,0,640,28),Color(0.02,0.04,0.07,0.68));draw_string(ThemeDB.fallback_font,Vector2(14,19),"TACTICAL RECON / "+zone.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("91aabc"))
			for x in [10,625]:draw_line(Vector2(x,38),Vector2(x,58),Color("75d7df"),2);draw_line(Vector2(x,38),Vector2(x+(-10 if x>20 else 10),38),Color("75d7df"),2)
			draw_string(ThemeDB.fallback_font,Vector2(14,286),"N  ↑     LIVE TERRAIN / SECTOR SCAN",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("91aabc"))
		draw_rect(Rect2(0,0,640,300),Color("314858"),false,2)
		draw_set_transform(Vector2.ZERO)
