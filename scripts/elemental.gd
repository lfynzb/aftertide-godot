extends RefCounted
## Each weapon holds one element and one stage. Existing saves start at stage I.

const STAGES := {
	1:{"name":"一阶","mark":"I","cores":10,"conversion":0.0,"bonus":.20},
	2:{"name":"二阶","mark":"II","cores":15,"conversion":.50,"bonus":.20},
	3:{"name":"三阶","mark":"III","cores":20,"conversion":1.0,"bonus":.20},
	4:{"name":"四阶","mark":"IV","cores":30,"conversion":1.0,"bonus":.50},
	5:{"name":"五阶","mark":"V","cores":50,"conversion":1.0,"bonus":1.0},
}
const SLOW_DURATION := 1.8
const MELEE_DAMAGE_MULTIPLIER := .60
const SLOW_MULTIPLIER := .63
const DARK_BLAST_FRACTION := .10
const DARK_BLAST_RADIUS := 125.0
const ELEMENTS := {
	"fire":{"name":"火焰","core":"core_fire","color":Color("f3a060"),"description":"额外火焰伤害的 60% 分四次燃烧结算。"},
	"frost":{"name":"冰霜","core":"core_frost","color":Color("a6dff5"),"description":"命中使目标移速降低 37%，持续 1.8 秒。"},
	"thunder":{"name":"雷电","core":"core_thunder","color":Color("e8ce79"),"description":"命中后电弧串联至最多两名邻近敌人。"},
	"gale":{"name":"飓风","core":"core_gale","color":Color("a3d7bc"),"description":"命中会击退普通敌人。"},
	"dark":{"name":"暗黑","core":"core_dark","color":Color("d0a6fd"),"description":"击败敌人时，对周围敌人造成亡者生命上限 10% 的爆炸伤害。"}
}
const RESONANCE_AFFIXES := {
	"resonance_fire":"fire", "resonance_frost":"frost", "resonance_thunder":"thunder",
	"resonance_gale":"gale", "resonance_dark":"dark",
}

const DAY := ["fire","frost","thunder","gale"]
const CORES := ["core_fire","core_frost","core_thunder","core_gale","core_dark"]
const CORE_RARITY := 6

static func resonance_bonus(count: int) -> float:
	if count >= 5:return 1.0
	if count >= 3:return 0.5
	return 0.0

static func stage(entry: Dictionary) -> int:
	if not ELEMENTS.has(str(entry.get("element",""))):return 0
	var saved = entry.get("element_stage",1)
	return int(saved) if (saved is int or saved is float) and STAGES.has(int(saved)) else 1

static func bonus(rank: int) -> float:
	return float(STAGES.get(rank,{}).get("bonus",0.0))

static func conversion(rank: int) -> float:
	return float(STAGES.get(rank,{}).get("conversion",0.0))

static func stage_name(rank: int) -> String:
	return str(STAGES.get(rank,{}).get("name","后续阶位"))

static func stage_damage_text(element: String,rank: int) -> String:
	var info: Dictionary = ELEMENTS.get(element,{})
	if info.is_empty() or not STAGES.has(rank):return ""
	var element_name := str(info.name)
	var extra := "额外 +%d%% %s伤害"%[roundi(bonus(rank)*100.0),element_name]
	var converted := roundi(conversion(rank)*100.0)
	return "%d%% 伤害转化 · %s"%[converted,extra] if converted>0 else extra

static func description(element: String, rank: int = 1) -> String:
	var damage := stage_damage_text(element,rank)
	return "" if damage.is_empty() else damage+"。"+str(ELEMENTS[element].description)

static func definitions() -> Dictionary:
	var items := {}
	for id: String in ELEMENTS:
		var info: Dictionary = ELEMENTS[id]
		var source := "在无人生还的保险柜、地标珍藏柜与战区首领处独立抽取元素核心。"
		if id=="dark":source+="暗黑核心仅在夜战时进入候选池。"
		items[info.core]={"name":str(info.name)+"核心","kind":"material","rarity":CORE_RARITY,"size":[1,1],"weight":.12,"element_core":true,
			"shop_disabled":true,"desc":"用于 +100 武器的五阶元素觉醒。%s%s"%[description(id),source]}
	return items

static func drop(seed_value: int, source: String, chance: float, night: bool) -> Dictionary:
	if chance<=0.0:return {}
	var roll := RandomNumberGenerator.new()
	roll.seed=seed_value^hash("elemental-core:"+source)
	if roll.randf()>=chance:return {}
	var pool: Array = ELEMENTS.keys() if night else DAY
	var element: String = pool[roll.randi_range(0,pool.size()-1)]
	return {"id":ELEMENTS[element].core,"qty":1,"rarity":CORE_RARITY}
