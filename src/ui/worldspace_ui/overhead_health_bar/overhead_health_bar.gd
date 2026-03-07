## 头顶血条 (Overhead Health Bar)
## 基于 HealthBar 扩展：支持分格显示与按血量百分比动态变色。
class_name OverheadHealthBar
extends HealthBar

@export_group("头顶血条")
## 分格覆盖层（放在 Background 下）
@export var segment_overlay: Control
## 分割线颜色
@export var segment_line_color: Color = Color(0.05, 0.05, 0.05, 0.9)
## 分割线宽度
@export var segment_line_width: float = 1.0

@export_group("颜色阈值")
## >60% 绿色
@export var color_green: Color = Color(0.2, 0.8, 0.2, 1.0)
## 35%~60% 黄色
@export var color_yellow: Color = Color(0.9, 0.8, 0.2, 1.0)
## 15%~35% 褐色
@export var color_brown: Color = Color(0.56, 0.38, 0.22, 1.0)
## <=15% 红色
@export var color_red: Color = Color(0.85, 0.2, 0.2, 1.0)

## 当前分格数
var _segment_count: int = 1


func _ready() -> void:
	super._ready()
	# 头顶条默认不显示数字文本
	if health_label:
		health_label.visible = false
	_update_health_color()
	_rebuild_segments()


## 设置分格数（最小为1）
func set_segment_count(count: int) -> void:
	_segment_count = max(1, count)
	_rebuild_segments()


## 重写：每次血量变化时同步更新颜色
func set_health(current: float, max_hp: float = -1.0) -> void:
	super.set_health(current, max_hp)
	_update_health_color()


## 重写：最大血量变化后同步更新颜色（例如重生/Buff）
func set_max_health(value: float) -> void:
	super.set_max_health(value)
	_update_health_color()


func _on_resized() -> void:
	super._on_resized()
	_rebuild_segments()


func _update_health_color() -> void:
	if not health_fill:
		return
	var ratio: float = _current_health / _max_health if _max_health > 0.0 else 0.0
	if ratio > 0.60:
		health_fill.color = color_green
	elif ratio > 0.35:
		health_fill.color = color_yellow
	elif ratio > 0.15:
		health_fill.color = color_brown
	else:
		health_fill.color = color_red


func _rebuild_segments() -> void:
	if not segment_overlay:
		return

	for child in segment_overlay.get_children():
		child.queue_free()

	if _segment_count <= 1:
		return

	var total_width: float = segment_overlay.size.x
	if total_width <= 0.0:
		return

	for i in range(1, _segment_count):
		var line := ColorRect.new()
		line.color = segment_line_color
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.position = Vector2((total_width * i) / _segment_count - segment_line_width * 0.5, 0.0)
		line.size = Vector2(segment_line_width, segment_overlay.size.y)
		segment_overlay.add_child(line)
