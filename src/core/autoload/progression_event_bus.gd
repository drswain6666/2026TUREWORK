## 成长 / 技能养成域事件总线（经验、等级、技能点、属性选择）
extends Node

## 请求升级技能（来自技能栏 UI）
@warning_ignore("unused_signal")
signal request_upgrade_skill(entity: Node, skill_id: StringName)
## 请求打开 3 选 1 属性界面（来自 HUD 入口）
@warning_ignore("unused_signal")
signal request_attribute_select(entity: Node)

## 成长初始化完成
@warning_ignore("unused_signal")
signal progression_initialized(entity: Node, current_level: int, max_level: int, current_exp: int, required_exp: int)
## 经验变化
@warning_ignore("unused_signal")
signal experience_changed(entity: Node, current_exp: int, required_exp: int, fill_ratio: float)
## 等级提升
@warning_ignore("unused_signal")
signal level_up(entity: Node, old_level: int, new_level: int)
## 技能点变化
@warning_ignore("unused_signal")
signal skill_points_changed(entity: Node, available_points: int)
## 技能等级变化
@warning_ignore("unused_signal")
signal skill_level_changed(entity: Node, skill_id: StringName, old_level: int, new_level: int)
## 单技能可升级状态变化
@warning_ignore("unused_signal")
signal skill_upgrade_state_changed(entity: Node, skill_id: StringName, can_upgrade: bool, current_level: int, max_level: int)
## 全局可升级状态变化
@warning_ignore("unused_signal")
signal global_skill_upgrade_state_changed(entity: Node, can_upgrade_any: bool)
## 请求打开 3 选 1 属性界面（选项为 Array[AttributeOption]）
@warning_ignore("unused_signal")
signal attribute_select_requested(entity: Node, options: Array)
## 玩家确认一条属性选择并已应用（payload 为 AttributeOption）
@warning_ignore("unused_signal")
signal attribute_selected(entity: Node, option: Variant)

## 角色属性变化（用于调试面板等）
@warning_ignore("unused_signal")
signal character_stat_changed(stat_type: int, old_value: float, new_value: float)
## 当前关卡地图腐蚀度（场上怪物 corruption_value 之和）
@warning_ignore("unused_signal")
signal map_corruption_changed(new_total: float)
## 关卡进度（由 LevelProgressionRuntime 写入）
@warning_ignore("unused_signal")
signal level_progress_changed(new_value: float)


func emit_request_upgrade_skill(entity: Node, skill_id: StringName) -> void:
	if entity == null or skill_id.is_empty():
		push_warning("[ProgressionEventBus] request_upgrade_skill ignored: invalid entity or skill_id")
		return
	request_upgrade_skill.emit(entity, skill_id)


func emit_request_attribute_select(entity: Node) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] request_attribute_select ignored: entity is null")
		return
	request_attribute_select.emit(entity)


func emit_progression_initialized(entity: Node, current_level: int, max_level: int, current_exp: int, required_exp: int) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] progression_initialized ignored: entity is null")
		return
	progression_initialized.emit(entity, current_level, max_level, current_exp, required_exp)


func emit_experience_changed(entity: Node, current_exp: int, required_exp: int, fill_ratio: float) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] experience_changed ignored: entity is null")
		return
	experience_changed.emit(entity, current_exp, required_exp, fill_ratio)


func emit_level_up(entity: Node, old_level: int, new_level: int) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] level_up ignored: entity is null")
		return
	level_up.emit(entity, old_level, new_level)


func emit_skill_points_changed(entity: Node, available_points: int) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] skill_points_changed ignored: entity is null")
		return
	skill_points_changed.emit(entity, available_points)


func emit_skill_level_changed(entity: Node, skill_id: StringName, old_level: int, new_level: int) -> void:
	if entity == null or skill_id.is_empty():
		push_warning("[ProgressionEventBus] skill_level_changed ignored: invalid payload")
		return
	skill_level_changed.emit(entity, skill_id, old_level, new_level)


func emit_skill_upgrade_state_changed(entity: Node, skill_id: StringName, can_upgrade: bool, current_level: int, max_level: int) -> void:
	if entity == null or skill_id.is_empty():
		push_warning("[ProgressionEventBus] skill_upgrade_state_changed ignored: invalid payload")
		return
	skill_upgrade_state_changed.emit(entity, skill_id, can_upgrade, current_level, max_level)


func emit_global_skill_upgrade_state_changed(entity: Node, can_upgrade_any: bool) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] global_skill_upgrade_state_changed ignored: entity is null")
		return
	global_skill_upgrade_state_changed.emit(entity, can_upgrade_any)


func emit_attribute_select_requested(entity: Node, options: Array) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] attribute_select_requested ignored: entity is null")
		return
	attribute_select_requested.emit(entity, options)


func emit_attribute_selected(entity: Node, option: Variant) -> void:
	if entity == null or option == null:
		push_warning("[ProgressionEventBus] attribute_selected ignored: invalid payload")
		return
	attribute_selected.emit(entity, option)


func emit_character_stat_changed(stat_type: int, old_value: float, new_value: float) -> void:
	character_stat_changed.emit(stat_type, old_value, new_value)


func emit_map_corruption_changed(new_total: float) -> void:
	map_corruption_changed.emit(new_total)


func emit_level_progress_changed(new_value: float) -> void:
	level_progress_changed.emit(new_value)
