## 技能基类 (Ability Base)
##
## 所有技能的基类，管理技能的冷却、组件和激活逻辑。
## [br]技能通过挂载 [AbilityComponent] 子节点来定义具体行为。
## [br][br]
## [b]核心职责：[/b]
## [br]• 管理技能冷却时间
## [br]• 提供 [member hitbox_toggle]（运行时/动画轨道用，非检视器配置项；Manifest 由 Spawner/表现层自行管理）
## [br]• 激活所有子 [AbilityComponent] 组件
## [br][br]
## [b]使用方式：[/b]
## [br]1. 创建技能场景，根节点挂载此脚本
## [br]2. 添加 [AbilityStats] 资源配置数值
## [br]3. 添加所需的 [AbilityComponent] 子节点
## [br]4. 通过 [AbilityController] 管理和触发
class_name Ability
extends Node

const _AbilitySustainedToggleScr = preload("res://src/framework/abilities/components/ability_sustained_toggle.gd")
const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")

enum CastPhase {
	IDLE,
	WINDUP,
	ACTIVE,
	RECOVERY,
}

## 技能数值配置资源
@export var stats: AbilityStats

## 伤害判定开关：由施法时间轴与 AnimationPlayer 轨道驱动；[HitboxSpawner] 监听 [signal hitbox_toggle_changed]。
var hitbox_toggle: bool = false:
	set(v):
		if hitbox_toggle != v:
			hitbox_toggle = v
			hitbox_toggle_changed.emit(v)

signal hitbox_toggle_changed(state: bool)
@warning_ignore("unused_signal")
signal ability_hit(target: Node, context: AbilityContext) # 技能命中信号：用于命中时施加Buff等机制（由 Manifest 等外部 emit）
signal ability_finished() # 技能结束信号：当技能持续时间结束时发出，用于延迟冷却时间
signal cast_phase_changed(new_phase: CastPhase, old_phase: CastPhase)
## 持续技能开关状态变化（由 AbilityController 在开关成功时发出）。
@warning_ignore("unused_signal")
signal sustained_state_changed(active: bool)

var current_cooldown: float
var _is_finished: bool = false # 标记技能是否已结束
var is_casting: bool = false # 标记技能是否正在施放中
var _current_phase: CastPhase = CastPhase.IDLE
var _cast_serial: int = 0
var _cached_context: AbilityContext = null
var _current_windup_duration: float = 0.0
var _current_active_duration: float = 0.0
var _current_recovery_duration: float = 0.0
var _cached_range_component: AbilityRange = null
var _cached_hitbox_spawner: HitboxSpawner = null
var _cached_target_searcher: AbilityTargetSearcher = null
var _range_component_cached: bool = false
var _hitbox_spawner_cached: bool = false
var _target_searcher_cached: bool = false

func _ready() -> void:
	child_entered_tree.connect(_on_component_tree_changed)
	child_exiting_tree.connect(_on_component_tree_changed)
	_invalidate_component_caches()


func _on_component_tree_changed(_node: Node) -> void:
	_invalidate_component_caches()


func _invalidate_component_caches() -> void:
	_cached_range_component = null
	_cached_hitbox_spawner = null
	_cached_target_searcher = null
	_range_component_cached = false
	_hitbox_spawner_cached = false
	_target_searcher_cached = false

## 获取该技能定义的范围组件
func get_range_component() -> AbilityRange:
	if _range_component_cached:
		return _cached_range_component

	for child in get_children():
		if child is AbilityRange:
			_cached_range_component = child
			_range_component_cached = true
			return _cached_range_component

	_range_component_cached = true
	return null


## 在技能子树中查找第一个 [HitboxSpawner]（深度优先）。
func find_first_hitbox_spawner_in_subtree() -> HitboxSpawner:
	if _hitbox_spawner_cached:
		return _cached_hitbox_spawner

	_cached_hitbox_spawner = _find_first_hitbox_spawner_in_subtree(self)
	_hitbox_spawner_cached = true
	return _cached_hitbox_spawner


func _find_first_hitbox_spawner_in_subtree(node: Node) -> HitboxSpawner:
	for child in node.get_children():
		if child is HitboxSpawner:
			return child as HitboxSpawner
	for child in node.get_children():
		var nested: HitboxSpawner = _find_first_hitbox_spawner_in_subtree(child)
		if nested != null:
			return nested
	return null


## 获取该技能定义的目标搜索组件（含子树；支持 [AbilityComponentGroup] 等中间包装节点）
func get_target_searcher() -> AbilityTargetSearcher:
	if _target_searcher_cached:
		return _cached_target_searcher

	_cached_target_searcher = _find_first_target_searcher_in_subtree(self)
	_target_searcher_cached = true
	return _cached_target_searcher


