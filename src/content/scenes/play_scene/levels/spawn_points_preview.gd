## 刷怪点预览 (Editor Only)
##
## 在编辑器中可视化 LevelWaveConfig 里的手动刷怪点。
@tool
class_name SpawnPointsPreview
extends Node2D

## EnemyWaveManager 节点路径（用于读取 level_wave_config）
@export var wave_manager_path: NodePath = NodePath("../EnemyWaveManager")
## 预览圆点半径
@export var point_radius: float = 14.0
## 圆点颜色
@export var point_color: Color = Color(0.2, 1.0, 0.3, 0.85)
## 标签文字颜色
@export var text_color: Color = Color(1.0, 1.0, 1.0, 1.0)

var _cached_points: Array[Vector2] = []
var _cached_ids: PackedStringArray = PackedStringArray()


## 编辑器模式下启用实时刷新；运行时自动隐藏。
func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(true)
	else:
		visible = false
		set_process(false)


## 编辑器每帧刷新缓存并重绘。
func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	_refresh_cached_points()
	queue_redraw()


## 从 level_wave_config 读取 configured_spawn_points 并缓存。
func _refresh_cached_points() -> void:
	_cached_points.clear()
	_cached_ids.clear()

	var wm: Node = get_node_or_null(wave_manager_path)
	if not wm or not ("level_wave_config" in wm):
		return
	var level_cfg: Resource = wm.level_wave_config
	if not level_cfg:
		return
	if not ("configured_spawn_points" in level_cfg):
		return

	var points: Array = level_cfg.configured_spawn_points
	for point_res: Variant in points:
		if point_res is Resource:
			var point_cfg: Resource = point_res as Resource
			if "point_id" in point_cfg and "position" in point_cfg:
				_cached_ids.append(str(point_cfg.point_id))
				_cached_points.append(point_cfg.position)


## 绘制预览点（圆点+十字）与 point_id 标签。
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = ThemeDB.fallback_font_size
	for i: int in range(_cached_points.size()):
		var pos: Vector2 = to_local(_cached_points[i])
		draw_circle(pos, point_radius, point_color)
		draw_line(pos + Vector2(-point_radius, 0), pos + Vector2(point_radius, 0), Color.BLACK, 2.0)
		draw_line(pos + Vector2(0, -point_radius), pos + Vector2(0, point_radius), Color.BLACK, 2.0)
		if font:
			draw_string(font, pos + Vector2(point_radius + 6.0, 6.0), _cached_ids[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, text_color)
