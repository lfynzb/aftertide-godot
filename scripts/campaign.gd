class_name CampaignData
extends RefCounted

const ZONE_NAMES={"island":"雾岸岛","city":"临江市","hometown":"临川故乡"}
const DIALOGUES={
	"radio":{"title":"第一章 · 电波中的家书","text":"短波电台在杂音里恢复了声音。\n\n“……雾岸撤离船，请前往临江市南岸。家属登记在人民路警察局。”\n\n录音的最后，是父亲的声音：\n“小舟，我和你妈都还活着。她伤了脚，我们跟着撤离队。先去警察局找登记，别担心。”\n\n你把频率记在手心。先清理码头，带上物资修好渡船。"},
	"archive":{"title":"第二章 · 撤离登记簿","text":"你翻开警局档案柜，终于在一长列名字中找到了父母。\n\n父亲：林建平。母亲：周慧。\n去向：市立医院临时救治点。\n备注：携带临川户籍证件，计划随最后一班乡镇撤离车离开。\n\n登记簿的夹页上写着：‘伤员走西门，不要靠近中心广场。’\n\n下一步，去市立医院寻找他们的病历。"},
	"hospital_note":{"title":"第二章 · 留在医院的便条","text":"护士站的转运名单还压在药箱下。母亲的名字后面，有父亲熟悉的字迹。\n\n“小舟，妈的脚已经包好了。城里停了电，我们跟邻居沈伯的车回临川。家门口的银杏树还在，旧地下室能避风。\n\n如果药还能找到，带一点回来。我们等你。”\n\n名单背面标着东北公路检查站。找到那里的撤离车，修好它就能回家。"},
	"neighbor_note":{"title":"第三章 · 邻居留下的路标","text":"沈伯家的窗台上放着一张新写的纸条。\n\n“小舟，如果回来看到这张纸，你爸妈都在家。你妈的脚需要换药，你爸去找药时划伤了手。别敲太响，地下室的人会害怕。”\n\n纸条旁边画着你从小走过的巷子，还有那棵银杏树。\n\n带一个急救包，或者三卷干净绷带和一瓶水，去敲自己家的门。"},
	"reunion":{"title":"终章 · 灯还亮着","text":"你在门上轻轻敲了三下。\n\n门后先是一阵沉默，然后是母亲带着颤音的一声：“小舟？”\n\n父亲推开门，手上的旧纱布还没有换。他看着你，像是终于能放下背了很久的东西。\n\n你把药和背包放在桌上。母亲握住你的手，说锅里还有半碗热粥。\n\n城市的灯灭了很多盏，家里这一盏还亮着。\n\n主线完成。你可以继续在三个地区搜集物资、建造住处，带着家人的希望活下去。"}
}

static func objective(zone:String,flags:Dictionary)->Dictionary:
	if flags.get("family_reunited",false):
		return {"chapter":"归途完成 / 继续生存","title":"家里的灯还亮着","detail":"父母已团聚。三个地区可以往返，背包和基地进度都会保留。"}
	if zone=="island":
		if flags.get("departed",false):return {"chapter":"01 / 雾岸岛","title":"渡船已经修好","detail":"在旧渡口按 E 返回临江市；沿途储存、搜集所需物资。"}
		if not flags.get("first_loot",false):return {"chapter":"01 / 雾岸岛","title":"整理行囊，搜集补给","detail":"按 E 查看营地箱子，选择拿取。Tab 拖动整理，R 旋转物品。J 查看路线。"}
		if not flags.get("radio_found",false):return {"chapter":"01 / 雾岸岛","title":"找到北山电台","detail":"调查北山信号站的无线电。警察局有武器，诊所提供医疗品。"}
		if not flags.get("boss_defeated",false):return {"chapter":"01 / 雾岸岛","title":"拿到港务钥匙","detail":"击败旧码头守关者，拾取钥匙。红圈蓄力时后退避开重击。"}
		return {"chapter":"01 / 驶向临江市","title":"修复渡船","detail":"燃油 2、金属废料 6、电子元件 2。带上港务钥匙，在渡船旁按 E。"}
	if zone=="city":
		if not flags.get("city_archive",false):return {"chapter":"02 / 临江市","title":"查找父母的撤离登记","detail":"去人民路警察局，调查撤离档案柜。城市超市、药房和车库有分类补给。"}
		if not flags.get("hospital_found",false):return {"chapter":"02 / 临江市","title":"他们曾经来过医院","detail":"到市立医院护士站调查转运便条。备好药品，再向东北公路出发。"}
		return {"chapter":"02 / 回家的公路","title":"修好撤离车，返回临川","detail":"在东北公路检查站按 E；首次修车需要燃油 2、金属废料 4。装备和等级随行。"}
	if not flags.get("neighbor_found",false):return {"chapter":"03 / 临川故乡","title":"循着熟悉的街巷","detail":"寻找沈伯家的窗台纸条。J 打开地图，了解老街、诊所和自家老屋的位置。"}
	return {"chapter":"03 / 灯火仍在","title":"带药回家，敲响家门","detail":"带急救包 1，或绷带 3，到银杏老屋按 E。父母在等你。"}
