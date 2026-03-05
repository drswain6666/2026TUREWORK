## 圣银弩箭环形标记
##
## 薇恩W技能的视觉标记，在敌人脚底显示的椭圆形光环。
## [br]使用 arcane_explode_s1_0.png 纹理，透视压缩由 StackedRingVisualEffect 控制。
extends Sprite2D

## 是否启用脉动动画
@export var enable_pulse: bool = false

## 脉动速度
@export var pulse_speed: float = 2.0

## 脉动幅度
@export var pulse_amount: float = 0.05

## 颜色调制（淡蓝色调）
@export var tint_color: Color = Color(0.8, 0.9, 1.0, 1.0)

## 是否使用叠加混合模式（效果更好）
@export var use_additive_blend: bool = false

var _time: float = 0.0
var _base_scale: Vector2 = Vector2.ZERO


func _ready() -> void:
	# 记录初始缩放（由 StackedRingVisualEffect 设置）
	_base_scale = scale
	
	# 设置混合模式（叠加效果更好）
	if use_additive_blend:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
	
	# 应用颜色调制
	modulate = tint_color


func _process(delta: float) -> void:
	if not enable_pulse or _base_scale == Vector2.ZERO:
		return
	
	_time += delta * pulse_speed
	var pulse := 1.0 + sin(_time) * pulse_amount
	
	# 在基础缩放上应用脉动
	scale = _base_scale * pulse
