## 飘字效果管理器 (Float Text Manager)
##
## 全局单例，负责显示各种飘字效果。
## [br]飘字显示在屏幕空间（CanvasLayer），不受相机 zoom 影响。
## [br][br]
## [b]推荐：[/b] 使用 [method show_with_style] + [FloatTextStyleCatalog] 统一配色与场景；
## 裸 [method show] / [Color] 仅保留兼容与 Buff 表自定义色等例外。
extends Node

const FloatTextStyleCatalogScript := preload("res://src/framework/vfx/float_text/float_text_style_catalog.gd")
const UI_FEEDBACK_WARNING_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_feedback_warning_soft.tres")
const UI_FEEDBACK_PICKUP_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_feedback_item_pickup.tres")
const UI_FEEDBACK_LEVEL_UP_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_feedback_level_up.tres")
const UI_SOUND_CATEGORY: StringName = &"ui"

## 飘字场景路径
const FLOAT_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/float_text_instance.tscn"
const DAMAGE_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/damage_text_instance.tscn"
const HEAL_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/heal_text_instance.tscn"
const EXP_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/exp_text_instance.tscn"
const LEVEL_UP_TEXT_SCENE_PATH := "res://src/framework/vfx/float_text/level_up_text_instance.tscn"
const STYLE_CATALOG_PATH := "res://resources/vfx/float_text_style_catalog.tres"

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

var _style_catalog: FloatTextStyleCatalog
var _last_style_sound_ms: Dictionary = {}
var _runtime_animation_speed_scale: float = 1.0

## 飘字显示层（屏幕空间）
var _canvas_layer: CanvasLayer


func _ready() -> void:
	_setup_canvas_layer()
	_load_resources.call_deferred()


func set_runtime_animation_speed_scale(scale: float) -> void:
	_runtime_animation_speed_scale = clampf(scale, 0.05, 4.0)


func get_runtime_animation_speed_scale() -> float:
	return _runtime_animation_speed_scale


func clear_all() -> void:
	if _canvas_layer == null or not is_instance_valid(_canvas_layer):
		return
	for child: Node in _canvas_layer.get_children():
		child.queue_free()


## 创建专用 CanvasLayer
func _setup_canvas_layer() -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "FloatTextLayer"
	# BattleHUD 等为 layer=100；同层按场景树顺序绘制，HUD 后入树会盖住飘字，须更高层。
	_canvas_layer.layer = 110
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
	_load_style_catalog()


func _load_style_catalog() -> void:
	if ResourceLoader.exists(STYLE_CATALOG_PATH):
		_style_catalog = load(STYLE_CATALOG_PATH) as FloatTextStyleCatalog
	if _style_catalog == null:
		_style_catalog = FloatTextStyleCatalogScript.new()
	if _style_catalog.entries.is_empty():
		_style_catalog.entries = FloatTextStyleCatalogScript.build_default_entries()


## 首次显示前保证场景与目录已加载（[method _ready] 里 [code]_load_resources[/code] 为 deferred，早于此的调用会拿到 null 场景）。
func _ensure_float_resources() -> void:
	if _float_text_scene == null:
		_load_resources()


# ========== 主要 API ==========

