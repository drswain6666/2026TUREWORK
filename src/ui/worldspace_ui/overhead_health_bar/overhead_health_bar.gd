## 头顶血条 (Overhead Health Bar)
## 基于 HealthBar 扩展：支持分格显示与按血量百分比动态变色。
class_name OverheadHealthBar
extends HealthBar

@export_group("头顶血条")
## 分格覆盖层（放在 Background 下）
@export var segment_overlay: Control
## 护盾分格覆盖层（放在 Shield Background 下）
@export var shield_segment_overlay: Control
## 能量分格覆盖层（放在 Energy Background 下）
@export var energy_segment_overlay: Control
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
## 当前护盾分格数
var _shield_segment_count: int = 1
## 当前能量分格数
var _energy_segment_count: int = 1
## 缓存节点：护盾行容器
var _shield_border: Control = null
## 缓存节点：生命行容器
var _health_border: Control = null
## 缓存节点：能量行容器
var _energy_border: Control = null
## 缓存生命行默认上边距（双行模式）
var _default_health_top: float = 0.0
## 缓存生命行默认下边距（双行模式）
var _default_health_bottom: float = 0.0
## 缓存能量行默认上边距（双行模式）
var _default_energy_top: float = 0.0
## 缓存能量行默认下边距（双行模式）
var _default_energy_bottom: float = 0.0


func _ready() -> void:
	super._ready()
	_cache_row_nodes()
	# 头顶条默认不显示数字文本
	if health_label:
		health_label.visible = false
	_update_health_color()
	# 默认规则：护盾上限为 0 时，隐藏护盾行
	_update_shield_row_visibility()
	_update_energy_row_visibility()
	_rebuild_segments()
	_rebuild_shield_segments()
	_rebuild_energy_segments()


## 设置分格数（最小为1）
func set_segment_count(count: int) -> void:
	var next_count: int = maxi(1, count)
	if _segment_count == next_count:
		return
	_segment_count = next_count
	_rebuild_segments()


## 设置护盾分格数（最小为1）
func set_shield_segment_count(count: int) -> void:
	var next_count: int = maxi(1, count)
	if _shield_segment_count == next_count:
		return
	_shield_segment_count = next_count
	_rebuild_shield_segments()


## 设置能量分格数（最小为1）
func set_energy_segment_count(count: int) -> void:
	var next_count: int = maxi(1, count)
	if _energy_segment_count == next_count:
		return
	_energy_segment_count = next_count
	_rebuild_energy_segments()


## 重写：每次血量变化时同步更新颜色
func set_health(current: float, max_hp: float = -1.0) -> void:
	super.set_health(current, max_hp)
	_update_health_color()


## 重写：护盾变化时同步更新分格显示
func set_shield(current_shield: float, reference_max: float = -1.0) -> void:
	super.set_shield(current_shield, reference_max)
	_update_shield_row_visibility()


## 重写：能量变化时同步更新行显隐
func set_energy(current_energy: float, reference_max: float = -1.0) -> void:
	super.set_energy(current_energy, reference_max)
	_update_energy_row_visibility()


## 重写：最大血量变化后同步更新颜色（例如重生/Buff）
func set_max_health(value: float) -> void:
	super.set_max_health(value)
	_update_health_color()


func _on_resized() -> void:
	super._on_resized()
	_rebuild_segments()
	_rebuild_shield_segments()
	_rebuild_energy_segments()


## 手动设置护盾行是否显示（供组件层按需调用）
func set_shield_row_visible(should_show: bool) -> void:
	_set_shield_row_visible(should_show)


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


func _clear_overlay_children_immediate(overlay: Control) -> void:
	if overlay == null:
		return
	while overlay.get_child_count() > 0:
		var ch: Node = overlay.get_child(0)
		overlay.remove_child(ch)
		ch.free()


func _rebuild_segments() -> void:
	if not segment_overlay:
		return

	# 必须用即时移除：同帧内多次 [method set_segment_count]/[method _on_resized] 时 [method queue_free] 尚未生效，
	# [method get_children] 仍含旧节点，会与新分割线叠在一起，子节点数指数增长（Profiler 上单帧数百 ms）。
	_clear_overlay_children_immediate(segment_overlay)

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


func _rebuild_shield_segments() -> void:
	if not shield_segment_overlay:
		return

	_clear_overlay_children_immediate(shield_segment_overlay)

	if _shield_segment_count <= 1:
		return

	var total_width: float = shield_segment_overlay.size.x
	if total_width <= 0.0:
		return

	for i in range(1, _shield_segment_count):
		var line := ColorRect.new()
		line.color = segment_line_color
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.position = Vector2((total_width * i) / _shield_segment_count - segment_line_width * 0.5, 0.0)
		line.size = Vector2(segment_line_width, shield_segment_overlay.size.y)
		shield_segment_overlay.add_child(line)


func _rebuild_energy_segments() -> void:
	if not energy_segment_overlay:
		return

	_clear_overlay_children_immediate(energy_segment_overlay)

	if _energy_segment_count <= 1:
		return

	var total_width: float = energy_segment_overlay.size.x
	if total_width <= 0.0:
		return

	for i in range(1, _energy_segment_count):
		var line := ColorRect.new()
		line.color = segment_line_color
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.position = Vector2((total_width * i) / _energy_segment_count - segment_line_width * 0.5, 0.0)
		line.size = Vector2(segment_line_width, energy_segment_overlay.size.y)
		energy_segment_overlay.add_child(line)


func _cache_row_nodes() -> void:
	_shield_border = get_node_or_null("ShieldBorder") as Control
	_health_border = get_node_or_null("HealthBorder") as Control
	_energy_border = get_node_or_null("EnergyBorder") as Control
	if _health_border:
		_default_health_top = _health_border.offset_top
		_default_health_bottom = _health_border.offset_bottom
	if _energy_border:
		_default_energy_top = _energy_border.offset_top
		_default_energy_bottom = _energy_border.offset_bottom


func _update_shield_row_visibility() -> void:
	# 以护盾容量为主判断；有临时护盾时 current 也可触发显示。
	var has_shield_capacity: bool = _shield_reference_max > 0.0 or _current_shield > 0.0
	_set_shield_row_visible(has_shield_capacity)


func _update_energy_row_visibility() -> void:
	# 仅在存在能量容量时显示能量行（怪物配置为 0 时不显示）。
	var has_energy_capacity: bool = _energy_reference_max > 0.0 or _current_energy > 0.0
	_set_energy_row_visible(has_energy_capacity)


func _set_shield_row_visible(should_show: bool) -> void:
	if not _health_border:
		return
	if _shield_border:
		_shield_border.visible = should_show

	_apply_row_layout()


func _set_energy_row_visible(should_show: bool) -> void:
	if _energy_border:
		_energy_border.visible = should_show
	_apply_row_layout()


func _apply_row_layout() -> void:
	if not _health_border:
		return

	var shift_top: float = 0.0
	if _shield_border and not _shield_border.visible:
		# 护盾行隐藏时，生命与能量整体上移，避免顶部空槽。
		shift_top = _default_health_top

	_health_border.offset_top = _default_health_top - shift_top
	_health_border.offset_bottom = _default_health_bottom - shift_top
	if _energy_border:
		_energy_border.offset_top = _default_energy_top - shift_top
		_energy_border.offset_bottom = _default_energy_bottom - shift_top
