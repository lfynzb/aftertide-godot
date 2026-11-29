extends Node2D
## Expedition operators. Simulation time only advances through the game's unpaused tick.
var game:Node
var visual_draw_usec:int=0
const FieldArt=preload("res://scripts/operator_field_art.gd")
const Progression=preload("res://scripts/operator_progression.gd")
const SMOKE_CLOUDS:int=22
var selected_id:String="medic"
var cooldown:float=0
var smoke_remaining:float=0
var smoke_center:Vector2=Vector2.ZERO
var smoke_follow_remaining := 0.0
var revealed_remaining:float=0
var invisibility_remaining:float=0
var decoy_remaining:float=0
var decoy_pos:Vector2=Vector2.ZERO
var decoy_facing:=Vector2.RIGHT
var decoy_health:float=0
var decoy_max_health:float=0
var decoy_flash:=0.0
var decoy_dissolve:=0.0
var decoy_blast_remaining := 0.0
var decoy_blast_center := Vector2.ZERO
var blink_remaining:float=0
var blink_guard_remaining:=0.0
var blink_guard_flash:=0.0
var blink_from:Vector2=Vector2.ZERO
var blink_to:Vector2=Vector2.ZERO
var blink_aiming := false
var blink_recall_aiming := false
var blink_charges := 1
var blink_sequence := 0
var blink_anchor_pos := Vector2.ZERO
var blink_anchor_remaining := 0.0
var decoy_swap_available := false
var challenge_skill_uses := CHALLENGE_SKILL_USES
var talents: Dictionary = {}
var awakenings: Dictionary = {}
var divine_remaining := 0.0
var divine_return_slot := "weapon"
var divine_muzzle_side := 1.0
var divine_echo_target := ""
var divine_echo_streak := 0
var guardian_remaining := 0.0
var guardian_shield := 0.0
var guardian_flash := 0.0
var guardian_pulse_remaining := 0.0
var guardian_pulse_center := Vector2.ZERO
var guardian_pulse_radius := 0.0
var recovery_burst_remaining := 0.0
var recovery_burst_center := Vector2.ZERO
const SMOKE_RADIUS:float=175
const SMOKE_DURATION:float=7
const REVEAL_DURATION:float=2.5
const BLINK_DISTANCE:float=230
const BLINK_TRACE_DURATION := 0.35
const BLINK_GUARD_DURATION := 1.0
const DECOY_DURATION := 8.0
const DECOY_BLAST_RADIUS := 150.0
const DECOY_BLAST_DURATION := 0.48
const DIVINE_WEAPON := {"id":"glock17","qty":1,"rarity":0,"operator_weapon":true}
const GUARDIAN_DURATION := 8.0
const GUARDIAN_PULSE_DURATION := 0.40
const CHALLENGE_SKILL_USES := 3
const CHALLENGE_DIVINE_DPS := [115.0,123.0,123.0,135.0]
const CHALLENGE_SHIELD_CAPACITY := [60.0,60.0,75.0,90.0]
const CHALLENGE_SHATTER_RADIUS := 80.0
const BLINK_ANCHOR_DURATION := 4.0
const RECOVERY_BURST_DURATION := .55
const DEFINITIONS={
	"medic":{"name":"医生","skill_name":"烽烟","cooldown_total":22.0,"description":"空格在脚下释放半径175的烟雾，持续7秒。烟内敌人失去视野；开枪显形2.5秒。烟雾不抵消已射出的子弹或范围伤害。"},
	"monkey":{"name":"猴哥","skill_name":"身外身","cooldown_total":28.0,"description":"空格留下持续8秒的分身吸引敌人，本体隐身5秒。任何交互立即结束隐身；隐身不抵挡已射出的子弹和范围伤害。冷却28秒。"},
	"weichong":{"name":"威虫","skill_name":"瞬身","cooldown_total":18.0,"description":"按住空格用鼠标瞄准，松开后向预览落点闪现，最远 230 距离。击杀恢复 1 次，墙体会阻挡，完全超重时不能使用。"},
	"dualgun":{"name":"双枪","skill_name":"神枪","cooldown_total":26.0,"description":"空格切换至双持神枪。每发 50 点基础伤害，5 秒内弹药无限，免装填，之后恢复原有武器。"},
	"xuanwu":{"name":"玄武","skill_name":"玄甲","cooldown_total":32.0,"description":"空格展开 8 秒、500 点的独立护盾。护盾容量固定，受到伤害时优先结算。"},
}

func _ready():z_index=7

func _process(_delta:float):
	visible=_active() and (smoke_remaining>0 or blink_aiming or blink_remaining>0 or blink_guard_remaining>0 or blink_anchor_remaining>0 or decoy_active() or invisibility_remaining>0 or decoy_dissolve>0 or decoy_blast_remaining>0 or guardian_remaining>0 or guardian_pulse_remaining>0 or recovery_burst_remaining>0)
	if visible:queue_redraw()

func _active()->bool:
	return is_instance_valid(game) and game.game_mode=="extraction" and game.in_raid and not game.tutorial_active()

func _challenge() -> bool:
	return is_instance_valid(game) and game.is_boss_challenge()

func info(id: String="")->Dictionary:
	if id.is_empty():id=selected_id
	var result: Dictionary = DEFINITIONS.get(id,DEFINITIONS.medic).duplicate()
	var learned := talent_level(id)
	for index in range(1,learned+1):
		result.description += "\n"+str(Progression.TREES[id].skills[index].description)
	result.id=id
	result.awakened=is_awakened(id)
	result.awakening_name=str(Progression.AWAKENINGS.get(id,{}).get("name","")) if result.awakened else ""
	if id!=selected_id:return result
	result.cooldown=cooldown;result.active_remaining=smoke_remaining if id=="medic" else invisibility_remaining if id=="monkey" else blink_guard_remaining
	if id=="dualgun":result.active_remaining=divine_remaining
	if id=="xuanwu":
		result.active_remaining=guardian_remaining
		result.shield=guardian_shield
		result.shield_capacity=guardian_shield_capacity()
	result.charges=blink_charges if id=="weichong" else int(cooldown<=0)
	result.max_charges=blink_charge_limit() if id=="weichong" else 1
	if _challenge():
		result.description=challenge_description(id)
		result.challenge_uses=challenge_skill_uses
		result.charges=mini(int(result.charges),challenge_skill_uses)
	result.can_recast=can_awakened_recast()
	result.recast_name={"medic":"回生","weichong":"回航","monkey":"换位","xuanwu":"反震"}.get(id,"") if result.can_recast else ""
	result.echo_streak=divine_echo_streak if id=="dualgun" and result.awakened and divine_weapon_active() else 0
	if result.can_recast:result.charges=maxi(1,int(result.charges))
	result.aiming=blink_aiming
	result.concealed=player_concealed();result.revealed_remaining=revealed_remaining
	if result.awakened:result.description+="\n觉醒 · "+result.awakening_name+"。"+awakening_runtime_description(id)
	return result

