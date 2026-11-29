extends RefCounted
## One isolated pet run at the floodgate.

const Barrage := preload("res://scripts/salvage_barrage.gd")
const Cards := preload("res://scripts/salvage_survival_cards.gd")

const BOUNDS := Rect2(58, 65, 1064, 564)
const ARENA_SIZE := Vector2(1180, 694)
const WAVE_LENGTHS := [18.0, 20.0, 20.0, 21.0, 22.0, 22.0, 23.0, 24.0, 24.0, 25.0,
	25.0, 26.0, 27.0, 28.0, 29.0, 30.0, 31.0, 32.0, 33.0, 36.0]
const PLAYER_RADIUS := 13.0
const PolarPost := preload("res://scripts/salvage_polar_post.gd")
const ROLES := {
	"corgi": {"name": "灯塔柯基", "style": "近距压制 · 护航", "attack": "云爪横扫", "description": "自动扫击最近的感染者，近距离能同时打中一群。", "color": Color("#f3af76"),
		"health": 145.0, "speed": 221.0, "damage": 26.0, "interval": 0.62, "reach": 112.0, "regen": 1.25, "guard": 1.0, "knockback": 10.0, "pickup_heal": 0.9, "hurt_delay": 0.70},
	"wisp": {"name": "小幽灵", "style": "远程牵制 · 聚怪", "attack": "磷火弹", "description": "自动向最近的感染者发射灵火，用牵引与连锁技能处理敌群。", "color": Color("#9fc9fa"),
		"health": 130.0, "speed": 225.0, "damage": 29.0, "interval": 0.46, "reach": 375.0, "regen": 2.05, "guard": 0.0, "knockback": 0.0, "pickup_heal": 1.65, "hurt_delay": 0.95},
	"drake": {"name": "小龙", "style": "中距火力 · 炽焰护身", "attack": "三叉火星", "description": "喷出一主两侧的小火星，用燃烧火路和陨星拦截，靠焰鳞护身。", "color": Color("#f9a875"),
		"health": 141.0, "speed": 218.0, "damage": 37.0, "interval": 0.51, "reach": 306.0, "regen": 1.8, "guard": 1.5, "knockback": 0.0, "pickup_heal": 1.25, "hurt_delay": 0.84},
	"octopus": {"name": "毛帽章鱼", "style": "远距控场 · 尾流走位", "attack": "墨珠泡", "description": "射出能爆开并减速的墨泡，用墨池牵引敌群，踩着尾流加速脱身。", "color": Color("#c5a9f1"),
		"health": 137.0, "speed": 224.0, "damage": 29.0, "interval": 0.54, "reach": 347.0, "regen": 1.8, "guard": 0.0, "knockback": 0.0, "pickup_heal": 1.45, "hurt_delay": 0.90},
	"penguin": {"name":"围巾企鹅","style":"中距冰阵 · 分流","attack":"冰鳍投掷","description":"把敌群引过浮冰雷，再用冰刃和环阵围住退路。","color":Color("#90dce9"),
		"health":145.0,"speed":218.0,"damage":32.0,"interval":.47,"reach":310.0,"regen":1.80,"guard":1.0,"knockback":0.0,"pickup_heal":1.35,"hurt_delay":.85},
	"moon_rabbit": {"name":"月邮兔","style":"追踪连射 · 游走","attack":"星封投递","description":"星信会转弯追敌。移动中铺设邮路，让回程月刃再打一次。","color":Color("#eeb9dc"),
		"health":130.0,"speed":233.0,"damage":29.0,"interval":.44,"reach":371.0,"regen":1.80,"guard":.0,"knockback":0.0,"pickup_heal":1.5,"hurt_delay":.89},
}
const DIFFICULTIES := [
	{"name": "静潮", "health": 1.00, "damage": 1.00, "pressure": 1.00, "color": Color("#9bdac0"), "description": "感染者按常规节奏入场，适合熟悉飞行和技能组合。"},
	{"name": "涨潮", "health": 1.06, "damage": 1.04, "pressure": 1.04, "color": Color("#84cae3"), "description": "感染者更耐打，封锁路线的速度加快。"},
	{"name": "逆潮", "health": 1.14, "damage": 1.09, "pressure": 1.08, "color": Color("#aeaef7"), "description": "持续作战压力增加，需要兼顾清群和保命。"},
	{"name": "狂潮", "health": 1.23, "damage": 1.15, "pressure": 1.13, "color": Color("#eea775"), "description": "敌群来得更密，深层变种的技能间隔更短。"},
	{"name": "深潮", "health": 1.34, "damage": 1.23, "pressure": 1.19, "color": Color("#ef8594"), "description": "高密度感染者和更强攻击，需要充分利用技能覆盖。"},
	{"name": "灭潮", "health": 1.48, "damage": 1.33, "pressure": 1.26, "color": Color("#ffca71"), "description": "最密集的敌潮，最后一层的首领也更强。"},
]
const DEEP_VARIANTS: Array[String] = [
	"depth_flame", "depth_frost", "depth_wolf", "depth_pumpkin", "depth_blink",
	"depth_yeti", "depth_bomber", "depth_vampire", "depth_dirge", "ghost",
]
const BOSS_NAME := "灯塔吞潮兽"
# Health, movement, contact damage, collision radius, mote value and effect color.
const ENEMIES := {
	"zombie": [28.0, 73.0, 10.0, 14.0, 1, Color("#98bc7d")],
	"runner": [24.0, 120.0, 13.0, 12.0, 2, Color("#efb58a")],
	"spitter": [41.0, 73.0, 13.0, 16.0, 3, Color("#acd283")],
	"brute": [84.0, 56.0, 20.0, 21.0, 5, Color("#b7a6e4")],
	"depth_flame": [51.0, 76.0, 18.0, 16.0, 4, Color("#ff8d5c")],
	"depth_frost": [50.0, 75.0, 15.0, 16.0, 4, Color("#92deff")],
	"depth_wolf": [36.0, 144.0, 22.0, 14.0, 4, Color("#df986c")],
	"depth_pumpkin": [93.0, 63.0, 19.0, 21.0, 5, Color("#ffab58")],
	"depth_blink": [48.0, 98.0, 17.0, 15.0, 4, Color("#c3a5ff")],
	"depth_yeti": [88.0, 58.0, 19.0, 20.0, 5, Color("#c4eaf4")],
	"depth_bomber": [59.0, 72.0, 23.0, 17.0, 5, Color("#ff906f")],
	"depth_vampire": [65.0, 107.0, 19.0, 16.0, 5, Color("#ee8eaa")],
	"depth_dirge": [58.0, 75.0, 16.0, 16.0, 5, Color("#cc9cff")],
	"ghost": [48.0, 94.0, 17.0, 15.0, 5, Color("#c3d9ff")],
	"boss": [3800.0, 85.0, 25.0, 35.0, 12, Color("#f6a8dc")],
}
const SPECIAL_RANGES := {
	"spitter": 330.0, "depth_flame": 195.0, "depth_frost": 340.0, "depth_wolf": 260.0,
	"depth_pumpkin": 125.0, "depth_blink": 330.0, "depth_yeti": 350.0, "depth_bomber": 345.0,
	"depth_vampire": 245.0, "depth_dirge": 1000.0, "boss": 1200.0,
}

