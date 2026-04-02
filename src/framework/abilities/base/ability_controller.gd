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
	for child in get_children():
		if child is Ability:
			abilities.push_back(child)
	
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
	available_skill_points = maxi(0, initial_skill_points)
	upgrade_cost_constant = maxi(0, upgrade_cost)
	_build_skill_states()
	ProgressionEventBus.skill_points_changed.emit(entity, available_skill_points)
	_recompute_upgrade_states(true)


func grant_skill_points(points: int) -> void:
	if points <= 0:
		return
	available_skill_points = maxi(0, available_skill_points + points)
	ProgressionEventBus.skill_points_changed.emit(entity, available_skill_points)
	_recompute_upgrade_states(true)


func try_upgrade_skill(skill_id: StringName) -> bool:
	if skill_id.is_empty() or not _skill_states.has(skill_id):
		return false
	var state: Dictionary = _skill_states[skill_id]
	var current_skill_level: int = int(state.get("current_level", 0))
	var skill_max_level: int = int(state.get("max_level", 1))
	if current_skill_level >= skill_max_level:
		return false
	var cost: int = maxi(0, upgrade_cost_constant)
	if available_skill_points < cost:
		return false
	available_skill_points = maxi(0, available_skill_points - cost)
	var old_level: int = current_skill_level
	var new_level: int = clampi(current_skill_level + 1, 1, skill_max_level)
	state["current_level"] = new_level
	_skill_states[skill_id] = state
	apply_skill_level_stats(skill_id, new_level)
	ProgressionEventBus.skill_level_changed.emit(entity, skill_id, old_level, new_level)
	ProgressionEventBus.skill_points_changed.emit(entity, available_skill_points)
	_recompute_upgrade_states(true)
	_register_embedded_passive_hooks()
	return true


func get_all_skill_states() -> Dictionary:
	return _skill_states.duplicate(true)


func get_skill_level(skill_id: StringName) -> int:
	if skill_id.is_empty() or not _skill_states.has(skill_id):
		return 0
	var state: Dictionary = _skill_states[skill_id]
	return maxi(0, int(state.get("current_level", 0)))


## 自动填充槽位（从子节点顺序推断，向后兼容）
## 已占用槽位内的 Ability 不再作为候选，避免某实例场景加载失败时把同一技能填到多个槽（HUD 键位/等级错乱）。
func _auto_fill_slots() -> void:
	var used: Dictionary = {}
	for slot_ability in [basic_attack, passive_ability, slot_1, slot_2, slot_3, slot_4]:
		if slot_ability != null:
			used[slot_ability] = true
	var candidates: Array[Ability] = []
	for a in abilities:
		if a == null or a == basic_attack or a == passive_ability:
			continue
		if used.has(a):
			continue
		candidates.append(a)
	var idx := 0
	if slot_1 == null and idx < candidates.size():
		slot_1 = candidates[idx]
		idx += 1
	if slot_2 == null and idx < candidates.size():
		slot_2 = candidates[idx]
		idx += 1
	if slot_3 == null and idx < candidates.size():
		slot_3 = candidates[idx]
		idx += 1
	if slot_4 == null and idx < candidates.size():
		slot_4 = candidates[idx]


func _build_skill_states() -> void:
	_skill_states.clear()
	var skill_repo = _get_skill_repository()
	if skill_repo == null:
		return
	var slot_data: Array[Dictionary] = get_ui_slot_data()
	for item in slot_data:
		var ability = item.get("ability", null)
		if ability == null or ability.stats == null:
			continue
		var skill_id: StringName = ability.stats.skill_id
		if skill_id.is_empty():
			continue
		var init_level: int = skill_repo.get_skill_initial_level(skill_id)
		var max_skill_level: int = skill_repo.get_skill_max_level(skill_id)
		var skill_type: StringName = _resolve_skill_type(ability.stats, skill_repo, skill_id)
		var current_skill_level: int = init_level
		# 技能类型驱动：
		# - basic_attack: 不参与技能成长（UI槽位中通常也不会进入这里）
		# - passive_ability / hero_passive_skill: 英雄初始自带，且不升级
		# - active_skill / passive_skill: 开局未激活，需要加点解锁
		if skill_type == &"basic_attack":
			continue
		if skill_type == &"passive_ability" or skill_type == &"hero_passive_skill":
			current_skill_level = maxi(1, init_level)
			max_skill_level = current_skill_level
		else:
			current_skill_level = 0
		# 敌人槽位技能：开局视为已解锁（不走英雄加点）；在 Entity._ready 内调用
		if current_skill_level <= 0 and entity is Enemy:
			current_skill_level = maxi(1, init_level)
		_skill_states[skill_id] = {
			"current_level": current_skill_level,
			"max_level": max_skill_level,
			"can_upgrade": false
		}
		if current_skill_level > 0:
			apply_skill_level_stats(skill_id, current_skill_level)


