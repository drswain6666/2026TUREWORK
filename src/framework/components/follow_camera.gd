extends Camera2D

## 跟随摄像机 (Follow Camera)
## 负责平滑地跟随目标节点（如玩家），支持平滑度开启/关闭以及速度调节

@export var follow_target:Node2D
@export var smooth_speed: float = 10.0 # 平滑跟随速度
@export var use_smoothing: bool = true

# 振动相关变量
var _shake_strength: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0

func _ready() -> void:
	# 将自己注册到全局，方便组件直接调用
	add_to_group("main_camera")

## 触发屏幕振动
func shake(strength: float, duration: float) -> void:
	if strength > _shake_strength or _shake_timer <= 0:
		_shake_strength = strength
		_shake_duration = duration
		_shake_timer = duration

func _physics_process(delta: float) -> void:
	if is_instance_valid(follow_target):
		var target_pos = follow_target.global_position
		
		# 处理振动偏移
		var offset = Vector2.ZERO
		if _shake_timer > 0:
			_shake_timer -= delta
			# 随着时间推移衰减振动强度
			var current_strength = _shake_strength * (_shake_timer / _shake_duration)
			offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * current_strength
		
		if use_smoothing:
			global_position = global_position.lerp(target_pos + offset, smooth_speed * delta)
		else:
			global_position = target_pos + offset
