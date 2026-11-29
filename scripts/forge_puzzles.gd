extends RefCounted
## Each dossier is generated from an answer, then rendered as consistent evidence.
const PUZZLES := {
	"dam": {
		1:["match","接线纸","停机牌","实际电流表","查停机牌找到带电线缆对应的回路，再从电流表抄下该回路的泵号。","东缆","总成泵"],
		3:["rank","退水规程","石墙刻线","水尺","水往下退，从最高刻线读到最低刻线。","水尺高度","刻线"],
		6:["offset","反向钟圈","停电指针","校时纸","反向钟圈走快。把指针记录的分钟数减去校时纸的误差。","停表","分钟"],
		9:["rank","交接规程","三联签字","班次表","复写孔对应班次，从最早到最晚，最后再抄封条位。","班次序号","签名"]
	},
	"lab": {
		1:["match","患者腕带","床脚牌","当班病历","在床脚牌上查腕带姓名对应的代号，再从病历抄下该代号的床号。","苏七","病床"],
		3:["rank","样本保存规程","冷柜签","记录仪","取相同患者的三份标本，按温度从低到高。","温度 °C","柜签"],
		6:["reverse","反写处方","药品剂量表","药房校镜","先按镜中从左至右读药序，再将每个药品换成剂量表上的报码。","药剂","口令"],
		9:["match","病历","风机检修","配药表","在风机检修表找到病区的设备代号，从配药表抄下同一代号的档案号。","B 病区","档案"]
	},
	"harbor": {
		1:["offset","地磅回执","皮重表","货号索引","从实测重量扣掉皮重与空箱重，得出三位净载货号。","实测","公斤"],
		3:["match","航次表","潮窗","封条尾码","查现在允许入港的航次，再核对同一条记录的箱位与堆层。","高水位","箱位/层"],
		6:["rank","联单残角","铅封盖印","调度日志","沿撕口上的缺齿数从少到多拼。按重新拼合后的联单顺序读章号。","缺齿","联单章"],
		9:["offset","三次称重纸","左右舱配平","进水修正纸","以最后实测值减去进水和压载增重，得到原来的四位载荷。","实测","吨"]
	},
	"hell": {
		1:["match","封炉班历","炉次戳","冷却记录","用停炉后的第一班查炉次戳上的字母，再抄该字母的冷却记录号。","十一日夜班","炉次"],
		3:["reverse","脱模工票","倒模压印","正反纹对照","工票印的是翻过来的排列。先纠正朝向，再用铸印表读取编号。","砧纹","口令"],
		6:["rank","敲击记录","炉次编码","墙上震纹","按震纹前的长线数量从少到多读炉次。报时的短线不记。","长震纹","炉印"],
		9:["match","铸印磨损表","纸张批次","交班签章","真本用最后一批纸。只读交班表上同批次且铸印有效的口令。","第四纸批","签章"]
	},
	"heaven": {
		1:["reverse","遮光规程","反面透光片","页边刻码","将底片翻到正面，再用页边对照表顺读档案编号。","缺口","口令"],
		3:["offset","东西桥钟表","观测时刻表","校时纸","先查当班观测表采用哪座桥钟，再按校时纸的偏差还原本地时间。","缺失前标记","分钟"],
		6:["reverse","镜背底片","星位表","朝北缺口","以缺口朝北校准倒片，再以星位表转换数字。","星位","口令"],
		9:["rank","见证人座次","遮光方向","回执时间","按最早回执到最晚回执排列见证人的编号，末位为档案室印记。","回执顺序","座次"]
	}
}

