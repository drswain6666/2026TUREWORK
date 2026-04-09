## 技能控制器 (Ability Controller)
##
## 管理实体的所有技能，包括槽位配置、冷却计算和技能触发。
## [br][br]
## [b]槽位系统：[/b]
## [br]• 被动技能槽（自动激活）
## [br]• 4个主动技能槽（slot_1 ~ slot_4）
## [br]• 通用交互槽（默认 F，跨职业体力开关技等）
## [br]• 通用 D 槽（默认 D，可选姿态/蹲下等；未配置则空置）
## [br]• 普攻槽（鼠标右键）
## [br][br]
## [b]键位配置：[/b]
## [br]通过 key_1 ~ key_4、key_interaction、key_d 配置槽位快捷键，默认为 Q/W/E/R/F/D
class_name AbilityController
extends Node

const AbilityLoadoutRuntimeScript = preload("res://src/framework/abilities/base/ability_loadout_runtime.gd")
const AbilityProgressionRuntimeScript = preload("res://src/framework/abilities/base/ability_progression_runtime.gd")
const AbilityCooldownRuntimeScript = preload("res://src/framework/abilities/base/ability_cooldown_runtime.gd")
const AbilityRangeRuntimeScript = preload("res://src/framework/abilities/base/ability_range_runtime.gd")
const AbilityCastRuntimeScript = preload("res://src/framework/abilities/base/ability_cast_runtime.gd")
const AbilitySustainedRuntimeScript = preload("res://src/framework/abilities/base/ability_sustained_runtime.gd")
const AbilityApproachRuntimeScript = preload("res://src/framework/abilities/base/ability_approach_runtime.gd")
const AbilityAIRuntimeScript = preload("res://src/framework/abilities/base/ability_ai_runtime.gd")
const AbilitySessionRuntimeScript = preload("res://src/framework/abilities/base/ability_session_runtime.gd")
const AbilitySetupRuntimeScript = preload("res://src/framework/abilities/base/ability_setup_runtime.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")
const NO_TARGET_TYPE: int = AbilityTargetSearcher.TargetType.NONE
## [StatType.Type.ATTACK_RANGE_POINTS] 每 1 点折算的普攻额外射程（像素）
const ATTACK_RANGE_PIXELS_PER_POINT: float = 10.0
const LEGACY_COMBAT_CAST_API_DEPRECATED: bool = true
const LEGACY_COMBAT_CAST_API_REMOVE_AFTER: String = "2026-06-30"

## 技能槽位枚举（中性编号，与键位解耦）
enum Slot {
	PASSIVE,  ## 被动技能槽
	SLOT_1,   ## 技能槽1
	SLOT_2,   ## 技能槽2
	SLOT_3,   ## 技能槽3
	SLOT_4,   ## 技能槽4（大招）
	SLOT_RELOAD, ## 换弹槽（默认 X）
	SLOT_INTERACTION, ## 通用 F 槽（跨职业）
	SLOT_D, ## 通用 D 槽（跨职业可选）
}

