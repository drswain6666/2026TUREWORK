## 护盾组件 (Shield Component)
##
## 负责管理实体护盾系统：
## - 基础护盾初始化与恢复
## - 临时护盾增删、排序、持续时间
## - 受击时优先扣除临时护盾，再扣除基础护盾
## - 护盾状态切换（正常/恢复中/破碎）
class_name ShieldComponent
extends Node

enum ShieldState {
	NORMAL,
	RECOVERING,
	BROKEN,
}

enum ShieldType {
	NORMAL,
	CUSTOM,
}

signal shield_changed(current_total: float, max_total: float)
signal shield_state_changed(new_state: ShieldState, old_state: ShieldState)
signal shield_broken
signal temporary_shield_added(shield_id: StringName)
signal temporary_shield_removed(shield_id: StringName)

class TemporaryShield extends RefCounted:
	var shield_id: StringName = &""
	var source_type: StringName = &""
	var max_value: float = 0.0
	var current_value: float = 0.0
	var regen_per_second: float = 0.0
	var unbroken_recovery_delay: float = 0.0
	var broken_recovery_delay: float = 0.0
	var shield_type: int = ShieldType.NORMAL
	var priority: int = 0
	var duration: float = -1.0
	var remaining_duration: float = -1.0
	var unbroken_delay_remaining: float = 0.0
	var broken_delay_remaining: float = 0.0
	var add_order: int = 0
	var special_effect_key: StringName = &""
	var sfx_on_hit: StringName = &""
	var sfx_on_break: StringName = &""
	var sfx_on_recover: StringName = &""


var _base_max: float = 0.0
var _base_current: float = 0.0
var _base_initial_current: float = 0.0
var _base_regen_per_second: float = 0.0
var _base_unbroken_recovery_delay: float = 0.0
var _base_broken_recovery_delay: float = 0.0
var _base_priority: int = 0
var _base_shield_type: int = ShieldType.NORMAL

## 预留接口字段：当前仅存储，不参与逻辑
var _base_special_effect_key: StringName = &""
var _base_sfx_on_hit: StringName = &""
var _base_sfx_on_break: StringName = &""
var _base_sfx_on_recover: StringName = &""

var _state: ShieldState = ShieldState.NORMAL
var _unbroken_delay_remaining: float = 0.0
var _broken_delay_remaining: float = 0.0
var _total_current: float = 0.0
var _total_max: float = 0.0

var _temporary_shields: Array[TemporaryShield] = []
var _add_sequence: int = 0
var _took_enemy_damage_this_frame: bool = false


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return

	var changed := false
	if _tick_temporary_shield_duration(delta):
		changed = true

	if _took_enemy_damage_this_frame:
		_took_enemy_damage_this_frame = false
		_recalculate_totals_and_state()
		return

	if _state == ShieldState.BROKEN:
		_broken_delay_remaining = maxf(0.0, _broken_delay_remaining - delta)
		if _broken_delay_remaining <= 0.0 and _recover_base_shield(delta):
			changed = true
	else:
		_unbroken_delay_remaining = maxf(0.0, _unbroken_delay_remaining - delta)
		if _unbroken_delay_remaining <= 0.0 and _recover_base_shield(delta):
			changed = true

	if _recover_temporary_shields(delta):
		changed = true

	if changed:
		_recalculate_totals_and_state()
	else:
		_update_state_only()


func initialize_from_stats(stats: Resource) -> void:
	_base_max = _get_float_field(stats, "shield_max", 0.0)
	var default_current := _base_max
	_base_initial_current = _get_float_field(stats, "shield_current", default_current)
	_base_current = clampf(_base_initial_current, 0.0, _base_max)
	_base_regen_per_second = maxf(0.0, _get_float_field(stats, "shield_regen_per_second", 0.0))
	_base_unbroken_recovery_delay = maxf(0.0, _get_float_field(stats, "shield_unbroken_recovery_delay", 0.0))
	_base_broken_recovery_delay = maxf(0.0, _get_float_field(stats, "shield_broken_recovery_delay", 0.0))
	_base_priority = _get_int_field(stats, "shield_priority", 0)
	_base_shield_type = _get_int_field(stats, "shield_type", ShieldType.NORMAL)

	# 预留接口字段（暂不参与逻辑）
	_base_special_effect_key = _get_string_name_field(stats, "shield_special_effect_key")
	_base_sfx_on_hit = _get_string_name_field(stats, "shield_sfx_on_hit")
	_base_sfx_on_break = _get_string_name_field(stats, "shield_sfx_on_break")
	_base_sfx_on_recover = _get_string_name_field(stats, "shield_sfx_on_recover")

	_unbroken_delay_remaining = _base_unbroken_recovery_delay
	_broken_delay_remaining = _base_broken_recovery_delay
	_temporary_shields.clear()
	_add_sequence = 0
	_took_enemy_damage_this_frame = false
	_recalculate_totals_and_state(true)


