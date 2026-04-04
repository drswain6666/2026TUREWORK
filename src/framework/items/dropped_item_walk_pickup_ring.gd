@tool
## 走向拾取时的脚下指示环：从父节点 [DroppedItemEntity] 读取椭圆与样式；编辑器中可预览。
class_name DroppedItemWalkPickupRing
extends Node2D

var _编辑器显示走向拾取环: bool = true

@export_group("编辑器")
## 在编辑 [code]dropped_item.tscn[/code] 时，是否在 2D 视口中绘制走向拾取椭圆（便于调整形状与颜色）。关闭后仅在游戏中右键走向该掉落物时才会画环。
@export var 编辑器显示走向拾取环: bool = true:
	get:
		return _编辑器显示走向拾取环
	set(v):
		if _编辑器显示走向拾取环 == v:
			return
		_编辑器显示走向拾取环 = v
		queue_redraw()

var _active: bool = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		set_process(false)


func set_ring_active(active: bool) -> void:
	_active = active
	if not Engine.is_editor_hint():
		set_process(active)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _parent_drop() -> DroppedItemEntity:
	var p: Node = get_parent()
	return p as DroppedItemEntity


func _should_draw() -> bool:
	if _active:
		return true
	return Engine.is_editor_hint() and 编辑器显示走向拾取环


func _draw() -> void:
	if not _should_draw():
		return
	var drop: DroppedItemEntity = _parent_drop()
	var rx: float = 30.0
	var ry: float = 14.0
	var rot: float = 0.0
	var segments: int = 56
	var line_w: float = 2.5
	var wave_cycles: float = 6.0
	var wave_cutoff: float = 0.38
	var spin: float = 0.35
	var col_bright: Color = Color(1.0, 0.78, 0.2, 0.88)
	var col_dim: Color = Color(1.0, 0.78, 0.2, 0.22)
	var center_off: Vector2 = Vector2.ZERO
	if drop:
		rx = drop.拾取环横向半径
		ry = drop.拾取环纵向半径
		rot = drop.拾取环旋转弧度
		center_off = drop.拾取环中心偏移
		segments = drop.拾取环分段数
		line_w = drop.拾取环线宽
		wave_cycles = drop.拾取环波纹周数
		wave_cutoff = drop.拾取环波纹截断阈值
		spin = drop.拾取环流动速度
		col_bright = drop.拾取环高亮色
		col_dim = drop.拾取环暗色

	if drop and not Engine.is_editor_hint():
		var gmul: float = maxf(0.05, drop.走向拾取环游戏里绘制缩放)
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