## 施放失败原因枚举
enum CastFailReason {
	NO_TARGET,           ## 没有有效目标
	TARGET_OUT_OF_RANGE, ## 目标超出范围
	ENERGY_NOT_ENOUGH,   ## 能量不足
	COOLDOWN,            ## 技能冷却中
	SKILL_NOT_ACTIVATED, ## 技能未激活（等级为 0）
	NO_AMMO,             ## 匣内无弹（无法普攻）
	RELOADING,           ## 换弹中无法普攻
	NO_RESERVE_AMMO,     ## 备弹不足以换弹（按换弹键时）
	STAMINA_NOT_ENOUGH,  ## 体力不足（持续技开启门槛等）；置末以免改动既有枚举数值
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
## 由 [AbilityCastRuntime] 读写，用于弹药/换弹门控飘字防抖；勿删。
@warning_ignore("unused_private_class_variable")
var _last_ammo_gate_warning_time: int = 0
var _active_ability: Ability = null
## 敌人 AI 当前锁定的主动技能（意图提交）；玩家实体始终为 null。
var _enemy_skill_lock: Ability = null
var _enemy_auto_cast_abilities_cache: Array = []
var _enemy_auto_cast_abilities_cache_valid: bool = false
## 普攻锁计时结束时间（毫秒）
var _basic_attack_lock_end_msec: int = 0

## 普攻释放距 / 追踪距（含 [StatType.Type.ATTACK_RANGE_POINTS] 折算）缓存；失效见 [method invalidate_basic_attack_range_cache]
var _basic_attack_range_cache_valid: bool = false
var _cached_basic_attack_range: float = 0.0
var _cached_basic_attack_tracking_range: float = 0.0
var _stat_range_cache_bound: bool = false
## 合并同帧内多次 [method _schedule_sensor_range_sync_deferred]，避免大量单位初始化时排队成百上千次 [method _sync_sensor_range]
var _sensor_range_sync_deferred_pending: bool = false
## Cache enemy skill target search results within the current physics frame.
var _ability_target_cache_physics_frame: int = -1
var _ability_target_cache: Dictionary = {}
## 与 [method _bind_stat_container_for_range_cache] 已连接 [signal StatContainer.stat_changed] 的实例；解绑时直接 disconnect，避免 [method Entity.get_component] 在 [method _exit_tree] 中触发子树展平。
var _range_cache_stat_container: StatContainer = null
var _legacy_cast_api_warned: bool = false

## 走近地面施法：待发技能与按下时快照的瞄准点 / 站立点
var _pending_approach_ability: Ability = null
var _pending_aim_point: Vector2 = Vector2.ZERO
var _pending_stand_point: Vector2 = Vector2.ZERO
## 与 [member CharacterMoveState] 到达判定（距目标约 15px）及导航误差对齐，避免「已走到却仍判超距」导致不施法。
const _APPROACH_CAST_RANGE_SLACK_PX: float = 32.0
## 判定当前走近任务的移动意图是否仍与本次缓存目标一致（用于是否发送 stop intent）。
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

## 换弹槽对应的 InputMap action
@export var key_reload: StringName = KeybindManager.SKILL_SLOT_RELOAD

## 通用交互槽（默认 F）
@export var key_interaction: StringName = KeybindManager.SKILL_SLOT_INTERACTION

## 通用 D 槽（默认 D）
@export var key_d: StringName = KeybindManager.SKILL_SLOT_D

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

## 换弹技能（填充弹匣）
@export var slot_reload: Ability

## 通用 F 槽技能（全英雄可挂同一实例场景）
@export var slot_interaction: Ability

## 通用 D 槽技能（未配置则技能栏该位空置）
@export var slot_d: Ability

@export_group("敌人技能AI")
## 敌人自动施法优先配置；未配置时回退为 slot_1 -> slot_4 的旧顺序。
## 运行时 [Enemy] 会从 [EnemyStats.skill_priority_profile] 再赋一次（与表一致）；在敌人场景中显式引用同名 .tres 仅为编辑器预览，导表不会自动写入此槽位。
@export var enemy_skill_priority_profile: Resource


func _ready() -> void:
	AbilitySetupRuntimeScript.ready(self)
	if not ProgressionEventBus.level_up.is_connected(_on_progression_level_up):
		ProgressionEventBus.level_up.connect(_on_progression_level_up)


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
		_ability_target_cache_physics_frame,
		_ability_target_cache,
		_range_cache_stat_container,
		_active_ability,
		_enemy_skill_lock,
		_enemy_auto_cast_abilities_cache,
		_enemy_auto_cast_abilities_cache_valid,
		_pending_approach_ability,
		_pending_aim_point,
		_pending_stand_point,
		enemy_skill_priority_profile,
	]


func _register_embedded_passive_hooks() -> void:
	AbilitySetupRuntimeScript.register_embedded_passive_hooks(self)


func register_embedded_passive_hooks() -> void:
	_register_embedded_passive_hooks()

func _exit_tree() -> void:
	if ProgressionEventBus.level_up.is_connected(_on_progression_level_up):
		ProgressionEventBus.level_up.disconnect(_on_progression_level_up)
	AbilitySetupRuntimeScript.exit_tree(self)


