## 飘字实例 (Float Text Instance)
##
## 单个飘字效果的运行时实例。
## [br]通过 AnimationPlayer 播放动画，动画结束后自动销毁。
## [br][br]
## [b]使用方式：[/b]
## [br]1. 实例化此场景
## [br]2. 调用 [method setup] 配置文本和颜色
## [br]3. 调用 [method play] 播放指定动画
## [br][br]
## [b]预设动画：[/b]
## [br]• float_up_fade - 上飘渐隐（经典）
## [br]• bounce_up - 弹跳上飘
## [br]• scale_pop - 弹出缩放消失
## [br]• shake_fade - 左右抖动消失
class_name FloatTextInstance
extends Node2D

## 动画播放完毕信号
signal finished

## Label 节点引用
@onready var label: Label = $Label

## AnimationPlayer 节点引用
@onready var anim_player: AnimationPlayer = $AnimationPlayer

## 默认动画名称
const DEFAULT_ANIMATION := "float_up_fade"


func _ready() -> void:
	# 连接动画完成信号
	if anim_player:
		anim_player.animation_finished.connect(_on_animation_finished)


## 配置飘字内容
## [br][br]
## @param text 显示的文本
## @param color 文字颜色（可选）
## @param font_size 字体大小（可选，0 表示使用默认）
func setup(text: String, color: Color = Color.WHITE, font_size: int = 0) -> void:
	if not label:
		await ready
	
	label.text = text
	
	# 确保有 LabelSettings
	if not label.label_settings:
		label.label_settings = LabelSettings.new()
	
	label.label_settings.font_color = color
	
	if font_size > 0:
		label.label_settings.font_size = font_size
	
	# 设置字体（如果有全局配置）
	if ResourceLocator.manifest and ResourceLocator.manifest.damage_font:
		label.label_settings.font = ResourceLocator.manifest.damage_font
	
	# 居中偏移
	label.pivot_offset = label.size / 2


## 播放指定动画
## [br][br]
## @param anim_name 动画名称，留空使用默认动画
func play(anim_name: String = "") -> void:
	if not anim_player:
		await ready
	
	var animation := anim_name if not anim_name.is_empty() else DEFAULT_ANIMATION
	
	if anim_player.has_animation(animation):
		anim_player.play(animation)
	else:
		push_warning("[FloatTextInstance] 动画不存在: %s，使用默认动画" % animation)
		if anim_player.has_animation(DEFAULT_ANIMATION):
			anim_player.play(DEFAULT_ANIMATION)
		else:
			# 如果连默认动画都没有，直接销毁
			queue_free()


## 获取所有可用的动画名称
func get_available_animations() -> PackedStringArray:
	if anim_player:
		return anim_player.get_animation_list()
	return PackedStringArray()


func _on_animation_finished(_anim_name: String) -> void:
	finished.emit()
	queue_free()
