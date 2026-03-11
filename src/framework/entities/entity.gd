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
## @tutorial(实体系统架构): res://学习报告/架构设计/实体系统架构.md
class_name Entity
extends CharacterBody2D

# ========== 常量 ==========

## 默认传感器半径（会被 AbilityController 同步覆盖）
const DEFAULT_SENSOR_RADIUS: float = 100.0
const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")

## 默认击退阻力（决定推力衰减速度）
const DEFAULT_KNOCKBACK_DRAG: float = 12.0

## 尸体清理延迟时间（秒）
const CORPSE_CLEANUP_DELAY: float = 3.0

## 尸体淡出持续时间（秒）
const CORPSE_FADE_DURATION: float = 1.0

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

## 受击推力速度
var knockback_velocity: Vector2 = Vector2.ZERO

## 击退阻力系数
var knockback_drag: float = DEFAULT_KNOCKBACK_DRAG
var _last_damage_source: Node = null

## 僵直计时器
var stun_timer: float = 0.0
var current_level: int = 1
var max_level: int = 1
var current_exp: int = 0
var required_exp: int = 0
var _profession_id: StringName = &""
var _carry_overflow_exp: bool = false

## 通用组件获取方法
func get_component(type) -> Node:
	if _component_cache.has(type):
		var cached: Node = _component_cache[type] as Node
		if is_instance_valid(cached):
			return cached
		_component_cache.erase(type)
	var found: Node = NodeUtils.get_child_of_type(self, type, true)
	if found:
		_component_cache[type] = found
	return found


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
	return 0.0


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
signal damaged(amount: float, damage_data: DamageData) # 传递受到的伤害数值及详细数据
signal died(entity: Node)
signal animation_requested(anim_name: String, is_high_priority: bool) # 旧的动画请求，建议逐渐弃用
signal fsm_state_changed(new_state: String, old_state: String) # 转发 FSM 信号，供 Visual 层使用
signal visual_event(event_name: String) # 表现同步信号：由表现层触发，逻辑层监听（如同步攻击判定点）
signal attack_landed(target: Node) # 攻击命中信号：用于消耗型Buff等机制监听攻击完成事件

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
	initialize_progression_from_entity(spawn_level_override)
	if is_in_group("character"):
		EventBus.character_ready.emit(self)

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
	
	# 连接组件信号到实体的转发信号（维持中介身份）
	if not comp.health_changed.is_connected(health_changed.emit):
		comp.health_changed.connect(func(c, m): health_changed.emit(c, m))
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
		if not comp.state_changed.is_connected(fsm_state_changed.emit):
			comp.state_changed.connect(func(n, o): fsm_state_changed.emit(n, o))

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
	if not comp.shield_changed.is_connected(shield_changed.emit):
		comp.shield_changed.connect(func(c, m): shield_changed.emit(c, m))


func _setup_energy_component() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	var comp = get_component(EnergyComponentScript)
	if not comp:
		comp = EnergyComponentScript.new()
		comp.name = "EnergyComponent"
		add_child(comp)

	# 转发能量变化信号给实体，维持中介身份
	if not comp.energy_changed.is_connected(energy_changed.emit):
		comp.energy_changed.connect(func(c, m): energy_changed.emit(c, m))


func initialize_progression_from_entity(level_override: int = -1) -> void:
	if stats == null or not ("profession_id" in stats):
		return
	_profession_id = stats.profession_id
	if _profession_id.is_empty():
		return
	var entries := _get_stats_level_entries()
	if entries.is_empty():
		return
	current_level = _resolve_initial_level_from_entries(entries)
	max_level = _resolve_max_level_from_entries(entries)
	if level_override < 1 and ("level" in stats):
		level_override = maxi(1, int(stats.level))
	if level_override >= 1:
		current_level = clampi(level_override, 1, max_level)
	current_exp = 0
	required_exp = _get_required_exp_for_level(current_level)
	var initial_skill_points: int = 0
	var upgrade_cost_constant: int = 1
	var skill_repo = _get_skill_repository()
	if skill_repo:
		initial_skill_points = skill_repo.get_initial_skill_points()
		upgrade_cost_constant = skill_repo.get_upgrade_cost_constant()
	_apply_level_stats(current_level, false)
	var ac = get_component(AbilityControllerScript)
	if ac and ac.has_method("initialize_skill_progression"):
		ac.initialize_skill_progression(initial_skill_points, upgrade_cost_constant)
	EventBus.progression_initialized.emit(self, current_level, max_level, current_exp, required_exp)
	EventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
	if ac == null:
		EventBus.skill_points_changed.emit(self, initial_skill_points)