func awakening_runtime_description(id: String) -> String:
	match id:
		"medic":return ("觉醒烟雾每秒恢复 6 生命。" if not _challenge() and _learned()<2 else "")+"烟雾展开一秒后，在烟内再次按空格凝聚剩余治疗，最多恢复 %d 生命%s。"%[30 if _challenge() else 45,"并解除迟缓" if _challenge() else ""]
		"weichong":return "瞬身后四秒内，再次长按并松开空格可返回起点，获得 %.2f 秒免伤。"%(.25 if _challenge() else .60)
		"monkey":return "再次按空格可与 300 距离内的存活分身换位一次。"
		"dualgun":return "神枪连续三发命中同一敌人，第三发追加 40% 伤害，打空或换目标会中断。"
		"xuanwu":return "展开一秒后，再次按空格引爆剩余玄甲的 50%%，最多造成 %d 伤害%s。"%[40 if _challenge() else 450,"并清除附近普通弹" if _challenge() else "并击退附近敌人"]
	return ""

func challenge_description(id: String) -> String:
	var rank := talent_level(id)
	match id:
		"medic":
			return "烟雾内每秒恢复 %d 点生命，持续 7 秒。"%int(_challenge_heal_rate(rank))
		"weichong":
			var guard := _challenge_blink_guard(rank)
			return "长按空格瞄准，松手闪现。获得 %.2f 秒免伤。"%guard if guard>0.0 else "长按空格瞄准，松手闪现。"
		"monkey":
			return "分身可拦截 %d 颗普通弹。"%_challenge_decoy_capacity(rank)+("被击碎时爆炸，造成 160 点伤害。" if rank>=2 else "")
		"dualgun":
			return "双持神枪，持续 %d 秒，每秒伤害 %.0f，弹药无限。"%[5 if rank<2 else 10,CHALLENGE_DIVINE_DPS[rank]]
		"xuanwu":
			return "获得 %d 点玄甲，持续 8 秒。"%int(CHALLENGE_SHIELD_CAPACITY[rank])+("破盾清除附近普通弹。" if rank>=1 else "")
	return ""

func talent_catalog(id: String) -> Dictionary:
	return Progression.TREES.get(id,{})

func talent_level(id: String) -> int:
	return int(talents.get(id,{}).get("skill",0))

func talent_stats(id: String) -> Array:
	return talents.get(id,{}).get("stats",[]).duplicate()

func talent_material(id: String,kind: String="skill") -> String:
	return str((Progression.STAT_MATERIALS if kind=="stat" else Progression.MATERIALS).get(id,""))

func talent_currency(id: String,kind: String="skill") -> int:
	var material := talent_material(id,kind)
	return 0 if material.is_empty() else game.expedition.material_count(game.state,material)

func talent_cost(kind: String,index: int) -> int:
	return Progression.cost(kind,index)

func learn_talent(id: String,kind: String,index: int) -> String:
	if not Progression.TREES.has(id) or kind not in ["skill","stat"] or index<0 or index>3:
		return "没有这项天赋。"
	var level := talent_level(id)
	var stats := talent_stats(id)
	if (kind=="skill" and index<=level) or (kind=="stat" and index in stats):return "此天赋已解锁。"
	if kind=="skill" and index!=level+1:return "先解锁上一级技能。"
	var material := talent_material(id,kind)
	var materials := {}
	materials[material]=talent_cost(kind,index)
	if not game.expedition._pay(game.state,{"materials":materials}):return "突破材料不足。"
	if kind=="skill":level=index
	else:
		stats.append(index)
		stats.sort()
	talents[id]={"skill":level,"stats":stats}
	if id==selected_id:apply_talent_stats(true)
	return ""

func is_awakened(id: String) -> bool:
	return bool(awakenings.get(id,false)) and Progression.AWAKENINGS.has(id)

func awakening_preview(id: String) -> Dictionary:
	var definition: Dictionary=Progression.AWAKENINGS.get(id,{})
	var owned := is_awakened(id)
	var materials: Dictionary=Progression.awakening_cost(id)
	var costs: Array=[]
	var funded := true
	var ready := is_instance_valid(game) and is_instance_valid(game.state) and is_instance_valid(game.expedition)
	for material: String in materials:
		var count: int=game.expedition.material_count(game.state,material) if ready else 0
		var required: int=materials[material]
		var data: Dictionary=GameCatalog.items()[material]
		costs.append({"id":material,"name":data.name,"rarity":data.rarity,"required":required,"owned":count,"met":count>=required})
		funded=funded and count>=required
	var reason := ""
	if definition.is_empty():reason="此角色暂无觉醒。"
	elif owned:reason="此角色已觉醒。"
	elif not ready:reason="请先进入当前旅程。"
	elif not funded:reason="觉醒材料不足。"
	return {"id":id,"name":definition.get("name","角色觉醒"),"title":definition.get("name","角色觉醒"),"description":definition.get("description",""),"challenge_description":definition.get("challenge_description",""),"owned":owned,"available":reason.is_empty(),"requirements":"消耗 1 枚觉醒石永久解锁","costs":costs,"credits":0,"reason":reason}

func learn_awakening(id: String) -> String:
	var preview := awakening_preview(id)
	if not preview.available:return str(preview.reason)
	if not game.expedition._pay(game.state,{"materials":Progression.awakening_cost(id)}):return "觉醒材料不足。"
	awakenings[id]=true
	return ""

func apply_talent_stats(preserve_fraction: bool = false) -> void:
	var state: SurvivalState = game.state
	var health_ratio := state.health/state.max_health()
	var stamina_ratio := state.stamina/state.max_stamina()
	var bonuses: Dictionary = {}
	for index in talent_stats(selected_id):
		var node: Dictionary = Progression.TREES[selected_id].stats[index]
		bonuses[node.stat]=float(bonuses.get(node.stat,0.0))+float(node.gain)
	state.operator_bonuses=bonuses
	if preserve_fraction:
		state.health=clampf(health_ratio,0,1)*state.max_health()
		state.stamina=clampf(stamina_ratio,0,1)*state.max_stamina()

func _learned() -> int:
	return talent_level(selected_id)

func blink_charge_limit() -> int:
	return 2 if talent_level("weichong")>=2 else 1

func _guard_duration() -> float:
	var level := talent_level("weichong")
	if _challenge():return _challenge_blink_guard(level)
	return 2.0 if level>=3 else BLINK_GUARD_DURATION if level>=1 else 0.0

func _challenge_blink_guard(rank: int) -> float:
	return 0.65 if rank>=3 else 0.45 if rank>=1 else 0.0

func _challenge_heal_rate(rank: int) -> float:
	return 9.0 if rank>=2 else 6.0

func _smoke_heal_rate(rank: int) -> float:
	if _challenge():return _challenge_heal_rate(rank)
	return 10.0 if rank>=2 else 6.0 if is_awakened("medic") else 0.0

func _challenge_decoy_capacity(rank: int) -> int:
	return 2 if rank>=3 else 1

