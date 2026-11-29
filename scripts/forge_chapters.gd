extends RefCounted
## Canonical task and guaranteed-reward catalog. Room loot uses the ordinary raid pools.
const ZONES := ["dam","lab","harbor","hell","heaven"]
const CORES := [2,3,5,7,8,10,12,15,23,40]
const CARDS := [10,20,0,0,50,0,80,120,150,200]
const AMMO := [1,2,0,0,0,0,0,5,6,8]
const SPECIAL_AMMO := [0,0,0,0,3,0,5,5,6,8]
const ITEM_AT := {4:"legs",5:"melee",6:"helmet",7:"gun",10:"vest"}
const KINDS := ["puzzle","gun","puzzle","defense","boss","puzzle","gun","defense","puzzle","boss"]
const REGIONS := {
	"dam": {
		"station":"波塞冬", "element":"frost", "story":"坝务日志只登记了三台泵，值班表却有第四路电。",
		"ammo":"ammo_12g", "amount":72, "batch":60,
		"titles":["第四台泵","滤栅清障","退水次序","守住干舱","闸卫","逆走的钟","一发一阀","三次涨潮","第四人的签字","沉钟王"],
		"locations":["一号泵房","潮汐调度控制中心","东岸溢洪检修站","二号泵房","坝腹外室","东坝值守室","坝腹外室","坝底环形检修台","东闸监测室","沉钟室"],
		"points":[Vector2(820,1680),Vector2.ZERO,Vector2(3500,2050),Vector2(2020,1450),Vector2.ZERO,Vector2(2050,650),Vector2.ZERO,Vector2(1640,1900),Vector2(3580,2780),Vector2.ZERO],
		"targets":["breaker",""], "guns":["remington870","mosin"], "marks":[0,2],
		"notes":["供电相仍在运行的泵号","利用滤栅避开推浪，用 R870 击败潮闸破浪者。","按水面退去后刻线露出的顺序读号","守住泵厅三轮倒灌，至少保全两台泵。","搭乘一号泵房货梯，借检修柱避开横扫。","负数为误差，反向钟圈需回拨","用莫辛击败闸卫，并在两个泄压窗口击中阀芯。","水位逐轮升高，守过三波深层变种。","合并复写孔，查找完整签名对应的门码","清完地表首领，进入沉钟室。通过钟索判断下一块淹没的平台。"],
		"signal":"坝务值班录音 · 正确口令已通过西闸线缆。"
	},
	"lab": {
		"station":"赫尔墨斯", "element":"gale", "story":"最后一位病人的呼吸记录被移到了设备账下。",
		"ammo":"ammo_45", "amount":120, "batch":150,
		"titles":["错床号","短窗射击","冷柜签收","维持负压","双蛇","反写处方","停风时刻","无菌区","不存在的病人","百息"],
		"locations":["实验体复苏病房","高危隔离病区","东区低温储存中心","数据与冷却机房","负压病区外室","临床药剂库","冷却塔守望者辖区","二级生物封锁站","零号样本库","核心机房"],
		"points":[Vector2(3780,2690),Vector2.ZERO,Vector2(4070,1160),Vector2(1120,990),Vector2.ZERO,Vector2(1910,2260),Vector2.ZERO,Vector2(3110,3000),Vector2(3350,1410),Vector2.ZERO],
		"targets":["toxic","frost"], "guns":["mp5","m24"], "marks":[0,2],
		"notes":["对照患者姓名、床脚旧牌与当班病历","关闭风门制造窗口，用 MP5 击败零号播疫体。","只取同一患者的标本，按温度从低到高排序","抵御三波敌人并保持两间病房的压差。","留意布帘摆向，避开双蛇的喷流。","按镜中顺序查剂量表","用 M24 击败冷却塔守望者，并击破两个冷凝器窗口。","90 秒内切断两次治疗并保住呼吸机。","在病历、检修表和配药表中圈出矛盾时间","清完地表首领，进入核心机房。观察流向，在换气时切断备用肺。"],
		"signal":"病区录音 · 信号抵达时，记录系统将返航船登记成医疗设备。"
	},
	"harbor": {
		"station":"宙斯", "element":"thunder", "story":"赤海号按空船申报，吃水线却远超空载。",
		"ammo":"ammo_556", "amount":180, "batch":180,
		"titles":["空载申报","海关抽检","假铅封","悬吊作业","执链者","被拆开的提单","海上禁运","雷轨封舱","最后一吨","百臂"],
		"locations":["六号保税仓","海关货场","赤港海关大楼","码头吊装区","下层货舱","赤海号船长室","赤海号泊位","货运铁路信号楼","保税仓账房","压载舱"],
		"points":[Vector2(2880,1850),Vector2.ZERO,Vector2(3750,1920),Vector2(2925,2695),Vector2.ZERO,Vector2(3510,1520),Vector2.ZERO,Vector2(2550,1050),Vector2(2880,1850),Vector2.ZERO],
		"targets":["charger","captain"], "guns":["sks","m249"], "marks":[0,2],
		"notes":["实测减皮重，以净重匹配货号","诱使装甲拖车手撞限位，用 SKS 击败它。","核对潮窗与封条，再按箱位和堆层输入","护住配电柜，完成三次实际吊运。","沿吊链投影找落点，引吊锤砸开绝缘板。","拼好联单的撕口，读取改号前的原始盖章","用 M249 击败赤海舰长，并击毁两个呼叫窗口。","在交替通电的三条货轨间抵御混编部队。","以实测载荷和进水量还原压载编号","清完地表首领，进入压载舱。借上一轮落箱避开电轨与吊具。"],
		"signal":"海关联单 · 船舶申报被回填成空载，原回执有涂改。"
	},
	"hell": {
		"station":"赫淮斯托斯", "element":"fire", "story":"封炉令已经签发，炉工却还在浇铸最后一件工件。",
		"ammo":"ammo_762n", "amount":120, "batch":120,
		"titles":["错日炉票","炉前验收","裂纹倒模","保住冷砧","独眼炉匠","盲听炉次","压住炉火","双炉同温","谁签了封炉令","铸日者"],
		"locations":["三号焦化厂","焚炉暴君辖区","东方铁砧厂","热交换冷却库","铸炉检修室","炼狱中央铸炉","铸炉检修室","炉前操作桥","黑曜档案楼","炉心"],
		"points":[Vector2(2250,2500),Vector2.ZERO,Vector2(3700,2100),Vector2(5020,3160),Vector2.ZERO,Vector2(2930,2190),Vector2.ZERO,Vector2(3440,2600),Vector2(2360,3870),Vector2.ZERO],
		"targets":["inferno",""], "guns":["ump45","m4a1"], "marks":[0,2],
		"notes":["找出停炉日期之后最早的一次冷却记录","开旁路露出炉甲，用 UMP45 击败焚炉暴君。","按工票脱模次序读取倒印","在冷砧间防守三轮并完成冷却。","引独眼炉匠砸中冷砧，趁护甲开裂反击。","按敲击顺序读出刻线，短击和长击都有字迹","用 M4A1 击败独眼炉匠，并击破两个浇铸窗口。","保持东西炉温差合规 45 秒。","用纸张、磨损铸印和时间找出封炉令真本","清完地表首领，下到炉心。用冷却沟中断铸日者浇铸。"],
		"signal":"炉工交班纸 · 站点接收设备被拆装过，铸印上有新伤。"
	},
	"heaven": {
		"station":"倪克斯", "element":"dark", "story":"永昼档案库里有一分钟没有影子，只有镜背留下了原始封港令。",
		"ammo":"ammo_50bmg", "amount":36, "batch":36,
		"titles":["页边暗字","观测误差","失去的一分钟","三束见证光","百眼","镜背签名","翼根证词","守夜轮值","第六份记录","无冕星"],
		"locations":["永昼密封档案库","雷暴先知辖区","星轨第一观测台","棱光通讯研究室","镜背前庭","云阶典藏馆","天穹裁决庭院","夜间观测厅","圣域中央议事厅","镜背内庭"],
		"points":[Vector2(3380,1900),Vector2.ZERO,Vector2(1250,1030),Vector2(4510,1850),Vector2.ZERO,Vector2(1530,2470),Vector2.ZERO,Vector2(4310,2090),Vector2(5170,1370),Vector2.ZERO],
		"targets":["storm","michael"], "guns":["mosin","barrett_m82"], "marks":[1,1],
		"notes":["用透光底片读出正本页边编号","用莫辛击败雷暴先知，并击中一次裸露导体。","读出东西桥共同缺失的四位时间","守住记录仪，调整三轮扫描时的遮光板。","百眼张开的眼列预告扫射方向。","以朝北缺口校准两张反向底片，读取重合编号","用 M82 击败米迦勒，并触发一次二形态翼甲破甲。","黑夜进入观测厅，保持记录灯存活三轮。","按座次和时间还原四位内庭口令","清完地表首领，进入内庭。无冕星会沿上一轮走过的光路攻击。"],
		"signal":"镜背证词 · 返航船始终发着正确口令。是港内的识别表被人改了。"
	}
}

