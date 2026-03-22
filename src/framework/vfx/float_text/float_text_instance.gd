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

## AnimationPlayer 节点引用
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## 默认动画名称
const DEFAULT_ANIMATION := "bounce_up"


func _ready() -> void:
	if animation_player:
		animation_player.animation_finished.connect(_on_animation_finished)


## 配置飘字内容
## [br][br]
## @param text 显示的文本
## @param color 文字颜色（可选）
## @param font_size 字体大小（可选，0 表示使用默认）
func setup(text: String, color: Color = Color.WHITE, font_size: int = 0) -> void:
	if not label:
		await ready
	
	label.text = text
	label.modulate = color

	## 动态字号：飘字为项目允许的少数场景，可用 Theme 字号覆盖（见 docs/ui_theme_guidelines.md）。
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	elif label.has_theme_font_size_override("font_size"):
		label.remove_theme_font_size_override("font_size")


## 播放飘字动画
## [br][br]
## @param anim_name 动画名称（留空使用默认动画）
func play(anim_name: String = "") -> void:
	if not animation_player:
		await ready
	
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
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 30.0, 0.8).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.4)
	tween.chain().tween_callback(_on_animation_finished.bind(""))


func _on_animation_finished(_anim_name: String) -> void:
	finished.emit()
	queue_free()
