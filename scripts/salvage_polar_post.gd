extends RefCounted
## Cast definitions for the polar pilot and moon post courier. Damage is shared by the pieces in a volley.

const KEYS := ["penguin_fan","penguin_snow","penguin_floe","penguin_hail","penguin_aurora","rabbit_letter","rabbit_crescent","rabbit_stamp","rabbit_star","rabbit_orbit"]
# Display name, symbol, ink, pattern, timing, reach and individual first-rank damage.
const SPECS := {
	"penguin_fan":["冰鳍飞刃","鳍",Color("80dcfb"),"扇面散射",1.60,310,26],
	"penguin_snow":["雪球队列","雪",Color("d5f3ff"),"依次滚出雪团，撞击溅射",2.18,330,30],
	"penguin_floe":["漂冰浮标","浮",Color("ffbf79"),"在敌群脚下布设延时冰雷",2.85,310,40],
	"penguin_hail":["极地冰雹","雹",Color("b4bafb"),"从敌群四周向中心落冰",2.10,350,28],
	"penguin_aurora":["极光冰环","环",Color("72f2b8"),"向四周绽开极光晶簇",1.82,250,32],
	"rabbit_letter":["追星航信","信",Color("ffaac4"),"投递会追踪敌人的星信",1.70,395,27],
	"rabbit_crescent":["弦月回邮","月",Color("ffdb93"),"掷出穿过敌群的弦月",2.22,335,34],
	"rabbit_stamp":["月面邮戳","印",Color("ff907d"),"给目标盖下延时爆开的邮戳",2.80,365,39],
	"rabbit_star":["流星邮路","星",Color("ffd37b"),"平行发射流星",1.83,390,28],
	"rabbit_orbit":["环月信标","灯",Color("d5b5ff"),"从身边轮转的信标向敌群开火",1.98,355,33],
}
const MORPHS := {
	"penguin_fan":["冰刃贯穿一个额外目标","扇面加宽，冰刃可贯穿三个额外目标"],
	"penguin_snow":["雪团炸开后减速","变为巨型雪球，溅射范围扩大"],
	"penguin_floe":["冰雷爆开后留下第二次脉冲","脉冲覆盖更大的浮冰"],
	"penguin_hail":["冰雹穿过中心继续飞行","内外两圈冰雹错时合围"],
	"penguin_aurora":["晶簇沿弧线旋转","相邻晶簇反向旋转，可穿过敌群"],
	"rabbit_letter":["信件从两翼追踪不同收件人","每封星信到达时引发小范围星爆"],
	"rabbit_crescent":["月刃沿原路返回，可再次命中","月刃回程前可贯穿三个额外目标"],
	"rabbit_stamp":["落印后再盖一次副章","副章扩大，覆盖敌群后排"],
	"rabbit_star":["流星可贯穿一个额外目标","双列错时发射，多穿透三个目标"],
	"rabbit_orbit":["信标按先后次序追踪目标","弹头抵达时点亮一片月光"],
}
const MECHANIC_NAMES := {
	"penguin_fan":["碎冰穿凿","极冠开屏"],"penguin_snow":["黏雪","雪崩车队"],
	"penguin_floe":["回响冰雷","浮冰群岛"],"penguin_hail":["穿心降雹","双层风眼"],
	"penguin_aurora":["旋光","双螺极昼"],"rabbit_letter":["双翼分拣","满天回执"],
	"rabbit_crescent":["原路回邮","弦月穿梭"],"rabbit_stamp":["二次盖印","叠印满月"],
	"rabbit_star":["贯星快线","双轨星驰"],"rabbit_orbit":["逐灯投递","万盏月灯"],
}
const COUNTS := [2,3,3,4,5,6,7,9]
static var _decks := {}

static func families(role: String) -> Dictionary:
	if _decks.has(role): return _decks[role]
	var deck := {}
	for i in KEYS.size():
		if (i < 5) != (role == "penguin"): continue
		var key: String = KEYS[i]
		var spec: Array = SPECS[key]
		var rows := []
		for tier in 8:
			var rank := tier + 1
			var count: int = COUNTS[tier]
			var seconds := snappedf(float(spec[4]) * (1.0 - tier * 0.033), .01)
			var power := snappedf(float(spec[6]) * (1.0 + tier * .26) / sqrt(float(count) / 2.0), .1)
			var label: String = spec[0] if rank == 1 else "%s · %d" % [spec[0], rank]
			if rank in [4, 8]: label = MECHANIC_NAMES[key][int(rank == 8)]
			var text := "%s。每 %.2f 秒释放 %d 枚，单枚 %.1f 伤害。" % [spec[3],seconds,count,power]
			if rank >= 4: text += str(MORPHS[key][int(rank == 8)]) + "。"
			rows.append([label,text,rank,count,seconds,float(spec[5]) + tier * 8,power,22.0 + tier * 2.5])
		deck[key] = {"name":spec[0],"icon":spec[1],"color":spec[2],"fields":["tier","count","interval","reach","damage","radius"],"ranks":rows,"milestones":[4,8]}
	_decks[role] = deck
	return deck

