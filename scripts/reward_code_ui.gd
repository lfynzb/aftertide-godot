extends RefCounted

const REWARD_TYPES := [
	["金币 · get_coin","currency"],
	["保护卡 · baohuquan","protection"],
	["枪皮 · skin","skin"],
	["车辆","vehicle"],
	["金色车辆强化芯片","gold_car_chip"],
	["红色车辆强化芯片","red_car_chip"],
	["正式礼包 · 全近战","melee_bundle"],
]
const REWARD_HINTS := {
	"vehicle":"选中车型入库并登记至图鉴，解锁该车型参赛。",
	"gold_car_chip":"将本存档的金色车辆强化芯片补至 99 枚。",
	"red_car_chip":"将本存档的红色车辆强化芯片补至 99 枚。",
	"melee_bundle":"补齐 15 种近战武器，五把首领专属各备一把 +50。",
}

func render(hud,parent:Node)->void:
	var game=hud.game
	if not game.test_access_granted():
		parent.add_child(hud._paragraph("请先通过开发者访问密码验证。",20,hud.MUTED));return
	parent.add_child(hud._label("兑换密语工坊",26,hud.PAPER))
	parent.add_child(hud._paragraph("生成后可把兑换码发给玩家。玩家在正式大厅的「设置 → 兑换中心」输入，每个存档可兑换每个码一次。",14,hud.MUTED))
	var card=hud._panel(parent);var form=hud._vbox(card,12)
	var type_row=hud._hbox(form,12);type_row.add_child(hud._label("奖励类型",16,hud.PAPER))
	var kind:=OptionButton.new();kind.name="RewardCodeKind";kind.custom_minimum_size=Vector2(240,40)
	for type in REWARD_TYPES:
		kind.add_item(type[0])
		kind.set_item_metadata(kind.item_count-1,type[1])
	type_row.add_child(kind)
	var number_row=hud._hbox(form,12);number_row.add_child(hud._label("奖励数量",16,hud.PAPER))
	var amount:=SpinBox.new();amount.name="RewardCodeAmount";amount.min_value=1;amount.max_value=2000000000;amount.step=1;amount.value=10000;amount.update_on_text_changed=true;amount.custom_minimum_size=Vector2(300,42);number_row.add_child(amount)
	var skins_row=hud._hbox(form,12);skins_row.add_child(hud._label("枪皮款式",16,hud.PAPER))
	var skin:=OptionButton.new();skin.name="RewardCodeSkin";skin.custom_minimum_size=Vector2(420,42);skins_row.add_child(skin);skins_row.visible=false
	for series in SkinCollection.series_defs():
		var definition:Dictionary=SkinCollection.series_defs()[series]
		for variant in definition.variants:
			var item:Dictionary=definition.variants[variant]
			skin.add_item(str(definition.name)+" / "+str(item.name)+(" · 隐藏款" if item.hidden else ""))
			skin.set_item_metadata(skin.item_count-1,{"series":series,"variant":variant})
	var cars_row=hud._hbox(form,12);cars_row.add_child(hud._label("车辆型号",16,hud.PAPER));cars_row.hide()
	var car:=OptionButton.new()
	car.name="RewardCodeVehicle"
	car.custom_minimum_size=Vector2(420,42)
	cars_row.add_child(car)
	for model in CarCollectibles.MODEL_ROWS:
		car.add_item(str(model[1]))
		car.set_item_metadata(car.item_count-1,model[0])
	var reward_hint=hud._paragraph("",14,hud.PAPER);reward_hint.name="FormalBundleDescription";reward_hint.hide();form.add_child(reward_hint)
	var phrase=hud._label("",14,hud.MUTED);phrase.name="RewardPhrase";form.add_child(phrase)
	var output:=TextEdit.new();output.name="RewardCodeOutput";output.editable=false;output.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY;output.custom_minimum_size=Vector2(0,80);output.size_flags_horizontal=Control.SIZE_EXPAND_FILL;form.add_child(output)
	var status=hud._paragraph("尚未生成。",14,hud.MINT);status.name="RewardCodeStatus";form.add_child(status)
	var reset_output := func() -> void:
		output.text="";phrase.text="";status.text="点击生成兑换码。"
	var actions=hud._hbox(form,12)
	var generate=hud._button("生成兑换码",func():
		var selected: String=kind.get_item_metadata(kind.selected)
		var result: Dictionary
		if selected=="skin":
			var choice:Dictionary=skin.get_item_metadata(skin.selected)
			result=game.generate_reward_code(selected,0,str(choice.series),str(choice.variant))
		elif selected=="vehicle":
			result=game.generate_reward_code(selected,0,str(car.get_item_metadata(car.selected)))
		elif selected in ["currency","protection"]:
			amount.apply()
			result=game.generate_reward_code(selected,int(amount.value))
		else:
			result=game.generate_reward_code(selected)
		if not result.get("ok",false):status.text=str(result.get("message","无法生成。"));return
		output.text=str(result.code)
		phrase.text="对应奖励 · "+str(result.phrase) if REWARD_HINTS.has(selected) else "奖励密语："+str(result.phrase)
		status.text="已生成，可复制。此代码在每个存档只能兑换一次。",true)
	generate.name="GenerateRewardCode";actions.add_child(generate)
	var copy=hud._button("复制兑换码",func():
		if output.text.is_empty():status.text="请先生成兑换码。";return
		DisplayServer.clipboard_set(output.text);status.text="已复制。可发给玩家，在正式大厅的「设置 → 兑换中心」使用。")
	copy.name="CopyRewardCode";actions.add_child(copy)
	kind.item_selected.connect(func(index:int):
		var selected: String=kind.get_item_metadata(index)
		number_row.visible=selected in ["currency","protection"];skins_row.visible=selected=="skin"
		cars_row.visible=selected=="vehicle"
		reward_hint.text=REWARD_HINTS.get(selected,"")
		reward_hint.visible=not reward_hint.text.is_empty()
		amount.max_value=10000 if selected=="protection" else 2000000000
		if selected=="protection":amount.value=100
		reset_output.call())
	car.item_selected.connect(func(_index:int):reset_output.call())
	skin.item_selected.connect(func(_index:int):reset_output.call())
	parent.add_child(hud._paragraph("旧版固定兑换码仍可使用，已使用记录保留。保护卡送入仓库，枪皮加入永久收藏，磨损随机且不超过0.500。",13,hud.MUTED))
