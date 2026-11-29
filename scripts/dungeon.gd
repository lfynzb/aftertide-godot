extends Node2D
## Independent, persistent roguelite run; no extraction money or items cross modes.
var game:Node
var ui:CanvasLayer
var phase:String="camp"
var ui_mode:String=""
var floor_index:int=0
var run_seed:int=0
var run_number:int=0
var kit_choices:Array=[]
var selected_kit:String=""
var rewards:Array=[]
var buffs:Dictionary={}
var cleared:Array=[]
var meta:Dictionary={"echoes":0,"best_floor":0,"runs":0,"growth":{"arsenal":0,"power":0,"agility":0}}
var floor_clock:float=0
var mechanic:String=""
var mechanism_nodes:Array=[]
var channel_index:int=-1
var channel_progress:float=0
var last_pulse:int=-1
var last_summon:int=-1
var floor_kills:int=0
var run_kills:int=0
var total_earned:int=0
var exit_point:Vector2=Vector2.ZERO
var _sequence:int=0
const KITS=[
	{"id":"assault","name":"先锋突击","guns":["m4a1","glock17"],"armor":["helmet","vest","tactical_legs","military_pack","tactical_rig"],"desc":"均衡步枪与手枪。充足备弹，适合第一次深入。"},
	{"id":"breach","name":"破门尖兵","guns":["benelli_m4","ump45"],"armor":["ballistic_helmet","plate_carrier","armored_legs","hiking_pack","assault_rig"],"desc":"霰弹清群、冲锋枪补位。重甲支持近距离突入。"},
	{"id":"marksman","name":"远距猎手","guns":["awm","mp5"],"armor":["helmet","vest","padded_legs","reinforced_pack","tactical_rig"],"desc":"高倍镜狙击优先击杀威胁，冲锋枪处理贴脸敌人。"},
	{"id":"archer","name":"静默游侠","guns":["compound_bow","glock17"],"armor":["cap","jacket","tactical_legs","expedition_pack","light_rig"],"desc":"复合弓低声响引怪，轻装游走；手枪应对群体。"},
	{"id":"support","name":"持续火力","guns":["m249","usp45"],"armor":["helmet","plate_carrier","padded_legs","military_pack","assault_rig"],"desc":"大弹链机枪控制走廊，换弹时需要利用掩体。"},
	{"id":"skirmish","name":"高速侧袭","guns":["vector","sks"],"armor":["helmet","vest","tactical_legs","hiking_pack","tactical_rig"],"desc":"高射速与中距精确射击搭配，适合持续移动。"}
]
const BOONS={
	"power":{"name":"强袭回响","desc":"本局伤害 +12%","color":"e9b879"},
	"haste":{"name":"疾速回响","desc":"本局射击/近战攻速 +10%","color":"8ddbb4"},
	"guard":{"name":"守护回响","desc":"本局额外承伤 ×0.92","color":"89bce8"},
	"reach":{"name":"长距回响","desc":"本局攻击距离 +12%、精准 +8%","color":"b9b2ed"},
	"stride":{"name":"轻羽回响","desc":"本局移速 +6%","color":"a1d2c3"},
	"leech":{"name":"再生回响","desc":"每次击杀回复 2 点生命","color":"df9ca2"},
	"forge":{"name":"淬火回响","desc":"当前七件装备各强化 +5，地牢最高 +50","color":"f0cd7c"},
	"sight":{"name":"洞察回响","desc":"本局视野 +10%、暴击率 +3%","color":"9fcef3"},
	"loader":{"name":"快装回响","desc":"本局换弹时间 −12%","color":"b4cd92"}
}

func _ready():
	z_index=24
	ui=preload("res://scripts/dungeon_ui.gd").new();ui.run=self;game.add_child(ui)

func _process(_delta:float):
	visible=game.game_mode=="dungeon" and phase in ["combat","portal"]
	if visible:queue_redraw()

