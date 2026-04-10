## 成长 / 技能养成域事件总线（经验、等级、技能点、属性选择）
extends Node

@warning_ignore("unused_signal")
signal request_upgrade_skill(entity: Node, skill_id: StringName)
@warning_ignore("unused_signal")
signal request_attribute_select(entity: Node)
@warning_ignore("unused_signal")
signal request_attribute_apply(entity: Node, option: Variant)
@warning_ignore("unused_signal")
signal request_grant_experience(entity: Node, amount: int)
@warning_ignore("unused_signal")
signal progression_request_rejected(entity_instance_id: int, reason: int, request_kind: int, payload_key: StringName)

@warning_ignore("unused_signal")
signal progression_initialized(entity: Node, current_level: int, max_level: int, current_exp: int, required_exp: int)
@warning_ignore("unused_signal")
signal experience_changed(entity: Node, current_exp: int, required_exp: int, fill_ratio: float)
@warning_ignore("unused_signal")
signal level_up(entity: Node, old_level: int, new_level: int)
@warning_ignore("unused_signal")
signal skill_points_changed(entity: Node, available_points: int)
@warning_ignore("unused_signal")
signal skill_level_changed(entity: Node, skill_id: StringName, old_level: int, new_level: int)
@warning_ignore("unused_signal")
signal skill_upgrade_state_changed(entity: Node, skill_id: StringName, can_upgrade: bool, current_level: int, max_level: int)
@warning_ignore("unused_signal")
signal global_skill_upgrade_state_changed(entity: Node, can_upgrade_any: bool)
@warning_ignore("unused_signal")
signal attribute_select_requested(entity: Node, options: Array)
@warning_ignore("unused_signal")
signal attribute_selected(entity: Node, option: Variant)

@warning_ignore("unused_signal")
signal character_stat_changed(stat_type: int, old_value: float, new_value: float)
@warning_ignore("unused_signal")
signal map_corruption_changed(new_total: float)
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


func emit_request_attribute_apply(entity: Node, option: Variant) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] request_attribute_apply ignored: entity is null")
		return
	if option == null:
		push_warning("[ProgressionEventBus] request_attribute_apply ignored: option is null")
		return
	request_attribute_apply.emit(entity, option)


## 与 [ProgressionGateway.request_grant_experience] 等价意图；[ProgressionGateway] 会订阅 [signal request_grant_experience]。
func emit_request_grant_experience(entity: Node, amount: int) -> void:
	if entity == null:
		push_warning("[ProgressionEventBus] request_grant_experience ignored: entity is null")
		return
	if amount <= 0:
		push_warning("[ProgressionEventBus] request_grant_experience ignored: amount <= 0")
		return
	request_grant_experience.emit(entity, amount)


func emit_progression_request_rejected(entity_instance_id: int, reason: int, request_kind: int, payload_key: StringName = &"") -> void:
	if entity_instance_id == 0:
		return
	if OS.is_debug_build():
		print(
			"[ProgressionRequestRejected] actor=",
			entity_instance_id,
			" reason=",
			reason,
			" kind=",
			request_kind,
			" key=",
			payload_key
		)
	progression_request_rejected.emit(entity_instance_id, reason, request_kind, payload_key)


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
