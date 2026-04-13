## 跟随摄像机 (Follow Camera)
##
## 俯视角跟随：平滑跟随、死区、速度前瞻。缩放请使用 [Camera2D] 的 [member zoom]。
## 运行时 zoom 目标变化（如 Buff 拉远）时，按 [member zoom_transition_duration] 与 [member zoom_transition_bezier] 做三次贝塞尔缓动过渡。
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

@export_group("缩放过渡")

## 运行时 zoom 目标变化时的过渡时长（秒）。≤0 则每帧直接贴目标。
@export var zoom_transition_duration: float = 0.35

## 三次贝塞尔缓动曲线，语义同 CSS [code]cubic-bezier(x1,y1,x2,y2)[/code]：P0=(0,0)、P3=(1,1)，本向量为 (x1,y1,x2,y2)。默认接近 ease-in-out。
@export var zoom_transition_bezier: Vector4 = Vector4(0.42, 0.0, 0.58, 1.0)

# ========== 内部状态 ==========

## 场景载入时的 [member Camera2D.zoom]（作为 Buff 等修正的基准）。
var _base_zoom: Vector2 = Vector2.ONE

## 表现层（如 Buff 桥接）在 X/Y 上**同时**累加的 zoom 增量；拉远为负。换跟随目标时应 [method reset_runtime_zoom_delta]。
var _runtime_zoom_delta: float = 0.0

const _RUNTIME_ZOOM_MIN: float = 0.2
const _RUNTIME_ZOOM_MAX: float = 16.0

var _zoom_anim_from: Vector2 = Vector2.ONE
var _zoom_anim_to: Vector2 = Vector2.ONE
var _zoom_anim_elapsed: float = 0.0
var _zoom_anim_active: bool = false

var _logical_position: Vector2 = Vector2.ZERO
var _prev_follow_pos: Vector2 = Vector2.ZERO
var _smoothed_look_ahead: Vector2 = Vector2.ZERO
var _follow_sample_initialized: bool = false
var _screen_shake_offset: Vector2 = Vector2.ZERO
var _screen_shake_strength: float = 0.0
var _screen_shake_duration: float = 0.0
var _screen_shake_elapsed: float = 0.0
var _screen_shake_phase: float = 0.0
var _screen_shake_axis_scale: Vector2 = Vector2(1.0, 0.55)
var _screen_shake_frequency_hz: float = 32.0


func _ready() -> void:
	add_to_group("main_camera")
	limit_enabled = false
	_base_zoom = zoom

	if is_instance_valid(follow_target):
		var p: Vector2 = follow_target.global_position
		_prev_follow_pos = p
		_follow_sample_initialized = true
		_logical_position = _compute_base_follow_point(p)
		global_position = _logical_position


## 绑定新的 [member follow_target] 后调用，下一帧重新初始化速度采样。
func notify_follow_target_changed() -> void:
	_follow_sample_initialized = false


func add_runtime_zoom_delta(delta: float) -> void:
	_runtime_zoom_delta += delta
	_begin_zoom_transition_to(_compute_target_zoom())


func reset_runtime_zoom_delta() -> void:
	_runtime_zoom_delta = 0.0
	_begin_zoom_transition_to(_clamp_zoom_components(_base_zoom))


func start_screen_shake(strength: float, duration: float) -> void:
	if strength <= 0.0 or duration <= 0.0:
		return
	_screen_shake_strength = maxf(_screen_shake_strength, strength)
	_screen_shake_duration = maxf(_screen_shake_duration, duration)
	_screen_shake_elapsed = 0.0
	_screen_shake_phase = randf_range(0.0, TAU)


func configure_screen_shake_pattern(axis_scale: Vector2, frequency_hz: float) -> void:
	_screen_shake_axis_scale = axis_scale
	_screen_shake_frequency_hz = maxf(frequency_hz, 0.0)


func _compute_target_zoom() -> Vector2:
	var zx: float = clampf(_base_zoom.x + _runtime_zoom_delta, _RUNTIME_ZOOM_MIN, _RUNTIME_ZOOM_MAX)
	var zy: float = clampf(_base_zoom.y + _runtime_zoom_delta, _RUNTIME_ZOOM_MIN, _RUNTIME_ZOOM_MAX)
	return Vector2(zx, zy)


