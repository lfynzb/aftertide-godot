extends RefCounted
var game:Node
var uid:String=""
var item_name:String=""
var item_id:String=""
var rarity:int=0
var duration:float=0.0
var remaining:float=0.0
func progress()->Dictionary:
	return {"active":not uid.is_empty(),"id":item_id,"rarity":rarity,"name":item_name,"remaining":remaining,"duration":duration,"ratio":clampf(1.0-remaining/maxf(duration,0.001),0,1)}
func cancel(notify:bool=false):
	var was_active:bool=not uid.is_empty();uid="";remaining=0;duration=0;item_name="";item_id="";rarity=0
	if notify and was_active:_notify("已取消使用药品，物品未消耗。")

func _remote_actor()->bool:
	var network=game.get("coop")
	return is_instance_valid(network) and network.host_raid() and network.bound_peer_id!=network.local_peer_id

func _notify(message:String):
	if _remote_actor():game.get("coop").broadcast_event({"type":"notice","peer_id":game.get("coop").bound_peer_id,"message":message})
	else:game.hud.notify(message)
func start(item_uid:String)->String:
	if game.raid_status.is_stunned():return "眩晕期间无法使用药品。"
	if not uid.is_empty():return "正在使用药品；按 H 或 Esc 可取消。"
	var eligibility: Dictionary=game.state.can_use_medicine(item_uid)
	if not eligibility.ok:return str(eligibility.message)
	var entry:Dictionary=game.state.get_item(item_uid)
	var data:Dictionary=game.state.catalog[entry.id]
	uid=item_uid;item_name=str(data.name);item_id=str(entry.id);rarity=GameCatalog.quality_tier(entry)
	duration=float(eligibility.duration);remaining=duration
	game.reload_timer=0
	if not _remote_actor():game.hud.close_panels()
	game.focus_input_grace=0.15
	return "正在使用%s · %.1f 秒；射击、换弹或冲刺会取消。"%[item_name,duration]
func tick(delta:float):
	if uid.is_empty():return
	var entry:Dictionary=game.state.get_item(uid)
	if game.state.health<=0 or entry.is_empty() or int(entry.get("qty",0))<=0:cancel();return
	if game.sprinting:cancel(true);return
	remaining=maxf(0,remaining-delta)
	if remaining>0:return
	var used_uid:String=uid;cancel()
	_notify(game.state.use_item(used_uid))
	if not game.in_raid:game.save_game(false)
