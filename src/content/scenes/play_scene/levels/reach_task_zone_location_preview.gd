@tool
## 任务到达点：地面为椭圆波纹「任务地点指示环」；**到达判定半径**仅由 [method gameplay_reach_radius_from_ring_exports] 根据 [member 任务地点环横向半径] / [member 任务地点环纵向半径] 与 [member _RUNTIME_WALK_RING_DRAW_SCALE] 推导，无单独圆形描边分组。
## [br]运行时由 [ReachTaskZoneVisuals] 实例化；停留秒数与 [LevelTaskManager] 的 [code]DEFAULT_REACH_STAY_SECONDS[/code] 一致（不再读任务 JSON）。
## [br]编辑器内头顶倒计时预览使用同一常量。
## [br]关卡坐标仍以任务表 [code]param_1_x / param_1_y[/code] 为准。
class_name ReachTaskZoneLocationPreview
extends Node2D

## 与 [member DroppedItemEntity.走向拾取环游戏里绘制缩放] 默认一致；乘在椭圆环半轴与线宽上，并与 [method gameplay_reach_radius_from_ring_exports] 使用同一系数。
const _RUNTIME_WALK_RING_DRAW_SCALE: float = 0.58


## 与 [LevelTaskManager] 到达判定、[member _zone_radius]（运行时由管理器下发同一数值）一致：取环半轴较大者再乘 [member _RUNTIME_WALK_RING_DRAW_SCALE]。
static func gameplay_reach_radius_from_ring_exports(ring_rx: float, ring_ry: float) -> float:
	var gmul: float = maxf(0.05, _RUNTIME_WALK_RING_DRAW_SCALE)
	return maxf(1.0, maxf(ring_rx, ring_ry) * gmul)

var _zone_radius: float = 80.0
var _stay_elapsed: float = 0.0
var _stay_required: float = 1.0
var _player_inside: bool = false

var _walk_ring: _TaskLocationStyleRing
var _head_layer: _HeadCountdownLayer

@export_group("任务地点指示环")
@export var 任务地点环横向半径: float = 30.0
@export var 任务地点环纵向半径: float = 14.0
@export var 任务地点环旋转弧度: float = 0.0
@export var 任务地点环中心偏移: Vector2 = Vector2.ZERO
@export var 任务地点环分段数: int = 56
@export var 任务地点环线宽: float = 2.5
@export var 任务地点环波纹周数: float = 6.0
@export var 任务地点环波纹截断阈值: float = 0.38
@export var 任务地点环流动速度: float = 0.35
@export var 任务地点环高亮色: Color = Color(1.0, 0.78, 0.2, 0.88)
## 波纹暗段颜色。与 [member 任务地点环高亮色] 插值形成流动对比。
@export var 任务地点环暗色: Color = Color(1.0, 0.78, 0.2, 0.22)

@export_group("头顶圆形倒计时")
@export var 计时环半径: float = 14.0
## 计时环中心相对任务点中心向上偏移（像素），实际 Y 为 [code]-_zone_radius - 本值[/code]（会随任务圈半径比例缩放）。
@export var 计时环高出圈顶: float = 26.0
@export var 计时轨道色: Color = Color(0.12, 0.14, 0.18, 0.75)
@export var 计时进度色: Color = Color(0.35, 0.98, 0.62, 0.95)
@export var 计时环线宽: float = 3.0
@export var 计时轨道分段数: int = 48
@export var 计时进度最小分段: int = 8

var _编辑器始终显示倒计时完整预览: bool = true
## 编辑器：**开启**时模拟「在圈内」并绘制绿色进度弧（停留时长与 [code]LevelTaskManager.DEFAULT_REACH_STAY_SECONDS[/code] 一致）；**关闭**时只画灰色轨道。运行时仍只看真实玩家是否在圈内。
@export var 编辑器始终显示倒计时完整预览: bool = true:
	get:
		return _编辑器始终显示倒计时完整预览
	set(v):
		if _编辑器始终显示倒计时完整预览 == v:
			return
		_编辑器始终显示倒计时完整预览 = v
		if Engine.is_editor_hint():
			_player_inside = v
			_queue_head_redraw()


func _ready() -> void:
	_ensure_visual_nodes()
	if Engine.is_editor_hint():
		set_process(true)
		_apply_editor_stay_from_level_task_defaults()
		_apply_editor_preview_drive_no_db()
	else:
		set_process(false)
	_refresh_walk_ring_process()
	_queue_walk_redraw()
	_queue_head_redraw()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	_apply_editor_preview_drive_no_db()
	_refresh_walk_ring_process()
	_queue_walk_redraw()
	_queue_head_redraw()


func _apply_editor_preview_drive_no_db() -> void:
	if not Engine.is_editor_hint():
		return
	_zone_radius = gameplay_reach_radius_from_ring_exports(任务地点环横向半径, 任务地点环纵向半径)
	_player_inside = 编辑器始终显示倒计时完整预览


func _apply_editor_stay_from_level_task_defaults() -> void:
	if not Engine.is_editor_hint():
		return
	var stay: float = LevelTaskManager.DEFAULT_REACH_STAY_SECONDS
	_stay_required = maxf(0.001, stay)
	_stay_elapsed = clampf(stay * 0.35, 0.0, stay - 1e-4)