func smoke_radius() -> float:
	return SMOKE_RADIUS*(2.0 if talent_level("medic")>=3 else 1.0)

func divine_weapon_active() -> bool:
	return divine_remaining>0.0 and selected_id=="dualgun" and _active()

func divine_echo_damage(target: Dictionary,damage: float) -> float:
	if not divine_weapon_active() or not is_awakened(selected_id) or damage<=0.0:return damage
	var id := str(target.get("id",""))
	if id.is_empty():
		divine_echo_miss()
		return damage
	if id!=divine_echo_target:
		divine_echo_target=id
		divine_echo_streak=0
	divine_echo_streak+=1
	if divine_echo_streak<3:return damage
	divine_echo_streak=0
	game._effect("text",target.pos+Vector2(0,-64),Color("f0c184"),.55,"双枪回响")
	return damage*1.40

func divine_echo_miss() -> void:
	divine_echo_target=""
	divine_echo_streak=0

func divine_duration() -> float:
	return 10.0 if talent_level("dualgun")>=2 else 5.0

func divine_weapon_stats() -> Dictionary:
	var stats := GameCatalog.weapon_stats(DIVINE_WEAPON)
	var level := talent_level("dualgun")
	stats.damage=float(stats.damage)*2.0+(50.0 if level>=3 else 20.0 if level>=1 else 0.0)
	if _challenge():stats.damage=float(stats.cooldown)*CHALLENGE_DIVINE_DPS[level]
	stats.name="神枪"
	stats.crit_chance=0.0
	return stats

func guardian_shield_capacity() -> float:
	if _challenge():return CHALLENGE_SHIELD_CAPACITY[talent_level("xuanwu")]
	match talent_level("xuanwu"):
		3:return 2000.0
		2:return 1000.0
	return 500.0

func absorb_guardian_damage(damage: float) -> float:
	if guardian_shield<=0.0 or guardian_remaining<=0.0 or selected_id!="xuanwu" or not _active():return 0.0
	var absorbed := minf(guardian_shield,maxf(0.0,damage))
	if absorbed<=0.0:return 0.0
	guardian_shield-=absorbed
	guardian_flash=0.20
	if guardian_shield<=0.0:
		guardian_remaining=0.0
		if _learned()>=1:
			guardian_pulse_center=game.player_pos
			guardian_pulse_remaining=GUARDIAN_PULSE_DURATION
			guardian_pulse_radius=CHALLENGE_SHATTER_RADIUS if _challenge() else SMOKE_RADIUS
			game.operator_shield_knockback(guardian_pulse_center,guardian_pulse_radius)
	queue_redraw()
	return absorbed

func select(id:String)->bool:
	if not DEFINITIONS.has(id):return false
	selected_id=id
	reset_combat()
	if is_instance_valid(game) and game.get("operators")==self:apply_talent_stats(true)
	return true

func reset_combat():
	cooldown=0;smoke_remaining=0;revealed_remaining=0;blink_remaining=0
	smoke_follow_remaining=0;cancel_blink_aim();blink_charges=blink_charge_limit()
	blink_sequence=0;challenge_skill_uses=CHALLENGE_SKILL_USES
	blink_anchor_pos=Vector2.ZERO;blink_anchor_remaining=0.0;decoy_swap_available=false
	invisibility_remaining=0;decoy_remaining=0;decoy_health=0;decoy_max_health=0;decoy_flash=0;decoy_dissolve=0
	decoy_blast_remaining=0
	blink_guard_remaining=0;blink_guard_flash=0
	divine_remaining=0;divine_return_slot="weapon";divine_muzzle_side=1.0
	divine_echo_miss()
	guardian_remaining=0;guardian_shield=0;guardian_flash=0;guardian_pulse_remaining=0
	guardian_pulse_radius=0.0;recovery_burst_remaining=0.0
	queue_redraw()

func tick(delta:float):
	if not _active():return
	if selected_id=="weichong":_tick_blink_charges(delta)
	else:cooldown=maxf(0,cooldown-delta)
	if selected_id=="medic" and smoke_remaining>0:_tick_smoke(delta)
	revealed_remaining=maxf(0,revealed_remaining-delta);blink_remaining=maxf(0,blink_remaining-delta)
	blink_guard_remaining=maxf(0,blink_guard_remaining-delta);blink_guard_flash=maxf(0,blink_guard_flash-delta)
	blink_anchor_remaining=maxf(0,blink_anchor_remaining-delta)
	recovery_burst_remaining=maxf(0,recovery_burst_remaining-delta)
	decoy_flash=maxf(0,decoy_flash-delta);decoy_dissolve=maxf(0,decoy_dissolve-delta)
	decoy_blast_remaining=maxf(0,decoy_blast_remaining-delta)
	invisibility_remaining=maxf(0,invisibility_remaining-delta)
	if _learned()==0:decoy_remaining=maxf(0,decoy_remaining-delta)
	if divine_remaining>0.0:
		divine_remaining=maxf(0.0,divine_remaining-delta)
		if divine_remaining<=0.0:
			divine_echo_miss()
			game.state.select_weapon(divine_return_slot)
			_notify("神枪已收起，恢复原武器。")
	guardian_remaining=maxf(0.0,guardian_remaining-delta)
	if guardian_remaining<=0.0:guardian_shield=0.0
	guardian_flash=maxf(0.0,guardian_flash-delta)
	guardian_pulse_remaining=maxf(0.0,guardian_pulse_remaining-delta)
	if game.state.health<=0:
		invisibility_remaining=0;decoy_remaining=0;decoy_health=0;blink_guard_remaining=0;cancel_blink_aim()
		divine_remaining=0;guardian_remaining=0;guardian_shield=0
		blink_anchor_remaining=0.0;decoy_swap_available=false;divine_echo_miss()

func follow_player() -> void:
	if smoke_follow_remaining>0:smoke_center=game.player_pos

func _tick_smoke(delta: float) -> void:
	follow_player()
	smoke_follow_remaining=maxf(0,smoke_follow_remaining-delta)
	var rank := _learned()
	var heal := _smoke_heal_rate(rank)
	if heal>0.0 and game.state.health>0 and game.player_pos.distance_squared_to(smoke_center)<=pow(smoke_radius(),2):
		game.state.health=minf(game.state.max_health(),game.state.health+heal*minf(delta,smoke_remaining))
	smoke_remaining=maxf(0,smoke_remaining-delta)

func _tick_blink_charges(delta: float) -> void:
	var limit := blink_charge_limit()
	if blink_charges>=limit:
		cooldown=0
		return
	cooldown-=delta
	while cooldown<=0 and blink_charges<limit:
		blink_charges+=1
		if blink_charges<limit:cooldown+=float(DEFINITIONS.weichong.cooldown_total)
		else:cooldown=0