func add_experience(amount: int) -> void:
	if amount <= 0 or current_level >= max_level:
		return
	current_exp = maxi(0, current_exp + amount)
	EventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
	while current_level < max_level and required_exp > 0 and current_exp >= required_exp:
		var old_level := current_level
		current_exp = maxi(0, current_exp - required_exp) if _carry_overflow_exp else 0
		current_level = mini(max_level, current_level + 1)
		_apply_level_stats(current_level, true)
		_grant_level_skill_points()
		required_exp = _get_required_exp_for_level(current_level)
		EventBus.level_up.emit(self, old_level, current_level)
		EventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
		if current_level >= max_level:
			current_exp = 0
			required_exp = 0
			EventBus.experience_changed.emit(self, current_exp, required_exp, get_exp_fill_ratio())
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
	var skill_repo = _get_skill_repository()
	if skill_repo:
		gain = skill_repo.get_skill_points_per_level()
	if gain <= 0:
		return
	var ac = get_component(AbilityControllerScript)
	if ac and ac.has_method("grant_skill_points"):
		ac.grant_skill_points(gain)


func _apply_level_stats(level: int, preserve_current_vitals: bool = false) -> void:
	var stats_entry := _get_level_entry_from_stats(level)
	if stats_entry == null:
		return
	var hp = get_component(HealthComponent)
	var shield = get_component(ShieldComponentScript)
	var energy = get_component(EnergyComponentScript)
	var preserved_hp_current: float = hp.current_health if (preserve_current_vitals and hp) else 0.0
	var preserved_energy_current: float = energy.get_current_energy() if (preserve_current_vitals and energy) else 0.0
	_sync_stats_resource(stats_entry)
	var stat_container = get_component(StatContainer)
	if stat_container:
		stat_container.set_base_stat(StatType.Type.MAX_HEALTH, stats_entry.max_health)
		stat_container.set_base_stat(StatType.Type.MAX_ENERGY, stats_entry.energy_max)
		var current_energy_base: float = stats_entry.energy_current
		if preserve_current_vitals and energy:
			current_energy_base = preserved_energy_current
		stat_container.set_base_stat(StatType.Type.CURRENT_ENERGY, current_energy_base)
		stat_container.set_base_stat(StatType.Type.ENERGY_REGEN, stats_entry.energy_regen_per_second)
		stat_container.set_base_stat(StatType.Type.MOVE_SPEED, stats_entry.speed)
		stat_container.set_base_stat(StatType.Type.ATTACK_POWER, stats_entry.attack_power)
		stat_container.set_base_stat(StatType.Type.ATTACK_SPEED, stats_entry.attack_speed)
		stat_container.set_base_stat(StatType.Type.DEFENSE, stats_entry.defense)
		stat_container.set_base_stat(StatType.Type.CRIT_RATE, stats_entry.crit_rate)
		stat_container.set_base_stat(StatType.Type.CRIT_DAMAGE, stats_entry.crit_damage)
		EventBus.character_stat_changed.emit(StatType.Type.MAX_HEALTH, 0.0, stats_entry.max_health)
	if hp:
		hp.max_health = maxf(1.0, stats_entry.max_health)
		if preserve_current_vitals:
			hp.current_health = clampf(preserved_hp_current, 0.0, hp.max_health)
		else:
			hp.current_health = clampf(hp.max_health, 0.0, hp.max_health)
		hp.health_changed.emit(hp.current_health, hp.max_health)
	if shield and stats:
		if preserve_current_vitals and shield.has_method("apply_level_stats_preserve_current"):
			shield.apply_level_stats_preserve_current(stats)
		else:
			shield.initialize_from_stats(stats)
	if energy and stats:
		if preserve_current_vitals and energy.has_method("apply_level_stats_preserve_current"):
			energy.apply_level_stats_preserve_current(stats)
		else:
			energy.initialize_from_stats(stats)


func _sync_stats_resource(entry: Resource) -> void:
	if stats == null:
		return
	stats.max_health = entry.max_health
	stats.speed = entry.speed
	stats.attack_power = entry.attack_power
	stats.attack_speed = entry.attack_speed
	stats.defense = entry.defense
	stats.crit_rate = entry.crit_rate
	stats.crit_damage = entry.crit_damage
	stats.shield_max = entry.shield_max
	stats.shield_current = entry.shield_current
	stats.shield_regen_per_second = entry.shield_regen_per_second
	stats.shield_unbroken_recovery_delay = entry.shield_unbroken_recovery_delay
	stats.shield_broken_recovery_delay = entry.shield_broken_recovery_delay
	stats.shield_type = entry.shield_type
	stats.shield_priority = entry.shield_priority
	stats.energy_max = entry.energy_max
	stats.energy_current = entry.energy_current
	stats.energy_regen_per_second = entry.energy_regen_per_second


