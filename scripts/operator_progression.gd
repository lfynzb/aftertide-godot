extends RefCounted

const MATERIALS := {
	"medic":"talent_medic_filter",
	"weichong":"talent_blink_capacitor",
	"monkey":"talent_monkey_seal",
	"dualgun":"talent_dualgun_supply",
	"xuanwu":"talent_xuanwu_plate",
}
const STAT_MATERIALS := {
	"medic":"talent_medic_stat",
	"weichong":"talent_blink_stat",
	"monkey":"talent_monkey_stat",
	"dualgun":"talent_dualgun_stat",
	"xuanwu":"talent_xuanwu_stat",
}
const MAP_OPERATORS := {"dam":"medic","lab":"weichong","harbor":"monkey","hell":"dualgun","heaven":"xuanwu"}
const BOSS_OPERATORS := {"breaker":"medic","frost":"weichong","captain":"monkey","satan":"dualgun","michael":"xuanwu"}
const AWAKENINGS := {
	"medic":{
		"name":"回生烽烟",
		"description":"烟雾获得每秒 6 点基础治疗，治疗烟雾强化后为 10 点。释放 1 秒后，在烟雾内再次按空格收拢烟幕，将剩余治疗立即结算，最多恢复 45 点生命。",
		"challenge_description":"首领挑战中最多立即恢复 30 点生命，并解除霜弹减速。收拢后烟雾结束。",
	},
	"weichong":{
		"name":"相位回航",
		"description":"闪现后 4 秒内，再次按住并松开空格，沿畅通路径返回起点。回航保留闪现次数，获得 0.6 秒无敌。已有更长保护时间会保留。",
		"challenge_description":"首领挑战中回航获得 0.25 秒无敌，已有更长保护时间会保留。",
	},
	"monkey":{
		"name":"斗转身外",
		"description":"分身存活时，再次按空格与 300 距离内、视线畅通的分身交换位置。每次分身可交换一次，分身生命保留，交换后可继续吸引敌人。",
		"challenge_description":"首领挑战中沿用位置交换。交换保留分身可拦截的弹数。",
	},
	"dualgun":{
		"name":"双枪回响",
		"description":"神枪持续期间，连续命中同一目标的第 3 发造成额外 40% 回响伤害。落空或切换目标会重新计数。",
		"challenge_description":"首领挑战中沿用连续命中回响。回响伤害不会再次触发回响。",
	},
	"xuanwu":{
		"name":"玄甲反震",
		"description":"玄甲展开 1 秒后，再按空格消耗剩余护盾，将其 50% 转化为 175 范围的震波，最多造成 450 点伤害并击退周围敌人。",
		"challenge_description":"首领挑战中震波范围为 100，伤害上限为 40，同时清除范围内的普通弹。",
	},
}
const TREES := {
	"medic":{
		"skills":[
			{"name":"烽烟","description":"在当前位置释放持续 7 秒的烟雾。烟内遮挡敌人视线，主动开火会显形 2.5 秒。","icon":"smoke"},
			{"name":"随行烟幕","description":"烟雾释放后跟随医生移动 2 秒，之后留在停下的位置。","icon":"move"},
			{"name":"治疗烟雾","description":"医生在烟雾内每秒恢复 10 点生命。主动开火只影响隐蔽。","icon":"health"},
			{"name":"广域烽烟","description":"烟雾覆盖半径从 175 扩大到 350。","icon":"range"},
		],
		"stats":[
			{"name":"生命 +200","description":"生命上限增加 200 点。","icon":"health","stat":"health","gain":200.0},
			{"name":"移速 +10%","description":"移动速度加成增加 10 个百分点。","icon":"move","stat":"speed","gain":0.1},
			{"name":"负重 +10%","description":"负重上限加成增加 10 个百分点。","icon":"carry","stat":"carry","gain":0.1},
			{"name":"生命 +200","description":"生命上限再增加 200 点。","icon":"health","stat":"health","gain":200.0},
		],
	},
	"weichong":{
		"skills":[
			{"name":"瞬身","description":"按住空格用鼠标调整闪现方向，松开空格后向预览落点闪现。墙体会阻挡，击杀可恢复 1 次。","icon":"blink"},
			{"name":"相位护体","description":"闪现后获得 1 秒无敌。","icon":"shield"},
			{"name":"双重蓄能","description":"最多储存 2 次闪现，逐次恢复。再次闪现会刷新保护时间。","icon":"charges"},
			{"name":"延时护体","description":"每次闪现的无敌时间增加到 2 秒。","icon":"shield"},
		],
		"stats":[
			{"name":"体力 +10%","description":"体力上限提高 10%。","icon":"stamina","stat":"stamina","gain":0.1},
			{"name":"生命 +200","description":"生命上限增加 200 点。","icon":"health","stat":"health","gain":200.0},
			{"name":"伤害 +10%","description":"武器造成的伤害增加 10%。","icon":"damage","stat":"damage","gain":0.1},
			{"name":"伤害 +10%","description":"武器伤害加成再增加 10 个百分点。","icon":"damage","stat":"damage","gain":0.1},
		],
	},
	"monkey":{
		"skills":[
			{"name":"身外身","description":"留下分身引敌 8 秒，本体隐身 5 秒。任何交互都会结束隐身。","icon":"clone"},
			{"name":"长驻化身","description":"分身持续吸引周围敌人，直到被打破。再次释放会在当前位置建立新分身。","icon":"clone"},
			{"name":"碎身爆震","description":"分身被敌人打破时，对 150 范围内可见的敌人造成 500 点基础伤害，按目标护甲和难度结算。","icon":"blast"},
			{"name":"金刚化身","description":"分身的生命上限翻倍。","icon":"health"},
		],
		"stats":[
			{"name":"移速 +10%","description":"移动速度加成增加 10 个百分点。","icon":"move","stat":"speed","gain":0.1},
			{"name":"移速 +10%","description":"移动速度加成再增加 10 个百分点。","icon":"move","stat":"speed","gain":0.1},
			{"name":"体力 +10%","description":"体力上限提高 10%。","icon":"stamina","stat":"stamina","gain":0.1},
			{"name":"生命 +200","description":"生命上限增加 200 点。","icon":"health","stat":"health","gain":200.0},
		],
	},
	"dualgun":{
		"skills":[
			{"name":"神枪","description":"切换至双持神枪 5 秒。每发 50 点基础伤害，弹药无限，免装填。技能结束自动收枪。","icon":"pistol"},
			{"name":"神枪强化","description":"神枪每发基础伤害提升至 70 点。","icon":"pistol"},
			{"name":"续战","description":"神枪持续时间增加至 10 秒。","icon":"charges"},
			{"name":"神威","description":"神枪每发基础伤害提升至 100 点。","icon":"blast"},
		],
		"stats":[
			{"name":"体力恢复 +10%","description":"基础体力恢复速度增加 10 个百分点。","icon":"recovery","stat":"recovery","gain":0.1},
			{"name":"体力恢复 +10%","description":"基础体力恢复速度再增加 10 个百分点。","icon":"recovery","stat":"recovery","gain":0.1},
			{"name":"生命 +200","description":"生命上限增加 200 点。","icon":"health","stat":"health","gain":200.0},
			{"name":"移速 +10%","description":"移动速度加成增加 10 个百分点。","icon":"move","stat":"speed","gain":0.1},
		],
	},
	"xuanwu":{
		"skills":[
			{"name":"玄甲","description":"展开持续 8 秒的独立 500 点护盾。护盾容量固定，吸收护甲和角色免伤结算前的伤害。","icon":"shield"},
			{"name":"碎甲震波","description":"护盾被敌人或环境伤害击碎时，击退 175 范围内的敌人。自然到期不会产生震波。","icon":"blast"},
			{"name":"覆甲","description":"临时护盾容量提升至 1000 点。","icon":"shield"},
			{"name":"镇岳","description":"临时护盾容量提升至 2000 点。","icon":"shield"},
		],
		"stats":[
			{"name":"生命 +200","description":"生命上限增加 200 点。","icon":"health","stat":"health","gain":200.0},
			{"name":"生命 +200","description":"生命上限再增加 200 点。","icon":"health","stat":"health","gain":200.0},
			{"name":"生命 +200","description":"生命上限再增加 200 点。","icon":"health","stat":"health","gain":200.0},
			{"name":"负重 +10%","description":"负重上限加成增加 10 个百分点。","icon":"carry","stat":"carry","gain":0.1},
		],
	},
}

static func cost(kind: String, index: int) -> int:
	if index < 0 or index > 3:return 0
	if kind == "skill":return index
	return 2 if kind == "stat" else 0

static func awakening_cost(id: String) -> Dictionary:
	if not AWAKENINGS.has(id):return {}
	return {"awaken_stone":1}

