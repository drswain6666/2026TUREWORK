## InputMap action constants and display labels (source: project.godot [input]).
## Autoload 在 project.godot 中须使用与 class_name 不同的名称（如 Keybinds），否则会报 parser 冲突。
extends Node
class_name KeybindManager

const SKILL_SLOT_1: StringName = &"skill_slot_1"
const SKILL_SLOT_2: StringName = &"skill_slot_2"
const SKILL_SLOT_3: StringName = &"skill_slot_3"
const SKILL_SLOT_4: StringName = &"skill_slot_4"
const SKILL_SLOT_RELOAD: StringName = &"skill_slot_reload"
const SKILL_SLOT_INTERACTION: StringName = &"skill_slot_interaction"
const SKILL_SLOT_D: StringName = &"skill_slot_d"

const ITEM_SLOT_1: StringName = &"inventory_bar_1"
const ITEM_SLOT_2: StringName = &"inventory_bar_2"
const ITEM_SLOT_3: StringName = &"inventory_bar_3"
const ITEM_SLOT_4: StringName = &"inventory_bar_4"
const ITEM_SLOT_5: StringName = &"inventory_bar_5"
const ITEM_SLOT_6: StringName = &"inventory_bar_6"


static func get_display_label(action: StringName) -> String:
	if action.is_empty():
		return ""
	if not InputMap.has_action(action):
		return ""
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	for ev: InputEvent in events:
		if ev is InputEventKey:
			var iek := ev as InputEventKey
			var code: Key = iek.physical_keycode
			if code == KEY_NONE:
				code = iek.keycode
			if code == KEY_NONE:
				continue
			return OS.get_keycode_string(code)
	return ""