static func entry(zone: String, chapter: int) -> Dictionary:
	if zone not in ZONES or chapter < 1 or chapter > 10:
		return {}
	var region: Dictionary = REGIONS[zone]
	var index := chapter - 1
	var kind: String = KINDS[index]
	var gun_index := 0 if chapter == 2 else 1
	return {"zone":zone,"chapter":chapter,"title":region.titles[index],"kind":kind,
		"description":region.notes[index],"location":region.locations[index],"point":region.points[index],
		"gun":region.guns[gun_index] if kind == "gun" else "",
		"target":region.targets[gun_index] if kind == "gun" else "",
		"marks":region.marks[gun_index] if kind == "gun" else 0, "night":zone == "heaven" and chapter == 8}

static func item_id(zone: String, slot: String) -> String:
	return "forge_%s_%s" % [zone,slot]

static func reward_items(zone: String, chapter: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if entry(zone,chapter).is_empty():
		return result
	var region: Dictionary = REGIONS[zone]
	var index := chapter - 1
	result.append({"id":"core_"+str(region.element),"qty":CORES[index],"rarity":6})
	if CARDS[index] > 0:
		result.append({"id":"protection_card","qty":CARDS[index],"rarity":5})
	if AMMO[index] > 0:
		result.append({"id":region.ammo,"qty":AMMO[index]*region.amount,"rarity":6})
	if SPECIAL_AMMO[index] > 0:
		result.append({"id":item_id(zone,"ammo"),"qty":SPECIAL_AMMO[index]*region.batch,"rarity":6})
	if ITEM_AT.has(chapter):
		result.append({"id":item_id(zone,ITEM_AT[chapter]),"qty":1,"upgrade":80,"rarity":6})
	if chapter in [6,10]:
		result.append({"id":"awaken_stone","qty":1 if chapter == 6 else 2,"rarity":6})
	return result

static func reward_labels(catalog: Dictionary, zone: String, chapter: int) -> Array[String]:
	var labels: Array[String] = []
	for item: Dictionary in reward_items(zone,chapter):
		var title := str(catalog.get(item.id,{}).get("name",item.id))
		if item.has("upgrade"):
			title += " +80"
		elif catalog.get(item.id,{}).get("kind","") == "ammo" and not str(item.id).begins_with("forge_"):
			title += " · 彩色"
		labels.append("%s ×%d"%[title,item.qty])
	if chapter in [5,10]:
		labels.append("首领房永久开放")
	if chapter == 10:
		labels.append("深舱锁芯 ×1")
	return labels
