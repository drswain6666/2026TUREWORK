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
const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")
const _EntityProgressionResolverScript = preload("res://src/framework/entities/entity_progression_resolver.gd")
const _EntityProgressionApplierScript = preload("res://src/framework/entities/entity_progression_applier.gd")
const _EntityCollisionLifecycleScript = preload("res://src/framework/entities/entity_collision_lifecycle.gd")
const _EntityDamageApplierScript = preload("res://src/framework/entities/entity_damage_applier.gd")
const _EntityKillRewardScript = preload("res://src/framework/entities/entity_kill_reward.gd")
const _EntityCorpseCleanupScript = preload("res://src/framework/entities/entity_corpse_cleanup.gd")
const _EntityKnockbackMotionScript = preload("res://src/framework/entities/entity_knockback_motion.gd")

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

## 僵直计时器
var stun_timer: float = 0.0
var current_level: int = 1
var max_level: int = 1
var current_exp: int = 0
var required_exp: int = 0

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
	return 0.0


## 供表现层判断是否在移动（脚步等），避免实体再开 `_process` 仅维护 `is_moving`。
func is_moving_for_visual() -> bool:
	if is_dead:
		return false
	return velocity.length() > VISUAL_MOVE_SPEED_THRESHOLD


# 向后兼容的存取器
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
signal died(entity: Node)
signal animation_requested(anim_name: String, is_high_priority: bool) # 旧的动画请求，建议逐渐弃用
signal fsm_state_changed(new_state: String, old_state: String) # 转发 FSM 信号，供 Visual 层使用
@warning_ignore("unused_signal")
signal visual_event(event_name: String) # 由 EntityVisual 等外部 emit
@warning_ignore("unused_signal")
signal attack_landed(target: Node) # 由 Hitbox 等外部 emit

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
	
	_setup_stat_container()
	_setup_health_component()
	_setup_mover_component()
	_setup_fsm()
	_setup_combat_components()
	_setup_buff_component()
	_setup_shield_component()
	_setup_energy_component()
	
	# 自动化配置：同步所有碰撞形状，减少手动维护开销
	_sync_collision_shapes()
	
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
	var spawn_level_override: int = -1
	if has_meta("spawn_level_override"):
		spawn_level_override = int(get_meta("spawn_level_override"))
		remove_meta("spawn_level_override")
	_initialize_progression(spawn_level_override)
	if is_in_group("character"):
		CombatEventBus.character_ready.emit(self)

## 定义实体的物理身份标识
func _setup_collision_identity() -> void:
	# 基类空实现，由 Character/Enemy 子类覆盖
	pass

## 动态创建一个传感器组件 (用于 AI 感知)
func create_sensor() -> SensorComponent:
	var sensor = SensorComponent.new()
	sensor.name = "SensorComponent"
	# 传感器不需要响应鼠标，禁用以防干扰交互
	sensor.input_pickable = false
	# 核心修复：Sensor 只探测别人，不被别人探测，确保其完全不参与物理/重叠逻辑
	sensor.monitorable = false
	# 确保传感器启用监测功能
	sensor.monitoring = true
	
	# 创建碰撞形状
	var col_shape = CollisionShape2D.new()
	col_shape.name = "CollisionShape2D"
	var shape2d = CircleShape2D.new()
	shape2d.radius = DEFAULT_SENSOR_RADIUS
	col_shape.shape = shape2d
	sensor.add_child(col_shape)
	
	# 默认配置：基类保持中立，不属于任何层，也不看任何层 (Ghost & Blind)
	sensor.collision_layer = 0
	sensor.collision_mask = 0
	
	add_child.call_deferred(sensor)
	# print("[%s] 动态创建了 SensorComponent" % name)
	return sensor

func _setup_stat_container() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	var comp = get_component(StatContainer)
	if not comp:
		comp = StatContainer.new()
		comp.name = "StatContainer"
		add_child(comp)
	
	# 使用 stats 资源初始化属性
	if stats:
		comp.initialize(stats)


func _setup_health_component() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	var comp = get_component(HealthComponent)
	if not comp:
		comp = HealthComponent.new()
		comp.name = "HealthComponent"
		add_child(comp)
	
	# 连接组件信号到实体的转发信号（维持中介身份；勿用 lambda 转发，避免捕获在极端析构顺序下失效）
	if not comp.health_changed.is_connected(_forward_health_changed):
		comp.health_changed.connect(_forward_health_changed)
	# 核心修复：移除重复转发 damaged 信号。
	# Entity.apply_damage 会手动发出带 DamageData 的信号，转发 health_component 的信号会导致重复。
	# health_component.damaged.connect(func(a): damaged.emit(a))
	if not comp.died.is_connected(die):
		comp.died.connect(die)

