## 跟随摄像机 (Follow Camera)
##
## 平滑跟随目标节点（如玩家）的摄像机。
## [br]支持多种屏幕震动模式。
## [br][br]
## [b]特性：[/b]
## [br]• 平滑跟随 - 可调节跟随速度
## [br]• 多种震动模式 - 随机、水平、垂直
## [br]• 全局震屏接口 - 通过 [signal CombatEventBus.screen_shake] 触发
class_name FollowCamera
extends Camera2D

## 震动模式枚举
enum ShakeMode {
	RANDOM,     ## 随机方向震动
	HORIZONTAL, ## 仅水平震动
	VERTICAL,   ## 仅垂直震动
}

# ========== 导出属性 ==========

@export_group("跟随设置")

## 跟随的目标节点
@export var follow_target: Node2D

## 平滑跟随速度（数值越大跟随越快）
@export var smooth_speed: float = 8.0

## 是否启用平滑跟随
@export var use_smoothing: bool = true

@export_group("震屏设置")

## 默认震动模式
@export var default_shake_mode: ShakeMode = ShakeMode.RANDOM

## 震动是否叠加（false = 更强的覆盖）
@export var shake_additive: bool = false

# ========== 内部变量 ==========

## 当前震动强度
var _shake_strength: float = 0.0

## 震动总持续时间
var _shake_duration: float = 0.0

## 震动剩余时间
var _shake_timer: float = 0.0

## 当前震动模式
var _shake_mode: ShakeMode = ShakeMode.RANDOM

## 相机逻辑位置（不含震动偏移）
var _logical_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	# 将自己注册到全局，方便组件直接调用
	add_to_group("main_camera")
	
	# 监听全局震屏信号
	if CombatEventBus:
		if not CombatEventBus.screen_shake.is_connected(_on_screen_shake_requested):
			CombatEventBus.screen_shake.connect(_on_screen_shake_requested)
	
	# 初始化逻辑位置
	if is_instance_valid(follow_target):
		_logical_position = follow_target.global_position
		global_position = _logical_position


func _exit_tree() -> void:
	if CombatEventBus and CombatEventBus.screen_shake.is_connected(_on_screen_shake_requested):
		CombatEventBus.screen_shake.disconnect(_on_screen_shake_requested)


## 触发屏幕振动
## [br][br]
## @param strength 震动强度（像素偏移）
## @param duration 持续时间（秒）
## @param mode 震动模式（默认随机）
func shake(strength: float, duration: float, mode: ShakeMode = ShakeMode.RANDOM) -> void:
	if shake_additive:
		# 叠加模式：强度相加，时间取最长
		_shake_strength += strength
		_shake_timer = max(_shake_timer, duration)
		_shake_duration = max(_shake_duration, duration)
	else:
		# 覆盖模式：更强的覆盖
		if strength > _shake_strength or _shake_timer <= 0:
			_shake_strength = strength
			_shake_duration = duration
			_shake_timer = duration
	
	_shake_mode = mode


## [CombatEventBus] 震屏信号回调
func _on_screen_shake_requested(strength: float, duration: float) -> void:
	shake(strength, duration, default_shake_mode)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(follow_target):
		return
	
	var target_pos: Vector2 = follow_target.global_position
	
	# 平滑移动到目标位置
	if use_smoothing:
		_logical_position = _logical_position.lerp(target_pos, smooth_speed * delta)
	else:
		_logical_position = target_pos
	
	# 计算震动偏移
	var shake_offset: Vector2 = _calculate_shake_offset(delta)
	
	# 应用最终位置
	global_position = _logical_position + shake_offset


## 计算震动偏移
func _calculate_shake_offset(delta: float) -> Vector2:
	if _shake_timer <= 0:
		_shake_strength = 0.0
		return Vector2.ZERO
	
	_shake_timer -= delta
	
	# 使用 ease out 曲线衰减
	var progress: float = _shake_timer / _shake_duration
	var current_strength: float = _shake_strength * ease(progress, 0.5)
	
	# 根据模式生成偏移（勿命名 offset，避免遮蔽 Camera2D.offset）
	var shake_direction: Vector2
	match _shake_mode:
		ShakeMode.RANDOM:
			shake_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
		ShakeMode.HORIZONTAL:
			shake_direction = Vector2(randf_range(-1, 1), 0)
		ShakeMode.VERTICAL:
			shake_direction = Vector2(0, randf_range(-1, 1))
	
	return shake_direction * current_strength


## 立即停止震动
func stop_shake() -> void:
	_shake_timer = 0.0
	_shake_strength = 0.0


## 立即跳转到目标位置（无平滑）
func snap_to_target() -> void:
	if is_instance_valid(follow_target):
		_logical_position = follow_target.global_position
		global_position = _logical_position
