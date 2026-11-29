extends RefCounted
## Skill ranks include the activation. Every subsequent card changes the existing skill.

const SKILL_SLOT_LIMIT := 3
const MAX_SKILL_RANK := 8
const OFFER_COUNT := 3
const RANK_QUALITIES := ["white", "blue", "blue", "blue", "purple", "purple", "gold", "gold"]

const CORGI := {
	"corgi_bark": {
		"name":"震潮吠","icon":"吠","color":Color("f3b46d"),
		"fields":["damage","interval","reach","knockback"],
		"ranks":[
			["震潮吠","每 2.5 秒向最近敌人吠出扇形冲击，造成 24 点伤害并击退。",24,2.5,127,24],
			["响亮吠声","冲击伤害提高至 31 点。",31,2.5,127,24],
			["开阔水域","冲击距离延长至 158。",31,2.5,158,24],
			["逆浪一吠","击退距离提高至 42。",31,2.5,158,42],
			["犬牙共振","冲击伤害提高至 43 点。",43,2.5,158,42],
			["连吠","冲击间隔缩短至 1.9 秒。",43,1.9,158,42],
			["港雾震散","冲击距离延长至 192。",43,1.9,192,42],
			["灯塔长鸣","冲击伤害提高至 66 点，击退距离提高至 60。",66,1.9,192,60],
		]},
	"corgi_dash": {
		"name":"踏浪爪","icon":"爪","color":Color("86ded5"),
		"milestones":[4,6,8],
		"fields":["damage","interval","reach","count","radius","knockback","second"],
		"ranks":[
			["踏浪爪","每 2 秒扑出一道爪风，沿途最多命中 2 个敌人，造成 21 点伤害。",21,2.0,190,2,20,14,false],
			["追浪脚印","爪风距离延长至 235。",21,2.0,235,2,20,14,false],
			["双蹼推进","沿途最多命中 3 个敌人，伤害提高至 25 点。",25,2.0,235,3,20,14,false],
			["破阵爪","爪风击退距离由 14 提高至 42，能把近身敌人赶开。",25,2.0,235,3,20,42,false],
			["追云小步","爪风间隔缩短至 1.55 秒，伤害提高至 31 点。",31,1.55,235,3,20,42,false],
			["双宽爪风","爪风宽度翻倍，最多命中 5 个敌人。",31,1.55,235,5,40,42,false],
			["浪抵长堤","爪风距离延长至 320。",31,1.55,320,5,40,42,false],
			["二重破堤爪","每次连续挥出两道爪风，每道造成 72% 原伤害。",31,1.55,320,5,40,42,true],
		]},
	"corgi_biscuit": {
		"name":"爆米饼","icon":"饼","color":Color("f0a484"),
		"fields":["damage","interval","radius","reach","count"],
		"ranks":[
			["爆米饼","每 3.3 秒在附近敌人的落点留下一块延迟爆炸的米饼，造成 36 点范围伤害。",36,3.3,54,260,1],
			["脆壳","爆炸伤害提高至 48 点。",48,3.3,54,260,1],
			["大烤盘","爆炸半径扩大至 71。",48,3.3,71,260,1],
			["两份点心","每次最多放下两块米饼。",48,3.3,71,260,2],
			["余温引信","布饼间隔缩短至 2.7 秒。",48,2.7,71,260,2],
			["远投","可在 350 范围内的敌人脚下留饼。",48,2.7,71,350,2],
			["焦糖外壳","爆炸伤害提高至 70 点。",70,2.7,71,350,2],
			["饼干节","每次最多放三块，爆炸半径扩大至 91。",70,2.7,91,350,3],
		]},
	"corgi_orbit": {
		"name":"浮标队","icon":"标","color":Color("83b9fa"),
		"fields":["damage","interval","reach","count","knockback"],
		"ranks":[
			["浮标队","两枚巡航浮标每 1.8 秒撞击附近敌人，各造成 19 点伤害和轻微击退。",19,1.8,114,2,14],
			["浮标新漆","浮标伤害提高至 25 点。",25,1.8,114,2,14],
			["第三浮标","每次最多撞击 3 个敌人。",25,1.8,114,3,14],
			["加长捞绳","巡航范围扩大至 149。",25,1.8,149,3,14],
			["潮汐换班","撞击间隔缩短至 1.35 秒。",25,1.35,149,3,14],
			["加重浮标","击退距离提高至 35。",25,1.35,149,3,35],
			["浮标阵列","最多撞击 5 个敌人，范围扩大至 174。",25,1.35,174,5,35],
			["守堤浮标","每枚浮标伤害提高至 42 点。",42,1.35,174,5,35],
		]},
	"corgi_bell": {
		"name":"领巾铃","icon":"铃","color":Color("e6dd85"),
		"fields":["damage","interval","radius","heal"],
		"ranks":[
			["领巾铃","每 4 秒鸣铃，恢复 4 点生命并对周围敌人造成 20 点伤害。",20,4.0,113,4],
			["暖铃芯","每次恢复量提高至 7 点。",20,4.0,113,7],
			["清脆回响","音波半径扩大至 144。",20,4.0,144,7],
			["铃声推潮","音波伤害提高至 31 点。",31,4.0,144,7],
			["顺潮节拍","鸣铃间隔缩短至 3.1 秒。",31,3.1,144,7],
			["金线领巾","每次恢复量提高至 12 点。",31,3.1,144,12],
			["群岛回声","音波伤害提高至 45 点，半径扩大至 171。",45,3.1,171,12],
			["灯火归航","每次恢复 17 点，鸣铃间隔缩短至 2.65 秒。",45,2.65,171,17],
		]},
}

