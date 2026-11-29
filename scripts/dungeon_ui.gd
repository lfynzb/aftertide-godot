extends CanvasLayer
## Focused dungeon decision surfaces share the tactical interface and actual inventory.
var run:Node
var root:Control
var content:VBoxContainer
var notice_label:Label

class ItemPicture extends Control:
	var entry:Dictionary={}
	var elapsed:float=0.0
	func _process(delta:float):
		elapsed+=delta
		if elapsed>=0.1 and is_visible_in_tree() and GameCatalog.quality_tier(entry)==6:elapsed=0;queue_redraw()
	func _draw():
		if entry.is_empty():return
		var data:Dictionary=GameCatalog.items().get(str(entry.id),{})
		draw_rect(Rect2(Vector2.ZERO,size),Color("101c2b"))
		ItemArt.quality_frame(self,Rect2(Vector2.ONE,size-Vector2.ONE*2),entry)
		ItemArt.paint(self,Rect2(Vector2(12,12),size-Vector2(24,24)),entry,data,get_theme_font("font","Label"))

class DepthDiagram extends Control:
	func _draw():
		var center:=size*Vector2(0.5,0.43)
		for depth in range(8):
			var scale_value:float=1.0-depth*0.085
			var rect:=Rect2(center-Vector2(110,135)*scale_value,Vector2(220,270)*scale_value)
			draw_rect(rect,Color("35465b").darkened(depth*0.06),false,2)
			if depth<7:draw_line(rect.position,center,Color(0.25,0.4,0.55,0.2),1)
		draw_circle(center,24,Color("eab66b"));draw_circle(center,16,Color("121c2a"))
		for i in range(12):
			var p:=center+Vector2.from_angle(i*TAU/12)*40;draw_line(p,p+Vector2.from_angle(i*TAU/12)*8,Color("75d7df"),2)

func _ready():layer=25

func _process(_delta:float):
	if is_instance_valid(root):root.visible=run.game.game_mode=="dungeon" and run.ui_mode!="" and run.game.hud.panel_name==""

func close():
	if is_instance_valid(root):root.hide();root.queue_free()
	root=null

func refresh():
	close()
	if run.ui_mode=="":return
	var hud=run.game.hud
	root=Control.new();root.name="DungeonDecision";root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.theme=hud.canvas.theme;add_child(root)
	var shade=ColorRect.new();shade.color=Color(0.025,0.04,0.065,0.97);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.add_child(shade)
	var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]:margin.add_theme_constant_override("margin_"+edge,48)
	for edge in ["top","bottom"]:margin.add_theme_constant_override("margin_"+edge,30)
	root.add_child(margin)
	var shell=hud._vbox(margin,16)
	var header=hud._hbox(shell,22)
	var identity=hud._vbox(header,4);identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_child(hud._label("H O M E W A R D  /  ABYSS OPERATIONS",11,hud.MUTED));identity.add_child(hud._label("深渊回响",32,hud.PAPER))
	for metric in [["永久回响",str(int(run.meta.echoes))],["最深层数","%02d"%int(run.meta.best_floor)],["本轮层数","%02d"%int(run.floor_index)]]:
		var box=hud._panel(header);box.custom_minimum_size.x=130;var col=hud._vbox(box,3);col.add_child(hud._label(metric[0],11,hud.MUTED));col.add_child(hud._label(metric[1],23,hud.ORANGE))
	var scroll=ScrollContainer.new();scroll.name="DungeonPageScroll";scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;shell.add_child(scroll)
	content=hud._vbox(scroll,16);content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	match str(run.ui_mode):
		"camp":_camp(false)
		"draft":_draft()
		"reward":_rewards()
		"over":_ending(false)
		"victory":_ending(true)
		"status":_status()
	notice_label=hud._paragraph("",14,hud.ORANGE);notice_label.visible=false;shell.add_child(notice_label)
	var foot=hud._hbox(shell,12)
	if run.ui_mode=="status":foot.add_child(hud._button("继续战斗  /  Esc",func():run.close_status(),true))
	elif run.ui_mode=="reward":foot.add_child(hud._button("打开背包整理",func():run.game.hud.toggle_panel("inventory")))
	foot.add_child(hud._button("保存并返回主界面",func():run.game.save_game(false);run.game.hud.toggle_panel("intro")))
	var note=hud._paragraph("独立进度 / 本局装备与祝福仅用于地牢\n永久回响已获得即保留，可随时保存当前层。",12,hud.MUTED);note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;note.size_flags_horizontal=Control.SIZE_EXPAND_FILL;foot.add_child(note)