func start(saved_meta:Dictionary={}):
	meta={"echoes":maxi(0,int(saved_meta.get("echoes",0))),"best_floor":maxi(0,int(saved_meta.get("best_floor",0))),"runs":maxi(0,int(saved_meta.get("runs",0))),"growth":{"arsenal":0,"power":0,"agility":0}}
	for key in meta.growth:meta.growth[key]=clampi(int(saved_meta.get("growth",{}).get(key,0)),0,10)
	phase="camp";floor_index=0;buffs.clear();cleared.clear();rewards.clear();mechanism_nodes.clear();total_earned=0;run_kills=0
	game.state.health=100;game.in_raid=false;game.world_seed=42
	game._switch_raid_world("dungeon",true);game.zombies.clear();exit_point=game.world.get_dungeon_data().exit
	open_page("camp");game.save_game(false)

func begin_run():
	if phase not in ["camp","over","victory"]:return
	meta.runs=int(meta.runs)+1;run_number=int(meta.runs)
	run_seed=absi((str(Time.get_unix_time_from_system())+":"+str(run_number)+":"+str(Time.get_ticks_usec())).hash())
	var random=RandomNumberGenerator.new();random.seed=run_seed
	var pool:Array=[]
	for index in range(KITS.size()):pool.append(index)
	kit_choices.clear()
	for _i in range(3):kit_choices.append(pool.pop_at(random.randi_range(0,pool.size()-1)))
	phase="draft";floor_index=0;buffs.clear();cleared.clear();rewards.clear();run_kills=0;total_earned=0
	game.state.reset();game.state.set_progression_mode("dungeon");game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	game.state.health=100;game.state.stamina=100;game.state.buffs.clear();game.kills=0
	open_page("draft");game.save_game(false)

func choose_kit(choice:int)->bool:
	if phase!="draft" or choice<0 or choice>=kit_choices.size():return false
	var previous:Dictionary=game.state.serialize();var previous_kit:String=selected_kit
	var kit:Dictionary=KITS[int(kit_choices[choice])]
	selected_kit=str(kit.id)
	var level:int=10+int(meta.growth.arsenal)*2
	for pair in [["backpack",kit.armor[3]],["rig",kit.armor[4]],["helmet",kit.armor[0]],["vest",kit.armor[1]],["legs",kit.armor[2]],["weapon",kit.guns[0]],["secondary",kit.guns[1]]]:
		var entry:Dictionary=game.state._entry(str(pair[1]),1,0);entry.upgrade=level;GameCatalog.normalize_enhancement(entry)
		if game.state.catalog[entry.id].get("kind","")=="gun":
			var stats:Dictionary=GameCatalog.weapon_stats(entry);entry.ammo=int(stats.magazine);entry.ammo_rarity=2;entry.preferred_ammo_rarity=2
			if selected_kit=="marksman" and pair[0]=="weapon":entry.attachments={"optic":"scope_4x"}
		var received:Dictionary=game.state.receive_and_equip(entry,str(pair[0]))
		if not received.ok:
			game.state.deserialize(previous);selected_kit=previous_kit;ui.show_notice("这套装备暂时无法放入，已保留原物品。请重新选择。");return false
	game.state.select_weapon("weapon")
	_resupply(true);game.state.shield=game.state.max_shield();game.state.tick(0,false,false)
	floor_index=1;enter_floor();return true

func _resupply(full:bool=false):
	for slot in ["weapon","secondary"]:
		var gun:Dictionary=game.state.get_equipped(slot)
		if gun.is_empty():continue
		var stats:Dictionary=GameCatalog.weapon_stats(gun)
		var id:String=str(stats.get("ammo_type",""))
		if id=="":continue
		var reserve:int=maxi(24,int(stats.magazine)*(4 if full else 2))
		var needed:int=maxi(0,reserve-game.state.ammo_available(gun))
		if needed>0:_grant_supply(id,needed,2)
		game.state.reload_weapon(str(gun.uid))
	if game.state.count_item("medkit")<2:_grant_supply("medkit",2-game.state.count_item("medkit"),0)
	if full:_grant_supply("bandage",4,0)

