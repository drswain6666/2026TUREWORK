## 飘字效果管理器 (Float Text Manager)
##
## 全局单例，负责显示各种飘字效果。
## [br]飘字显示在屏幕空间（CanvasLayer），不受相机 zoom 影响。
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## FloatText.show("勇气!", position, Color.GREEN)
## FloatText.show_buff("坚韧", position, BuffData.BuffType.BUFF)
## FloatText.show_damage_text("-50", position)  # 默认白字+主题描边；需强调时再传颜色
## [/codeblock]
extends Node

## 飘字场景路径
const FLOAT_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/float_text_instance.tscn"
const DAMAGE_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/damage_text_instance.tscn"
const HEAL_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/heal_text_instance.tscn"
const EXP_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/exp_text_instance.tscn"
const LEVEL_UP_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/level_up_text_instance.tscn"

## Buff/Debuff 默认颜色
## Buff 飘字默认用白字（主题描边）；需在表 [member BuffData.float_text_color] 里单独配色。
const BUFF_COLOR := Color.WHITE
const DEBUFF_COLOR := Color(1.0, 0.4, 0.3, 1.0)

## 拾取物品飘字字号（颜色由 float_text_instance 的 item_pickup_pop 动画轨道保证）
const ITEM_PICKUP_FONT_SIZE := 26

## 伤害飘字默认 [code]modulate[/code]（不染色，字形颜色由 [code]FloatTextDamage[/code] 主题白字+黑描边决定）
const DEFAULT_DAMAGE_COLOR := Color.WHITE

## X轴随机偏移范围（屏幕像素）
const X_OFFSET_RANGE: float = 10.0

## 伤害飘字 X 轴随机偏移范围（屏幕像素）
const DAMAGE_X_OFFSET_RANGE: float = 50.0

## 伤害飘字 Y 轴随机偏移范围（屏幕像素）
const DAMAGE_Y_OFFSET_RANGE: float = 50.0

## 缓存的飘字场景
var _float_text_scene: PackedScene
var _damage_text_scene: PackedScene
var _heal_text_scene: PackedScene
var _exp_text_scene: PackedScene
var _level_up_text_scene: PackedScene

## 飘字显示层（屏幕空间）
var _canvas_layer: CanvasLayer


func _ready() -> void:
	_setup_canvas_layer()
	_load_resources.call_deferred()


## 创建专用 CanvasLayer
func _setup_canvas_layer() -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "FloatTextLayer"
	_canvas_layer.layer = 100  # 在 UI 之上
	add_child(_canvas_layer)


func _load_resources() -> void:
	if ResourceLoader.exists(FLOAT_TEXT_SCENE_PATH):
		_float_text_scene = load(FLOAT_TEXT_SCENE_PATH)
	if ResourceLoader.exists(DAMAGE_TEXT_SCENE_PATH):
		_damage_text_scene = load(DAMAGE_TEXT_SCENE_PATH)
	if ResourceLoader.exists(HEAL_TEXT_SCENE_PATH):
		_heal_text_scene = load(HEAL_TEXT_SCENE_PATH)
	if ResourceLoader.exists(EXP_TEXT_SCENE_PATH):
		_exp_text_scene = load(EXP_TEXT_SCENE_PATH)
	if ResourceLoader.exists(LEVEL_UP_TEXT_SCENE_PATH):
		_level_up_text_scene = load(LEVEL_UP_TEXT_SCENE_PATH)


# ========== 主要 API ==========

## 显示飘字
## [br][br]
## @param text 显示的文本
## @param spawn_pos 生成位置（世界坐标）
## @param color 文字颜色
## @param animation 动画名称（已废弃，保留兼容）
## @param custom_scene 自定义飘字场景（留空使用默认场景）
## @param font_size 字体大小（0 表示沿用场景默认）
func show(
	text: String,
	spawn_pos: Vector2,
	color: Color = Color.WHITE,
	animation: String = "",
	custom_scene: PackedScene = null,
	font_size: int = 0,
	danger_white_outline: bool = false
) -> void:
	var scene: PackedScene = _float_text_scene
	if custom_scene:
		scene = custom_scene

	var instance: Node2D = _instantiate_text_instance(scene, "飘字")
	if instance == null:
		return
	
	# 添加到 CanvasLayer（屏幕空间）
	_canvas_layer.add_child(instance)
	
	# 将世界坐标转换为屏幕坐标
	var screen_pos := _world_to_screen(spawn_pos)
	
	# 添加随机 X 偏移（较小值，避免明显偏移）
	var x_offset: float = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
	instance.position = screen_pos + Vector2(x_offset, 0)
	
	# 配置并播放
	if instance.has_method("setup"):
		instance.setup(text, color, font_size, danger_white_outline)
	if instance.has_method("play"):
		instance.play(animation)


## 弹药不足类提示：白字 + 描边色（默认红），使用独立 [LabelSettings]，不修改共享 Theme。
func show_danger_tip(text: String, spawn_pos: Vector2, outline_color: Color = Color.RED) -> void:
	show(text, spawn_pos, outline_color, "", null, 0, true)


## 将世界坐标转换为屏幕坐标
func _world_to_screen(world_pos: Vector2) -> Vector2:
	var viewport := get_viewport()
	if not viewport:
		return world_pos
	
	var canvas_transform := viewport.get_canvas_transform()
	return canvas_transform * world_pos