func begin_blink_aim() -> bool:
	if not _active() or selected_id!="weichong" or game.state.health<=0 or game.focus_paused or game.hud.is_panel_open():return false
	if can_awakened_recast():
		blink_aiming=true
		blink_recall_aiming=true
		return true
	if _challenge() and challenge_skill_uses<=0:
		_notify("本场技能次数已用完。")
		return false
	if blink_charges<=0:
		_notify("瞬身正在充能，剩余 %.1f 秒。"%cooldown)
		return false
	if game.state.move_speed()<=0:
		_notify("完全超重时无法闪现。")
		return false
	blink_aiming=true
	blink_recall_aiming=false
	return true

func cancel_blink_aim() -> void:
	blink_aiming=false
	blink_recall_aiming=false

func release_blink_aim(direction: Vector2) -> bool:
	if not blink_aiming:return false
	var expired_recall := blink_recall_aiming and blink_anchor_remaining<=0.0
	cancel_blink_aim()
	if expired_recall:
		_notify("回航锚点已消失。")
		return false
	return activate(direction)

func _blink_destination(direction: Vector2) -> Vector2:
	if direction.length_squared()<0.01:direction=game.player_facing
	if direction.length_squared()<0.01:direction=Vector2.RIGHT
	return game._move(game.player_pos,direction.normalized()*BLINK_DISTANCE,12)

func activate(direction:Vector2=Vector2.ZERO)->bool:
	var network=game.get("coop")
	var network_host:bool=is_instance_valid(network) and network.host_raid()
	if not _active() or game.state.health<=0 or (not network_host and (game.paused or game.focus_paused or game.hud.is_panel_open())):return false
	if can_awakened_recast():
		var activated := _activate_awakened_recast()
		if activated:
			queue_redraw()
			if not network_host:game.save_game(false)
		return activated
	var challenge := _challenge()
	if challenge and challenge_skill_uses<=0:
		_notify("本场技能次数已用完。")
		return false
	if (selected_id=="weichong" and blink_charges<=0) or (selected_id!="weichong" and cooldown>0):
		_notify("技能尚在冷却：%.1f 秒。"%cooldown);return false
	var learned := _learned()
	if selected_id=="medic":
		smoke_center=game.player_pos;smoke_remaining=SMOKE_DURATION;revealed_remaining=0
		smoke_follow_remaining=2.0 if learned>=1 else 0.0
		cooldown=float(DEFINITIONS.medic.cooldown_total)
		_notify("烽烟已展开 · 每秒恢复 %d 生命。"%int(_challenge_heal_rate(learned)) if challenge else "烽烟已展开。烟内隐蔽，开枪会显形；已发射的攻击仍需躲避。")
	elif selected_id=="monkey":
		decoy_pos=game.player_pos;decoy_facing=game.player_facing;decoy_remaining=DECOY_DURATION;invisibility_remaining=5.0
		decoy_flash=0;decoy_dissolve=0
		decoy_max_health=float(_challenge_decoy_capacity(learned)) if challenge else game.state.max_health()*1.2*(2.0 if learned>=3 else 1.0)
		decoy_health=decoy_max_health
		decoy_swap_available=is_awakened(selected_id)
		cooldown=28.0
		_notify("身外身 · 可拦截 %d 颗普通弹。"%int(decoy_max_health) if challenge else "身外身：分身吸引敌人，本体隐身5秒；交互立即显形。")
	elif selected_id=="dualgun":
		divine_return_slot=game.state.active_weapon_slot
		divine_remaining=divine_duration()
		divine_muzzle_side=1.0
		divine_echo_miss()
		game.reload_timer=0.0
		game.reload_uid=""
		game.cooldown=0.0
		game.cancel_medicine()
		cooldown=float(DEFINITIONS.dualgun.cooldown_total)
		_notify("神枪已唤出 · %.0f 秒无限弹药。"%divine_remaining)
	elif selected_id=="xuanwu":
		guardian_shield=guardian_shield_capacity()
		guardian_remaining=GUARDIAN_DURATION
		cooldown=float(DEFINITIONS.xuanwu.cooldown_total)
		_notify("玄甲展开 · %d 点护盾。"%int(guardian_shield))
	else:
		if game.state.move_speed()<=0:_notify("完全超重时无法闪现，请先减轻负重。");return false
		var start:Vector2=game.player_pos;var end:Vector2=_blink_destination(direction)
		if start.distance_to(end)<20:_notify("前方被阻挡，未消耗技能冷却。");return false
		cancel_blink_aim()
		blink_from=start;blink_to=end;blink_remaining=BLINK_TRACE_DURATION
		if is_awakened(selected_id):
			blink_anchor_pos=start
			blink_anchor_remaining=BLINK_ANCHOR_DURATION
		blink_guard_remaining=maxf(blink_guard_remaining,_guard_duration());blink_guard_flash=0
		game.player_pos=end
		if not challenge:game.world.set_player_position(end)
		game._update_interaction()
		blink_sequence+=1
		blink_charges-=1
		if cooldown<=0:cooldown=float(DEFINITIONS.weichong.cooldown_total)
		_notify("瞬身 · 剩余 %d / %d 次。"%[blink_charges,blink_charge_limit()])
	if challenge:challenge_skill_uses-=1
	queue_redraw()
	if not network_host:game.save_game(false)
	return true

func can_awakened_recast() -> bool:
	if not _active() or not is_awakened(selected_id):return false
	match selected_id:
		"medic":return smoke_remaining>0.0 and smoke_remaining<=SMOKE_DURATION-1.0 and game.player_pos.distance_squared_to(smoke_center)<=pow(smoke_radius(),2)
		"weichong":return blink_anchor_remaining>0.0
		"monkey":return decoy_swap_available and decoy_active()
		"xuanwu":return guardian_shield>0.0 and guardian_remaining>0.0 and guardian_remaining<=GUARDIAN_DURATION-1.0
	return false

func _activate_awakened_recast() -> bool:
	match selected_id:
		"medic":
			var heal_rate := _smoke_heal_rate(_learned())
			var potential := minf(30.0 if _challenge() else 45.0,smoke_remaining*heal_rate)
			var amount := minf(potential,maxf(0.0,game.state.max_health()-game.state.health))
			game.state.health=minf(game.state.max_health(),game.state.health+amount)
			recovery_burst_center=smoke_center
			recovery_burst_remaining=RECOVERY_BURST_DURATION
			smoke_remaining=0.0;smoke_follow_remaining=0.0;revealed_remaining=0.0
			if _challenge():game.boss_challenge_run.slow_remaining=0.0
			_notify("回生烽烟 · 恢复 %.0f 生命。"%amount)
		"weichong":
			if not _valid_awakened_destination(blink_anchor_pos):return false
			var origin: Vector2=game.player_pos
			var destination := blink_anchor_pos
			blink_anchor_remaining=0.0
			_set_awakened_position(destination,origin)
			blink_guard_remaining=maxf(blink_guard_remaining,.25 if _challenge() else .60)
			_notify("相位回航")
		"monkey":
			if game.player_pos.distance_squared_to(decoy_pos)>300.0*300.0:
				_notify("分身超出 300 距离。")
				return false
			if not _valid_awakened_destination(decoy_pos):return false
			var origin: Vector2=game.player_pos
			var destination := decoy_pos
			decoy_pos=origin
			decoy_facing=game.player_facing
			decoy_swap_available=false
			invisibility_remaining=0.0
			_set_awakened_position(destination,origin)
			_notify("斗转身外")
		"xuanwu":
			var damage := minf(40.0 if _challenge() else 450.0,guardian_shield*.50)
			guardian_pulse_radius=100.0 if _challenge() else SMOKE_RADIUS
			guardian_pulse_center=game.player_pos
			guardian_pulse_remaining=GUARDIAN_PULSE_DURATION
			guardian_remaining=0.0;guardian_shield=0.0
			game.operator_awaken_guardian_pulse(guardian_pulse_center,guardian_pulse_radius,damage)
			_notify("玄甲反震")
	return true