func _setup_mover_component() -> void:
	var comp = get_component(MoverComponent)
	# 注意：移动组件通常需要在场景编辑器中配置参数（如加速度），
	# 所以这里不自动创建，而是如果不存在就打印提示，或者使用默认参数创建
	if not comp:
		comp = MoverComponent.new()
		comp.name = "MoverComponent"
		add_child(comp)

func _setup_fsm() -> void:
	var comp = get_component(FiniteStateMachine)
	if comp:
		if not comp.state_changed.is_connected(_forward_fsm_state_changed):
			comp.state_changed.connect(_forward_fsm_state_changed)

func _setup_combat_components() -> void:
	# 寻找 Hurtbox，它通常是 Area2D
	var comp = get_component(Hurtbox)
	if not comp:
		# 尝试在子节点中递归寻找 - 已通过 find_child 覆盖
		pass


func _setup_buff_component() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	var comp = get_component(BuffComponent)
	if not comp:
		comp = BuffComponent.new()
		comp.name = "BuffComponent"
		add_child(comp)


func _setup_shield_component() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	var comp = get_component(ShieldComponentScript)
	if not comp:
		comp = ShieldComponentScript.new()
		comp.name = "ShieldComponent"
		add_child(comp)

	# 转发 Shield 信号给实体，维持中介身份
	if not comp.shield_changed.is_connected(_forward_shield_changed):
		comp.shield_changed.connect(_forward_shield_changed)


func _setup_energy_component() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	var comp = get_component(EnergyComponentScript)
	if not comp:
		comp = EnergyComponentScript.new()
		comp.name = "EnergyComponent"
		add_child(comp)

	# 转发能量变化信号给实体，维持中介身份
	if not comp.energy_changed.is_connected(_forward_energy_changed):
		comp.energy_changed.connect(_forward_energy_changed)


func _forward_health_changed(health_current: float, health_max: float) -> void:
	health_changed.emit(health_current, health_max)


func _forward_fsm_state_changed(new_state_name: String, old_state_name: String) -> void:
	fsm_state_changed.emit(new_state_name, old_state_name)


func _forward_shield_changed(current_shield: float, max_shield: float) -> void:
	shield_changed.emit(current_shield, max_shield)


func _forward_energy_changed(current_energy: float, max_energy: float) -> void:
	energy_changed.emit(current_energy, max_energy)


func initialize_progression_from_entity(level_override: int = -1) -> void:
	_initialize_progression(level_override)


func _initialize_progression(level_override: int = -1) -> void:
	if stats == null or not ("profession_id" in stats):
		return
	var profession_id: StringName = stats.profession_id
	if profession_id.is_empty():
		return
	var entries: Array[LevelBaseStatsEntry] = _EntityProgressionResolverScript.get_level_entries(stats)
	if entries.is_empty():
		return
	current_level = _EntityProgressionResolverScript.resolve_initial_level(entries)
	max_level = _EntityProgressionResolverScript.resolve_max_level(entries)
	if level_override < 1 and ("level" in stats):
		level_override = maxi(1, int(stats.level))
	if level_override >= 1:
		current_level = clampi(level_override, 1, max_level)
	current_exp = 0
	required_exp = _EntityProgressionResolverScript.get_required_exp(stats, current_level, current_level, max_level)
	var initial_skill_points: int = 0
	var upgrade_cost_constant: int = 1
	var skill_repo = _get_skill_repository()
	if skill_repo:
		initial_skill_points = skill_repo.get_initial_skill_points()
		upgrade_cost_constant = skill_repo.get_upgrade_cost_constant()
	_EntityProgressionApplierScript.apply_level(self, stats, current_level, false)
	var ac = get_component(AbilityControllerScript)
	if ac and ac.has_method("initialize_skill_progression"):
		ac.initialize_skill_progression(initial_skill_points, upgrade_cost_constant)
	ProgressionEventBus.progression_initialized.emit(self, current_level, max_level, current_exp, required_exp)
	ProgressionEventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
	if ac == null:
		ProgressionEventBus.skill_points_changed.emit(self, initial_skill_points)