const WISP := {
	"wisp_ember": {
		"name":"寻魂火","icon":"焰","color":Color("bda7ee"),
		"fields":["damage","interval","reach","count","radius"],
		"ranks":[
			["寻魂火","每 1.8 秒向附近敌人派出一道追踪鬼火，造成 27 点伤害。",27,1.8,375,1,0],
			["贴影","鬼火巡猎距离延长至 440。",27,1.8,440,1,0],
			["分焰","每次最多放出两道鬼火。",27,1.8,440,2,0],
			["冷焰","每道鬼火伤害提高至 36 点。",36,1.8,440,2,0],
			["余烬散射","鬼火命中时会波及半径 36 内的敌人。",36,1.8,440,2,36],
			["急坠","发射间隔缩短至 1.35 秒。",36,1.35,440,2,36],
			["四点幽光","最多放出四道鬼火。",36,1.35,440,4,36],
			["夜潮火雨","鬼火伤害提高至 56，波及半径扩大至 49。",56,1.35,440,4,49],
		]},
	"wisp_chain": {
		"name":"魂丝跃迁","icon":"链","color":Color("b4e4f4"),
		"milestones":[8],
		"fields":["damage","interval","reach","radius","count"],
		"ranks":[
			["魂丝跃迁","每 2.1 秒在附近最多 3 个敌人之间跳跃，对每个命中敌人造成 21 点伤害。",21,2.1,330,91,3],
			["凝丝","跃迁伤害提高至 29 点。",29,2.1,330,91,3],
			["离岸缆线","敌人之间的跳跃距离提高至 119。",29,2.1,330,119,3],
			["新结点","单次跃迁最多命中 5 个敌人。",29,2.1,330,119,5],
			["快线","跃迁间隔缩短至 1.6 秒。",29,1.6,330,119,5],
			["探海长缆","起始锁敌距离增加至 410，跳跃距离提高至 144。",29,1.6,410,144,5],
			["负荷攀升","跃迁伤害提高至 42 点。",42,1.6,410,144,5],
			["千索回环","最多命中 8 个敌人，最后一跳释放一道低伤害回环，波及周围。",46,1.6,410,144,8],
		]},
	"wisp_mist": {
		"name":"渡口冷雾","icon":"雾","color":Color("9adbc5"),
		"fields":["damage","interval","reach","radius","duration","slow"],
		"ranks":[
			["渡口冷雾","每 3.6 秒凝结一团持续 1.8 秒的冷雾，减速 18% 并持续造成伤害。",12,3.6,320,72,1.8,.18],
			["雾滴","每次雾蚀伤害提高至 17 点。",17,3.6,320,72,1.8,.18],
			["横渡","雾区半径扩大至 94。",17,3.6,320,94,1.8,.18],
			["凝霜雾","雾区内减速提高至 30%。",17,3.6,320,94,1.8,.30],
			["留雾","雾区持续时间延长至 2.5 秒。",17,3.6,320,94,2.5,.30],
			["海峡湿风","凝雾间隔缩短至 2.85 秒。",17,2.85,320,94,2.5,.30],
			["霜粒如刃","每次雾蚀伤害提高至 25 点。",25,2.85,320,94,2.5,.30],
			["长夜不散","半径扩大至 118，减速提高至 42%。",25,2.85,320,118,2.5,.42],
		]},
	"wisp_echo": {
		"name":"反潮回音","icon":"回","color":Color("9eaff8"),
		"fields":["damage","interval","reach","count"],
		"ranks":[
			["反潮回音","每 2.65 秒释放沿直线折返的回音。去程和回程每次各造成 20 点伤害。",20,2.65,245,3],
			["长尾音","传播距离提高至 305。",20,2.65,305,3],
			["回波穿流","每段回音最多穿过 5 个敌人。",20,2.65,305,5],
			["折射振幅","每段命中伤害提高至 29 点。",29,2.65,305,5],
			["短停顿","间隔缩短至 2.15 秒。",29,2.15,305,5],
			["传越灯塔","传播距离提高至 388。",29,2.15,388,5],
			["反潮裂缝","每段最多穿过 8 个敌人。",29,2.15,388,8],
			["两岸同鸣","每段伤害提高至 47 点，间隔缩短至 1.8 秒。",47,1.8,388,8],
		]},
	"wisp_lantern": {
		"name":"牵潮幽灯","icon":"灯","color":Color("ef9fc3"),
		"fields":["damage","interval","reach","radius","knockback"],
		"ranks":[
			["牵潮幽灯","每 3.2 秒召出幽灯，将周围敌人向灯芯拉拢，造成 32 点范围伤害。",32,3.2,390,75,25],
			["换芯","幽灯伤害提高至 43 点。",43,3.2,390,75,25],
			["灯罩扩散","幽灯半径扩大至 98。",43,3.2,390,98,25],
			["牵引绳","拉拢距离提高至 49。",43,3.2,390,98,49],
			["早点灯","召唤间隔缩短至 2.65 秒。",43,2.65,390,98,49],
			["引魂灯塔","可在 475 范围内召灯，幽灯半径扩大至 120。",43,2.65,475,120,49],
			["灯海","幽灯伤害提高至 64 点。",64,2.65,475,120,49],
			["深潮灯主","幽灯伤害提高至 86 点，拉拢距离增至 72。",86,2.65,475,120,72],
		]},
}