func _get_required_exp_for_level(level: int) -> int:
	if current_level >= max_level:
		return 0
	var entry := _get_level_entry_from_stats(level)
	if entry == null:
		return 0
	return maxi(0, int(entry.required_exp))


func _resolve_initial_level_from_entries(entries: Array[LevelBaseStatsEntry]) -> int:
	var min_level: int = 1
	var has_positive_level: bool = false
	for entry in entries:
		if entry == null or entry.level <= 0:
			continue
		if not has_positive_level:
			min_level = entry.level
			has_positive_level = true
		elif entry.level < min_level:
			min_level = entry.level
	if not has_positive_level:
		return 1
	return maxi(1, min_level)


func _resolve_max_level_from_entries(entries: Array[LevelBaseStatsEntry]) -> int:
	var max_from_entries: int = 1
	for entry in entries:
		if entry and entry.level > max_from_entries:
			max_from_entries = entry.level
	return max_from_entries


func _get_stats_level_entries() -> Array[LevelBaseStatsEntry]:
	if stats == null or not ("level_entries" in stats):
		return []
	var entries_variant = stats.level_entries
	if typeof(entries_variant) != TYPE_ARRAY:
		return []
	var result: Array[LevelBaseStatsEntry] = []
	for item in entries_variant:
		var entry := item as LevelBaseStatsEntry
		if entry:
			result.append(entry)
	return result


func _get_level_entry_from_stats(level: int) -> LevelBaseStatsEntry:
	var entries := _get_stats_level_entries()
	if entries.is_empty():
		return null
	var exact: LevelBaseStatsEntry = null
	var fallback: LevelBaseStatsEntry = null
	for entry in entries:
		if entry.level == level:
			exact = entry
			break
		if entry.level <= level:
			if fallback == null or entry.level > fallback.level:
				fallback = entry
	if exact:
		return exact
	return fallback


func _get_skill_repository() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("SkillRepository")


func _physics_process(delta: float) -> void:
	if is_dead: 
		return
	
	# 处理僵直计时
	if stun_timer > 0:
		stun_timer -= delta
	
	# 处理推力速度衰减
	if knockback_velocity.length() > 1.0:
		# 注意：这里我们直接叠加到当前帧的 velocity 上执行移动
		# 如果处于僵直状态，基础 velocity 应该已经被 FSM 或者 Mover 清零了
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, knockback_drag * delta)
	else:
		knockback_velocity = Vector2.ZERO
	
	# 统一执行移动滑动逻辑
	move_and_slide()

## 更新实体的z_index以实现2D等距视角的深度排序
func _update_z_index() -> void:
	# 兼容保留：当前项目改为父层 YSort，这里不再参与主排序。
	var base_z_index: int = 0
	# 根据Y坐标计算z_index偏移
	# 在等距/俯视视角中，Y坐标大的（屏幕下方的，更靠近摄像机的）应该有更大的z_index，这样才会被后绘制，显示在前面
	# 直接加上Y坐标，这样Y坐标大的会有更大的z_index
	z_index = base_z_index + int(global_position.y)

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

func apply_damage(damage: float, damage_data: DamageData = null) -> void:
	var hp_comp = get_component(HealthComponent)
	if is_dead or not hp_comp:
		return

	# 处理僵直时间：仅当打击效果明确配置了 stun_duration 时才僵直，避免受击时默认顿一下
	if damage_data and damage_data.hit_effect and damage_data.hit_effect.stun_duration > 0.0:
		stun_timer = max(stun_timer, damage_data.hit_effect.stun_duration)
	if damage_data and is_instance_valid(damage_data.source_node):
		_last_damage_source = damage_data.source_node

	# 应用击退（DamageData 的 knockback_force 来自 Hitbox/HitEffectData，此前未应用导致击退消失）
	if damage_data and damage_data.knockback_force > 0.0 and damage_data.direction.length() > 0.01:
		knockback_velocity += damage_data.direction * damage_data.knockback_force

	# 应用防御力减免（根据伤害类型）
	var final_damage: float = damage
	
	# 检查伤害类型：真实伤害跳过防御减免
	var damage_type: int = DamageType.Type.PHYSICAL
	if damage_data:
		damage_type = damage_data.damage_type
	
	if damage_type == DamageType.Type.PHYSICAL:
		# 物理伤害：应用防御力减免（DEFENSE = 4，因为移除了MASS后索引前移）
		var defense: float = get_stat(StatType.Type.DEFENSE)
		var defense_multiplier: float = DamageCalculator.calculate_defense_multiplier(defense)
		final_damage = damage * defense_multiplier
	# 真实伤害（TRUE）：跳过防御减免，直接使用原始伤害值

	# 伤害统一在此处四舍五入取整（飘字、扣血等所有下游都得到整数）
	final_damage = int(round(final_damage))
	if damage_data:
		damage_data.amount = final_damage

	# 护盾先吃伤害，剩余伤害再传递给生命值系统
	var remaining_damage: float = final_damage
	var shield_comp = get_component(ShieldComponentScript)
	if shield_comp:
		if _is_enemy_damage_source(damage_data):
			shield_comp.notify_enemy_damage_taken()
		remaining_damage = shield_comp.apply_damage(final_damage)

	if remaining_damage > 0.0:
		hp_comp.apply_damage(remaining_damage)
	damaged.emit(final_damage, damage_data)