func add_experience(amount: int) -> void:
	if amount <= 0 or current_level >= max_level:
		return
	current_exp = maxi(0, current_exp + amount)
	ProgressionEventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
	while current_level < max_level and required_exp > 0 and current_exp >= required_exp:
		var old_level := current_level
		current_exp = maxi(0, current_exp - required_exp) if CARRY_OVERFLOW_EXP else 0
		current_level = mini(max_level, current_level + 1)
		_EntityProgressionApplierScript.apply_level(self, stats, current_level, true)
		_grant_level_skill_points()
		required_exp = _EntityProgressionResolverScript.get_required_exp(stats, current_level, current_level, max_level)
		ProgressionEventBus.level_up.emit(self, old_level, current_level)
		ProgressionEventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
		if current_level >= max_level:
			current_exp = 0
			required_exp = 0
			ProgressionEventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
			break


func try_upgrade_skill(skill_id: StringName) -> bool:
	var ac = get_component(AbilityControllerScript)
	if ac == null or not ac.has_method("try_upgrade_skill"):
		return false
	return ac.try_upgrade_skill(skill_id)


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


func _grant_level_skill_points() -> void:
	var gain: int = 0
	var skill_repo: Node = _get_skill_repository()
	if skill_repo:
		gain = skill_repo.get_skill_points_per_level()
	if gain <= 0:
		return
	var ac: Node = get_component(AbilityControllerScript)
	if ac and ac.has_method("grant_skill_points"):
		ac.grant_skill_points(gain)


func _get_skill_repository() -> Node:
	return SkillRepository


## 飞行敌人击退时不应与世界墙交互（掩码本就不含 WORLD；若仍用「仅世界」击退掩码会与飞行逻辑冲突）。
func _knockback_passes_through_world() -> bool:
	var es: EnemyStats = stats as EnemyStats
	if es == null:
		return false
	return int(es.movement_type) == int(EnemyStats.MovementType.FLYING)


## 本帧 [method move_and_slide] 使用的碰撞掩码。
## 击退中默认仅与世界层碰撞，便于 [member knockback_velocity] 撞墙刹停，且不会因撞到单位提前清空击退（与旧版英雄行为对齐）。
## 飞行单位保持 [member collision_mask]（通常不含地形），击退可穿过墙体。
func _get_physics_mask_for_movement() -> int:
	if knockback_velocity.length() > KNOCKBACK_VELOCITY_ZERO_THRESHOLD:
		if _knockback_passes_through_world():
			return collision_mask
		return CollisionConfig.mask([CollisionConfig.LAYER_WORLD])
	return collision_mask


func _physics_process(delta: float) -> void:
	if is_dead: 
		return
	
	# 处理僵直计时
	if stun_timer > 0:
		stun_timer -= delta

	var saved_collision_mask: int = collision_mask
	collision_mask = _get_physics_mask_for_movement()

	_EntityKnockbackMotionScript.integrate(self, delta)
	move_and_slide()

	collision_mask = saved_collision_mask

	## 击退中碰到固体则刹停，避免沿碰撞边缘滑移（飞行单位不刹停于墙，由掩码保证不与 WORLD 产生滑移碰撞）
	if knockback_velocity.length() > KNOCKBACK_VELOCITY_ZERO_THRESHOLD and get_slide_collision_count() > 0:
		if not _knockback_passes_through_world():
			knockback_velocity = Vector2.ZERO
			velocity = Vector2.ZERO

## 碰撞形状同步：将子组件（受击盒、交互盒）的形状强制同步为根节点的 PhysicsCollision
## 这样你只需要在编辑器里调整一个 PhysicsCollision，其他都会自动创建并对齐
func _sync_collision_shapes() -> void:
	var master_node: Node = get_node_or_null("PhysicsCollision")
	if not master_node or not master_node is CollisionShape2D:
		master_node = get_component(CollisionShape2D)
	if not master_node or not master_node is CollisionShape2D:
		return
		
	var shared_shape = master_node.shape
	var shared_pos = master_node.position
	var shared_scale = master_node.scale
	
	if not shared_shape: return
	
	# 1. 同步 Hurtbox
	var hb = get_component(Hurtbox)
	if hb:
		var hb_col = _get_or_create_col_shape(hb, "HurtboxCollision")
		hb_col.shape = shared_shape
		hb_col.position = shared_pos
		hb_col.scale = shared_scale
			
	# 3. 同步能力感知范围 (如果有的话)
	# 注：InteractableComponent 的形状现在改为由策划在编辑器中手动配置，不再强制同步。

