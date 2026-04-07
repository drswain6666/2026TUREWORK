## 体力组件：与 [EnergyComponent] 分离，供通用 F 持续技等消耗；仅玩家实体挂载。
##
## 疾跑类持续技：开启时仅按秒扣除体力，关闭时仅按表 [member EntityStats.stamina_regen_per_second] 恢复，二者不会同帧叠加。
class_name StaminaComponent
extends Node

signal stamina_changed(current_stamina: float, max_stamina: float)
signal stamina_empty
signal stamina_full
## 疾跑持续扣体力的过程中体力降至 0（用于关闭 F 槽持续技）
signal sprint_stamina_depleted

var _max_stamina: float = 0.0
var _current_stamina: float = 0.0
var _initial_stamina: float = 0.0
## 非疾跑时的每秒恢复（来自数值表）；疾跑开启时不参与结算。
var _idle_regen_per_second: float = 0.0
## >0 表示当前处于「疾跑扣体力」模式，由 [AbilitySustainedRuntime] 在开关技时同步。
var _sustained_stamina_drain_per_sec: float = 0.0

var _is_owner_dead: bool = false
var _last_emit_current: float = -1.0
var _last_emit_max: float = -1.0


func _ready() -> void:
	set_process(false)
	call_deferred("_refresh_process_state")


func _process(delta: float) -> void:
	if delta <= 0.0 or _is_owner_dead:
		return
	if _sustained_stamina_drain_per_sec > 0.0:
		var prev: float = _current_stamina
		var cost: float = _sustained_stamina_drain_per_sec * delta
		_current_stamina = maxf(0.0, _current_stamina - cost)
		if prev > 0.0 and _current_stamina <= 0.0:
			sprint_stamina_depleted.emit()
		_emit_stamina_changed_if_needed()
	elif _current_stamina < _max_stamina and _idle_regen_per_second > 0.0:
		var recovered: float = _idle_regen_per_second * delta
		_current_stamina = minf(_max_stamina, _current_stamina + recovered)
		_emit_stamina_changed_if_needed()
	_refresh_process_state()


func initialize_from_stats(stats: Resource) -> void:
	_max_stamina = maxf(0.0, _get_float_field(stats, "stamina_max", 0.0))
	var default_current: float = _max_stamina
	_initial_stamina = _get_float_field(stats, "stamina_current", default_current)
	_current_stamina = clampf(_initial_stamina, 0.0, _max_stamina)
	_idle_regen_per_second = maxf(0.0, _get_float_field(stats, "stamina_regen_per_second", 0.0))
	_sustained_stamina_drain_per_sec = 0.0
	_is_owner_dead = false
	_emit_stamina_changed_if_needed(true)
	_refresh_process_state()


func apply_level_stats_preserve_current(stats: Resource) -> void:
	var old_current: float = _current_stamina
	_max_stamina = maxf(0.0, _get_float_field(stats, "stamina_max", 0.0))
	var default_current: float = _max_stamina
	_initial_stamina = _get_float_field(stats, "stamina_current", default_current)
	_current_stamina = clampf(old_current, 0.0, _max_stamina)
	_idle_regen_per_second = maxf(0.0, _get_float_field(stats, "stamina_regen_per_second", 0.0))
	_emit_stamina_changed_if_needed(true)
	_refresh_process_state()


func reset_to_initial() -> void:
	_current_stamina = clampf(_initial_stamina, 0.0, _max_stamina)
	_sustained_stamina_drain_per_sec = 0.0
	_emit_stamina_changed_if_needed(true)
	_refresh_process_state()


func on_owner_died() -> void:
	_is_owner_dead = true
	_sustained_stamina_drain_per_sec = 0.0
	set_process(false)


func on_owner_revived() -> void:
	reset_to_initial()
	_is_owner_dead = false
	_refresh_process_state()


func get_current_stamina() -> float:
	return _current_stamina


func get_max_stamina() -> float:
	return _max_stamina


func try_consume(amount: float) -> bool:
	var cost: float = maxf(0.0, amount)
	if cost <= 0.0:
		return true
	if cost > _current_stamina:
		return false
	_current_stamina = maxf(0.0, _current_stamina - cost)
	_emit_stamina_changed_if_needed()
	_refresh_process_state()
	return true


func set_reference_cost_for_preview(_cost: float) -> void:
	pass


## 持续技开启且配置为扣体力时调用；与 [method end_sustained_stamina_drain] 成对。
func begin_sustained_stamina_drain(drain_per_second: float) -> void:
	_sustained_stamina_drain_per_sec = maxf(0.0, drain_per_second)
	_refresh_process_state()


## 持续技关闭或被打断时调用。
func end_sustained_stamina_drain() -> void:
	_sustained_stamina_drain_per_sec = 0.0
	_refresh_process_state()


func _get_float_field(stats: Resource, field_name: String, default_value: float) -> float:
	if stats == null:
		return default_value
	if field_name in stats:
		return float(stats.get(field_name))
	return default_value


func _emit_stamina_changed_if_needed(force_emit: bool = false) -> void:
	var clamped_max: float = maxf(0.0, _max_stamina)
	var clamped_current: float = clampf(_current_stamina, 0.0, clamped_max if clamped_max > 0.0 else _current_stamina)
	_current_stamina = clamped_current

	var changed: bool = force_emit \
		or not is_equal_approx(_last_emit_current, _current_stamina) \
		or not is_equal_approx(_last_emit_max, _max_stamina)
	if not changed:
		return

	var was_empty: bool = _last_emit_current <= 0.0 and _last_emit_max >= 0.0
	var was_full: bool = is_equal_approx(_last_emit_current, _last_emit_max) and _last_emit_max > 0.0
	_last_emit_current = _current_stamina
	_last_emit_max = _max_stamina
	stamina_changed.emit(_current_stamina, _max_stamina)

	var is_empty_now: bool = _current_stamina <= 0.0
	var is_full_now: bool = _max_stamina > 0.0 and is_equal_approx(_current_stamina, _max_stamina)
	if is_empty_now and not was_empty:
		stamina_empty.emit()
	if is_full_now and not was_full:
		stamina_full.emit()


func _refresh_process_state() -> void:
	if _is_owner_dead:
		set_process(false)
		return
	var draining: bool = _sustained_stamina_drain_per_sec > 0.0
	var need_regen: bool = (not draining) and _current_stamina < _max_stamina and _idle_regen_per_second > 0.0
	set_process(draining or need_regen)