func _find_first_target_searcher_in_subtree(node: Node) -> AbilityTargetSearcher:
	for child in node.get_children():
		if child is AbilityTargetSearcher:
			return child as AbilityTargetSearcher
	for child in node.get_children():
		var nested: AbilityTargetSearcher = _find_first_target_searcher_in_subtree(child)
		if nested != null:
			return nested
	return null

## 激活技能
## [br]若 [param injected_context] 非空，则直接使用该上下文（目标已由调用方预填）；
## [br]否则创建新 [AbilityContext] 并自行执行目标搜索。
## [br][br]
## @param entity 释放技能的实体
## @param injected_context 由 AbilityController 预构建并预填目标的上下文（可选）
func activate(entity: Node, injected_context: AbilityContext = null) -> void:
	if is_casting:
		return

	var context: AbilityContext
	if injected_context != null:
		context = injected_context
	else:
		context = AbilityContext.new(entity, self)
	_cached_context = context

	if is_passive_skill():
		_activate_passive_components(context)
		return

	if stats != null and stats.is_sustained_skill_type():
		return

	_prepare_cast_durations(entity)
	_reset_cast_state()

	# 无预填目标时由搜索器搜索；已由 [AbilityController] 预填目标时仍须同步朝向（搜索器的 activate 会被跳过）。
	var target_searcher := get_target_searcher()
	if target_searcher and not context.has_targets():
		target_searcher.activate(context)
	elif target_searcher:
		target_searcher.apply_facing_to_primary_target(context)

	_run_cast_timeline(_cast_serial)

func _activate_all_non_target_components(context: AbilityContext) -> void:
	var target_searcher = get_target_searcher()
	for child in get_children():
		if child is AbilityComponent and child != target_searcher:
			child.activate(context)


func _activate_phase_components(context: AbilityContext, phase: CastPhase) -> void:
	var target_searcher = get_target_searcher()
	for child in get_children():
		if not (child is AbilityComponent) or child == target_searcher:
			continue
		var component := child as AbilityComponent
		if component.should_execute_in_phase(phase):
			## 必须 await：含 [member AbilityComponent.exec_delay] 的组件（如火球 DelayedSpawn）否则会与 [method finish] 竞态，is_casting 已 false 后 _activate 被跳过。
			await component.activate(context)


func _activate_passive_components(context: AbilityContext) -> void:
	_activate_all_non_target_components(context)


func _reset_cast_state() -> void:
	_is_finished = false
	is_casting = true
	hitbox_toggle = false
	_cast_serial += 1


## 死亡等业务触发后走与主动技相同的 [windup/active/recovery] 时间轴（由 [AbilityPassiveDeathExplosion] 等 [code]call_deferred[/code] 调用，避免与 [method AbilityController.on_owner_died] 内 [method interrupt] 同帧竞态）。
## [br]要求 [param context.caster] 仍为有效实体（尸体未清理前）；[member HitboxSpawner] 若需世界坐标脉冲爆炸请开启其脉冲导出项。
func begin_death_triggered_cast(context: AbilityContext) -> void:
	if is_casting or stats == null or context == null:
		return
	if context.ability != self or not is_instance_valid(context.caster):
		return
	_cached_context = context
	_prepare_cast_durations(context.caster)
	_reset_cast_state()
	_notify_death_cast_windup_vfx()
	_run_death_cast_timeline_async()


func _notify_death_cast_windup_vfx() -> void:
	for c: Node in get_children():
		if c.has_method("play_death_cast_windup_vfx"):
			c.call("play_death_cast_windup_vfx", _cached_context)


func _run_death_cast_timeline_async() -> void:
	var serial: int = _cast_serial
	await _run_cast_timeline(serial)


func _prepare_cast_durations(entity: Node) -> void:
	var windup: float = 0.0
	var active: float = 0.0
	var recovery: float = 0.0
	if stats:
		var timeline: Vector3 = stats.resolve_timeline_durations()
		windup = timeline.x
		active = timeline.y
		recovery = timeline.z

	# 普攻三阶段时长按攻速等比缩放，不依赖反查 AbilityController。
	if stats and stats.is_basic_attack_skill():
		var attack_speed: float = 1.0
		if entity and entity.has_method("get_stat"):
			attack_speed = maxf(0.01, float(entity.get_stat(StatType.Type.ATTACK_SPEED)))
		windup /= attack_speed
		active /= attack_speed
		recovery /= attack_speed

	_current_windup_duration = maxf(0.0, windup)
	_current_active_duration = maxf(0.0, active)
	_current_recovery_duration = maxf(0.0, recovery)


