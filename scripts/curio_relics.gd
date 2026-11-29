extends RefCounted

const MAP_NAMES := {"dam":"潮汐水坝","lab":"灰塔研究所","harbor":"赤港货运区","hell":"炼狱禁区","heaven":"天穹圣域"}
# Atlas order, four objects per row. Values use the same units as the regional vault collection.
const GLOBAL := [
	["rainbow_blg_cup","BLG冠军奖杯",6,[2,3],55000000,"两道银色流线托起湖蓝晶杯。黑曜石底座的棱面映出观赛席的灯海。"],
	["red_jiangxiang_cask","酱香酒桶",5,[4,4],9600000,"粗陶酒瓮箍着两道铜带，密封的红布下面仍有窖藏留下的酒香。"],
	["red_landscape_scroll","江山社稷图",5,[2,6],8400000,"青绿山水在狭长绢轴上一路延展，合拢紫檀轴头仍能看见一线石青。"],
	["rainbow_chaos_orb","混沌珠",6,[2,2],46000000,"铜托上浮着一枚紫金双晕的宝珠。两色烟云各向相反方向流动。"],
	["rainbow_creation_axe","开天神斧",6,[2,4],64000000,"祭器的玉刃与玄铁斧背沿同一道天然裂纹扣合，远望像初分的天地。"],
	["rainbow_jade_disk","造化玉碟",6,[2,2],49000000,"薄玉碟上雕出数层透孔云纹，转动时纹路会叠合成一圈完整的涟漪。"],
	["rainbow_creation_lotus","创世青莲",6,[3,2],57000000,"莲瓣由深青渐变到玉白，最中央的种子像一滴静止的水。"],
	["rainbow_sky_stone","补天石",6,[2,2],51000000,"不起眼的苍青原石被五色矿脉贯穿，每一面都显出不同的接缝。"]
]
const NIGHT_GLOBAL := [
	["night_earth_book","地书",6,[2,3],52000000,"封面以褐色石纹刻成山脉，暗处能看见一道地下河在封脊中发光。"],
	["night_fate_register","生死簿",6,[2,3],56000000,"一支朱笔横在黑白账簿之间，两侧页码沿相反方向排列。"],
	["night_obsidian_necklace","黑曜石项链",6,[2,2],48000000,"项链垂着一根六棱黑曜石，磨亮的切面在月光下逐次点亮。"],
	["night_ruin_lotus","灭世黑莲",6,[3,2],60000000,"乌黑花瓣边缘渗出紫芒，花心的金粉在无风时仍会旋转。"]
]
# One purple, gold, red and iridescent collection per night map.
const BY_MAP := {
	"dam":[["night_dam_log","夜闸水位簿",[1,2],"蓝油布上叠着几道不同高度的水痕。"],["night_dam_gauge","月潮验水仪",[1,2],"月牙刻尺下的浮子停在退潮刻度。"],["night_dam_wheel","沉闸青铜轮",[2,2],"拆下的闸轮沉重异常，绿色瓷心标着旧泄洪线。"],["night_dam_falls","银瀑水龛",[2,3],"微缩银龛中悬着一缕发光的水瀑。"]],
	"lab":[["night_lab_slide","紫辉镜片",[1,1],"金属匣固定着一枚只在暗光下显影的镜片。"],["night_lab_lens","镀金物镜塔",[2,1],"旋转物镜塔，能依次看到三层不同时期的刻度。"],["night_lab_twins","双生荧光瓶",[2,2],"两只深绿安瓿的光斑隔着铜架相互追逐。"],["night_lab_torus","零相晶环",[2,2],"晶体环悬在正方形万向架中央，折射出闭合的光圈。"]],
	"harbor":[["night_harbor_lamp","雾航尾灯",[1,2],"百叶灯罩滤出一束砖红色的光，顶端还结着海盐。"],["night_harbor_sextant","领港金分仪",[2,1],"折叠弧尺的一角刻着旧海关防波堤的经纬度。"],["night_harbor_figurehead","赤漆海蛟艏像",[3,2],"蛟首的朱漆已经细裂，金色瞳孔仍对着远海。"],["night_harbor_albatross","不落信风标",[2,2],"银翼信天翁在青蓝地球仪上寻找看不见的风。"]],
	"hell":[["night_hell_key","黑炉夜钥",[1,2],"黑曜石钥杆被余火烤得发亮，齿槽留着红铜屑。"],["night_hell_cup","熔滴金盏",[1,2],"金盏中凝着一滴黑色岩浆，杯足温暖如初。"],["night_hell_crown","余烬荆冠",[2,2],"分枝状的玄武岩沿尖端微微发红。"],["night_hell_hourglass","烬流沙漏",[2,3],"两只铜爪扣住玻璃壶腹，分秒都以火星计量。"]],
	"heaven":[["night_heaven_quill","夜穹琉羽",[1,2],"一枚薄如蝉翼的蓝玻璃羽，羽管上扎着细金针。"],["night_heaven_bell","翼柄金铃",[1,2],"大理石小翼托住铃身，内侧刻着晚祷的时刻。"],["night_heaven_signet","绯曜圣印",[2,2],"乳白六角印上嵌着暗红日石，阴影中呈现第二层辉光。"],["night_heaven_shrine","夜星天仪",[2,3],"金环绕过白石拱门，将一枚蓝星稳稳托在虚空。"]]
}

static func definitions()->Dictionary:
	var result:Dictionary={}
	for i in GLOBAL.size():
		var row:Array=GLOBAL[i]
		var hint:="五张行动地图的高价值保险柜与战区首领。"
		if int(row[2])==5:hint="五张行动地图的武器箱、医疗柜、档案柜、补给箱和技术箱均有机会发现。"
		result[row[0]]=_definition(row[1],row[2],row[3],row[4],row[5],hint,"all",i,false)
	for i in NIGHT_GLOBAL.size():
		var row:Array=NIGHT_GLOBAL[i]
		result[row[0]]=_definition(row[1],6,row[3],row[4],row[5],"五张地图夜战的高价值保险柜与战区首领。","all",8+i,true)
	var sprite:=12
	for map_id:String in BY_MAP:
		var rows:Array=BY_MAP[map_id]
		for i in rows.size():
			var row:Array=rows[i]
			var source:="物资箱、夜行怪物与首领" if i<3 else "高价值保险柜、地标珍藏箱与首领"
			var hint:="%s夜战专属，可从%s中发现。"%[MAP_NAMES[map_id],source]
			result[row[0]]=_definition(row[1],3+i,row[2],[90000,325000,3650000,45500000][i],row[3],hint,map_id,sprite,true)
			sprite+=1
	return result

static func _definition(title:String,grade:int,footprint:Array,value:int,description:String,hint:String,zone:String,sprite:int,night:bool)->Dictionary:
	var amount:float=[15000.0,50000.0,200000.0,600000.0][grade-3]
	return {"name":title,"kind":"collectible","rarity":grade,"size":footprint.duplicate(),"value":value,
		"value_multiplier":value/(amount*int(footprint[0])*int(footprint[1])),"desc":description,"hint":hint,
		"zone":zone,"night_only":night,"curio_sprite":sprite}
