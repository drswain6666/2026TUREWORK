## 头顶换弹进度条：两侧竖线（中括号感）+ 中间横线，进度为沿轨滑动的竖向游标；白线 + 黑描边 + 轻阴影。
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

var _ammo: Node = null


func setup(ammo: Node) -> void:
	if _ammo != null and _ammo.reload_state_changed.is_connected(_on_reload_state_changed):
		_ammo.reload_state_changed.disconnect(_on_reload_state_changed)
	_ammo = ammo
	if _ammo != null:
		_ammo.reload_state_changed.connect(_on_reload_state_changed)
	visible = _ammo.is_reloading()
	z_as_relative = false
	z_index = 120
	position = offset_from_entity


func _on_reload_state_changed(is_reloading: bool, _progress01: float) -> void:
	visible = is_reloading
	if is_reloading:
		queue_redraw()


func _process(_delta: float) -> void:
	if _ammo == null or not _ammo.is_reloading():
		return
	queue_redraw()


func _draw() -> void:
	if _ammo == null or not _ammo.is_reloading():
		return
	var p01: float = clampf(_ammo.get_reload_progress01(), 0.0, 1.0)
	var hw: float = track_width * 0.5
	var ch: float = cap_height * 0.5
	var x_l: float = -hw
	var x_r: float = hw
	var x_p: float = lerpf(x_l, x_r, p01)
	var o: float = maxf(0.0, outline_extra)
	var w_fill: float = maxf(0.5, line_width)
	var w_outline: float = w_fill + o * 2.0

	_draw_bracket_bar(Vector2.ZERO, x_l, x_r, ch, x_p, w_fill, w_outline, shadow_offset, shadow_color, outline_color, line_color)


## 先阴影层，再描边层，再白色填充（横轨 + 两侧竖线 + 游标）。
func _draw_bracket_bar(
	origin: Vector2,
	x_l: float,
	x_r: float,
	ch: float,
	x_p: float,
	w_fill: float,
	w_outline: float,
	sh_of: Vector2,
	sh_col: Color,
	out_col: Color,
	fill_col: Color,
) -> void:
	# 阴影
	_draw_bracket_bar_flat(origin + sh_of, x_l, x_r, ch, x_p, w_outline * 0.85, sh_col)
	# 实体
	_draw_bracket_bar_flat(origin, x_l, x_r, ch, x_p, w_outline, out_col)
	_draw_bracket_bar_flat(origin, x_l, x_r, ch, x_p, w_fill, fill_col)


func _draw_bracket_bar_flat(o: Vector2, x_l: float, x_r: float, ch: float, x_p: float, width: float, col: Color) -> void:
	var xl: Vector2 = o + Vector2(x_l, 0.0)
	var xr: Vector2 = o + Vector2(x_r, 0.0)
	# 中间横线
	draw_line(xl, xr, col, width)
	# 左、右竖线（中括号两竖）
	draw_line(o + Vector2(x_l, -ch), o + Vector2(x_l, ch), col, width)
	draw_line(o + Vector2(x_r, -ch), o + Vector2(x_r, ch), col, width)
	# 游标竖线
	draw_line(o + Vector2(x_p, -ch), o + Vector2(x_p, ch), col, width)