var phase := "select"
var role_id := "corgi"
var difficulty := 0
var wave := 0
var level := 0
var wave_left := 0.0
var elapsed := 0.0
var active_time := 0.0
var kills := 0
var recovered := 0
var currency := 0
var player := ARENA_SIZE * 0.5
var facing := Vector2.DOWN
var travel := Vector2.ZERO
var health := 1.0
var max_health := 1.0
var speed := 1.0
var damage := 1.0
var interval := 1.0
var reach := 1.0
var regen := 0.0
var guard := 0.0
var magnet := 65.0
var knockback := 0.0
var pickup_heal := 0.70
var skill_power := 1.0
var skill_haste := 0.0
var hurt_cooldown := 0.0
var fire_cooldown := 0.0
var spawn_in := 0.0
var boss_alive := false
var offers: Array[Dictionary] = []
var skills: Dictionary = {}
var common: Dictionary = {}
var enemies: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var salvage: Array[Dictionary] = []
var visuals: Array[Dictionary] = []
var cues: Array[String] = []
var rng := RandomNumberGenerator.new()

var _enemy_serial := 0
var _pressure := 1.0
var _status_slow := 0.0
var _skill_timers: Dictionary = {}
var _zones: Array[Dictionary] = []
var _followup_claw: Dictionary = {}
var _heat_armor: Dictionary = {}
var _current_left := 0.0
var _current_speed := 0.0
var _roster: Array[String] = []
var _hurt_streak := 0
var _since_hurt := 0.0

static func roster_for_wave(floor: int) -> Array[String]:
	var roster: Array[String] = ["zombie"]
	if floor >= 2:
		roster.append("runner")
	if floor >= 3:
		roster.append("spitter")
	if floor >= 5:
		roster.append("brute")
	for index in clampi(floor - 10, 0, DEEP_VARIANTS.size()):
		roster.append(DEEP_VARIANTS[index])
	return roster

func start(id: String, difficulty_index: int = 0, seed_value: int = 0) -> bool:
	if not ROLES.has(id) or difficulty_index < 0 or difficulty_index >= DIFFICULTIES.size():
		return false
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	role_id = id
	difficulty = difficulty_index
	_pressure = DIFFICULTIES[difficulty].pressure
	var role: Dictionary = ROLES[role_id]
	max_health = role.health
	health = max_health
	speed = role.speed
	damage = role.damage
	interval = role.interval
	reach = role.reach
	regen = role.regen
	guard = role.guard
	magnet = 65.0
	knockback = role.knockback
	pickup_heal = role.pickup_heal
	skill_power = 1.0
	skill_haste = 0.0
	wave = 1
	level = 0
	wave_left = 0.0
	active_time = 0.0
	elapsed = 0.0
	kills = 0
	recovered = 0
	currency = 0
	_enemy_serial = 0
	boss_alive = false
	skills.clear()
	common.clear()
	_reset_field()
	_offer_level()
	return true

func select_card(id: String) -> bool:
	if phase != "upgrade":
		return false
	for card in offers:
		if card.id != id:
			continue
		Cards.apply_card(self, card)
		level += 1
		offers.clear()
		_begin_wave()
		return true
	return false

func _offer_level() -> void:
	phase = "upgrade"
	offers = Cards.offers(role_id, skills, common, rng)

func _begin_wave() -> void:
	phase = "wave"
	wave_left = WAVE_LENGTHS[wave - 1]
	active_time = 0.0
	_reset_field()
	_roster = roster_for_wave(wave)
	if wave > 10:
		spawn(DEEP_VARIANTS[wave - 11], _random_gate())
	if wave == WAVE_LENGTHS.size():
		boss_alive = true
		spawn("boss", Vector2(590.0, 111.0))

func _reset_field() -> void:
	player = BOUNDS.get_center()
	facing = Vector2.DOWN
	travel = Vector2.ZERO
	hurt_cooldown = 0.0
	fire_cooldown = 0.0
	spawn_in = 0.40
	_status_slow = 0.0
	_hurt_streak = 0
	_since_hurt = 0.0
	_skill_timers.clear()
	enemies.clear()
	bullets.clear()
	salvage.clear()
	visuals.clear()
	cues.clear()
	_zones.clear()
	_followup_claw.clear()
	_heat_armor.clear()
	_current_left = 0.0
	_current_speed = 0.0

func tick(dt: float, move: Vector2) -> void:
	if phase != "wave" or not is_finite(dt) or dt <= 0.0:
		return
	cues.clear()
	var remaining := minf(dt, 0.20)
	while remaining > 0.00001 and phase == "wave":
		var step := minf(remaining, 1.0 / 30.0)
		_tick_step(step, move)
		remaining -= step

