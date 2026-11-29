class_name CommonCollectibles
extends RefCounted
## Everyday loot. Values are already in 3.2 coins; no catalogue currency conversion applies.
static var _cache:Dictionary={}

static func definitions()->Dictionary:
	if not _cache.is_empty():return _cache
	# id, name, quality, footprint, icon, maps, themes, description
	var rows:Array=[
		["common_enamel_mug","搪瓷值班杯",0,[1,1],"mug",[],["household","medical"],"杯沿缺了一小块，底部仍能辨认出值班室编号。"],
		["common_soap_tin","浮雕皂盒",0,[2,1],"soap",[],["household","medical"],"铁皮盒盖压着海浪纹样，里面只剩一缕清洁剂的气味。"],
		["common_shift_notebook","班次记事册",0,[3,1],"book",[],["documents"],"逐页记录着同事之间的小事，最后一页没有交班签字。"],
		["common_cable_coil","旧数据线束",0,[2,2],"cable",[],["electronics"],"线头用不同颜色的胶带标好，铜芯尚未氧化。"],
		["common_tool_pouch","巡检工具收纳匣",0,[3,2],"case",["dam","harbor","hell"],["tools"],"内衬保留着各种工具的压痕，整齐得像主人刚刚离开。"],
		["common_carpenter_pencil","工程记号笔",0,[1,1],"pen",[],["tools","documents"],"扁平笔杆削得很短，还能在潮湿的纸上留下线条。"],
		["common_hand_torch","铝壳手电筒",0,[1,2],"torch",[],["tools","household"],"旧式灯罩有几道划痕，作为灾前生活器物仍有人收购。"],
		["common_evacuation_map","折页疏散图",0,[2,2],"chart",[],["documents"],"红线圈出了集合地点，纸张已经沿折痕泛白。"],
		["common_memory_card","封签存储卡",1,[1,1],"chip",["dam","lab","harbor"],["electronics"],"写保护封签完好，里面保存着一份尚未整理的设备日志。"],
		["common_multimeter","指针万用表",1,[1,2],"gauge",[],["tools","electronics"],"表盘玻璃没有裂纹，指针仍能归零。"],
		["common_signal_antenna","伸缩信号天线",1,[3,1],"antenna",[],["electronics"],"三节镀铬天线顺滑伸展，底座印着旧通讯站标记。"],
		["common_film_pack","未曝光胶片盒",1,[2,2],"archive",["lab","harbor","heaven"],["documents","electronics"],"遮光封条完整，盒上的冲洗日期永远停在灾变前。"],
		["common_desk_radio","桌面应急收音机",1,[3,2],"radio",[],["electronics","household"],"旋钮上的频段刻度仍然清晰，扬声器罩保留着细密织纹。"],
		["common_numbered_keyring","编号铜钥匙圈",1,[1,1],"keyring",["dam","harbor","hell"],["tools","documents"],"钥匙不再对应现存门锁，但每枚铜牌都刻着一个名字。"],
		["common_sealed_letters","封存家书束",1,[2,1],"letters",[],["documents","household"],"几封没有寄出的信被细绳绑在一起，收件地址依然完整。"],
		["common_filter_mask","旧式滤尘面罩",1,[2,2],"mask",["lab","hell"],["medical","tools"],"滤芯已经失效，外壳保留着旧工业区的生产铭牌。"],
		["common_survey_chip","测绘校准芯片",2,[1,1],"chip",["dam","lab","heaven"],["electronics"],"金属触点封在透明片下，编号能对应一套精密测绘设备。"],
		["common_pocket_camera","袖珍胶片相机",2,[2,1],"camera",[],["documents","electronics","household"],"快门拨杆仍有清脆的回弹，皮套内侧压着小小的店铺印记。"],
		["common_caliper","精密游标卡尺",2,[3,1],"caliper",["dam","harbor","hell"],["tools"],"刻度线纤细清楚，保护套里附着一张检定证书。"],
		["common_voice_recorder","便携磁带录音机",2,[2,2],"recorder",[],["electronics","documents"],"透明磁带窗里还能看见最后一段采访录音的标签。"],
		["common_optics_case","封存光学器材箱",2,[3,2],"cooler",["lab","heaven"],["medical","electronics"],"缓冲泡棉稳稳固定着镜片，保存状态好得出人意料。"],
		["common_engraved_watch","刻字机械怀表",2,[1,1],"clock",[],["household","documents"],"背面刻着一次纪念远行的日期，指针停在清晨六点。"],
		["common_shipping_manifest","签章航运清单",2,[2,1],"letters",["dam","harbor"],["documents"],"完整印章与手写修订保留了最后一批物资的去向。"],
		["common_calibration_gauge","校验压力仪",2,[2,2],"gauge",[],["tools","medical"],"双量程表盘有独立校验封签，是设备收藏者偏爱的旧型号。"],
		["common_ticket_lamp","紫外验票灯",3,[2,1],"ticket_lamp",[],["tools","documents"],"灯头透出紫芒，褪色的船票在灯下显出暗纹。"],
		["common_tide_plate","潮痕玻璃底片",3,[2,2],"tide_plate",[],["documents","electronics"],"码头剪影下，一条银线记着底片曝光时的水位。"],
		["common_atomic_clock_module","恒温时钟模块",3,[1,1],"chip",["lab","heaven"],["electronics"],"微型屏蔽壳内封着高精度时基，铭牌保存完整。"],
		["common_polished_binocular","镀膜测距望远镜",3,[2,1],"binocular",["dam","harbor","heaven"],["tools","electronics"],"双镜筒内的分划线细如蛛丝，边缘镀膜仍泛着蓝光。"],
		["common_blueprint_tube","签名工程蓝图筒",3,[3,1],"blueprint",[],["documents","tools"],"防潮筒里是一组带设计师签名的完整工程蓝图。"],
		["common_survey_camera","工业测绘相机",3,[2,2],"camera",["dam","harbor","hell"],["electronics","tools"],"方形机身保留校准接口，镜头旁贴着最后一次巡检日期。"],
		["common_spectrometer","便携光谱分析仪",3,[3,2],"analyzer",["lab","hell","heaven"],["medical","electronics"],"检测窗口的滤光片齐全，屏幕上的校准网格仍可辨识。"],
		["common_mechanical_seal","精制机械密封件",3,[1,1],"mechanical_seal",["dam","harbor","hell"],["tools"],"密封环被原厂油纸妥善包裹，序列号显示它来自停产的精密系列。"],
		["common_embossed_archive","烫印档案夹",3,[2,1],"book",[],["documents"],"厚封皮夹住整套编号资料，封面的银色烫印仍然锐利。"],
		["common_portable_scope","便携示波记录仪",3,[2,2],"analyzer",["lab","heaven"],["electronics","medical"],"折叠提手下有一排独立旋钮，是旧实验设施的精密遗物。"]
	]
	for row in rows:
		var zones:Array=row[5].duplicate();var themes:Array=row[6].duplicate();var size:Array=row[3].duplicate()
		_cache[str(row[0])]={"name":str(row[1]),"kind":"collectible","rarity":int(row[2]),"size":size,"zone":str(zones[0]) if zones.size()==1 else "all","loot_zones":zones,"loot_themes":themes,"common_loot33":true,"icon":str(row[4]),"value":int([50,150,500,1500][int(row[2])])*int(size[0])*int(size[1]),"desc":str(row[7]),"hint":"新生成%s容器的基础收藏品；%s。"%[_theme_label(themes),"五张搜打撤地图可见" if zones.is_empty() else "可在"+"、".join(zones.map(func(id):return {"dam":"潮汐水坝","lab":"灰塔研究所","harbor":"赤港","hell":"地狱","heaven":"天堂"}[id]))+"发现"]}
	_freeze(_cache)
	return _cache

