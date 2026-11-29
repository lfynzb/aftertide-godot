extends RefCounted
## Stable atlas order. Every companion requires a saved entitlement.
const SHEET := preload("res://assets/ui/aftertide/pets.webp")
const CELL := 384
const PETS := {
	"corgi":["灯塔柯基","蓝领巾里的铜哨从不离身。听到引擎声，它的耳朵先竖起来。","eeb96d","race_m4",false],
	"wisp":["小幽灵","它会贴着水面飘，把睡过头的星星一颗颗送回天上。","b1f5da","code",true],
	"drake":["小龙","角尖泛着蜂蜜色的小龙，把温热的鹅卵石当作宝藏。","9ad6ab","code",false],
	"otter":["拾贝海獭","每天巡过潮线，给最漂亮的那枚贝壳找个新家。","dfbb8c","code",false],
	"fox":["铜扣赤狐","它认得每条林间小径，却总喜欢绕去码头闻闻鱼香。","f19c72","code",false],
	"penguin":["围巾企鹅","裹紧这条长围巾，小小的脚印也能从港口一直走到雪原。","f1c776","code",false],
	"frog":["菇帽小蛙","下过雨，帽檐便会积下一滴清水。它最爱听雨声。","bdd685","code",false],
	"whale":["星潮幼鲸","不用海水也能游泳，背上的星斑会随着呼吸明灭。","88c5ee","code",true],
	"axolotl":["桃鳃螈","从废弃温室的小池里探头，鳃边的粉红绒羽一抖一抖。","edafbf","code",false],
	"firefly":["守灯萤","每天黄昏巡过码头，回来时肚子里装着一盏灯。","ffd883","code",true],
	"tabby":["值班狸花","守着船舱的暖管，也守着水手藏起来的小鱼干。","ddb184","code",false],
	"red_panda":["团尾小熊猫","尾巴卷成小枕头，连趴在货箱上也能做个好梦。","efaa84","code",false],
	"moon_rabbit":["月邮兔","用长耳朵接收月面的来信，把好消息轻轻送到枕边。","d3bcf1","code",false],
	"seal":["潮团海豹","它能从浪声里听出潮汐，晴天却只想眯着眼晒太阳。","b6c9da","code",false],
	"hermit":["茶盏寄居蟹","从搁浅商船带走一只旧茶杯，连搬家也能喝下午茶。","99d6c8","code",false],
	"owl":["巡夜鸮","港灯熄灭之后，这对圆眼睛接着值夜班。","f0d1a1","code",false],
	"hedgehog":["秋叶刺猬","背上的落叶是今天捡到的纪念品。","d6b578","code",false],
	"chinchilla":["雾绒龙猫","雾天总把尾巴藏进绒毛里，只有两只耳朵露在外面。","cdbace","code",false],
	"kid":["铜铃小羊","走过栈桥时，它的铃铛会和缆绳一起摇晃。","dbc58d","code",false],
	"octopus":["毛帽章鱼","八条腕足都忙着帮忙，一顶毛帽刚好留给自己。","f3a794","code",false],
}
static var _textures:Dictionary={}

static func color(id:String)->Color:
	return Color(PETS[id][2])

static func texture(id:String)->AtlasTexture:
	if not PETS.has(id):return null
	if not _textures.has(id):
		var index:=PETS.keys().find(id)
		var atlas:=AtlasTexture.new()
		atlas.atlas=SHEET
		atlas.region=Rect2((index%5)*CELL,(index/5)*CELL,CELL,CELL)
		atlas.filter_clip=true
		_textures[id]=atlas
	return _textures[id]

static func source_text(id:String)->String:
	if PETS[id][3]=="race_m4":return "使用对应兑换码，或在宝驴 M4 单车战力达到 %d 万后领取成就奖励。"%int(ExpeditionState.RACING_FINAL_POWER/10000.0)
	return "使用此伙伴的兑换码获得。"