func _tick_step(dt: float, move: Vector2) -> void:
	active_time += dt
	elapsed += dt
	wave_left = maxf(0.0, wave_left - dt)
	hurt_cooldown = maxf(0.0, hurt_cooldown - dt)
	_status_slow = maxf(0.0, _status_slow - dt)
	_current_left = maxf(0.0, _current_left - dt)
	if not _heat_armor.is_empty():
		_heat_armor.left = float(_heat_armor.left) - dt
		if float(_heat_armor.left) <= 0.0:
			_heat_armor.clear()
	_since_hurt += dt
	if _since_hurt >= 3.0:
		_hurt_streak = 0
	health = minf(max_health, health + regen * dt)
	travel = move.limit_length()
	if not travel.is_zero_approx():
		facing = travel.normalized()
	var movement_rate := 0.66 if _status_slow > 0.0 else 1.0
	if _current_left > 0.0:
		movement_rate *= 1.0 + _current_speed
	player = _inside(player + travel * speed * movement_rate * dt, PLAYER_RADIUS)
	_advance_visuals(dt)
	_collect_salvage(dt)
	_tick_spawns(dt)
	_tick_enemies(dt)
	if phase != "wave":
		return
	_tick_bullets(dt)
	if phase != "wave":
		return
	_tick_zones(dt)
	if phase != "wave":
		return
	_attack(dt)
	_tick_skills(dt)
	_remove_defeated()
	if wave_left > 0.0 or boss_alive:
		return
	if wave == WAVE_LENGTHS.size():
		phase = "victory"
		return
	var recovery := lerpf(0.54, 0.42, float(difficulty) / float(DIFFICULTIES.size() - 1))
	health = minf(max_health, health + max_health * recovery + 8.0)
	wave += 1
	_offer_level()

func _inside(at: Vector2, radius: float) -> Vector2:
	return at.clamp(BOUNDS.position + Vector2.ONE * radius, BOUNDS.end - Vector2.ONE * radius)

func _tick_spawns(dt: float) -> void:
	if wave_left <= 0.0:
		return
	spawn_in -= dt
	if spawn_in > 0.0:
		return
	var group := 1 + int(wave >= 4 and rng.randf() < 0.38) + int(wave >= 10 and rng.randf() < 0.44)
	var delay := maxf(0.43, 1.34 - wave * 0.036) * rng.randf_range(0.82, 1.19) / _pressure
	spawn_in += delay * (1.45 if boss_alive else 1.0)
	for index in group:
		if enemies.size() >= 65:
			return
		spawn(_roll_enemy(), _random_gate())

func _roll_enemy() -> String:
	var deep_count := maxi(0, wave - 10)
	if deep_count > 0 and rng.randf() < 0.27 + 0.042 * (deep_count - 1):
		if rng.randf() < 0.23:
			return DEEP_VARIANTS[deep_count - 1]
		return DEEP_VARIANTS[rng.randi_range(0, deep_count - 1)]
	var roll := rng.randf()
	if wave >= 5 and roll < 0.15:
		return "brute"
	if wave >= 3 and roll < 0.29:
		return "spitter"
	if wave >= 2 and roll < 0.61:
		return "runner"
	return _roster[0]

func _random_gate() -> Vector2:
	var gates := [
		Vector2(BOUNDS.position.x + 26.0, rng.randf_range(110.0, 586.0)),
		Vector2(BOUNDS.end.x - 26.0, rng.randf_range(110.0, 586.0)),
		Vector2(rng.randf_range(100.0, 1075.0), BOUNDS.position.y + 27.0),
		Vector2(rng.randf_range(100.0, 1075.0), BOUNDS.end.y - 27.0),
	]
	var choices := gates.filter(func(point: Vector2) -> bool: return point.distance_squared_to(player) > 200.0 * 200.0)
	if choices.is_empty():
		choices = gates
	return choices[rng.randi_range(0, choices.size() - 1)]

func spawn(kind: String, at: Vector2) -> void:
	if not ENEMIES.has(kind):
		return
	var spec: Array = ENEMIES[kind]
	var scaling: Dictionary = DIFFICULTIES[difficulty]
	var growth := 1.0 + maxi(0, wave - 1) * 0.080 if kind != "boss" else 1.0
	var max_hp := float(spec[0]) * growth * float(scaling.health)
	var hit := (float(spec[2]) + maxi(0, wave - 1) * 0.47) * float(scaling.damage)
	_enemy_serial += 1
	enemies.append({
		"id": _enemy_serial, "kind": kind, "name": BOSS_NAME if kind == "boss" else "",
		"pos": _inside(at, float(spec[3])), "facing": Vector2.DOWN,
		"health": max_hp, "max_health": max_hp, "pace": float(spec[1]) + 1.04 * maxi(0, wave),
		"damage": hit, "radius": spec[3], "reward": spec[4], "color": spec[5],
		"shot": rng.randf_range(1.1, 2.25), "warning": 0.0, "aim": Vector2.DOWN, "flash": 0.0,
		"target": at, "sequence": 0, "age": 0.0, "phased": false, "buff": 0.0, "slow": 0.0, "slow_left": 0.0,
		"dash": 0.0, "dash_rate": 1.0, "dash_aim": Vector2.DOWN, "dash_hit": false,
	})

func _tick_enemies(dt: float) -> void:
	for index in enemies.size():
		var enemy := enemies[index]
		if float(enemy.health) <= 0.0:
			continue
		var at: Vector2 = enemy.pos
		var direction := at.direction_to(player)
		var distance := at.distance_to(player)
		var kind: String = enemy.kind
		enemy.age = float(enemy.age) + dt
		enemy.flash = maxf(0.0, float(enemy.flash) - dt)
		enemy.buff = maxf(0.0, float(enemy.buff) - dt)
		enemy.slow_left = maxf(0.0, float(enemy.slow_left) - dt)
		enemy.phased = kind == "ghost" and fmod(float(enemy.age), 3.6) >= 2.55
		enemy.facing = direction
		var movement := direction
		var keep_distance := _keep_distance(kind)
		if keep_distance > 0.0 and distance < keep_distance + 35.0:
			movement = -direction if distance < keep_distance else Vector2.ZERO
		var rate: float = 1.20 if float(enemy.buff) > 0.0 else 1.0
		if float(enemy.slow_left) > 0.0:
			rate *= 1.0 - float(enemy.slow)
		if float(enemy.warning) > 0.0:
			rate *= 0.0 if kind == "depth_pumpkin" else 0.30
		if float(enemy.dash) > 0.0:
			movement = enemy.dash_aim
			rate = enemy.dash_rate
			enemy.dash = maxf(0.0, float(enemy.dash) - dt)
		var separation := _separation(index, at)
		enemy.pos = _inside(at + (movement * rate + separation) * float(enemy.pace) * dt, enemy.radius)
		var contact := float(enemy.radius) + PLAYER_RADIUS - 2.0
		if not enemy.phased and _touches_segment(player, at, enemy.pos, contact):
			var dealt := _hurt(float(enemy.damage))
			if kind == "depth_vampire" and dealt and float(enemy.dash) > 0.0 and not enemy.dash_hit:
				enemy.dash_hit = true
				enemy.health = minf(float(enemy.max_health), float(enemy.health) + float(enemy.max_health) * 0.18)
				_effect("pulse", enemy.pos, enemy.radius + 8.0, 0.36, enemy.color, {"flavor": kind})
			if phase != "wave":
				return
		if SPECIAL_RANGES.has(kind):
			_tick_enemy_attack(enemy, distance, dt)
			if phase != "wave":
				return

