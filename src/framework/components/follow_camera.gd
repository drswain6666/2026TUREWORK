## 跟随摄像机 (Follow Camera)
##
## 俯视角跟随：平滑跟随、死区、速度前瞻。缩放请使用 [Camera2D] 的 [member zoom]。
##
## 策划调参建议顺序：[member smooth_speed] / 场景 zoom → [member dead_zone_half_size] → 前瞻相关。
class_name FollowCamera
extends Camera2D

# ========== 跟随 ==========

@export_group("跟随设置")

## 跟随的目标节点（如玩家 [Node2D]）
@export var follow_target: Node2D

## 越大镜头贴目标越快；常见约 8～15。仅在与 [member use_smoothing] 同时为 true 时用于位置 lerp。
@export var smooth_speed: float = 8.0

## 关闭则每帧硬贴目标，易晕，多用于调试。
@export var use_smoothing: bool = true

## 加在跟随点 Y 上（世界单位）。正值向下偏，负值向上偏；想多看画面上方地图可用小负数（如 -20）。
@export var vertical_bias: float = 0.0

@export_group("死区")

## 半宽/半高（世界单位）。全为 0 等价于关闭：目标一动就跟。略增可减少碎步拖镜；过大角色易贴屏边。
@export var dead_zone_half_size: Vector2 = Vector2.ZERO

@export_group("移动前瞻")

## 关闭则不算速度偏移。
@export var use_look_ahead: bool = false

## 目标速度方向上的最大偏移距离（世界单位）。过大易甩镜，先小后大试。
@export var look_ahead_max_distance: float = 48.0

## 达到该速度（与角色 velocity 同单位）时前瞻达到满幅 [member look_ahead_max_distance]。
@export var look_ahead_reference_speed: float = 320.0

## 前瞻向量贴向速度方向的响应（越大转得越跟手、易抖）。建议先低后高，如 4～12。
@export var look_ahead_responsiveness: float = 6.0

# ========== 内部状态 ==========

var _logical_position: Vector2 = Vector2.ZERO
var _prev_follow_pos: Vector2 = Vector2.ZERO
var _smoothed_look_ahead: Vector2 = Vector2.ZERO
var _follow_sample_initialized: bool = false


func _ready() -> void:
	add_to_group("main_camera")
	limit_enabled = false

	if is_instance_valid(follow_target):
		var p: Vector2 = follow_target.global_position
		_prev_follow_pos = p
		_follow_sample_initialized = true
		_logical_position = _compute_base_follow_point(p)
		global_position = _logical_position


## 绑定新的 [member follow_target] 后调用，下一帧重新初始化速度采样。
func notify_follow_target_changed() -> void:
	_follow_sample_initialized = false


## 立即对齐逻辑机位到当前跟随点（含偏差/前瞻）。
func snap_to_target() -> void:
	if not is_instance_valid(follow_target):
		return
	var p: Vector2 = follow_target.global_position
	var base_pt: Vector2 = _compute_base_follow_point(p)
	_logical_position = base_pt
	global_position = _logical_position


func _physics_process(delta: float) -> void:
	if is_instance_valid(follow_target):
		_update_follow(delta)

	global_position = _logical_position


func _update_follow(delta: float) -> void:
	var target_node: Node2D = follow_target
	var raw_pos: Vector2 = target_node.global_position

	if not _follow_sample_initialized:
		_prev_follow_pos = raw_pos
		_follow_sample_initialized = true

	var vel: Vector2 = _estimate_target_velocity(delta)

	if use_look_ahead and look_ahead_max_distance > 0.0:
		var speed: float = vel.length()
		var dir: Vector2 = vel / speed if speed > 1.0 else Vector2.ZERO
		var ref_spd: float = maxf(look_ahead_reference_speed, 1.0)
		var raw_look: Vector2 = dir * look_ahead_max_distance * clampf(speed / ref_spd, 0.0, 1.0)
		if speed < 1.0:
			raw_look = Vector2.ZERO
		var t: float = clampf(look_ahead_responsiveness * delta, 0.0, 1.0)
		_smoothed_look_ahead = _smoothed_look_ahead.lerp(raw_look, t)
	else:
		var decay: float = clampf(look_ahead_responsiveness * delta, 0.0, 1.0)
		_smoothed_look_ahead = _smoothed_look_ahead.lerp(Vector2.ZERO, decay)

	var base_target: Vector2 = _compute_base_follow_point(raw_pos)
	var desired: Vector2 = _apply_dead_zone(base_target, _logical_position)

	if use_smoothing:
		_logical_position = _logical_position.lerp(desired, smooth_speed * delta)
	else:
		_logical_position = desired

	_prev_follow_pos = raw_pos


func _compute_base_follow_point(raw_pos: Vector2) -> Vector2:
	return raw_pos + Vector2(0.0, vertical_bias) + _smoothed_look_ahead


func _estimate_target_velocity(delta: float) -> Vector2:
	if follow_target is CharacterBody2D:
		return (follow_target as CharacterBody2D).velocity
	if delta > 0.0:
		return (follow_target.global_position - _prev_follow_pos) / delta
	return Vector2.ZERO


func _apply_dead_zone(base_target: Vector2, camera_pos: Vector2) -> Vector2:
	var half: Vector2 = dead_zone_half_size
	if half.x <= 0.0 and half.y <= 0.0:
		return base_target

	var delta: Vector2 = base_target - camera_pos
	var out: Vector2 = camera_pos
	if absf(delta.x) > half.x:
		out.x = base_target.x - signf(delta.x) * half.x
	else:
		out.x = camera_pos.x
	if absf(delta.y) > half.y:
		out.y = base_target.y - signf(delta.y) * half.y
	else:
		out.y = camera_pos.y
	return out
