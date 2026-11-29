extends SceneTree

const HeldArt = preload("res://scripts/held_weapon_art.gd")
const DivineArt = preload("res://scripts/operator_weapon_art.gd")
const MeleeArt = preload("res://scripts/melee_art.gd")
const MeleeCombat = preload("res://scripts/melee_combat.gd")
const ForgeArt = preload("res://scripts/forge_gear_art.gd")
const Templates = preload("res://scripts/weapon_templates.gd")
const ACTOR := Vector2(32,64)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _mirror_point(point: Vector2) -> Vector2:
	return Vector2(2.0*ACTOR.x-point.x,point.y)

func _run() -> void:
	var origins := [ACTOR+HeldArt.POSE_OFFSET,ACTOR+HeldArt.HANDHELD_OFFSET]
	var firearm: Dictionary = {"id":"g17"}
	var rifle: Dictionary = {
		"id":"scar_h","attachments":{"optic":"scope_4x","muzzle":"suppressor","light":"spectral_light","laser":"targeting_laser"},
		"weapon_skin":SkinCollection.preview_skin("scar_prism","diamond",.107),
	}
	for right: float in [0.0,.38,-.67,1.4,-1.4]:
		var left := PI-right
		var front := Vector2.from_angle(right)
		for gun: Dictionary in [firearm,rifle]:
			var right_pose := HeldArt.pose_transform(origins[0],right,gun,.12)
			var left_pose := HeldArt.pose_transform(origins[0],left,gun,.12)
			var point := Vector2(90,68)
			_expect((right_pose*point).is_equal_approx(_mirror_point(left_pose*point)),"receiver detail mirrors without turning upside down")
			for slot: String in gun.get("attachments",{}):
				var socket := Templates.rect(gun,slot,"top").get_center()
				_expect((right_pose*socket).is_equal_approx(_mirror_point(left_pose*socket)),"top mount %s stays on the same part of the weapon"%slot)
			var muzzle := HeldArt.muzzle_world(origins[0],right,gun,.12)
			var expected := Vector2(origins[0])+(HeldArt.muzzle_local(gun).x-HeldArt.recoil_distance(.12))*front
			_expect(muzzle.is_equal_approx(expected) and muzzle.is_equal_approx(_mirror_point(HeldArt.muzzle_world(origins[0],left,gun,.12))),"recoiled muzzle stays aligned with the aim axis")
		for side: float in [-1.0,1.0]:
			var muzzle := DivineArt.muzzle_world(ACTOR,right,side,.21)
			_expect(muzzle.is_equal_approx(_mirror_point(DivineArt.muzzle_world(ACTOR,left,side,.21))),"each divine firing barrel keeps its matching mirrored socket")
		_expect(HeldArt.bow_tip_world(ACTOR,right).is_equal_approx(_mirror_point(HeldArt.bow_tip_world(ACTOR,left))),"bow tip stays mirrored with the nocked arrow")
		for stats: Dictionary in [{"melee_style":"slash","melee_arc_cos":.48},{"melee_style":"thrust","range":120}]:
			var right_pose := MeleeArt.held_pose(origins[1],right,stats,.15)
			var left_pose := MeleeArt.held_pose(origins[1],left,stats,.15)
			var grip := Vector2(MeleeArt.GRIP_DISTANCE,0)
			var blade := Vector2(38,-12)
			_expect((right_pose*grip).is_equal_approx(_mirror_point(left_pose*grip)),"matching hand position survives mirrored melee animation")
			_expect((right_pose*blade).is_equal_approx(_mirror_point(left_pose*blade)),"asymmetric blade stays upright during the mirrored attack")
	_check_melee_catalog(origins[1])
	print("HELD_WEAPON_POSE %d checks / %d failures"%[checks,failures])
	quit(int(failures>0))

