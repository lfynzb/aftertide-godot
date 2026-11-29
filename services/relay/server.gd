extends SceneTree
const Relay=preload("res://services/relay/relay_server.gd")
var relay
var report_path:String=""
var runtime:float=0
var started:int=0
func _initialize()->void:call_deferred("run")
func run()->void:
	var port:int=28740;var bind_address:String="*"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):port=int(arg.trim_prefix("--port="))
		elif arg.begins_with("--bind="):bind_address=arg.trim_prefix("--bind=")
		elif arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		elif arg.begins_with("--runtime="):runtime=float(arg.trim_prefix("--runtime="))
	relay=Relay.new();root.add_child(relay)
	var error:Error=relay.start(port,bind_address)
	if error!=OK:printerr("RELAY40_BIND_FAILED ",error);quit(2);return
	started=Time.get_ticks_msec();print("RELAY40_READY port=",port," protocol=",Relay.Protocol.VERSION," max_rooms=",Relay.MAX_ROOMS)
func _process(_delta:float)->bool:
	if relay==null:return false
	if runtime>0 and Time.get_ticks_msec()-started>=runtime*1000.0:
		if not report_path.is_empty():
			var file:=FileAccess.open(report_path,FileAccess.WRITE)
			if file!=null:file.store_string(JSON.stringify(relay.counters,"\t"));file.close()
		relay.stop();quit()
	return false