func _run_cast_timeline(serial: int) -> void:
	_set_phase(CastPhase.WINDUP)
	await _activate_phase_components(_cached_context, CastPhase.WINDUP)
	if not _is_serial_valid(serial):
		return
	if _current_windup_duration > 0.0:
		await get_tree().create_timer(_current_windup_duration, false).timeout
	if not _is_serial_valid(serial):
		return

	_set_phase(CastPhase.ACTIVE)
	_consume_basic_attack_ammo_if_needed(serial)
	if not _is_serial_valid(serial):
		return
	await _activate_phase_components(_cached_context, CastPhase.ACTIVE)
	if not _is_serial_valid(serial):
		return
	hitbox_toggle = true
	# Hitbox 经 call_deferred 入树并 deferred 开 monitoring；active 为 0 时若立刻关盒会与同批 deferred 的关盒叠在一起，
	# 判定窗为零。用极短真实时间等待，避免依赖 physics_frame 信号（部分环境下与暂停/帧序不兼容）。
	var active_wait: float = _current_active_duration
	if active_wait <= 0.0:
		active_wait = 1.0 / 60.0
	await get_tree().create_timer(active_wait, false).timeout
	if not _is_serial_valid(serial):
		return

	hitbox_toggle = false
	_set_phase(CastPhase.RECOVERY)
	await _activate_phase_components(_cached_context, CastPhase.RECOVERY)
	if not _is_serial_valid(serial):
		return
	if _current_recovery_duration > 0.0:
		await get_tree().create_timer(_current_recovery_duration, false).timeout
	if not _is_serial_valid(serial):
		return

	finish()

## 通知技能结束（由组件调用）
## [br]当技能的持续时间结束时，组件应调用此方法通知技能结束。
## [br]技能结束后会发出 [signal ability_finished] 信号，用于延迟冷却时间。
func finish() -> void:
	if not _is_finished:
		_is_finished = true
		_cast_serial += 1
		_cached_context = null
		hitbox_toggle = false
		_set_phase(CastPhase.IDLE)
		is_casting = false # 清除施放状态
		ability_finished.emit()


func interrupt(force_close_hitbox: bool = true) -> void:
	if not is_casting:
		return
	_cast_serial += 1
	_cached_context = null
	_is_finished = false
	if force_close_hitbox:
		hitbox_toggle = false
	finish()


func is_in_windup_or_active() -> bool:
	return _current_phase == CastPhase.WINDUP or _current_phase == CastPhase.ACTIVE


func is_in_recovery() -> bool:
	return _current_phase == CastPhase.RECOVERY


func can_move_during_recovery() -> bool:
	if not stats:
		return true
	return stats.can_move_during_recovery


func get_current_phase() -> CastPhase:
	return _current_phase


## 当前施法流程中缓存的上下文（未在施法或已 [method finish] 时为 null）。供近战命中等路径触发 [signal ability_hit] 时使用。
func get_cast_context() -> AbilityContext:
	return _cached_context


func _set_phase(new_phase: CastPhase) -> void:
	if _current_phase == new_phase:
		return
	var old_phase: CastPhase = _current_phase
	_current_phase = new_phase
	cast_phase_changed.emit(new_phase, old_phase)


func _is_serial_valid(serial: int) -> bool:
	return is_casting and serial == _cast_serial


func is_passive_skill() -> bool:
	return stats != null and stats.is_passive_skill_type()


func find_sustained_toggle_component() -> Node:
	for child in get_children():
		if child is _AbilitySustainedToggleScr:
			return child
	return null


func _consume_basic_attack_ammo_if_needed(_serial: int) -> void:
	if stats == null or not stats.is_basic_attack_skill():
		return
	if _cached_context == null:
		return
	var caster: Node = _cached_context.caster
	if caster == null or not is_instance_valid(caster):
		return
	if not caster.has_method("get_component"):
		return
	var ammo: Node = caster.get_component(_AmmoReloadScr)
	if ammo == null:
		return
	if not ammo.consume_one_round():
		if ammo.has_method("is_jam_waiting") and ammo.is_jam_waiting():
			var ac: AbilityController = caster.get_component(AbilityController) as AbilityController
			if ac:
				ac._emit_cast_failed(AbilityController.CastFailReason.JAMMED, self, 0, true)
		interrupt(true)
		return
	ammo.mark_pending_auto_reload_if_empty()


func register_embedded_passives(caster: Node) -> void:
	for child in get_children():
		if child is AbilityEmbeddedPassiveComponent:
			(child as AbilityEmbeddedPassiveComponent).register_passive(caster, self)


func unregister_embedded_passives() -> void:
	for child in get_children():
		if child is AbilityEmbeddedPassiveComponent:
			(child as AbilityEmbeddedPassiveComponent).unregister_passive()
