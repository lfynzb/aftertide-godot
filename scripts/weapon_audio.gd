extends RefCounted
## Original, prebuilt firearm Foley. Combat selects a stream without synthesizing on a shot.

const RATE := 22050
# Duration, body frequency, transient, low body, noise tail, action click time.
const REPORTS := {
	"pistol":[.16,174.0,.79,.32,.25,.045],
	"smg":[.105,149.0,.68,.30,.19,.029],
	"shotgun":[.29,87.0,.80,.62,.37,.118],
	"ar":[.21,122.0,.83,.42,.31,.048],
	"dmr":[.26,100.0,.84,.51,.35,.067],
	"sniper":[.38,72.0,.90,.66,.42,.151],
	"machinegun":[.195,108.0,.75,.55,.32,.054],
	"bow":[.18,234.0,.22,.26,.16,.052],
}
# Pitch and body weight distinguish the small and heavy rounds within a class.
const ROUNDS := {
	"ammo_9mm":[1.09,.87],
	"ammo_45":[.86,1.16],
	"ammo_57":[1.22,.81],
	"ammo_556":[1.07,.89],
	"ammo_762":[.94,1.06],
	"ammo_762n":[.87,1.15],
	"ammo_12g":[.87,1.07],
	"ammo_338":[.77,1.23],
	"ammo_50bmg":[.65,1.39],
	"ammo_arrow":[1.0,1.0],
}
const STANDARD_ROUND := {
	"pistol":"ammo_9mm","smg":"ammo_9mm","shotgun":"ammo_12g","ar":"ammo_556",
	"dmr":"ammo_762","sniper":"ammo_762n","machinegun":"ammo_556","bow":"ammo_arrow",
}
# Each pulse contains its time, strength, resonance and decay. Every reload has
# a distinct handling sequence and a separate seating / action sound.
const RELOADS := {
	"pistol":[[[0.0,.65,930,92],[.08,.32,510,61]],[[0.0,.72,690,91],[.066,.50,490,113]]],
	"smg":[[[0.0,.60,670,73],[.041,.49,1060,98],[.12,.32,360,66]],[[0.0,.67,500,73],[.081,.63,780,88]]],
	"shotgun":[[[0.0,.52,450,62],[.092,.43,980,81],[.186,.38,1060,82]],[[0.0,.66,410,55],[.122,.76,605,68]]],
	"shotgun_box":[[[0.0,.60,390,61],[.095,.47,1020,84]],[[0.0,.61,560,55],[.073,.77,720,76]]],
	"ar":[[[0.0,.60,620,74],[.116,.36,375,57]],[[0.0,.70,560,70],[.099,.63,850,93]]],
	"dmr":[[[0.0,.55,530,78],[.105,.32,750,76]],[[0.0,.69,420,67],[.133,.58,670,75]]],
	"sniper":[[[0.0,.41,475,58],[.107,.64,710,73],[.19,.29,380,58]],[[0.0,.67,620,77],[.15,.50,380,56],[.22,.31,1000,96]]],
	"machinegun":[[[0.0,.67,320,45],[.11,.54,570,54],[.17,.40,850,70],[.25,.33,470,61]],[[0.0,.65,380,55],[.135,.80,520,56]]],
	"bow":[[[0.0,.21,1650,58],[.082,.28,1120,52]],[[0.0,.34,1360,74],[.072,.15,685,47]]],
}

static func shot_key(weapon_class: String,ammo: String,muffled: bool) -> String:
	var family := weapon_class if REPORTS.has(weapon_class) else "ar"
	var round_id := ammo if ROUNDS.has(ammo) else str(STANDARD_ROUND[family])
	var key := "shot_%s_%s"%[family,round_id.trim_prefix("ammo_")]
	return key+"_muffled" if muffled and family!="bow" else key

static func reload_key(weapon_id: String,weapon_class: String,completed: bool) -> String:
	var family := "shotgun_box" if weapon_id=="saiga12" else weapon_class
	if not RELOADS.has(family):family="ar"
	return "reload_%s_%s"%[family,"seat" if completed else "handle"]