func _keep_distance(kind: String) -> float:
	match kind:
		"spitter", "depth_frost", "depth_yeti", "depth_dirge":
			return 175.0
		"depth_flame", "depth_bomber":
			return 115.0
		_:
			return 0.0

func _separation(index: int, at: Vector2) -> Vector2:
	var separation := Vector2.ZERO
	for other_index in enemies.size():
		if index == other_index or float(enemies[other_index].health) <= 0.0:
			continue
		var near: Vector2 = at - Vector2(enemies[other_index].pos)
		var squared := near.length_squared()
		if squared > 0.01 and squared < 34.0 * 34.0:
			separation += near / 34.0 * (1.0 - squared / (34.0 * 34.0))
	return separation.limit_length(0.50)

func _tick_enemy_attack(enemy: Dictionary, distance: float, dt: float) -> void:
	if float(enemy.warning) > 0.0:
		enemy.warning = maxf(0.0, float(enemy.warning) - dt)
		if float(enemy.warning) == 0.0:
			_release_enemy_attack(enemy)
		return
	if float(enemy.dash) > 0.0:
		return
	var buff := 1.20 if float(enemy.buff) > 0.0 else 1.0
	enemy.shot = float(enemy.shot) - dt * buff
	if float(enemy.shot) > 0.0 or distance > float(SPECIAL_RANGES[enemy.kind]):
		return
	enemy.aim = enemy.facing
	if Vector2(enemy.aim).is_zero_approx():
		enemy.aim = Vector2.DOWN
	enemy.target = player
	if enemy.kind == "depth_blink":
		enemy.target = _inside(player + Vector2(enemy.aim) * 27.0, enemy.radius)
	enemy.sequence = int(enemy.sequence) + 1
	enemy.warning = _warn_duration(enemy.kind)
	_draw_enemy_warning(enemy)

func _warn_duration(kind: String) -> float:
	match kind:
		"boss":
			return 0.82
		"depth_pumpkin", "depth_bomber", "depth_blink":
			return 0.82
		"depth_wolf", "depth_vampire", "depth_yeti":
			return 0.68
		_:
			return 0.56

func _draw_enemy_warning(enemy: Dictionary) -> void:
	var kind: String = enemy.kind
	var info := {"dir": enemy.aim, "flavor": kind}
	var at: Vector2 = enemy.pos
	var radius := float(enemy.radius) + 7.0
	match kind:
		"depth_wolf", "depth_vampire":
			info["end"] = at + Vector2(enemy.aim) * 162.0
			radius = 22.0
		"depth_flame":
			info["angle"] = 0.43
			radius = 181.0
		"depth_pumpkin":
			radius = 86.0
		"depth_blink":
			at = enemy.target
			radius = 36.0
		"depth_bomber":
			at = enemy.target
			radius = 83.0
		"depth_dirge":
			radius = 185.0
		"boss":
			match int(enemy.sequence) % 3:
				0:
					radius = 105.0
				1:
					info["angle"] = 0.62
					radius = 205.0
				2:
					at = enemy.target
					radius = 99.0
	_effect("warning", at, radius, enemy.warning, enemy.color, info)

func _release_enemy_attack(enemy: Dictionary) -> void:
	var direction: Vector2 = enemy.aim
	var at: Vector2 = enemy.pos
	var kind: String = enemy.kind
	var cooldown := 3.3
	match kind:
		"spitter":
			_enemy_bullet(enemy, direction, 218.0, "toxin", 0.78, 5.0)
		"depth_flame":
			for index in range(-2, 3):
				_enemy_bullet(enemy, direction.rotated(float(index) * 0.20), 282.0, "flame", 0.84, 8.0, 248.0)
		"depth_frost":
			for index in range(-1, 2):
				_enemy_bullet(enemy, direction.rotated(float(index) * 0.17), 250.0, "frost", 0.78, 5.5)
		"depth_wolf":
			_start_enemy_dash(enemy, direction, 0.40, 2.65)
		"depth_pumpkin":
			_damage_player_in_area(enemy, at, 86.0, 0.84)
		"depth_blink":
			enemy.pos = enemy.target
			_effect("line", at, 8.0, 0.30, enemy.color, {"end": enemy.pos, "flavor": kind})
			_damage_player_in_area(enemy, enemy.pos, 36.0, 0.73)
			cooldown = 4.1
		"depth_yeti":
			_enemy_bullet(enemy, direction, 155.0, "snowball", 0.88, 8.0, 525.0)
		"depth_bomber":
			_damage_player_in_area(enemy, enemy.target, 83.0, 1.15)
		"depth_vampire":
			_start_enemy_dash(enemy, direction, 0.55, 2.7)
		"depth_dirge":
			for target in enemies:
				if int(target.id) != int(enemy.id) and target.kind != "boss" and at.distance_squared_to(target.pos) <= 185.0 * 185.0:
					target.buff = 3.4
			_effect("pulse", at, 185.0, 0.66, enemy.color, {"flavor": kind})
			cooldown = 4.6
		"boss":
			_release_boss_attack(enemy, direction)
			cooldown = 2.35
	enemy.shot = cooldown * rng.randf_range(0.90, 1.14) / _pressure

func _start_enemy_dash(enemy: Dictionary, direction: Vector2, duration: float, rate: float) -> void:
	enemy.dash_aim = direction
	enemy.dash = duration
	enemy.dash_rate = rate
	enemy.dash_hit = false
	_effect("line", enemy.pos, 14.0, duration, enemy.color,
		{"end": Vector2(enemy.pos) + direction * 162.0, "flavor": enemy.kind})

