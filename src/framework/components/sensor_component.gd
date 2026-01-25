## 传感器组件 (Sensor Component)
## 负责定期探测指定物理层内的实体（如寻找敌人），作为 AI 决策的核心感知单元。
class_name SensorComponent
extends Area2D

@export_flags_2d_physics var detect_mask: int = 2

## 缓存列表：当前在范围内的所有实体
var _in_range_entities: Array[CharacterBody2D] = []

func _ready() -> void:
	# 传感器通常不需要响应鼠标，禁用以防干扰交互
	input_pickable = false
	# 确保传感器启用监测功能
	monitoring = true
	monitorable = false
	
	# 连接信号，实现被动感知机制，避免每帧轮询物理引擎
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	
	# 延迟扫描已存在的重叠区域（因为此时可能还没有完全初始化）
	call_deferred("_scan_existing_areas")

func _on_area_entered(area: Area2D) -> void:
	var entity = _get_entity_from_node(area)
	if entity and entity != _find_owner_entity():
		if not _in_range_entities.has(entity):
			_in_range_entities.append(entity)
			# print("[Sensor] Detected entity: ", entity.name, " from area: ", area.name)

func _on_area_exited(area: Area2D) -> void:
	var entity = _get_entity_from_node(area)
	if entity:
		_in_range_entities.erase(entity)

## 扫描已存在的重叠区域（用于初始化时检测已经存在的实体）
func _scan_existing_areas() -> void:
	if not monitoring: return
	
	# 确保 collision_mask 已正确设置
	var owner_entity = _find_owner_entity()
	if owner_entity and owner_entity.has_method("_setup_collision_identity"):
		# 如果 collision_mask 为 0，说明还没有设置，需要重新设置
		if collision_mask == 0:
			owner_entity._setup_collision_identity()
	
	# 扫描所有当前重叠的区域
	var overlapping = get_overlapping_areas()
	# print("[Sensor] Scanning existing areas: ", overlapping.size(), " areas found, collision_mask: ", collision_mask, " monitoring: ", monitoring)
	for area in overlapping:
		_on_area_entered(area)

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
		# var ent = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
		# print("[%s] SensorComponent 自动创建了缺失的 CollisionShape2D" % (ent.name if ent else "Unknown"))

	if collision.shape is CircleShape2D:
		collision.shape = collision.shape.duplicate() # 隔离实例资源
		collision.shape.radius = radius

## 获取范围内最近的敌对单位
func get_nearest_enemy() -> CharacterBody2D:
	if not monitoring: return null
	
	var nearest_enemy: CharacterBody2D = null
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
		
		# skip 已死亡的目标 (这里只能通过动态属性检查，或者假设有 is_dead)
		if "is_dead" in entity and entity.is_dead:
			i -= 1
			continue
			
		var dist = my_pos.distance_squared_to(entity.global_position)
		if dist < min_dist:
			min_dist = dist
			nearest_enemy = entity
		i -= 1
				
	return nearest_enemy

func _find_owner_entity() -> CharacterBody2D:
	return NodeUtils.get_first_parent_of_type(self, CharacterBody2D)

## 获取范围内所有活跃单位
func get_all_enemies() -> Array[CharacterBody2D]:
	var owner_entity = _find_owner_entity()
	var enemies: Array[CharacterBody2D] = []
	for area in get_overlapping_areas():
		var entity = NodeUtils.get_first_parent_of_type(area, CharacterBody2D)
		if entity and entity != owner_entity:
			if "is_dead" in entity and entity.is_dead:
				continue
			enemies.append(entity)
	return enemies

func _get_entity_from_node(node: Node) -> CharacterBody2D:
	return NodeUtils.get_first_parent_of_type(node, CharacterBody2D)
