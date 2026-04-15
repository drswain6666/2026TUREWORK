## 头顶换弹进度条：两侧竖线（中括号感）+ 中间横线，进度为沿轨滑动的竖向游标；白线 + 黑描边 + 轻阴影。
## 卡壳时游标变红；轨左→右表示本匣「已消耗发数 / 匣容」（满匣在左，打空在右）；换弹条仍为换弹完成度 0→1。晃动仅由绕轨上点的转角驱动；游标用三次贝塞尔绘制（非直线）。[member position] 恒为 [member offset_from_entity]。
## 游标晃动相位用单调时钟，并在 [method Node._physics_process] 中 [method CanvasItem.queue_redraw] 以保持连续动画。
## 根节点放在场景中便于在编辑器里调 [member offset_from_entity]、线宽与颜色等。
class_name ReloadProgressOverlay
extends Node2D

## 相对实体中心的偏移（通常为负 Y，在头顶上方）
@export var offset_from_entity: Vector2 = Vector2(0.0, -88.0)
## 横轨总宽度（两竖线内侧间距）
@export var track_width: float = 56.0
## 两侧竖线高度
@export var cap_height: float = 12.0
## 主线宽（像素，白色部分）
@export var line_width: float = 2.0
## 黑色描边比白线每侧多出多少像素（总描边厚度约 2*outline_extra）
@export var outline_extra: float = 1.25
## 线条颜色
@export var line_color: Color = Color(1.0, 1.0, 1.0, 0.98)
@export var outline_color: Color = Color(0.0, 0.0, 0.0, 0.92)
## 整体阴影偏移与颜色（先画一层半透明黑）
@export var shadow_offset: Vector2 = Vector2(1.5, 2.25)
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.42)

@export_group("卡壳效果")
## 卡壳时游标颜色（红色）
@export var jam_cursor_color: Color = Color(1.0, 0.12, 0.08, 1.0)
## 卡壳时游标最大转角（度，绕轨上锚点来回摆动）
@export var jam_cursor_rotation_max_deg: float = 22.0
## 卡壳时转角变化基础频率（次/秒）；多谐波叠加使摆动不规则
@export var jam_shake_frequency: float = 18.0
## 卡壳贝塞尔游标：控制点相对弦线的最大侧向偏移 ≈ [member cap_height] * 该系数（0 则退化为直线）
@export var jam_cursor_bezier_bulge: float = 0.42

var _ammo: Node = null
var _is_jammed: bool = false
var _jam_cursor_pos01: float = 0.0


## 本匣已消耗/匣容（与 [method AmmoReloadComponent.get_magazine_consumed_ratio01] 一致），用于卡壳游标；换弹进度见 [method AmmoReloadComponent.get_reload_progress01]。
func _jam_cursor_consumed_ratio01() -> float:
	if _ammo == null:
		return 0.0
	var mx: int = _ammo.get_magazine_max()
	if mx <= 0:
		return 0.0
	return clampf(float(mx - _ammo.get_current_magazine()) / float(mx), 0.0, 1.0)


func setup(ammo: Node) -> void:
	if _ammo != null:
		if _ammo.reload_state_changed.is_connected(_on_reload_state_changed):
			_ammo.reload_state_changed.disconnect(_on_reload_state_changed)
		if _ammo.jam_state_changed.is_connected(_on_jam_state_changed):
			_ammo.jam_state_changed.disconnect(_on_jam_state_changed)
	_ammo = ammo
	_is_jammed = false
	_jam_cursor_pos01 = 0.0
	if _ammo != null:
		_ammo.reload_state_changed.connect(_on_reload_state_changed)
		_ammo.jam_state_changed.connect(_on_jam_state_changed)
		if _ammo.is_jam_waiting():
			_is_jammed = true
			_jam_cursor_pos01 = _jam_cursor_consumed_ratio01()
	visible = _ammo != null and (_ammo.is_reloading() or _is_jammed)
	z_as_relative = false
	z_index = 120
	set_physics_process(true)
	position = offset_from_entity


func _on_reload_state_changed(is_reloading: bool, _progress01: float) -> void:
	visible = is_reloading or _is_jammed
	position = offset_from_entity
	if is_reloading:
		queue_redraw()


func _on_jam_state_changed(is_jammed: bool, _fuse_progress01: float, _magazine_spent01: float) -> void:
	_is_jammed = is_jammed
	## 游标比例以弹药组件为准（已消耗/匣容），避免与 fuse 等参数混淆。
	_jam_cursor_pos01 = _jam_cursor_consumed_ratio01() if is_jammed else 0.0
	visible = is_jammed or (_ammo != null and _ammo.is_reloading())
	position = offset_from_entity
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _ammo == null:
		return
	if not _is_jammed and not _ammo.is_reloading():
		return
	queue_redraw()


func _draw() -> void:
	if _ammo == null:
		return
	if _is_jammed:
		_draw_jammed()
	elif _ammo.is_reloading():
		_draw_reloading()


func _draw_reloading() -> void:
	var p01: float = clampf(_ammo.get_reload_progress01(), 0.0, 1.0)
	_compute_geometry_and_draw(Vector2.ZERO, p01, line_color, outline_color, line_color, outline_color)


