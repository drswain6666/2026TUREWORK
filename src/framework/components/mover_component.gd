## 移动组件 (Mover Component)
## 负责管理实体的位移物理逻辑，包括速度计算、摩擦力处理及平滑移动控制。
class_name MoverComponent
extends Node

@onready var entity: Entity = owner if owner is Entity else get_parent() as Entity

@export var acceleration: float = 2000.0  # 加速度
@export var friction: float = 1200.0      # 摩擦力
@export var use_smoothing: bool = true    # 是否开启平滑移动（惯性）

var input_direction: Vector2 = Vector2.ZERO
var max_speed: float = 200.0
var _external_velocity_set: bool = false # 标记是否由外部设置了速度

func _ready() -> void:
	if not entity:
		push_error("MoverComponent 必须作为 Entity 的子节点！")
		return
	
	if entity.stats:
		max_speed = entity.stats.speed

## 外部指令：移动到特定方向
func move_in_direction(direction: Vector2) -> void:
	input_direction = direction.normalized()
	if input_direction.length() > 0.1:
		entity.facing_direction = input_direction

## 外部指令：以特定速度移动（通常用于导航避障的结果）
func apply_velocity(velocity: Vector2) -> void:
	if velocity.length() > 0.1:
		entity.facing_direction = velocity.normalized()
	entity.velocity = velocity
	_external_velocity_set = true # 标记为外部设置，避免被 _physics_process 覆盖

## 外部指令：立即停止
func stop() -> void:
	input_direction = Vector2.ZERO

func _physics_process(delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	# 如果处于僵直状态，禁止自主移动，归零基础速度
	if entity.stun_timer > 0:
		entity.velocity = Vector2.ZERO
		return
		
	# 如果速度是由外部设置（如避障系统），不要覆盖
	if _external_velocity_set:
		_external_velocity_set = false
		return
	
	if entity.is_acting:
		# 处理攻击等动作时的位移锁定（可以在这里实现微量位移或完全静止）
		entity.velocity = entity.velocity.move_toward(Vector2.ZERO, friction * delta)
		return

	var target_velocity = input_direction * max_speed
	
	if use_smoothing:
		if input_direction.length() > 0:
			# 加速阶段
			entity.velocity = entity.velocity.move_toward(target_velocity, acceleration * delta)
		else:
			# 减速阶段（摩擦力）
			entity.velocity = entity.velocity.move_toward(Vector2.ZERO, friction * delta)
	else:
		# 线性直接移动（无惯性）
		entity.velocity = target_velocity
