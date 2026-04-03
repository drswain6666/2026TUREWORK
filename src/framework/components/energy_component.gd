## 能量组件 (Energy Component)
##
## 负责实体能量系统：
## - 初始化职业/怪物基础能量配置
## - 技能释放前的能量判定与扣除
## - 每帧固定恢复与时效增益管理
## - 死亡冻结、复活重置
class_name EnergyComponent
extends Node

signal energy_changed(current_energy: float, max_energy: float)
signal cast_state_changed(can_cast: bool)
signal energy_empty
signal energy_full

class EnergyRegenBuff extends RefCounted:
	var buff_id: StringName = &""
	var source_type: StringName = &""
	var effect_type: StringName = &"energy_regen"
	var value: float = 0.0
	var duration: float = -1.0
	var remaining_duration: float = -1.0
	var stackable: bool = true


var _max_energy: float = 0.0
var _current_energy: float = 0.0
var _initial_energy: float = 0.0
var _base_regen_per_second: float = 0.0
var _regen_buffs: Array[EnergyRegenBuff] = []

var _is_owner_dead: bool = false
var _can_cast: bool = true
var _last_checked_cost: float = 0.0

var _last_emit_current: float = -1.0
var _last_emit_max: float = -1.0
const EVENT_ARG_COUNT_NONE: int = 0
const EVENT_ARG_COUNT_ONE: int = 1
const EVENT_ARG_COUNT_TWO: int = 2
const EVENT_ARG_COUNT_THREE: int = 3


func _ready() -> void:
	set_process(false)
	call_deferred("_deferred_setup_stat_listener")


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _is_owner_dead:
		return

	var changed := false
	if _tick_regen_buffs(delta):
		changed = true

	# 固定自动恢复（与战斗状态无关）
	if _try_regen(delta):
		changed = true

	if changed:
		_emit_energy_changed_if_needed()
		_refresh_cast_state()

	_refresh_process_state()


func initialize_from_stats(stats: Resource) -> void:
	_max_energy = maxf(0.0, _get_float_field(stats, "energy_max", 0.0))
	var default_current: float = _max_energy
	_initial_energy = _get_float_field(stats, "energy_current", default_current)
	_current_energy = clampf(_initial_energy, 0.0, _max_energy)
	_base_regen_per_second = maxf(0.0, _get_float_field(stats, "energy_regen_per_second", 0.0))
	_regen_buffs.clear()
	_is_owner_dead = false
	_can_cast = true
	_last_checked_cost = 0.0
	_emit_energy_changed_if_needed(true)
	_refresh_cast_state(true)
	_refresh_process_state()


func apply_level_stats_preserve_current(stats: Resource) -> void:
	var old_current: float = _current_energy
	_max_energy = maxf(0.0, _get_float_field(stats, "energy_max", 0.0))
	var default_current: float = _max_energy
	_initial_energy = _get_float_field(stats, "energy_current", default_current)
	_current_energy = clampf(old_current, 0.0, _max_energy)
	_base_regen_per_second = maxf(0.0, _get_float_field(stats, "energy_regen_per_second", 0.0))
	_emit_energy_changed_if_needed(true)
	_refresh_cast_state(true)
	_refresh_process_state()


func reset_to_initial() -> void:
	_current_energy = clampf(_initial_energy, 0.0, _max_energy)
	_regen_buffs.clear()
	_is_owner_dead = false
	_last_checked_cost = 0.0
	_emit_energy_changed_if_needed(true)
	_refresh_cast_state(true)
	_refresh_process_state()


func on_owner_died() -> void:
	_is_owner_dead = true
	_regen_buffs.clear()
	# 死亡后锁定当前值，不再变化
	_refresh_process_state()


func on_owner_revived() -> void:
	reset_to_initial()


func get_current_energy() -> float:
	return _current_energy


func get_max_energy() -> float:
	return _max_energy


func can_cast() -> bool:
	return _can_cast


func set_reference_cost(cost: float) -> void:
	_last_checked_cost = maxf(0.0, cost)
	_refresh_cast_state()


func can_consume(cost: float) -> bool:
	var normalized_cost: float = maxf(0.0, cost)
	_last_checked_cost = normalized_cost
	_refresh_cast_state()
	if normalized_cost <= 0.0:
		return true
	return _current_energy >= normalized_cost


