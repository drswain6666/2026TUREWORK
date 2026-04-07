## 技能栏 (Spell Bar)
##
## 显示角色技能的 UI 容器。
## [br]使用场景中预置的按钮，从 AbilityController 读取槽位配置绑定技能。
extends PanelContainer

## 被动技能按钮（单独显示在左侧）
@export var passive_button: Control

## 主动技能按钮数组（Q/W/E/R/X/F/D 对应 0–6）
@export var spell_buttons: Array[Control] = []

var _last_character: Entity = null
var _skill_to_button: Dictionary = {}


func _ready() -> void:
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	if not ProgressionEventBus.skill_upgrade_state_changed.is_connected(_on_skill_upgrade_state_changed):
		ProgressionEventBus.skill_upgrade_state_changed.connect(_on_skill_upgrade_state_changed)

	# 如果角色已经存在（场景加载顺序导致信号遗漏），手动初始化一次
	var character = get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)


func _exit_tree() -> void:
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	if ProgressionEventBus.skill_upgrade_state_changed.is_connected(_on_skill_upgrade_state_changed):
		ProgressionEventBus.skill_upgrade_state_changed.disconnect(_on_skill_upgrade_state_changed)


func _on_character_ready(character: Entity) -> void:
	if _last_character == character:
		return
	_last_character = character

	# 如果角色没有技能控制器，直接返回
	var ac = character.get_component(AbilityController)
	if not ac:
		push_warning("[SpellBar] Character has no AbilityController")
		return

	# 先清空主动槽，避免沿用上一英雄或场景里预置的键位/等级点（子技能未绑定时会露馅）
	for btn in spell_buttons:
		if btn == null:
			continue
		if "bound_key" in btn:
			btn.bound_key = &""
		elif "binded_key" in btn:
			btn.binded_key = &""
		if btn.has_method("set_ability"):
			btn.set_ability(null)
		if btn.has_method("set_upgrade_state"):
			btn.set_upgrade_state(0, 5, false)

	# 使用槽位数据驱动 UI 绑定
	var slot_data = ac.get_ui_slot_data()
	_skill_to_button.clear()
	# 未配置 F（interaction）槽时隐藏第 6 格，避免空图标占位。
	if spell_buttons.size() > 5:
		var f_btn: Control = spell_buttons[5]
		if f_btn:
			f_btn.visible = ac.slot_interaction != null
	# 未配置 D 槽时隐藏第 7 格。
	if spell_buttons.size() > 6:
		var d_btn: Control = spell_buttons[6]
		if d_btn:
			d_btn.visible = ac.slot_d != null

	# 槽位到按钮索引的映射
	var slot_to_index: Dictionary = {
		AbilityController.Slot.SLOT_1: 0,
		AbilityController.Slot.SLOT_2: 1,
		AbilityController.Slot.SLOT_3: 2,
		AbilityController.Slot.SLOT_4: 3,
		AbilityController.Slot.SLOT_RELOAD: 4,
		AbilityController.Slot.SLOT_INTERACTION: 5,
		AbilityController.Slot.SLOT_D: 6,
	}

	for data in slot_data:
		var ability: Ability = data["ability"]
		var key: StringName = data["key"]
		var slot: int = data["slot"]

		# 被动技能单独处理
		if slot == AbilityController.Slot.PASSIVE:
			_setup_passive_button(ability)
			continue

		# 获取对应的预置按钮
		var btn_index: int = slot_to_index.get(slot, -1)
		if btn_index < 0 or btn_index >= spell_buttons.size():
			push_warning("[SpellBar] No button for slot %d" % slot)
			continue

		var btn = spell_buttons[btn_index]
		if not btn:
			continue
		if "hide_keybind" in btn:
			btn.hide_keybind = false
		if "hide_level_dots" in btn:
			btn.hide_level_dots = false
		if "enable_passive_ring" in btn:
			btn.enable_passive_ring = true
		if slot == AbilityController.Slot.SLOT_RELOAD or slot == AbilityController.Slot.SLOT_D:
			if "hide_level_dots" in btn:
				btn.hide_level_dots = true
			if "upgrade_button" in btn and btn.upgrade_button:
				btn.upgrade_button.visible = false

		# 设置技能内容
		if btn.has_method("set_ability"):
			btn.set_ability(ability)
		if btn.has_signal("upgrade_requested"):
			if btn.upgrade_requested.is_connected(_on_upgrade_requested):
				btn.upgrade_requested.disconnect(_on_upgrade_requested)
			btn.upgrade_requested.connect(_on_upgrade_requested)

		# 绑定槽位指定的键位（覆盖场景中的 shortcut）
		if not key.is_empty():
			if "bound_key" in btn:
				btn.bound_key = key
			elif "binded_key" in btn: # 兼容旧命名
				btn.binded_key = key
		var skill_id: StringName = data.get("skill_id", &"")
		if not skill_id.is_empty():
			_skill_to_button[skill_id] = btn

	_refresh_all_upgrade_states(character)


## 设置被动技能按钮
func _setup_passive_button(ability: Ability) -> void:
	if not passive_button:
		return

	passive_button.visible = true
	if "hide_keybind" in passive_button:
		passive_button.hide_keybind = true
	if "hide_level_dots" in passive_button:
		passive_button.hide_level_dots = true
	if "enable_passive_ring" in passive_button:
		passive_button.enable_passive_ring = false

	if passive_button.has_method("set_ability"):
		passive_button.set_ability(ability)

	# 被动技能不需要快捷键
	if "bound_key" in passive_button:
		passive_button.bound_key = &""
	elif "binded_key" in passive_button: # 兼容旧命名
		passive_button.binded_key = &""


func _on_upgrade_requested(skill_id: StringName) -> void:
	if _last_character == null:
		return
	CombatEventBus.emit_request_upgrade_skill(_last_character, skill_id)


func _on_skill_upgrade_state_changed(entity: Node, skill_id: StringName, can_upgrade: bool, current_level: int, max_level: int) -> void:
	if entity != _last_character:
		return
	if not _skill_to_button.has(skill_id):
		return
	var btn = _skill_to_button[skill_id]
	_refresh_button_stats_visual(btn)
	if btn and btn.has_method("set_upgrade_state"):
		btn.set_upgrade_state(current_level, max_level, can_upgrade)


func _refresh_all_upgrade_states(character: Entity) -> void:
	if character == null:
		return
	var all_states: Dictionary = character.get_all_skill_states()
	for skill_id in all_states.keys():
		if not _skill_to_button.has(skill_id):
			continue
		var state: Dictionary = all_states[skill_id]
		var btn = _skill_to_button[skill_id]
		if btn and btn.has_method("set_upgrade_state"):
			btn.set_upgrade_state(
				int(state.get("current_level", 0)),
				int(state.get("max_level", 1)),
				bool(state.get("can_upgrade", false))
			)


func _refresh_button_stats_visual(btn: Node) -> void:
	if btn == null:
		return
	if not btn.has_method("set_ability"):
		return
	if not ("ability" in btn):
		return
	var bound_ability = btn.ability
	if bound_ability == null:
		return
	btn.set_ability(bound_ability)