func _valid_awakened_destination(destination: Vector2) -> bool:
	if _challenge():
		var battle=game.boss_challenge_run
		if not battle.target.is_empty() and Vector2(battle.target.pos).distance_squared_to(destination)<pow(battle.BOSS_BODY_RADIUS,2):
			_notify("落点被首领阻挡。")
			return false
	if destination.is_finite() and game._combat_walkable(destination,12.0) and game._line_clear(game.player_pos,destination):return true
	_notify("落点被阻挡。")
	return false

func _set_awakened_position(destination: Vector2,origin: Vector2) -> void:
	game.player_pos=destination
	blink_from=origin;blink_to=destination;blink_remaining=BLINK_TRACE_DURATION
	blink_sequence+=1
	if not _challenge():game.world.set_player_position(destination)
	game._update_interaction()

func _notify(message:String):
	var network=game.get("coop")
	if is_instance_valid(network) and network.host_raid() and network.bound_peer_id!=network.local_peer_id:
		network.broadcast_event({"type":"notice","peer_id":network.bound_peer_id,"message":message})
	else:game.hud.notify(message)

func decoy_active()->bool:
	return _active() and selected_id=="monkey" and decoy_remaining>0 and decoy_health>0

func challenge_decoy_blocks() -> int:
	return int(decoy_health) if _challenge() and decoy_active() else 0

func absorb_challenge_decoy_hit() -> bool:
	if challenge_decoy_blocks()<=0:return false
	damage_decoy(1.0)
	return true

func damage_decoy(amount:float):
	if not decoy_active():return
	decoy_health=maxf(0,decoy_health-maxf(0,amount))
	decoy_flash=0.13
	if decoy_health<=0:
		decoy_remaining=0;decoy_dissolve=0.42
		decoy_swap_available=false
		if _learned()>=2:
			decoy_blast_center=decoy_pos
			decoy_blast_remaining=DECOY_BLAST_DURATION
			game.operator_decoy_explosion(decoy_pos,DECOY_BLAST_RADIUS)
	queue_redraw()

func blink_protected() -> bool:
	return selected_id=="weichong" and blink_guard_remaining>0.0 and _active()

func absorb_blink_hit() -> bool:
	if not blink_protected():
		return false
	blink_guard_flash=0.15
	return true

func on_interaction():
	if selected_id=="monkey" and invisibility_remaining>0:
		invisibility_remaining=0;queue_redraw()

func player_concealed()->bool:
	if _active() and selected_id=="monkey":return invisibility_remaining>0
	return _active() and selected_id=="medic" and smoke_remaining>0 and revealed_remaining<=0 and not _challenge() and game.player_pos.distance_squared_to(smoke_center)<=pow(smoke_radius(),2)

func blocks_sight(from:Vector2,to:Vector2)->bool:
	if selected_id!="medic" or not player_concealed():return false
	var segment:Vector2=to-from
	var ratio:float=clampf((smoke_center-from).dot(segment)/maxf(0.00001,segment.length_squared()),0,1)
	return from.lerp(to,ratio).distance_squared_to(smoke_center)<=pow(smoke_radius(),2)

func reveal_by_shot():
	on_interaction()
	if not _active() or selected_id!="medic" or smoke_remaining<=0 or _challenge():return
	revealed_remaining=REVEAL_DURATION

func on_kill():
	if not _active() or selected_id!="weichong" or _challenge():return
	var limit := blink_charge_limit()
	if blink_charges>=limit:
		cooldown=0.0
		return
	blink_charges+=1
	cooldown=float(DEFINITIONS.weichong.cooldown_total) if blink_charges<limit else 0.0
	_notify("击杀恢复 · 瞬身 %d / %d 次。"%[blink_charges,limit])

func serialize()->Dictionary:
	return {"id":selected_id,"talents":talents.duplicate(true),"awakenings":awakenings.duplicate(),"cooldown":cooldown,"invisibility_remaining":invisibility_remaining,"decoy_remaining":decoy_remaining,"decoy_pos":[decoy_pos.x,decoy_pos.y],"decoy_facing":[decoy_facing.x,decoy_facing.y],"decoy_health":decoy_health,"decoy_max_health":decoy_max_health,"smoke_remaining":smoke_remaining,"smoke_follow_remaining":smoke_follow_remaining,"smoke_center":[smoke_center.x,smoke_center.y],"revealed_remaining":revealed_remaining,"blink_remaining":blink_remaining,"blink_charges":blink_charges,"blink_guard_remaining":blink_guard_remaining,"blink_from":[blink_from.x,blink_from.y],"blink_to":[blink_to.x,blink_to.y],
		"divine_remaining":divine_remaining,"divine_return_slot":divine_return_slot,"guardian_remaining":guardian_remaining,"guardian_shield":guardian_shield,
		"blink_anchor_pos":[blink_anchor_pos.x,blink_anchor_pos.y],"blink_anchor_remaining":blink_anchor_remaining,"decoy_swap_available":decoy_swap_available,"divine_echo_target":divine_echo_target,"divine_echo_streak":divine_echo_streak}