func _is_enemy_damage_source(damage_data: DamageData) -> bool:
	if damage_data == null:
		return false
	if not is_instance_valid(damage_data.source_node):
		return false

	var source := damage_data.source_node
	if source == self:
		return false

	if is_in_group("character"):
		return source.is_in_group("enemy")
	if is_in_group("enemy"):
		return source.is_in_group("character")
	return false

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
	_try_grant_kill_exp()
	play_anim("die", true)
	
	# 清除所有可驱散的 Buff
	var buff_comp = get_component(BuffComponent)
	if buff_comp:
		buff_comp.dispel(-1)

	var energy_comp = get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.on_owner_died()
	var ability_controller = get_component(AbilityControllerScript)
	if ability_controller and ability_controller.has_method("on_owner_died"):
		ability_controller.on_owner_died()
	
	# MOBA 核心机制：死亡瞬间立即剥离物理/交互层，防止尸体挡路
	_disable_all_collisions()
	
	if should_cleanup_on_death:
		_cleanup_corpse()


func _try_grant_kill_exp() -> void:
	var enemy_stats = stats as EnemyStats
	if enemy_stats == null:
		return
	var exp_reward: int = 0
	if "exp_reward" in enemy_stats:
		exp_reward = maxi(0, int(enemy_stats.exp_reward))
	if exp_reward <= 0:
		return
	if not is_instance_valid(_last_damage_source):
		return
	if _last_damage_source.has_method("add_experience"):
		_last_damage_source.add_experience(exp_reward)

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

	var shield_comp = get_component(ShieldComponentScript)
	if shield_comp:
		shield_comp.reset_to_initial()
	var energy_comp = get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.on_owner_revived()
	
	# 恢复物理层与碰撞
	_setup_collision_identity()
	_enable_all_collisions()
	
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
	
	# 播放初始动画
	play_anim("idle")

func _disable_all_collisions() -> void:
	# 1. 立即清除实体的物理层级，使其不再参与寻路、阻挡或受击
	collision_layer = 0
	collision_mask = 0
	
	# 2. 递归搜索并关闭所有子碰撞节点与 Area
	_disable_nodes_recursive(self)

func _disable_nodes_recursive(node: Node) -> void:
	if node is Area2D:
		node.set_deferred("monitorable", false)
		node.set_deferred("monitoring", false)
		if "input_pickable" in node:
			node.set_deferred("input_pickable", false)
	
	if node is CollisionShape2D or node is CollisionPolygon2D:
		node.set_deferred("disabled", true)
	
	for child in node.get_children():
		_disable_nodes_recursive(child)

func _enable_all_collisions() -> void:
	_enable_nodes_recursive(self)

func _enable_nodes_recursive(node: Node) -> void:
	# 某些特定组件有自己的开关逻辑，这里执行基础恢复
	if node is Area2D:
		# 根据组件类型恢复默认的监测状态
		if node is Hurtbox:
			node.set_deferred("monitoring", false)
			node.set_deferred("monitorable", true)
		elif node is SensorComponent:
			node.set_deferred("monitoring", true)
			node.set_deferred("monitorable", false)
		else:
			node.set_deferred("monitoring", true)
			node.set_deferred("monitorable", true)
			
		if "input_pickable" in node:
			node.set_deferred("input_pickable", true)
	
	if node is CollisionShape2D or node is CollisionPolygon2D:
		node.set_deferred("disabled", false)
	
	for child in node.get_children():
		_enable_nodes_recursive(child)

func _cleanup_corpse() -> void:
	# 延时后消失，给死亡动画留出时间
	var timer = get_tree().create_timer(CORPSE_CLEANUP_DELAY)
	await timer.timeout
	
	# 渐变消失特效
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, CORPSE_FADE_DURATION)
	tween.tween_callback(queue_free)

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
	