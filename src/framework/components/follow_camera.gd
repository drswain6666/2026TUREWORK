extends Camera2D

## 跟随摄像机 (Follow Camera)
## 负责平滑地跟随目标节点（如玩家），支持平滑度开启/关闭以及速度调节

@export var follow_target:Node2D
@export var smooth_speed: float = 10.0 # 平滑跟随速度
@export var use_smoothing: bool = true

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# 如果是开启了内置平滑（仅在作为子节点时有效，这里我们手动实现）
	pass

# Called every frame. '_delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if is_instance_valid(follow_target):
		if use_smoothing:
			# 在物理帧同步平滑，彻底消除由于物理位置修正导致的震颤
			global_position = global_position.lerp(follow_target.global_position, smooth_speed * delta)
		else:
			self.global_position = follow_target.global_position
