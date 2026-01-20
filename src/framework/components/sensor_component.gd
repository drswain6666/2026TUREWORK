## 传感器组件 (Sensor Component)
## 负责定期探测指定物理层内的实体（如寻找敌人），作为 AI 决策的核心感知单元。
class_name SensorComponent
extends Area2D

@export_flags_2d_physics var detect_mask: int = 2

func _ready() -> void:
	# 传感器通常不需要响应鼠标，禁用以防干扰交互
	input_pickable = false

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
	if not monitoring: return null # 关键修复：关闭监控时直接返回
	
	var areas = get_overlapping_areas()
	var nearest_enemy: Entity = null
	var min_dist = INF
	
	# 获取宿主实体，确保不攻击自己
	var owner_entity = _find_owner_entity()
	
	for area in areas:
		var entity = _get_entity_from_node(area)
		if entity and entity != owner_entity and not entity.is_dead:
			var dist = global_position.distance_to(entity.global_position)
			if dist < min_dist:
				min_dist = dist
				nearest_enemy = entity
				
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
	if node is InteractableComponent:
		return node.get_parent() as Entity
	var p = node.get_parent()
	if p is Entity:
		return p as Entity
	return null