func show_notice(message:String):
	if is_instance_valid(notice_label):notice_label.text=message;notice_label.show()

func _heading(title:String,detail:String):
	var hud=run.game.hud
	content.add_child(hud._label(title,27,hud.PAPER));content.add_child(hud._paragraph(detail,15,hud.MUTED))

func _camp(ending:bool):
	var hud=run.game.hud
	if not ending:_heading("营地  /  下一轮，从这里开始","选择起始配装，清除每层敌人，组合芯片与祝福；每三层遭遇首领，每十二层可结束或继续深入。")
	var row=hud._hbox(content,22)
	var diagram_card=hud._panel(row);diagram_card.custom_minimum_size.x=350
	var diagram_col=hud._vbox(diagram_card,12)
	diagram_col.add_child(hud._label("DEPTH SIGNAL / 深处仍有回响",12,hud.MINT))
	var diagram=DepthDiagram.new();diagram.custom_minimum_size=Vector2(300,290);diagram.mouse_filter=Control.MOUSE_FILTER_IGNORE;diagram_col.add_child(diagram)
	if not ending:
		var start=hud._button("开始新一轮 · 三选一配装",func():run.begin_run(),true);start.name="DungeonBegin";start.custom_minimum_size.y=50;diagram_col.add_child(start)
	var growth=hud._vbox(row,12);growth.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hud._section(growth,"01","永久记忆","消耗回响 / 跨局保留")
	var index:int=0
	for record in [["arsenal","兵装记忆","每级让起始七件装备 +2 等级"],["power","强袭记忆","每级让本局基础攻击 +3%"],["agility","疾行记忆","每级让本局移动速度 +2%"]]:
		index+=1;var key:String=record[0];var level:int=int(run.meta.growth[key]);var cost:int=run.growth_cost(key)
		var panel=hud._panel(growth);var line=hud._hbox(panel,16)
		line.add_child(hud._label("0%d"%index,27,hud.ORANGE));var col=hud._vbox(line,8);col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.add_child(hud._label(record[1]+"  %d / 10"%level,21,hud.PAPER));col.add_child(hud._paragraph(record[2],14,hud.MUTED))
		var button=hud._button("记忆已满" if level>=10 else "投入 %d 回响"%cost,func():run.upgrade_growth(key));button.disabled=level>=10 or int(run.meta.echoes)<cost;line.add_child(button)
	growth.add_child(hud._paragraph("机制首领 / 符柱封印 → 冰环破绽 → 双首领狂暴 → 安全区审判\n观察地面提示，利用走位与掩体。",14,hud.ORANGE))

func _picture(parent:Node,entry:Dictionary):
	var picture=ItemPicture.new();picture.entry=entry.duplicate(true);picture.custom_minimum_size=Vector2(130,112);picture.size_flags_horizontal=Control.SIZE_EXPAND_FILL;picture.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(picture)

func _draft():
	var hud=run.game.hud
	_heading("三选一配装  /  确定这一轮的起点","每套含双武器、五件装具、匹配弹药与治疗品。选择后进入第一层，起始套装不消耗局外装备。")
	var row=hud._hbox(content,16)
	for index in range(run.kit_choices.size()):
		var choice:int=index;var kit:Dictionary=run.KITS[int(run.kit_choices[index])]
		var panel=hud._panel(row);panel.name="DungeonKit_%d"%index;panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;panel.custom_minimum_size=Vector2(390,456)
		var col=hud._vbox(panel,14)
		var head=hud._hbox(col);head.add_child(hud._label("0%d"%(index+1),38,hud.ORANGE));var heading=hud._paragraph(str(kit.name),25,hud.PAPER);heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;head.add_child(heading)
		var guns=hud._hbox(col,8)
		for id in kit.guns:_picture(guns,{"id":id,"qty":1,"upgrade":10+int(run.meta.growth.arsenal)*2,"rarity":GameCatalog.quality_for_level(10+int(run.meta.growth.arsenal)*2)})
		col.add_child(hud._paragraph(str(kit.desc),17,hud.PAPER))
		var names:Array=[]
		for id in kit.guns:names.append(str(run.game.state.catalog[id].name))
		col.add_child(hud._paragraph(" + ".join(names),15,hud.ORANGE))
		col.add_child(hud._paragraph("全套 +%d / 蓝色弹药\n每层补充备弹与治疗，下一层回复少量生命。"%(10+int(run.meta.growth.arsenal)*2),14,hud.MUTED))
		var gap=hud._spacer(col,0);gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var choose=hud._button("携此深入  →",func():run.choose_kit(choice),true);choose.name="DungeonKitSelect_%d"%index;col.add_child(choose)

