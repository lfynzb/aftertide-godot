import json,re,pathlib,math
root=pathlib.Path(__file__).resolve().parents[1]
raw=json.loads((root/'docs/4.2数值导出原始.json').read_text())
def source(file,function):
 lines=(root/file).read_text().splitlines()
 line=next((n for n,s in enumerate(lines,1) if re.search(r'func\s+'+re.escape(function)+r'\(',s)),None)
 return {'file':file,'function':function,'line':line}
def refs(*pairs):return [source(*p) for p in pairs]
quality=['白','绿','蓝','紫','金','红','彩']
report={
 'version':'4.2','date':'2026-11-16','status':'4.2数值定稿后导出；装甲与收纳完整矩阵见4.2装甲与售价数值.json。真实数字由Godot公开函数直接计算。',
 'raw_data_file':'docs/4.2数值导出原始.json','export_script':'tests/export_numeric_framework42.gd',
 'scope':['单人搜打撤','不清档、不重置金币','不改本轮Boss机制','未测试多人'],
 'units':{'currency':'当前屏幕显示的金币，所有导出数字已完成旧货币÷10。','distance':'游戏世界像素；不应当作现实米数。','DPS':'无护甲、全部命中、白弹、+0、无配件无芯片无词条；含默认5%暴击率与1.5倍暴伤的期望值。持续DPS包含装填。不是实战承诺。','armor':'小数表示减伤比例；弹药穿透是百分比点/模型输入，不是统一忽略护甲百分比。'},
 'economy':{
  'actual_pipeline':'旧名义价内部计算→一次÷10向零取整→最终回收÷3向下取整；红/彩收藏品再×10。新四档装甲与收纳用当前购价定义，白装本体回收为购价约1/3。',
  'new_game_coins':30000,
  'gun_purchase':'当前金币 = floor(原2.0枪价 × 0.75 / 10)，商店枪为白色+0。',
  'gun_sale':'白色空枪本体回收约购价2/9，因为原名义本体估值为名义商店价÷1.5，然后回收÷3。没有把购买价再除3。',
  'gun_quality_value_scales':[1,2,4.375,10,25,62.5,250],
  'base_value_formula':'本体估值 × 数量 × (1 + 0.08×强化等级) × (1 + 0.04×词条数)，加已装配件、芯片与弹药估值后整体取整。玩家强化的武器另有已支付成本溯源上限，防止低价强化套利。',
  'bound_item_sale':'价格为0的物品也可提交出售，获得0金币；并不改变该物品用于任务或装备状态的其他限制。',
  'rarity_treasure_unit_nominal':[500,1500,5000,15000,50000,200000,600000],
  'treasure_formula':'每格名义基价×占格数×特殊收藏品系数，按统一币值与出售规则计算；红/彩收藏品最后乘10。同品质特殊系数可使价值不完全按面积排序。实际每件估值见collectibles数组。',
  'redeem_note':'测试模式与兑换码可以注入大量金币，不纳入正常搜打撤收益平衡。旧存档金币按既有货币版本迁移一次，本轮不再次除10。',
  'sources':refs(('scripts/catalog.gd','_calculate_item_sale_value'),('scripts/catalog.gd','_item_value'),('scripts/expedition.gd','shop_offers'),('scripts/economy.gd','amount'),('scripts/expedition.gd','reset'))
 },
 'weapons':{
  'count':len(raw['weapons']),
  'bands':[{'category':c,'name':n,'count':sum(w['category']==c for w in raw['weapons']),'purchase_min':min(w['purchase_coins'] for w in raw['weapons'] if w['category']==c),'purchase_max':max(w['purchase_coins'] for w in raw['weapons'] if w['category']==c)} for c,n in [('entry','入门'),('advanced','进阶'),('elite','高阶')]],
  'model_axis':'入门/进阶/高阶是枪械型号分档；白到彩是强化品质。两者不能混为一谈。',
  'role_note':'单发狙击不以持续DPS排名：巴雷特单发408、射程1430、基础穿透0.32；M249白装持续DPS约455.8、但装填慢/噪音大。角色用单发、续航、穿透、射程、声传播共同区分。',
  'burst_formula':'伤害×弹药伤害倍率×[1+暴击率×(暴伤倍数−1)]÷射击间隔',
  'sustain_formula':'期望单次伤害×弹匣数÷(弹匣数×射击间隔+装填秒数)',
  'base_growth':'L级、late=max(0,L−25)：伤害乘(1+0.045L+0.025late)，射击间隔/装填乘max(0.2,1−0.006L)，暴击率+0.0015L，暴伤+0.008L；再叠词条、芯片、配件。',
  'bounds':{'critical_chance':0.85,'minimum_cooldown_reload_multiplier':0.2,'view_range_multiplier':[0.7,2.0],'accuracy_multiplier':[0.25,4.0],'penetration':0.9},
  'sources':refs(('scripts/catalog.gd','weapon_models'),('scripts/catalog.gd','weapon_profile'),('scripts/catalog.gd','_calculate_weapon_stats'),('scripts/catalog.gd','_calculate_enhancement_stats'))
 },
 'progression':{
  'qualities':[{'level':n,'quality':q,'natural_chip_slots':s,'gear_affix_slots':min(5,n//10)}for n,q,s in zip([0,5,10,15,20,25,80],quality,[0,1,1,2,3,4,5])],
  'level_cap':100,'affix_unlock':'每10级多1条本体词条，最多5条；+25红装只有2条，+50为5条。芯片的词条数按芯片颜色1到7条。',
  'success':'目标等级≤50必成功；51→100成功率从85%线性减至36%，每级减1个百分点。',
  'failure':'目标>50失败时，未保护则等概率掉1或2级；有保护只保等级，不加成功率。金币每次尝试都会消费。',
  'protection':'失败时消耗目标等级−50张保护卡；成功不消耗。勾选保护时数量不足会拒绝强化。',
  'price':'防弹系列基准强化价锚定上一版vest历史曲线，入门/进阶/高阶武器严格×2/3/4。已包含工坊全体×2；当前等级≥50再×2。价格取当前等级，掉级会对应变更报价。',
  'milestone':'+5/+10/+15/+20/+25品质跨阶造成价格尖峰；例如SCAR19→20为363336，20→21为38208，24→25为1081392。不是总价卡在上次的显示bug。',
  'risk_math':'无保护时每次期望级差=2.5×成功率−1.5；目标+76时期望0，+77以上为负。后段应使用Boss保护卡，而非把自动强化理解为必然一路上升。',
  'auto':'连续强化每次独立付费并重新报价，主动停止、余额不足、最高等级或条件变化时停。',
  'sources':refs(('scripts/catalog.gd','quality_for_level'),('scripts/catalog.gd','affix_limit'),('scripts/survival.gd','plugin_capacity'),('scripts/expedition.gd','enhancement_cost_at_level'),('scripts/expedition.gd','cost_preview'),('scripts/expedition.gd','upgrade_item'))
 },
 'reroll':{
  'group_rule':'所有未锁定词条一起洗；锁定勾选免费，每次洗练才把维护费加入总价。全锁定不能洗。',
  'gear_no_locks_formula':'当前金币=7000+400×等级；例如+50为27000，+100为47000。',
  'chip_base_current_coins':[300,800,2000,5000,14000,36000,120000],
  'lock_formula':'每锁1条，洗练基础费用加35%；旧名义币取整后再÷10、全体×2，实际以quote为准。',
  'roll_quality_probabilities_percent':[48,24,13,7,4.5,2.5,1],
  'value_scale_by_quality':[.55,.75,1,1.25,1.55,1.90,2.35],
  'initial':'新生成的词条从白色起，洗练才会出更高档；已有旧词条保留数值与合法槽位。',
  'chip_categories':['远程','近战','防具','背包/弹挂'],
  'no_in_raid_chip_changes':'局内不能装卸芯片，基地操作后预热属性缓存；不是可永久缓存而忽略弹药变化。',
  'sources':refs(('scripts/expedition.gd','_affix_group_quote'),('scripts/expedition.gd','_roll_affix_quality'),('scripts/catalog.gd','roll_affix_value'),('scripts/catalog.gd','normalize_plugin'))
 },
 'maps_and_loot':{
  'source_rule':'表中地图压力、入场费、难度权重均由RaidCatalog公开函数直接导出；common_zombie_hp与boss_hp复用_spawn_enemies公式。',
  'boss_hp_formula':'基础262.5×地图压力×难度health×Boss战斗health_mult×生物Boss10倍×Boss型号health；战斗health_mult已包含绝望1.30/无人生还1.60，不能重复再乘。',
  'zombie_hp_formula':'普通僵尸基础75×地图压力×难度health×普通战斗health_mult×生物小怪5倍。人类守卫不乘生物倍数。',
  'damage_formula':'技能原始伤害×战斗damage_mult×地图压力×难度damage，再按玩家护甲/独立减伤/护盾结算。人类枪弹另用武器伤害×弹药×暴击×0.38×战斗damage_mult。',
  'loot_definition':'red_chance是单次保险箱地图红藏独立判定经保留率后的概率；不是整个箱子的“任意红色概率”，不是整局至少一件概率。secure_top是心、泪各自概率；rainbow_boss是一次Boss彩藏池判定。',
  'quality_weights':'常规物资颜色抽签权重与稀有收藏独立判定不同；地图保留率后另补白绿蓝紫基础藏品。不能把所有概率简单相加作最终箱子概率。',
  'no_empty_containers':'新生成普通容器至少补1件白绿蓝紫藏品，保险箱/办公/文档/档案至少补2件。敌人包、地面掉落和已经搜空的容器不适用。',
  'enemy_guns':'前三图人类守卫枪池无高阶型号；普通档NPC强化不超过19，不出金红装备。地狱/天堂才可带高阶枪。野外装备等级前3图最高25，地狱/天堂最高50。',
  'salvage':'掉落等级=min(50,max(0,原等级−clamp(floor(0.4×原等级),10,50)))；如25→15、50→30、100→50。先实际战斗属性，死亡后副本降级，不改玩家物资。',
  'biological_loot':'僵尸/Boss以芯片、药品、收藏品为主，不使用人类枪/甲掉落；地狱镰刀、天堂剑是明确近战例外。',
  'drop_changes':'4.1红芯片20%降为金芯片；附件追加率武器容器75%、工具/装备38%、科技/保险箱28%、其他8%，再乘地图保留率。顶级配件只进入武器类来源。4.2本轮不提高Boss及收藏品独立掉率。',
  'sources':refs(('scripts/raid_catalog.gd','maps'),('scripts/raid_catalog.gd','entry_fee'),('scripts/raid_catalog.gd','map_loot_profile'),('scripts/raid_catalog.gd','roll_loot'),('scripts/raid_catalog.gd','boss_pressure_adjustment'),('scripts/main.gd','_spawn_enemies'),('scripts/main.gd','_hurt_player'),('scripts/enemy_recovery.gd','recovered_level'))
 },
 'defense_and_target':{
  'armor_framework':'四档甲的型号、价格、减伤上限见装甲专表。玩家枪弹按头/胸/腿命中部位算护甲，再叠背包/弹挂支持与伤害缓释。非枪伤采用全身护甲汇总，走不同上限。',
  'shield':{'player_max':5000,'regen_per_second_max':1000,'recharge_delay_after_damage_seconds':2.4,'notes':'伤害先经过减伤，再由护盾吸收，剩余扣血；被持续命中时回盾暂停。'},
  'incoming_slots_percent':{'helmet':18,'vest':62,'legs':20},
  'growth_health':'搜打撤生命基础100，20级成长最高300；体力/移速/恢复仍各5级。',
  'target':'最终难度以全套+50、合理紫/红词条可通过走位和治疗打过为目标，不以站桩无伤作为标准。+80/+100是后续追求，不应成为进入最终图的硬性门槛。',
  'existing_evidence':'4.1自然无人生还米迦勒63191.856HP，+50紫词条SCAR含换弹约56.34秒；撒旦54526.752HP约39.86秒。是之前专项基准，不是本轮改甲后的全流程通关验证；4.2应以新装甲验证为准。',
  'sources':refs(('scripts/survival.gd','armor_for_slot'),('scripts/survival.gd','max_shield'),('scripts/survival.gd','absorb_damage'),('scripts/survival.gd','max_health'),('scripts/main.gd','_enemy_armor_protection'),('scripts/main.gd','_roll_hit_slot'))
 },
 'skins':{'single':100000,'ten':1000000,'base_skin_probability':.01,'pity_any_skin':80,'hidden_probability_given_skin':.125,'separate_pools':['AK47 火神','SCAR-H 虹谱','AWM 星渊'],'mean_draws_to_any_skin_with_pity':(1-.99**80)/.01,'notes':'80抽保任意皮肤，不是隐藏款；没皮肤时给30发弹药。每池单独累计保底，普通七款+隐藏一款等权。含硬保底后的长期皮肤率会高于1%基础概率。','sources':refs(('scripts/skins.gd','series_defs'),('scripts/skins.gd','roll'))},
 'audit_findings':[
  {'priority':'本轮修正','problem':'同品质甲仅名字不同，白价同470；缺少战术胸甲及重型头腿，旧减伤曲线在高等级容易一齐封顶。','action':'已统一四档各三部位型号表、价格与型号减伤上限，保留原装备ID；装甲专项26261项断言通过。'},
  {'priority':'本轮修正','problem':'48格帆布包和224格重载包白价都650，弹挂12到70格白价都470，容量选择缺少经济代价。','action':'已统一容量/减重/负重购价阶梯；7款背包650至10000金币、5款弹挂400至7000金币。白装回收为购价约1/3，原强化报价不变。'},
  {'priority':'后续优先','problem':'历史名义币、当前币、回收比、收藏品特例分散，阅读源码时容易重复乘除。','action':'保留存档货币版本，后续把只读价格表逐步迁成当前金币；统一所有UI调用一个quote入口并显示来源。不要再直接全局乘除玩家存档。'},
  {'priority':'后续优先','problem':'+20/+25品质升级尖峰远高于邻级费用，玩家容易误认为刷新错误。','action':'本轮报告解释；下一步把普通强化服务费与跨品质突破费分行展示，避免以稀有度估值差间接生成费用。保留现总价先做UI透明化再平衡。'},
  {'priority':'后续验证','problem':'护甲、独立免伤、全身护盾和地图压力是多层防御，单看护甲百分比看不出真实生存时间。','action':'固定白/紫/红弹威胁场景，对+25/+50/+80/+100记录实际受击次数、断盾时间与Boss TTK，针对偏离改一层，不同时乘多个全局倍率。'},
  {'priority':'保持','problem':'高阶狙击价格高但持续DPS低于冲锋枪，若只按DPS定价会抹掉穿透/射程/单发特色。','action':'报告展示角色维度；后续对人类重甲的有效单发伤害与远距离命中收益测量后再调价。'}
 ],
 'roadmap':[
  {'stage':'先稳住当前框架','status':'建议，未实现','effort':'小到中','features':['强化报价拆成升级费/突破费/保护用量','交易弹窗统一购价、回收价、已装内容明细','保存后每版跑买卖无套利、降级报价、+50终局伤害基线'],'acceptance':['同档与跨档价格严格单调','同一件物品各UI回收价一致','旧档金币/装备/皮肤/图鉴不丢失']},
  {'stage':'科技系列装甲','status':'建议，未实现','effort':'中','features':['保留重型作为物理防护顶档，科技甲以护盾延迟、元素抗性或能量转移形成分支','购价先试重型的2到3倍，通过实验室/地狱/天堂专属任务或图纸解锁','限制同槽科技模块互斥，避免全加成堆满导致所有旧甲过时'],'tradeoff':'科技甲不再无限抬纯减伤上限；用重量、耗能或护盾恢复条件换特色。','acceptance':['同强化下至少有一个场景重型甲仍优于科技甲','+50现装仍可打最终图','退出/恢复行动保留科技状态且不重复收益']},
  {'stage':'更丰富的长期系统','status':'建议，未实现','effort':'中到大','features':['枪械熟练度：解锁操作特色和外观，不永久叠无上限伤害','保险/维修：先试可选回收机制，避免无条件加维护负担','阵营委托和周常特殊容器：用任务路线分散刷同一个Boss','训练靶场：实测装甲对照、DPS、噪音吸引半径','多人重新开放前单独做权威掉落/伤害/断线恢复测试'],'acceptance':['每个新系统先单独有存档字段版本与迁移','长期金币支出建立在正常带出收益样本上','多人仍保持关闭，不能以本轮单人检查代替联机验证']}
 ]
}
# Dynamic locations reflect current source snapshot; rerun after final edits.
(root/'docs/4.2数值框架审计.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
print('audit written',len(json.dumps(report,ensure_ascii=False)),'characters')
