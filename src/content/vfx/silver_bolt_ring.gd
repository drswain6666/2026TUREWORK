## 圣银弩箭环形标记
##
## 薇恩 W 等在敌人脚底显示的环形光环；无贴图，由代码绘制椭圆轮廓（父节点缩放负责俯视角压扁）。
extends Node2D

## 本地空间圆半径（像素）
@export var ring_radius: float = 26.0

## 描边粗细
@export var line_width: float = 3.0

## 圆弧分段数
@export var arc_segments: int = 48

## 是否启用脉动动画
@export var enable_pulse: bool = false

## 脉动速度
@export var pulse_speed: float = 2.0

## 脉动幅度
@export var pulse_amount: float = 0.05

## 颜色调制
@export var tint_color: Color = Color(0.8, 0.9, 1.0, 1.0)

## 是否使用叠加混合模式
@export var use_additive_blend: bool = false

var _time: float = 0.0
var _base_scale: Vector2 = Vector2.ZERO
var _additive_material: CanvasItemMaterial = null


func _ready() -> void:
	_base_scale = scale
	if use_additive_blend:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _additive_material
	modulate = tint_color
	queue_redraw()


func _process(delta: float) -> void:
	if not enable_pulse or _base_scale == Vector2.ZERO:
		return
	_time += delta * pulse_speed
	var pulse: float = 1.0 + sin(_time) * pulse_amount
	scale = _base_scale * pulse


func _draw() -> void:
	var c: Color = Color.WHITE
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, arc_segments, c, line_width, true)