func _recompute_upgrade_states(should_emit: bool) -> void:
	var any_can_upgrade: bool = false
	var need_cost: int = maxi(0, upgrade_cost_constant)
	for skill_id in _skill_states.keys():
		var state: Dictionary = _skill_states[skill_id]
		var current_skill_level: int = int(state.get("current_level", 0))
		var skill_max_level: int = int(state.get("max_level", 1))
		var can_upgrade: bool = current_skill_level < skill_max_level and available_skill_points >= need_cost
		state["can_upgrade"] = can_upgrade
		_skill_states[skill_id] = state
		any_can_upgrade = any_can_upgrade or can_upgrade
		if should_emit:
			ProgressionEventBus.skill_upgrade_state_changed.emit(entity, skill_id, can_upgrade, current_skill_level, skill_max_level)
	if global_can_upgrade != any_can_upgrade:
		global_can_upgrade = any_can_upgrade
		ProgressionEventBus.global_skill_upgrade_state_changed.emit(entity, global_can_upgrade)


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
	match slot:
		Slot.PASSIVE: return passive_ability
		Slot.SLOT_1: return slot_1
		Slot.SLOT_2: return slot_2
		Slot.SLOT_3: return slot_3
		Slot.SLOT_4: return slot_4
		_: return null


## 获取指定槽位对应的 InputMap action
func get_key_for_slot(slot: Slot) -> StringName:
	match slot:
		Slot.SLOT_1: return key_1
		Slot.SLOT_2: return key_2
		Slot.SLOT_3: return key_3
		Slot.SLOT_4: return key_4
		_: return &""


## 获取 UI 显示用的槽位数据
## 返回数组：[{slot: Slot, ability: Ability, key: StringName}, ...]
func get_ui_slot_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	
	# 被动技能槽（无键位）
	if passive_ability:
		result.append({
			"slot": Slot.PASSIVE,
			"ability": passive_ability,
			"key": &""
		})
	
	# 4个主动技能槽位
	var slots := [
		[Slot.SLOT_1, slot_1],
		[Slot.SLOT_2, slot_2],
		[Slot.SLOT_3, slot_3],
		[Slot.SLOT_4, slot_4],
	]
	
	for item in slots:
		var slot: Slot = item[0]
		var ability: Ability = item[1]
		if ability:
			result.append({
				"slot": slot,
				"ability": ability,
				"key": get_key_for_slot(slot),
				"skill_id": ability.stats.skill_id if ability.stats else &""
			})
	
	return result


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
	var list: Array[Ability] = []
	for ability in abilities:
		if ability:
			list.append(ability)
	for slot in [passive_ability, basic_attack, slot_1, slot_2, slot_3, slot_4]:
		var a: Ability = slot
		if a and not list.has(a):
			list.append(a)
	return list


## 获取用于在 UI（技能栏）中显示的技能列表（向后兼容）
## 排除标记为普攻的技能，因为它们通常绑定在鼠标按键上
func get_ui_abilities() -> Array[Ability]:
	var list: Array[Ability] = []
	for a in abilities:
		if a != basic_attack:
			list.append(a)
	return list


func _sync_sensor_range() -> void:
	if not entity: return
	var sensor = entity.get_component(SensorComponent)
	if not sensor:
		sensor = entity.create_sensor()
		# 如果传感器是动态创建的，需要重新设置 collision_mask
		if entity.has_method("_setup_collision_identity"):
			entity._setup_collision_identity()
		
	if sensor:
		var range_val = get_basic_attack_tracking_range()
		sensor.set_radius(range_val)


func get_basic_attack_range() -> float:
	return get_ability_range(basic_attack)


## 普攻索敌/释放距离的额外像素（来自实体 [StatType.Type.ATTACK_RANGE_POINTS] × [constant ATTACK_RANGE_PIXELS_PER_POINT]）
func get_basic_attack_range_extension_pixels() -> float:
	if entity == null or not entity.has_method("get_stat"):
		return 0.0
	return maxf(0.0, float(entity.get_stat(StatType.Type.ATTACK_RANGE_POINTS))) * ATTACK_RANGE_PIXELS_PER_POINT


