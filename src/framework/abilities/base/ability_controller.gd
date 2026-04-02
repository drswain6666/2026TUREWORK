## 技能控制器 (Ability Controller)
##
## 管理实体的所有技能，包括槽位配置、冷却计算和技能触发。
## [br][br]
## [b]槽位系统：[/b]
## [br]• 被动技能槽（自动激活）
## [br]• 4个主动技能槽（slot_1 ~ slot_4）
## [br]• 普攻槽（鼠标右键）
## [br][br]
## [b]键位配置：[/b]
## [br]通过 key_1 ~ key_4 配置每个槽位的快捷键，默认为 Q/W/E/R
class_name AbilityController
extends Node

const AbilityLoadoutRuntimeScript = preload("res://src/framework/abilities/base/ability_loadout_runtime.gd")
const AbilityProgressionRuntimeScript = preload("res://src/framework/abilities/base/ability_progression_runtime.gd")
const AbilityCooldownRuntimeScript = preload("res://src/framework/abilities/base/ability_cooldown_runtime.gd")
const AbilityRangeRuntimeScript = preload("res://src/framework/abilities/base/ability_range_runtime.gd")
const AbilityCastRuntimeScript = preload("res://src/framework/abilities/base/ability_cast_runtime.gd")
const AbilitySustainedRuntimeScript = preload("res://src/framework/abilities/base/ability_sustained_runtime.gd")
const AbilityApproachRuntimeScript = preload("res://src/framework/abilities/base/ability_approach_runtime.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const NO_TARGET_TYPE: int = AbilityTargetSearcher.TargetType.NONE
## [StatType.Type.ATTACK_RANGE_POINTS] 每 1 点折算的普攻额外射程（像素）
const ATTACK_RANGE_PIXELS_PER_POINT: float = 10.0

## 技能槽位枚举（中性编号，与键位解耦）
enum Slot {
	PASSIVE,  ## 被动技能槽
	SLOT_1,   ## 技能槽1
	SLOT_2,   ## 技能槽2
	SLOT_3,   ## 技能槽3
	SLOT_4,   ## 技能槽4（大招）
}

## 施放失败原因枚举
enum CastFailReason {
	NO_TARGET,           ## 没有有效目标
	TARGET_OUT_OF_RANGE, ## 目标超出范围
	ENERGY_NOT_ENOUGH,   ## 能量不足
	COOLDOWN,            ## 技能冷却中
	SKILL_NOT_ACTIVATED, ## 技能未激活（等级为 0）
}

## 技能施放失败信号：逻辑层发出，表现层（BattleHUD）负责飘字展示。
## @param reason CastFailReason 枚举值
## @param ability 尝试施放的技能
## @param hint 附加提示（NO_TARGET 时传入 AbilityTargetSearcher.TargetType）
signal cast_failed(reason: int, ability: Ability, hint: int)

var abilities: Array[Ability] = []
var cooldowns: Dictionary = {}
## 事件驱动冷却：记录每个技能冷却到期的绝对时间（毫秒）
var _cooldown_end_msec: Dictionary = {}
## 持续技能：每秒扣蓝累计（秒碎片）
var _sustained_drain_accum_sec: Dictionary = {}
var entity: Node = null
var available_skill_points: int = 0
var upgrade_cost_constant: int = 1
var global_can_upgrade: bool = false
## key=skill_id, value={current_level,max_level,can_upgrade}
var _skill_states: Dictionary = {}

## 防抖：记录上次显示"目标超出范围"提示的时间
var _last_out_of_range_warning_time: int = 0
## 防抖时间间隔（毫秒）
var _warning_debounce_ms: int = 500
var _last_not_activated_warning_time: int = 0
var _active_ability: Ability = null
## 普攻锁计时结束时间（毫秒）
var _basic_attack_lock_end_msec: int = 0

## 普攻释放距 / 追踪距（含 [StatType.Type.ATTACK_RANGE_POINTS] 折算）缓存；失效见 [method invalidate_basic_attack_range_cache]
var _basic_attack_range_cache_valid: bool = false
var _cached_basic_attack_range: float = 0.0
var _cached_basic_attack_tracking_range: float = 0.0
var _stat_range_cache_bound: bool = false
## 合并同帧内多次 [method _schedule_sensor_range_sync_deferred]，避免大量单位初始化时排队成百上千次 [method _sync_sensor_range]
var _sensor_range_sync_deferred_pending: bool = false
## 与 [method _bind_stat_container_for_range_cache] 已连接 [signal StatContainer.stat_changed] 的实例；解绑时直接 disconnect，避免 [method Entity.get_component] 在 [method _exit_tree] 中触发子树展平。
var _range_cache_stat_container: StatContainer = null

## 走近地面施法：待发技能与按下时快照的瞄准点 / 站立点
var _pending_approach_ability: Ability = null
var _pending_aim_point: Vector2 = Vector2.ZERO
var _pending_stand_point: Vector2 = Vector2.ZERO
var _approach_command_hooks_bound: bool = false
## 与 [member CharacterMoveState] 到达判定（距目标约 15px）及导航误差对齐，避免「已走到却仍判超距」导致不施法。
const _APPROACH_CAST_RANGE_SLACK_PX: float = 32.0
## 判定当前 [PlayerCommand] 仍为本次走近下发的移动指令（用于取消时是否 [method CommandReceiverComponent.clear_command]）。
const _APPROACH_MOVE_MATCH_EPS_PX: float = 28.0

@export_group("键位配置")

## 技能槽1 对应的 InputMap action
@export var key_1: StringName = KeybindManager.SKILL_SLOT_1

## 技能槽2 对应的 InputMap action
@export var key_2: StringName = KeybindManager.SKILL_SLOT_2

## 技能槽3 对应的 InputMap action
@export var key_3: StringName = KeybindManager.SKILL_SLOT_3

## 技能槽4 对应的 InputMap action
@export var key_4: StringName = KeybindManager.SKILL_SLOT_4

@export_group("技能槽位配置")

## 普攻技能（鼠标右键触发）
@export var basic_attack: Ability

## 被动技能（自动激活，不消耗不冷却）
@export var passive_ability: Ability

## 技能槽1
@export var slot_1: Ability

## 技能槽2
@export var slot_2: Ability

## 技能槽3
@export var slot_3: Ability

## 技能槽4（大招）
@export var slot_4: Ability


func _ready() -> void:
	entity = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)

	# 收集所有技能子节点（向后兼容）
	AbilityLoadoutRuntimeScript.collect_child_abilities(self)
	
	# 自动填充槽位（如果未手动配置）
	_auto_fill_slots()
	
	# 如果没有在 Inspector 中指定普攻，默认使用第一个技能
	if basic_attack == null and abilities.size() > 0:
		basic_attack = abilities[0]

	# 为所有技能（含普攻）应用初始 lv1 配置。
	# 此处与技能升级逻辑解耦：_build_skill_states 只处理成长系统（升级/加点），
	# 而 lv1.tres 中的三阶段时长等运行时配置需要在此统一初始化。
	for ability in _get_all_abilities():
		_apply_initial_stats(ability)

	# MOBA 核心机制：同步感知范围与普攻范围
	_sync_sensor_range()
	_bind_basic_attack_phase_signal()
	
	# 延迟激活被动技能，确保 BuffComponent 已初始化
	# 使用 call_deferred 确保在 Entity._ready() 完成后再激活
	call_deferred("activate_passive")
	call_deferred("_register_embedded_passive_hooks")
	call_deferred("_bind_command_receiver_for_approach")
	call_deferred("_bind_stat_container_for_range_cache")
	set_process(false)