func _grant_supply(id:String,qty:int,tier:int):
	if game.state.add_item(id,qty,tier):return
	game._add_drop(game.player_pos+Vector2(22,12),id,qty,tier)

func enter_floor():
	phase="combat";ui_mode="";ui.close();floor_clock=0;floor_kills=0;mechanism_nodes.clear();channel_index=-1;channel_progress=0;last_pulse=-1;last_summon=-1;_sequence=0
	game.zone_states.clear();game.world_seed=run_seed+floor_index*7919
	game._switch_raid_world("dungeon",true);game.zombies.clear();game.projectiles.clear();game.state.buffs.clear()
	var data:Dictionary=game.world.get_dungeon_data();exit_point=data.exit
	var random=RandomNumberGenerator.new();random.seed=game.world_seed+1907
	var points:Array=data.spawn_points.duplicate()
	var count:int=mini(40,9+floor_index*2)
	var kinds:Array=["zombie","zombie","runner","crawler","brute","screamer","volatile","spitter"]
	for index in range(count):
		var position:Vector2=points[random.randi_range(0,points.size()-1)]
		position=game._safe_point(position+Vector2(random.randf_range(-45,45),random.randf_range(-45,45)))
		if position.distance_to(game.player_pos)<220:continue
		var kind:String=str(kinds[random.randi_range(0,kinds.size()-1)])
		if floor_index>=2 and index%6==0:kind="gunner"
		if floor_index>=8 and index%11==0:kind="elite"
		game.zombies.append(make_enemy(kind,position,index))
	mechanic=""
	if floor_index%3==0:_add_boss_encounter(data)
	game.state.health=minf(100,game.state.health+22);game.state.stamina=100
	_resupply(false)
	game.hud.notify("第 %d 层：%s。清理敌人后选择奖励，再进入出口。"%[floor_index,mechanic_name() if mechanic!="" else "探索随机地牢"])
	game.save_game(false)

func make_enemy(kind:String,position:Vector2,index:int,variant:String="")->Dictionary:
	var random=RandomNumberGenerator.new();random.seed=run_seed+floor_index*13007+index*419+absi(kind.hash())
	var hp:float=float({"zombie":48,"runner":38,"crawler":30,"screamer":38,"volatile":35,"spitter":42,"brute":135,"gunner":62,"elite":90,"boss":190}.get(kind,48))
	hp*=1.0+minf(4,float(floor_index)*0.085)
	if kind=="boss":hp=(hp+floor_index*22)*1.25
	var entry:Dictionary={"id":"dungeon_%d_%d_%s"%[floor_index,index,kind],"kind":kind,"pos":position,"home":position,"spawn_anchor":position,"patrol_target":position,"patrol_timer":0.0,"health":hp,"max_health":hp,"shield":0.0,"shield_max":0.0,"shield_regen":0.0,"facing":Vector2.DOWN,"cooldown":random.randf_range(0.3,1.2),"alert":0.0,"stun":0.0,"phase":0.0,"windup":0.0,"shot_dir":Vector2.ZERO,"path":[],"repath":0.0,"wander":random.randf_range(0,TAU),"last_seen_pos":game.player_pos,"strafe_sign":1.0 if index%2==0 else -1.0,"tactic_timer":1.2,"search_time":0.0,"leashing":false,"territory_radius":1800.0,"boss_variant":variant,"boss_action":"idle","phase_max":1.0,"attack_counter":0,"charge_time":0.0,"charge_hit":false,"aggro_grace":0.0,"loot_dropped":false,"loadout":[],"gear_pressure":{"armor":1.0+floor_index*0.012,"shield":1.0+floor_index*0.025,"shield_regen":0.55},"dungeon_boss":kind=="boss","dungeon_haste":1.0,"dungeon_invulnerable":false}
	if kind in ["gunner","elite","boss"]:
		var guns:Array=["glock17","mp5","akm","sks"]
		var gun_id:String=str(guns[random.randi_range(0,guns.size()-1)])
		var level:int=clampi(floor_index+random.randi_range(-2,4),0,40)
		for id in [gun_id,"helmet","vest","padded_legs"]:
			var equipment:Dictionary={"id":id,"qty":1,"uid":"dg_%d_%d_%s"%[floor_index,index,id],"upgrade":level if id==gun_id else maxi(0,level-random.randi_range(0,7)),"progression_version":1,"rarity":0}
			GameCatalog.normalize_enhancement(equipment)
			if id==gun_id:
				var stats:Dictionary=GameCatalog.weapon_stats(equipment);equipment.ammo=int(stats.magazine);equipment.ammo_rarity=clampi(int(floor_index/4),0,5)
				entry.loadout.append({"id":stats.ammo_type,"qty":int(stats.magazine)*4,"rarity":equipment.ammo_rarity})
			entry.loadout.append(equipment)
	else:
		entry.loadout=[{"id":"axe" if kind=="brute" else "crowbar","qty":1,"rarity":0,"upgrade":mini(25,floor_index),"progression_version":1}]
	game._sync_enemy_defense(entry);entry.shield=entry.shield_max
	return entry