## 仅标记普攻射程缓存为脏（不触发传感器同步；同步请调用 [method _sync_sensor_range] 或 [method _schedule_sensor_range_sync_deferred]）
func invalidate_basic_attack_range_cache() -> void:
	_basic_attack_range_cache_valid = false


func _schedule_sensor_range_sync_deferred() -> void:
	if not is_inside_tree() or _sensor_range_sync_deferred_pending:
		return
	_sensor_range_sync_deferred_pending = true
	call_deferred("_flush_deferred_sensor_range_sync")


func _flush_deferred_sensor_range_sync() -> void:
	_sensor_range_sync_deferred_pending = false
	_sync_sensor_range()


func _bind_stat_container_for_range_cache() -> void:
	if entity == null or not entity.has_method("get_component"):
		return
	var sc: StatContainer = entity.get_component(StatContainer) as StatContainer
	if sc == null:
		return
	if sc.stat_changed.is_connected(_on_stat_container_stat_changed_for_range):
		_range_cache_stat_container = sc
		_stat_range_cache_bound = true
		return
	sc.stat_changed.connect(_on_stat_container_stat_changed_for_range)
	_range_cache_stat_container = sc
	_stat_range_cache_bound = true


func _unbind_stat_container_for_range_cache() -> void:
	if not _stat_range_cache_bound:
		return
	_stat_range_cache_bound = false
	var sc: StatContainer = _range_cache_stat_container
	_range_cache_stat_container = null
	if sc != null and is_instance_valid(sc) and sc.stat_changed.is_connected(_on_stat_container_stat_changed_for_range):
		sc.stat_changed.disconnect(_on_stat_container_stat_changed_for_range)


func _on_stat_container_stat_changed_for_range(stat_type: int, _old_value: float, _new_value: float) -> void:
	if stat_type == StatType.Type.ATTACK_RANGE_POINTS:
		invalidate_basic_attack_range_cache()
		_schedule_sensor_range_sync_deferred()


func _recompute_basic_attack_range_cache() -> void:
	if basic_attack == null:
		_cached_basic_attack_range = 100.0
		_cached_basic_attack_tracking_range = 300.0 + get_basic_attack_range_extension_pixels()
	else:
		_cached_basic_attack_range = _compute_ability_range_no_cache(basic_attack)
		_cached_basic_attack_tracking_range = _compute_basic_attack_tracking_range_no_cache()
	_basic_attack_range_cache_valid = true


func _compute_ability_range_no_cache(ability: Ability) -> float:
	if not ability:
		return 100.0
	var range_comp = ability.get_range_component()
	if range_comp:
		return range_comp.get_range()
	var ext: float = 0.0
	if _is_basic_attack_ability(ability):
		ext = get_basic_attack_range_extension_pixels()
	if ability.stats and ability.stats.uses_hitbox_range_authority():
		var sp: HitboxSpawner = ability.find_first_hitbox_spawner_in_subtree()
		if sp:
			return sp.get_authoritative_reach_pixels() + ext
		push_warning(
			"AbilityController: skill_id=%s range_authority=hitbox 但未找到 HitboxSpawner，已回退 ability_range。"
			% String(ability.stats.skill_id)
		)
	var base_range: float = 100.0
	if ability.stats:
		base_range = ability.stats.ability_range
	return base_range + ext


func _compute_basic_attack_tracking_range_no_cache() -> float:
	var base_tr: float = 300.0
	if basic_attack and basic_attack.stats:
		base_tr = basic_attack.stats.tracking_range
	return base_tr + get_basic_attack_range_extension_pixels()


func is_basic_attack_skill(ability: Ability) -> bool:
	return _is_basic_attack_ability(ability)


func get_basic_attack_tracking_range() -> float:
	if not _basic_attack_range_cache_valid:
		_recompute_basic_attack_range_cache()
	return _cached_basic_attack_tracking_range


## 获取普攻当前的首选目标
func get_basic_attack_target() -> Node:
	var targets = get_ability_targets(basic_attack)
	if targets.size() > 0 and (targets[0] is CharacterBody2D):
		return targets[0] as Node
	return null


