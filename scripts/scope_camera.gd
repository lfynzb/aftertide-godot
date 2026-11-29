extends RefCounted

# Distances are measured in fractions of half the visible field.
const MAX_SHIFT := {
	"red_dot":.16,
	"holo_sight":.21,
	"scope_4x":.42,
	"thermal_scope":.46,
	"scope_8x":.62,
	"recon_scope":.65,
	"prism_optic":.68,
}
const DEAD_ZONE := .045
const SNIPER_SHIFT_BONUS := .12
const ZOOM_STEPS := [1.0, 1.12, 1.26, 1.44, 1.65]

static func offset(cursor: Vector2,viewport: Rect2,zoom: float,optic: String,sniper: bool = false) -> Vector2:
	var half_view := viewport.size*.5
	if half_view.x<=0.0 or half_view.y<=0.0 or zoom<=0.0:return Vector2.ZERO
	# Use viewport coordinates so the moving camera cannot feed its own offset
	# back into the mouse direction. The limit also works on 4:3 and ultrawide.
	var normalized := (cursor-viewport.get_center())/half_view
	var distance := normalized.length()
	if distance<=DEAD_ZONE:return Vector2.ZERO
	var amount := clampf((distance-DEAD_ZONE)/(1.0-DEAD_ZONE),0.0,1.0)
	var strength := float(MAX_SHIFT.get(optic,.10))+(SNIPER_SHIFT_BONUS if sniper else 0.0)
	return normalized.normalized()*half_view*(strength*amount/zoom)

static func clamp_to_field(focus: Vector2, viewport_size: Vector2, zoom: Vector2, field_size: Vector2) -> Vector2:
	var half_view := (viewport_size*.5 / zoom.max(Vector2.ONE*.001)).min(field_size*.5)
	return focus.clamp(half_view,field_size-half_view)
