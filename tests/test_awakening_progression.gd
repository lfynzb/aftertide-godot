extends SceneTree

const Operators=preload("res://scripts/operators.gd")
const Progression=preload("res://scripts/operator_progression.gd")
const State=preload("res://scripts/survival.gd")
const Expedition=preload("res://scripts/expedition.gd")
var checks := 0
var failures := 0

class Career:
	extends Node
	var state=State.new()
	var expedition=Expedition.new()
	func is_boss_challenge() -> bool:return false

func _initialize() -> void:call_deferred("run")

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func run() -> void:
	var career := Career.new()
	career.state.set_progression_mode("extraction")
	var operators := Operators.new()
	operators.game=career
	for id: String in Operators.DEFINITIONS:
		operators.deserialize({"id":id,"talents":{id:{"skill":0,"stats":[0,1,2,3]}}})
		var preview: Dictionary=operators.awakening_preview(id)
		check(not preview.available and not operators.is_awakened(id),"missing stone prevents awakening "+id)
		check(preview.costs.size()==1 and preview.costs[0].id=="awaken_stone" and preview.costs[0].required==1 and preview.credits==0,"one awakening stone is the complete cost "+id)
		var state_before := career.state.serialize()
		var bank_before := career.expedition.serialize()
		check(not operators.learn_awakening(id).is_empty(),"missing materials reject "+id)
		check(career.state.serialize()==state_before and career.expedition.serialize()==bank_before,"rejected payment is atomic "+id)
		var stone_in_bag := id in ["medic","monkey","xuanwu"]
		if stone_in_bag:check(career.state.add_item("awaken_stone",1,6),"carried stone "+id)
		else:career.expedition.warehouse.append(career.state._entry("awaken_stone",1,6))
		career.expedition.credits=0
		preview=operators.awakening_preview(id)
		check(preview.available and preview.costs[0].owned==1 and preview.costs[0].met,"preview finds stone in backpack or warehouse "+id)
		check(operators.learn_awakening(id).is_empty() and operators.is_awakened(id) and operators.talent_level(id)==0,"one stone unlocks a base-rank character "+id)
		check(career.expedition.credits==0 and Progression.awakening_cost(id).keys().all(func(material):return career.expedition.material_count(career.state,material)==0),"exact material payment without coins "+id)
		state_before=career.state.serialize();bank_before=career.expedition.serialize()
		check(not operators.learn_awakening(id).is_empty() and operators.awakening_preview(id).owned,"same role awakens once "+id)
		check(career.state.serialize()==state_before and career.expedition.serialize()==bank_before,"duplicate awakening has no payment "+id)
		var saved := operators.serialize()
		operators.deserialize(saved)
		check(operators.is_awakened(id) and operators.talent_stats(id)==[0,1,2,3],"awakening and old talents persist together "+id)
		var legacy := saved.duplicate(true)
		legacy.erase("awakenings")
		operators.deserialize(legacy)
		check(not operators.is_awakened(id) and operators.talent_level(id)==0,"legacy save keeps talents and starts unawakened "+id)
	check_transient_save(operators)
	operators.deserialize({"talents":{"medic":{"skill":3}},"awakenings":{"medic":"true","monkey":true,"unknown":true}})
	check(operators.awakenings=={"monkey":true} and operators.is_awakened("monkey"),"valid old awakening survives without ranks while malformed flags stay rejected")
	check(not operators.awakening_preview("unknown").available,"unknown character has no purchase")
	operators.free()
	career.free()
	print("AWAKENING_PROGRESSION %d checks / %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func check_transient_save(operators) -> void:
	operators.deserialize({"id":"weichong","talents":{"weichong":{"skill":3}},"awakenings":{"weichong":true}})
	operators.blink_anchor_pos=Vector2(120,130)
	operators.blink_anchor_remaining=3.25
	operators.blink_guard_remaining=.6
	var saved: Dictionary=operators.serialize()
	operators.deserialize(saved)
	check(operators.blink_anchor_pos==Vector2(120,130) and operators.blink_anchor_remaining==3.25 and operators.blink_guard_remaining==.6,"return anchor and remaining guard persist")
	saved.blink_anchor_remaining=INF
	operators.deserialize(saved)
	check(operators.blink_anchor_remaining==0.0,"nonfinite recall timer rejected")
	operators.deserialize({"id":"monkey","talents":{"monkey":{"skill":3}},"awakenings":{"monkey":true},"decoy_remaining":8.0,"decoy_max_health":50.0,"decoy_health":38.0,"decoy_swap_available":true})
	check(operators.decoy_swap_available,"clone exchange latch restores before raid context")
	saved=operators.serialize()
	saved.decoy_health=0.0
	operators.deserialize(saved)
	check(not operators.decoy_swap_available,"destroyed clone cannot restore an exchange")
	operators.deserialize({"id":"dualgun","talents":{"dualgun":{"skill":3}},"awakenings":{"dualgun":true},"divine_remaining":5.0,"divine_echo_target":"enemy_42","divine_echo_streak":2})
	check(operators.divine_echo_target=="enemy_42" and operators.divine_echo_streak==2,"active divine streak restores")
	saved=operators.serialize()
	saved.divine_remaining=0.0
	operators.deserialize(saved)
	check(operators.divine_echo_target.is_empty() and operators.divine_echo_streak==0,"expired divine cannot restore streak")
