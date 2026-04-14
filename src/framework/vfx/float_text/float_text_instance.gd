## 飘字实例 (Float Text Instance)
##
## 单个飘字效果的运行时实例。
## [br]使用 AnimationPlayer 播放动画效果，动画结束后自动销毁。
class_name FloatTextInstance
extends Node2D

## 动画播放完毕信号
signal finished

## Label 节点引用
@onready var label: Label = $AnimOffset/Label
## 与位移同层的节点；淡入淡出只改此处 [code]modulate.a[/code]，避免动画覆盖 [code]Label[/code] 的色相（见场景内轨道）。
@onready var anim_offset: Node2D = $AnimOffset

## AnimationPlayer 节点引用
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## 默认动画名称
const DEFAULT_ANIMATION := "bounce_up"
var _animation_speed_scale: float = 1.0

## 仅用于「子弹不足 / 备弹不足」等弹药提示：独立 [LabelSettings]（白字 + 红描边），与全局 [Theme] 分离。
const _AMMO_TIP_LABEL_SETTINGS: LabelSettings = preload("res://src/framework/vfx/float_text/float_text_ammo_tip_label_settings.tres")


func _ready() -> void:
	if animation_player:
		animation_player.animation_finished.connect(_on_animation_finished)
		animation_player.speed_scale = _animation_speed_scale


func set_animation_speed_scale(speed_scale: float) -> void:
	_animation_speed_scale = clampf(speed_scale, 0.05, 4.0)
	if animation_player:
		animation_player.speed_scale = _animation_speed_scale


## 由 [FloatText] 在 [method Node.add_child] 之后 [code]call_deferred[/code] 调用，确保本节点与子节点已 [code]_ready[/code] 后再 [method setup]/[method play]。
func begin_float_show(text: String, animation: String) -> void:
	setup(text)
	play(animation)


func _apply_ammo_tip_label_settings(requested_font_size: int, outline_color: Color) -> void:
	var ls: LabelSettings = _AMMO_TIP_LABEL_SETTINGS.duplicate(true) as LabelSettings
	if requested_font_size > 0:
		ls.font_size = requested_font_size
	ls.font_color = Color.WHITE
	ls.outline_color = outline_color
	label.label_settings = ls


## 配置飘字内容
## [br][br]
## @param text 显示的文本
## @param color 文字颜色（可选）
## @param font_size 字体大小（可选，0 表示使用默认）
## @param danger_white_outline 为 true 时使用弹药专用 [LabelSettings]：白字 + [param color] 描边（默认红），不读不写共享 Theme。
func setup(text: String, color: Color = Color.WHITE, font_size: int = 0, danger_white_outline: bool = false) -> void:
	if not label:
		await ready
	if not anim_offset:
		await ready

	label.text = text

	if danger_white_outline:
		_apply_ammo_tip_label_settings(font_size, color)
		label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		label.label_settings = null
		label.modulate = color

	anim_offset.modulate = Color(1.0, 1.0, 1.0, 1.0)

	## 动态字号：非 danger 路径走 Theme 覆盖；danger 路径字号已在 LabelSettings 内。
	if not danger_white_outline:
		if font_size > 0:
			label.add_theme_font_size_override("font_size", font_size)
		elif label.has_theme_font_size_override("font_size"):
			label.remove_theme_font_size_override("font_size")
	elif label.has_theme_font_size_override("font_size"):
		label.remove_theme_font_size_override("font_size")


## 播放飘字动画
## [br][br]
## @param anim_name 动画名称（留空使用默认动画）
func play(anim_name: String = "") -> void:
	if not animation_player:
		await ready
	animation_player.speed_scale = _animation_speed_scale

	if anim_offset:
		anim_offset.modulate = Color(1.0, 1.0, 1.0, 1.0)

	# 让 Label 居中于父节点原点（在动画播放前）
	_center_label()

	var animation := anim_name if anim_name != "" else DEFAULT_ANIMATION

	if animation_player.has_animation(animation):
		animation_player.play(animation)
	else:
		# 如果指定动画不存在，使用默认动画
		if animation_player.has_animation(DEFAULT_ANIMATION):
			animation_player.play(DEFAULT_ANIMATION)
		else:
			# 都没有则使用 Tween 作为后备
			_play_fallback_animation()


## 将 Label 居中于父节点原点
func _center_label() -> void:
	if not label:
		return
	# 设置 Label 位置使其中心在 (0, 0)
	label.position = -label.size / 2.0
	# 设置 pivot_offset 使缩放从中心进行
	label.pivot_offset = label.size / 2.0


## 后备动画（当 AnimationPlayer 不可用时）
func _play_fallback_animation() -> void:
	if anim_offset:
		anim_offset.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var duration_scale: float = 1.0 / maxf(_animation_speed_scale, 0.05)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 30.0, 0.8 * duration_scale).set_ease(Tween.EASE_OUT)
	var fade_target: CanvasItem = label
	if anim_offset != null:
		fade_target = anim_offset
	tween.tween_property(fade_target, "modulate:a", 0.0, 0.4 * duration_scale).set_delay(0.4 * duration_scale)
	tween.chain().tween_callback(_on_animation_finished.bind(""))


func _on_animation_finished(_anim_name: String) -> void:
	finished.emit()
	queue_free()