func try_consume(cost: float) -> bool:
	var normalized_cost: float = maxf(0.0, cost)
	_last_checked_cost = normalized_cost
	if normalized_cost <= 0.0:
		_refresh_cast_state()
		return true
	if normalized_cost > _current_energy:
		_refresh_cast_state()
		return false
	_current_energy = maxf(0.0, _current_energy - normalized_cost)
	_emit_energy_changed_if_needed()
	_refresh_cast_state()
	_refresh_process_state()
	return true


func restore(amount: float, can_overflow: bool = false) -> void:
	if amount <= 0.0:
		return
	_current_energy += amount
	if not can_overflow:
		_current_energy = minf(_current_energy, _max_energy)
	_current_energy = maxf(0.0, _current_energy)
	_emit_energy_changed_if_needed()
	_refresh_cast_state()
	_refresh_process_state()


func add_regen_buff(
	buff_id: StringName,
	source_type: StringName,
	effect_type: StringName,
	value: float,
	duration: float,
	remaining_duration: float = -1.0,
	stackable: bool = true
) -> void:
	var buff := EnergyRegenBuff.new()
	buff.buff_id = buff_id
	buff.source_type = source_type
	buff.effect_type = effect_type if not effect_type.is_empty() else &"energy_regen"
	buff.value = value
	buff.duration = duration
	buff.remaining_duration = remaining_duration if remaining_duration >= 0.0 else duration
	buff.stackable = stackable

	if not stackable and not buff_id.is_empty():
		for i in range(_regen_buffs.size() - 1, -1, -1):
			if _regen_buffs[i].buff_id == buff_id:
				_regen_buffs.remove_at(i)
				break

	_regen_buffs.append(buff)
	_refresh_process_state()


func remove_regen_buff(buff_id: StringName) -> bool:
	for i in range(_regen_buffs.size() - 1, -1, -1):
		if _regen_buffs[i].buff_id == buff_id:
			_regen_buffs.remove_at(i)
			_refresh_process_state()
			return true
	return false


func get_regen_buff_count() -> int:
	return _regen_buffs.size()


func _tick_regen_buffs(delta: float) -> bool:
	var removed := false
	for i in range(_regen_buffs.size() - 1, -1, -1):
		var buff: EnergyRegenBuff = _regen_buffs[i]
		if buff.remaining_duration < 0.0:
			continue
		buff.remaining_duration -= delta
		if buff.remaining_duration <= 0.0:
			_regen_buffs.remove_at(i)
			removed = true
	return removed


func _try_regen(delta: float) -> bool:
	if _current_energy >= _max_energy:
		return false
	var total_regen_per_second: float = _get_total_regen_per_second()
	if total_regen_per_second <= 0.0:
		return false
	var recovered: float = total_regen_per_second * delta
	if recovered <= 0.0:
		return false
	_current_energy = minf(_max_energy, _current_energy + recovered)
	return true


func _get_total_regen_per_second() -> float:
	var regen_from_stats: float = _get_regen_from_stat_container()
	var regen_from_buffs: float = _calculate_regen_from_buffs()
	return maxf(0.0, regen_from_stats + regen_from_buffs)


func _calculate_regen_from_buffs() -> float:
	var stackable_sum: float = 0.0
	var non_stackable_max: float = 0.0
	for buff in _regen_buffs:
		if buff.stackable:
			stackable_sum += buff.value
		else:
			non_stackable_max = maxf(non_stackable_max, buff.value)
	return stackable_sum + non_stackable_max


func _get_regen_from_stat_container() -> float:
	var parent_node := get_parent()
	if parent_node and parent_node.has_method("get_component"):
		var stat_container = parent_node.get_component(StatContainer)
		if stat_container:
			return float(stat_container.get_stat(StatType.Type.ENERGY_REGEN))
	return _base_regen_per_second


func _deferred_setup_stat_listener() -> void:
	var parent_node := get_parent()
	if parent_node and parent_node.has_method("get_component"):
		var sc: Node = parent_node.get_component(StatContainer)
		if sc and sc.has_signal("stat_changed") and not sc.stat_changed.is_connected(_on_container_stat_changed):
			sc.stat_changed.connect(_on_container_stat_changed)


func _exit_tree() -> void:
	var parent_node := get_parent()
	if parent_node and parent_node.has_method("get_component"):
		var sc: Node = parent_node.get_component(StatContainer)
		if sc and sc.has_signal("stat_changed") and sc.stat_changed.is_connected(_on_container_stat_changed):
			sc.stat_changed.disconnect(_on_container_stat_changed)