func _on_progression_level_up(level_entity: Node, _old_level: int, _new_level: int) -> void:
	if level_entity == null or level_entity != entity:
		return
	AbilityProgressionRuntimeScript.apply_binding_grants_on_level_up(self)


func initialize_skill_progression(initial_skill_points: int, upgrade_cost: int) -> void:
	AbilityProgressionRuntimeScript.initialize_skill_progression(self, initial_skill_points, upgrade_cost)


func grant_skill_points(points: int) -> void:
	AbilityProgressionRuntimeScript.grant_skill_points(self, points)


func try_spend_skill_points(amount: int) -> bool:
	return AbilityProgressionRuntimeScript.try_spend_skill_points(self, amount)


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
	AbilitySetupRuntimeScript.activate_passive(self)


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
	AbilityProgressionRuntimeScript.apply_initial_stats(self, ability)


## 检查普攻是否已就绪（冷却结束且未在施放中）
func is_basic_attack_ready() -> bool:
	return AbilityCooldownRuntimeScript.is_basic_attack_ready(self)


## 获取普攻当前剩余冷却时间（秒）
func get_basic_attack_cooldown_remaining() -> float:
	return AbilityCooldownRuntimeScript.get_basic_attack_cooldown_remaining(self)


## 按技能ID应用指定等级的数值资源（不改变原释放逻辑）
func apply_skill_level_stats(skill_id: StringName, level: int) -> void:
	AbilityProgressionRuntimeScript.apply_skill_level_stats(self, skill_id, level)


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


func is_ability_target_within_hitbox_footprint(ability: Ability, target: Node2D) -> bool:
	return AbilityRangeRuntimeScript.is_ability_target_within_hitbox_footprint(self, ability, target)


## 获取指定技能的范围
func get_ability_range(ability: Ability) -> float:
	return AbilityRangeRuntimeScript.get_ability_range(self, ability)


## 获取指定技能当前可用的目标（由技能自己的搜索组件决定）
func get_ability_targets(ability: Ability) -> Array:
	return AbilityRangeRuntimeScript.get_ability_targets(self, ability)


func invalidate_ability_target_cache() -> void:
	AbilitySessionRuntimeScript.invalidate_ability_target_cache(self)


func _process(_delta: float) -> void:
	AbilityCooldownRuntimeScript.process(self, _delta)
	AbilityApproachRuntimeScript.process_pending_approach(self)


## 是否存在需要每帧刷新的冷却显示（技能 CD 或普攻锁）。
func _needs_cooldown_display_process() -> bool:
	return AbilityCooldownRuntimeScript.needs_cooldown_display_process(self)


func trigger_ability_by_idx(idx: int) -> void:
	_warn_legacy_cast_api("trigger_ability_by_idx")
	AbilityCastRuntimeScript.trigger_ability_by_idx(self, idx)


## 通过槽位触发技能
func trigger_ability_by_slot(slot: Slot) -> void:
	_warn_legacy_cast_api("trigger_ability_by_slot")
	AbilityCastRuntimeScript.trigger_ability_by_slot(self, slot)


## 预填 [param context.targets] 时仍须满足技能施法距离（[AbilityStats.ability_range] / [AbilityRange]），否则敌人会在追击途中反复空放技能。
func _validate_prefilled_targets_for_cast(ability: Ability, context: AbilityContext) -> bool:
	return AbilityCastRuntimeScript.validate_prefilled_targets_for_cast(self, ability, context)


## 敌人 AI：按槽位顺序尝试释放首个冷却就绪的技能（每调用最多触发一个）；仅对 [Enemy] 生效。
func try_trigger_auto_skills(preferred_targets: Array[Node] = []) -> void:
	AbilityAIRuntimeScript.try_trigger_auto_skills(self, preferred_targets)


func should_defer_enemy_skill_request() -> bool:
	return AbilityAIRuntimeScript.should_defer_enemy_skill_request(self)