func _release_boss_attack(enemy: Dictionary, direction: Vector2) -> void:
	var stronger := float(enemy.health) < float(enemy.max_health) * 0.45
	match int(enemy.sequence) % 3:
		0:
			var count := 22 if stronger else 17
			for index in range(2, count - 1):
				_enemy_bullet(enemy, direction.rotated(TAU * float(index) / float(count)), 221.0, "boss", 0.70, 7.0, 920.0)
			_effect("ring", enemy.pos, 91.0, 0.53, enemy.color, {"flavor": "boss"})
		1:
			var extent := 4 if stronger else 3
			for index in range(-extent, extent + 1):
				_enemy_bullet(enemy, direction.rotated(float(index) * 0.16), 302.0, "boss", 0.76, 7.5, 1100.0)
		2:
			_damage_player_in_area(enemy, enemy.target, 99.0, 0.90)
			if stronger:
				for index in range(-1, 2):
					_enemy_bullet(enemy, direction.rotated(float(index) * 0.31), 259.0, "boss", 0.69, 7.0, 920.0)
	cues.append("boss")

func _damage_player_in_area(enemy: Dictionary, at: Vector2, radius: float, scale: float) -> void:
	if player.distance_squared_to(at) <= pow(radius + PLAYER_RADIUS, 2.0):
		_hurt(float(enemy.damage) * scale)
	_effect("pulse", at, radius, 0.47, enemy.color, {"flavor": enemy.kind})

func _enemy_bullet(enemy: Dictionary, direction: Vector2, velocity: float, kind: String, power: float, radius: float, distance: float = 820.0) -> void:
	var start := Vector2(enemy.pos) + direction * float(enemy.radius)
	_add_bullet(start, direction, velocity, distance, float(enemy.damage) * power, radius, kind, true)

func _attack(dt: float) -> void:
	fire_cooldown -= dt
	if fire_cooldown > 0.0:
		return
	var targets := _near_targets(player, reach, 1)
	if targets.is_empty():
		return
	facing = _heading(player, targets[0].pos)
	fire_cooldown = maxf(0.15, interval)
	var tint: Color = ROLES[role_id].color
	match role_id:
		"corgi":
			_cone(player, facing, reach, 0.94, damage, knockback, "paw", tint)
		"drake":
			_add_bullet(player + facing * 12.0, facing, 615.0, reach + 20.0, damage * 0.76, 6.2, "drake_spark", false)
			for side in [-1.0, 1.0]:
				var direction := facing.rotated(side * 0.24)
				_add_bullet(player + direction * 13.0, direction, 520.0, reach * 0.86, damage * 0.29, 4.2, "drake_spark", false)
		"octopus":
			var shot := _add_bullet(player + facing * 12.0, facing, 545.0, reach + 20.0, damage, 6.2, "octopus_ink", false)
			shot.merge({"splash": 24.0, "slow": 0.18})
		"penguin","moon_rabbit":
			PolarPost.basic(self,targets[0])
		_:
			_add_bullet(player + facing * 12.0, facing, 660.0, reach + 20.0, damage, 5.0, "soul", false)
	Barrage.basic_volley(self)
	cues.append("attack")

func _tick_skills(dt: float) -> void:
	if not _followup_claw.is_empty():
		_followup_claw.left = float(_followup_claw.left) - dt
		if float(_followup_claw.left) <= 0.0:
			var second := _followup_claw
			_followup_claw = {}
			_line_strike(player, player + Vector2(second.dir) * float(second.reach), second.radius,
				second.damage, second.count, "corgi_dash_echo", second.color, second.shove)
			cues.append("skill")
	for skill_id in skills:
		var family: String = skill_id
		var timer := float(_skill_timers.get(family, 0.0)) - dt
		_skill_timers[family] = timer
		if timer > 0.0:
			continue
		var stats := Cards.skill_at(role_id, family, int(skills[family]))
		if stats.is_empty():
			continue
		var cast_reach := float(stats.get("reach", stats.get("radius", reach)))
		var targets := _near_targets(player, cast_reach, maxi(1, int(stats.get("count", 1))))
		var self_cast := family in ["drake_scale", "octopus_current"] or (family == "corgi_bell" and health < max_health)
		if targets.is_empty() and not self_cast:
			continue
		_cast_skill(family, stats, targets)
		Barrage.skill_volley(self, family, int(skills[family]), stats, targets)
		_skill_timers[family] = maxf(0.22, float(stats.interval) / (1.0 + skill_haste))
		cues.append("skill")