func _static_analysis_anchor() -> void:
	var _runtime_signal_ref: Signal = cast_failed
	var _runtime_state: Array = [
		_cooldown_end_msec,
		_sustained_drain_accum_sec,
		_skill_states,
		_last_out_of_range_warning_time,
		_warning_debounce_ms,
		_last_not_activated_warning_time,
		_basic_attack_lock_end_msec,
		_basic_attack_range_cache_valid,
		_cached_basic_attack_range,
		_cached_basic_attack_tracking_range,
		_stat_range_cache_bound,
		_sensor_range_sync_deferred_pending,
		_range_cache_stat_container,
		_pending_stand_point,
		_approach_command_hooks_bound,
	]


func _register_embedded_passive_hooks() -> void:
	if entity == null:
		return
	## 普攻：不参与 _skill_states，内嵌被动（若有）始终注册。
	if basic_attack:
		basic_attack.register_embedded_passives(entity)
	## 技能栏：仅已激活（等级 > 0）才注册内嵌被动，与 [method trigger_ability] 的 SKILL_NOT_ACTIVATED 一致。
	for ability in [slot_1, slot_2, slot_3, slot_4]:
		if ability == null or ability.stats == null:
			continue
		var sid: StringName = ability.stats.skill_id
		if sid.is_empty():
			continue
		if get_skill_level(sid) <= 0:
			ability.unregister_embedded_passives()
			continue
		ability.register_embedded_passives(entity)


