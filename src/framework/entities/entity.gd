## 实体基类 (Entity Base)
##
## 游戏中所有活动对象（英雄、怪物、NPC）的父类。
## [br]处理核心数据、状态管理及通用生命周期。
## [br][br]
## [b]核心职责：[/b]
## [br]• 管理生命值、死亡、复活
## [br]• 处理物理移动和碰撞
## [br]• 自动创建必要组件（Health、Mover、Stat、Buff）
## [br]• 转发组件信号供 Visual 层使用
## [br][br]
## [b]组件访问：[/b]
## [br]使用 [method get_component] 获取组件：
## [codeblock]
## var health = entity.get_component(HealthComponent)
## var mover = entity.get_component(MoverComponent)
## [/codeblock]
## [br]
## [b]信号列表：[/b]
## [br]• [signal health_changed] - 生命值变化
## [br]• [signal damaged] - 受到伤害
## [br]• [signal died] - 死亡
## [br]• [signal attack_landed] - 攻击命中（消耗型Buff用）
## [br]• [signal animation_requested] - 动画请求
## [br]• [signal fsm_state_changed] - 状态机变化
## [br]成长数值表解析与按级应用见 `entity_progression_resolver.gd` / `entity_progression_applier.gd`；
## [br]死亡剥除碰撞见 `entity_collision_lifecycle.gd`；受击结算、击杀经验、尸体淡出见 `entity_damage_applier` / `entity_kill_reward` / `entity_corpse_cleanup`；
## [br]击退每帧叠加与衰减见 `entity_knockback_motion.gd`。
## @tutorial(实体系统架构): res://学习报告/架构设计/实体系统架构.md
class_name Entity
extends CharacterBody2D

# ========== 常量 ==========

## 默认传感器半径（会被 AbilityController 同步覆盖）
const DEFAULT_SENSOR_RADIUS: float = 100.0
## 表现层用速度判断「是否在移动」（脚步、待机动画等），与逻辑层移动阈值一致即可。
const VISUAL_MOVE_SPEED_THRESHOLD: float = 10.0
const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const StaminaComponentScript = preload("res://src/framework/components/stamina_component.gd")
const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")
const _EntityProgressionRuntimeScript = preload("res://src/framework/entities/entity_progression_runtime.gd")
const _EntityLifecycleRuntimeScript = preload("res://src/framework/entities/entity_lifecycle_runtime.gd")
const _EntityComponentRuntimeScript = preload("res://src/framework/entities/entity_component_runtime.gd")
const _EntityMotionRuntimeScript = preload("res://src/framework/entities/entity_motion_runtime.gd")
const _CombatEntityRegistryScript = preload("res://src/core/combat/combat_entity_registry.gd")
const _CombatArbiterScript = preload("res://src/core/combat/combat_arbiter.gd")
const _CombatCommandExecutorScript = preload("res://src/core/combat/combat_command_executor.gd")
const _CombatActorStateMachineScript = preload("res://src/core/combat/combat_actor_state_machine.gd")
const _CombatBlackboardScript = preload("res://src/core/combat/combat_blackboard.gd")

## 默认击退阻力（决定推力衰减速度）
const DEFAULT_KNOCKBACK_DRAG: float = 12.0
## 与 [EntityKnockbackMotion.ZERO_LENGTH_THRESHOLD] 一致（击退是否仍生效、撞墙刹停判定）
const KNOCKBACK_VELOCITY_ZERO_THRESHOLD: float = 1.0

## 尸体清理延迟时间（秒）
const CORPSE_CLEANUP_DELAY: float = 3.0

## 尸体淡出持续时间（秒）
const CORPSE_FADE_DURATION: float = 1.0
## 经验溢出策略：false=升级后经验清零（当前项目规则）
const CARRY_OVERFLOW_EXP: bool = false

# ========== 导出属性 ==========

## 实体数值配置资源
@export var stats: EntityStats

## 死亡后是否自动删除（怪物为 true，英雄通常为 false）
@export var should_cleanup_on_death: bool = true

