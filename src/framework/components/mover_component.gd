## 移动组件 (Mover Component)
##
## 负责管理实体的位移物理逻辑。
## [br]包括速度计算、摩擦力处理及平滑移动控制。
## [br][br]
## [b]核心职责：[/b]
## [br]• 处理方向输入并转化为速度
## [br]• 实现惯性加速/减速
## [br]• 响应属性系统的移速变化
## [br][br]
## [b]API：[/b]
## [br]• [method move_in_direction] - 设置移动方向
## [br]• [method apply_velocity] - 直接设置速度（导航用）
## [br]• [method stop] - 停止移动
## [br][br]
## [b]配置参数：[/b]
## [br]• [member acceleration] - 加速度
## [br]• [member friction] - 摩擦力（减速）
## [br]• [member use_smoothing] - 是否启用惯性
## [br][br]
## [b]与属性系统集成：[/b]
## [br]自动监听 [StatContainer] 的移速变化，Buff 修改移速时自动生效。
## @tutorial(实体系统架构): res://学习报告/架构设计/实体系统架构.md
class_name MoverComponent
extends Node

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, Entity)

## 加速度
@export var acceleration: float = 2000.0

## 摩擦力（减速）
@export var friction: float = 1200.0

## 是否开启平滑移动（惯性）
@export var use_smoothing: bool = true

## 移动输入方向
var input_direction: Vector2 = Vector2.ZERO

## 最大移动速度（由 StatContainer 驱动）
var max_speed: float = 200.0

var _external_velocity_set: bool = false

const STAT_MOVE_SPEED: int = StatType.Type.MOVE_SPEED


func _ready() -> void:
	if not entity:
		push_error("MoverComponent 必须作为 Entity 的子节点！")
		return
	
	call_deferred("_init_speed")


func _init_speed() -> void:
	var stat_container = entity.get_component(StatContainer) if entity.has_method("get_component") else null
	if stat_container:
		max_speed = stat_container.get_stat(STAT_MOVE_SPEED)
		if not stat_container.stat_changed.is_connected(_on_stat_changed):
			stat_container.stat_changed.connect(_on_stat_changed)
	elif entity.stats:
		max_speed = entity.stats.speed


func _on_stat_changed(stat_type: int, _old_value: float, new_value: float) -> void:
	if stat_type == STAT_MOVE_SPEED:
		max_speed = new_value


## 设置移动方向
func move_in_direction(direction: Vector2) -> void:
	input_direction = direction.normalized()
	if input_direction.length() > 0.1:
		entity.facing_direction = input_direction


## 直接应用速度（用于导航避障）
func apply_velocity(velocity: Vector2) -> void:
	if velocity.length() > 0.1:
		entity.facing_direction = velocity.normalized()
	entity.velocity = velocity
	_external_velocity_set = true


## 立即停止
func stop() -> void:
	input_direction = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	if entity.stun_timer > 0:
		entity.velocity = Vector2.ZERO
		return
		
	if _external_velocity_set:
		_external_velocity_set = false
		return
	
	if entity.is_acting:
		entity.velocity = entity.velocity.move_toward(Vector2.ZERO, friction * delta)
		return

	var target_velocity = input_direction * max_speed
	
	if use_smoothing:
		if input_direction.length() > 0:
			entity.velocity = entity.velocity.move_toward(target_velocity, acceleration * delta)
		else:
			entity.velocity = entity.velocity.move_toward(Vector2.ZERO, friction * delta)
	else:
		entity.velocity = target_velocity