func register_embedded_passive_hooks() -> void:
	_register_embedded_passive_hooks()

func _exit_tree() -> void:
	_disconnect_approach_command_hooks()
	_unbind_stat_container_for_range_cache()


func initialize_skill_progression(initial_skill_points: int, upgrade_cost: int) -> void:
	AbilityProgressionRuntimeScript.initialize_skill_progression(self, initial_skill_points, upgrade_cost)


func grant_skill_points(points: int) -> void:
	AbilityProgressionRuntimeScript.grant_skill_points(self, points)


func try_upgrade_skill(skill_id: StringName) -> bool:
	return AbilityProgressionRuntimeScript.try_upgrade_skill(self, skill_id)


func get_all_skill_states() -> Dictionary:
	return AbilityProgressionRuntimeScript.get_all_skill_states(self)


func get_skill_level(skill_id: StringName) -> int:
	return AbilityProgressionRuntimeScript.get_skill_level(self, skill_id)


## 自动填充槽位（从子节点顺序推断，向后兼容）
## 已占用槽位内的 Ability 不再作为候选，避免某实例场景加载失败时把同一技能填到多个槽（HUD 键位/等级错乱）。
func _auto_fill_slots() -> void:
	AbilityLoadoutRuntimeScript.auto_fill_slots(self)


func _build_skill_states() -> void:
	AbilityProgressionRuntimeScript.build_skill_states(self)


func _recompute_upgrade_states(should_emit: bool) -> void:
	AbilityProgressionRuntimeScript.recompute_upgrade_states(self, should_emit)


## 激活被动技能
## 在 _ready() 和 revive() 时调用
func activate_passive() -> void:
	if not passive_ability:
		return
	
	if not entity:
		return
	
	# 创建上下文并激活被动
	passive_ability.activate(entity)


## 获取指定槽位的技能
func get_ability_by_slot(slot: Slot) -> Ability:
	return AbilityLoadoutRuntimeScript.get_ability_by_slot(self, slot)


## 获取指定槽位对应的 InputMap action
func get_key_for_slot(slot: Slot) -> StringName:
	return AbilityLoadoutRuntimeScript.get_key_for_slot(self, slot)


## 获取 UI 显示用的槽位数据
## 返回数组：[{slot: Slot, ability: Ability, key: StringName}, ...]
func get_ui_slot_data() -> Array[Dictionary]:
	return AbilityLoadoutRuntimeScript.get_ui_slot_data(self)


## 为单个技能应用初始 lv1 配置（初始化职责，与升级职责解耦）。
## [br]所有技能（含普攻）在 _ready 时均会调用此方法；
## [br]若该技能没有 lv1 数据，则静默跳过，不影响流程。
func _apply_initial_stats(ability: Ability) -> void:
	if ability == null or ability.stats == null:
		return
	var skill_id: StringName = ability.stats.skill_id
	if skill_id.is_empty():
		return
	apply_skill_level_stats(skill_id, 1)


## 检查普攻是否已就绪（冷却结束且未在施放中）
func is_basic_attack_ready() -> bool:
	if basic_attack == null:
		return false
	if basic_attack.is_casting:
		return false
	if _get_basic_attack_lock_remaining() > 0.0:
		return false
	return cooldowns.get(basic_attack, 0.0) <= 0.0


## 获取普攻当前剩余冷却时间（秒）
func get_basic_attack_cooldown_remaining() -> float:
	if basic_attack == null:
		return 0.0
	return maxf(_get_basic_attack_lock_remaining(), maxf(0.0, cooldowns.get(basic_attack, 0.0)))