# ========== 状态变量 ==========

var is_dead: bool = false
var is_acting: bool = false
var facing_direction: Vector2 = Vector2.RIGHT ## 逻辑上的朝向
var _component_cache: Dictionary = {}
## [method get_component] 未命中缓存时，先一次性展平子树再线性扫描，避免反复递归 [NodeUtils.get_child_of_type]。
var _flat_descendants: Array[Node] = []
var _descendants_flat_valid: bool = false

## 受击推力速度
var knockback_velocity: Vector2 = Vector2.ZERO

## 击退阻力系数
var knockback_drag: float = DEFAULT_KNOCKBACK_DRAG
var _last_damage_source: Node = null
var _last_damage_skill_id: StringName = &""
## 最近一次结算伤害在 [DamageData] 上的击退/受击方向（归一化），无有效方向时为 [Vector2.ZERO]。
var _last_damage_hit_direction: Vector2 = Vector2.ZERO

## 僵直计时器
var stun_timer: float = 0.0
## 短窗去重：同源同技能同数额在若干物理帧内重复 [method apply_damage]（多为 Area2D / 信号重复投递或 hitbox 关开二次重叠）。
var _damage_dedup_active: bool = false
var _damage_dedup_phys_frame: int = 0
var _damage_dedup_key: int = 0
## 默认同帧/邻帧双投递；玩家对怪仍用此短窗，避免吞合法高频普攻。
const DAMAGE_DEDUP_PHYS_FRAME_SPAN_DEFAULT: int = 3
## 怪→玩家：同刀二次命中可相隔约 46 物理帧（中间夹 hitbox_toggle false）；窗略大于该值以吞重复，过大会误吞冷却较短的多段同额伤害。
const DAMAGE_DEDUP_PHYS_FRAME_SPAN_ENEMY_VS_PLAYER: int = 60
var current_level: int = 1
var max_level: int = 1
var current_exp: int = 0
var required_exp: int = 0
var _motion_frozen: bool = false
var _combat_state_machine: CombatActorStateMachine = null
var _combat_blackboard: CombatBlackboard = null

## 通用组件获取方法
func get_component(component_type) -> Node:
	if _component_cache.has(component_type):
		var cached: Node = _component_cache[component_type] as Node
		if is_instance_valid(cached):
			return cached
		_component_cache.erase(component_type)
	if not _descendants_flat_valid:
		_rebuild_component_descendant_flat()
	for n: Node in _flat_descendants:
		if is_instance_of(n, component_type):
			_component_cache[component_type] = n
			return n
	return null


func _rebuild_component_descendant_flat() -> void:
	_flat_descendants.clear()
	_append_descendants_for_component_scan(self, _flat_descendants)
	_descendants_flat_valid = true


func _append_descendants_for_component_scan(n: Node, out: Array[Node]) -> void:
	for c: Node in n.get_children():
		out.append(c)
		_append_descendants_for_component_scan(c, out)


## 获取 PhysicsCollision 的全局位置（用于距离计算）
## [br]优先使用根下名为 PhysicsCollision 的 CollisionShape2D（脚底碰撞），避免取到其他 CollisionShape2D（如交互盒）
## [br]若不存在则退回 get_component(CollisionShape2D)，再否则返回 Entity 的 global_position
func get_physics_position() -> Vector2:
	var physics_collision: Node = get_node_or_null("PhysicsCollision")
	if physics_collision and physics_collision is CollisionShape2D:
		return physics_collision.global_position
	physics_collision = get_component(CollisionShape2D)
	if physics_collision and physics_collision is CollisionShape2D:
		return physics_collision.global_position
	return global_position


func get_last_damage_hit_direction() -> Vector2:
	return _last_damage_hit_direction