const DRAKE := {
	"drake_meteor": {
		"name": "龙星落", "icon": "陨", "color": Color("f9a875"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "radius", "count", "aftershock"],
		"ranks": [
			["龙星落", "每 3.4 秒在一名敌人脚下标记陨星，落地造成 30 点范围伤害。", 30, 3.4, 310, 59, 1, false],
			["飞火余迹", "落点半径扩大至 71。", 30, 3.4, 310, 71, 1, false],
			["炽核", "陨星伤害提高至 37 点。", 37, 3.4, 310, 71, 1, false],
			["双星航线", "召唤两枚陨星，分别瞄准两名敌人。", 37, 3.4, 310, 71, 2, false],
			["星尘暴", "召唤间隔缩短至 2.9 秒。", 37, 2.9, 310, 71, 2, false],
			["远星灯号", "标记距离延长至 390。", 37, 2.9, 390, 71, 2, false],
			["炎落", "陨星伤害提高至 48 点。", 48, 2.9, 390, 71, 2, false],
			["熔星余震", "陨星落地后再扩出一圈低伤害余震，能波及更远的敌人。", 48, 2.9, 390, 71, 2, true],
		]},
	"drake_hearth": {
		"name": "龙息火路", "icon": "火", "color": Color("f28b6c"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "radius", "duration", "lanes", "slow"],
		"ranks": [
			["龙息火路", "每 3.15 秒向前喷出一条持续燃烧的火路。", 8, 3.15, 160, 45, 1.24, 1, 0.0],
			["炭床", "火路沿途的火圈半径增至 51。", 8, 3.15, 160, 51, 1.24, 1, 0.0],
			["巡焰", "火路延伸至 198。", 8, 3.15, 198, 51, 1.24, 1, 0.0],
			["分叉火路", "龙息分成两道火路，交叠处的单路伤害略减。", 6, 3.15, 198, 51, 1.24, 2, 0.0],
			["夜炉", "燃烧持续时间增加至 1.65 秒。", 6, 3.15, 198, 51, 1.65, 2, 0.0],
			["风箱节拍", "喷火间隔缩短至 2.65 秒。", 6, 2.65, 198, 51, 1.65, 2, 0.0],
			["港湾燎原", "火路延伸至 234，伤害提高至 8 点。", 8, 2.65, 234, 51, 1.65, 2, 0.0],
			["黏焰海", "火路中的敌人减速 32%，更难穿过整条火路。", 8, 2.65, 234, 51, 1.65, 2, 0.32],
		]},
	"drake_halo": {
		"name": "龙尾火环", "icon": "环", "color": Color("ffca7b"), "milestones": [4, 8],
		"fields": ["damage", "interval", "radius", "knockback", "aftershock"],
		"ranks": [
			["龙尾火环", "每 2.35 秒甩尾，向周围敌人放出火环。", 21, 2.35, 101, 0, false],
			["宽尾弧", "火环半径扩大至 123。", 21, 2.35, 123, 0, false],
			["赤边", "火环伤害提高至 27 点。", 27, 2.35, 123, 0, false],
			["逆风甩尾", "火环能向外击退敌人 28。", 27, 2.35, 123, 28, false],
			["连转", "甩尾间隔缩短至 1.95 秒。", 27, 1.95, 123, 28, false],
			["外港火线", "火环半径扩大至 151。", 27, 1.95, 151, 28, false],
			["熟练甩尾", "火环伤害提高至 37 点。", 37, 1.95, 151, 28, false],
			["退潮双环", "第一圈向外推开，第二圈在外沿补一次轻击。", 37, 1.95, 151, 39, true],
		]},
	"drake_scale": {
		"name": "焰鳞甲", "icon": "鳞", "color": Color("ffc698"), "milestones": [4],
		"fields": ["damage", "interval", "radius", "duration", "guard_rate", "knockback"],
		"ranks": [
			["焰鳞甲", "每 4.7 秒补上一层焰鳞，1.15 秒内承伤减轻 18%。", 14, 4.7, 102, 1.15, 0.18, 0],
			["暖甲", "焰鳞覆盖时间增至 1.50 秒。", 14, 4.7, 102, 1.50, 0.18, 0],
			["龙鳞换班", "发动间隔缩短至 4.2 秒。", 14, 4.2, 102, 1.50, 0.18, 0],
			["脱壳火幕", "焰鳞存在期间首次挨打时，向外喷火并推开靠近的敌人。", 14, 4.2, 120, 1.50, 0.18, 35],
			["厚鳞", "焰鳞的承伤减轻比例提高至 24%。", 14, 4.2, 120, 1.50, 0.24, 35],
			["余温护身", "焰鳞覆盖时间增至 1.85 秒。", 14, 4.2, 120, 1.85, 0.24, 35],
			["赤龙换甲", "发动间隔缩短至 3.6 秒。", 14, 3.6, 120, 1.85, 0.24, 35],
			["金鳞护体", "火幕半径增至 160，焰鳞的承伤减轻比例增至 32%。", 14, 3.6, 160, 1.85, 0.32, 58],
		]},
	"drake_comet": {
		"name": "巡空彗矢", "icon": "星", "color": Color("ffd992"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "count", "pierces", "splinters"],
		"ranks": [
			["巡空彗矢", "每 2.3 秒向远处的敌人射一枚彗矢，能穿过 2 个目标。", 23, 2.3, 408, 1, 1, 0],
			["流星拖尾", "彗矢飞行距离延长至 475。", 23, 2.3, 475, 1, 1, 0],
			["彗星密度", "彗矢伤害提高至 29 点。", 29, 2.3, 475, 1, 1, 0],
			["碎星成扇", "彗矢首次命中时飞出三颗低伤害碎星，补扫两侧。", 29, 2.3, 475, 1, 1, 3],
			["挂帆", "彗矢间隔缩短至 1.90 秒。", 29, 1.90, 475, 1, 1, 3],
			["穿雾彗迹", "每枚彗矢最多穿过 4 个目标。", 29, 1.90, 475, 1, 3, 3],
			["火流星列", "彗矢伤害提高至 37 点。", 37, 1.90, 475, 1, 3, 3],
			["星河侧翼", "同时向两名不同的敌人射出彗矢，每枚造成 78% 伤害。", 37, 1.90, 475, 2, 3, 3],
		]},
}