## 按注册表样式显示飘字。[param extra] 支持：[code]{"animation": String}[/code]；[code]{"viewport_pixel_spawn": true}[/code] 表示 [param spawn_pos] 为根视口像素（HUD 控件中心等），跳过 [method _world_to_screen]。
func show_with_style(
	style_id: FloatTextStyleTypes.Id,
	text: String,
	spawn_pos: Vector2,
	extra: Dictionary = {}
) -> void:
	if text.is_empty():
		return
	var source_entity: Node = extra.get("source_entity") as Node
	if _should_block_float_text_during_player_death(style_id, source_entity):
		return
	_ensure_float_resources()
	if _style_catalog == null:
		_load_style_catalog()
	var entry: FloatTextStyleEntry = _style_catalog.get_entry(style_id)
	if entry == null:
		push_warning("[FloatText] 未注册样式 id=%s，已跳过" % str(style_id))
		return
	var anim: String = entry.animation
	if extra.has("animation"):
		var ovr: Variant = extra["animation"]
		if ovr is String and not (ovr as String).is_empty():
			anim = ovr as String
	var viewport_pixel_spawn: bool = bool(extra.get("viewport_pixel_spawn", false))
	match entry.scene_kind:
		FloatTextStyleTypes.SceneKind.GENERAL:
			if entry.use_danger_style:
				show_danger_tip(text, spawn_pos, entry.outline_color, viewport_pixel_spawn)
			else:
				show(
					text,
					spawn_pos,
					entry.font_modulate,
					anim,
					null,
					entry.font_size_override,
					false,
					viewport_pixel_spawn
				)
		FloatTextStyleTypes.SceneKind.DAMAGE:
			var d_anim: String = anim if not anim.is_empty() else "damage_pop"
			_spawn_damage_text(text, spawn_pos, entry.font_modulate, entry.use_damage_spawn_offset, d_anim, viewport_pixel_spawn)
		FloatTextStyleTypes.SceneKind.HEAL:
			var h_anim: String = anim if not anim.is_empty() else "heal_pop"
			show(
				text,
				spawn_pos,
				entry.font_modulate,
				h_anim,
				_heal_text_scene,
				entry.font_size_override,
				false,
				viewport_pixel_spawn
			)
		FloatTextStyleTypes.SceneKind.EXP:
			var exp_scene: PackedScene = _exp_text_scene if _exp_text_scene else _float_text_scene
			var e_anim: String = anim if not anim.is_empty() else "exp_gain_pop"
			_show_with_scene(text, spawn_pos, exp_scene, e_anim, viewport_pixel_spawn)
		FloatTextStyleTypes.SceneKind.LEVEL_UP:
			var lv_scene: PackedScene = _level_up_text_scene if _level_up_text_scene else _float_text_scene
			var l_anim: String = anim if not anim.is_empty() else "level_up_burst"
			_show_with_scene(text, spawn_pos, lv_scene, l_anim, viewport_pixel_spawn)
	_play_style_sound(style_id)


## 显示飘字
## [br][br]
## @param text 显示的文本
## @param spawn_pos 世界坐标；若 [param spawn_viewport_pixels] 为 true 则为根视口像素（与 HUD 上 [Control] 全局矩形一致）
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
	danger_white_outline: bool = false,
	spawn_viewport_pixels: bool = false
) -> void:
	if _is_player_death_sequence_running():
		return
	_ensure_float_resources()
	var scene: PackedScene = _float_text_scene
	if custom_scene:
		scene = custom_scene

	var instance: Node2D = _instantiate_text_instance(scene, "飘字")
	if instance == null:
		return

	# 添加到 CanvasLayer（屏幕空间）
	_canvas_layer.add_child(instance)

	var screen_pos: Vector2 = spawn_pos if spawn_viewport_pixels else _world_to_screen(spawn_pos)

	# 添加随机 X 偏移（较小值，避免明显偏移）
	var x_offset: float = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
	instance.position = screen_pos + Vector2(x_offset, 0)
	if instance.has_method("set_animation_speed_scale"):
		instance.call("set_animation_speed_scale", _runtime_animation_speed_scale)

	# 配置并播放
	if instance.has_method("setup"):
		instance.setup(text, color, font_size, danger_white_outline)
	if instance.has_method("play"):
		instance.play(animation)


## 弹药不足类提示：白字 + 描边色（默认红），使用独立 [LabelSettings]，不修改共享 Theme。
func show_danger_tip(text: String, spawn_pos: Vector2, outline_color: Color = Color.RED, spawn_viewport_pixels: bool = false) -> void:
	show(text, spawn_pos, outline_color, "", null, 0, true, spawn_viewport_pixels)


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
## @param buff_type Buff 类型（决定样式）
## @param custom_animation 覆盖目录中的动画名（可选）
func show_buff(
	text: String,
	spawn_pos: Vector2,
	buff_type: BuffData.BuffType = BuffData.BuffType.BUFF,
	custom_animation: String = ""
) -> void:
	var id: FloatTextStyleTypes.Id = FloatTextStyleTypes.Id.BUFF_GAIN
	match buff_type:
		BuffData.BuffType.DEBUFF:
			id = FloatTextStyleTypes.Id.DEBUFF_APPLY
		_:
			id = FloatTextStyleTypes.Id.BUFF_GAIN
	var extra: Dictionary = {}
	if not custom_animation.is_empty():
		extra["animation"] = custom_animation
	show_with_style(id, text, spawn_pos, extra)


## 显示伤害飘字
## [br][br]
## @param damage 伤害数值文本
## @param spawn_pos 生成位置（世界坐标）
## @param color 可选叠色（[code]modulate[/code]）；不传或 [code]null[/code] 时走样式 [constant FloatTextStyleTypes.Id.DAMAGE_NORMAL]
func show_damage_text(
	damage: String,
	spawn_pos: Vector2,
	color: Variant = null,
	source_entity: Node = null
) -> void:
	if _should_block_float_text_during_player_death(FloatTextStyleTypes.Id.DAMAGE_NORMAL, source_entity):
		return
	if color == null:
		show_with_style(
			FloatTextStyleTypes.Id.DAMAGE_NORMAL,
			damage,
			spawn_pos,
			{"source_entity": source_entity}
		)
	else:
		_spawn_damage_text(damage, spawn_pos, color as Color, true, "damage_pop")