func _add_boss_encounter(data:Dictionary):
	var room:Rect2=data.rooms.back()
	var center:Vector2=game._safe_point(room.get_center())
	var cycle:int=int((floor_index/3-1))%4
	mechanic=["seals","pulse","twins","judgement"][cycle]
	var variant:String=["breaker","frost","captain","seraph"][cycle]
	game.zombies.append(make_enemy("boss",center,800,variant))
	if mechanic=="twins":game.zombies.append(make_enemy("boss",game._safe_point(center+Vector2(150,80)),801,"charger"))
	if mechanic=="seals":
		for angle in [0.4,2.5,4.6]:
			var point:Vector2=game._safe_point(center+Vector2.from_angle(angle)*140)
			mechanism_nodes.append({"pos":point,"cleared":false})
	_update_mechanism(0)

func tick(delta:float):
	if phase!="combat":return
	floor_clock+=delta
	_update_mechanism(delta)
	if game.state.health<=0:player_died();return
	if game.zombies.all(func(z):return float(z.health)<=0):clear_floor()

func _living_bosses()->Array:
	return game.zombies.filter(func(z):return z.kind=="boss" and float(z.health)>0)

func _update_mechanism(delta:float):
	var bosses:Array=_living_bosses()
	if bosses.is_empty():return
	for boss in bosses:boss.alert=6.0
	match mechanic:
		"seals":
			var remaining:int=mechanism_nodes.filter(func(n):return not bool(n.cleared)).size()
			for boss in bosses:boss.dungeon_invulnerable=remaining>0
			if channel_index>=0 and channel_index<mechanism_nodes.size():
				var node:Dictionary=mechanism_nodes[channel_index]
				if game.player_pos.distance_to(node.pos)>65 or game.hurt_timer>0:channel_index=-1;channel_progress=0
				else:
					channel_progress+=delta
					if channel_progress>=1.5:node.cleared=true;channel_index=-1;channel_progress=0;game.hud.notify("符柱已关闭，剩余 %d 座。"%maxi(0,remaining-1));game.save_game(false)
		"pulse":
			var cycle:float=fmod(floor_clock,8)
			for boss in bosses:boss.dungeon_invulnerable=cycle<5
			var pulse_index:int=int(floor_clock/8)
			if cycle>=4.4 and cycle<5 and pulse_index!=last_pulse:
				last_pulse=pulse_index
				var distance:float=game.player_pos.distance_to(bosses[0].home)
				if distance>90 and distance<260:game._hurt_player(24+floor_index,-1,"vest",0,bosses[0].home)
				game._effect("boss_slam",bosses[0].home,Color("8acfee"),0.55)
		"twins":
			for boss in bosses:boss.dungeon_haste=1.65 if bosses.size()==1 else 1.0
		"judgement":
			var cycle:float=fmod(floor_clock,7)
			var pulse_index:int=int(floor_clock/7)
			if cycle>=5 and pulse_index!=last_pulse:
				last_pulse=pulse_index
				var safe:Vector2=_safe_judgement_point(bosses[0].home)
				if game.player_pos.distance_to(bosses[0].home)<500 and game.player_pos.distance_to(safe)>105:game._hurt_player(26+floor_index,-1,"vest",0,bosses[0].home)
			if int(floor_clock/15)>last_summon:
				last_summon=int(floor_clock/15)
				if game.zombies.filter(func(z):return z.health>0).size()<35:
					for offset in [Vector2(-110,60),Vector2(110,60)]:
						_sequence+=1
						var enemy:Dictionary=make_enemy("crawler",game._safe_point(bosses[0].pos+offset),900+_sequence);enemy.summoned=true;enemy.alert=6;game.zombies.append(enemy)