## 普攻目标是否落在首个 [HitboxSpawner] 与当前朝向一致的多边形内（扇形/矩形等）。
## 无 Spawner 时回退 true，保持原圆形射程逻辑。
func is_basic_attack_target_within_hitbox_footprint(target: Node2D) -> bool:
	if basic_attack == null or target == null or not is_instance_valid(target):
		return false
	var sp: HitboxSpawner = basic_attack.find_first_hitbox_spawner_in_subtree()
	if sp == null:
		return true
	var caster_ent: Entity = entity as Entity
	if caster_ent == null:
		return true
	var wp: Vector2 = (
		target.get_physics_position()
		if target is Entity
		else target.global_position
	)
	return sp.is_world_point_in_melee_shape(caster_ent, wp)


## 获取指定技能的范围
func get_ability_range(ability: Ability) -> float:
	if not ability:
		return 100.0
	if ability == basic_attack:
		if not _basic_attack_range_cache_valid:
			_recompute_basic_attack_range_cache()
		return _cached_basic_attack_range
	return _compute_ability_range_no_cache(ability)


## 获取指定技能当前可用的目标（由技能自己的搜索组件决定）
func get_ability_targets(ability: Ability) -> Array:
	if not ability: return []
	
	var searcher = ability.get_target_searcher()
	if searcher:
		# 创建一个临时的 context 进行搜索测试
		var context = AbilityContext.new(entity, ability)
		return searcher.search_targets(context)
	
	# 如果技能没配搜索器，默认使用实体的通用传感器寻找最近敌人
	var sensor := entity.get_component(SensorComponent) as SensorComponent
	if sensor:
		var t: CharacterBody2D = sensor.get_nearest_enemy()
		if t:
			return [t]
		return []
		
	return []


func _process(_delta: float) -> void:
	_tick_sustained_energy_drains(_delta)
	# 仅用于平滑更新 current_cooldown 供 UI 倒计时显示；
	# 冷却到期的逻辑判断由 SceneTreeTimer 事件驱动（见 _apply_cooldown）。
	var now_msec: int = Time.get_ticks_msec()
	for ability in _cooldown_end_msec.keys():
		if not is_instance_valid(ability):
			continue
		var remaining: float = maxf(0.0, (_cooldown_end_msec[ability] - now_msec) / 1000.0)
		cooldowns[ability] = remaining
		ability.current_cooldown = remaining
	if basic_attack and is_instance_valid(basic_attack):
		var basic_lock_remaining: float = _get_basic_attack_lock_remaining()
		cooldowns[basic_attack] = basic_lock_remaining
		basic_attack.current_cooldown = basic_lock_remaining
	if not _needs_cooldown_display_process():
		set_process(false)


## 是否存在需要每帧刷新的冷却显示（技能 CD 或普攻锁）。
func _needs_cooldown_display_process() -> bool:
	if not _sustained_drain_accum_sec.is_empty():
		return true
	if _get_basic_attack_lock_remaining() > 0.0:
		return true
	for ability in _cooldown_end_msec.keys():
		if not is_instance_valid(ability):
			continue
		var end_msec: int = int(_cooldown_end_msec[ability])
		if Time.get_ticks_msec() < end_msec:
			return true
	return false


func trigger_ability_by_idx(idx: int) -> void:
	if idx < 0 or idx >= abilities.size():
		push_warning("[AbilityController] Ability index %d out of range!" % idx)
		return

	var ability = abilities[idx]
	trigger_ability(ability)


## 通过槽位触发技能
func trigger_ability_by_slot(slot: Slot) -> void:
	var ability = get_ability_by_slot(slot)
	if ability:
		trigger_ability(ability)


## 预填 [param context.targets] 时仍须满足技能施法距离（[AbilityStats.ability_range] / [AbilityRange]），否则敌人会在追击途中反复空放技能。
func _validate_prefilled_targets_for_cast(ability: Ability, context: AbilityContext) -> bool:
	var searcher := ability.get_target_searcher()
	if searcher == null or not searcher.requires_target or not context.has_targets():
		return true
	return searcher.are_prefilled_targets_in_cast_range(context)


## 敌人 AI：按槽位顺序尝试释放首个冷却就绪的技能（每调用最多触发一个）；仅对 [Enemy] 生效。
func try_trigger_auto_skills(preferred_targets: Array[Node] = []) -> void:
	if entity == null or not is_instance_valid(entity):
		return
	if not entity is Enemy:
		return
	if entity.get("is_dead") != null and entity.is_dead:
		return
	for ab in [slot_1, slot_2, slot_3, slot_4]:
		if ab == null:
			continue
		if cooldowns.get(ab, 0.0) > 0.0:
			continue
		if ab.is_casting:
			continue
		if _is_passive_ability(ab):
			continue
		if ab.stats:
			if get_skill_level(ab.stats.skill_id) <= 0:
				continue
			if ab.stats.is_sustained_skill_type():
				continue
		var ctx := AbilityContext.new(entity, ab)
		if not preferred_targets.is_empty():
			ctx.targets.assign(preferred_targets)
		# 预填目标超距时 trigger_ability 对敌人静默 return；若此处仍无条件 return 会饿死后续槽位（如自 buff / 远程）。
		if not _validate_prefilled_targets_for_cast(ab, ctx):
			continue
		trigger_ability(ab, ctx)
		return


