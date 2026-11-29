extends RefCounted

const Growth := preload("res://scripts/operator_progression.gd")
const ROSTER := {
	"breaker":"dam",
	"frost":"lab",
	"captain":"harbor",
	"satan":"hell",
	"michael":"heaven",
}
const WEAPON_REWARDS := {
	"breaker":"tidegate_anchor",
	"frost":"frostline_lance",
	"captain":"redtide_cutlass",
	"satan":"reaper_scythe",
	"michael":"angel_sword",
}
const WEAPON_REWARD_LEVEL := 50
const DIFFICULTIES := ["简单","普通","困难","极难"]
const RAIDS := ["normal","confidential","black","no_return"]
const DURATION := [420.0,480.0,540.0,660.0]
const HEALTH := [2000.0,3000.0,4000.0,6000.0]
const ATTACK_POOLS := [[0,1,2,6], [0,1,2,6,7], [0,1,2,3,4,6,7], [0,1,2,3,4,5,6,7,8,9]]
const TRIAL_THRESHOLDS := [[], [], [.50], [.75, .50, .25]]
const HIT_DAMAGE := [20.0,25.0,39.0,46.0]
const WARNING := [0.94,0.85,0.65,0.54]
const HIT_GRACE := 0.55
const FORM_CHANGE := 0.95
const HEAL_TIME := 2.0
const HEAL_AMOUNT := 60.0

static func accepts(boss_id: String,difficulty: int) -> bool:
	return ROSTER.has(boss_id) and difficulty>=0 and difficulty<DIFFICULTIES.size()

static func trial_thresholds(difficulty: int) -> Array:
	return TRIAL_THRESHOLDS[difficulty]

static func reward_count(difficulty: int) -> int:
	return 1 if difficulty==3 else difficulty+1

static func reward_item(boss_id: String,difficulty: int) -> String:
	if difficulty==3:return "awaken_stone"
	return str(Growth.MATERIALS.get(Growth.BOSS_OPERATORS.get(boss_id,""),""))

static func weapon_reward_item(boss_id: String,difficulty: int) -> String:
	return str(WEAPON_REWARDS.get(boss_id,"")) if difficulty==3 else ""

static func two_forms(boss_id: String, difficulty: int) -> bool:
	return difficulty==3 and boss_id in ["satan","michael"]