func _safe_judgement_point(center:Vector2)->Vector2:
	return game._safe_point(center+Vector2.from_angle(float(int(floor_clock/7)%4)*PI/2)*155)

func enemy_killed(enemy:Dictionary):
	if bool(enemy.get("loot_dropped",false)):return
	enemy.loot_dropped=true;floor_kills+=1;run_kills+=1
	game.state.health=minf(100,game.state.health+int(buffs.get("leech",0))*2)
	if not enemy.get("summoned",false) and floor_kills%5==0:
		var gun:Dictionary=game.state.get_active_weapon();var stats:Dictionary=GameCatalog.weapon_stats(gun)
		if stats.get("kind","")=="gun":game._add_drop(enemy.pos,str(stats.ammo_type),maxi(6,int(stats.magazine)),2)

func clear_floor():
	if phase!="combat" or floor_index in cleared:return
	cleared.append(floor_index);phase="reward"
	var amount:int=10+floor_index*3+(20 if floor_index%3==0 else 0)
	meta.echoes=int(meta.echoes)+amount;total_earned+=amount;meta.best_floor=maxi(int(meta.best_floor),floor_index)
	game.projectiles.clear();game.state.health=minf(100,game.state.health+25)
	_generate_rewards();open_page("reward");game.save_game(false)

func _generate_rewards():
	var random=RandomNumberGenerator.new();random.seed=run_seed+floor_index*4703
	rewards.clear()
	var tier:int=clampi(int(floor_index/3),0,5)
	var ids:Array=[]
	for id in game.state.catalog:
		if game.state.catalog[id].get("kind","")=="plugin":ids.append(id)
	var id:String=str(ids[random.randi_range(0,ids.size()-1)])
	var chip:Dictionary=game.state._entry(id,1,tier)
	GameCatalog.normalize_plugin(chip)
	rewards.append({"type":"chip","entry":chip,"name":str(game.state.catalog[id].name),"desc":"%s · %d 条初始白色词条\n可带入本局，空间满时请先整理或改选增益。"%[GameCatalog.quality_name(chip),tier+1]})
	var pool:Array=BOONS.keys()
	for _i in range(2):
		var boon_id:String=str(pool.pop_at(random.randi_range(0,pool.size()-1)))
		rewards.append({"type":"boon","id":boon_id,"name":BOONS[boon_id].name,"desc":BOONS[boon_id].desc})

func choose_reward(index:int)->bool:
	if phase!="reward" or index<0 or index>=rewards.size():return false
	var reward:Dictionary=rewards[index]
	if reward.type=="chip":
		if not game.state.receive_entry(reward.entry):ui.show_notice("背包放不下芯片。先打开背包整理，或选择另外一项增益。");return false
	else:
		var id:String=str(reward.id);buffs[id]=int(buffs.get(id,0))+1
		if id=="forge":
			for slot in game.state.equipped:
				var gear:Dictionary=game.state.get_equipped(slot)
				if not gear.is_empty():gear.upgrade=mini(50,GameCatalog.progression_level(gear)+5);GameCatalog.normalize_enhancement(gear)
	phase="portal";rewards.clear();close_page();game.hud.close_panels();game.hud.notify("奖励已领取。可整理背包、安装芯片，再到出口进入下一层。")
	game.save_game(false);return true