const OCTOPUS := {
	"octopus_net": {
		"name": "墨潮网", "icon": "墨", "color": Color("c3a5f5"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "radius", "duration", "slow", "knockback", "count"],
		"ranks": [
			["墨潮网", "每 3.2 秒泼出墨池，持续伤害并减速池内敌人。", 8, 3.2, 330, 70, 1.38, 0.16, 0, 1],
			["浓墨", "池内减速提高至 25%。", 8, 3.2, 330, 70, 1.38, 0.25, 0, 1],
			["铺网", "墨池半径扩大至 92。", 8, 3.2, 330, 92, 1.38, 0.25, 0, 1],
			["收墨潮", "每次墨蚀也会将附近敌人朝墨池中央拖动。", 8, 3.2, 330, 92, 1.38, 0.25, 13, 1],
			["暗流牵引", "墨池持续时间增加至 1.88 秒。", 8, 3.2, 330, 92, 1.88, 0.25, 13, 1],
			["添墨", "墨蚀伤害提高至 12 点。", 12, 3.2, 330, 92, 1.88, 0.25, 13, 1],
			["长岸墨线", "可在 410 范围内泼出墨池。", 12, 3.2, 410, 92, 1.88, 0.25, 13, 1],
			["双湾围网", "改为同时泼出一大一小两池，分别牵制不同方向的敌人。", 12, 3.2, 410, 92, 1.88, 0.25, 13, 2],
		]},
	"octopus_buoys": {
		"name": "爆泡浮雷", "icon": "雷", "color": Color("85d9dd"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "radius", "count", "splinters"],
		"ranks": [
			["爆泡浮雷", "每 3.35 秒留下一枚浮雷，短暂延迟后炸裂。", 32, 3.35, 310, 67, 1, 0],
			["饱涨气压", "浮雷爆炸半径扩大至 78。", 32, 3.35, 310, 78, 1, 0],
			["腔室加压", "爆炸伤害提高至 41 点。", 41, 3.35, 310, 78, 1, 0],
			["珊瑚分裂", "爆炸时向四周喷出 5 枚低伤害气泡。", 41, 3.35, 310, 78, 1, 5],
			["浮标换班", "布雷间隔缩短至 2.80 秒。", 41, 2.80, 310, 78, 1, 5],
			["离岸布雷", "布雷距离延长至 390。", 41, 2.80, 390, 78, 1, 5],
			["全压破泡", "爆炸伤害提高至 53 点。", 53, 2.80, 390, 78, 1, 5],
			["双礁连锁", "分别在两名敌人脚下布雷，每枚造成 80% 伤害。", 53, 2.80, 390, 78, 2, 5],
		]},
	"octopus_tentacle": {
		"name": "触腕拍浪", "icon": "腕", "color": Color("efa6c4"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "radius", "count", "lanes", "knockback"],
		"ranks": [
			["触腕拍浪", "每 1.9 秒向前拍打，最多命中 3 名敌人。", 23, 1.9, 218, 24, 3, 1, 18],
			["伸腕", "拍打距离延长至 256。", 23, 1.9, 256, 24, 3, 1, 18],
			["浪尖手势", "拍打伤害提高至 28 点。", 28, 1.9, 256, 24, 3, 1, 18],
			["双腕夹击", "左右两道触腕夹击前方，每击造成 64% 原伤害。", 28, 1.9, 256, 24, 3, 2, 18],
			["退浪拍", "拍打击退距离增加至 32。", 28, 1.9, 256, 24, 3, 2, 32],
			["潮鼓", "间隔缩短至 1.55 秒。", 28, 1.55, 256, 24, 3, 2, 32],
			["深湾探腕", "拍打距离延长至 301。", 28, 1.55, 301, 24, 3, 2, 32],
			["八腕卷潮", "两道触腕的宽度翻倍，每道最多命中 6 名敌人。", 28, 1.55, 301, 48, 6, 2, 32],
		]},
	"octopus_current": {
		"name": "尾流滑行", "icon": "潮", "color": Color("9fbefe"), "milestones": [4],
		"fields": ["damage", "interval", "radius", "duration", "move_bonus", "slow"],
		"ranks": [
			["尾流滑行", "每 4 秒乘尾流加速，1.10 秒内移速提高 14%。", 0, 4.0, 88, 1.10, 0.14, 0.0],
			["顺潮", "加速持续 1.40 秒。", 0, 4.0, 88, 1.40, 0.14, 0.0],
			["快船尾", "加速时移速提高 19%。", 0, 4.0, 88, 1.40, 0.19, 0.0],
			["拖潮回击", "起步时在身后留下短暂减速水带。", 6, 4.0, 88, 1.40, 0.19, 0.28],
			["风口", "发动间隔缩短至 3.5 秒。", 6, 3.5, 88, 1.40, 0.19, 0.28],
			["海风横穿", "加速持续 1.74 秒。", 6, 3.5, 88, 1.74, 0.19, 0.28],
			["白浪", "加速时移速提高 26%。", 6, 3.5, 88, 1.74, 0.26, 0.28],
			["慢潮走廊", "减速水带更宽，能把敌人减速 43%。", 6, 3.5, 132, 1.74, 0.26, 0.43],
		]},
	"octopus_bubble": {
		"name": "巡航泡", "icon": "泡", "color": Color("92eadb"), "milestones": [4, 8],
		"fields": ["damage", "interval", "reach", "radius", "count", "splinters"],
		"ranks": [
			["巡航泡", "每 2.1 秒放出追踪泡泡，碰到敌人即小范围爆开。", 22, 2.1, 395, 37, 1, 0],
			["大泡膜", "泡泡爆开半径增至 52。", 22, 2.1, 395, 52, 1, 0],
			["远洋泡", "追踪距离延长至 465。", 22, 2.1, 465, 52, 1, 0],
			["双眼搜寻", "同时追踪两名敌人，每个泡泡造成 83% 伤害。", 22, 2.1, 465, 52, 2, 0],
			["快吹", "发射间隔缩短至 1.75 秒。", 22, 1.75, 465, 52, 2, 0],
			["海蓝泡心", "基础伤害提高至 30 点。", 30, 1.75, 465, 52, 2, 0],
			["圆桌泡沫", "爆开半径扩大至 67。", 30, 1.75, 465, 67, 2, 0],
			["泡雨连珠", "巡航泡爆开后再喷出三枚低伤害气泡。", 30, 1.75, 465, 67, 2, 3],
		]},
}