func deserialize(data:Dictionary):
	talents.clear()
	var raw_talents = data.get("talents",{})
	if raw_talents is Dictionary:
		for id in Progression.TREES:
			var entry = raw_talents.get(id)
			if not entry is Dictionary:continue
			var skill = entry.get("skill",0)
			var raw_stats = entry.get("stats",[])
			var stats: Array[int] = []
			if raw_stats is Array:
				for index in raw_stats:
					if (index is int or index is float) and float(index)==floorf(float(index)) and int(index) in range(4) and int(index) not in stats:
						stats.append(int(index))
			talents[id]={"skill":clampi(int(skill),0,3) if skill is int or skill is float else 0,"stats":stats}
	awakenings.clear()
	var raw_awakenings=data.get("awakenings",{})
	if raw_awakenings is Dictionary:
		for id in Progression.AWAKENINGS:
			var saved=raw_awakenings.get(id,false)
			if saved is bool and saved:awakenings[id]=true
	selected_id=str(data.get("id","medic"))
	if not DEFINITIONS.has(selected_id):selected_id="medic"
	reset_combat()
	cooldown=clampf(float(data.get("cooldown",0)),0,float(DEFINITIONS[selected_id].cooldown_total))
	smoke_remaining=clampf(float(data.get("smoke_remaining",0)),0,SMOKE_DURATION)
	smoke_follow_remaining=clampf(float(data.get("smoke_follow_remaining",0)),0,minf(2.0,smoke_remaining)) if selected_id=="medic" and _learned()>=1 else 0.0
	revealed_remaining=clampf(float(data.get("revealed_remaining",0)),0,REVEAL_DURATION)
	blink_remaining=clampf(float(data.get("blink_remaining",0)),0,BLINK_TRACE_DURATION) if selected_id=="weichong" else 0.0
	var saved_guard_limit := maxf(_guard_duration(),.25 if _challenge() else .60) if is_awakened("weichong") else _guard_duration()
	blink_guard_remaining=_saved_effect_value(data,"blink_guard_remaining",saved_guard_limit) if selected_id=="weichong" else 0.0
	if selected_id=="weichong":
		var max_charges := blink_charge_limit()
		blink_charges=clampi(int(data.get("blink_charges",0 if cooldown>0 else max_charges)),0,max_charges)
		cooldown=0.0 if blink_charges>=max_charges else cooldown
	blink_from=preload("res://scripts/net/coop_combat.gd").vector(data.get("blink_from",[]))
	blink_to=preload("res://scripts/net/coop_combat.gd").vector(data.get("blink_to",[]))
	var point=data.get("smoke_center",[0,0])
	smoke_center=Vector2(float(point[0]),float(point[1])) if point is Array and point.size()==2 else Vector2.ZERO
	if selected_id!="medic":smoke_remaining=0;revealed_remaining=0
	invisibility_remaining=clampf(float(data.get("invisibility_remaining",0)),0,5) if selected_id=="monkey" else 0
	decoy_remaining=clampf(float(data.get("decoy_remaining",0)),0,DECOY_DURATION) if selected_id=="monkey" else 0
	decoy_max_health=clampf(float(data.get("decoy_max_health",0)),0,600.0*2.4)
	decoy_health=clampf(float(data.get("decoy_health",0)),0,decoy_max_health)
	var decoy_point=data.get("decoy_pos",[0,0])
	decoy_pos=Vector2(float(decoy_point[0]),float(decoy_point[1])) if decoy_point is Array and decoy_point.size()==2 else Vector2.ZERO
	decoy_facing=preload("res://scripts/net/coop_combat.gd").vector(data.get("decoy_facing",[]),Vector2.RIGHT)
	if not decoy_pos.is_finite():decoy_pos=Vector2.ZERO;decoy_remaining=0
	if selected_id!="monkey":decoy_health=0;decoy_remaining=0
	if selected_id=="dualgun":
		divine_remaining=_saved_effect_value(data,"divine_remaining",divine_duration())
		divine_return_slot="secondary" if data.get("divine_return_slot")=="secondary" else "weapon"
	if selected_id=="xuanwu":
		guardian_remaining=_saved_effect_value(data,"guardian_remaining",GUARDIAN_DURATION)
		guardian_shield=_saved_effect_value(data,"guardian_shield",guardian_shield_capacity()) if guardian_remaining>0.0 else 0.0
		if guardian_shield<=0.0:guardian_remaining=0.0
	if is_awakened(selected_id):
		if selected_id=="weichong":
			var saved_anchor=preload("res://scripts/net/coop_combat.gd").vector(data.get("blink_anchor_pos",[]),Vector2.INF)
			if saved_anchor.is_finite():
				blink_anchor_pos=saved_anchor
				blink_anchor_remaining=_saved_effect_value(data,"blink_anchor_remaining",4.0)
		if selected_id=="monkey":
			var saved_swap=data.get("decoy_swap_available",false)
			decoy_swap_available=saved_swap is bool and saved_swap and decoy_remaining>0.0 and decoy_health>0.0
		if selected_id=="dualgun" and divine_remaining>0.0:
			var saved_target=data.get("divine_echo_target","")
			if saved_target is String:divine_echo_target=saved_target.substr(0,128)
			divine_echo_streak=int(_saved_effect_value(data,"divine_echo_streak",2.0)) if not divine_echo_target.is_empty() else 0

func _saved_effect_value(data: Dictionary,key: String,maximum: float) -> float:
	var value = data.get(key,0.0)
	if (value is int or value is float) and is_finite(float(value)):return clampf(float(value),0.0,maximum)
	return 0.0