func interact()->bool:
	if phase=="portal" and game.player_pos.distance_to(exit_point)<100:
		if floor_index%12==0:phase="victory";open_page("victory");game.save_game(false)
		else:floor_index+=1;enter_floor()
		return true
	if phase=="combat" and mechanic=="seals":
		for index in range(mechanism_nodes.size()):
			var node:Dictionary=mechanism_nodes[index]
			if not node.cleared and game.player_pos.distance_to(node.pos)<65:
				channel_index=index;channel_progress=0;game.hud.notify("正在关闭符柱：停留 1.5 秒，受伤或离开会中断。")
				return true
	return false

func interaction_hint()->String:
	if phase=="portal" and game.player_pos.distance_to(exit_point)<100:return "E  进入下一层" if floor_index%12!=0 else "E  完成本轮深入 / 继续深潜"
	if phase=="combat" and mechanic=="seals":
		for node in mechanism_nodes:
			if not node.cleared and game.player_pos.distance_to(node.pos)<65:return "E  关闭封印符柱 · 停留 1.5 秒" if channel_index<0 else "解除封印 %.1f / 1.5 秒"%channel_progress
	return ""

func continue_depth():
	if phase!="victory":return
	floor_index+=1;enter_floor()

func return_to_camp():
	if phase not in ["over","victory","camp"]:return
	start(meta.duplicate(true))

func player_died():
	if phase not in ["combat","portal","reward"]:return
	phase="over";channel_index=-1;game.projectiles.clear();game.hud.close_panels()
	game.state.inventory.clear()
	for slot in game.state.equipped:game.state.equipped[slot]=""
	buffs.clear();rewards.clear();open_page("over");game.save_game(false)

func growth_cost(key:String)->int:
	return 40+int(meta.growth.get(key,0))*35

func upgrade_growth(key:String)->bool:
	if phase not in ["camp","over","victory"] or not meta.growth.has(key):return false
	var level:int=int(meta.growth[key]);var cost:int=growth_cost(key)
	if level>=10 or int(meta.echoes)<cost:return false
	meta.echoes=int(meta.echoes)-cost;meta.growth[key]=level+1
	game.save_game(false);ui.refresh();return true

func combat_settings()->Dictionary:
	return {"health":1.0,"damage":1.0+maxi(0,floor_index-1)*0.065,"density":1.0,"speed":minf(1.4,1.0+floor_index*0.012),"ranged":0.12}

func enemy_profile(kind:String)->Dictionary:
	var tier:String="normal" if floor_index<6 else ("confidential" if floor_index<12 else "black")
	var result:Dictionary=RaidCatalog.combat_profile(kind,tier).duplicate(true)
	result.damage_mult=float(result.get("damage_mult",1))*0.72
	return result

func weapon_stats(source:Dictionary)->Dictionary:
	var stats:Dictionary=source.duplicate(true)
	stats.damage=float(stats.damage)*(1.0+int(meta.growth.power)*0.03+int(buffs.get("power",0))*0.12)
	stats.cooldown=maxf(0.025,float(stats.cooldown)/(1.0+int(buffs.get("haste",0))*0.10))
	stats.range=float(stats.range)*(1.0+int(buffs.get("reach",0))*0.12)
	if stats.has("melee_reach_limit"):stats.range=minf(float(stats.range),float(stats.melee_reach_limit))
	stats.accuracy=float(stats.get("accuracy",1))*(1.0+int(buffs.get("reach",0))*0.08)
	stats.view_range=minf(2.5,float(stats.get("view_range",1))*(1.0+int(buffs.get("sight",0))*0.1))
	stats.crit_chance=minf(0.85,float(stats.crit_chance)+int(buffs.get("sight",0))*0.03)
	stats.reload=maxf(0.2,float(stats.reload)*pow(0.88,int(buffs.get("loader",0))))
	return stats

func movement_multiplier()->float:return minf(1.8,1.0+int(meta.growth.agility)*0.02+int(buffs.get("stride",0))*0.06)
func incoming_multiplier()->float:return maxf(0.25,pow(0.92,int(buffs.get("guard",0))))

