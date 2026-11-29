extends SceneTree
const Auto=preload("res://scripts/auto_enhancement.gd")
const S=preload("res://scripts/survival.gd")
const E=preload("res://scripts/expedition.gd")
const C=preload("res://scripts/catalog.gd")
class Fixture:
	extends RefCounted
	var state=S.new()
	var economy=E.new()
	var selected_uid:String=""
	var profile_key:String="isolated-fixture"
	var allowed:bool=true
	var reason:String=""
	var deny_save:bool=false
	var calls:int=0
	var protection_flags:Array=[]
	func _init(level:int=0,id:String="akm"):
		state.reset();state.inventory.clear()
		for slot in state.equipped:state.equipped[slot]=""
		state.receive_and_equip({"id":id,"qty":1,"upgrade":level,"progression_version":1},"weapon")
		selected_uid=str(state.get_equipped("weapon").uid)
		economy.credits=900000000000
		for station in E.station_defs():economy.stations[station]=true
	func context()->Dictionary:
		return {"allowed":allowed,"reason":reason,"state":state,"economy":economy,"profile_key":profile_key,"selected_uid":selected_uid}
	func execute(uid:String,protection:bool)->Dictionary:
		calls+=1;protection_flags.append(protection)
		var old_state:Dictionary=state.serialize();var old_economy:Dictionary=economy.serialize()
		var roll:int=economy._roll_counter;var message:String=economy.upgrade_item(state,uid,protection)
		var attempted:bool=economy._roll_counter!=roll
		if deny_save:
			state.deserialize(old_state,"extraction");economy.deserialize(old_economy)
			return {"attempted":attempted,"saved":false,"message":"测试保存失败：本轮已撤销。"}
		return {"attempted":attempted,"saved":true,"message":message}
	func level()->int:return C.progression_level(state.get_equipped("weapon"))
	func price()->int:return int(economy.cost_preview(state,selected_uid).credits)
	func force_next(success:bool, failure_loss:int=-1):
		var rate:float=float(economy.cost_preview(state,selected_uid).success_rate)
		for counter in range(10000):
			var random=RandomNumberGenerator.new();random.seed=absi(selected_uid.hash())+(counter+1)*130363+1101
			if (random.randf()<rate)!=success:continue
			var roll:=random.randf()
			var loss:=0 if roll<0.50 else 1
			if failure_loss<0 or failure_loss==loss:economy._roll_counter=counter;return
	func add_cards(count:int):
		var card:Dictionary=state._entry("protection_card",count,5);economy.warehouse.append(card)
var checks:int=0
var failures:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);push_error("AUTO_ENHANCEMENT40 "+label)
func controller(fixture:Fixture):
	var result=Auto.new();result.configure(fixture.context,fixture.execute);return result