func _cast_skill(family: String, stats: Dictionary, targets: Array[Dictionary]) -> void:
	if PolarPost.SPECS.has(family):
		PolarPost.cast(self,family,stats,targets)
		return
	var at: Vector2 = player if targets.is_empty() else targets[0].pos
	var direction := _heading(player, at)
	var power := float(stats.damage) * skill_power
	var radius := float(stats.get("radius", 0.0))
	var distance := float(stats.get("reach", 0.0))
	var count := int(stats.get("count", 1))
	var shove := float(stats.get("knockback", 0.0))
	var tint: Color = Cards.families(role_id)[family].color
	match family:
		"corgi_bark":
			_cone(player, direction, distance, 0.91, power, shove, family, tint)
		"corgi_dash":
			var end := player + direction * distance
			if stats.second:
				power *= 0.72
				_followup_claw = {"left": 0.18, "dir": direction, "reach": distance, "radius": radius,
					"damage": power, "count": count, "color": tint.lightened(0.23), "shove": shove}
			_line_strike(player, end, radius, power, count, family, tint, shove)
		"corgi_biscuit":
			for target in targets:
				_make_zone(family, target.pos, radius, tint, power, 0.43, 0.65)
		"corgi_orbit":
			_effect("ring", player, distance, 0.35, tint, {"flavor": family})
			for target in targets:
				_damage_enemy(target, power, player.direction_to(target.pos), shove)
		"corgi_bell":
			_hurt_enemies_in_area(player, radius, power)
			health = minf(max_health, health + float(stats.get("heal", 0.0)))
			_effect("ring", player, radius, 0.53, tint, {"flavor": family})
		"wisp_ember":
			_effect("pet_cast", player, 30.0, 0.32, tint, {"flavor": family, "dir": direction})
			for target in targets:
				var heading := _heading(player, target.pos)
				var shot := _add_bullet(player + heading * 10.0, heading, 490.0, distance + 48.0, power, 6.0, "ember", false)
				shot["splash"] = radius
				shot["chase"] = target.id
		"wisp_chain":
			var last := _cast_chain(targets[0], power, radius, count, tint)
			if int(skills[family]) == 8:
				_hurt_enemies_in_area(last, 72.0, power * 0.25)
				_effect("pulse", last, 72.0, 0.48, tint, {"flavor": "wisp_chain_echo"})
		"wisp_mist":
			_make_zone(family, at, radius, tint, power, 0.0, float(stats.duration), float(stats.slow))
		"wisp_echo":
			var end := _inside(player + direction * distance, 1.0)
			var length := player.distance_to(end)
			if length < 5.0:
				return
			var shot := _add_bullet(player, _heading(player, end), 565.0, length, power, 9.0, "echo", false)
			shot["return_distance"] = length
			shot["pierces"] = count - 1
			_effect("line", player, 10.0, 0.23, tint, {"end": end, "flavor": family})
		"wisp_lantern":
			_hurt_enemies_in_area(at, radius, power, shove)
			_effect("pulse", at, radius, 0.52, tint, {"flavor": family})
		"drake_meteor":
			for target in targets:
				_make_zone(family, target.pos, radius, tint, power, 0.54, 0.63, 0.0,
					{"once": true, "aftershock": bool(stats.aftershock)})
		"drake_hearth":
			for lane in int(stats.lanes):
				var heading := direction if int(stats.lanes) == 1 else direction.rotated(-0.34 if lane == 0 else 0.34)
				for step: float in [0.27, 0.57, 0.88]:
					var patch := _inside(player + heading * distance * step, 1.0)
					_make_zone(family, patch, radius, tint, power, 0.12, float(stats.duration), float(stats.slow))
				_effect("line", player, 10.0, 0.38, tint, {"end": player + heading * distance, "flavor": family})
		"drake_halo":
			_hurt_enemies_in_area(player, radius, power, -shove)
			_effect("ring", player, radius, 0.48, tint, {"flavor": family})
			if stats.aftershock:
				_make_zone(family, player, radius * 1.20, tint.lightened(0.2), power * 0.25, 0.24, 0.30, 0.0,
					{"once": true, "inner_radius": radius * 0.72})
		"drake_scale":
			_heat_armor = {"left": float(stats.duration), "guard": float(stats.guard_rate), "shove": shove,
				"power": power, "radius": radius, "color": tint}
			_effect("pet_aura", player, 34.0, float(stats.duration), tint, {"flavor": family})
		"drake_comet":
			_effect("pet_cast", player, 30.0, 0.32, tint, {"flavor": family, "dir": direction})
			for target in targets:
				var heading := _heading(player, target.pos)
				var shot := _add_bullet(player + heading * 10.0, heading, 610.0, distance + 45.0,
					power * (0.78 if count > 1 else 1.0), 8.8, "drake_comet", false)
				shot.merge({"pierces": int(stats.pierces), "splinters": int(stats.splinters)}, true)
		"octopus_net":
			for index in targets.size():
				var scale_factor := 1.0 if index == 0 else 0.70
				_make_zone(family, targets[index].pos, radius * scale_factor, tint, power * scale_factor, 0.0,
					float(stats.duration), float(stats.slow), {"pull": shove})
		"octopus_buoys":
			for target in targets:
				_make_zone(family, target.pos, radius, tint, power * (0.80 if count > 1 else 1.0), 0.38, 0.50, 0.0,
					{"once": true, "splinters": int(stats.splinters)})
		"octopus_tentacle":
			for lane in int(stats.lanes):
				var side := Vector2.ZERO if int(stats.lanes) == 1 else direction.orthogonal() * (63.0 if lane == 0 else -63.0)
				_line_strike(player + side, player + direction * distance, radius,
					power * (0.64 if int(stats.lanes) > 1 else 1.0), count, family, tint, shove)
		"octopus_current":
			_current_left = float(stats.duration)
			_current_speed = float(stats.move_bonus)
			_effect("pet_aura", player, 32.0, _current_left, tint, {"flavor": family})
			if float(stats.slow) > 0.0:
				var wake := _inside(player - facing * radius * 0.39, 1.0)
				_make_zone(family, wake, radius, tint, power, 0.0, 1.22, float(stats.slow))
		"octopus_bubble":
			_effect("pet_cast", player, 30.0, 0.32, tint, {"flavor": family, "dir": direction})
			for target in targets:
				var heading := _heading(player, target.pos)
				var shot := _add_bullet(player + heading * 10.0, heading, 438.0, distance + 56.0,
					power * (0.83 if count > 1 else 1.0), 8.5, "octopus_bubble", false)
				shot.merge({"chase": int(target.id), "splash": radius, "splinters": int(stats.splinters)})

func _cast_chain(first: Dictionary, power: float, bounce: float, count: int, tint: Color) -> Vector2:
	var struck: Array[int] = []
	var current: Dictionary = first
	var start := player
	for index in count:
		if current.is_empty():
			break
		var end: Vector2 = current.pos
		_effect("line", start, 7.0, 0.24, tint, {"end": end, "flavor": "wisp_chain"})
		_damage_enemy(current, power, _heading(start, end), 0.0)
		struck.append(int(current.id))
		start = end
		var next := _near_targets(end, bounce, 1, struck)
		current = {} if next.is_empty() else next[0]
	return start

func _cone(at: Vector2, direction: Vector2, distance: float, angle: float, power: float, shove: float, flavor: String, tint: Color) -> void:
	_effect("cone", at, distance, 0.23, tint, {"dir": direction, "angle": angle, "flavor": flavor})
	for enemy in enemies:
		var diff: Vector2 = enemy.pos - at
		if diff.length_squared() > pow(distance + float(enemy.radius), 2.0):
			continue
		if diff.length_squared() <= 30.0 * 30.0 or absf(direction.angle_to(diff)) <= angle:
			_damage_enemy(enemy, power, diff.normalized(), shove)