func mechanic_name()->String:
	return {"seals":"封印守卫 · 先关闭三座符柱","pulse":"冰环脉冲 · 贴近安全核或远离光环，破绽3秒","twins":"双核猎杀 · 击败一名后另一名狂暴","judgement":"天穹审判 · 进入绿色安全圈"}.get(mechanic,"")

func quest_info()->Dictionary:
	var remaining:int=game.zombies.filter(func(z):return z.health>0).size()
	return {"chapter":"地牢 / 第 %02d 层 / 最深 %02d"%[floor_index,int(meta.best_floor)],"title":"前往下一层" if phase=="portal" else ("清除本层 %d 名敌人"%remaining if phase=="combat" else "选择本次道路"),"detail":(mechanic_name()+"\n" if mechanic!="" else "")+"本次回响 +%d · 永久回响 %d\nTab 背包改装 · B 本局增益与成长"%[total_earned,int(meta.echoes)]}

func target()->Dictionary:
	if phase=="portal":return {"pos":exit_point,"name":"下一层出口"}
	if mechanic=="seals":
		for node in mechanism_nodes:
			if not node.cleared:return {"pos":node.pos,"name":"封印符柱"}
	var alive:Array=game.zombies.filter(func(z):return z.health>0)
	if alive.is_empty():return {}
	alive.sort_custom(func(a,b):return a.pos.distance_to(game.player_pos)<b.pos.distance_to(game.player_pos))
	return {"pos":alive[0].pos,"name":"地牢敌人"}

func open_page(page:String):
	ui_mode=page;game.hud.close_panels();ui.refresh()
func close_page():ui_mode="";ui.close()
func open_status():open_page(phase if phase in ["camp","draft","reward","over","victory"] else "status")
func close_status():
	if ui_mode=="status":close_page()
func is_modal_open()->bool:return ui_mode!="" and game.hud.panel_name==""

func serialize()->Dictionary:
	var nodes:Array=[]
	for node in mechanism_nodes:nodes.append({"pos":[node.pos.x,node.pos.y],"cleared":node.cleared})
	return {"version":1,"phase":phase,"ui_mode":ui_mode,"floor":floor_index,"seed":run_seed,"run_number":run_number,"kit_choices":kit_choices.duplicate(),"selected_kit":selected_kit,"rewards":rewards.duplicate(true),"buffs":buffs.duplicate(),"cleared":cleared.duplicate(),"meta":meta.duplicate(true),"floor_clock":floor_clock,"mechanic":mechanic,"mechanism_nodes":nodes,"last_pulse":last_pulse,"last_summon":last_summon,"sequence":_sequence,"floor_kills":floor_kills,"run_kills":run_kills,"total_earned":total_earned,"exit":[exit_point.x,exit_point.y]}

func valid_save(data:Dictionary)->bool:
	if int(data.get("version",0))!=1 or str(data.get("phase","")) not in ["camp","draft","combat","reward","portal","over","victory"]:return false
	if not data.get("meta") is Dictionary or not data.meta.get("growth") is Dictionary:return false
	for key in ["echoes","best_floor","runs"]:
		if not data.meta.has(key) or not (data.meta[key] is int or data.meta[key] is float) or data.meta[key]<0:return false
	for key in ["arsenal","power","agility"]:
		if not data.meta.growth.has(key) or not (data.meta.growth[key] is int or data.meta.growth[key] is float) or int(data.meta.growth[key]) not in range(11):return false
	if not data.get("rewards",[]) is Array or not data.get("kit_choices",[]) is Array or not data.get("buffs",{}) is Dictionary:return false
	if data.phase=="draft":
		if data.kit_choices.size()!=3:return false
		for index in data.kit_choices:
			if not (index is int or index is float) or int(index) not in range(KITS.size()):return false
	if data.phase=="reward":
		if data.rewards.size()!=3:return false
		for reward in data.rewards:
			if not reward is Dictionary or reward.get("type","") not in ["chip","boon"]:return false
			if reward.type=="chip" and (not reward.get("entry") is Dictionary or not game.state.catalog.has(str(reward.entry.get("id","")))):return false
			if reward.type=="boon" and not BOONS.has(str(reward.get("id",""))):return false
	return true

