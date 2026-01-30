## 追踪弹道表现 (Homing Projectile Manifest)
## 锁定目标后持续追踪直到命中，有飞行时间但必定命中（LOL风格远程普攻）。
## 用途：薇恩远程普攻、凯特琳普攻等。
class_name HomingProjectileManifest
extends ProjectileManifest

## 追踪目标节点
var _target: Node2D = null

## 目标中心偏移（用于瞄准目标中心而非脚底）
@export var target_offset: Vector2 = Vector2(0, -20)

## 每秒转向角度（度）
@export var turn_rate: float = 720.0

## 加速度（每秒增加的速度）
@export var acceleration: float = 100.0

## 最大速度
@export var max_speed: float = 800.0

## 目标丢失后的飞行距离（之后销毁）
@export var orphan_distance: float = 200.0

## 目标丢失后已飞行的距离
var _orphan_traveled: float = 0.0


func activate(p_context: AbilityContext) -> void:
	# 调用父类激活逻辑（设置初始方向、生成 Hitbox 等）
	super.activate(p_context)
	
	# 锁定目标
	if p_context.targets.size() > 0:
		var first_target = p_context.targets[0]
		if first_target is Node2D:
			_target = first_target
	
	# 如果有目标，立即朝向目标（Entity 用 PhysicsCollision 位置，与击中点一致）
	if _target and is_instance_valid(_target):
		var target_pos: Vector2
		if _target.has_method("get_physics_position"):
			target_pos = _target.get_physics_position() + target_offset
		else:
			target_pos = _target.global_position + target_offset
		current_dir = (target_pos - global_position).normalized()
		look_at(target_pos)


func _process(delta: float) -> void:
	# 检查目标是否有效
	if _target and is_instance_valid(_target):
		_orphan_traveled = 0.0
		_track_target(delta)
	else:
		# 目标丢失，继续直线飞行一段距离后销毁
		_orphan_traveled += speed * delta
		if _orphan_traveled >= orphan_distance:
			queue_free()
			return
	
	# 加速
	speed = min(speed + acceleration * delta, max_speed)
	
	# 移动
	var movement := current_dir * speed * delta
	current_distance += movement.length()
	global_position += movement
	
	# 更新朝向
	rotation = current_dir.angle()
	
	# 可选的旋转效果
	if rotating:
		rotate(deg_to_rad(rotation_speed * delta))
	
	# 超出最大距离销毁
	if current_distance >= max_distance:
		queue_free()


## 追踪目标
func _track_target(delta: float) -> void:
	if not _target or not is_instance_valid(_target):
		return
	
	var target_pos: Vector2
	if _target.has_method("get_physics_position"):
		target_pos = _target.get_physics_position() + target_offset
	else:
		target_pos = _target.global_position + target_offset
	var to_target := target_pos - global_position
	var distance_to_target := to_target.length()
	
	# 如果距离很近，直接命中（避免绕圈）
	if distance_to_target < speed * delta * 2:
		current_dir = to_target.normalized()
		return
	
	var desired_dir := to_target.normalized()
	
	# 计算当前方向与期望方向的角度差
	var angle_diff := current_dir.angle_to(desired_dir)
	
	# 限制每帧最大转向角度
	var max_turn: float = deg_to_rad(turn_rate * delta)
	var actual_turn: float = clamp(angle_diff, -max_turn, max_turn)
	
	# 应用转向
	current_dir = current_dir.rotated(actual_turn)