## 暴击伤害飘字：橙红配色 + [param crit_damage_pop] 动画（样式见 [FloatTextStyleTypes.Id.DAMAGE_CRIT]）。
func show_critical_damage_text(damage: String, spawn_pos: Vector2, source_entity: Node = null) -> void:
	if _should_block_float_text_during_player_death(FloatTextStyleTypes.Id.DAMAGE_CRIT, source_entity):
		return
	show_with_style(
		FloatTextStyleTypes.Id.DAMAGE_CRIT,
		damage,
		spawn_pos,
		{"source_entity": source_entity}
	)


func _spawn_damage_text(
	damage: String,
	spawn_pos: Vector2,
	modulate_color: Color,
	use_large_offset: bool,
	anim_name: String,
	spawn_viewport_pixels: bool = false
) -> void:
	_ensure_float_resources()
	var scene: PackedScene = _damage_text_scene
	var instance: Node2D = _instantiate_text_instance(scene, "伤害飘字")
	if instance == null:
		return
	_canvas_layer.add_child(instance)
	var screen_pos: Vector2 = spawn_pos if spawn_viewport_pixels else _world_to_screen(spawn_pos)
	var x_offset: float
	var y_offset: float
	if use_large_offset:
		x_offset = randf_range(-DAMAGE_X_OFFSET_RANGE, DAMAGE_X_OFFSET_RANGE)
		y_offset = randf_range(-DAMAGE_Y_OFFSET_RANGE, DAMAGE_Y_OFFSET_RANGE)
	else:
		x_offset = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
		y_offset = 0.0
	instance.position = screen_pos + Vector2(x_offset, y_offset)
	if instance.has_method("set_animation_speed_scale"):
		instance.call("set_animation_speed_scale", _runtime_animation_speed_scale)
	if instance.has_method("setup"):
		instance.setup(damage, modulate_color)
	if instance.has_method("play"):
		instance.play(anim_name)


## 显示恢复飘字
## [br][br]
## @param heal 恢复数值文本（通常带 + 号，如 "+50"）
## @param spawn_pos 生成位置（世界坐标）
## @param color 文字颜色（可选，默认走 [constant FloatTextStyleTypes.Id.HEAL_NUMBER]）
func show_heal_text(heal: String, spawn_pos: Vector2, color: Variant = null) -> void:
	var heal_text := heal
	if not heal_text.begins_with("+"):
		heal_text = "+" + heal_text
	if color == null:
		show_with_style(FloatTextStyleTypes.Id.HEAL_NUMBER, heal_text, spawn_pos)
	else:
		show(heal_text, spawn_pos, color as Color, "heal_pop", _heal_text_scene)


## 显示经验获取飘字（样式由目录 [constant FloatTextStyleTypes.Id.EXP_GAIN] 决定）。默认 [param spawn_pos] 为**世界坐标**（[FloatText] 内 [method _world_to_screen]）；仅当 [param spawn_viewport_pixels] 为 true 时为根视口像素。
func show_experience_gain_text(exp_amount: int, spawn_pos: Vector2, spawn_viewport_pixels: bool = false) -> void:
	if exp_amount <= 0:
		return
	show_with_style(
		FloatTextStyleTypes.Id.EXP_GAIN,
		"+%d EXP" % exp_amount,
		spawn_pos,
		{"viewport_pixel_spawn": spawn_viewport_pixels}
	)


## 显示升级飘字（样式由目录 [constant FloatTextStyleTypes.Id.LEVEL_UP] 决定）。[param spawn_viewport_pixels] 含义同 [method show_experience_gain_text]。
func show_level_up_text(new_level: int, spawn_pos: Vector2, spawn_viewport_pixels: bool = false) -> void:
	var text := "升级！"
	if new_level > 0:
		text = "升级！Lv.%d" % new_level
	show_with_style(FloatTextStyleTypes.Id.LEVEL_UP, text, spawn_pos, {"viewport_pixel_spawn": spawn_viewport_pixels})