static func generate(zone: String, chapter: int, seed_value: int) -> Dictionary:
	var spec: Array = PUZZLES[zone][chapter]
	var random := RandomNumberGenerator.new()
	random.seed = seed_value ^ hash(zone+"|"+str(chapter)+"|archive")
	var width := 4 if chapter == 9 or (zone == "heaven" and chapter == 3) else 3
	var solution := str(random.randi_range(0,999 if width == 3 else 9999)).pad_zeros(width)
	var first: Array[String] = []
	var second: Array[String] = []
	var third: Array[String] = []
	match str(spec[0]):
		"match":
			var target := random.randi_range(0,2)
			first.append(str(spec[4]))
			first.append("有效条件 · "+str(spec[5]))
			var keys := ["A","B","C"]
			for index in range(3):
				var value := solution if index == target else str((int(solution)+17+index*41)%int(pow(10,width))).pad_zeros(width)
				var flag := str(spec[5]) if index == target else "其他班次 %d"%[index+1]
				second.append("%s 对应 %s"%[flag,keys[index]])
				third.append("%s · %s %s"%[keys[index],spec[6],value])
		"rank":
			var start := random.randi_range(2,12)
			var order := [1,2,0] if random.randi_range(0,1) == 0 else [2,0,1]
			first.append(str(spec[4]))
			for record in range(order.size()):
				var index: int = order[record]
				var measured := start+index*4
				if zone=="dam" and chapter==3:measured = 30 - index*4
				if zone=="lab" and chapter==3:measured -= 25
				var page := third if record == 2 else second
				page.append("%s %d · %s %s"%[spec[5],measured,spec[6],solution[index]])
			if width == 4:
				third.append("封章尾号 %s"%solution[3])
		"offset":
			if zone == "heaven":
				var hour := random.randi_range(0,23)
				var minute := random.randi_range(1,58)
				solution = "%02d%02d"%[hour,minute]
				var use_east := random.randi_range(0,1) == 0
				var east := minute+1 if use_east else minute
				var west := minute if use_east else minute+1
				first.append("东桥 %02d:%02d · 西桥 %02d:%02d"%[hour,east,hour,west])
				second.append("缺页所在行采用%s桥钟。按 24 小时制输入四位时分。"%("东" if use_east else "西"))
				third.append("当班使用的桥钟快 1 分钟。")
			else:
				var correction := random.randi_range(13,39)
				var extra := random.randi_range(5,9) if zone == "harbor" else 0
				var reading := int(solution)+correction+extra
				if zone == "dam":
					first.append(str(spec[4]))
					second.append("停电指针记录 %d 分钟。"%reading)
					third.append("校时偏差 %d 分钟。按三位输入，空位补零。"%correction)
				else:
					first.append(str(spec[4]))
					first.append("%s %d %s"%[spec[5],reading,spec[6]])
					second.append("先扣除 %d %s。"%[correction,spec[6]])
					third.append("另扣 %d %s。按 %d 位输入，空位补零。"%[extra,spec[6],width])
		"reverse":
			var symbols := ["◇","⊥","∧","⊙"]
			var reverse: Array[String] = []
			for index in range(width):
				second.append("%s %s → %s"%[spec[5],symbols[index],solution[index]])
				reverse.push_front(symbols[index])
			first.append("背面从左往右 · "+"  ".join(reverse))
			third.append(str(spec[4]))
	return {"answer":solution,"clues":["%s\n%s"%[spec[1],"\n".join(first)],"%s\n%s"%[spec[2],"\n".join(second)],"%s\n%s"%[spec[3],"\n".join(third)]]}

## Restore collected ids and retain the original code and records on older dossiers.
static func restore(task: Dictionary) -> void:
	var puzzle: Dictionary = task.get("puzzle",{})
	var pages: Array = puzzle.get("clues",[])
	if pages.size() != 3:
		return
	# JSON parses numbers as floats. Array.has() compares types; restore the integer
	# ids before the next interaction so a reread cannot create a fourth evidence.
	var seen: Array[int] = []
	for value: Variant in task.get("clues",[]):
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
			continue
		var index := int(value)
		if value == index and index >= 0 and index < pages.size() and index not in seen:
			seen.append(index)
	task.clues = seen
	var first := str(pages[0]).split("\n")
	var second := str(pages[1]).split("\n")
	var third := str(pages[2]).split("\n")
	if first.size() == 2 and second.size() == 4 and third.size() == 3 and first[1] == third[1]:
		third.remove_at(1)
	elif task.get("zone","") == "dam" and int(task.get("chapter",0)) == 6 and third.size() == 3:
		third[2] = third[2].trim_prefix("另扣 0 分钟。")
	elif task.get("zone","") == "heaven" and int(task.get("chapter",0)) == 3 and third.size() == 3 and third[2] == "两座桥均快 1 分钟。":
		third.remove_at(2)
	else:
		return
	pages[2] = "\n".join(third)
