class_name WeaponSummary
extends RefCounted

static func critical_summary(stats: Dictionary) -> String:
	return "暴击率 %.1f%% · 暴击伤害 %.1f%%" % [float(stats.get("crit_chance",0))*100.0,float(stats.get("crit_damage",1.5))*100.0]

static func tooltip(entry:Dictionary,configured:Dictionary={})->String:
	var data:Dictionary=GameCatalog.items().get(str(entry.get("id","")),{})
	if data.get("kind","") not in ["gun","melee"]:return str(data.get("desc",""))
	var s:Dictionary=GameCatalog.weapon_stats(entry) if configured.is_empty() else configured
	var components := "强化、词条、芯片与配件" if data.kind=="gun" else "强化、词条和芯片"
	var text:String="%s +%d · %s\n实装总属性（含%s）"%[data.get("name","武器"),GameCatalog.progression_level(entry),GameCatalog.quality_name(entry),components]
	if data.kind=="gun":
		text+="\n伤害 %.1f × 弹药 %.2f · 攻速 %.2f 次/秒\n%s · 穿甲 %.1f 点\n射程 %.0f · 视野 ×%.2f · 精度 ×%.2f\n弹匣 %d · 换弹 %.2f秒 · 声音 %.0f"%[s.damage,s.get("ammo_damage_mult",1),1.0/maxf(.01,s.cooldown),critical_summary(s),s.penetration,s.range,s.view_range,s.accuracy,s.magazine,s.reload,s.noise]
		var profile:Dictionary=GameCatalog.weapon_profile(entry)
		text+="\n持续 %.1f DPS（含换弹）"%float(profile.sustain_dps)
		text+="\n穿甲构成 · 武器与改装 %.1f 点 / 弹药 %.1f 点" % [s.penetration_bonus,float(s.penetration)-float(s.penetration_bonus)]
		if s.gun_class=="shotgun":text+="\n"+pellet_spread_summary(s)
	else:
		text+="\n%s · 伤害 %.1f · 攻速 %.2f 次/秒\n%s\n近战距离 %.0f · 视野 ×%.2f · 声音 %.0f" % [GameCatalog.melee_subtype_name(data),s.damage,1.0/maxf(.01,s.cooldown),critical_summary(s),s.range,s.view_range,s.noise]
		text+="\n"+melee_motion(s)
		text+="\n近战穿甲 · 忽略 %.0f%% 护甲点数，攻击穿过护盾。"%(float(s.armor_bypass)*100.0)
	if data.has("forge_region"):
		var description: String=data.desc
		if data.kind=="melee":
			var move: String=preload("res://scripts/forge_melee_patterns.gd").DESCRIPTIONS.get(s.get("melee_signature",""),"")
			if not move.is_empty():description=description.replace(move,"").strip_edges()
		text+="\n"+description
	var stage := GameCatalog.Elemental.stage(entry)
	if stage>0:
		var element := str(entry.element)
		text+="\n%s%s · %s"%[GameCatalog.Elemental.stage_name(stage),GameCatalog.Elemental.ELEMENTS[element].name,GameCatalog.Elemental.description(element,stage)]
	var chips:Array=GameCatalog.installed_plugins(entry)
	if not chips.is_empty():text+="\n\n芯片词条均已计入总值；逐条明细可悬停对应芯片槽。"
	for index in chips.size():
		var chip:Dictionary=chips[index]
		text+="\n芯片 %d · %s · %s (%d词条)"%[index+1,GameCatalog.items().get(chip.id,{}).get("name",chip.id),GameCatalog.quality_name(chip),chip.get("plugin_affixes",[]).size()]
	return text

static func melee_motion(stats: Dictionary) -> String:
	var signature: String=stats.get("melee_signature","")
	var moves: Dictionary=preload("res://scripts/forge_melee_patterns.gd").DESCRIPTIONS
	if moves.has(signature):
		return "%s  体力 %.1f / 击"%[moves[signature],stats.melee_stamina]
	var coverage := "突刺宽 %.0f"%(2.0*float(stats.melee_thrust_width)) if stats.melee_style=="thrust" else "横扫 %.0f°"%float(stats.melee_arc_degrees)
	return "%s · 体力 %.1f / 击"%[coverage,float(stats.melee_stamina)]

static func pellet_spread_summary(stats: Dictionary) -> String:
	return "弹丸散布 %.2f° · 瞄准 %.2f°"%[rad_to_deg(GameCatalog.shot_spread(stats))*2.0,rad_to_deg(GameCatalog.shot_spread(stats,true))*2.0]
