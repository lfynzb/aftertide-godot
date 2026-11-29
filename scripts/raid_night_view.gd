extends CanvasLayer
## Draw the equipped light in the same canvas space as the map and the player.

const NightRaid = preload("res://scripts/night_raid.gd")
const VEIL = preload("res://scripts/raid_night_veil.gdshader")
var haze:ColorRect
var haze_material:=ShaderMaterial.new()
var veil: ColorRect
var material := ShaderMaterial.new()

func _ready() -> void:
	layer=1
	veil=ColorRect.new()
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.material=material
	material.shader=VEIL
	add_child(veil)
	haze=ColorRect.new()
	haze.mouse_filter=Control.MOUSE_FILTER_IGNORE
	haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	haze_material.shader=preload("res://scripts/raid_blind.gdshader")
	haze.material=haze_material
	add_child(haze)
	hide()

func refresh(game, _delta: float) -> void:
	var active: bool = game.in_raid and game.raid_night and not game.is_boss_challenge()
	var blind:bool=game.in_raid and not game.is_boss_challenge() and game.raid_status.blind_remaining>0
	veil.visible=active
	haze.visible=blind
	if not active and not blind:
		hide()
		return
	show()
	var transform: Transform2D = veil.get_global_transform_with_canvas().affine_inverse() * game.get_canvas_transform()
	if blind:
		haze_material.set_shader_parameter("origin",transform*game.player_pos)
		haze_material.set_shader_parameter("amount",smoothstep(0,.23,game.raid_status.blind_remaining))
	if not active:return
	material.set_shader_parameter("origin",transform*game.player_pos)
	material.set_shader_parameter("zoom",maxf(.01,transform.get_scale().x))
	var weapon: Dictionary = game.state.get_equipped(str(game.state.active_weapon_slot))
	var accessory = weapon.get("attachments",{}).get("light","")
	var beam: Vector2 = NightRaid.lamp(str(accessory.get("id","")) if accessory is Dictionary else str(accessory))
	var heading: Vector2 = transform.basis_xform(game.player_facing).normalized()
	if heading.is_zero_approx():heading=Vector2.RIGHT
	material.set_shader_parameter("heading",heading)
	material.set_shader_parameter("reach",beam.x)
	material.set_shader_parameter("spread",beam.y)
	material.set_shader_parameter("beam_enabled",beam.x>0.0)
