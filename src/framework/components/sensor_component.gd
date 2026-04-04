## 传感器组件 (Sensor Component)
##
## 负责探测指定物理层内的实体（如寻找敌人）。
## [br]作为 AI 决策的核心感知单元。
## [br][br]
## [b]核心职责：[/b]
## [br]• 检测范围内的敌对单位
## [br]• 提供最近敌人查询
## [br]• 维护在范围内的实体缓存
## [br][br]
## [b]API：[/b]
## [br]• [method get_nearest_enemy] - 获取最近敌人
## [br]• [method get_all_enemies] - 获取所有范围内敌人
## [br]• [method set_radius] - 修改检测半径
## [br][br]
## [b]工作原理：[/b]
## [br]使用信号驱动的被动感知，避免每帧轮询物理引擎。
## [br]当实体进入/离开 Area2D 时自动更新缓存列表。
## [br][br]
## [b]配置：[/b]
## [br]检测范围由 [AbilityController] 同步设置。
## [br]collision_mask 由 Entity 子类设置（如 Player 检测 Enemy 层）。
## @tutorial(实体系统架构): res://学习报告/架构设计/实体系统架构.md
class_name SensorComponent
extends Area2D

## 检测物理层
@export_flags_2d_physics var detect_mask: int = 2

## 缓存：当前在范围内的所有实体
var _in_range_entities: Array[CharacterBody2D] = []
## [method get_nearest_enemy] 结果缓存；[member _nearest_cache_dirty] 在进出范围或 [method mark_perception_dirty] 时置位。
var _nearest_enemy_cache: CharacterBody2D = null
var _nearest_cache_dirty: bool = true


func _ready() -> void:
	input_pickable = false
	monitoring = true
	monitorable = false
	
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	
	call_deferred("_scan_existing_areas")


func _on_area_entered(area: Area2D) -> void:
	var entity = _get_entity_from_node(area)
	if entity and entity != _find_owner_entity():
		if not _in_range_entities.has(entity):
			_in_range_entities.append(entity)
			_nearest_cache_dirty = true


func _on_area_exited(area: Area2D) -> void:
	var entity = _get_entity_from_node(area)
	if entity:
		var had: bool = _in_range_entities.has(entity)
		_in_range_entities.erase(entity)
		if had:
			_nearest_cache_dirty = true


## 监测开关或 LOD 切档后调用：失效最近敌缓存并在开启监测时补扫重叠。
func mark_perception_dirty() -> void:
	_nearest_cache_dirty = true
	if monitoring:
		call_deferred("_scan_existing_areas")


func clear_perception_cache() -> void:
	_in_range_entities.clear()
	_nearest_enemy_cache = null
	_nearest_cache_dirty = true


func _scan_existing_areas() -> void:
	if not monitoring:
		return
	
	var owner_entity = _find_owner_entity()
	if owner_entity and owner_entity.has_method("_setup_collision_identity"):
		if collision_mask == 0:
			owner_entity._setup_collision_identity()
	
	var overlapping = get_overlapping_areas()
	for area in overlapping:
		_on_area_entered(area)


## 修改检测半径
## 若在物理查询刷新（如 Area 信号栈）内修改形状，引擎会报错；统一延迟到空闲帧应用。
func set_radius(radius: float) -> void:
	call_deferred("_deferred_set_radius", radius)


func _deferred_set_radius(radius: float) -> void:
	var collision = get_node_or_null("CollisionShape2D")

	if not collision:
		collision = CollisionShape2D.new()
		collision.name = "CollisionShape2D"
		var shape = CircleShape2D.new()
		collision.shape = shape
		add_child(collision)

	if collision.shape is CircleShape2D:
		collision.shape = collision.shape.duplicate()
		collision.shape.radius = radius


## 获取范围内最近的敌对单位
func get_nearest_enemy() -> CharacterBody2D:
	if not monitoring:
		return null

	if not _nearest_cache_dirty and is_instance_valid(_nearest_enemy_cache):
		if not ("is_dead" in _nearest_enemy_cache and _nearest_enemy_cache.is_dead):
			return _nearest_enemy_cache

	var nearest_enemy: CharacterBody2D = null
	var min_dist = INF
	# 使用 Entity 的 PhysicsCollision 位置进行距离计算
	var owner_entity = _find_owner_entity()
	var my_pos: Vector2 = global_position
	if owner_entity and owner_entity is Entity:
		my_pos = owner_entity.get_physics_position()
	
	var i = _in_range_entities.size() - 1
	while i >= 0:
		var entity = _in_range_entities[i]
		
		if not is_instance_valid(entity):
			_in_range_entities.remove_at(i)
			i -= 1
			continue
		
		if "is_dead" in entity and entity.is_dead:
			i -= 1
			continue
		
		var entity_pos: Vector2
		if entity is Entity:
			entity_pos = entity.get_physics_position()
		else:
			entity_pos = entity.global_position
			
		var dist = my_pos.distance_squared_to(entity_pos)
		if dist < min_dist:
			min_dist = dist
			nearest_enemy = entity
		i -= 1

	_nearest_enemy_cache = nearest_enemy
	_nearest_cache_dirty = false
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
