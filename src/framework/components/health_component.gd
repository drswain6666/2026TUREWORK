## 生命组件 (Health Component)
##
## 负责管理实体的生命值逻辑。
## [br]包括数值增减、死亡判定及信号分发。
## [br][br]
## [b]核心职责：[/b]
## [br]• 管理当前/最大生命值
## [br]• 处理伤害和治疗
## [br]• 触发死亡判定
## [br][br]
## [b]信号：[/b]
## [br]• [signal health_changed] - 生命值变化时触发
## [br]• [signal damaged] - 受到伤害时触发
## [br]• [signal healed] - 治疗时触发
## [br]• [signal died] - 死亡时触发
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## var health = entity.get_component(HealthComponent)
## health.apply_damage(50.0)
## health.heal(20.0)
## if health.is_dead:
##     print("Entity is dead")
## [/codeblock]
## @tutorial(实体系统架构): res://学习报告/架构设计/实体系统架构.md
class_name HealthComponent
extends Node

const _StatTypeScript = preload("res://src/framework/stats/modifier/stat_type.gd")
const PASSIVE_REGEN_TICK_SEC: float = 0.1
## 被动生命回复飘字合并窗口（秒）；tick 为 0.1s，避免每跳一条飘字。
const PASSIVE_REGEN_FLOAT_INTERVAL_SEC: float = 1.0

var _regen_timer: Timer = null
var _passive_regen_float_accum: float = 0.0
var _passive_regen_since_last_float: float = 0.0

## 生命值变化信号
signal health_changed(current: float, max_health: float)

## 受到伤害信号
signal damaged(amount: float)

## 治疗信号
signal healed(amount: float)

## 死亡信号
signal died

## 最大生命值
var max_health: float = 100

## 当前生命值（自动 clamp 到合法范围）
var current_health: float:
	set(value):
		current_health = clamp(value, 0, max_health)
	get:
		return current_health

## 是否已死亡
var is_dead: bool:
	get:
		return current_health <= 0


func _ready() -> void:
	set_process(false)
	_regen_timer = Timer.new()
	_regen_timer.name = "PassiveRegenTimer"
	_regen_timer.wait_time = PASSIVE_REGEN_TICK_SEC
	_regen_timer.one_shot = false
	_regen_timer.autostart = false
	add_child(_regen_timer)
	if not _regen_timer.timeout.is_connected(_on_passive_regen_tick):
		_regen_timer.timeout.connect(_on_passive_regen_tick)
	if not died.is_connected(_on_self_died):
		died.connect(_on_self_died)
	if not damaged.is_connected(_on_damaged_refresh_regen):
		damaged.connect(_on_damaged_refresh_regen)
	call_deferred("_deferred_setup_stat_listener")


func _on_passive_regen_tick() -> void:
	if is_dead:
		_stop_regen_timer()
		return
	var owner_entity := get_parent()
	if owner_entity == null or not owner_entity.has_method("get_stat"):
		_stop_regen_timer()
		return
	var rps: float = float(owner_entity.get_stat(_StatTypeScript.Type.HEALTH_REGEN))
	if rps <= 0.0 or current_health >= max_health:
		_flush_passive_regen_float_accum()
		_refresh_passive_regen_process_state()
		return
	var actual: float = _apply_heal_delta(rps * PASSIVE_REGEN_TICK_SEC)
	if actual > 0.0:
		_passive_regen_float_accum += actual
		_passive_regen_since_last_float += PASSIVE_REGEN_TICK_SEC
		if _passive_regen_since_last_float >= PASSIVE_REGEN_FLOAT_INTERVAL_SEC:
			_show_heal_float_text(_passive_regen_float_accum)
			_passive_regen_float_accum = 0.0
			_passive_regen_since_last_float = 0.0
	_refresh_passive_regen_process_state()


func _stop_regen_timer() -> void:
	if _regen_timer != null and not _regen_timer.is_stopped():
		_regen_timer.stop()


## 初始化生命值
func initialize(health_val: float) -> void:
	max_health = health_val
	current_health = health_val
	health_changed.emit(current_health, max_health)
	_refresh_passive_regen_process_state()


## 受到伤害
func apply_damage(amount: float) -> void:
	if is_dead:
		return
	
	current_health -= amount
	damaged.emit(amount)
	health_changed.emit(current_health, max_health)
	_refresh_passive_regen_process_state()
	
	if current_health <= 0:
		died.emit()