func apply_level_stats_preserve_current(stats: Resource) -> void:
	var old_base_current := _base_current
	_base_max = _get_float_field(stats, "shield_max", 0.0)
	var default_current := _base_max
	_base_initial_current = _get_float_field(stats, "shield_current", default_current)
	_base_current = clampf(old_base_current, 0.0, _base_max)
	_base_regen_per_second = maxf(0.0, _get_float_field(stats, "shield_regen_per_second", 0.0))
	_base_unbroken_recovery_delay = maxf(0.0, _get_float_field(stats, "shield_unbroken_recovery_delay", 0.0))
	_base_broken_recovery_delay = maxf(0.0, _get_float_field(stats, "shield_broken_recovery_delay", 0.0))
	_base_priority = _get_int_field(stats, "shield_priority", 0)
	_base_shield_type = _get_int_field(stats, "shield_type", ShieldType.NORMAL)
	_base_special_effect_key = _get_string_name_field(stats, "shield_special_effect_key")
	_base_sfx_on_hit = _get_string_name_field(stats, "shield_sfx_on_hit")
	_base_sfx_on_break = _get_string_name_field(stats, "shield_sfx_on_break")
	_base_sfx_on_recover = _get_string_name_field(stats, "shield_sfx_on_recover")
	_recalculate_totals_and_state(true)


func reset_to_initial() -> void:
	_base_current = clampf(_base_initial_current, 0.0, _base_max)
	_unbroken_delay_remaining = _base_unbroken_recovery_delay
	_broken_delay_remaining = _base_broken_recovery_delay
	_temporary_shields.clear()
	_took_enemy_damage_this_frame = false
	_recalculate_totals_and_state(true)


func notify_enemy_damage_taken() -> void:
	_took_enemy_damage_this_frame = true
	_unbroken_delay_remaining = _base_unbroken_recovery_delay
	_broken_delay_remaining = _base_broken_recovery_delay
	for shield in _temporary_shields:
		shield.unbroken_delay_remaining = shield.unbroken_recovery_delay
		shield.broken_delay_remaining = shield.broken_recovery_delay
	_refresh_process_state()


func apply_damage(incoming_damage: float) -> float:
	var remaining := maxf(0.0, incoming_damage)
	if remaining <= 0.0:
		return 0.0

	remaining = _apply_damage_to_temporary_shields(remaining)
	remaining = _apply_damage_to_base_shield(remaining)

	_recalculate_totals_and_state()
	return remaining


func add_temporary_shield(config: Dictionary) -> StringName:
	var shield := TemporaryShield.new()
	_add_sequence += 1

	var input_id: StringName = config.get("shield_id", &"")
	if input_id.is_empty():
		input_id = StringName("temp_shield_%d" % _add_sequence)
	shield.shield_id = input_id
	shield.source_type = config.get("source_type", &"")
	shield.max_value = maxf(0.0, float(config.get("max_value", 0.0)))
	shield.current_value = clampf(float(config.get("current_value", shield.max_value)), 0.0, shield.max_value)
	shield.regen_per_second = maxf(0.0, float(config.get("regen_per_second", 0.0)))
	shield.unbroken_recovery_delay = maxf(0.0, float(config.get("unbroken_recovery_delay", 0.0)))
	shield.broken_recovery_delay = maxf(0.0, float(config.get("broken_recovery_delay", 0.0)))
	shield.shield_type = int(config.get("shield_type", ShieldType.NORMAL))
	shield.priority = int(config.get("priority", 0))
	shield.duration = float(config.get("duration", -1.0))
	shield.remaining_duration = float(config.get("remaining_duration", shield.duration))
	shield.unbroken_delay_remaining = shield.unbroken_recovery_delay
	shield.broken_delay_remaining = shield.broken_recovery_delay
	shield.add_order = _add_sequence

	# 预留接口字段（暂不参与逻辑）
	shield.special_effect_key = config.get("special_effect_key", &"")
	shield.sfx_on_hit = config.get("sfx_on_hit", &"")
	shield.sfx_on_break = config.get("sfx_on_break", &"")
	shield.sfx_on_recover = config.get("sfx_on_recover", &"")

	_temporary_shields.append(shield)
	_sort_temporary_shields()
	_recalculate_totals_and_state()
	temporary_shield_added.emit(shield.shield_id)
	_refresh_process_state()
	return shield.shield_id


func remove_temporary_shield(shield_id: StringName) -> bool:
	for i in range(_temporary_shields.size()):
		var shield: TemporaryShield = _temporary_shields[i]
		if shield.shield_id == shield_id:
			_temporary_shields.remove_at(i)
			_recalculate_totals_and_state()
			temporary_shield_removed.emit(shield_id)
			_refresh_process_state()
			return true
	return false


func get_total_current() -> float:
	return _total_current


func get_total_max() -> float:
	return _total_max


func get_state() -> ShieldState:
	return _state


func is_broken() -> bool:
	return _state == ShieldState.BROKEN


func get_temporary_shield_count() -> int:
	return _temporary_shields.size()


func _apply_damage_to_temporary_shields(incoming_damage: float) -> float:
	var remaining := incoming_damage
	for shield in _temporary_shields:
		if remaining <= 0.0:
			break
		if shield.current_value <= 0.0:
			continue
		var consume := minf(remaining, shield.current_value)
		shield.current_value -= consume
		remaining -= consume
		if shield.current_value <= 0.0:
			shield.current_value = 0.0
			shield.broken_delay_remaining = shield.broken_recovery_delay
	return remaining


