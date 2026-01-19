class_name Entity
extends CharacterBody2D

@export var stats: EntityStats # 数据资源

var is_dead: bool = false
var is_acting: bool = false
var facing_direction: Vector2 = Vector2.RIGHT # 逻辑上的朝向

# 组件引用
var health_component: HealthComponent
var mover_component: MoverComponent
var fsm: FiniteStateMachine
var hurtbox: Hurtbox
var ability_controller: Node # 类型通常为 AbilityController
var sensor_component: SensorComponent

# 向后兼容的存取器
var current_health: float:
	get: return health_component.current_health if health_component else 0.0
	set(value):
		if health_component:
			health_component.current_health = value

signal health_changed(current_health: float, max_health: float)
signal damaged(amount: float) # 传递受到的伤害数值
signal died(entity: Entity)
signal animation_requested(anim_name: String, is_high_priority: bool) # 旧的动画请求，建议逐渐弃用
signal fsm_state_changed(new_state: String, old_state: String) # 转发 FSM 信号，供 Visual 层使用
signal visual_event(event_name: String) # 表现同步信号：由表现层触发，逻辑层监听（如同步攻击判定点）

func _ready() -> void:
	# MOBA 2D 设置：启用 Top-Down 模式（不考虑重力）
	motion_mode = MOTION_MODE_FLOATING
	# 显式禁用实体的鼠标拾取，确保子节点 InteractableComponent 能接收到信号
	input_pickable = false
	
	_setup_health_component()
	_setup_mover_component()
	_setup_fsm()
	_setup_combat_components()
	
	# MOBA 框架组件初始化
	ability_controller = get_node_or_null("AbilityController")
	
	# 自动配置传感器：如果不存在则动态创建一个，确保软碰撞和感知逻辑生效
	sensor_component = get_node_or_null("SensorComponent")
	if not sensor_component:
		_create_default_sensor()
	
	# 如果找到了 AbilityController，通知它同步一次范围（因为动态创建的 Sensor 错过了原本的 Ready 同步）
	if ability_controller and ability_controller.has_method("_sync_sensor_range"):
		ability_controller._sync_sensor_range()
	
	# 自动化配置：同步所有碰撞形状，减少手动维护开销
	_sync_collision_shapes()
	
	if stats and health_component:
		health_component.initialize(stats.max_health)

func _create_default_sensor() -> void:
	sensor_component = SensorComponent.new()
	sensor_component.name = "SensorComponent"
	# 传感器不需要响应鼠标，禁用以防干扰交互
	sensor_component.input_pickable = false
	
	# 创建碰撞形状
	var shape2d = CircleShape2D.new()
	shape2d.radius = 100.0 # 默认 100，会被 AbilityController 同步
	
	var col_shape = CollisionShape2D.new()
	col_shape.shape = shape2d
	sensor_component.add_child(col_shape)
	
	# 设置默认掩码：能够感知玩家(2)和敌人(8)
	sensor_component.collision_layer = 0
	sensor_component.collision_mask = 2 | 8 | 32
	
	add_child(sensor_component)
	print("[%s] 自动创建了 SensorComponent" % name)

func _setup_health_component() -> void:
	# 优先寻找预定义的子节点，没有则动态创建一个
	health_component = get_node_or_null("HealthComponent")
	if not health_component:
		health_component = HealthComponent.new()
		health_component.name = "HealthComponent"
		add_child(health_component)
	
	# 连接组件信号到实体的转发信号（维持中介身份）
	health_component.health_changed.connect(func(c, m): health_changed.emit(c, m))
	health_component.damaged.connect(func(a): damaged.emit(a))
	health_component.died.connect(die)

func _setup_mover_component() -> void:
	mover_component = get_node_or_null("MoverComponent")
	# 注意：移动组件通常需要在场景编辑器中配置参数（如加速度），
	# 所以这里不自动创建，而是如果不存在就打印提示，或者使用默认参数创建
	if not mover_component:
		mover_component = MoverComponent.new()
		mover_component.name = "MoverComponent"
		add_child(mover_component)

