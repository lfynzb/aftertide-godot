extends RefCounted
## Regional armory and ammunition use stable item IDs across saves.
const Patterns := preload("res://scripts/forge_melee_patterns.gd")
const REGIONS := {
	"dam":{"name":"波塞冬","family":"shotgun","element":"frost","base":"saiga12","blade":"halberd","gun":"碎潮","melee":"潮叉","ammo":"潮芯弹","shot":140,"mag":6,"per_stage":32,"tint":Color("65c4ce")},
	"lab":{"name":"赫尔墨斯","family":"smg","element":"gale","base":"vector","blade":"katana","gun":"疾使","melee":"翼刃","ammo":"翼芯弹","shot":28,"mag":18,"per_stage":8,"tint":Color("95cdaf")},
	"harbor":{"name":"宙斯","family":"machinegun","element":"thunder","base":"m249","blade":"war_hammer","gun":"雷轴","melee":"霆锤","ammo":"霆芯弹","shot":40,"mag":45,"per_stage":10,"melee_tempo":4.0,"tint":Color("ffcc67")},
	"hell":{"name":"赫淮斯托斯","family":"ar","element":"fire","base":"scar_h","blade":"fire_axe","gun":"炉脊","melee":"砧斧","ammo":"炉芯弹","shot":62,"mag":12,"per_stage":16,"tint":Color("ec8968")},
	"heaven":{"name":"倪克斯","family":"sniper","element":"dark","base":"barrett_m82","blade":"reaper_scythe","gun":"晦星","melee":"夜镰","ammo":"夜芯弹","shot":240,"mag":3,"per_stage":60,"tint":Color("b697e4")}
}
const ELEMENT_LABEL := {"frost":"冰霜","gale":"飓风","thunder":"雷电","fire":"火焰","dark":"暗黑"}
const FAMILY_LABEL := {"shotgun":"霰弹枪","smg":"冲锋枪","machinegun":"机枪","ar":"步枪","sniper":"狙击枪"}
const ARMOR := {"helmet":["面盔","heavy_helmet",600],"vest":["胸甲","plate_carrier",900],"legs":["腿甲","heavy_legs",700]}
const MELEE_STAGE := [0,100,160,220,280,360]
const SET_SHIELD := 3000.0
const SET_ELEMENT_RATIO := .50
const SET_MELEE_DAMAGE := 800.0
const SET_MELEE_TEMPO := 3.0
const SET_MELEE_REACH := 370.0
const SET_MELEE_REACH_LIMIT := 450.0
const SET_MELEE_VIEW := .75
const AMMO_MULTIPLIER := 4.5
const SET_SLOTS := ["helmet","vest","legs","weapon","secondary"]
const SET_PARTS := ["helmet","vest","legs","gun","melee"]

static func item_id(zone:String,piece:String)->String:
	return "forge_%s_%s"%[zone,piece]