## 按技能ID应用指定等级的数值资源（不改变原释放逻辑）
func apply_skill_level_stats(skill_id: StringName, level: int) -> void:
	if skill_id.is_empty():
		return
	var touched_basic_attack: bool = false
	for ability in _get_all_abilities():
		if ability == null or ability.stats == null:
			continue
		if ability.stats.skill_id != skill_id:
			continue
		var source_stats: AbilityStats = ability.stats
		var stats_for_level: AbilityStats = source_stats.get_stats_for_level(level)
		if stats_for_level == null:
			continue
		var duplicated_stats: AbilityStats = stats_for_level.duplicate(true)
		# 等级切片 .tres 常不写 damage_strategy：若为空则沿用技能基座，避免 Hitbox 走 fallback 并丢失加成逻辑。
		if duplicated_stats.damage_strategy == null and source_stats.damage_strategy != null:
			duplicated_stats.damage_strategy = source_stats.damage_strategy.duplicate(true)
		# 保留成长元数据，避免切换到某级后丢失后续等级映射。
		duplicated_stats.initial_level = source_stats.initial_level
		duplicated_stats.max_level = source_stats.max_level
		duplicated_stats.level_stats = source_stats.level_stats.duplicate(true)
		ability.stats = duplicated_stats
		if ability == basic_attack:
			touched_basic_attack = true
	if touched_basic_attack:
		invalidate_basic_attack_range_cache()
		# 与 [method _ready] 内同步 [_sync_sensor_range] 一致；勿再 [method _schedule_sensor_range_sync_deferred]，否则同帧末会重复排队 N 次传感器同步（大量刷怪/进关首帧尖峰）。
		_sync_sensor_range()


func _get_all_abilities() -> Array[Ability]:
	return AbilityLoadoutRuntimeScript.get_all_abilities(self)


## 获取用于在 UI（技能栏）中显示的技能列表（向后兼容）
## 排除标记为普攻的技能，因为它们通常绑定在鼠标按键上
func get_ui_abilities() -> Array[Ability]:
	return AbilityLoadoutRuntimeScript.get_ui_abilities(self)


func _sync_sensor_range() -> void:
	AbilityRangeRuntimeScript.sync_sensor_range(self)


func get_basic_attack_range() -> float:
	return AbilityRangeRuntimeScript.get_basic_attack_range(self)


## 普攻索敌/释放距离的额外像素（来自实体 [StatType.Type.ATTACK_RANGE_POINTS] × [constant ATTACK_RANGE_PIXELS_PER_POINT]）
func get_basic_attack_range_extension_pixels() -> float:
	return AbilityRangeRuntimeScript.get_basic_attack_range_extension_pixels(self)


## 仅标记普攻射程缓存为脏（不触发传感器同步；同步请调用 [method _sync_sensor_range] 或 [method _schedule_sensor_range_sync_deferred]）
func invalidate_basic_attack_range_cache() -> void:
	AbilityRangeRuntimeScript.invalidate_basic_attack_range_cache(self)


func _schedule_sensor_range_sync_deferred() -> void:
	AbilityRangeRuntimeScript.schedule_sensor_range_sync_deferred(self)


func _flush_deferred_sensor_range_sync() -> void:
	AbilityRangeRuntimeScript.flush_deferred_sensor_range_sync(self)


func _bind_stat_container_for_range_cache() -> void:
	AbilityRangeRuntimeScript.bind_stat_container_for_range_cache(self)


func _unbind_stat_container_for_range_cache() -> void:
	AbilityRangeRuntimeScript.unbind_stat_container_for_range_cache(self)


func _on_stat_container_stat_changed_for_range(stat_type: int, _old_value: float, _new_value: float) -> void:
	AbilityRangeRuntimeScript.on_stat_container_stat_changed_for_range(
		self,
		stat_type,
		_old_value,
		_new_value
	)


func _recompute_basic_attack_range_cache() -> void:
	AbilityRangeRuntimeScript.recompute_basic_attack_range_cache(self)


func _compute_ability_range_no_cache(ability: Ability) -> float:
	return AbilityRangeRuntimeScript.compute_ability_range_no_cache(self, ability)


func _compute_basic_attack_tracking_range_no_cache() -> float:
	return AbilityRangeRuntimeScript.compute_basic_attack_tracking_range_no_cache(self)


func is_basic_attack_skill(ability: Ability) -> bool:
	return AbilityRangeRuntimeScript.is_basic_attack_skill(self, ability)


func get_basic_attack_tracking_range() -> float:
	return AbilityRangeRuntimeScript.get_basic_attack_tracking_range(self)


## 获取普攻当前的首选目标
func get_basic_attack_target() -> Node:
	return AbilityRangeRuntimeScript.get_basic_attack_target(self)