static func build(catalog: Dictionary) -> Dictionary:
	var result := {}
	for family: String in STANDARD_ROUND:
		_register_report(result,family,STANDARD_ROUND[family])
	for definition: Dictionary in catalog.values():
		if definition.get("kind")=="gun":
			_register_report(result,str(definition.get("gun_class","ar")),str(definition.get("ammo_type","")))
	for family: String in RELOADS:
		result["reload_%s_handle"%family]=_foley(RELOADS[family][0],family.hash())
		result["reload_%s_seat"%family]=_foley(RELOADS[family][1],family.hash()+169)
	return result

static func _register_report(result: Dictionary,weapon_class: String,ammo: String) -> void:
	var family := weapon_class if REPORTS.has(weapon_class) else "ar"
	var pressure: Array = ROUNDS.get(ammo,ROUNDS[STANDARD_ROUND[family]])
	for muffled: bool in [false,true]:
		var key := shot_key(family,ammo,muffled)
		if not result.has(key):result[key]=_report(REPORTS[family],pressure,family,muffled,key.hash())

static func _report(profile: Array,pressure: Array,family: String,muffled: bool,voice_seed: int) -> AudioStreamWAV:
	var duration: float = float(profile[0])*(.59 if muffled else 1.0)
	var frequency: float = float(profile[1])*float(pressure[0])
	var snap: float = float(profile[2])*(.44 if muffled else 1.0)
	var body: float = float(profile[3])*float(pressure[1])
	var tail: float = float(profile[4])*(.38 if muffled else 1.0)
	var action: float = minf(float(profile[5]),duration*.64)
	var count := roundi(duration*RATE)
	var data := PackedByteArray()
	data.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed=voice_seed
	var low := 0.0
	var low_smoothing := .075 if muffled else .21
	var body_falloff := 23.0/duration*.22
	var is_bow := family=="bow"
	var reflection := .042 if family in ["sniper","dmr","shotgun"] else .025
	var echo_gain := .12 if family in ["sniper","dmr"] else .065
	if muffled or is_bow:echo_gain=0.0
	var delay_samples := roundi(reflection*RATE)
	for index in range(count):
		var t := float(index)/RATE
		var raw := rng.randf_range(-1.0,1.0)
		low=lerpf(low,raw,low_smoothing)
		var high := raw-low
		var tone := sin(TAU*frequency*t*(1.0-1.7*t))
		var transient := (low*.72+high*.55)*snap*exp(-t*(130.0 if is_bow else 225.0))
		var chamber := (tone*.64+low*.68)*body*exp(-t*body_falloff)
		var atmosphere := (low+high*(.08 if muffled else .33))*tail*exp(-t/duration*4.5)
		var click := 0.0
		if t>=action:
			var elapsed := t-action
			click=(raw*.52+sin(TAU*910.0*elapsed)*.48)*exp(-elapsed*165.0)*(.10 if is_bow else .17)
		var taper := smoothstep(0.0,.0009,t)*(1.0-smoothstep(duration*.87,duration,t))
		var echo := float(data.decode_s16((index-delay_samples)*2))/28800.0*echo_gain if index>=delay_samples else 0.0
		data.encode_s16(index*2,roundi(clampf((transient+chamber+atmosphere+click+echo)*taper,-1.0,1.0)*28800))
	return _stream(data)

static func _foley(pulses: Array,voice_seed: int) -> AudioStreamWAV:
	var count := ceili((float(pulses.back()[0])+.105)*RATE)
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed=voice_seed
	for pulse: Array in pulses:
		var start := roundi(float(pulse[0])*RATE)
		var power := float(pulse[1])
		var pitch := float(pulse[2])
		var decay := float(pulse[3])
		var prior := 0.0
		var length := mini(count-start,roundi(.10*RATE))
		for index in range(length):
			var t := float(index)/RATE
			var raw := rng.randf_range(-1.0,1.0)
			var click := (raw-prior*.45)*exp(-t*decay*2.5)
			var ring := (sin(TAU*pitch*t)*.60+sin(TAU*pitch*1.73*t)*.25)*exp(-t*decay)
			mix[start+index]+=(click*.53+ring*.47)*power*smoothstep(0.0,.0012,t)
			prior=raw
	var data := PackedByteArray()
	data.resize(count*2)
	for index in range(count):data.encode_s16(index*2,roundi(clampf(mix[index],-1.0,1.0)*28800))
	return _stream(data)

static func _stream(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=data
	return stream