## 获取属性值（通过 StatContainer）
## @param stat_type: 属性类型（使用 StatType 枚举值）
## @return: 计算后的最终属性值（包含所有修饰器）
func get_stat(stat_type: int) -> float:
	var stat_container = get_component(StatContainer)
	if stat_container:
		return stat_container.get_stat(stat_type)
	# 回退方案：直接读取 stats 资源
	if stats:
		match stat_type:
			StatType.Type.MAX_HEALTH:
				return stats.max_health if "max_health" in stats else 0.0
			StatType.Type.MAX_ENERGY:
				return stats.energy_max if "energy_max" in stats else 0.0
			StatType.Type.CURRENT_ENERGY:
				return stats.energy_current if "energy_current" in stats else 0.0
			StatType.Type.MOVE_SPEED:
				return stats.speed if "speed" in stats else 0.0
			StatType.Type.ATTACK_POWER:
				return stats.attack_power if "attack_power" in stats else 10.0
			StatType.Type.ATTACK_SPEED:
				return stats.attack_speed if "attack_speed" in stats else 1.0
			StatType.Type.DEFENSE:
				return stats.defense if "defense" in stats else 0.0
			StatType.Type.CRIT_RATE:
				return stats.crit_rate if "crit_rate" in stats else 0.0
			StatType.Type.CRIT_DAMAGE:
				return stats.crit_damage if "crit_damage" in stats else 1.5
			StatType.Type.ENERGY_REGEN:
				return stats.energy_regen_per_second if "energy_regen_per_second" in stats else 0.0
			StatType.Type.HEALTH_REGEN:
				return stats.health_regen_per_second if "health_regen_per_second" in stats else 0.0
			StatType.Type.ATTACK_RANGE_POINTS:
				return float(stats.attack_range_points) if "attack_range_points" in stats else 0.0
			StatType.Type.MAGAZINE_MAX:
				return float(stats.magazine_max) if "magazine_max" in stats else 0.0
			StatType.Type.RESERVE_AMMO_MAX:
				return float(stats.reserve_ammo_max) if "reserve_ammo_max" in stats else 0.0
			StatType.Type.RELOAD_TIME_SECONDS:
				return float(stats.reload_time_seconds) if "reload_time_seconds" in stats else 0.0
			StatType.Type.JAM_CHANCE:
				return float(stats.jam_chance) if "jam_chance" in stats else 0.0
			StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS:
				if "jam_auto_reload_delay_seconds" in stats:
					return float(stats.jam_auto_reload_delay_seconds)
				return 0.0
	return 0.0


## 供表现层判断是否在移动（脚步等），避免实体再开 `_process` 仅维护 `is_moving`。
func is_moving_for_visual() -> bool:
	if is_dead:
		return false
	return velocity.length() > VISUAL_MOVE_SPEED_THRESHOLD


func set_motion_frozen(enabled: bool) -> void:
	if _motion_frozen == enabled:
		return
	_motion_frozen = enabled
	if not enabled:
		return
	velocity = Vector2.ZERO
	var mover: MoverComponent = get_component(MoverComponent) as MoverComponent
	if mover != null:
		mover.stop()


func is_motion_frozen() -> bool:
	return _motion_frozen


## 向后兼容存取器。写入会**直接**改 [HealthComponent]，跳过 [method apply_damage] 的受击语义（护盾、击退、[signal damaged] 等）。
## 战斗结算请用 [method apply_damage]；治疗请优先 [method HealthComponent.heal] 或等价 API。
var current_health: float:
	get:
		var comp = get_component(HealthComponent)
		return comp.current_health if comp else 0.0
	set(value):
		var comp = get_component(HealthComponent)
		if comp:
			comp.current_health = value

signal health_changed(current_health: float, max_health: float)
signal shield_changed(current_shield: float, max_shield: float)
signal energy_changed(current_energy: float, max_energy: float)
@warning_ignore("unused_signal")
signal damaged(amount: float, damage_data: DamageData) # 由 EntityDamageApplier 等外部 emit，非本脚本内转发
@warning_ignore("unused_signal")
signal died(entity: Node)
signal animation_requested(anim_name: String, is_high_priority: bool) # 旧的动画请求，建议逐渐弃用
signal fsm_state_changed(new_state: String, old_state: String) # 转发 FSM 信号，供 Visual 层使用
@warning_ignore("unused_signal")
signal visual_event(event_name: String) # 由 EntityVisual 等外部 emit
@warning_ignore("unused_signal")
signal attack_landed(target: Node) # 由 Hitbox 等外部 emit


