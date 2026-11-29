extends RefCounted

const GROUPS := {
	"移动": ["move_up", "move_down", "move_left", "move_right", "sprint"],
	"战斗": ["weapon_main", "weapon_secondary", "reload", "skill", "heal"],
	"搜刮与界面": ["interact", "pickup", "inventory", "rotate_item", "map", "growth", "workshop"],
	"建造与存档": ["rotate_build", "demolish", "quick_save", "quick_load"],
}

const ACTIONS := {
	"move_up": ["向上移动", [KEY_W]], "move_down": ["向下移动", [KEY_S]],
	"move_left": ["向左移动", [KEY_A]], "move_right": ["向右移动", [KEY_D]],
	"sprint": ["冲刺", [KEY_SHIFT]], "weapon_main": ["主武器", [KEY_1]],
	"weapon_secondary": ["副武器", [KEY_2]], "reload": ["换弹", [KEY_R]],
	"skill": ["角色技能", [KEY_SPACE]], "heal": ["快速治疗", [KEY_H]],
	"interact": ["搜刮 / 互动", [KEY_E]], "pickup": ["快速拾取", [KEY_F]],
	"inventory": ["背包", [KEY_TAB, KEY_I]], "rotate_item": ["旋转物品", [KEY_R]],
	"map": ["行动地图 / 日志", [KEY_J, KEY_M]], "growth": ["角色成长", [KEY_C]],
	"workshop": ["强化工坊 / 建造", [KEY_B]], "rotate_build": ["旋转建筑", [KEY_T]],
	"demolish": ["拆除建筑", [KEY_X]], "quick_save": ["快速保存", [KEY_F5]],
	"quick_load": ["快速读取", [KEY_F9]],
}

static func defaults() -> Dictionary:
	var result := {}
	for action: String in ACTIONS:
		result[action] = ACTIONS[action][1].duplicate()
	return result

static func event_key(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != 0 else event.keycode

static func assignable(key: int) -> bool:
	return key > 0 and key <= KEY_UNKNOWN and key not in [KEY_UNKNOWN, KEY_ESCAPE, KEY_META, KEY_CTRL, KEY_ALT, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK, KEY_PRINT, KEY_PAUSE, KEY_INSERT, KEY_MENU] and not OS.get_keycode_string(key).is_empty()

static func owner_of(bindings: Dictionary, action: String, key: int) -> String:
	for other: String in ACTIONS:
		if other == action or (action == "reload" and other == "rotate_item") or (action == "rotate_item" and other == "reload"):
			continue
		if key in bindings.get(other, ACTIONS[other][1]):
			return other
	return ""

static func normalize(source: Variant) -> Dictionary:
	var initial := defaults()
	if not source is Dictionary:
		return initial
	var result := {}
	for action: String in ACTIONS:
		var provided: Variant = source.get(action, initial[action])
		var keys: Array = []
		if provided is Array:
			for value: Variant in provided:
				if value is int or (value is float and is_finite(value) and value == floor(value)):
					var key := int(value)
					if assignable(key) and key not in keys:
						keys.append(key)
				if keys.size() == 2:
					break
		result[action] = keys if not keys.is_empty() else initial[action]
	for action: String in ACTIONS:
		for key: int in result[action]:
			if not owner_of(result, action, key).is_empty():
				return initial
	return result

static func keys_for(bindings: Dictionary, action: String) -> Array:
	return bindings.get(action, ACTIONS.get(action, ["", []])[1])

static func key_label(key: int) -> String:
	match key:
		KEY_SPACE: return "空格"
		KEY_ESCAPE: return "Esc"
		KEY_SHIFT: return "Shift"
	var localized := 0 if DisplayServer.get_name()=="headless" else int(DisplayServer.keyboard_get_keycode_from_physical(key))
	var name := OS.get_keycode_string(localized if localized != 0 else key)
	return OS.get_keycode_string(key) if name.is_empty() else name

static func label(bindings: Dictionary, action: String) -> String:
	var names := PackedStringArray()
	for key: int in keys_for(bindings, action):
		names.append(key_label(key))
	return " / ".join(names)