func deserialize(data:Dictionary):
	phase=str(data.get("phase","camp"));ui_mode=str(data.get("ui_mode",""));floor_index=maxi(0,int(data.get("floor",0)));run_seed=int(data.get("seed",42));run_number=int(data.get("run_number",0))
	kit_choices=data.get("kit_choices",[]).duplicate();selected_kit=str(data.get("selected_kit",""));rewards=data.get("rewards",[]).duplicate(true);buffs=data.get("buffs",{}).duplicate();cleared=data.get("cleared",[]).duplicate()
	meta=data.get("meta",{"echoes":0,"best_floor":0,"runs":0,"growth":{"arsenal":0,"power":0,"agility":0}}).duplicate(true)
	floor_clock=float(data.get("floor_clock",0));mechanic=str(data.get("mechanic",""));mechanism_nodes.clear()
	for node in data.get("mechanism_nodes",[]):mechanism_nodes.append({"pos":Vector2(node.pos[0],node.pos[1]),"cleared":bool(node.cleared)})
	last_pulse=int(data.get("last_pulse",-1));last_summon=int(data.get("last_summon",-1));_sequence=int(data.get("sequence",0));floor_kills=int(data.get("floor_kills",0));run_kills=int(data.get("run_kills",0));total_earned=int(data.get("total_earned",0))
	var point:Array=data.get("exit",[0,0]);exit_point=Vector2(point[0],point[1]);channel_index=-1;channel_progress=0

func after_load():
	if phase in ["camp","draft","reward","over","victory"]:ui_mode=phase
	if phase=="combat":_update_mechanism(0)
	ui.refresh()

func _draw():
	if not visible:return
	var font:Font=game.hud.canvas.get_theme_font("font","Label")
	if phase=="portal":
		draw_circle(exit_point,65,Color("96d7b21f"));draw_arc(exit_point,65,0,TAU,48,Color("a4d5be"),3)
		draw_string(font,exit_point+Vector2(-60,-80),"E · 下一层",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("dcefe5"))
	for index in range(mechanism_nodes.size()):
		var node:Dictionary=mechanism_nodes[index];var color:Color=Color("5a6e66") if node.cleared else Color("88caf0")
		draw_rect(Rect2(node.pos+Vector2(-16,-20),Vector2(32,40)),Color("273d48"));draw_rect(Rect2(node.pos+Vector2(-11,-27),Vector2(22,14)),color)
		draw_arc(node.pos,48,0,TAU,32,color,2)
		if not node.cleared:draw_string(font,node.pos+Vector2(-40,-40),"E 关闭符柱",HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
		if channel_index==index:draw_arc(node.pos,54,-PI/2,-PI/2+TAU*minf(1,channel_progress/1.5),32,Color("ffffff"),4)
	var bosses:Array=_living_bosses()
	if bosses.is_empty():return
	var center:Vector2=bosses[0].home
	if mechanic=="pulse":
		var cycle:float=fmod(floor_clock,8)
		if cycle<5:
			draw_circle(center,90,Color("78d8b52a"));draw_arc(center,90,0,TAU,48,Color("9fdbb5"),3)
			draw_arc(center,260,0,TAU,64,Color("e8a170"),3)
			draw_string(font,center+Vector2(-100,-100),"安全核 / 环爆蓄力 %.1f"%maxf(0,4.4-cycle),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("9fdbb5"))
		else:draw_string(font,center+Vector2(-80,-80),"破绽窗口 %.1f 秒"%(8-cycle),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("e9bc79"))
	if mechanic=="judgement":
		var safe:Vector2=_safe_judgement_point(center)
		draw_circle(safe,105,Color("96d7b22a"));draw_arc(safe,105,0,TAU,48,Color("96d7b2"),4)
		draw_string(font,safe+Vector2(-70,-115),"绿色区域安全 %.1f"%maxf(0,5-fmod(floor_clock,7)),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("d9f4da"))