## 显示 Buff 飘字
## [br][br]
## @param text 显示的文本（通常是 Buff 名称）
## @param spawn_pos 生成位置（世界坐标）
## @param buff_type Buff 类型（决定颜色）
## @param custom_animation 已废弃，保留兼容
func show_buff(text: String, spawn_pos: Vector2, buff_type: BuffData.BuffType = BuffData.BuffType.BUFF, _custom_animation: String = "") -> void:
	var color: Color
	
	match buff_type:
		BuffData.BuffType.BUFF:
			color = BUFF_COLOR
		BuffData.BuffType.DEBUFF:
			color = DEBUFF_COLOR
		_:
			color = Color.WHITE
	
	# 兼容旧调用：保留自定义动画参数透传能力
	show(text, spawn_pos, color, _custom_animation)


## 显示伤害飘字
## [br][br]
## @param damage 伤害数值文本
## @param spawn_pos 生成位置（世界坐标）
## @param color 可选叠色（[code]modulate[/code]）；不传或 [code]null[/code] 时为白（沿用主题）；暴击等可传非白
func show_damage_text(damage: String, spawn_pos: Vector2, color: Variant = null) -> void:
	var use_color: Color
	if color == null:
		use_color = DEFAULT_DAMAGE_COLOR
	else:
		use_color = color as Color
	var scene: PackedScene = _damage_text_scene

	var instance: Node2D = _instantiate_text_instance(scene, "伤害飘字")
	if instance == null:
		return
	
	# 添加到 CanvasLayer（屏幕空间）
	_canvas_layer.add_child(instance)
	
	# 将世界坐标转换为屏幕坐标
	var screen_pos := _world_to_screen(spawn_pos)
	
	# 伤害飘字使用更大的随机偏移，避免堆叠
	var x_offset: float = randf_range(-DAMAGE_X_OFFSET_RANGE, DAMAGE_X_OFFSET_RANGE)
	var y_offset: float = randf_range(-DAMAGE_Y_OFFSET_RANGE, DAMAGE_Y_OFFSET_RANGE)
	instance.position = screen_pos + Vector2(x_offset, y_offset)
	
	# 配置并播放
	if instance.has_method("setup"):
		instance.setup(damage, use_color)
	if instance.has_method("play"):
		instance.play("damage_pop")


## 显示恢复飘字
## [br][br]
## @param heal 恢复数值文本（通常带 + 号，如 "+50"）
## @param spawn_pos 生成位置（世界坐标）
## @param color 文字颜色（可选，默认绿色）
func show_heal_text(heal: String, spawn_pos: Vector2, color: Color = Color(0.4, 1.0, 0.4, 1.0)) -> void:
	# 确保文本以 + 开头
	var heal_text := heal
	if not heal_text.begins_with("+"):
		heal_text = "+" + heal_text
	show(heal_text, spawn_pos, color, "heal_pop", _heal_text_scene)


## 显示经验获取飘字（样式由 exp_text_instance.tscn 决定）
func show_experience_gain_text(exp_amount: int, spawn_pos: Vector2) -> void:
	if exp_amount <= 0:
		return
	var exp_scene: PackedScene = _float_text_scene
	if _exp_text_scene:
		exp_scene = _exp_text_scene
	_show_with_scene(
		"+%d EXP" % exp_amount,
		spawn_pos,
		exp_scene,
		"exp_gain_pop"
	)


## 显示升级飘字（样式由 level_up_text_instance.tscn 决定）
## 成功拾取地面掉落物：在角色头顶飘出物品名与本次入包数量
func show_item_pickup_obtained(item_display_name: String, amount: int, spawn_pos: Vector2) -> void:
	if amount <= 0:
		return
	var label: String = item_display_name.strip_edges()
	if label.is_empty():
		label = "?"
	var text: String = "%s x%d" % [label, amount]
	var scene: PackedScene = _float_text_scene
	if scene == null:
		return
	var instance: Node2D = _instantiate_text_instance(scene, "物品拾取飘字")
	if instance == null:
		return
	_canvas_layer.add_child(instance)
	var screen_pos := _world_to_screen(spawn_pos)
	var x_offset: float = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
	instance.position = screen_pos + Vector2(x_offset, 0)
	if instance.has_method("setup"):
		instance.setup(text, Color.WHITE, ITEM_PICKUP_FONT_SIZE)
	if instance.has_method("play"):
		instance.play("item_pickup_pop")


func show_level_up_text(new_level: int, spawn_pos: Vector2) -> void:
	var text := "升级！"
	if new_level > 0:
		text = "升级！Lv.%d" % new_level
	var level_scene: PackedScene = _float_text_scene
	if _level_up_text_scene:
		level_scene = _level_up_text_scene
	_show_with_scene(
		text,
		spawn_pos,
		level_scene,
		"level_up_burst"
	)


func _show_with_scene(text: String, spawn_pos: Vector2, scene: PackedScene, animation: String = "") -> void:
	var instance: Node2D = _instantiate_text_instance(scene, "飘字")
	if instance == null:
		return

	_canvas_layer.add_child(instance)

	var screen_pos := _world_to_screen(spawn_pos)
	var x_offset: float = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
	instance.position = screen_pos + Vector2(x_offset, 0)

	# 颜色/字号由 `pixel_ui_theme.tres` 的飘字变体决定，这里只设置文本与动画
	if instance.has_method("setup"):
		instance.setup(text)
	if instance.has_method("play"):
		instance.play(animation)


## 统一实例化飘字节点并处理告警。
func _instantiate_text_instance(scene: PackedScene, scene_name: String) -> Node2D:
	if scene == null:
		push_warning("[FloatText] %s场景未加载" % scene_name)
		return null
	var instance: Node2D = scene.instantiate() as Node2D
	if instance == null:
		push_warning("[FloatText] %s场景实例化失败" % scene_name)
	return instance