## 应用治疗增量（不刷新被动回表、不飘字）；供 [method heal] 与被动 tick 共用。
func _apply_heal_delta(amount: float) -> float:
	if is_dead:
		return 0.0
	var health_before: float = current_health
	if health_before >= max_health:
		return 0.0
	current_health += amount
	var actual_heal: float = current_health - health_before
	if actual_heal <= 0.0:
		return 0.0
	healed.emit(actual_heal)
	health_changed.emit(current_health, max_health)
	return actual_heal


## 治疗
## @param show_float_text 为 false 时由调用方自行决定飘字（被动回复在 tick 内按窗口合并飘字）。
func heal(amount: float, show_float_text: bool = true) -> void:
	var actual_heal: float = _apply_heal_delta(amount)
	if actual_heal <= 0.0:
		_refresh_passive_regen_process_state()
		return
	if show_float_text:
		_show_heal_float_text(actual_heal)
	_refresh_passive_regen_process_state()


func _flush_passive_regen_float_accum() -> void:
	if _passive_regen_float_accum <= 0.001:
		_passive_regen_float_accum = 0.0
		_passive_regen_since_last_float = 0.0
		return
	_show_heal_float_text(_passive_regen_float_accum)
	_passive_regen_float_accum = 0.0
	_passive_regen_since_last_float = 0.0


## 显示恢复飘字
func _show_heal_float_text(heal_amount: float) -> void:
	# 获取所属实体位置
	var owner_entity = get_parent()
	if not owner_entity or not (owner_entity is Node2D):
		return
	
	var spawn_pos: Vector2 = (owner_entity as Node2D).global_position
	
	# 格式化恢复数值（保留整数，带 + 号）
	var heal_text: String = "+%.0f" % heal_amount
	
	# 显示恢复飘字（使用绿色）
	FloatText.show_heal_text(heal_text, spawn_pos)


func on_owner_died() -> void:
	_passive_regen_float_accum = 0.0
	_passive_regen_since_last_float = 0.0
	_stop_regen_timer()


func on_owner_revived() -> void:
	_refresh_passive_regen_process_state()


func _on_self_died() -> void:
	_stop_regen_timer()


func _on_damaged_refresh_regen(_amount: float) -> void:
	_refresh_passive_regen_process_state()


func _deferred_setup_stat_listener() -> void:
	var owner_entity := get_parent()
	if owner_entity and owner_entity.has_method("get_component"):
		var sc: Node = owner_entity.get_component(StatContainer)
		if sc and sc.has_signal("stat_changed") and not sc.stat_changed.is_connected(_on_container_stat_changed):
			sc.stat_changed.connect(_on_container_stat_changed)
	_refresh_passive_regen_process_state()


func _on_container_stat_changed(stat_type: int, _old_value: float, _new_value: float) -> void:
	if stat_type == _StatTypeScript.Type.MAX_HEALTH:
		_sync_max_health_from_stat_container()
	if stat_type == _StatTypeScript.Type.HEALTH_REGEN or stat_type == _StatTypeScript.Type.MAX_HEALTH:
		_refresh_passive_regen_process_state()


func _sync_max_health_from_stat_container() -> void:
	var owner_entity := get_parent()
	if owner_entity == null or not owner_entity.has_method("get_stat"):
		return
	var stat_max: float = float(owner_entity.get_stat(_StatTypeScript.Type.MAX_HEALTH))
	if stat_max <= 0.0:
		return
	if is_equal_approx(max_health, stat_max):
		return
	max_health = stat_max
	current_health = current_health
	# 属性三选一等逻辑在 get_tree().paused == true 时应用修饰器；此时可暂停 UI 可能收不到信号。
	# 延到本帧末尾再发，通常在 _close 解除暂停之后，底栏血条能收到 health_changed。
	call_deferred("_deferred_emit_health_changed_sync")


func _deferred_emit_health_changed_sync() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	health_changed.emit(current_health, max_health)


func _refresh_passive_regen_process_state() -> void:
	if _regen_timer == null:
		return
	if is_dead:
		_stop_regen_timer()
		return
	var owner_entity := get_parent()
	if owner_entity == null or not owner_entity.has_method("get_stat"):
		_stop_regen_timer()
		return
	var rps: float = float(owner_entity.get_stat(_StatTypeScript.Type.HEALTH_REGEN))
	var need: bool = rps > 0.0 and current_health < max_health
	if need:
		if _regen_timer.is_stopped():
			_regen_timer.start()
	else:
		_flush_passive_regen_float_accum()
		_stop_regen_timer()