func _draw():
	if not _active():return
	var began:int=Time.get_ticks_usec()
	if smoke_remaining>0:_draw_smoke()
	if decoy_active():_draw_decoy()
	if decoy_dissolve>0:_draw_decoy_dissolve()
	if decoy_blast_remaining>0:_draw_decoy_blast()
	if selected_id=="monkey" and invisibility_remaining>0:
		draw_arc(game.player_pos,24,0,TAU,24,Color("e9c574",0.7),2)
		var font:Font=game.hud.canvas.get_theme_font("font","Label")
		draw_string(font,game.player_pos+Vector2(-36,45),"隐身 %.1f 秒"%invisibility_remaining,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f6df9b"))
	if blink_remaining>0:_draw_blink_trace()
	if blink_anchor_remaining>0:_draw_blink_anchor()
	if blink_aiming:_draw_blink_aim()
	if blink_guard_remaining>0:_draw_blink_guard()
	if guardian_remaining>0.0:_draw_guardian()
	if guardian_pulse_remaining>0.0:_draw_guardian_pulse()
	if recovery_burst_remaining>0.0:_draw_recovery_burst()
	visual_draw_usec=Time.get_ticks_usec()-began

func _draw_blink_trace() -> void:
	var alpha := blink_remaining/BLINK_TRACE_DURATION
	var forward := blink_from.direction_to(blink_to)
	var cross := forward.orthogonal()
	draw_line(blink_from,blink_to,Color("527cae",alpha*0.35),16.0,true)
	draw_line(blink_from,blink_to,Color("a3dffa",alpha*0.72),2.0,true)
	for i in range(7):
		var point := blink_from.lerp(blink_to,float(i)/7.0)+cross*(5.0 if i%2==0 else -5.0)
		draw_line(point-forward*14.0,point+forward*5.0,Color("e1f7ff",alpha*(0.20+float(i)*0.08)),2.2,true)
	draw_arc(blink_from,24.0-alpha*9.0,0,TAU,26,Color("99c0f0",alpha*0.5),2.0,true)

func _draw_blink_aim() -> void:
	var start: Vector2 = game.player_pos
	var direction := get_global_mouse_position()-start
	var recall := blink_recall_aiming
	var final := blink_anchor_pos if recall else _blink_destination(direction)
	var valid: bool = blink_anchor_remaining>0.0 and game._combat_walkable(final,12.0) and game._line_clear(start,final) if recall else start.distance_to(final)>=20.0
	if recall and _challenge() and not game.boss_challenge_run.target.is_empty():
		valid=valid and Vector2(game.boss_challenge_run.target.pos).distance_squared_to(final)>=pow(game.boss_challenge_run.BOSS_BODY_RADIUS,2)
	var accent := Color("a3dffa") if valid else Color("d68672")
	if valid:
		var forward := start.direction_to(final)
		for step in range(10):
			var point := start.lerp(final,(step+1)/11.0)
			draw_line(point-forward*4,point+forward*4,Color(accent,0.8),2,true)
	draw_circle(final,18,Color(accent,0.13))
	draw_arc(final,18,0,TAU,32,Color(accent,0.9),2.0,true)
	draw_arc(final,26,-0.4,0.4,8,Color(accent,0.8),2.0,true)
	draw_arc(final,26,PI-0.4,PI+0.4,8,Color(accent,0.8),2.0,true)

func _draw_blink_anchor() -> void:
	var alpha := minf(1.0,blink_anchor_remaining/.6)
	var position := blink_anchor_pos
	draw_circle(position,15.0,Color("63acd4",alpha*.12))
	draw_arc(position,18.0,-PI*.5,-PI*.5+TAU*blink_anchor_remaining/BLINK_ANCHOR_DURATION,30,Color("9edbfa",alpha*.85),2.0,true)
	draw_colored_polygon(PackedVector2Array([position+Vector2(0,-7),position+Vector2(5,0),position+Vector2(0,7),position+Vector2(-5,0)]),Color("b0edff",alpha*.8))
	draw_line(position-Vector2(26,0),position-Vector2(21,0),Color("80bbda",alpha*.7),1.5,true)
	draw_line(position+Vector2(26,0),position+Vector2(21,0),Color("80bbda",alpha*.7),1.5,true)
	var font: Font=game.hud.canvas.get_theme_font("font","Label")
	draw_string(font,position+Vector2(-29,35),"回航 %.1f"%blink_anchor_remaining,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c4e7f4",alpha))

func _draw_blink_guard() -> void:
	var at: Vector2 = game.player_pos
	var duration := maxf(_guard_duration(),.25 if _challenge() else .60) if is_awakened(selected_id) else _guard_duration()
	var amount := clampf(blink_guard_remaining/maxf(duration,0.01),0.0,1.0)
	var hit := blink_guard_flash/0.15
	var pulse := minf(1.0,amount*5.0+0.36)
	draw_circle(at,26.0,Color("387aaf",pulse*0.14+hit*0.12))
	draw_arc(at,27.0,0,TAU,36,Color("376486",0.8),3.5,true)
	draw_arc(at,27.0,-PI/2.0,-PI/2.0+TAU*amount,36,Color("c4f1ff",pulse),2.8,true)
	for i in range(6):
		var angle: float = game.clock*1.7+i*TAU/6.0
		var center: Vector2 = at+Vector2.from_angle(angle)*(34.0+hit*5.0)
		draw_colored_polygon(PackedVector2Array([center+Vector2(0,-3),center+Vector2(3,0),center+Vector2(0,3),center+Vector2(-3,0)]),Color("93d5ff",pulse*0.75))
	if hit>0.0:draw_arc(at,45.0-hit*9.0,0,TAU,32,Color("e6faff",hit*0.82),3.0,true)
	var font: Font = game.hud.canvas.get_theme_font("font","Label")
	var label := "免伤 %.1f 秒"%maxf(0.1,blink_guard_remaining)
	var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	draw_rect(Rect2(at+Vector2(-width*0.5-5,31),Vector2(width+10,20)),Color("152d41",0.90))
	draw_string(font,at+Vector2(-width*0.5,46),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c1edff"))

func _draw_guardian() -> void:
	var at: Vector2 = game.player_pos+Vector2(0,-12)
	var hit := guardian_flash/0.20
	var radius := 29.0+3.0*hit
	var accent := Color("b8ebbf")
	var fraction := guardian_shield/guardian_shield_capacity()
	draw_circle(at,radius,Color("699e7e",0.14+0.18*hit))
	draw_arc(at,radius,0,TAU,28,Color("578775",0.65),3.0,true)
	draw_arc(at,radius,-PI/2.0,-PI/2.0+TAU*fraction,28,Color(accent,0.93),2.6,true)
	for side in range(6):
		var a: float = game.clock*0.42+float(side)*TAU/6.0
		var outer := at+Vector2.from_angle(a)*(radius+6.0)
		draw_circle(outer,1.6,Color("d5ecc1",0.76))
	var font: Font = game.hud.canvas.get_theme_font("font","Label")
	var label := "玄甲 %d"%int(guardian_shield)
	var w := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	draw_rect(Rect2(at+Vector2(-w*.5-5,-47),Vector2(w+10,20)),Color("182d29",.9))
	draw_string(font,at+Vector2(-w*.5,-32),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,accent)

func _draw_guardian_pulse() -> void:
	var alpha := guardian_pulse_remaining/GUARDIAN_PULSE_DURATION
	var target_radius := guardian_pulse_radius
	var radius := lerpf(30.0,target_radius,1.0-alpha*alpha)
	draw_circle(guardian_pulse_center,radius,Color("abcf93",alpha*.10))
	draw_arc(guardian_pulse_center,radius,0,TAU,48,Color("a8dcac",alpha*.85),3.0,true)
	for index in range(12):
		var direction := Vector2.from_angle(float(index)*TAU/12.0)
		draw_line(guardian_pulse_center+direction*(radius-14.0),guardian_pulse_center+direction*(radius+4.0),Color("e1edae",alpha*.8),2.0,true)

func _draw_recovery_burst() -> void:
	var alpha := recovery_burst_remaining/RECOVERY_BURST_DURATION
	var radius := lerpf(smoke_radius()*.75,22.0,1.0-alpha*alpha)
	draw_circle(recovery_burst_center,radius,Color("9fdfbd",alpha*.11))
	draw_arc(recovery_burst_center,radius,0,TAU,48,Color("c2f5cd",alpha*.9),3.0,true)
	for index in range(8):
		var point := recovery_burst_center+Vector2.from_angle(float(index)*TAU/8.0)*radius
		draw_line(point-Vector2(3.0,0.0),point+Vector2(3.0,0.0),Color("d8f5c8",alpha*.8),1.5,true)
		draw_line(point-Vector2(0.0,3.0),point+Vector2(0.0,3.0),Color("d8f5c8",alpha*.8),1.5,true)

func _draw_smoke():
	var smoke_size := smoke_radius()
	var rank := _learned()
	var challenge := _challenge()
	var heal := _smoke_heal_rate(rank)
	var healing := heal>0.0
	var age:float=SMOKE_DURATION-smoke_remaining
	var alpha:float=minf(1,smoke_remaining/1.2)*(.45+.55*minf(1,age/.25))
	var haze := alpha*(.42 if challenge else 1.0)
	var t:float=game.clock
	var revealed:bool=revealed_remaining>0
	var accent:=Color("e9ad85") if revealed else Color("a5dfb7") if healing else Color("a8dbd8")
	var within:bool=game.player_pos.distance_squared_to(smoke_center)<=smoke_size*smoke_size
	if age<0.55:
		var spread := clampf(age/0.55,0.0,1.0)
		draw_arc(smoke_center,lerpf(28.0,smoke_size,spread),0,TAU,48,Color("c0e0d8",(1.0-spread)*0.65),2.6,true)
	# Broad shadow and overlapping billows give the smoke a solid volume, not a faint skill circle.
	draw_circle(smoke_center+Vector2(5,9),smoke_size,Color("223641",haze*.18))
	draw_circle(smoke_center,smoke_size*.96,Color("759e91" if healing else "738d9a",haze*.26))
	draw_circle(smoke_center+Vector2(-9,-7),smoke_size*.77,Color("b3c4ca",haze*.16))
	for i in range(SMOKE_CLOUDS):
		var phase:float=i*2.399963+t*(.10+.025*(i%3))
		var distance:float=sqrt(float(i+.5)/SMOKE_CLOUDS)*(smoke_size-48)
		var center:Vector2=smoke_center+Vector2.from_angle(phase)*distance+Vector2(sin(t*.8+i)*4,cos(t*.6+i)*4)
		var radius:float=(34+(i%4)*4+sin(t*1.1+i*.8)*3)*(smoke_size/SMOKE_RADIUS)
		var visibility:float=clampf(center.distance_to(game.player_pos)/maxf(radius*1.4,1),.28,1) if within else 1.0
		var cloud:=PackedVector2Array()
		for vertex in range(14):
			var angle:float=vertex*TAU/14
			var edge:float=radius*(1.0+.08*sin(angle*3+t*.65+i))
			cloud.append((center+Vector2.from_angle(angle)*edge).snapped(Vector2.ONE*2))
		draw_colored_polygon(cloud,Color("91a9b5" if i%2==0 else "bacbd0",haze*(.21 if i%2==0 else .16)*visibility))
		draw_arc(center+Vector2(-3,-5),radius*.79,PI*1.08+t*.035,PI*1.72+t*.035,10,Color("d2dfe0",haze*.14*visibility),2)
	# The broken rim marks the exact gameplay radius even while the billows rotate inside it.
	for i in range(12):
		var angle:float=i*TAU/12+t*.035
		draw_arc(smoke_center,smoke_size,angle,angle+.32,10,Color(accent,alpha*.60),2)
	var font:Font=game.hud.canvas.get_theme_font("font","Label")
	var label:String=("%s %.1fs"%["治疗烟雾" if healing else "烽烟",smoke_remaining])
	var label_at:Vector2=smoke_center+Vector2(-48,-smoke_size-18)
	draw_rect(Rect2(label_at+Vector2(-7,-17),Vector2(118,24)),Color("152b34",alpha*.82))
	draw_string(font,label_at,label,HORIZONTAL_ALIGNMENT_LEFT,110,15,Color("dce9e7",alpha))
	if within:
		# Local locator remains above the smoke while world characters stay partially occluded.
		var p:Vector2=game.player_pos
		draw_arc(p,25,0,TAU,28,Color("193840",alpha*.80),5)
		draw_arc(p,25,0,TAU,28,Color(accent,alpha*.85),1.5)
		var facing:Vector2=game.player_facing.normalized()
		draw_colored_polygon(PackedVector2Array([p+facing*34,p+facing*26+facing.orthogonal()*4,p+facing*26-facing.orthogonal()*4]),Color(accent,alpha))
		draw_arc(p+Vector2(0,-24),8,PI,TAU,10,Color("dce9e7",alpha*.75),1.5)
		var status:String="开火显形 %.1fs"%revealed_remaining if revealed else "恢复中  +%d / 秒"%int(heal) if healing else "烟幕掩护"
		var size:Vector2=font.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
		draw_rect(Rect2(p+Vector2(-size.x*.5-5,33),Vector2(size.x+10,20)),Color("152b34",alpha*.82))
		draw_string(font,p+Vector2(-size.x*.5,47),status,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(accent,alpha))

func _draw_decoy():
	var p:Vector2=decoy_pos
	var persistent := _learned()>=1
	var fade:float=1.0 if persistent else minf(1.0,decoy_remaining*1.8)
	var rim:float=30.0+sin(game.clock*5.0)*2.5
	draw_circle(p,25.0,Color("bc6d34",fade*0.14),true,-1.0,true)
	draw_arc(p,rim,0,TAU,28,Color("a96d43",fade*.65),3,true)
	var ring_fraction:=decoy_health/maxf(1.0,decoy_max_health) if persistent else decoy_remaining/DECOY_DURATION
	draw_arc(p,rim,-PI/2,-PI/2+TAU*ring_fraction,32,Color("f5d47b",fade*.85),1.8,true)
	for i in range(8):
		var angle:float=game.clock*0.72+i*TAU/8.0
		var offset:=Vector2.from_angle(angle)*(rim+5.0)
		draw_line(p+offset,p+offset.normalized()*(rim+8.0),Color("be9160",fade*0.68),1.0,true)
	FieldArt.paint_monkey_echo(self,p,decoy_facing,fade)
	if decoy_flash>0.0:
		draw_arc(p,rim+8.0*(1.0-decoy_flash/0.13),0,TAU,26,Color("ffcb8c",decoy_flash/0.13),2.6,true)
	draw_rect(Rect2(p+Vector2(-23,-43),Vector2(46,4)),Color("322b24",fade))
	draw_rect(Rect2(p+Vector2(-23,-43),Vector2(46*decoy_health/maxf(1,decoy_max_health),4)),Color("efc56a",fade))
	var font:Font=game.hud.canvas.get_theme_font("font","Label")
	var label := "分身 · 挡弹 %d"%int(decoy_health) if _challenge() else "猴哥分身"
	draw_string(font,p+Vector2(-29,-49),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f5d487",fade))

func _draw_decoy_dissolve() -> void:
	var unit := decoy_dissolve/0.42
	for index in range(13):
		var offset := Vector2.from_angle(index*TAU/13.0)*(17.0+float(index%4)*3.0+(1.0-unit)*26.0)
		var center := decoy_pos+offset-Vector2(0,(1.0-unit)*22.0)
		draw_rect(Rect2(center,Vector2(3,3)),Color("f4cb6e",unit*0.92))

func _draw_decoy_blast() -> void:
	var alpha := decoy_blast_remaining/DECOY_BLAST_DURATION
	var expansion := 1.0-alpha*alpha
	var radius := lerpf(24.0,DECOY_BLAST_RADIUS,expansion)
	var at := decoy_blast_center
	draw_circle(at,radius,Color("f19354",alpha*.16))
	draw_arc(at,radius,0,TAU,48,Color("f9bf69",alpha*.9),4.0,true)
	draw_arc(at,radius*.85,0,TAU,40,Color("fff0ad",alpha*.58),2.0,true)
	for index in range(16):
		var direction := Vector2.from_angle(index*TAU/16.0)
		var distance := radius*(0.75+float(index%3)*.09)
		draw_line(at+direction*(distance-10.0),at+direction*(distance+4.0),Color("ffdf9c",alpha*.86),2)
