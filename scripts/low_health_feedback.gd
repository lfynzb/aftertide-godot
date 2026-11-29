extends TextureRect

const HEALTH_THRESHOLD := 0.5

var play_heartbeat: Callable
var _critical := false
var _beat_phase := 0.0
var _opacity := 0.0

func _ready() -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.57, 0.81, 1.0])
	ramp.colors = PackedColorArray([Color(1,1,1,0), Color(1,1,1,0), Color(1,1,1,0.31), Color.WHITE])
	var vignette := GradientTexture2D.new()
	vignette.width = 128
	vignette.height = 128
	vignette.fill = GradientTexture2D.FILL_RADIAL
	vignette.fill_from = Vector2(0.5, 0.5)
	vignette.fill_to = Vector2(0.5, 0.0)
	vignette.gradient = ramp
	texture = vignette
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func update_feedback(health_fraction: float, enabled: bool, delta: float) -> void:
	if not enabled or health_fraction <= 0.0:
		_critical = false
		_beat_phase = 0.0
		_opacity = 0.0
		hide()
		return

	var severity := clampf(1.0-health_fraction/HEALTH_THRESHOLD, 0.0, 1.0)
	var target_opacity := 0.0
	if severity > 0.0:
		var interval := lerpf(1.10, 0.48, severity)
		_beat_phase = _beat_phase+delta/interval if _critical else 0.0
		if not _critical or _beat_phase >= 1.0:
			_beat_phase = fposmod(_beat_phase, 1.0)
			if play_heartbeat.is_valid():
				play_heartbeat.call("heartbeat", lerpf(-37.0, -29.0, severity))
		var pulse := pow(maxf(0.0, 1.0-_beat_phase*5.0), 2.0)
		target_opacity = lerpf(0.041, 0.22, severity)+pulse*severity*0.035

	_critical = severity > 0.0
	if target_opacity == 0.0 and _opacity == 0.0:
		return
	_opacity = move_toward(_opacity, target_opacity, delta*0.95)
	self_modulate = Color(0.60, 0.115, 0.09, _opacity)
	visible = _opacity > 0.0
