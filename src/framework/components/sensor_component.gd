## 传感器组件 (Sensor Component)
## 负责定期探测指定物理层内的实体（如寻找敌人），作为 AI 决策的核心感知单元。
class_name SensorComponent
extends Area2D

@export_flags_2d_physics var detect_mask: int = 2

## 缓存列表：当前在范围内的所有实体
var _in_range_entities: Array[Entity] = []

func _ready() -> void:
	# 传感器通常不需要响应鼠标，禁用以防干扰交互
	input_pickable = false
	
	# 连接信号，实现被动感知机制，避免每帧轮询物理引擎
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)

func _on_area_entered(area: Area2D) -> void:
	var entity = _get_entity_from_node(area)
	if entity and entity != _find_owner_entity():
		if not _in_range_entities.has(entity):
			_in_range_entities.append(entity)

func _on_area_exited(area: Area2D) -> void:
	var entity = _get_entity_from_node(area)
	if entity:
		_in_range_entities.erase(entity)

## 修改检测半径
func set_radius(radius: float) -> void:
	var collision = get_node_or_null("CollisionShape2D")
	
	# 如果不存在碰撞形状，动态创建一个
	if not collision:
		collision = CollisionShape2D.new()
		collision.name = "CollisionShape2D"
		var shape = CircleShape2D.new()
		collision.shape = shape
		add_child(collision)
		# print("[%s] SensorComponent 自动创建了缺失的 CollisionShape2D" % get_parent().name)

	if collision.shape is CircleShape2D:
		collision.shape = collision.shape.duplicate() # 隔离实例资源
		collision.shape.radius = radius

## 获取范围内最近的敌对单位
func get_nearest_enemy() -> Entity:
	if not monitoring: return null
	
	var nearest_enemy: Entity = null
	var min_dist = INF
	var my_pos = global_position
	
	# 关键优化：不再调用 get_overlapping_areas() 轮询物理引擎
	# 而是遍历由信号驱动维护的缓存列表
	var i = _in_range_entities.size() - 1
	while i >= 0:
		var entity = _in_range_entities[i]
		
		# 清理已注销/被销毁的引用
		if not is_instance_valid(entity):
			_in_range_entities.remove_at(i)
			i -= 1
			continue
		
		# skip 已死亡的目标，但不要从缓存中移除（因为他们可能复活且仍在范围内）
		if entity.is_dead:
			i -= 1
			continue
			
		var dist = my_pos.distance_squared_to(entity.global_position)
		if dist < min_dist:
			min_dist = dist
			nearest_enemy = entity
		i -= 1
				
	return nearest_enemy

func _find_owner_entity() -> Entity:
	var p = get_parent()
	while p != null:
		if p is Entity:
			return p
		p = p.get_parent()
	return null

## 获取范围内所有活跃单位
func get_all_enemies() -> Array[Entity]:
	var owner_entity = _find_owner_entity()
	var enemies: Array[Entity] = []
	for area in get_overlapping_areas():
		var entity = _get_entity_from_node(area)
		if entity and entity != owner_entity and not entity.is_dead:
			enemies.append(entity)
	return enemies

func _get_entity_from_node(node: Node) -> Entity:
	# 鲁棒性升级：向上递归寻找第一个 Entity 类型的父节点
	var current = node
	while current != null:
		if current is Entity:
			return current
		current = current.get_parent()
	return null
