extends RefCounted

const Foes = preload("res://scripts/depth_infected.gd")
# Each row is one specimen's red and iridescent trophy, in atlas order.
const SPECIMENS := {
	"depth_flame":[["ember_horn","余烬角","折角的裂纹中仍透着炉红色火光。"],["furnace_pearl","炉心珠","一粒熔金色火种在铜托中明灭。"]],
	"depth_frost":[["frost_fang","永冻獠牙","牙尖凝着一层始终不会融化的霜。"],["snow_prism","六芒冬晶","转动冰晶，六瓣雪花会折出第二道影子。"]],
	"depth_wolf":[["wolf_claw","狼爪","皮绳束住钩形利爪，爪尖留着旧砖的粉痕。"],["wolf_heart","狼之心","月光照进紫色晶心时，里面的狼影会抬起头。"]],
	"depth_pumpkin":[["ember_stem","炭化瓜蒂","卷曲的藤芯仍旧带着一线南瓜色。"],["harvest_lamp","永夜南瓜灯","灯腹的金缝会随火苗一明一暗。"]],
	"depth_blink":[["rift_compass","断隙罗盘","裂开的指针总朝向行者上一次消失的位置。"],["eclipse_shard","蚀月晶核","紫晶悬在两道月弧中间，与金托相隔一线。"]],
	"depth_yeti":[["glacier_knuckle","冰原指骨","指节的厚壳里冻着深蓝冰砂。"],["storm_globe","掌中暴雪","静置雪球，内部的风暴仍会旋转。"]],
	"depth_bomber":[["fuse_flask","焦痕火药壶","红色引线在锤痕遍布的铜壶上打了个结。"],["cinder_glass","烬时漏","细灰向上翻起，在红晶沙漏中复燃。"]],
	"depth_vampire":[["blood_signet","赤誓印戒","磨薄的戒面刻着血契者的家徽。"],["garnet_chalice","绯誓圣杯","杯壁由一块深红榴石掏空，迎光近乎透亮。"]],
	"depth_binder":[["broken_shackle","断刑锁扣","厚重的铆钉从锁链断面向外翻起。"],["chain_balance","缚魂天平","两只秤盘悬在同一截锁链上，始终相平。"]],
	"depth_mirror":[["mirror_scale","碎镜鳞甲","银面留着撞击的裂纹，纹路却没有穿透背甲。"],["prism_mirror","百相虹镜","每块镜片都照出不同角度的持镜者。"]]
}
const RED_SIZES := [[1,2],[1,2],[1,2],[1,1],[2,2],[2,1],[1,2],[1,1],[2,1],[2,2]]
const PRISM_SIZES := [[2,2],[2,2],[2,2],[2,2],[2,2],[2,2],[2,2],[2,2],[2,2],[2,2]]

static func item_id(kind: String, grade: int) -> String:
	return "trophy_"+str(SPECIMENS[kind][grade][0])

static func definitions() -> Dictionary:
	var result: Dictionary={}
	var index:=0
	for kind:String in SPECIMENS:
		for grade in 2:
			var row:Array=SPECIMENS[kind][grade]
			var id := item_id(kind,grade)
			var size:Array=RED_SIZES[index] if grade==0 else PRISM_SIZES[index]
			var value:int=(1250000+index*75000) if grade==0 else (19000000+index*625000)
			result[id]={"name":row[1],"kind":"collectible","rarity":5+grade,"zone":"all","icon":id,
				"size":size.duplicate(),"value":value,"value_multiplier":float(value)/((200000 if grade==0 else 600000)*int(size[0])*int(size[1])),
				"depth_trophy":kind,"trophy_sprite":index*2+grade,"desc":row[2],
				"hint":"无人生还 %d 档起，击败%s有机会在其战利品包内找到。"%[index+1,Foes.NAMES[kind]]}
		index+=1
	return result

# One mutually exclusive roll per defeated specimen, isolated from other loot.
static func roll(kind:String,depth:int,kill_seed:int) -> Dictionary:
	if depth<1 or not SPECIMENS.has(kind):return {}
	var rank:=clampi(depth,1,10)
	var prism_chance:=.00045+.00010*(rank-1)
	var red_chance:=.0135+.0015*(rank-1)
	var random:=RandomNumberGenerator.new()
	random.seed=kill_seed^0x51EC1A
	var draw:=random.randf()
	if draw>=prism_chance+red_chance:return {}
	var grade:=1 if draw<prism_chance else 0
	return {"id":item_id(kind,grade),"qty":1,"rarity":5+grade}