func _clamp_zoom_components(v: Vector2) -> Vector2:
	return Vector2(
		clampf(v.x, _RUNTIME_ZOOM_MIN, _RUNTIME_ZOOM_MAX),
		clampf(v.y, _RUNTIME_ZOOM_MIN, _RUNTIME_ZOOM_MAX)
	)


func _begin_zoom_transition_to(goal: Vector2) -> void:
	var g: Vector2 = _clamp_zoom_components(goal)
	if zoom_transition_duration <= 0.0:
		zoom = g
		_zoom_anim_active = false
		return
	if zoom.is_equal_approx(g):
		zoom = g
		_zoom_anim_active = false
		return
	_zoom_anim_from = zoom
	_zoom_anim_to = g
	_zoom_anim_elapsed = 0.0
	_zoom_anim_active = true


func _update_zoom_transition(delta: float) -> void:
	if not _zoom_anim_active:
		return
	if zoom_transition_duration <= 0.0:
		zoom = _zoom_anim_to
		_zoom_anim_active = false
		return
	_zoom_anim_elapsed += delta
	var linear_t: float = clampf(_zoom_anim_elapsed / zoom_transition_duration, 0.0, 1.0)
	var eased_t: float = _cubic_bezier_easing(
		linear_t,
		zoom_transition_bezier.x,
		zoom_transition_bezier.y,
		zoom_transition_bezier.z,
		zoom_transition_bezier.w
	)
	zoom = _zoom_anim_from.lerp(_zoom_anim_to, eased_t)
	if linear_t >= 1.0:
		zoom = _zoom_anim_to
		_zoom_anim_active = false


## 标准 CSS [code]cubic-bezier[/code] 时间轴：输入线性时间 [param t]，返回用于 lerp 的缓动系数。
static func _cubic_bezier_easing(t: float, x1: float, y1: float, x2: float, y2: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	var lo: float = 0.0
	var hi: float = 1.0
	for _i in range(14):
		var mid: float = (lo + hi) * 0.5
		var x: float = _bezier_1d(0.0, x1, x2, 1.0, mid)
		if x < t:
			lo = mid
		else:
			hi = mid
	var u: float = (lo + hi) * 0.5
	return _bezier_1d(0.0, y1, y2, 1.0, u)


static func _bezier_1d(p0: float, p1: float, p2: float, p3: float, u: float) -> float:
	var omu: float = 1.0 - u
	return (
		omu * omu * omu * p0
		+ 3.0 * omu * omu * u * p1
		+ 3.0 * omu * u * u * p2
		+ u * u * u * p3
	)


## 立即对齐逻辑机位到当前跟随点（含偏差/前瞻）。
func snap_to_target() -> void:
	if not is_instance_valid(follow_target):
		return
	var p: Vector2 = follow_target.global_position
	var base_pt: Vector2 = _compute_base_follow_point(p)
	_logical_position = base_pt
	global_position = _logical_position


func _physics_process(delta: float) -> void:
	_update_zoom_transition(delta)
	if is_instance_valid(follow_target):
		_update_follow(delta)
	_update_screen_shake(delta)

	global_position = _logical_position + _screen_shake_offset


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


func _update_screen_shake(delta: float) -> void:
	if _screen_shake_duration <= 0.0 or _screen_shake_strength <= 0.0:
		_screen_shake_offset = Vector2.ZERO
		return
	_screen_shake_elapsed += delta
	var progress: float = clampf(_screen_shake_elapsed / _screen_shake_duration, 0.0, 1.0)
	var amplitude: float = _screen_shake_strength * (1.0 - progress)
	if amplitude <= 0.0 or progress >= 1.0:
		_screen_shake_offset = Vector2.ZERO
		_screen_shake_strength = 0.0
		_screen_shake_duration = 0.0
		_screen_shake_elapsed = 0.0
		return
	var t: float = _screen_shake_elapsed * _screen_shake_frequency_hz * TAU
	_screen_shake_offset = Vector2(
		sin(t + _screen_shake_phase),
		cos(t * 1.37 + _screen_shake_phase * 1.19)
	) * amplitude * _screen_shake_axis_scale
