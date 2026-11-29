extends RefCounted
## World-space tracks used by both rendering and contact tests.

const DESCRIPTIONS := {
	"forge_gale":"两道翼刃先后交叉掠过前方。",
	"forge_thunder":"锤击前方地面，震波从落点向四周扩散。",
	"forge_fire":"向前劈开一道地裂，裂口末端分向左右。",
	"forge_dark":"镰刃绕偏心弧飞出，从另一侧回收。",
}

static func hammer_center(attack: Dictionary) -> Vector2:
	return attack.get("impact",attack.pos+attack.direction*float(attack.reach)*.46)

static func hammer_radius(attack: Dictionary) -> float:
	return float(attack.reach)*.54

static func width(attack: Dictionary) -> float:
	var reach := float(attack.reach)
	var coverage := clampf(float(attack.arc)/1.2,.7,1.45)
	return maxf(4.0,reach*.062*coverage)

static func window(attack: Dictionary,lane: int) -> Vector2:
	match str(attack.signature):
		"forge_gale":return Vector2(.06,.54) if lane==0 else Vector2(.37,.89)
		"forge_fire":return Vector2(.15,.55) if lane==0 else Vector2(.55,.91)
		"forge_thunder":return Vector2(.30,.88)
	return Vector2(.08,.94)

static func sweep_fraction(attack: Dictionary,lane: int,progress: float) -> float:
	var active := window(attack,lane)
	return smoothstep(active.x,active.y,progress)

static func point_at(line: PackedVector2Array,t: float) -> Vector2:
	var at := clampf(t,0.0,1.0)*(line.size()-1)
	var i := mini(floori(at),line.size()-2)
	return line[i].lerp(line[i+1],at-i)

static func segments(attack: Dictionary) -> Array[PackedVector2Array]:
	var tracks: Array[PackedVector2Array]=[]
	var reach := float(attack.reach)
	var forward: Vector2=attack.direction*reach
	var flank := forward.orthogonal()
	var origin: Vector2=attack.pos
	match str(attack.signature):
		"forge_gale":
			for side: float in [-1.0,1.0]:
				var side_axis := flank*side
				tracks.append(PackedVector2Array([origin,origin+forward*.26+side_axis*.24,origin+forward*.58,origin+forward*.94-side_axis*.23]))
		"forge_fire":
			var fork := origin+forward*.58
			tracks.append(PackedVector2Array([origin,origin+forward*.22+flank*.018,origin+forward*.41-flank*.022,fork]))
			for side: float in [-1.0,1.0]:
				tracks.append(PackedVector2Array([fork,origin+forward*.74+flank*side*.15,origin+forward*.88+flank*side*.34]))
		"forge_dark":
			var orbit := PackedVector2Array()
			for i in range(25):
				var angle := TAU*i/24.0
				orbit.append(origin+forward*(.48-.48*cos(angle))+flank*(.39*sin(angle)))
			tracks.append(orbit)
	return tracks

## Only the portion covered since the previous simulation tick may deal damage.
static func swept_edges(attack: Dictionary,previous: float,current: float) -> PackedVector2Array:
	var edges := PackedVector2Array()
	var tracks: Array=attack.tracks
	for lane in range(tracks.size()):
		var a := sweep_fraction(attack,lane,previous)
		var b := sweep_fraction(attack,lane,current)
		if b<=a:continue
		var line: PackedVector2Array=tracks[lane]
		var start := point_at(line,a)
		for j in range(floori(a*(line.size()-1))+1,ceili(b*(line.size()-1))):
			edges.append(start)
			edges.append(line[j])
			start=line[j]
		edges.append(start)
		edges.append(point_at(line,b))
	return edges