func trigger_ability(ability: Ability, injected_context: AbilityContext = null) -> void:
	_warn_legacy_cast_api("trigger_ability")
	if ability == null:
		return
	if injected_context != null:
		if OS.is_debug_build():
			push_warning("[AbilityController] Deprecated trigger_ability(context) bypassed by legacy caller")
		AbilityCastRuntimeScript.execute_cast_internal(self, ability, injected_context)
		return
	if entity == null or not is_instance_valid(entity):
		return
	CombatInputGateway.submit_intent(
		CombatIntent.cast_ability_by_instance(
			entity.get_instance_id(),
			ability.get_instance_id(),
			CombatIntent.Source.SYSTEM
		)
	)


func _warn_legacy_cast_api(api_name: String) -> void:
	if _legacy_cast_api_warned:
		return
	_legacy_cast_api_warned = true
	if not OS.is_debug_build():
		return
	push_warning(
		"[AbilityController] %s is legacy API and scheduled for removal after %s. Use CombatIntent pipeline instead."
		% [api_name, LEGACY_COMBAT_CAST_API_REMOVE_AFTER]
	)


func execute_combat_cast_command(ability: Ability, injected_context: AbilityContext = null) -> void:
	# Combat command path: ability is already arbitrated as legal.
	AbilityCastRuntimeScript.execute_cast_internal(self, ability, injected_context)

func _try_consume_energy_for_ability(ability: Ability) -> bool:
	return AbilityCastRuntimeScript.try_consume_energy_for_ability(self, ability)


## 技能结束回调：设置冷却时间
func _on_ability_finished(ability: Ability) -> void:
	AbilityCooldownRuntimeScript.on_ability_finished(self, ability)
	if entity:
		var ammo: Node = entity.get_component(_AmmoReloadScr)
		if ammo and ability == basic_attack:
			ammo.notify_basic_attack_finished()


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
	AbilitySessionRuntimeScript.on_owner_died(self)


func get_enemy_skill_lock() -> Ability:
	return AbilitySessionRuntimeScript.get_enemy_skill_lock(self)


func set_enemy_skill_lock(ability: Ability) -> void:
	AbilitySessionRuntimeScript.set_enemy_skill_lock(self, ability)


func clear_enemy_skill_lock() -> void:
	AbilitySessionRuntimeScript.clear_enemy_skill_lock(self)


func invalidate_enemy_auto_cast_abilities_cache() -> void:
	_enemy_auto_cast_abilities_cache_valid = false
	_enemy_auto_cast_abilities_cache.clear()


## 检查技能是否是单位目标技能
## [br]判断标准：有 AbilityTargetSearcher 组件且 requires_target = true
## [br][b]注意：[/b]此方法已废弃，保留以兼容旧代码。新代码应直接检查 searcher.requires_target
func _is_target_unit_ability(ability: Ability) -> bool:
	return AbilityRangeRuntimeScript.is_target_unit_ability(self, ability)


## 发射施放失败信号（含防抖支持）。
## [br]表现层（BattleHUD）监听此信号负责飘字展示，控制层不再直接调用 FloatText。
## @param reason CastFailReason 枚举值
## @param ability 尝试施放的技能
## @param hint 附加提示（NO_TARGET 时为 target_type）
## @param debounce 是否应用防抖间隔
func _emit_cast_failed(reason: int, ability: Ability, hint: int, debounce: bool) -> void:
	AbilityCastRuntimeScript.emit_cast_failed(self, reason, ability, hint, debounce)


func _get_skill_repository() -> Node:
	return AbilitySetupRuntimeScript.get_skill_repository()


func _resolve_skill_type(stats: AbilityStats, skill_repo: Node, skill_id: StringName) -> StringName:
	return AbilitySetupRuntimeScript.resolve_skill_type(stats, skill_repo, skill_id)


func _is_basic_attack_ability(ability: Ability) -> bool:
	return AbilitySetupRuntimeScript.is_basic_attack_ability(self, ability)


func _is_passive_ability(ability: Ability) -> bool:
	return AbilitySetupRuntimeScript.is_passive_ability(self, ability)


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


func _cancel_pending_approach_cast() -> void:
	AbilityApproachRuntimeScript.cancel_pending_approach_cast(self)


func _try_start_approach_ground_cast(ability: Ability) -> bool:
	return AbilityApproachRuntimeScript.try_start_approach_ground_cast(self, ability)