func _on_container_stat_changed(stat_type: int, _old_value: float, _new_value: float) -> void:
	if stat_type == StatType.Type.MAX_ENERGY:
		_sync_max_energy_from_stat_container()


func _sync_max_energy_from_stat_container() -> void:
	var parent_node := get_parent()
	if parent_node == null or not parent_node.has_method("get_stat"):
		return
	var stat_max: float = float(parent_node.get_stat(StatType.Type.MAX_ENERGY))
	if stat_max < 0.0:
		return
	if is_equal_approx(_max_energy, stat_max):
		return
	_max_energy = stat_max
	_current_energy = clampf(_current_energy, 0.0, _max_energy)
	# 与 HealthComponent 相同：暂停期间发 energy_changed 时底栏可能不刷新，延到帧末。
	call_deferred("_deferred_emit_energy_sync_after_max")


func _deferred_emit_energy_sync_after_max() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_emit_energy_changed_if_needed(true)
	_refresh_cast_state(true)
	_refresh_process_state()


func _refresh_cast_state(force_emit: bool = false) -> void:
	var next_can_cast: bool = true
	if _last_checked_cost > 0.0:
		next_can_cast = _current_energy >= _last_checked_cost

	if force_emit or next_can_cast != _can_cast:
		_can_cast = next_can_cast
		cast_state_changed.emit(_can_cast)
	else:
		_can_cast = next_can_cast


func _emit_energy_changed_if_needed(force_emit: bool = false) -> void:
	var clamped_max: float = maxf(0.0, _max_energy)
	var clamped_current: float = clampf(_current_energy, 0.0, clamped_max if clamped_max > 0.0 else _current_energy)
	_current_energy = clamped_current

	var changed: bool = force_emit \
		or not is_equal_approx(_last_emit_current, _current_energy) \
		or not is_equal_approx(_last_emit_max, _max_energy)
	if not changed:
		return

	var was_empty: bool = _last_emit_current <= 0.0 and _last_emit_max >= 0.0
	var was_full: bool = is_equal_approx(_last_emit_current, _last_emit_max) and _last_emit_max > 0.0
	_last_emit_current = _current_energy
	_last_emit_max = _max_energy
	energy_changed.emit(_current_energy, _max_energy)
	_emit_event_bus_energy_changed(_current_energy, _max_energy)

	var is_empty_now: bool = _current_energy <= 0.0
	var is_full_now: bool = _max_energy > 0.0 and is_equal_approx(_current_energy, _max_energy)
	if is_empty_now and not was_empty:
		energy_empty.emit()
		_emit_event_bus_signal("character_energy_empty")
	if is_full_now and not was_full:
		energy_full.emit()
		_emit_event_bus_signal("character_energy_full")


func _refresh_process_state() -> void:
	if _is_owner_dead:
		set_process(false)
		return

	var has_timed_buffs := false
	for buff in _regen_buffs:
		if buff.remaining_duration >= 0.0:
			has_timed_buffs = true
			break
	var need_regen: bool = _current_energy < _max_energy and _get_total_regen_per_second() > 0.0
	set_process(has_timed_buffs or need_regen)


func _get_float_field(stats: Resource, field_name: String, default_value: float) -> float:
	if stats == null:
		return default_value
	if field_name in stats:
		return float(stats.get(field_name))
	return default_value


func _emit_event_bus_energy_changed(current_energy: float, max_energy: float) -> void:
	var owner_entity: Node = get_parent()
	_emit_event_bus_signal("character_energy_changed", [owner_entity, current_energy, max_energy])


func _emit_event_bus_signal(signal_name: String, args: Array = []) -> void:
	if not is_instance_valid(CombatEventBus):
		return
	if not CombatEventBus.has_signal(signal_name):
		return
	match args.size():
		EVENT_ARG_COUNT_NONE:
			CombatEventBus.emit_signal(signal_name)
		EVENT_ARG_COUNT_ONE:
			CombatEventBus.emit_signal(signal_name, args[0])
		EVENT_ARG_COUNT_TWO:
			CombatEventBus.emit_signal(signal_name, args[0], args[1])
		EVENT_ARG_COUNT_THREE:
			CombatEventBus.emit_signal(signal_name, args[0], args[1], args[2])
		_:
			push_warning("[EnergyComponent] CombatEventBus signal args too many: %s" % signal_name)
