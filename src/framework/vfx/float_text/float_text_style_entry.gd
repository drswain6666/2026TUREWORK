## 单条飘字样式：场景预设、动画、着色与危险提示模式。
class_name FloatTextStyleEntry
extends Resource

@export var id: FloatTextStyleTypes.Id = FloatTextStyleTypes.Id.COMBAT_UI_NEUTRAL
@export var scene_kind: FloatTextStyleTypes.SceneKind = FloatTextStyleTypes.SceneKind.GENERAL
## 动画名；空串则走实例默认 [method FloatTextInstance.play] 行为
@export var animation: String = ""
@export var font_modulate: Color = Color.WHITE
## [member use_danger_style] 为 true 时作为描边色传入 [method FloatText.show] 的危险提示路径
@export var outline_color: Color = Color.RED
@export var use_danger_style: bool = false
@export var font_size_override: int = 0
@export var use_damage_spawn_offset: bool = false


static func create(
	p_id: FloatTextStyleTypes.Id,
	p_scene: FloatTextStyleTypes.SceneKind,
	p_anim: String,
	p_mod: Color,
	p_use_danger: bool = false,
	p_outline: Color = Color.RED,
	p_font_size: int = 0,
	p_damage_offset: bool = false
) -> FloatTextStyleEntry:
	var e := FloatTextStyleEntry.new()
	e.id = p_id
	e.scene_kind = p_scene
	e.animation = p_anim
	e.font_modulate = p_mod
	e.use_danger_style = p_use_danger
	e.outline_color = p_outline
	e.font_size_override = p_font_size
	e.use_damage_spawn_offset = p_damage_offset
	return e