static func theme_for(loot_kind:String)->String:
	if loot_kind in ["office","documents","archive"]:return "documents"
	if loot_kind in ["tech","electronics","chip","chips"]:return "electronics"
	if loot_kind in ["medical","medicine"]:return "medical"
	if loot_kind in ["weapons","weapon","police","armory","tools","fuel","ammo","ammunition"]:return "tools"
	if loot_kind in ["secure","signature"]:return ""
	return "household"

static func pool(map_id:String,loot_kind:String,quality:int)->Array:
	var eligible:Array=[];var preferred:Array=[];var theme:String=theme_for(loot_kind)
	for id in definitions():
		var data:Dictionary=definitions()[id]
		if int(data.rarity)!=quality or (not data.loot_zones.is_empty() and map_id not in data.loot_zones):continue
		eligible.append(id)
		if theme=="" or theme in data.loot_themes:preferred.append(id)
	return preferred if not preferred.is_empty() else eligible

static func _theme_label(themes:Array)->String:
	var names:Dictionary={"documents":"办公档案","electronics":"电子设备","medical":"医疗器材","tools":"工程工具","household":"生活储物"}
	return "、".join(themes.map(func(key):return names[key]))

static func _freeze(value)->void:
	if value is Dictionary:
		for child in value.values():_freeze(child)
		value.make_read_only()
	elif value is Array:
		for child in value:_freeze(child)
		value.make_read_only()
