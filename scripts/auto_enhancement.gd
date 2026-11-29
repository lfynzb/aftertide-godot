extends RefCounted
## Scheduling only. Main owns the actual item transaction, save, and rollback.
## No catch-up loop: a stalled frame can execute at most one paid attempt.
const State=preload("res://scripts/survival.gd")
const Economy=preload("res://scripts/expedition.gd")
const INTERVAL:float=0.45
var active:bool=false
var _context_provider:Callable
var _execute_attempt:Callable
var _uid:String=""
var _protection:bool=false
var _profile_key:String=""
var _state_id:int=0
var _economy_id:int=0
var _remaining:float=INTERVAL
var _attempts:int=0
var _successes:int=0
var _failures:int=0
var _credits_spent:int=0
var _cards_spent:int=0
var _levels_lost:int=0
var _current_level:int=0
var _next_cost:int=0
var _last_message:String=""
var _reason:String=""

func configure(context_provider:Callable,execute_attempt:Callable)->void:
	if active:stop("自动强化设置已改变。")
	_context_provider=context_provider;_execute_attempt=execute_attempt

func _context()->Dictionary:
	if not _context_provider.is_valid():return {}
	var value=_context_provider.call()
	return value if value is Dictionary else {}

func _context_error(context:Dictionary,check_identity:bool)->String:
	if not bool(context.get("allowed",false)):
		var message:String=str(context.get("reason",""))
		return message if not message.is_empty() else "当前页面或状态不能继续自动强化。"
	var state=context.get("state");var economy=context.get("economy")
	if not state is State or not economy is Economy:return "强化数据尚未就绪。"
	if str(context.get("profile_key","")).is_empty():return "当前旅程尚未就绪。"
	if str(context.get("selected_uid",""))!=_uid:return "已切换装备，自动强化停止。"
	if check_identity and (str(context.profile_key)!=_profile_key or state.get_instance_id()!=_state_id or economy.get_instance_id()!=_economy_id):return "旅程或角色已切换，自动强化停止。"
	if _uid.is_empty() or _uid not in state.equipped.values():return "目标装备已卸下，自动强化停止。"
	return ""

func _quote_error(context:Dictionary)->String:
	var quote:Dictionary=context.economy.cost_preview(context.state,_uid)
	_current_level=int(quote.get("current_level",0));_next_cost=int(quote.get("credits",0))
	if _current_level>=100:return "已达到 +100，自动强化完成。"
	if bool(quote.get("max",true)) or not bool(quote.get("eligible",false)):return "目标装备不能强化，自动强化停止。"
	if int(context.economy.credits)<_next_cost:return "金币不足，自动强化停止。"
	if _protection and int(quote.get("protection_available",0))<int(quote.get("protection_cards",0)):return "保护卡不足，自动强化停止。"
	return ""

func start(uid:String,use_protection:bool=false)->Dictionary:
	if active:
		var busy:Dictionary=_result(false,false);busy.ok=false;busy.message="请先停止当前自动强化。";return busy
	_uid=uid;_protection=use_protection;_remaining=INTERVAL
	_attempts=0;_successes=0;_failures=0;_credits_spent=0;_cards_spent=0;_levels_lost=0
	_current_level=0;_next_cost=0;_last_message="";_reason=""
	var context:Dictionary=_context()
	_reason=_context_error(context,false)
	if _reason.is_empty() and not _execute_attempt.is_valid():_reason="强化操作尚未就绪。"
	if _reason.is_empty():_reason=_quote_error(context)
	if not _reason.is_empty():
		var rejected:Dictionary=_result(true,false);rejected.ok=false;rejected.message=_reason;return rejected
	_profile_key=str(context.profile_key);_state_id=context.state.get_instance_id();_economy_id=context.economy.get_instance_id()
	active=true
	return _result(true,false)

func stop(reason:String="已手动停止自动强化。") ->Dictionary:
	if not active:return _result(false,false)
	active=false;_reason=reason;_remaining=INTERVAL
	return _result(true,false)

func tick(delta:float)->Dictionary:
	if not active:return _result(false,false)
	var context:Dictionary=_context();var reason:String=_context_error(context,true)
	if not reason.is_empty():return stop(reason)
	if not is_finite(delta) or delta<0.0:return _result(false,false)
	_remaining=maxf(0.0,_remaining-delta)
	if _remaining>0.000001:return _result(false,false)
	_remaining=INTERVAL
	reason=_quote_error(context)
	if not reason.is_empty():return stop(reason)
	if not _execute_attempt.is_valid():return stop("强化操作已失效，自动强化停止。")
	var before_roll:int=context.economy._roll_counter
	var outcome=_execute_attempt.call(_uid,_protection)
	if not outcome is Dictionary:return stop("强化结果无效，自动强化停止。")
	_last_message=str(outcome.get("message",""))
	if not bool(outcome.get("saved",false)):
		return stop(_last_message if not _last_message.is_empty() else "保存失败，自动强化停止；本次操作未计入成功记录。")
	if not bool(outcome.get("attempted",false)) or int(context.economy._roll_counter)==before_roll:
		return stop(_last_message if not _last_message.is_empty() else "本次未执行强化，自动强化停止。")
	# The callback reports success only after the real transaction has been saved.
	var result:Dictionary=context.economy.last_upgrade_result
	_attempts+=1;_successes+=1 if bool(result.get("success",false)) else 0;_failures+=0 if bool(result.get("success",false)) else 1
	_credits_spent+=int(result.get("paid",0));_cards_spent+=int(result.get("cards_consumed",0))
	_levels_lost+=maxi(0,int(result.get("before",0))-int(result.get("after",0)))
	_current_level=int(result.get("after",_current_level))
	context=_context();reason=_context_error(context,true)
	if reason.is_empty():reason=_quote_error(context)
	if not reason.is_empty():stop(reason)
	return _result(true,true)

func snapshot()->Dictionary:
	return {"active":active,"uid":_uid,"protection":_protection,"use_protection":_protection,"attempts":_attempts,"successes":_successes,"failures":_failures,"credits_spent":_credits_spent,"cards_spent":_cards_spent,"levels_lost":_levels_lost,"current_level":_current_level,"next_cost":_next_cost,"last_message":_last_message,"reason":_reason,"seconds_until_next":_remaining,"interval":INTERVAL}

func _result(changed:bool,attempted:bool)->Dictionary:
	var result:Dictionary=snapshot();result.changed=changed;result.attempted=attempted;result.ok=true
	return result