func _check_melee_catalog(origin: Vector2) -> void:
	var base_image := MeleeArt.ATLAS.get_image()
	var detail_image := MeleeArt.DETAILED_ATLAS.get_image()
	var forge_image := ForgeArt.ATLAS.get_image()
	var catalog := GameCatalog.items()
	for id: String in catalog:
		if catalog[id].kind != "melee":continue
		var stats := GameCatalog.weapon_stats({"id":id})
		if catalog[id].get("forge_part","")=="melee":
			var frame:=ForgeArt.frame(catalog[id])
			var row:=ForgeArt.REGIONS.find(catalog[id].forge_region)
			var handle_pixel:=Vector2i(frame.position+frame.size*Vector2(.13,ForgeArt.GRIP_Y[row]))
			_expect(frame.has_area() and forge_image.get_pixelv(handle_pixel).a>.5,"%s uses its armory sprite and an opaque grip"%id)
		elif id==MeleeArt.LIGHTSABER_ID:
			_expect(MeleeArt.GRIP_DISTANCE>0 and MeleeArt.GRIP_DISTANCE<MeleeArt.LIGHTSABER_EMITTER,"%s hand holds the hilt"%id)
		else:
			var detailed := MeleeArt.DETAILED_SOURCE.has(id)
			_expect(detailed or MeleeArt.SOURCE.has(id), "%s uses its own melee art" % id)
			var source: Rect2i = MeleeArt.DETAILED_SOURCE.get(id,MeleeArt.SOURCE.get(id,Rect2i()))
			var tile: Vector2i = MeleeArt.DETAILED_TILE if detailed else MeleeArt.TILE
			var atlas_origin: Vector2 = MeleeArt.DETAILED_ORIGIN if detailed else MeleeArt.ORIGIN
			var multiplier := MeleeArt.DETAILED_HELD_SCALE if detailed else 1.0
			var grip_pixel := source.position - source.position % tile + Vector2i(atlas_origin + Vector2(MeleeArt.GRIP_DISTANCE / multiplier, 0))
			var atlas := detail_image if detailed else base_image
			_expect(source.has_point(grip_pixel) and atlas.get_pixelv(grip_pixel).a > .5, "%s grip covers the hand" % id)
		for aim: float in [0.0, PI]:
			var idle := MeleeArt.held_pose(origin,aim,stats,0.0)
			_expect(idle.y.y>.99 and idle.x.dot(Vector2.from_angle(aim))>.99, "%s points forward with the authored bevel down" % id)
		for index in range(8):
			var aim := float(index)*TAU/8.0
			var current := MeleeArt.held_pose(origin,aim,stats,.125)
			if stats.melee_style=="thrust":
				var forward := Vector2.from_angle(aim)
				_expect(current.x.dot(forward)>.99 and (current.origin-origin).dot(forward)>0.0,"%s thrust along the aim axis" % id)
			elif MeleeCombat.ForgePatterns.DESCRIPTIONS.has(stats.melee_signature):
				match str(stats.melee_signature):
					"forge_thunder","forge_fire":
						var raised:=MeleeArt.held_pose(origin,aim,stats,.205)
						_expect(raised.x.dot(Vector2.from_angle(aim))<.85 and current.x.dot(Vector2.from_angle(aim))>.99,"%s lifts before its downward strike"%id)
					"forge_gale":
						var second:=MeleeArt.held_pose(origin,aim,stats,.073)
						var side:=Vector2.from_angle(aim).orthogonal()
						_expect(current.x.dot(side)*second.x.dot(side)<0,"%s crosses to the opposite side on the second stroke"%id)
					"forge_dark":
						_expect(current.x.dot(Vector2.from_angle(aim))>.99,"%s reaches along the throw axis while the scythe is airborne"%id)
			else:
				var next := MeleeArt.held_pose(origin,aim,stats,.115)
				_expect((next.x-current.x).dot(current.y)>0.0,"%s cutting edge leads the active sweep" % id)
				var span := acos(float(stats.melee_arc_cos))
				var crest_angle := aim + MeleeArt.sweep_sign(aim) * lerpf(-span,span,MeleeCombat.sweep_progress(.50))
				_expect(current.x.is_equal_approx(Vector2.from_angle(crest_angle)),"%s stays in phase with the visible attack" % id)
