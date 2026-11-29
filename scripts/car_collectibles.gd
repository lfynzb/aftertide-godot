class_name CarCollectibles
extends RefCounted

const MODEL_ROWS := [
	["car_m4","宝驴M4",4,1.8,"长车头、宽翼子板和短尾厢构成这台双门轿跑的轮廓。"],
	["car_911","宝石姐911",4,2.2,"圆形大灯标出向后收拢的车身，露天座舱后方是短而厚实的发动机舱。"],
	["car_db12","奥斯汀雨果DB12",4,2.0,"低低的前脸接着修长车鼻，银色车窗边线沿车身一笔落下。"],
	["car_mc20","马上拉提 MC20",4,2.4,"紧凑的座舱夹在厚实前翼和短尾之间，车门后留着大块进气口。"],
	["car_r8","奥弟R8",4,2.1,"宽扁车头和车门后的深色饰板，把双座车身分成前后两段。"],
	["car_emira","路透社Emria",4,1.9,"低矮的车头收在两侧凸起的轮拱之间，座舱后方留出深凹的进气口。"],
	["car_gt","买开轮GT",4,2.2,"挡风玻璃一直压到车头上方，细长车灯将两侧留给了进气口。"],
	["car_i8","宝驴i8",4,2.0,"深色挡风玻璃框包住敞篷座舱，两条弧线悬在后轮上方。"],
	["car_u9","俯视U9",4,2.4,"低矮的车鼻勾出两条上扬的灯线，前轮外侧露出层叠的翼片。"],
	["car_sf90xx","弗拉里SF90XX",5,1.7,"前舱盖开了两道气流槽，高高的固定尾翼排在后轴上方。"],
	["car_spectre","老死赖死Spectre",5,1.5,"高直的车鼻接着宽大的露天座舱，细长车门几乎占了半个侧面。"],
	["car_one77","奥斯汀雨果 One-77",5,1.6,"长前舱压过低矮的后移座舱，前轮后的侧开口拉出一道弧线。"],
	["car_nsx","藕片NSX",5,1.1,"向外舒展的侧肩围住低矮的敞篷座舱，后方两侧各有一条宽进气道。"],
	["car_revuelto","来搏击你revuelto",5,1.8,"俯冲的楔形车鼻配着分叉车灯，露天座舱后方可以看到发动机上盖。"],
	["car_720s","买开轮720S",5,1.7,"前灯藏进车鼻两侧的深色凹槽，车门与后翼之间留出进气通道。"],
	["car_296gtb","弗拉里296GTB",5,1.6,"前鼻圆润而短，后轮两侧的隆起在座舱后连成一条弧线。"],
	["car_911gt3rs","宝石姐911 GT3 RS",5,1.9,"圆灯下是向外伸出的前铲，车尾的大翼比座舱还高。"],
	["car_f8","弗拉里F8",5,1.6,"两道细长车灯贴着前轮弧，车鼻中央留出一道向上的导流口。"],
	["car_urus","来搏击你Urus",5,1.5,"锐角车灯、露天座舱和外扩轮拱连在高大的车体上。"],
	["car_purosangue","弗拉里Purosangue",5,1.7,"细长车鼻接着抬高的四门座舱，翼子板沿深色轮拱向外翻出。"],
	["car_ep9","未来EP9",5,1.8,"低矮座舱后方架着宽尾翼，前轮与车门之间留着贯通的导流槽。"],
	["car_valkyrja","奥斯汀雨果Valkyrja",6,6.0,"窄座舱像坐在轮翼之间的胶囊，轮翼底下留着贯通的气流通道。"],
	["car_veneno","来搏击你Veneno",6,7.0,"刀锋状翼片从车头一路延伸到车尾，中央背鳍连着高尾翼。"],
	["car_zonda","帕尼尼Zonda",6,5.5,"水滴形的座舱嵌在长曲面里，经过车尾时能看到成簇的排气口。"],
	["car_tourbillon","不减弟Tourbillon",6,8.0,"三角形进气口两侧嵌着细长车灯，露天座舱后方收成两道弧线。"],
	["car_w1","买开轮W1",6,7.8,"贴地的车鼻向两侧展开，后轮上方的车身与尾部导流板相接。"],
	["car_f80","弗拉里F80",6,8.2,"深色横带贯穿两侧前灯，凸起的轮拱围住窄座舱。"],
	["car_918","宝石姐918",6,7.1,"圆润的前翼和舒展的车肩沿着低座舱向车尾收拢。"],
	["car_evija","路透社Evija",6,7.4,"车灯贴着前翼的折线，车身侧面的大开口一直伸到后轮。"],
	["car_chiron","不减弟Chiron",6,7.9,"三角形前格栅两侧横排着小灯，侧面的弧线绕过敞篷座舱。"],
	["car_agera","渴你帅哥Agera",6,7.3,"车鼻平展，两侧翼子板向上包住前轮，弧形挡风玻璃接到紧凑的车尾。"],
	["car_jesko","渴你帅哥Jesko",6,8.0,"外伸的碳色前铲上方是细长车灯，尾部高翼由中间的支架托住。"]
]