func run():
	var f=Fixture.new();var auto=controller(f);var initial:int=f.economy.credits;var first:int=f.price()
	check(auto.start(f.selected_uid).ok and auto.active,"start ready")
	check(f.calls==0 and f.economy.credits==initial,"start never spends immediately")
	check(not auto.tick(.44).changed and f.calls==0,"wait until interval")
	var step:Dictionary=auto.tick(.01)
	check(step.attempted and step.changed and f.calls==1 and f.level()==1,"one step at .45 seconds")
	check(step.credits_spent==first and f.economy.credits==initial-first,"exact real price charged")
	check(step.next_cost==f.price(),"quote follows new level")
	check(not auto.tick(.01).changed,"waiting tick needs no UI rebuild")
	auto.tick(30)
	check(f.calls==2,"stalled frame executes at most once")
	auto.tick(0);check(f.calls==2,"no deferred catch-up burst")
	check(auto.stop().changed and not auto.active,"manual stop immediate")
	auto.tick(100);check(f.calls==2,"manual stop prevents later attempts")
	check(not auto.tick(-1).changed and not auto.tick(NAN).changed,"invalid delta cannot restart")
	check(f.protection_flags==[false,false],"start option fixed across attempts")

	f=Fixture.new();auto=controller(f);first=f.price();f.economy.credits=first
	check(auto.start(f.selected_uid).ok,"one affordable step may start")
	step=auto.tick(.45)
	check(step.attempted and step.attempts==1 and not step.active and f.economy.credits==0,"exact first-step balance stops after one")
	check("金币不足" in str(step.reason),"insufficient money reason")
	auto.tick(10);check(f.calls==1,"no unpayable attempt or RNG advance")
	f=Fixture.new();f.economy.credits=0;auto=controller(f)
	check(not auto.start(f.selected_uid).ok and auto.snapshot().next_cost==f.price(),"zero money exposes true next price without running")
	check(f.calls==0 and f.economy._roll_counter==0,"rejected start no mutations")
	f=Fixture.new();f.economy.stations.weapon_bench=false;auto=controller(f)
	check(auto.start(f.selected_uid).ok,"legacy station flag does not block available enhancement")
	f=Fixture.new(100);auto=controller(f)
	check(not auto.start(f.selected_uid).ok and f.calls==0,"already capped no payment")
	f=Fixture.new();auto=controller(f);f.state.equipped.weapon=""
	check(not auto.start(f.selected_uid).ok,"unequipped cannot start")
	f=Fixture.new();auto=controller(f);f.selected_uid="missing-item"
	check(not auto.start(f.selected_uid).ok,"missing UID cannot start")
	f=Fixture.new();auto=controller(f)
	var invalid:Dictionary=f.state._entry("medkit",1,0);f.state.inventory.append(invalid);f.state.equipped.weapon=invalid.uid;f.selected_uid=invalid.uid
	check(not auto.start(f.selected_uid).ok,"non-enhanceable item rejected even if invalid equip reference exists")

	for change in ["page","raid","loading","focus","profile","state","economy","selection","unequip"]:
		f=Fixture.new();auto=controller(f);auto.start(f.selected_uid)
		match change:
			"page","raid","loading","focus":f.allowed=false;f.reason=change
			"profile":f.profile_key="different-profile"
			"state":f.state=S.new()
			"economy":f.economy=E.new()
			"selection":f.selected_uid="another-item"
			"unequip":f.state.equipped.weapon=""
		step=auto.tick(.001)
		check(not step.active and step.changed and f.calls==0,"context invalidation stops immediately: "+change)
	f=Fixture.new();auto=controller(f);auto.start(f.selected_uid)
	check(not auto.start("other",true).ok and auto.snapshot().uid==f.selected_uid and not auto.snapshot().protection,"running UID and protection cannot be replaced")
	auto.stop();f.add_cards(1);check(auto.start(f.selected_uid,true).ok and auto.snapshot().protection,"new run may select a different protection setting")

	f=Fixture.new(80);auto=controller(f);f.force_next(false,1);initial=f.economy.credits;first=f.price();auto.start(f.selected_uid)
	step=auto.tick(.45)
	check(step.active and step.failures==1 and f.level()==79,"failed unprotected attempt continues after one level loss")
	check(step.next_cost==f.price() and step.next_cost<first,"downgrade immediately lowers next quote")
	check(step.credits_spent==first and initial-f.economy.credits==first,"failure pays only the attempted level price")
	var cheaper:int=f.price();f.force_next(true);auto.tick(.45)
	check(initial-f.economy.credits==first+cheaper and auto.snapshot().credits_spent==first+cheaper,"next iteration uses actual lower level cost")
	check(auto.snapshot().attempts==2 and auto.snapshot().successes==1 and auto.snapshot().failures==1,"run summary counts successes and failures")
	f=Fixture.new(99);auto=controller(f);f.force_next(true);auto.start(f.selected_uid);step=auto.tick(.45)
	check(not step.active and step.current_level==100 and step.attempts==1,"stop on successful cap")
	auto.tick(10);check(f.calls==1,"no attempt after reaching100")

	f=Fixture.new(50);auto=controller(f)
	check(not auto.start(f.selected_uid,true).ok and f.calls==0,"protection required before protected start")
	f.add_cards(6);f.force_next(false,0);auto.start(f.selected_uid,true);step=auto.tick(.45)
	check(step.attempted and step.current_level==50 and step.failures==1 and step.cards_spent==6,"any protected failure consumes quoted cards and holds level")
	check(not step.active and "保护卡不足" in str(step.reason),"stop after last required protection card")
	f=Fixture.new(59);auto=controller(f);f.add_cards(6);f.force_next(true);auto.start(f.selected_uid,true);step=auto.tick(.45)
	check(step.successes==1 and step.cards_spent==6 and f.economy.material_count(f.state,"protection_card")==0,"successful protection attempt consumes the quoted cards")
	check(not step.active and "保护卡不足" in str(step.reason),"new level can require more cards and stop")
	f=Fixture.new(80);auto=controller(f);f.force_next(false,0);first=f.price();auto.start(f.selected_uid)
	step=auto.tick(.45)
	check(step.active and step.failures==1 and f.level()==80 and step.next_cost==first,"unprotected hold preserves level and price while auto continues")

	f=Fixture.new();auto=controller(f);initial=f.economy.credits;f.deny_save=true;auto.start(f.selected_uid);step=auto.tick(.45)
	check(not step.active and not step.attempted and step.attempts==0 and step.credits_spent==0,"unsaved rollback not counted as a completed attempt")
	check(f.economy.credits==initial and f.level()==0 and f.economy._roll_counter==0,"callback rollback restores money level and RNG")
	check("保存失败" in str(step.reason),"save failure reason retained")

	f=Fixture.new();auto=controller(f);auto.start(f.selected_uid)
	for _i in range(17):auto.tick(.45)
	check(auto.snapshot().attempts==17 and auto.active,"automatic mode continues beyond legacy ten attempts")
	auto.stop()
	var output:Dictionary={"checks":checks,"failures":failures,"formal_saves_touched":false,"notes":"Real SurvivalState/ExpeditionState transactions; callback persistence is isolated success or rollback fixture. Main/UI integration verified separately."}
	var file=FileAccess.open("/tmp/auto-enhancement40-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(output,"  "));file.close()
	print("AUTO_ENHANCEMENT40 ",checks," checks / ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