static func populate(catalog:Dictionary)->void:
	for zone:String in REGIONS:
		var set_data:Dictionary=REGIONS[zone]
		var effect_name:String=ELEMENT_LABEL[set_data.element]
		var family_name:String=FAMILY_LABEL[set_data.family]
		var ammo_id:=item_id(zone,"ammo")
		for slot:String in ARMOR:
			var model:Array=ARMOR[slot]
			var armor:Dictionary=catalog[model[1]].duplicate(true)
			var effect:String
			match slot:
				"helmet":effect="武器觉醒为%s时，命中额外造成 60 点%s伤害。"%[effect_name,effect_name]
				"vest":effect="%s每发增加 %d 点伤害。"%[family_name,set_data.shot]
				"legs":effect="%s弹匣容量 +%d 发。"%[family_name,set_data.mag]
			armor.merge({"name":str(set_data.name)+"·"+str(model[0]),"forge_armor":model[2],"desc":effect},true)
			_register(catalog,zone,slot,armor)
		var gun:Dictionary=catalog[set_data.base].duplicate(true)
		gun.merge({"name":set_data.gun,"ammo_type":ammo_id,"art_parent":set_data.base,"desc":"可无限装填内置弹药。携带%s时，换弹优先装填专弹。觉醒为%s后，每阶额外增加 %d 点%s伤害。"%[set_data.ammo,effect_name,set_data.per_stage,effect_name]},true)
		gun.desc=str(preload("res://scripts/forge_firearms.gd").DESCRIPTIONS[zone])+"\n"+str(gun.desc)
		_register(catalog,zone,"gun",gun)
		var blade:Dictionary=catalog[set_data.blade].duplicate(true)
		blade.erase("melee_special")
		if zone=="heaven":
			blade.merge({"damage":74.0,"range":104.0,"cooldown":.78,"melee_arc_cos":.30,"melee_targets":3},true)
		blade.erase("fixed_melee_view")
		blade.view_range=1.0
		blade.merge({"name":set_data.melee,"art_parent":set_data.blade,"desc":"挥击无需弹药。穿齐本系五件后强化威力、攻速和范围，并附加%s伤害。穿齐且同系觉醒时，每阶另加对应元素伤害。"%effect_name},true)
		var signature := "forge_"+str(set_data.element)
		if Patterns.DESCRIPTIONS.has(signature):
			blade.melee_signature=signature
			blade.melee_tint=set_data.tint
			blade.desc=Patterns.DESCRIPTIONS[signature]+blade.desc
		_register(catalog,zone,"melee",blade)
		_register(catalog,zone,"ammo",{"name":set_data.ammo,"kind":"ammo","weight":.02,"ammo_damage_mult":AMMO_MULTIPLIER,"rarity":6,"stack_max":60,"size":[1,1],"desc":"%s可选用的强化弹药，装填后伤害倍率为 4.5×。"%set_data.gun})
		_register(catalog,zone,"blank",{"name":str(set_data.name)+"·工坊坯件","kind":"material","weight":.2,"rarity":6,"stack_max":20,"size":[1,1],"desc":"旧神铸站的库存坯料。"})

static func _register(catalog:Dictionary,zone:String,part:String,item:Dictionary)->void:
	item.forge_region=zone
	item.forge_part=part
	item.shop_disabled=true
	item.erase("challenge_exclusive")
	item.rarity=6
	catalog[item_id(zone,part)]=item

static func matches_family(armor:Dictionary,weapon:Dictionary)->bool:
	var region:String=armor.get("forge_region","")
	return REGIONS.has(region) and weapon.get("gun_class","")==REGIONS[region].family

static func uses_internal_magazine(weapon: Dictionary) -> bool:
	return weapon.get("forge_part","")=="gun"

static func apply_melee_set(stats: Dictionary, region: String) -> void:
	var model: Dictionary = REGIONS[region]
	stats.damage += SET_MELEE_DAMAGE
	stats.cooldown /= float(model.get("melee_tempo",SET_MELEE_TEMPO))
	stats.melee_reach_limit = SET_MELEE_REACH_LIMIT
	stats.range = minf(SET_MELEE_REACH_LIMIT,float(stats.range)+SET_MELEE_REACH)
	stats.view_range = minf(2.0,float(stats.view_range)+SET_MELEE_VIEW)
	stats.melee_targets = maxi(8,int(stats.melee_targets))
	stats.melee_stamina = minf(3.2,float(stats.melee_stamina))
	stats.melee_arc_degrees = minf(270.0,float(stats.melee_arc_degrees)+32.0)
	stats.melee_arc_cos = cos(deg_to_rad(float(stats.melee_arc_degrees)*.5))
	if stats.melee_style=="thrust":stats.melee_thrust_width=maxf(52.0,float(stats.melee_thrust_width))
	stats.melee_signature = "forge_"+str(model.element)
	stats.melee_tint = model.tint
	stats.forge_set_element = model.element
	stats.forge_set_ratio = SET_ELEMENT_RATIO

static func elemental_flat(weapon:Dictionary,helmet:Dictionary,element:String,stage:int,melee_set:bool=false)->float:
	if stage<1 or stage>5:return 0.0
	var amount:=0.0
	var helm_set:Dictionary=REGIONS.get(helmet.get("forge_region",""),{})
	if helm_set.get("element","")==element:amount+=60.0
	var weapon_set:Dictionary=REGIONS.get(weapon.get("forge_region",""),{})
	if not weapon_set.is_empty() and weapon_set.element==element and (weapon.kind!="melee" or melee_set):
		amount+=float(MELEE_STAGE[stage]) if weapon.kind=="melee" else float(weapon_set.per_stage)*stage
	return amount