## 普攻目标是否落在首个 [HitboxSpawner] 与当前朝向一致的多边形内（扇形/矩形等）。
## 无 Spawner 时回退 true，保持原圆形射程逻辑。
func is_basic_attack_target_within_hitbox_footprint(target: Node2D) -> bool:
	return AbilityRangeRuntimeScript.is_basic_attack_target_within_hitbox_footprint(self, target)


## 获取指定技能的范围
func get_ability_range(ability: Ability) -> float:
	return AbilityRangeRuntimeScript.get_ability_range(self, ability)


## 获取指定技能当前可用的目标（由技能自己的搜索组件决定）
func get_ability_targets(ability: Ability) -> Array:
	return AbilityRangeRuntimeScript.get_ability_targets(self, ability)


func _process(_delta: float) -> void:
	AbilityCooldownRuntimeScript.process(self, _delta)


## 是否存在需要每帧刷新的冷却显示（技能 CD 或普攻锁）。
func _needs_cooldown_display_process() -> bool:
	return AbilityCooldownRuntimeScript.needs_cooldown_display_process(self)


func trigger_ability_by_idx(idx: int) -> void:
	AbilityCastRuntimeScript.trigger_ability_by_idx(self, idx)


## 通过槽位触发技能
func trigger_ability_by_slot(slot: Slot) -> void:
	AbilityCastRuntimeScript.trigger_ability_by_slot(self, slot)


## 预填 [param context.targets] 时仍须满足技能施法距离（[AbilityStats.ability_range] / [AbilityRange]），否则敌人会在追击途中反复空放技能。
func _validate_prefilled_targets_for_cast(ability: Ability, context: AbilityContext) -> bool:
	return AbilityCastRuntimeScript.validate_prefilled_targets_for_cast(self, ability, context)


## 敌人 AI：按槽位顺序尝试释放首个冷却就绪的技能（每调用最多触发一个）；仅对 [Enemy] 生效。
func try_trigger_auto_skills(preferred_targets: Array[Node] = []) -> void:
	AbilityCastRuntimeScript.try_trigger_auto_skills(self, preferred_targets)


