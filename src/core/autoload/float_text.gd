## 飘字效果管理器 (Float Text Manager)
##
## 全局单例，负责显示各种飘字效果。
## [br]支持两种方式：
## [br]• 场景方式（推荐）- 使用 AnimationPlayer，可视化编辑动画
## [br]• Tween 方式 - 代码控制，适合简单效果
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## # 场景方式（推荐）- 可视化动画
## FloatText.show("勇气!", position, Color.GREEN)
## FloatText.show("暴击!", position, Color.YELLOW, "scale_pop")
## 
## # Buff 飘字（自动选择颜色和动画）
## FloatText.show_buff("坚韧", position, BuffData.BuffType.BUFF)
## 
## # 伤害飘字（保留原有 API）
## FloatText.show_damage_text("-50", position, Color.RED)
## [/codeblock]
## [br][br]
## [b]预设动画：[/b]
## [br]• float_up_fade - 上飘渐隐（默认）
## [br]• bounce_up - 弹跳上飘
## [br]• scale_pop - 弹出缩放消失
## [br]• shake_fade - 左右抖动消失
extends Node

## 飘字场景路径
const FLOAT_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/float_text_instance.tscn"

## Buff/Debuff 默认动画
const BUFF_ANIMATION := "float_up_fade"
const DEBUFF_ANIMATION := "shake_fade"

## Buff/Debuff 默认颜色
const BUFF_COLOR := Color(0.4, 1.0, 0.4, 1.0)      # 绿色
const DEBUFF_COLOR := Color(1.0, 0.4, 0.3, 1.0)    # 红色

## X轴随机偏移范围
const X_OFFSET_RANGE: float = 12.0

## 缓存的飘字场景
var _float_text_scene: PackedScene


func _ready() -> void:
	_load_resources.call_deferred()


func _load_resources() -> void:
	if ResourceLoader.exists(FLOAT_TEXT_SCENE_PATH):
		_float_text_scene = load(FLOAT_TEXT_SCENE_PATH)


# ========== 场景方式 API（推荐） ==========

## 显示飘字（场景方式，使用 AnimationPlayer）
## [br][br]
## @param text 显示的文本
## @param spawn_pos 生成位置（世界坐标）
## @param color 文字颜色
## @param animation 动画名称（留空使用默认 float_up_fade）
## @param custom_scene 自定义飘字场景（留空使用默认场景）
func show(text: String, spawn_pos: Vector2, color: Color = Color.WHITE, animation: String = "", custom_scene: PackedScene = null) -> void:
	var scene: PackedScene = custom_scene if custom_scene else _float_text_scene
	
	if not scene:
		push_warning("[FloatText] 飘字场景未加载，回退到 Tween 方式")
		show_damage_text(text, spawn_pos, color)
		return
	
	var instance: Node2D = scene.instantiate() as Node2D
	if not instance:
		push_warning("[FloatText] 场景实例化失败")
		return
	
	add_child(instance)
	
	# 添加随机 X 偏移
	var x_offset: float = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
	instance.global_position = spawn_pos + Vector2(x_offset, 0)
	
	# 配置并播放（通过方法调用，避免类型依赖）
	if instance.has_method("setup"):
		instance.setup(text, color)
	if instance.has_method("play"):
		instance.play(animation)


## 显示 Buff 飘字（场景方式）
## [br][br]
## @param text 显示的文本（通常是 Buff 名称）
## @param spawn_pos 生成位置
## @param buff_type Buff 类型（决定颜色和动画）
## @param custom_animation 自定义动画（留空使用预设）
func show_buff(text: String, spawn_pos: Vector2, buff_type: BuffData.BuffType = BuffData.BuffType.BUFF, custom_animation: String = "") -> void:
	var color: Color
	var animation: String
	
	match buff_type:
		BuffData.BuffType.BUFF:
			color = BUFF_COLOR
			animation = custom_animation if not custom_animation.is_empty() else BUFF_ANIMATION
		BuffData.BuffType.DEBUFF:
			color = DEBUFF_COLOR
			animation = custom_animation if not custom_animation.is_empty() else DEBUFF_ANIMATION
		_:
			color = Color.WHITE
			animation = custom_animation if not custom_animation.is_empty() else BUFF_ANIMATION
	
	show(text, spawn_pos, color, animation)


# ========== Tween 方式 API（保留兼容） ==========

## 显示伤害飘字（Tween 方式，保留原有 API）
## [br][br]
## @param damage 伤害数值文本
## @param spawn_pos 生成位置
## @param color 文字颜色
func show_damage_text(damage: String, spawn_pos: Vector2, color: Color) -> void:
	var label = Label.new()
	label.text = damage
	label.z_index = 1000

	label.label_settings = LabelSettings.new()

	var damage_font = null
	if ResourceLocator.manifest:
		damage_font = ResourceLocator.manifest.damage_font

	# 先放大，再缩小让字体高清
	label.label_settings.font_size = 100
	label.scale = Vector2(0.12, 0.12)
	label.label_settings.font_color = color
	label.label_settings.outline_size = 1
	label.label_settings.outline_color = "#000000"
	label.label_settings.font = damage_font

	add_child(label)

	var x_offset = randf_range(-10, 10)
	var spawn_offset = label.size / 2
	label.position = spawn_pos - spawn_offset + Vector2(x_offset, 0)
	label.pivot_offset = spawn_offset

	var tween = create_tween()

	tween.tween_property(label, "position:x", label.position.x + x_offset, 0.35)
	tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	tween.parallel()
	tween.tween_property(label, "position:y", label.position.y + -10, 0.3)
	tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	tween.parallel()
	tween.tween_property(label, "scale", Vector2.ZERO, 0.4).set_ease(Tween.EASE_IN)

	await tween.finished
	label.queue_free()