func _draw_jammed() -> void:
	_jam_cursor_pos01 = _jam_cursor_consumed_ratio01()
	var t_sec: float = float(Time.get_ticks_usec()) * 1e-6
	var rot: float = _jam_cursor_rotation_at(t_sec)
	var cursor_outline_col: Color = Color(jam_cursor_color.r * 0.25, 0.0, 0.0, outline_color.a)
	_compute_geometry_and_draw(
		Vector2.ZERO,
		_jam_cursor_pos01,
		line_color,
		outline_color,
		jam_cursor_color,
		cursor_outline_col,
		rot,
		jam_cursor_bezier_bulge,
	)


func _jam_cursor_rotation_at(time: float) -> float:
	var f: float = jam_shake_frequency
	var max_r: float = deg_to_rad(jam_cursor_rotation_max_deg)
	return sin(time * f * 0.83 * TAU) * max_r + sin(time * f * 1.19 * TAU) * max_r * 0.52


## 按给定原点与进度绘制三层（阴影/描边/填充），游标可独立设色；[param cursor_bezier_bulge] 为 0 时游标为弦上的退化贝塞尔（直线）。
func _compute_geometry_and_draw(
	origin: Vector2,
	p01: float,
	track_fill_col: Color,
	track_out_col: Color,
	cursor_fill_col: Color,
	cursor_out_col: Color,
	cursor_rotation_rad: float = 0.0,
	cursor_bezier_bulge: float = 0.0,
) -> void:
	var hw: float = track_width * 0.5
	var ch: float = cap_height * 0.5
	var x_l: float = -hw
	var x_r: float = hw
	var x_p: float = lerpf(x_l, x_r, p01)
	var o: float = maxf(0.0, outline_extra)
	var w_fill: float = maxf(0.5, line_width)
	var w_outline: float = w_fill + o * 2.0
	# 阴影层（统一深色，游标阴影也用 shadow_color）
	_draw_bracket_bar_flat(origin + shadow_offset, x_l, x_r, ch, x_p, w_outline * 0.85, shadow_color, shadow_color, cursor_rotation_rad, cursor_bezier_bulge)
	# 描边层
	_draw_bracket_bar_flat(origin, x_l, x_r, ch, x_p, w_outline, track_out_col, cursor_out_col, cursor_rotation_rad, cursor_bezier_bulge)
	# 填充层
	_draw_bracket_bar_flat(origin, x_l, x_r, ch, x_p, w_fill, track_fill_col, cursor_fill_col, cursor_rotation_rad, cursor_bezier_bulge)


## 绘制轨道（横线 + 两侧竖线 + 游标）；游标为三次贝塞尔，端点由转角决定，控制点侧向偏移由 [param cursor_bezier_bulge] 与转角共同决定。
func _draw_bracket_bar_flat(
	o: Vector2,
	x_l: float,
	x_r: float,
	ch: float,
	x_p: float,
	width: float,
	col: Color,
	cursor_col: Color,
	cursor_rotation_rad: float = 0.0,
	cursor_bezier_bulge: float = 0.0,
) -> void:
	# 中间横线
	draw_line(o + Vector2(x_l, 0.0), o + Vector2(x_r, 0.0), col, width)
	# 左、右竖线（中括号两竖）
	draw_line(o + Vector2(x_l, -ch), o + Vector2(x_l, ch), col, width)
	draw_line(o + Vector2(x_r, -ch), o + Vector2(x_r, ch), col, width)
	_draw_cursor_bezier(o, x_p, ch, width, cursor_col, cursor_rotation_rad, cursor_bezier_bulge)


## 游标：端点 = 过轨上锚点的旋转线段；[param bulge_scale] > 0 时控制点在法向偏出形成弯弧（幅度随 [param rotation_rad] 变化）。
func _draw_cursor_bezier(
	o: Vector2,
	x_p: float,
	ch: float,
	width: float,
	cursor_col: Color,
	rotation_rad: float,
	bulge_scale: float,
) -> void:
	var pivot: Vector2 = o + Vector2(x_p, 0.0)
	var p1: Vector2 = pivot + Vector2(0.0, -ch).rotated(rotation_rad)
	var p4: Vector2 = pivot + Vector2(0.0, ch).rotated(rotation_rad)
	var chord: Vector2 = p4 - p1
	var len_sq: float = chord.length_squared()
	if len_sq < 1e-8:
		return
	var perp: Vector2 = Vector2(-chord.y, chord.x) * (1.0 / sqrt(len_sq))
	var p2: Vector2 = p1 + chord * (1.0 / 3.0)
	var p3: Vector2 = p1 + chord * (2.0 / 3.0)
	if bulge_scale > 0.0001:
		var side: float = ch * bulge_scale * sin(rotation_rad * 2.15)
		p2 += perp * side
		p3 -= perp * (side * 0.62)
	_draw_cubic_bezier_polyline(p1, p2, p3, p4, width, cursor_col)


## Godot 4 的 [CanvasItem] 无 [method draw_bezier_curve]，用三次贝塞尔采样后 [method CanvasItem.draw_polyline] 描边。
func _draw_cubic_bezier_polyline(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, w: float, col: Color) -> void:
	const STEPS: int = 24
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(STEPS + 1)
	for i in range(STEPS + 1):
		var t: float = float(i) / float(STEPS)
		var u: float = 1.0 - t
		pts[i] = u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3
	draw_polyline(pts, col, w, false)