func _static_analysis_anchor() -> void:
	var _lifecycle_refs: Array[Variant] = [
		_last_damage_source,
		_last_damage_skill_id,
		died,
		_motion_frozen,
	]

func _ready() -> void:
	# MOBA 2D 设置：启用 Top-Down 模式（不考虑重力）
	motion_mode = MOTION_MODE_FLOATING
	wall_min_slide_angle = deg_to_rad(0)
	# 实体层采用父节点 YSort 统一排序，实体自身保持统一基础层级。
	z_index = 0
	# 显式禁用实体的鼠标拾取，确保子节点 InteractableComponent 能接收到信号
	input_pickable = false
	if not child_entered_tree.is_connected(_on_component_tree_changed):
		child_entered_tree.connect(_on_component_tree_changed)
	if not child_exiting_tree.is_connected(_on_component_tree_changed):
		child_exiting_tree.connect(_on_component_tree_changed)
	if not tree_exiting.is_connected(_on_entity_tree_exiting):
		tree_exiting.connect(_on_entity_tree_exiting)
	if is_in_group("character"):
		if not CombatEventBus.entity_selected.is_connected(_on_global_entity_selected):
			CombatEventBus.entity_selected.connect(_on_global_entity_selected)
		if not CombatEventBus.entity_deselected.is_connected(_on_global_entity_deselected):
			CombatEventBus.entity_deselected.connect(_on_global_entity_deselected)
	_CombatEntityRegistryScript.register_entity(self)
	_ensure_combat_state_machine()
	_ensure_combat_blackboard()
	
	_EntityComponentRuntimeScript.setup_components(self)
	
	# 自动化配置：同步所有碰撞形状，减少手动维护开销
	_EntityComponentRuntimeScript.sync_collision_shapes(self)
	
	_setup_collision_identity()
	
	# 如果找到了 AbilityController，通知它同步一次范围（在 _setup_collision_identity 之后，确保传感器的 collision_mask 已设置）
	var ac = get_component(AbilityController)
	if ac and ac.has_method("_sync_sensor_range"):
		ac._sync_sensor_range()

	var hp_comp = get_component(HealthComponent)
	if stats and hp_comp:
		hp_comp.initialize(stats.max_health)
	var shield_comp = get_component(ShieldComponentScript)
	if shield_comp:
		shield_comp.initialize_from_stats(stats)
	var energy_comp = get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.initialize_from_stats(stats)
	var stamina_comp = get_component(StaminaComponentScript)
	if stamina_comp:
		stamina_comp.initialize_from_stats(stats)
	var spawn_level_override: int = -1
	if has_meta("spawn_level_override"):
		spawn_level_override = int(get_meta("spawn_level_override"))
		remove_meta("spawn_level_override")
	_initialize_progression(spawn_level_override)
	if is_in_group("character"):
		CombatEventBus.emit_character_ready(self)


func _on_entity_tree_exiting() -> void:
	if is_in_group("character"):
		if CombatEventBus.entity_selected.is_connected(_on_global_entity_selected):
			CombatEventBus.entity_selected.disconnect(_on_global_entity_selected)
		if CombatEventBus.entity_deselected.is_connected(_on_global_entity_deselected):
			CombatEventBus.entity_deselected.disconnect(_on_global_entity_deselected)
	_CombatEntityRegistryScript.unregister_entity(self)
	_combat_state_machine = null
	_combat_blackboard = null