const COMMON := {
	"vitality":["云垫","命","最大生命与当前生命 +20。",Color("ffc096"),5],
	"boots":["顺风带","风","移动速度 +10。",Color("9cdcc5"),4],
	"power":["潮石","力","普通攻击伤害 +7。",Color("f4a682"),5],
	"cadence":["风轮","速","普通攻击间隔缩短约 8%。",Color("9ccef1"),5],
	"reach":["扩声贝","距","普通攻击距离 +18。",Color("c4b2e8"),4],
	"regen":["晨露","露","每秒恢复 0.65 点生命。",Color("b8df98"),5],
	"guard":["厚云层","盾","每次受到的伤害减少 2 点。",Color("edce85"),5],
	"magnet":["捞星网","星","物资吸取距离 +24。",Color("f4dcaa"),4],
	"skill_power":["共鸣海珠","珠","已装与之后激活的技能伤害 +11 个百分点。",Color("d0a7f0"),5],
	"skill_haste":["引潮罗盘","航","技能释放速度 +10 个百分点。",Color("9acee0"),5],
}

static func families(role_id: String) -> Dictionary:
	match role_id:
		"corgi":return CORGI
		"wisp":return WISP
		"drake":return DRAKE
		"octopus":return OCTOPUS
		"penguin","moon_rabbit":return preload("res://scripts/salvage_polar_post.gd").families(role_id)
	return {}