func trigger_ability(ability: Ability, injected_context: AbilityContext = null) -> void:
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
	if not entity or not ability:
		return true

	if not entity.has_method("get_component"):
		return true

	var energy_comp = entity.get_component(EnergyComponentScript)
	if not energy_comp:
		return true

	# 右键普攻保持与旧版本一致：不走能量扣除，避免影响基础移动/攻击手感。
	if ability == basic_attack:
		energy_comp.set_reference_cost(0.0)
		return true

	var energy_cost: float = 0.0
	if ability.stats:
		energy_cost = float(ability.stats.energy_cost)

	energy_comp.set_reference_cost(energy_cost)
	return energy_comp.try_consume(energy_cost)


## 技能结束回调：设置冷却时间
func _on_ability_finished(ability: Ability) -> void:
	# is_casting 已在 ability.finish() 中清除
	if _active_ability == ability:
		_active_ability = null
	_apply_cooldown(ability)


## 应用冷却时间，并注册 SceneTreeTimer 到期事件。
func _apply_cooldown(ability: Ability) -> void:
	if not ability:
		return

	# 普攻不走额外技能冷却：节奏完全由前摇/生效/后摇三阶段计时器控制。
	if _is_basic_attack_ability(ability):
		cooldowns[ability] = 0.0
		ability.current_cooldown = 0.0
		_cooldown_end_msec.erase(ability)
		return

	# 主动/被动技能：使用 AbilityStats.cooldown
	# 约定：cooldown = -1 表示该技能不受冷却影响（无冷却）。
	var cd: float = 1.0
	if ability.stats:
		cd = ability.stats.cooldown
	else:
		push_error("[%s] Ability %s has no AbilityStats resource!" % [entity.name, ability.name])

	if cd < 0.0:
		cooldowns[ability] = 0.0
		ability.current_cooldown = 0.0
		_cooldown_end_msec.erase(ability)
		return

	cooldowns[ability] = cd
	ability.current_cooldown = cd
	_cooldown_end_msec[ability] = Time.get_ticks_msec() + int(cd * 1000.0)
	# 进入冷却后必须刷新 process：否则若上一帧已 set_process(false)，本帧内又未再跑 _process，
	# SpellButton 等 UI 只依赖 ability.current_cooldown 时仍可能长时间不更新径向遮罩。
	set_process(true)

	# 事件驱动到期：SceneTreeTimer 精确触发，确保 cooldowns 在到期时归零。
	get_tree().create_timer(cd, false).timeout.connect(
		_on_cooldown_expired.bind(ability), CONNECT_ONE_SHOT
	)


func _on_cooldown_expired(ability: Ability) -> void:
	if not is_instance_valid(ability):
		return
	cooldowns[ability] = 0.0
	ability.current_cooldown = 0.0
	_cooldown_end_msec.erase(ability)
	if not _needs_cooldown_display_process():
		set_process(false)


func is_in_locked_cast_phase() -> bool:
	return _active_ability != null and _active_ability.is_casting and _active_ability.is_in_windup_or_active()


func can_move_now() -> bool:
	if _active_ability == null or not _active_ability.is_casting:
		return true
	if _active_ability.is_in_windup_or_active():
		return false
	if _active_ability.is_in_recovery():
		return _active_ability.can_move_during_recovery()
	return true


func try_interrupt_recovery_for_move() -> bool:
	if _active_ability == null or not _active_ability.is_casting:
		return true

	# 普攻规则：生效期与前摇不允许通过移动中断；后摇仅在配置允许移动时放行，
	# 且不打断当前普攻计时，避免通过移动重置攻速节奏。
	if _is_basic_attack_ability(_active_ability):
		if _active_ability.get_current_phase() == Ability.CastPhase.ACTIVE:
			return false
		# 不打断普攻计时，避免移动导致普攻重置；仅在后摇允许移动时放行。
		if _active_ability.is_in_windup_or_active():
			return false
		return _active_ability.can_move_during_recovery()

	# 非普攻沿用原有规则：前摇/生效期锁定；后摇可移动时才能打断。
	if _active_ability.is_in_windup_or_active():
		return false
	if _active_ability.is_in_recovery():
		if not _active_ability.can_move_during_recovery():
			return false
		_active_ability.interrupt(true)
	return true


