extends RefCounted

const WEAPON_ID := "ep9_lightsaber"
const MODES := ["white","red","blue","green","purple"]
const PROFILES := {
	"white": {"label":"白","color":Color("e7ffff"),"damage":1.0,"tempo":1.0,"reach":1.0,"movement":1.0,"hint":"标准属性"},
	"red": {"label":"红","color":Color("ff5d62"),"damage":1.5,"tempo":0.5,"reach":1.0,"movement":1.0,"hint":"基础伤害 +50% · 攻速 −50%"},
	"blue": {"label":"蓝","color":Color("59adff"),"damage":0.5,"tempo":1.5,"reach":1.0,"movement":1.0,"hint":"攻速 +50% · 基础伤害 −50%"},
	"green": {"label":"绿","color":Color("77f686"),"damage":1.0,"tempo":1.0,"reach":1.5,"movement":0.5,"hint":"距离 +50%（可突破上限） · 移速 −50%"},
	"purple": {"label":"紫","color":Color("c68aff"),"damage":1.0,"tempo":1.0,"reach":0.5,"movement":1.5,"hint":"移速 +50% · 距离 −50%"},
}

static func mode(entry: Dictionary) -> String:
	var selected := str(entry.get("saber_mode","white"))
	return selected if PROFILES.has(selected) else "white"

static func profile(entry: Dictionary) -> Dictionary:
	return PROFILES[mode(entry)]

static func cycle(entry: Dictionary) -> bool:
	if entry.get("id","")!=WEAPON_ID:return false
	entry.saber_mode=MODES[(MODES.find(mode(entry))+1)%MODES.size()]
	return true

static func movement_scale(entry: Dictionary) -> float:
	return float(profile(entry).movement) if entry.get("id","")==WEAPON_ID else 1.0