static func skill_at(role_id: String, skill_id: String, rank: int) -> Dictionary:
	var family: Dictionary = families(role_id).get(skill_id,{})
	if family.is_empty() or rank<1 or rank>MAX_SKILL_RANK:return {}
	var row: Array = family.ranks[rank-1]
	var result := {"name":row[0], "text":row[1], "color":family.color, "icon":family.icon, "morph":rank in family.get("milestones", [])}
	var fields: Array = family.fields
	for index in fields.size():
		result[fields[index]]=row[index+2]
	if preload("res://scripts/salvage_barrage.gd").SALVOS.has(skill_id) and rank in [2,4,6,8]:
		var rounds := preload("res://scripts/salvage_barrage.gd").extra_count(rank)
		result.text += " 追击弹增至 %d 枚。" % rounds
	return result

static func rank_quality(rank: int, morph: bool = false) -> String:
	return "red" if morph else RANK_QUALITIES[clampi(rank, 1, MAX_SKILL_RANK) - 1]

static func offers(role_id: String, skills: Dictionary, common: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var activation: Array[Dictionary] = []
	var upgrades: Array[Dictionary] = []
	var shared: Array[Dictionary] = []
	for skill: String in families(role_id):
		var rank := int(skills.get(skill,0))+1
		if rank>MAX_SKILL_RANK or (rank==1 and skills.size()>=SKILL_SLOT_LIMIT):continue
		var row := skill_at(role_id,skill,rank)
		var entry := row.merged({
			"id":"%s:%d"%[skill,rank], "skill":skill, "rank":rank,
			"kind":"activate" if rank==1 else "upgrade", "quality":rank_quality(rank, row.morph),
		})
		if rank==1:activation.append(entry)
		else:upgrades.append(entry)
	for skill: String in COMMON:
		var info: Array = COMMON[skill]
		var rank := int(common.get(skill,0))+1
		if rank>int(info[4]):continue
		shared.append({"id":"%s:%d"%[skill,rank],"skill":skill,"rank":rank,"name":info[0],"text":info[2],"kind":"common","color":info[3],"icon":info[1],"quality":"white"})

	var choices: Array[Dictionary] = []
	if not activation.is_empty():choices.append(_draw(activation,rng))
	if not upgrades.is_empty():choices.append(_draw(upgrades,rng))
	elif common.is_empty() and skills.is_empty() and not activation.is_empty():choices.append(_draw(activation,rng))
	var remaining := activation+upgrades+shared
	while choices.size()<OFFER_COUNT and not remaining.is_empty():
		choices.append(_draw(remaining,rng))
	return choices

static func _draw(pool: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	return pool.pop_at(rng.randi_range(0,pool.size()-1))

static func apply_card(run, card: Dictionary) -> void:
	var id := str(card.skill)
	if card.kind!="common":
		run.skills[id]=int(card.rank)
		return
	run.common[id]=int(card.rank)
	match id:
		"vitality":
			run.max_health+=20.0
			run.health+=20.0
		"boots":run.speed+=10.0
		"power":run.damage+=7.0
		"cadence":run.interval*=.92
		"reach":run.reach+=18.0
		"regen":run.regen+=.65
		"guard":run.guard+=2.0
		"magnet":run.magnet+=24.0
		"skill_power":run.skill_power+=.11
		"skill_haste":run.skill_haste+=.10