func _apply_damage_to_base_shield(incoming_damage: float) -> float:
	var remaining := incoming_damage
	if remaining <= 0.0:
		return 0.0
	if _base_current <= 0.0:
		return remaining

	var consume := minf(remaining, _base_current)
	_base_current -= consume
	remaining -= consume
	if _base_current <= 0.0:
		_base_current = 0.0
		_broken_delay_remaining = _base_broken_recovery_delay
	return remaining


func _tick_temporary_shield_duration(delta: float) -> bool:
	var changed := false
	var to_remove: Array[StringName] = []
	for shield in _temporary_shields:
		if shield.remaining_duration < 0.0:
			continue
		shield.remaining_duration -= delta
		if shield.remaining_duration <= 0.0:
			to_remove.append(shield.shield_id)

	for shield_id in to_remove:
		if remove_temporary_shield(shield_id):
			changed = true
	return changed


func _recover_base_shield(delta: float) -> bool:
	if _base_current >= _base_max:
		return false
	if _base_regen_per_second <= 0.0:
		return false
	var old_value := _base_current
	var increase := _base_regen_per_second * delta
	_base_current = clampf(_base_current + increase, 0.0, _base_max)
	return not is_equal_approx(old_value, _base_current)


func _recover_temporary_shields(delta: float) -> bool:
	var changed := false
	for shield in _temporary_shields:
		if shield.regen_per_second <= 0.0:
			continue
		if shield.max_value <= 0.0:
			continue
		if shield.current_value >= shield.max_value:
			continue

		if shield.current_value <= 0.0:
			shield.broken_delay_remaining = maxf(0.0, shield.broken_delay_remaining - delta)
			if shield.broken_delay_remaining > 0.0:
				continue
		else:
			shield.unbroken_delay_remaining = maxf(0.0, shield.unbroken_delay_remaining - delta)
			if shield.unbroken_delay_remaining > 0.0:
				continue

		var old_value := shield.current_value
		shield.current_value = clampf(
			shield.current_value + shield.regen_per_second * delta,
			0.0,
			shield.max_value
		)
		if not is_equal_approx(old_value, shield.current_value):
			changed = true

	return changed


func _recalculate_totals_and_state(force_emit: bool = false) -> void:
	var old_total := _total_current
	var old_max := _total_max
	var old_state := _state

	_total_current = maxf(0.0, _base_current + _sum_temporary_current())
	_total_max = maxf(0.0, _base_max + _sum_temporary_max())

	_update_state_only()

	if force_emit \
		or not is_equal_approx(old_total, _total_current) \
		or not is_equal_approx(old_max, _total_max):
		shield_changed.emit(_total_current, _total_max)

	if old_state != _state:
		shield_state_changed.emit(_state, old_state)
		if _state == ShieldState.BROKEN:
			shield_broken.emit()
	_refresh_process_state()


func _update_state_only() -> void:
	if _total_current <= 0.0:
		_state = ShieldState.BROKEN
		return

	# 恢复目标必须基于满容量，而不是当前值，避免状态阈值随受损动态变化。
	var recovery_target := _total_max
	if _total_current >= recovery_target:
		_state = ShieldState.NORMAL
	else:
		_state = ShieldState.RECOVERING


func _sum_temporary_current() -> float:
	var total := 0.0
	for shield in _temporary_shields:
		total += maxf(0.0, shield.current_value)
	return total


func _sum_temporary_max() -> float:
	var total := 0.0
	for shield in _temporary_shields:
		total += maxf(0.0, shield.max_value)
	return total


func _sort_temporary_shields() -> void:
	_temporary_shields.sort_custom(func(a: TemporaryShield, b: TemporaryShield) -> bool:
		if a.priority == b.priority:
			return a.add_order < b.add_order
		return a.priority > b.priority
	)


func _get_float_field(stats: Resource, field_name: String, default_value: float) -> float:
	if stats != null and field_name in stats:
		return float(stats.get(field_name))
	return default_value


func _get_int_field(stats: Resource, field_name: String, default_value: int) -> int:
	if stats != null and field_name in stats:
		return int(stats.get(field_name))
	return default_value


func _get_string_name_field(stats: Resource, field_name: String) -> StringName:
	if stats != null and field_name in stats:
		return StringName(str(stats.get(field_name)))
	return &""


func _refresh_process_state() -> void:
	set_process(_should_keep_processing())


func _should_keep_processing() -> bool:
	if _took_enemy_damage_this_frame:
		return true

	if _base_regen_per_second > 0.0 and _base_current < _base_max:
		return true

	for shield in _temporary_shields:
		if shield.remaining_duration >= 0.0:
			return true
		if shield.regen_per_second > 0.0 and shield.current_value < shield.max_value:
			return true
		if shield.current_value <= 0.0 and shield.broken_delay_remaining > 0.0:
			return true
		if shield.current_value > 0.0 and shield.unbroken_delay_remaining > 0.0 and shield.current_value < shield.max_value:
			return true
	return false