func _rewards():
	var hud=run.game.hud
	_heading("第 %d 层已清理  /  选择一个奖励"%run.floor_index,"本层回响已保存。芯片作为实物放入背包；祝福立即生效并叠加。满包时可先打开背包整理，再回来领取。")
	var row=hud._hbox(content,16)
	for index in range(run.rewards.size()):
		var choice:int=index;var reward:Dictionary=run.rewards[index]
		var panel=hud._panel(row);panel.name="DungeonReward_%d"%index;panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;panel.custom_minimum_size=Vector2(390,470)
		var col=hud._vbox(panel,10);hud._section(col,"0%d"%(index+1),"芯片 / 实物" if reward.type=="chip" else "祝福 / 本局增益")
		if reward.type=="chip":_picture(col,reward.entry)
		else:
			var rune=hud._label("◆  +%d"%(int(run.buffs.get(str(reward.id),0))+1),52,Color(run.BOONS[reward.id].color));rune.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;rune.custom_minimum_size.y=112;col.add_child(rune)
		col.add_child(hud._paragraph(str(reward.name),23,hud.PAPER))
		var detail=hud._scroll(col,155)
		detail.add_child(hud._paragraph(str(reward.desc),15,hud.MUTED))
		if reward.type=="chip":
			detail.add_child(hud._paragraph("核心 / "+str(run.game.state.catalog[reward.entry.id].get("desc","")),14,hud.PAPER))
			var effect_scale := GameCatalog.affix_effect_scale(reward.entry)
			for affix in reward.entry.get("plugin_affixes",[]):detail.add_child(hud._paragraph(GameCatalog.affix_label(affix,effect_scale),13,GameCatalog.affix_quality_color(affix)))
		var choose=hud._button("选择此奖励",func():run.choose_reward(choice),true);choose.name="DungeonRewardSelect_%d"%index;col.add_child(choose)

func _ending(won:bool):
	var hud=run.game.hud
	_heading("深潜完成 / 第 %d 层"%run.floor_index if won else "远征终止 / 第 %d 层"%run.floor_index,"本轮击杀 %d · 已获得 %d 永久回响。每一段深入，都让下一次出发更有准备。"%[run.run_kills,run.total_earned])
	var actions=hud._hbox(content,14)
	if won:actions.add_child(hud._button("继续深潜  → 第 %d 层"%(run.floor_index+1),func():run.continue_depth(),true))
	actions.add_child(hud._button("结束本轮，返回营地",func():run.return_to_camp(),not won))
	_camp(true)

func _status():
	var hud=run.game.hud
	_heading("本局状态 / 第 %d 层"%run.floor_index,run.mechanic_name() if run.mechanic!="" else "清理敌人，选择奖励，找到出口继续深入。")
	var metrics=hud._hbox(content,14)
	for metric in [["移动倍率","×%.2f"%run.movement_multiplier()],["额外承伤倍率","×%.2f"%run.incoming_multiplier()],["本轮击杀",str(run.run_kills)]]:
		var panel=hud._panel(metrics);panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;var col=hud._vbox(panel,7);col.add_child(hud._label(metric[0],13,hud.MUTED));col.add_child(hud._label(metric[1],30,hud.MINT))
	var panel=hud._panel(content);var col=hud._vbox(panel,10);hud._section(col,"01","已获得的祝福","RUN EFFECTS")
	if run.buffs.is_empty():col.add_child(hud._paragraph("尚未获得增益。每层清理后可以选择芯片或祝福。",16,hud.MUTED))
	for id in run.buffs:col.add_child(hud._paragraph("%s × %d  ·  %s"%[str(run.BOONS[id].name),int(run.buffs[id]),str(run.BOONS[id].desc)],16,Color(run.BOONS[id].color)))
	content.add_child(hud._button("查看背包与枪械改装",func():run.close_status();run.game.hud.toggle_panel("inventory")))
	content.add_child(hud._paragraph("永久成长在营地升级。本轮芯片可在背包选择枪械或装具安装；首领无敌阶段必须先处理机制。",14,hud.MUTED))