func handle_combat_intent(intent: CombatIntent) -> void:
	if intent == null:
		return
	if intent.actor_id != get_instance_id():
		return
	var result: Dictionary = _CombatArbiterScript.arbitrate(self, intent)
	if not bool(result.get("ok", false)):
		var reject_reason: int = int(result.get("reason", CombatRejectReason.Type.INVALID_INTENT))
		if _combat_blackboard != null:
			_combat_blackboard.set_last_reject_reason(reject_reason, CombatBlackboard.Writer.ARBITER)
		CombatEventBus.emit_combat_intent_rejected(
			get_instance_id(),
			reject_reason,
			intent.kind,
			intent.source
		)
		return
	var command: CombatCommand = result.get("command") as CombatCommand
	if _combat_state_machine != null:
		_combat_state_machine.apply_command(intent, command)
	_CombatCommandExecutorScript.execute(self, command)


func _ensure_combat_state_machine() -> void:
	var existing: Node = get_node_or_null("CombatActorStateMachine")
	if existing is CombatActorStateMachine:
		_combat_state_machine = existing as CombatActorStateMachine
	else:
		_combat_state_machine = _CombatActorStateMachineScript.new()
		_combat_state_machine.name = "CombatActorStateMachine"
		add_child(_combat_state_machine)
	_combat_state_machine.bind_entity(self)


func _ensure_combat_blackboard() -> void:
	if _combat_blackboard != null:
		return
	_combat_blackboard = _CombatBlackboardScript.new()
	_combat_blackboard.actor_id = get_instance_id()


func get_combat_blackboard() -> CombatBlackboard:
	return _combat_blackboard


func get_combat_actor_state() -> CombatActorState:
	if _combat_state_machine == null:
		return null
	return _combat_state_machine.get_state()


func _on_global_entity_selected(selected: Node) -> void:
	if _combat_blackboard == null:
		return
	if selected == null:
		_combat_blackboard.set_selected_target_id(0, CombatBlackboard.Writer.INPUT)
		return
	_combat_blackboard.set_selected_target_id(selected.get_instance_id(), CombatBlackboard.Writer.INPUT)


func _on_global_entity_deselected() -> void:
	if _combat_blackboard == null:
		return
	_combat_blackboard.set_selected_target_id(0, CombatBlackboard.Writer.INPUT)

## 定义实体的物理身份标识
func _setup_collision_identity() -> void:
	# 基类空实现，由 Character/Enemy 子类覆盖
	pass

## 动态创建一个传感器组件 (用于 AI 感知)
func create_sensor() -> SensorComponent:
	return _EntityComponentRuntimeScript.create_sensor(self)

func _setup_stat_container() -> void:
	_EntityComponentRuntimeScript.setup_stat_container(self)


func _setup_health_component() -> void:
	_EntityComponentRuntimeScript.setup_health_component(self)

func _setup_mover_component() -> void:
	_EntityComponentRuntimeScript.setup_mover_component(self)

func _setup_fsm() -> void:
	_EntityComponentRuntimeScript.setup_fsm(self)

func _setup_combat_components() -> void:
	_EntityComponentRuntimeScript.setup_combat_components(self)


func _setup_buff_component() -> void:
	_EntityComponentRuntimeScript.setup_buff_component(self)


func _setup_shield_component() -> void:
	_EntityComponentRuntimeScript.setup_shield_component(self)


func _setup_energy_component() -> void:
	_EntityComponentRuntimeScript.setup_energy_component(self)


func _forward_health_changed(health_current: float, health_max: float) -> void:
	health_changed.emit(health_current, health_max)


func _forward_fsm_state_changed(new_state_name: String, old_state_name: String) -> void:
	fsm_state_changed.emit(new_state_name, old_state_name)


func _forward_shield_changed(current_shield: float, max_shield: float) -> void:
	shield_changed.emit(current_shield, max_shield)


func _on_sprint_stamina_component_depleted() -> void:
	var ac: AbilityController = get_component(AbilityControllerScript) as AbilityController
	if ac == null or ac.slot_interaction == null:
		return
	var ab: Ability = ac.slot_interaction
	if ab == null or ab.stats == null or ab.stats.sustained_stamina_drain_per_second <= 0.0:
		return
	var toggle: Node = ab.find_sustained_toggle_component()
	if toggle == null or not toggle.is_active(self):
		return
	AbilitySustainedRuntime.stop_sustained_skill_due_to_energy(ac, ab)
	# 与 [BattleHUD._on_cast_failed] 对齐：局内体力耗尽自动关闭 F 槽时也要飘字，勿仅静默关技。
	ac._emit_cast_failed(AbilityController.CastFailReason.STAMINA_NOT_ENOUGH, ab, 0, false)