# Chance of any model in each quality, per high-value safe.
const DROP_CHANCES := {
	"normal":Vector2(0.020,0.0015),
	"confidential":Vector2(0.032,0.0035),
	"black":Vector2(0.048,0.0080),
	"despair":Vector2(0.062,0.0130),
	"no_return":Vector2(0.075,0.0190)
}
const SOURCE_MULTIPLIER := {"secure":1.0,"signature":1.5,"boss":1.4}
const FORMER_RAINBOW_POOL_SHARE := 0.20

static var _ids_by_quality: Dictionary = {}

static func definitions() -> Dictionary:
	var result: Dictionary = {}
	for row: Array in MODEL_ROWS:
		var id: String = row[0]
		var quality: int = row[2]
		var footprint: Array = [[2,1],[3,1],[3,2]][quality-4]
		var multiplier: float = row[3]
		var base_value: int = [50000,200000,600000][quality-4]
		var source := "五张战区的高价值保险箱、地标珍藏箱和战区首领" if quality<6 else "五张战区的高价值保险箱和战区首领"
		result[id] = {
			"name":row[1], "kind":"collectible", "rarity":quality, "zone":"all",
			"size":footprint, "icon":id, "car_model":true,
			"value":roundi(base_value*int(footprint[0])*int(footprint[1])*multiplier),
			"value_multiplier":multiplier, "desc":row[4],
			"hint":source+"可掉落。成功带出后登记至汽车模型图鉴。"
		}
	return result

static func drop_chances(tier: String,source: String,depth: int=0) -> Vector2:
	var chances: Vector2 = DROP_CHANCES.get(tier,Vector2.ZERO)
	if tier=="no_return":
		chances += Vector2(0.0015,0.0006)*depth
	return chances*float(SOURCE_MULTIPLIER.get(source,0.0))

static func roll(tier: String,source: String,map_id: String,depth: int,seed_value: int) -> Dictionary:
	var chances := drop_chances(tier,source,depth)
	if chances==Vector2.ZERO:return {}
	var random := RandomNumberGenerator.new()
	random.seed=seed_value^absi(("car_model:"+map_id+":"+source).hash())
	var draw := random.randf()
	if draw>=chances.x+chances.y:return {}
	var quality := 5 if draw<chances.y else 4
	return {"id":_pick_model(quality,random),"qty":1,"rarity":quality}

static func roll_rainbow(chance: float,map_id: String,source: String,seed_value: int) -> Dictionary:
	if chance<=0.0:return {}
	var random := RandomNumberGenerator.new()
	random.seed=seed_value^absi(("rainbow_car:"+map_id+":"+source).hash())
	if random.randf()>=chance:return {}
	return {"id":_pick_model(6,random),"qty":1,"rarity":6}

static func _pick_model(quality: int,rng: RandomNumberGenerator) -> String:
	if _ids_by_quality.is_empty():
		_ids_by_quality={4:[],5:[],6:[]}
		for row: Array in MODEL_ROWS:
			_ids_by_quality[int(row[2])].append(row[0])
	var ids: Array = _ids_by_quality[quality]
	return ids[rng.randi_range(0,ids.size()-1)]