func apply_state(z: Dictionary) -> void:
	var c: Variant = z.get("center", Vector2.ZERO)
	global_position = (c as Vector2) if c is Vector2 else Vector2.ZERO
	var r_in: float = _to_f(z.get("radius", 0.0), 0.0)
	if r_in <= 0.0:
		_zone_radius = gameplay_reach_radius_from_ring_exports(任务地点环横向半径, 任务地点环纵向半径)
	else:
		_zone_radius = maxf(1.0, r_in)
	_stay_elapsed = _to_f(z.get("stay_elapsed", 0.0), 0.0)
	_stay_required = _to_f(z.get("stay_required", 1.0), 1.0)
	_player_inside = bool(z.get("player_inside", false))
	_refresh_walk_ring_process()
	_queue_walk_redraw()
	_queue_head_redraw()


func _refresh_walk_ring_process() -> void:
	if _walk_ring == null:
		return
	if Engine.is_editor_hint():
		_walk_ring.set_process(true)
	else:
		_walk_ring.set_process(visible)


func _queue_walk_redraw() -> void:
	if _walk_ring != null:
		_walk_ring.queue_redraw()


func _queue_head_redraw() -> void:
	if _head_layer != null:
		_head_layer.queue_redraw()


func _to_f(v: Variant, default_value: float) -> float:
	match typeof(v):
		TYPE_FLOAT:
			return v
		TYPE_INT:
			return float(v)
	return default_value


func _ensure_visual_nodes() -> void:
	if _walk_ring == null:
		var wr := _TaskLocationStyleRing.new()
		wr.name = "TaskLocationStyleRing"
		wr.z_index = 0
		wr.host = self
		add_child(wr)
		_walk_ring = wr
	if _head_layer == null:
		var layer := _HeadCountdownLayer.new()
		layer.name = "HeadCountdown"
		layer.z_index = 6
		layer.host = self
		add_child(layer)
		_head_layer = layer
	_refresh_walk_ring_process()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_refresh_walk_ring_process()


class _TaskLocationStyleRing extends Node2D:
	var host: ReachTaskZoneLocationPreview

	func _ready() -> void:
		set_process(true)


	func _process(_delta: float) -> void:
		queue_redraw()


	func _draw() -> void:
		if host == null or not is_visible_in_tree():
			return
		var h: ReachTaskZoneLocationPreview = host
		var rx: float = h.任务地点环横向半径
		var ry: float = h.任务地点环纵向半径
		var rot: float = h.任务地点环旋转弧度
		var segments: int = h.任务地点环分段数
		var line_w: float = h.任务地点环线宽
		var wave_cycles: float = h.任务地点环波纹周数
		var wave_cutoff: float = h.任务地点环波纹截断阈值
		var spin: float = h.任务地点环流动速度
		var col_bright: Color = h.任务地点环高亮色
		var col_dim: Color = h.任务地点环暗色
		var center_off: Vector2 = h.任务地点环中心偏移

		var gmul: float = maxf(0.05, _RUNTIME_WALK_RING_DRAW_SCALE)
		rx *= gmul
		ry *= gmul
		line_w *= gmul
		center_off *= gmul

		segments = clampi(segments, 8, 256)
		var t: float = float(Time.get_ticks_msec()) * 0.0025
		var phase: float = t * spin

		for i: int in range(segments):
			var theta0: float = TAU * float(i) / float(segments) + phase
			var theta1: float = TAU * float(i + 1) / float(segments) + phase
			var mid: float = (theta0 + theta1) * 0.5
			var wave: float = 0.5 + 0.5 * sin(mid * wave_cycles - t * 4.5)
			if wave < wave_cutoff:
				continue
			var p0: Vector2 = Vector2(cos(theta0) * rx, sin(theta0) * ry).rotated(rot) + center_off
			var p1: Vector2 = Vector2(cos(theta1) * rx, sin(theta1) * ry).rotated(rot) + center_off
			var col: Color = col_dim.lerp(col_bright, wave)
			draw_line(p0, p1, col, line_w, true)


class _HeadCountdownLayer extends Node2D:
	var host: ReachTaskZoneLocationPreview

	func _draw() -> void:
		if host == null:
			return
		var h: ReachTaskZoneLocationPreview = host
		# 头顶计时环仅在到达判定圈内绘制，离开即隐藏。
		if not h._player_inside:
			return

		var ref_scale: float = maxf(0.15, h._zone_radius / 80.0)
		var ring_r: float = h.计时环半径 * ref_scale
		var ring_off := Vector2(0.0, -h._zone_radius - h.计时环高出圈顶)
		var track_segs: int = clampi(h.计时轨道分段数, 12, 96)
		var lw: float = maxf(0.5, h.计时环线宽 * ref_scale)
		draw_arc(ring_off, ring_r, 0.0, TAU, track_segs, h.计时轨道色, lw, true)

		if h._stay_required <= 0.0001:
			return

		var ratio: float = clampf(h._stay_elapsed / h._stay_required, 0.0, 1.0)
		if ratio <= 0.001:
			return

		var seg: int = maxi(h.计时进度最小分段, ceili(40.0 * ratio))
		var start_a: float = -PI * 0.5
		var end_a: float = start_a + TAU * ratio
		draw_arc(ring_off, ring_r, start_a, end_a, seg, h.计时进度色, lw, true)