func _line_strike(start: Vector2, end: Vector2, width: float, power: float, count: int, flavor: String, tint: Color, shove: float) -> void:
	_effect("line", start, width, 0.32, tint, {"end": end, "flavor": flavor})
	var targets: Array[Dictionary] = []
	for enemy in enemies:
		if _targetable(enemy) and _touches_segment(enemy.pos, start, end, width + float(enemy.radius)):
			targets.append(enemy)
	targets.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return start.distance_squared_to(left.pos) < start.distance_squared_to(right.pos))
	for index in mini(count, targets.size()):
		_damage_enemy(targets[index], power, _heading(start, end), shove)

func _near_targets(at: Vector2, distance: float, count: int, excluded: Array[int] = []) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for enemy in enemies:
		if not _targetable(enemy) or int(enemy.id) in excluded:
			continue
		var radius := distance + float(enemy.radius)
		if at.distance_squared_to(enemy.pos) <= radius * radius:
			found.append(enemy)
	found.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return at.distance_squared_to(left.pos) < at.distance_squared_to(right.pos))
	if found.size() > count:
		found.resize(count)
	return found

func _targetable(enemy: Dictionary) -> bool:
	return float(enemy.health) > 0.0 and not bool(enemy.phased)

func _heading(at: Vector2, end: Vector2) -> Vector2:
	var heading := at.direction_to(end)
	return facing if heading.is_zero_approx() else heading

func _make_zone(flavor: String, at: Vector2, radius: float, tint: Color, power: float, delay: float, duration: float, slow: float = 0.0, extra: Dictionary = {}) -> void:
	var zone := {"flavor": flavor, "pos": at, "radius": radius, "color": tint, "damage": power,
		"life": duration, "pulse": delay, "slow": slow}
	zone.merge(extra)
	_zones.append(zone)
	_effect("zone", at, radius, duration, tint, {"flavor": flavor})

func _tick_zones(dt: float) -> void:
	for index in range(_zones.size() - 1, -1, -1):
		var zone := _zones[index]
		zone.life = float(zone.life) - dt
		zone.pulse = float(zone.pulse) - dt
		if float(zone.pulse) <= 0.0:
			_hurt_enemies_in_area(zone.pos, zone.radius, zone.damage, float(zone.get("pull", 0.0)), zone.slow,
				float(zone.get("inner_radius", 0.0)))
			if bool(zone.get("once", false)) or zone.flavor == "corgi_biscuit":
				_effect("pulse", zone.pos, zone.radius, 0.34, zone.color, {"flavor": zone.flavor})
				_zones.remove_at(index)
				if bool(zone.get("aftershock", false)):
					_make_zone("drake_meteor_echo", zone.pos, float(zone.radius) * 1.32, zone.color, float(zone.damage) * 0.24,
						0.20, 0.27, 0.0, {"once": true})
				var splinters := int(zone.get("splinters", 0))
				if splinters > 0:
					_spray(zone.pos, Vector2.RIGHT, "octopus_spray", zone.damage, splinters, TAU)
				continue
			zone.pulse = float(zone.pulse) + 0.48
		if float(zone.life) <= 0.0:
			_zones.remove_at(index)

func _hurt_enemies_in_area(at: Vector2, radius: float, power: float, pull: float = 0.0, slow: float = 0.0, inner_radius: float = 0.0) -> void:
	for enemy in enemies:
		var distance := radius + float(enemy.radius)
		var gap := at.distance_squared_to(enemy.pos)
		if not _targetable(enemy) or gap > distance * distance or gap < inner_radius * inner_radius:
			continue
		var position: Vector2 = enemy.pos
		var direction := position.direction_to(at)
		var shove := minf(pull, position.distance_to(at)) if pull >= 0.0 else -pull
		_damage_enemy(enemy, power, direction if pull >= 0.0 else -direction, shove)
		if slow > 0.0:
			enemy.slow = maxf(enemy.slow, slow) if float(enemy.slow_left) > 0.0 else slow
			enemy.slow_left = maxf(enemy.slow_left, 0.58)

func _add_bullet(at: Vector2, direction: Vector2, velocity: float, distance: float, power: float, radius: float, kind: String, hostile: bool) -> Dictionary:
	var shot := {"pos": at, "dir": direction, "speed": velocity, "range": distance, "kind": kind, "hostile": hostile,
		"damage": power, "radius": radius, "pierces": 0, "hits": []}
	bullets.append(shot)
	return shot

func _tick_bullets(dt: float) -> void:
	for index in range(bullets.size() - 1, -1, -1):
		var shot := bullets[index]
		if float(shot.get("wait", 0.0)) > 0.0:
			shot.wait -= dt
			continue
		var origin: Vector2 = shot.pos
		var direction: Vector2 = shot.dir
		if shot.has("turn"): direction = direction.rotated(float(shot.turn) * dt)
		if shot.has("chase"):
			direction = _homing_heading(shot, dt)
		elif shot.kind == "snowball":
			shot.radius = minf(32.0, float(shot.radius) + dt * 12.0)
			direction = direction.slerp(_heading(origin, player), dt * 0.37).normalized()
		var distance := minf(float(shot.speed) * dt, float(shot.range))
		var end := origin + direction * distance
		shot.dir = direction
		shot.pos = end
		shot.range = float(shot.range) - distance
		var spent := false
		if shot.hostile:
			spent = _check_hostile_hit(shot, origin, end)
		else:
			spent = _check_friendly_hit(shot, origin, end)
		if phase != "wave":
			return
		if spent:
			bullets.remove_at(index)
			continue
		if float(shot.range) > 0.0 and BOUNDS.grow(26.0).has_point(end):
			continue
		if shot.has("return_distance"):
			shot.range = shot.return_distance
			shot.dir = -direction
			shot.hits.clear()
			shot.erase("return_distance")
		else:
			if shot.kind == "snowball":
				_effect("pulse", end, shot.radius, 0.28, ENEMIES.depth_yeti[5], {"flavor": "depth_yeti"})
			bullets.remove_at(index)

func _homing_heading(shot: Dictionary, dt: float) -> Vector2:
	var origin: Vector2 = shot.pos
	var direction: Vector2 = shot.dir
	for enemy in enemies:
		if int(enemy.id) == int(shot.chase) and _targetable(enemy):
			return direction.slerp(_heading(origin, enemy.pos), minf(1.0, dt * 12.0)).normalized()
	var targets := _near_targets(origin, minf(shot.range, 120.0), 1)
	if not targets.is_empty():
		shot.chase = targets[0].id
	return direction