func _setup_fsm() -> void:
	fsm = get_node_or_null("FSM")
	if fsm:
		fsm.state_changed.connect(func(n, o): fsm_state_changed.emit(n, o))

func _setup_combat_components() -> void:
	# 寻找 Hurtbox，它通常是 Area2D
	hurtbox = get_node_or_null("Hurtbox")
	if not hurtbox:
		# 尝试在子节点中递归寻找
		for child in get_children():
			if child is Hurtbox:
				hurtbox = child
				break

func _physics_process(delta: float) -> void:
	if is_dead: 
		return
	
	# MOBA 优化：处理软碰撞（防止单位重叠并被带跑）
	_handle_soft_collision(delta)
	
	# 统一执行移动滑动逻辑
	move_and_slide()

## 软碰撞处理：当两个单位重叠时，产生一个微小的相互排斥力
func _handle_soft_collision(_delta: float) -> void:
	if not sensor_component or not sensor_component.monitoring: return
	
	var push_vector = Vector2.ZERO
	# 获取传感器范围内的其他 Area
	var overlapping_areas = sensor_component.get_overlapping_areas()
	for area in overlapping_areas:
		# 寻找任何属于实体的 Area (Hurtbox, Interactable 等)
		var other = null
		if area is Hurtbox or area is InteractableComponent:
			other = area.get_parent()
		
		if other is Entity and other != self and not other.is_dead:
			# 计算排斥方向
			var diff = global_position - other.global_position
			var dist = diff.length()
			
			# 动态阈值：根据两个实体的形状判定，这里简单取一个常用值
			var target_dist = 20.0 
			if dist < target_dist and dist > 0.1:
				# 距离越近，排斥力越强
				var strength = (target_dist - dist) / target_dist
				push_vector += diff.normalized() * strength * 300.0
			elif dist <= 0.1:
				# 完全重叠时，给一个随机方向强制弹开
				push_vector += Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * 300.0
	
	# 将排斥力应用到速度上
	velocity += push_vector

## 碰撞形状同步：将子组件（受击盒、交互盒）的形状强制同步为根节点的 PhysicsCollision
## 这样你只需要在编辑器里调整一个 PhysicsCollision，其他都会自动创建并对齐
func _sync_collision_shapes() -> void:
	var master_node = get_node_or_null("PhysicsCollision")
	if not master_node or not master_node is CollisionShape2D:
		return
		
	var shared_shape = master_node.shape
	var shared_pos = master_node.position
	var shared_scale = master_node.scale
	
	if not shared_shape: return
	
	# 1. 同步 Hurtbox
	if hurtbox:
		var hb_col = _get_or_create_col_shape(hurtbox, "HurtboxCollision")
		hb_col.shape = shared_shape
		hb_col.position = shared_pos
		hb_col.scale = shared_scale
			
	# 2. 同步 Interactable
	var interactable = get_node_or_null("InteractableComponent")
	if interactable:
		var int_col = _get_or_create_col_shape(interactable, "CollisionShape2D")
		int_col.shape = shared_shape
		int_col.position = shared_pos
		int_col.scale = shared_scale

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
		print("[%s] 为 %s 自动创建了碰撞形状" % [name, parent.name])
		
	return col

func apply_damage(damage: float) -> void:
	if is_dead or not health_component: 
		return

	# print("[%s] 受到伤害: %.1f" % [name, damage])
	health_component.apply_damage(damage)

func heal(amount: float) -> void:
	if is_dead or not health_component:
		return
	health_component.heal(amount)

func die(entity_ref: Entity = self) -> void:
	# 已经在 health_component 中判定过了，这里执行实体的清理/表现逻辑
	if is_dead and entity_ref == self: return 
	
	is_dead = true
	died.emit(self)
	play_anim("die", true)
	
	# MOBA 核心机制：死亡瞬间立即剥离物理/交互层，防止尸体挡路
	_disable_all_collisions()
	
	# 怪物死亡后，尸体在一段时间后消失
	_cleanup_corpse()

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

func _cleanup_corpse() -> void:
	# 延时 2-3 秒后消失，给死亡动画留出时间
	var timer = get_tree().create_timer(3.0)
	await timer.timeout
	
	# 渐变消失特效
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.0)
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
	