func _forward_energy_changed(current_energy: float, max_energy: float) -> void:
	energy_changed.emit(current_energy, max_energy)


func initialize_progression_from_entity(level_override: int = -1) -> void:
	_initialize_progression(level_override)


func _initialize_progression(level_override: int = -1) -> void:
	_EntityProgressionRuntimeScript.initialize(self, level_override)


func try_upgrade_skill(skill_id: StringName) -> bool:
	var ac = get_component(AbilityControllerScript)
	if ac == null or not ac.has_method("try_upgrade_skill"):
		return false
	return ac.try_upgrade_skill(skill_id)


func try_spend_skill_points(amount: int) -> bool:
	var ac = get_component(AbilityControllerScript)
	if ac == null or not ac.has_method("try_spend_skill_points"):
		return false
	return ac.try_spend_skill_points(amount)


func get_all_skill_states() -> Dictionary:
	var ac = get_component(AbilityControllerScript)
	if ac and ac.has_method("get_all_skill_states"):
		return ac.get_all_skill_states()
	return {}


func get_skill_state(skill_id: StringName) -> Dictionary:
	var all_states: Dictionary = get_all_skill_states()
	return all_states.get(skill_id, {})


func get_skill_level(skill_id: StringName) -> int:
	var ac = get_component(AbilityControllerScript)
	if ac and ac.has_method("get_skill_level"):
		return maxi(0, int(ac.get_skill_level(skill_id)))
	return 0


func get_exp_fill_ratio() -> float:
	if required_exp <= 0:
		return 0.0
	return clampf(float(current_exp) / float(required_exp), 0.0, 1.0)


func get_available_skill_points() -> int:
	var ac = get_component(AbilityControllerScript)
	if ac != null:
		return maxi(0, int(ac.available_skill_points))
	return 0


func get_global_can_upgrade() -> bool:
	var ac = get_component(AbilityControllerScript)
	if ac != null:
		return bool(ac.global_can_upgrade)
	return false


func has_point_spending_skill_upgrade_available() -> bool:
	var ac: AbilityController = get_component(AbilityControllerScript) as AbilityController
	if ac == null:
		return false
	var states: Dictionary = ac.get_all_skill_states()
	for skill_id_variant in states.keys():
		var skill_id: StringName = StringName(str(skill_id_variant))
		var state: Dictionary = states[skill_id_variant] as Dictionary
		if not bool(state.get("can_upgrade", false)):
			continue
		if _is_fixed_level_no_points_skill(ac, skill_id):
			continue
		return true
	return false


func _is_fixed_level_no_points_skill(ac: AbilityController, skill_id: StringName) -> bool:
	if ac == null or skill_id.is_empty():
		return false
	for ability: Ability in ac.abilities:
		if ability == null or ability.stats == null:
			continue
		if ability.stats.skill_id != skill_id:
			continue
		return bool(ability.stats.fixed_skill_level_no_points)
	return false



## 飞行敌人击退时不应与世界墙交互（掩码本就不含 WORLD；若仍用「仅世界」击退掩码会与飞行逻辑冲突）。
func _knockback_passes_through_world() -> bool:
	return _EntityMotionRuntimeScript.knockback_passes_through_world(self)


## 本帧 [method move_and_slide] 使用的碰撞掩码。
## 击退中默认仅与世界层碰撞，便于 [member knockback_velocity] 撞墙刹停，且不会因撞到单位提前清空击退（与旧版英雄行为对齐）。
## 飞行单位保持 [member collision_mask]（通常不含地形），击退可穿过墙体。
func _get_physics_mask_for_movement() -> int:
	return _EntityMotionRuntimeScript.get_physics_mask_for_movement(self)