func _spray(at: Vector2, direction: Vector2, kind: String, power: float, count: int, spread: float) -> void:
	for index in count:
		var angle := -spread * 0.5 + spread * (float(index) + 0.5) / float(count)
		var heading := direction.rotated(angle)
		_add_bullet(at + heading * 12.0, heading, 420.0, 120.0, power * 0.19, 4.2, kind, false)

func _check_hostile_hit(shot: Dictionary, origin: Vector2, end: Vector2) -> bool:
	if not _touches_segment(player, origin, end, float(shot.radius) + PLAYER_RADIUS):
		return false
	if _hurt(float(shot.damage)) and shot.kind in ["frost", "snowball"]:
		_status_slow = 1.15 if shot.kind == "snowball" else 0.75
	if shot.kind == "snowball":
		_effect("pulse", end, shot.radius, 0.28, ENEMIES.depth_yeti[5], {"flavor": "depth_yeti"})
	return true

func _check_friendly_hit(shot: Dictionary, origin: Vector2, end: Vector2) -> bool:
	var returning: bool = shot.kind == "echo" or bool(shot.get("retraces",false))
	if returning and shot.hits.size() > int(shot.pierces):
		return false
	var touched: Array[Dictionary] = []
	for enemy in enemies:
		if not _targetable(enemy) or enemy.id in shot.hits:
			continue
		if _touches_segment(enemy.pos, origin, end, float(shot.radius) + float(enemy.radius)):
			touched.append(enemy)
	touched.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return origin.distance_squared_to(a.pos) < origin.distance_squared_to(b.pos))
	for enemy in touched:
		var splash := float(shot.get("splash", 0.0))
		if splash > 0.0:
			_hurt_enemies_in_area(enemy.pos, splash, shot.damage, 0.0, float(shot.get("slow", 0.0)))
			if shot.kind != "pet_salvo":
				var tint := Color("#a9d8fb") if shot.kind == "ember" else Color("#9ce9df")
				_effect("burst", enemy.pos, splash, 0.29, tint, {"flavor": shot.kind})
		else:
			_damage_enemy(enemy, shot.damage, shot.dir, 0.0)
		if not shot.hostile and (shot.kind == "pet_salvo" or shot.kind in ["drake_comet", "ember", "echo", "soul", "octopus_bubble", "drake_spark", "octopus_ink", "octopus_spray"]):
			_effect("pet_impact", enemy.pos, float(shot.radius) * 2.05, .23, shot.get("color", ROLES[role_id].color), {"flavor":shot.get("family", shot.kind), "dir":shot.dir})
		if PolarPost.SPECS.has(shot.kind):
			_effect("pet_impact",enemy.pos,float(shot.radius)*2.2,.25,ROLES[role_id].color,{"flavor":shot.kind})
		var splinters := int(shot.get("splinters", 0))
		if splinters > 0 and shot.hits.is_empty():
			var fiery: bool = shot.kind == "drake_comet"
			_spray(enemy.pos, shot.dir, "drake_spark" if fiery else "octopus_spray", shot.damage, splinters,
				1.18 if fiery else TAU)
		shot.hits.append(enemy.id)
		if shot.hits.size() > int(shot.pierces):
			return not returning
	return false

func _touches_segment(point: Vector2, start: Vector2, end: Vector2, radius: float) -> bool:
	return point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, start, end)) <= radius * radius

func _damage_enemy(enemy: Dictionary, power: float, direction: Vector2, shove: float) -> void:
	if not _targetable(enemy):
		return
	var dealt := power
	if enemy.kind == "depth_pumpkin" and float(enemy.warning) <= 0.0:
		dealt *= 0.76
	enemy.health = float(enemy.health) - dealt
	enemy.flash = 0.11
	if shove > 0.0 and enemy.kind != "boss":
		enemy.pos = _inside(Vector2(enemy.pos) + direction * shove, enemy.radius)

func _remove_defeated() -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[index]
		if float(enemy.health) > 0.0:
			continue
		kills += 1
		if enemy.kind == "boss":
			boss_alive = false
		if salvage.size() < 160:
			salvage.append({"pos": enemy.pos, "amount": enemy.reward})
		_effect("defeat", enemy.pos, enemy.radius, 0.33, enemy.color, {"flavor": enemy.kind})
		enemies.remove_at(index)

func _collect_salvage(dt: float) -> void:
	for index in range(salvage.size() - 1, -1, -1):
		var drop := salvage[index]
		var at: Vector2 = drop.pos
		var distance := at.distance_to(player)
		if distance <= 17.0:
			var value := int(drop.amount)
			recovered += value
			currency += value
			health = minf(max_health, health + pickup_heal * sqrt(float(value)))
			salvage.remove_at(index)
		elif distance <= magnet:
			drop.pos = at.move_toward(player, dt * 445.0)

func _effect(kind: String, at: Vector2, radius: float, lifetime: float, tint: Color, info: Dictionary = {}) -> void:
	var effect := {"kind": kind, "pos": at, "radius": radius, "life": lifetime, "max_life": lifetime, "color": tint}
	effect.merge(info)
	visuals.append(effect)

func _advance_visuals(dt: float) -> void:
	for index in range(visuals.size() - 1, -1, -1):
		visuals[index].life = float(visuals[index].life) - dt
		if float(visuals[index].life) <= 0.0:
			visuals.remove_at(index)

func _hurt(power: float) -> bool:
	if hurt_cooldown > 0.0 or phase != "wave":
		return false
	var reduction := maxf(power * 0.30, power - guard)
	if not _heat_armor.is_empty():
		reduction *= 1.0 - float(_heat_armor.guard)
		if float(_heat_armor.shove) > 0.0:
			_hurt_enemies_in_area(player, _heat_armor.radius, _heat_armor.power, -float(_heat_armor.shove))
			_effect("pulse", player, _heat_armor.radius, 0.46, _heat_armor.color, {"flavor": "drake_scale"})
			_heat_armor.shove = 0.0
	health = maxf(0.0, health - reduction)
	_hurt_streak += 1
	_since_hurt = 0.0
	hurt_cooldown = float(ROLES[role_id].hurt_delay) + 0.12 * mini(3, _hurt_streak - 1)
	_effect("hit", player, 24.0, 0.28, Color("#faab9a"))
	cues.append("hurt")
	if health <= 0.0:
		phase = "defeat"
	return true