## 助手方法：寻找或创建一个 CollisionShape2D 子节点
func _get_or_create_col_shape(parent: Node, node_name: String) -> CollisionShape2D:
	var col = parent.get_node_or_null(node_name)
	if not col:
		# 尝试模糊搜索第一个 CollisionShape2D
		for child in parent.get_children():
			if child is CollisionShape2D:
				col = child
				break
	
	# 如果还是没有，则动态创建一个
	if not col:
		col = CollisionShape2D.new()
		col.name = node_name
		parent.add_child(col)
		# print("[%s] 为 %s 自动创建了碰撞形状" % [name, parent.name])
		
	return col


func _on_component_tree_changed(_node: Node) -> void:
	_component_cache.clear()
	_descendants_flat_valid = false

func apply_damage(damage: float, damage_data: DamageData = null) -> void:
	if damage_data and is_instance_valid(damage_data.source_node):
		_last_damage_source = damage_data.source_node
	if damage_data and not damage_data.source_skill_id.is_empty():
		_last_damage_skill_id = damage_data.source_skill_id
	_EntityDamageApplierScript.apply_damage(self, damage, damage_data)

func heal(amount: float) -> void:
	var comp = get_component(HealthComponent)
	if is_dead or not comp:
		return
	comp.heal(amount)

func die(entity_ref: Node = self) -> void:
	# 已经在 health_component 中判定过了，这里执行实体的清理/表现逻辑
	if is_dead and entity_ref == self: return 
	
	is_dead = true
	died.emit(self)
	if is_in_group("enemy") and is_instance_valid(_last_damage_source):
		var killed_by_basic: bool = false
		if _last_damage_source.has_method("get_component"):
			var ac: AbilityController = _last_damage_source.get_component(AbilityControllerScript) as AbilityController
			if ac and ac.basic_attack and ac.basic_attack.stats:
				var basic_id: StringName = ac.basic_attack.stats.skill_id
				killed_by_basic = not basic_id.is_empty() and _last_damage_skill_id == basic_id
		CombatEventBus.enemy_slain.emit(self, _last_damage_source, killed_by_basic)
	_EntityKillRewardScript.try_grant_from_enemy_death(stats, _last_damage_source)
	play_anim("die", true)
	
	# 清除所有可驱散的 Buff
	var buff_comp = get_component(BuffComponent)
	if buff_comp:
		buff_comp.dispel(-1)

	var energy_comp = get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.on_owner_died()
	var hp_comp_die = get_component(HealthComponent)
	if hp_comp_die and hp_comp_die.has_method("on_owner_died"):
		hp_comp_die.on_owner_died()
	var ability_controller = get_component(AbilityControllerScript)
	if ability_controller and ability_controller.has_method("on_owner_died"):
		ability_controller.on_owner_died()
	
	# MOBA 核心机制：死亡瞬间立即剥离物理/交互层，防止尸体挡路
	_EntityCollisionLifecycleScript.disable_for_death(self)
	
	if should_cleanup_on_death:
		_cleanup_corpse()


## 复活逻辑：恢复状态并重新开启物理层
func revive() -> void:
	is_dead = false
	is_acting = false
	knockback_velocity = Vector2.ZERO
	stun_timer = 0.0
	modulate.a = 1.0 # 恢复透明度（防止残影）
	
	# 恢复血量
	var hp_comp = get_component(HealthComponent)
	if hp_comp:
		hp_comp.current_health = stats.max_health if stats else 100.0
		hp_comp.health_changed.emit(hp_comp.current_health, hp_comp.max_health)
		if hp_comp.has_method("on_owner_revived"):
			hp_comp.on_owner_revived()

	var shield_comp = get_component(ShieldComponentScript)
	if shield_comp:
		shield_comp.reset_to_initial()
	var energy_comp = get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.on_owner_revived()
	
	# 恢复物理层与碰撞
	_setup_collision_identity()
	_EntityCollisionLifecycleScript.restore_after_revive(self)
	
	# 重置状态机
	var fsm_comp = get_component(FiniteStateMachine)
	if fsm_comp:
		fsm_comp.change_state("idle")
	
	# 重新激活被动技能
	var ac = get_component(AbilityController)
	if ac:
		if ac.has_method("on_owner_died"):
			ac.on_owner_died()
		ac.activate_passive()
		if ac.has_method("register_embedded_passive_hooks"):
			ac.call_deferred("register_embedded_passive_hooks")
	
	# 播放初始动画
	play_anim("idle")

func _cleanup_corpse() -> void:
	_EntityCorpseCleanupScript.schedule(self)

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
