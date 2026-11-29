extends Node
## Display, audio and input preferences shared by the local profiles.
const Bindings := preload("res://scripts/key_bindings.gd")
var game:Node
var values:Dictionary={}
var overlay:ColorRect
const DEFAULTS={"brightness":1.0,"window_size":Vector2i(1280,800),"fullscreen":false,"ui_scale":1.0,"master_volume":0.8,"music_volume":0.65,"sfx_volume":0.8,"vsync":true,"affix_confirm_qualities":[5,6]}

const RESOLUTIONS={
	"16:9":[Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)],
	"16:10":[Vector2i(1280,800),Vector2i(1440,900),Vector2i(1920,1200),Vector2i(2560,1600),Vector2i(3200,2000)],
	"4:3":[Vector2i(1024,768),Vector2i(1280,960),Vector2i(1600,1200),Vector2i(2048,1536),Vector2i(2880,2160)],
	"21:9":[Vector2i(2560,1080),Vector2i(3440,1440),Vector2i(3840,1600)]}

static func aspect_for(size:Vector2i)->String:
	var best:String="16:10";var distance:float=INF
	for name in RESOLUTIONS:
		var parts:PackedStringArray=str(name).split(":")
		var difference:float=absf(float(size.x)/maxi(1,size.y)-float(parts[0])/float(parts[1]))
		if difference<distance:distance=difference;best=name
	return best

func settings_path()->String:
	return game.save_directory_override+"/user_settings.json" if game.save_directory_override!="" else "user://user_settings.json"

func setup(owner_game:Node):
	game=owner_game;values=normalize(DEFAULTS)
	var source := settings_path()
	if not FileAccess.file_exists(source):
		for directory: String in game.profiles.previous_directories():
			var previous := directory.path_join("user_settings.json")
			if FileAccess.file_exists(previous):
				source = previous
				break
	var raw=JSON.parse_string(FileAccess.get_file_as_string(source)) if FileAccess.file_exists(source) else null
	if raw is Dictionary:
		values=normalize(raw)
		if source != settings_path():
			game._write_json_atomic(settings_path(), raw)
	var layer=CanvasLayer.new();layer.layer=90;add_child(layer)
	overlay=ColorRect.new();overlay.name="BrightnessAdjustment";overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(overlay)
	apply_runtime()

func normalize(source:Dictionary)->Dictionary:
	var result:Dictionary=DEFAULTS.duplicate(true)
	for key in ["brightness","ui_scale","master_volume","music_volume","sfx_volume"]:
		if source.get(key) is float or source.get(key) is int:
			if is_finite(float(source[key])):result[key]=float(source[key])
	result.brightness=clampf(result.brightness,0.65,1.4);result.ui_scale=clampf(result.ui_scale,0.85,1.1);result.master_volume=clampf(result.master_volume,0,1)
	result.music_volume=clampf(result.music_volume,0,1);result.sfx_volume=clampf(result.sfx_volume,0,1)
	var dimensions=source.get("window_size",DEFAULTS.window_size)
	if dimensions is Array and dimensions.size()==2:
		if (dimensions[0] is float or dimensions[0] is int) and (dimensions[1] is float or dimensions[1] is int):
			if is_finite(float(dimensions[0])) and is_finite(float(dimensions[1])):dimensions=Vector2i(int(dimensions[0]),int(dimensions[1]))
	if dimensions is Vector2i or dimensions is Vector2:result.window_size=Vector2i(clampi(int(dimensions.x),1024,3840),clampi(int(dimensions.y),640,2160))
	for key in ["fullscreen","vsync"]:
		if source.get(key) is bool:result[key]=source[key]
	var qualities = source.get("affix_confirm_qualities")
	if qualities is Array:
		result.affix_confirm_qualities = [5,6].filter(func(quality):return quality in qualities or float(quality) in qualities)
	result.bindings=Bindings.normalize(source.get("bindings"))
	return result

func snapshot()->Dictionary:return values.duplicate(true)

func apply(source:Dictionary,refresh_runtime:bool=true)->String:
	var next:Dictionary=normalize(source)
	var serialized:Dictionary=next.duplicate(true);serialized.window_size=[next.window_size.x,next.window_size.y];serialized.version=2
	if not game._write_json_atomic(settings_path(),serialized):return "设置未能保存，原设置已保留。"
	values=next
	if refresh_runtime:apply_runtime()
	return "设置已应用。"

func reset()->String:return apply(DEFAULTS)

func apply_runtime():
	var window:Window=game.get_window()
	window.min_size=Vector2i(1024,640)
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size=Vector2i(roundi(1440.0/float(values.ui_scale)),roundi(900.0/float(values.ui_scale)))
	if DisplayServer.get_name()!="headless":
		window.mode=Window.MODE_FULLSCREEN if values.fullscreen else Window.MODE_WINDOWED
		if not values.fullscreen:
			var available:Rect2i=DisplayServer.screen_get_usable_rect(window.current_screen)
			var wanted:Vector2i=values.window_size
			var fit:float=minf(1.0,minf(float(available.size.x)/wanted.x,float(available.size.y-40)/wanted.y))
			window.size=Vector2i(maxi(1024,roundi(wanted.x*fit)),maxi(640,roundi(wanted.y*fit)))
			window.position=available.position+(available.size-window.size)/2
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	var volume:float=float(values.master_volume)
	AudioServer.set_bus_mute(0,volume<=0);AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.0001,volume)))
	for pair in [["Music","music_volume"],["SFX","sfx_volume"]]:
		var bus:int=AudioServer.get_bus_index(pair[0]);var gain:float=float(values[pair[1]])
		if bus>=0:AudioServer.set_bus_mute(bus,gain<=0);AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(.0001,gain)))
	if is_instance_valid(overlay):
		var brightness:float=float(values.brightness)
		overlay.color=Color(0,0,0,1.0-brightness) if brightness<=1 else Color(1,1,1,(brightness-1.0)*0.4)
		overlay.visible=not is_equal_approx(brightness,1.0)