static func basic(run, target: Dictionary) -> void:
	var ice: bool = run.role_id == "penguin"
	var count := 1 + floori(mini(run.level, 20) / 4.0)
	for i in count:
		# The central round keeps normal damage as the supporting lanes grow around it.
		var lane := ceilf(i / 2.0) * (1.0 if i % 2 else -1.0)
		var direction: Vector2 = run.facing.rotated(lane * (.17 if ice else .22))
		var shot: Dictionary = run._add_bullet(run.player + direction * 16, direction, 410 if ice else 382, run.reach + 26,
			run.damage if i == 0 else run.damage * .40 / (count - 1), 7.0, "penguin_fan" if ice else "rabbit_letter", false)
		if not ice: shot.chase = target.id
		shot.wait = .035 * i

static func cast(run, key: String, stats: Dictionary, targets: Array[Dictionary]) -> void:
	var aim: Vector2 = run._heading(run.player, targets[0].pos)
	var radius := float(stats.radius)
	var reach := float(stats.reach)
	var rank := int(stats.tier)
	var count := int(stats.count)
	var power: float = stats.damage * run.skill_power
	for i in count:
		var target: Dictionary = targets[i % targets.size()]
		var u := (i + .5) / count
		var angle: float = TAU * u + run.active_time * .82
		var ray := Vector2.from_angle(angle)
		var origin: Vector2 = run.player
		var direction := aim
		var params := {}
		var speed := 382.0
		var size := 7.5
		match key:
			"penguin_floe","rabbit_stamp":
				var place: Vector2 = run._inside(target.pos + ray * (radius * .57 if i >= targets.size() else 0.0), 4.0)
				var delay := .26 + .044 * i
				var ice := key == "penguin_floe"
				run._make_zone(key, place, radius * (1.45 if rank == 8 else 1.0), stats.color, power, delay, delay + .12, .35 if ice else .0, {"once":true})
				if rank >= 4:
					run._make_zone(key, place + aim * (0.0 if ice else radius * .5), radius * (1.60 if rank == 8 else .83), stats.color, power * .38, delay + .42, delay + .6, .18 if ice else .0, {"once":true})
				continue
			"penguin_fan":
				direction = aim.rotated((u - .5) * (1.55 if rank == 8 else .89))
				params.pierces = 3 if rank == 8 else int(rank >= 4)
			"penguin_snow":
				origin += aim.orthogonal() * (u - .5) * 42
				params = {"wait":i * .09,"splash":radius * (1.65 if rank == 8 else .9),"slow":.52 if rank >= 4 else .0}
				size = 14 if rank == 8 else 9
				speed = 215.0
			"penguin_hail":
				origin = run._inside(Vector2(target.pos) + ray * (126 if rank == 8 and i % 2 else 68), 3.0)
				direction = run._heading(origin,target.pos)
				params = {"wait":.045 * i,"pierces":int(rank >= 4)}
			"penguin_aurora":
				direction = ray
				params = {"turn":(-.94 if rank == 8 and i % 2 else .94) if rank >= 4 else 0.0,"pierces":int(rank == 8)}
				speed = 247.0
			"rabbit_letter":
				origin += aim.orthogonal() * (u - .5) * (96 if rank >= 4 else 22)
				direction = aim.rotated((u - .5) * 1.32)
				params = {"chase":target.id if rank >= 4 else targets[0].id,"splash":radius if rank == 8 else .0,"wait": .038 * i}
			"rabbit_crescent":
				direction = aim.rotated((u - .5) * 1.0)
				params.pierces = 3 if rank == 8 else 1
				if rank >= 4:
					params.return_distance = reach
					params.retraces = true
				speed = 358.0
			"rabbit_star":
				origin += aim.orthogonal() * (u - .5) * (82 if rank == 8 else 52)
				params = {"wait":i % 2 * .18 if rank == 8 else .0,"pierces":3 if rank == 8 else int(rank >= 4)}
				speed = 515.0
			"rabbit_orbit":
				origin += ray * 57.0
				direction = run._heading(origin, target.pos)
				params = {"wait":i * .06, "splash":radius if rank == 8 else 0.0}
				if rank >= 4: params.chase = target.id
				run._effect("signal_lamp",origin,13.0,.38 + i*.06,stats.color,{"flavor":key})
		var shot: Dictionary = run._add_bullet(origin + direction * 5.0,direction,speed,reach,power,size,key,false)
		shot.merge(params,true)
