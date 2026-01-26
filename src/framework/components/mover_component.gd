## 移动组件 (Mover Component)
## 负责管理实体的位移物理逻辑，包括速度计算、摩擦力处理及平滑移动控制。
class_name MoverComponent
extends Node

@onready var entity: Node = NodeUtils.get_first_parent_of_type(self, Entity)

@export var acceleration: float = 2000.0  # 加速度
@export var friction: float = 1200.0      # 摩擦力
@export var use_smoothing: bool = true    # 是否开启平滑移动（惯性）

var input_direction: Vector2 = Vector2.ZERO
var max_speed: float = 200.0
var _external_velocity_set: bool = false # 标记是否由外部设置了速度

## 移速属性类型常量（对应 StatContainer 中的定义）
const STAT_MOVE_SPEED: int = 2

func _ready() -> void:
	if not entity:
		push_error("MoverComponent 必须作为 Entity 的子节点！")
		return
	
	# 延迟初始化，确保 StatContainer 已经创建
	call_deferred("_init_speed")


## 初始化移速并连接属性变化信号
func _init_speed() -> void:
	var stat_container = entity.get_component(StatContainer) if entity.has_method("get_component") else null
	if stat_container:
		# 从 StatContainer 获取初始移速
		max_speed = stat_container.get_stat(STAT_MOVE_SPEED)
		# 监听属性变化信号
		if not stat_container.stat_changed.is_connected(_on_stat_changed):
			stat_container.stat_changed.connect(_on_stat_changed)
	elif entity.stats:
		# 兼容：如果没有 StatContainer，使用 stats 的原始值
		max_speed = entity.stats.speed


## 属性变化回调
func _on_stat_changed(stat_type: int, _old_value: float, new_value: float) -> void:
	if stat_type == STAT_MOVE_SPEED:
		max_speed = new_value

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