func on_owner_died() -> void:
	_stop_all_sustained_skills_on_death()
	for ability in [basic_attack, slot_1, slot_2, slot_3, slot_4]:
		if ability:
			ability.unregister_embedded_passives()
	for ability in _get_all_abilities():
		if ability and ability.is_casting:
			ability.interrupt(true)
	_active_ability = null
	_basic_attack_lock_end_msec = 0
	if not _needs_cooldown_display_process():
		set_process(false)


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
	if debounce:
		var now: int = Time.get_ticks_msec()
		match reason:
			CastFailReason.TARGET_OUT_OF_RANGE:
				if now - _last_out_of_range_warning_time < _warning_debounce_ms:
					return
				_last_out_of_range_warning_time = now
			CastFailReason.SKILL_NOT_ACTIVATED:
				if now - _last_not_activated_warning_time < _warning_debounce_ms:
					return
				_last_not_activated_warning_time = now
	cast_failed.emit(reason, ability, hint)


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
	if ability == null or ability.stats == null:
		return false
	return (
		_resolve_skill_type(ability.stats, _get_skill_repository(), ability.stats.skill_id)
		== &"sustained_skill"
	)


func _try_sustained_open_energy(ability: Ability) -> bool:
	if entity == null or ability.stats == null:
		return true
	var energy_comp = entity.get_component(EnergyComponentScript)
	if energy_comp == null:
		return true
	var min_need: float = 0.0
	if ability.stats.sustained_energy_drain_per_second > 0.0:
		min_need = float(ability.stats.sustained_energy_drain_per_second)
	if min_need > 0.0 and energy_comp.get_current_energy() < min_need:
		return false
	var upfront: float = maxf(0.0, float(ability.stats.energy_cost))
	if upfront > 0.0:
		energy_comp.set_reference_cost(upfront)
		return energy_comp.try_consume(upfront)
	return true


func _try_consume_sustained_energy(amount: float) -> bool:
	if entity == null:
		return true
	var energy_comp = entity.get_component(EnergyComponentScript)
	if energy_comp == null:
		return true
	var cost: float = maxf(0.0, amount)
	if cost <= 0.0:
		return true
	energy_comp.set_reference_cost(cost)
	return energy_comp.try_consume(cost)


func _stop_sustained_skill_due_to_energy(ability: Ability) -> void:
	var st: Node = ability.find_sustained_toggle_component()
	if st == null or entity == null:
		return
	st.turn_off(entity)
	ability.sustained_state_changed.emit(false)
	_sustained_drain_accum_sec.erase(ability)
	_apply_cooldown(ability)


func _tick_sustained_energy_drains(delta: float) -> void:
	if delta <= 0.0:
		return
	if _sustained_drain_accum_sec.is_empty():
		return
	var keys: Array = _sustained_drain_accum_sec.keys()
	for ability_any in keys:
		var ability: Ability = ability_any as Ability
		if ability == null or not is_instance_valid(ability):
			_sustained_drain_accum_sec.erase(ability_any)
			continue
		if ability.stats == null:
			continue
		var dps: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_second))
		if dps <= 0.0:
			_sustained_drain_accum_sec.erase(ability)
			continue
		var st: Node = ability.find_sustained_toggle_component()
		if st == null or not st.is_active(entity):
			_sustained_drain_accum_sec.erase(ability)
			continue
		var acc: float = float(_sustained_drain_accum_sec.get(ability, 0.0)) + delta
		while acc >= 1.0:
			acc -= 1.0
			if not _try_consume_sustained_energy(dps):
				_stop_sustained_skill_due_to_energy(ability)
				acc = 0.0
				break
		if is_instance_valid(ability) and _sustained_drain_accum_sec.has(ability):
			_sustained_drain_accum_sec[ability] = acc


func _drain_sustained_skills_on_basic_attack_active() -> void:
	if entity == null:
		return
	for slot_ab in [slot_1, slot_2, slot_3, slot_4]:
		if slot_ab == null or not is_instance_valid(slot_ab):
			continue
		if not _is_sustained_skill(slot_ab) or slot_ab.stats == null:
			continue
		var per_hit: float = maxf(0.0, float(slot_ab.stats.sustained_energy_drain_per_basic_attack))
		if per_hit <= 0.0:
			continue
		var st: Node = slot_ab.find_sustained_toggle_component()
		if st == null or not st.is_active(entity):
			continue
		if not _try_consume_sustained_energy(per_hit):
			_stop_sustained_skill_due_to_energy(slot_ab)