@warning_ignore("unreachable_code")
func trigger_ability(ability: Ability, injected_context: AbilityContext = null) -> void:
	AbilityCastRuntimeScript.trigger_ability(self, ability, injected_context)
	return
	@warning_ignore("unreachable_code")
	if ability == null:
		push_warning("[AbilityController] Ability is null!")
		return
	# 任意新的手动施法（非走近完成回调）先取消「先走再放」；并清除仍为本次走近的移动指令。
	if injected_context == null:
		_cancel_pending_approach_cast()

	if _is_basic_attack_ability(ability) and _get_basic_attack_lock_remaining() > 0.0:
		return

	if ability.stats:
		var current_skill_level: int = get_skill_level(ability.stats.skill_id)
		if current_skill_level <= 0 and not _is_basic_attack_ability(ability):
			_emit_cast_failed(CastFailReason.SKILL_NOT_ACTIVATED, ability, 0, true)
			return

	# 被动技能不能手动触发
	if _is_passive_ability(ability):
		return

	if _try_handle_sustained_skill_trigger(ability, injected_context):
		return

	# 冷却检查
	if cooldowns.get(ability, 0.0) > 0.0:
		_emit_cast_failed(CastFailReason.COOLDOWN, ability, 0, false)
		return

	# 检查技能是否正在施放中
	if ability.is_casting:
		return

	# 三阶段规则：
	# - 若当前是普攻：允许被新技能打断；但攻点触发后会启动普攻锁计时，限制下一次普攻时机
	# - 若当前是非普攻：维持原规则（前摇/生效期锁定，后摇可取消）
	if _active_ability and _active_ability != ability and _active_ability.is_casting:
		var active_is_basic_attack: bool = _is_basic_attack_ability(_active_ability)
		if active_is_basic_attack:
			# 普攻允许被其他技能打断；攻点后的下一次普攻时机由普攻锁计时控制。
			_active_ability.interrupt(true)
		else:
			if _active_ability.is_in_windup_or_active():
				return
			if _active_ability.is_in_recovery():
				_active_ability.interrupt(true)

	if injected_context == null and _try_start_approach_ground_cast(ability):
		return

	var context: AbilityContext
	if injected_context != null:
		context = injected_context
		context.caster = entity
		context.ability = ability
		if not _validate_prefilled_targets_for_cast(ability, context):
			if entity is Enemy:
				return
			_emit_cast_failed(CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
			return
	else:
		context = AbilityContext.new(entity, ability)
		var searcher := ability.get_target_searcher()
		if searcher and searcher.requires_target:
			if searcher.has_target_out_of_range(context):
				_emit_cast_failed(CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
				return
			var found: Array = searcher.search_targets(context)
			if found.is_empty():
				_emit_cast_failed(CastFailReason.NO_TARGET, ability, searcher.target_type, false)
				return
			context.targets.assign(found)

	if not _try_consume_energy_for_ability(ability):
		_emit_cast_failed(CastFailReason.ENERGY_NOT_ENOUGH, ability, 0, false)
		return

	_active_ability = ability
	# 必须在 activate 之前连接：零前摇/后摇技能会在 activate 调用栈内就 finish 并 emit ability_finished，
	# 若在此之后才 connect，信号已错过；仅靠 is_casting 分支在部分协程时序下不可靠。
	var finished_cb: Callable = _on_ability_finished.bind(ability)
	if ability.ability_finished.is_connected(finished_cb):
		ability.ability_finished.disconnect(finished_cb)
	ability.ability_finished.connect(finished_cb, CONNECT_ONE_SHOT)
	ability.activate(entity, context)
	if not is_instance_valid(ability):
		return
	# 异步施法：仍在施法则已由 ONE_SHOT 等待后续 emit。
	# 若已结束但连接仍在，说明本段施法从未 emit（异常路径），手动结算以免漏 CD。
	if not ability.is_casting and ability.ability_finished.is_connected(finished_cb):
		ability.ability_finished.disconnect(finished_cb)
		_on_ability_finished(ability)


func _try_consume_energy_for_ability(ability: Ability) -> bool:
	return AbilityCastRuntimeScript.try_consume_energy_for_ability(self, ability)


## 技能结束回调：设置冷却时间
func _on_ability_finished(ability: Ability) -> void:
	AbilityCooldownRuntimeScript.on_ability_finished(self, ability)


## 应用冷却时间，并注册 SceneTreeTimer 到期事件。
func _apply_cooldown(ability: Ability) -> void:
	AbilityCooldownRuntimeScript.apply_cooldown(self, ability)


func _on_cooldown_expired(ability: Ability) -> void:
	AbilityCooldownRuntimeScript.on_cooldown_expired(self, ability)


func is_in_locked_cast_phase() -> bool:
	return AbilityCastRuntimeScript.is_in_locked_cast_phase(self)


func can_move_now() -> bool:
	return AbilityCastRuntimeScript.can_move_now(self)


func try_interrupt_recovery_for_move() -> bool:
	return AbilityCastRuntimeScript.try_interrupt_recovery_for_move(self)


func on_owner_died() -> void:
	AbilityCooldownRuntimeScript.on_owner_died(self)


## 检查技能是否是单位目标技能
## [br]判断标准：有 AbilityTargetSearcher 组件且 requires_target = true
## [br][b]注意：[/b]此方法已废弃，保留以兼容旧代码。新代码应直接检查 searcher.requires_target
func _is_target_unit_ability(ability: Ability) -> bool:
	if not ability:
		return false
	
	var searcher = ability.get_target_searcher()
	if searcher:
		return searcher.requires_target
	
	return false


## 发射施放失败信号（含防抖支持）。
## [br]表现层（BattleHUD）监听此信号负责飘字展示，控制层不再直接调用 FloatText。
## @param reason CastFailReason 枚举值
## @param ability 尝试施放的技能
## @param hint 附加提示（NO_TARGET 时为 target_type）
## @param debounce 是否应用防抖间隔
func _emit_cast_failed(reason: int, ability: Ability, hint: int, debounce: bool) -> void:
	AbilityCastRuntimeScript.emit_cast_failed(self, reason, ability, hint, debounce)


func _get_skill_repository() -> Node:
	return SkillRepository


func _resolve_skill_type(stats: AbilityStats, skill_repo: Node, skill_id: StringName) -> StringName:
	if stats != null and stats.has_method("get_skill_type"):
		var from_stats: StringName = stats.get_skill_type()
		if not from_stats.is_empty():
			return from_stats
	if skill_repo != null and skill_repo.has_method("get_skill_type"):
		return skill_repo.get_skill_type(skill_id)
	return &"active_skill"


func _is_basic_attack_ability(ability: Ability) -> bool:
	if ability == null:
		return false
	if ability == basic_attack:
		return true
	if ability.stats == null:
		return false
	return _resolve_skill_type(ability.stats, _get_skill_repository(), ability.stats.skill_id) == &"basic_attack"


func _is_passive_ability(ability: Ability) -> bool:
	if ability == null or ability.stats == null:
		return false
	var skill_type: StringName = _resolve_skill_type(ability.stats, _get_skill_repository(), ability.stats.skill_id)
	return (
		skill_type == &"passive_ability"
		or skill_type == &"hero_passive_skill"
		or skill_type == &"passive_skill"
	)


func _is_sustained_skill(ability: Ability) -> bool:
	return AbilitySustainedRuntimeScript.is_sustained_skill(self, ability)


func _try_sustained_open_energy(ability: Ability) -> bool:
	return AbilitySustainedRuntimeScript.try_sustained_open_energy(self, ability)


func _try_consume_sustained_energy(amount: float) -> bool:
	return AbilitySustainedRuntimeScript.try_consume_sustained_energy(self, amount)


func _stop_sustained_skill_due_to_energy(ability: Ability) -> void:
	AbilitySustainedRuntimeScript.stop_sustained_skill_due_to_energy(self, ability)


func _tick_sustained_energy_drains(delta: float) -> void:
	AbilitySustainedRuntimeScript.tick_sustained_energy_drains(self, delta)


func _drain_sustained_skills_on_basic_attack_active() -> void:
	AbilitySustainedRuntimeScript.drain_sustained_skills_on_basic_attack_active(self)


func _stop_all_sustained_skills_on_death() -> void:
	AbilitySustainedRuntimeScript.stop_all_sustained_skills_on_death(self)


func _try_handle_sustained_skill_trigger(ability: Ability, injected_context: AbilityContext) -> bool:
	return AbilitySustainedRuntimeScript.try_handle_sustained_skill_trigger(self, ability, injected_context)


func _bind_basic_attack_phase_signal() -> void:
	AbilitySustainedRuntimeScript.bind_basic_attack_phase_signal(self)


func _on_basic_attack_cast_phase_changed(new_phase: Ability.CastPhase, _old_phase: Ability.CastPhase) -> void:
	AbilitySustainedRuntimeScript.on_basic_attack_cast_phase_changed(self, new_phase, _old_phase)


func _get_basic_attack_lock_duration() -> float:
	return AbilityCooldownRuntimeScript.get_basic_attack_lock_duration(self)


func _get_basic_attack_lock_remaining() -> float:
	return AbilityCooldownRuntimeScript.get_basic_attack_lock_remaining(self)


func _get_caster_physics_position() -> Vector2:
	return AbilityRangeRuntimeScript.get_caster_physics_position(self)


func _bind_command_receiver_for_approach() -> void:
	AbilityApproachRuntimeScript.bind_command_receiver_for_approach(self)


func _disconnect_approach_command_hooks() -> void:
	AbilityApproachRuntimeScript.disconnect_approach_command_hooks(self)


func _cancel_pending_approach_cast() -> void:
	AbilityApproachRuntimeScript.cancel_pending_approach_cast(self)


func _try_start_approach_ground_cast(ability: Ability) -> bool:
	return AbilityApproachRuntimeScript.try_start_approach_ground_cast(self, ability)


func _on_approach_command_changed(new_cmd: PlayerCommand) -> void:
	AbilityApproachRuntimeScript.on_approach_command_changed(self, new_cmd)


@warning_ignore("unreachable_code")
func _on_approach_command_completed(old_cmd: PlayerCommand) -> void:
	AbilityApproachRuntimeScript.on_approach_command_completed(self, old_cmd)
	return
	@warning_ignore("unreachable_code")
	if _pending_approach_ability == null:
		return
	if old_cmd == null or old_cmd.type != PlayerCommand.Type.MOVE_TO_POS:
		_cancel_pending_approach_cast()
		return
	var ab: Ability = _pending_approach_ability
	var P: Vector2 = _pending_aim_point
	_cancel_pending_approach_cast()
	var R: float = AbilityApproachGroundCast.get_cast_range_for(ab, entity)
	var caster_pos: Vector2 = _get_caster_physics_position()
	if caster_pos.distance_to(P) > R + _APPROACH_CAST_RANGE_SLACK_PX:
		push_warning("[AbilityController] 走近施法后仍超出范围，已取消施放")
		return
	var ctx := AbilityContext.new(entity, ab)
	ctx.targets = [P]
	trigger_ability(ab, ctx)
