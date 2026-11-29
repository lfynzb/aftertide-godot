extends RefCounted

const Cars := preload("res://scripts/car_collectibles.gd")
const STAT_LABELS := ["刹车", "加速", "极速", "转弯", "漂移"]
const STARTER := "car_m4"
const DRIFT_SPECIALIST := "car_agera"
const STAGE_GAINS := [7, 7, 7, 5, 6]
const DISPLAY_SPREAD := 1.25
# Initial steering response, separate from the sustained turning rate.
const TURN_IN_BY_MODEL := {
	"car_m4":.88, "car_emira":1.22, "car_911gt3rs":1.18, "car_918":1.12,
	"car_spectre":.77, "car_urus":.86, "car_purosangue":.90,
	"car_tourbillon":.88, "car_chiron":.82, "car_agera":1.0,
}
# Braking, acceleration, top speed, steering, outward drift, and body paint.
const SETUP := {
	"car_m4":[68,58,61,67,61,"c8773e"], "car_911":[76,65,65,78,44,"edbb34"],
	"car_db12":[65,66,73,60,55,"6a899c"], "car_mc20":[72,73,71,72,46,"b94b36"],
	"car_r8":[68,72,74,65,51,"b9bdbe"], "car_emira":[74,59,60,85,53,"307ba3"],
	"car_gt":[67,67,74,66,46,"bbb9bd"], "car_i8":[65,71,54,68,41,"667fb4"],
	"car_u9":[76,82,77,66,56,"b0cbb6"],
	"car_sf90xx":[86,90,80,80,45,"e6d3bf"], "car_spectre":[74,69,55,52,38,"346d58"],
	"car_one77":[76,73,85,70,51,"7f425b"], "car_nsx":[80,80,72,80,51,"d4dae1"],
	"car_revuelto":[79,84,86,76,65,"a1a943"], "car_720s":[81,84,83,81,54,"d87937"],
	"car_296gtb":[82,87,82,79,49,"ad263e"], "car_911gt3rs":[91,78,75,91,45,"704762"],
	"car_f8":[80,80,82,78,56,"2a98a3"], "car_urus":[71,75,67,58,48,"797a7a"],
	"car_purosangue":[77,78,72,62,43,"ad7540"], "car_ep9":[89,94,75,86,47,"b36f40"],
	"car_valkyrja":[95,90,91,97,52,"33697b"], "car_veneno":[88,87,94,84,65,"a14354"],
	"car_zonda":[87,83,87,88,66,"b6835f"], "car_tourbillon":[88,96,99,75,44,"882956"],
	"car_w1":[95,96,92,91,54,"d3cbb9"], "car_f80":[93,97,90,94,49,"cac0ae"],
	"car_918":[89,88,86,88,46,"6c7e9b"], "car_evija":[86,100,92,81,49,"c65b3a"],
	"car_chiron":[86,90,100,70,41,"826252"], "car_agera":[83,90,95,82,100,"82445e"],
	"car_jesko":[98,93,95,95,55,"3296a0"],
}

static func profile(id: String, upgrade_stages: int = 0) -> Dictionary:
	var data: Array = SETUP.get(id, SETUP[STARTER])
	var definition: Dictionary = RaidCatalog.collectibles().get(id, RaidCatalog.collectibles()[STARTER])
	var base_rarity: int = definition.rarity
	var stages := clampi(upgrade_stages,0,6-base_rarity)
	var stats := data.slice(0,5)
	var display_stats: Array[int] = []
	for index in range(stats.size()):
		var rating := mini(100,int(stats[index])+stages*int(STAGE_GAINS[index]))
		stats[index] = rating
		display_stats.append(clampi(roundi(100.0-(100-rating)*DISPLAY_SPREAD),0,100))
	var acceleration_rating := float(stats[1]) / 100.0
	# Give high acceleration ratings more separation during corner-exit speed recovery.
	var acceleration := lerpf(40.0, 66.0, acceleration_rating) + 39.0 * pow(acceleration_rating, 6.0)
	var steering_rating := float(stats[3]) / 100.0
	var turn_in := float(TURN_IN_BY_MODEL.get(id, lerpf(.90,1.10,steering_rating)))
	return {
		"id":id, "name":definition.name, "rarity":base_rarity+stages, "base_rarity":base_rarity, "upgrades":stages,
		"stats":display_stats, "color":Color(data[5]),
		"brake":lerpf(215.0, 635.0, float(stats[0])*.01),
		"accel":acceleration,
		"top":lerpf(145.0, 565.0, float(stats[2])*.01),
		"steer":lerpf(1.0, 3.37, steering_rating), "turn_in":turn_in,
		"slip":float(display_stats[4])*.01, "specialist":id==DRIFT_SPECIALIST,
	}