func _physics_process(delta: float) -> void:
	if _combat_state_machine != null:
		_combat_state_machine.sync_from_runtime()
	_EntityMotionRuntimeScript.physics_process(self, delta)

## 碰撞形状同步：将子组件（受击盒、交互盒）的形状强制同步为根节点的 PhysicsCollision
## 这样你只需要在编辑器里调整一个 PhysicsCollision，其他都会自动创建并对齐
func _sync_collision_shapes() -> void:
	_EntityComponentRuntimeScript.sync_collision_shapes(self)

## 助手方法：寻找或创建一个 CollisionShape2D 子节点
func _get_or_create_col_shape(parent: Node, node_name: String) -> CollisionShape2D:
	return _EntityComponentRuntimeScript.get_or_create_col_shape(parent, node_name)


func _on_component_tree_changed(_node: Node) -> void:
	_component_cache.clear()
	_descendants_flat_valid = false

func apply_damage(damage: float, damage_data: DamageData = null) -> void:
	if damage > 0.0 and damage_data != null and is_instance_valid(damage_data.source_node):
		var dedup_key: int = _compute_damage_dedup_key(damage, damage_data)
		var pf: int = Engine.get_physics_frames()
		var span: int = _damage_dedup_phys_frame_span(damage_data)
		if (
			_damage_dedup_active
			and dedup_key == _damage_dedup_key
			and pf >= _damage_dedup_phys_frame
			and pf <= _damage_dedup_phys_frame + span
		):
			return
		_damage_dedup_active = true
		_damage_dedup_key = dedup_key
		_damage_dedup_phys_frame = pf
	_EntityLifecycleRuntimeScript.apply_damage(self, damage, damage_data)


func _damage_dedup_phys_frame_span(damage_data: DamageData) -> int:
	if damage_data == null or not is_instance_valid(damage_data.source_node):
		return DAMAGE_DEDUP_PHYS_FRAME_SPAN_DEFAULT
	var src: Node = damage_data.source_node
	if is_in_group("character") and src.is_in_group("enemy"):
		return DAMAGE_DEDUP_PHYS_FRAME_SPAN_ENEMY_VS_PLAYER
	return DAMAGE_DEDUP_PHYS_FRAME_SPAN_DEFAULT


func _compute_damage_dedup_key(damage: float, damage_data: DamageData) -> int:
	var amt: int = floori(round(damage))
	var src_id: int = damage_data.source_node.get_instance_id()
	var sk_h: int = hash(damage_data.source_skill_id)
	return hash(Vector3i(src_id, sk_h, amt))


func heal(amount: float) -> void:
	_EntityLifecycleRuntimeScript.heal(self, amount)


func die(entity_ref: Node = self) -> void:
	_EntityLifecycleRuntimeScript.die(self, entity_ref)


## 复活逻辑：恢复状态并重新开启物理层
func revive() -> void:
	_EntityLifecycleRuntimeScript.revive(self)


func _cleanup_corpse() -> void:
	_EntityLifecycleRuntimeScript.cleanup_corpse(self)

func play_anim(anim_name: String, is_high_priority: bool = false) -> void:
	if is_high_priority:
		is_acting = true
	animation_requested.emit(anim_name, is_high_priority)

func on_action_finished() -> void:
	is_acting = false

func set_highlight(active: bool) -> void:
	var visual = get_visual()
	if visual:
		visual.set_highlight(active)

func get_visual() -> EntityVisual:
	return get_node_or_null("Visual") as EntityVisual


## 投射物 / 远程表现层的推荐发射点（世界坐标）。
## [br]优先使用 [Visual/Weapon] 的 [method Node2D.global_position]，与枪口/弓弦等美术对齐；无武器节点时退回实体根 [member global_position]。
func get_projectile_spawn_global_position() -> Vector2:
	var visual: EntityVisual = get_visual()
	if visual:
		var weapon: Node2D = visual.get_weapon_node()
		if weapon:
			return weapon.global_position
	return global_position