func _stop_all_sustained_skills_on_death() -> void:
	if entity == null:
		_sustained_drain_accum_sec.clear()
		return
	for slot_ab in [slot_1, slot_2, slot_3, slot_4]:
		if slot_ab == null or not is_instance_valid(slot_ab):
			continue
		if not _is_sustained_skill(slot_ab):
			continue
		var st: Node = slot_ab.find_sustained_toggle_component()
		if st and st.is_active(entity):
			st.turn_off(entity)
			slot_ab.sustained_state_changed.emit(false)
		_sustained_drain_accum_sec.erase(slot_ab)


func _try_handle_sustained_skill_trigger(ability: Ability, injected_context: AbilityContext) -> bool:
	if not _is_sustained_skill(ability):
		return false
	var st: Node = ability.find_sustained_toggle_component()
	if st == null:
		push_warning("[AbilityController] sustained_skill 缺少 AbilitySustainedToggle: %s" % ability.name)
		return false
	if st.is_active(entity):
		st.turn_off(entity)
		ability.sustained_state_changed.emit(false)
		_sustained_drain_accum_sec.erase(ability)
		_apply_cooldown(ability)
		if not _needs_cooldown_display_process():
			set_process(false)
		else:
			set_process(true)
		return true
	if cooldowns.get(ability, 0.0) > 0.0:
		_emit_cast_failed(CastFailReason.COOLDOWN, ability, 0, false)
		return true
	if ability.is_casting:
		return true
	if _active_ability and _active_ability != ability and _active_ability.is_casting:
		var active_is_basic_attack: bool = _is_basic_attack_ability(_active_ability)
		if active_is_basic_attack:
			_active_ability.interrupt(true)
		else:
			if _active_ability.is_in_windup_or_active():
				return true
			if _active_ability.is_in_recovery():
				_active_ability.interrupt(true)
	if injected_context == null and _pending_approach_ability != null and _pending_approach_ability != ability:
		_cancel_pending_approach_cast()
	if injected_context == null and _try_start_approach_ground_cast(ability):
		return true
	if injected_context != null:
		injected_context.caster = entity
		injected_context.ability = ability
		if not _validate_prefilled_targets_for_cast(ability, injected_context):
			if entity is Enemy:
				return true
			_emit_cast_failed(CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
			return true
	else:
		var ctx := AbilityContext.new(entity, ability)
		var searcher := ability.get_target_searcher()
		if searcher and searcher.requires_target:
			if searcher.has_target_out_of_range(ctx):
				_emit_cast_failed(CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
				return true
			var found: Array = searcher.search_targets(ctx)
			if found.is_empty():
				_emit_cast_failed(CastFailReason.NO_TARGET, ability, searcher.target_type, false)
				return true
			ctx.targets.assign(found)
	if not _try_sustained_open_energy(ability):
		_emit_cast_failed(CastFailReason.ENERGY_NOT_ENOUGH, ability, 0, false)
		return true
	st.turn_on(entity)
	ability.sustained_state_changed.emit(true)
	if ability.stats.sustained_energy_drain_per_second > 0.0:
		_sustained_drain_accum_sec[ability] = 0.0
	else:
		_sustained_drain_accum_sec.erase(ability)
	set_process(true)
	return true


func _bind_basic_attack_phase_signal() -> void:
	if basic_attack == null:
		return
	if not basic_attack.cast_phase_changed.is_connected(_on_basic_attack_cast_phase_changed):
		basic_attack.cast_phase_changed.connect(_on_basic_attack_cast_phase_changed)


func _on_basic_attack_cast_phase_changed(new_phase: Ability.CastPhase, _old_phase: Ability.CastPhase) -> void:
	if new_phase != Ability.CastPhase.ACTIVE:
		return
	_drain_sustained_skills_on_basic_attack_active()
	var lock_duration: float = _get_basic_attack_lock_duration()
	if lock_duration <= 0.0:
		return
	var now_msec: int = Time.get_ticks_msec()
	_basic_attack_lock_end_msec = maxi(_basic_attack_lock_end_msec, now_msec + int(lock_duration * 1000.0))
	set_process(true)


func _get_basic_attack_lock_duration() -> float:
	if basic_attack == null or basic_attack.stats == null:
		return 0.0
	var recovery: float = basic_attack.stats.get_clamped_recovery_duration()
	if basic_attack.stats.is_basic_attack_skill() and entity and entity.has_method("get_stat"):
		var attack_speed: float = maxf(0.01, float(entity.get_stat(StatType.Type.ATTACK_SPEED)))
		recovery /= attack_speed
	return maxf(0.0, recovery)


func _get_basic_attack_lock_remaining() -> float:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec >= _basic_attack_lock_end_msec:
		return 0.0
	return float(_basic_attack_lock_end_msec - now_msec) / 1000.0


func _get_caster_physics_position() -> Vector2:
	if entity == null:
		return Vector2.ZERO
	if entity is Entity:
		return (entity as Entity).get_physics_position()
	return (entity as Node2D).global_position


func _bind_command_receiver_for_approach() -> void:
	if entity == null or not entity.is_in_group("character"):
		return
	var cr: CommandReceiverComponent = entity.get_component(CommandReceiverComponent)
	if cr == null:
		return
	if _approach_command_hooks_bound:
		return
	cr.command_completed.connect(_on_approach_command_completed)
	cr.command_changed.connect(_on_approach_command_changed)
	_approach_command_hooks_bound = true


func _disconnect_approach_command_hooks() -> void:
	if entity == null or not _approach_command_hooks_bound:
		_approach_command_hooks_bound = false
		return
	var cr: CommandReceiverComponent = entity.get_component(CommandReceiverComponent)
	if cr:
		if cr.command_completed.is_connected(_on_approach_command_completed):
			cr.command_completed.disconnect(_on_approach_command_completed)
		if cr.command_changed.is_connected(_on_approach_command_changed):
			cr.command_changed.disconnect(_on_approach_command_changed)
	_approach_command_hooks_bound = false


func _cancel_pending_approach_cast() -> void:
	if _pending_approach_ability == null:
		return
	var stand: Vector2 = _pending_stand_point
	_pending_approach_ability = null
	_pending_aim_point = Vector2.ZERO
	_pending_stand_point = Vector2.ZERO
	if entity == null or not is_instance_valid(entity):
		return
	var cr: CommandReceiverComponent = entity.get_component(CommandReceiverComponent) as CommandReceiverComponent
	if cr == null or cr.current_command == null:
		return
	var cmd: PlayerCommand = cr.current_command
	if cmd.type != PlayerCommand.Type.MOVE_TO_POS:
		return
	if cmd.target_position.distance_to(stand) <= _APPROACH_MOVE_MATCH_EPS_PX:
		cr.clear_command()


func _try_start_approach_ground_cast(ability: Ability) -> bool:
	if entity == null or not entity.is_in_group("character"):
		return false
	if AbilityApproachGroundCast.find_on(ability) == null:
		return false
	var cr: CommandReceiverComponent = entity.get_component(CommandReceiverComponent)
	if cr == null:
		return false
	var P: Vector2 = AbilityApproachGroundCast.get_cursor_aim_world(entity)
	var R: float = AbilityApproachGroundCast.get_cast_range_for(ability, entity)
	var C: Vector2 = _get_caster_physics_position()
	if R >= 999000.0:
		return false
	if C.distance_to(P) <= R + 0.5:
		return false
	var dir: Vector2 = P - C
	if dir.length_squared() < 0.0001:
		return false
	var C_star: Vector2 = P - dir.normalized() * R
	var pf: PathfindingComponent = entity.get_component(PathfindingComponent) as PathfindingComponent
	if pf:
		C_star = pf.snap_target_to_navigation_map(C_star)
	_pending_approach_ability = ability
	_pending_aim_point = P
	_pending_stand_point = C_star
	cr.current_command = PlayerCommand.move_to(C_star)
	return true


func _on_approach_command_changed(new_cmd: PlayerCommand) -> void:
	if _pending_approach_ability == null:
		return
	# clear_command 会先置空再发 command_completed，null 不在此取消 pending
	if new_cmd == null:
		return
	if new_cmd.type != PlayerCommand.Type.MOVE_TO_POS:
		_cancel_pending_approach_cast()
		return
	if new_cmd.target_position.distance_to(_pending_stand_point) > _APPROACH_MOVE_MATCH_EPS_PX:
		_cancel_pending_approach_cast()


func _on_approach_command_completed(old_cmd: PlayerCommand) -> void:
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
