extends RefCounted
## Each treasure has an authored silhouette shared across the inventory and archive.
static func definitions()->Dictionary:
	var rows:Array=[
		["dam_gold_ingot","水工纪念金锭","dam",[1,1],"ingot","坝体竣工时铸造的小金锭，侧面刻着第一批建设者的姓名。"],
		["dam_diving_helmet","鎏金深潜头盔","dam",[2,2],"diving_helmet","圆形舷窗仍保持密封，头盔内侧留下水库勘探队的标记。"],
		["dam_waterwheel_model","水轮机剖面模型","dam",[3,2],"waterwheel","铜金叶片围绕透明轴承排列，记录着旧坝的机械工艺。"],
		["lab_dna_display","双螺旋金质标本","lab",[1,3],"dna","实验室颁给首席研究员的双螺旋雕塑，底座保留签名。"],
		["lab_microscope","典藏精密显微镜","lab",[2,2],"microscope","旋转物镜镀有淡金色薄膜，载物台下仍有校准封签。"],
		["lab_quantum_cube","量子记忆立方","lab",[3,3],"quantum_cube","透明晶格中嵌着一枚金色核心，封套标明仅供展示。"],
		["harbor_gold_record","航海之歌金唱片","harbor",[2,2],"gold_record","一张为远航归来的船员灌录的金唱片，纸套已经遗失。"],
		["harbor_ship_bottle","金帆瓶中船","harbor",[3,1],"ship_bottle","三面金帆在细长玻璃瓶里展开，船尾有手绘的港口编号。"],
		["harbor_sextant","御用航海六分仪","harbor",[3,2],"sextant","扇形量角弧与反光镜保存完好，曾陪伴数代船长远航。"],
		["hell_obsidian_idol","黑曜角兽金像","hell",[2,2],"horn_idol","黑曜石躯壳上镶着金纹，双角对着旧熔炉的方向。"],
		["hell_furnace_key","熔炉金钥","hell",[1,3],"furnace_key","粗大的齿口已经不匹配任何锁具，钥柄却始终温热。"],
		["hell_flame_reliquary","余火圣龛","hell",[3,2],"reliquary","金属格栅护着橙色琥珀，原本被当作不熄火种供奉。"],
		["heaven_golden_harp","云穹金竖琴","heaven",[2,3],"harp","六根琴弦连接月牙形琴架，铭牌上只刻着一段乐谱。"],
		["heaven_orrery","鎏金行星仪","heaven",[3,3],"orrery","数枚小行星围绕蓝色中心球排列，底座的刻度对应旧星历。"],
		["heaven_censer","羽冠香炉","heaven",[2,2],"censer","羽翼形提梁环抱着金色炉身，银白烟痕留在炉口。"],
		["global_gold_lighthouse_pin","灯守金徽","all",[1,1],"lighthouse_pin","深蓝珐琅中央嵌着一座浮雕灯塔。灯塔值夜人的姓名刻在背面。"],
		["global_gold_harmonica","船匠金口琴","all",[1,1],"gold_harmonica","镀金盖板下还有十枚簧片。窄边的两处凹痕是主人握琴时留下的。"],
		["global_gold_enamel_box","海蓝珐琅匣","all",[1,1],"enamel_box","原本用来装薄荷糖的小匣子。海蓝釉面仍留着手绘浪纹。"],
		["global_gold_pocketwatch","铭刻金怀表","all",[1,1],"gold_pocketwatch","珐琅表盘停在五时十七分，背盖刻着末班渡船的航次。"],
		["global_gold_oil_lamp","微型航标灯","all",[1,1],"buoy_lamp","港务学徒的结业纪念品。蓝色透镜围着一根早已干涸的细灯芯。"],
		["global_gold_phonograph","镀金留声蜡筒","all",[1,1],"gold_cylinder","刻槽刚好容下一段短歌。末尾几圈被盐蚀磨平，只剩金属轴上的编号。"],
	]
	var result:Dictionary={}
	for row in rows:
		var hint := "五张战区的贵重物资容器和保险箱。" if row[2]=="all" else "所属战区的贵重物资容器和保险箱；按金色品质池抽取，不提高红色或彩色掉落率。"
		result[row[0]]={"name":row[1],"kind":"collectible","rarity":4,"zone":row[2],"size":row[3],"icon":row[4],"value":50000*int(row[3][0])*int(row[3][1]),"desc":row[5],"gold_collection41":true,"hint":hint}
	var global_rows: Array=[
		["gold_meridian_dial","子午日晷",[2,2],1.25,"三角晷针的阴影越过黄铜刻度，盘沿由船匠手刻。"],
		["gold_tide_ruler","鎏金验潮尺",[2,1],1.35,"四折标尺的铰链仍然灵活，末端留着潮泥的痕迹。"],
		["gold_ceremonial_goblet","金杯",[1,1],1.4,"小金杯的杯沿布满手工敲出的细纹，底座刻着宴会的日期。"],
		["gold_engraved_spoon","金勺",[1,1],1.1,"勺柄的花纹被经年使用磨得发亮，末端刻着一枚小船。"],
		["gold_rtx3090","3090 显卡",[2,1],2.0,"原装散热器还在，风扇叶片上只落了一薄层灰。"],
		["gold_harbor_whistle","金质领航哨",[1,1],1.3,"一枚交接靠港信号用的短哨，尾环还接着一截蓝色细绳。"],
		["gold_pocket_lighter","鎏金煤油打火机",[1,1],1.2,"黄铜盒盖扣得很紧，壳身仍能辨认出鎏金花叶纹。"],
		["gold_blown_i7","爆缸i7",[1,1],1.6,"顶盖被过热烧出了一圈暗痕，边缘的触点还保持着原来的光泽。"],
		["gold_salvage_satellite_model","卫星模型",[2,2],1.55,"两片深蓝太阳能板还会沿着黄铜铰链折叠，底座带着旧观测站的编号。"],
		["gold_salvage_field_telescope","黄铜野外远镜",[2,1],1.4,"前两节铜管可以完全收进镜筒，皮盒的扣带换过两次。"],
		["gold_salvage_gyro_rangefinder","琥珀陀螺测距仪",[2,2],1.5,"内两圈支架托着琥珀玻璃，用来校准夜间观测的方位。"],
		["gold_salvage_access_fob","金质工位钥扣",[1,1],1.3,"带齿金边围着深色旋盘，尾部保留着一枚便于戴手套开启的铜扣。"],
		["gold_salvage_coolant_impeller","冷却机金叶轮",[1,1],1.55,"设备下线时留作样本的首件叶轮。每枚叶片的边角都用手磨过。"],
		["gold_salvage_marine_compass","海青电磁罗盘",[2,2],1.3,"黄铜表圈固定在海青搪瓷壳上，拔掉电源后仍能按机械刻度读数。"],
	]
	for row in global_rows:
		var size: Array = row[2]
		var value_multiplier: float = row[3]
		result[row[0]]={"name":row[1],"kind":"collectible","rarity":4,"zone":"all","size":size,"icon":row[0],"value":roundi(50000*int(size[0])*int(size[1])*value_multiplier),"value_multiplier":value_multiplier,"desc":row[4],"gold_collection41":true,"hint":"五张战区的金色收藏品池，包括贵重物资容器和保险箱。"}
	return result