## 成功拾取地面掉落物：在角色头顶飘出物品名与本次入包数量
func show_item_pickup_obtained(item_display_name: String, amount: int, spawn_pos: Vector2) -> void:
	if amount <= 0:
		return
	var label: String = item_display_name.strip_edges()
	if label.is_empty():
		label = "?"
	var text: String = "%s x%d" % [label, amount]
	show_with_style(FloatTextStyleTypes.Id.ITEM_PICKUP, text, spawn_pos)


func _show_with_scene(
	text: String,
	spawn_pos: Vector2,
	scene: PackedScene,
	animation: String = "",
	spawn_viewport_pixels: bool = false
) -> void:
	_ensure_float_resources()
	var instance: Node2D = _instantiate_text_instance(scene, "飘字")
	if instance == null:
		return

	_canvas_layer.add_child(instance)

	var screen_pos: Vector2 = spawn_pos if spawn_viewport_pixels else _world_to_screen(spawn_pos)
	var x_offset: float = randf_range(-X_OFFSET_RANGE, X_OFFSET_RANGE)
	instance.position = screen_pos + Vector2(x_offset, 0)
	if instance.has_method("set_animation_speed_scale"):
		instance.call("set_animation_speed_scale", _runtime_animation_speed_scale)

	# 延后到 idle 再 setup/play：保证子节点 @onready 已完成；且避免 [code]ready.connect[/code] 晚于已触发的
	# [signal Node.ready] 导致永远不执行（无报错）。同帧多条 [code]call_deferred[/code] 会分别入队，互不冲突。
	call_deferred("_deferred_apply_float_scene_instance", instance, text, animation)


func _deferred_apply_float_scene_instance(instance: Node2D, text: String, animation: String) -> void:
	_apply_float_instance_setup_and_play(instance, text, animation)


func _apply_float_instance_setup_and_play(instance: Node2D, text: String, animation: String) -> void:
	if not is_instance_valid(instance):
		return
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


func _is_player_death_sequence_running() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var scene: Node = tree.get_first_node_in_group("play_scene_root")
	if scene == null or not scene.has_method("is_player_death_sequence_running"):
		return false
	return bool(scene.call("is_player_death_sequence_running"))


func _should_block_float_text_during_player_death(style_id: FloatTextStyleTypes.Id, source_entity: Node) -> bool:
	if not _is_player_death_sequence_running():
		return false
	if style_id != FloatTextStyleTypes.Id.DAMAGE_NORMAL and style_id != FloatTextStyleTypes.Id.DAMAGE_CRIT:
		return true
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	var scene: Node = tree.get_first_node_in_group("play_scene_root")
	if scene == null or not scene.has_method("get_current_character"):
		return true
	var current_character: Node = scene.call("get_current_character")
	return source_entity == null or source_entity != current_character


func _play_style_sound(style_id: FloatTextStyleTypes.Id) -> void:
	var cfg: AudioConfig = _resolve_style_sound_config(style_id)
	if cfg == null:
		return
	if not _can_play_style_sound(style_id):
		return
	_last_style_sound_ms[int(style_id)] = Time.get_ticks_msec()
	if is_instance_valid(AudioEventBus):
		AudioEventBus.emit_request_play_sound(cfg, UI_SOUND_CATEGORY, Vector2.ZERO)
		return
	AudioController.play_ui(cfg)


func _resolve_style_sound_config(style_id: FloatTextStyleTypes.Id) -> AudioConfig:
	match style_id:
		FloatTextStyleTypes.Id.CAST_FAIL_NO_TARGET:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_OUT_OF_RANGE:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_ENERGY:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_STAMINA:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_COOLDOWN:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_SKILL_NOT_ACTIVATED:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_NO_AMMO:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_NO_RESERVE_AMMO:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.CAST_FAIL_RELOADING:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.INVENTORY_FULL:
			return UI_FEEDBACK_WARNING_CONFIG
		FloatTextStyleTypes.Id.ITEM_PICKUP:
			return UI_FEEDBACK_PICKUP_CONFIG
		FloatTextStyleTypes.Id.LEVEL_UP:
			return UI_FEEDBACK_LEVEL_UP_CONFIG
		_:
			return null


func _can_play_style_sound(style_id: FloatTextStyleTypes.Id) -> bool:
	var now_ms: int = int(Time.get_ticks_msec())
	var last_ms: int = int(_last_style_sound_ms.get(int(style_id), -1000000))
	var cooldown_ms: int = 110
	if style_id == FloatTextStyleTypes.Id.ITEM_PICKUP:
		cooldown_ms = 70
	elif style_id == FloatTextStyleTypes.Id.LEVEL_UP:
		cooldown_ms = 400
	return now_ms - last_ms >= cooldown_ms
