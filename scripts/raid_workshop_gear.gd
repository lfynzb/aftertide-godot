extends RefCounted
## Fitted modifiers stay with each physical item. Wing exposure belongs to the encounter.
const DEFS := {
	"gate_vest":{"name":"闸工胸甲","family":"vest","description":"敌方击退距离减少 50 点。"},
	"isolation_vest":{"name":"隔离胸甲","family":"vest","description":"异常持续时间额外减少 0.55 秒，可降至零。"},
	"survey_scope":{"name":"巡检狙镜","family":"sniper","description":"狙击枪物理穿甲 +250 点。"},
	"winch_feed":{"name":"绞盘供弹器","family":"machinegun","description":"弹匣 +30 发。"},
	"furnace_choke":{"name":"退炉束口","family":"shotgun","description":"弹丸散布 −3 度。"},
	"phase_grip":{"name":"校相握把","family":"ar","description":"精度 +45 点。"},
}
const WING_PERIOD := 20.0
const WING_OPEN_TIME := 4.0
const WING_BREACH_TIME := 6.0
const WING_ARMOR_LOSS := 800.0
const WING_OFFSET := Vector2(33,-44)
const WING_RADIUS := 11.0

static func compatible(item: Dictionary,id: String) -> bool:
	if not DEFS.has(id):return false
	var model: Dictionary = GameCatalog.items().get(str(item.get("id","")),{})
	var family := str(DEFS[id].family)
	return model.get("slot","")==family if family=="vest" else model.get("gun_class","")==family

static func active(item: Dictionary) -> String:
	var id := str(item.get("workshop_mod",""))
	return id if not id.is_empty() and compatible(item,id) else ""

static func install(item: Dictionary,id: String) -> bool:
	if not compatible(item,id):return false
	item.workshop_mod=id
	return true

static func exposed(enemy: Dictionary) -> bool:
	return enemy.get("boss_variant","")=="michael" and int(enemy.get("boss_form",1))==2 and float(enemy.get("wing_open",0.0))>0.0 and not enemy.get("leashing",false) and float(enemy.get("boss_rebirth",0.0))<=0.0

static func wing_position(enemy: Dictionary) -> Vector2:
	return Vector2(enemy.pos)+Vector2(WING_OFFSET.x*float(enemy.get("wing_side",1)),WING_OFFSET.y)

static func advance_wing(enemy: Dictionary,delta: float) -> void:
	enemy.wing_open=maxf(0.0,float(enemy.get("wing_open",0.0))-delta)
	enemy.wing_breach=maxf(0.0,float(enemy.get("wing_breach",0.0))-delta)
	enemy.wing_wait=float(enemy.get("wing_wait",0.0))-delta
	if enemy.wing_wait<=0.0:
		enemy.wing_wait=WING_PERIOD
		enemy.wing_open=WING_OPEN_TIME
		enemy.wing_side=-int(enemy.get("wing_side",-1))

static func breach(enemy: Dictionary) -> bool:
	if not exposed(enemy):return false
	enemy.wing_open=0.0
	enemy.wing_breach=WING_BREACH_TIME
	return true
