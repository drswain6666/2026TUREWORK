@tool
## 通用投影文本按钮：Button 交互 + 双层 Label 文本渲染。
class_name ShadowTextButton
extends Button


@export_multiline var display_text: String = "":
	set(value):
		display_text = value
		_apply_text_style()

@export var text_font: Font:
	set(value):
		text_font = value
		_apply_text_style()

@export_range(1, 128, 1) var text_size: int = 32:
	set(value):
		text_size = value
		_apply_text_style()

@export var text_main_color: Color = Color(0.96, 0.98, 1.0, 1.0):
	set(value):
		text_main_color = value
		_apply_text_style()

@export var text_shadow_color: Color = Color(0.0, 0.0, 0.0, 0.7):
	set(value):
		text_shadow_color = value
		_apply_text_style()

@export var shadow_offset: Vector2 = Vector2(2.0, 2.0):
	set(value):
		shadow_offset = value
		_apply_text_style()

@onready var _text_main: Label = %TextMain
@onready var _text_shadow: Label = %TextShadow


func _ready() -> void:
	text = ""
	_apply_text_style()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_apply_text_style()


func _apply_text_style() -> void:
	if _text_main == null or _text_shadow == null:
		return

	text = ""
	_text_main.text = display_text
	_text_shadow.text = display_text

	_text_main.add_theme_color_override("font_color", text_main_color)
	_text_shadow.add_theme_color_override("font_color", text_shadow_color)
	_text_main.add_theme_font_size_override("font_size", text_size)
	_text_shadow.add_theme_font_size_override("font_size", text_size)

	if text_font != null:
		_text_main.add_theme_font_override("font", text_font)
		_text_shadow.add_theme_font_override("font", text_font)

	_text_shadow.offset_left = shadow_offset.x
	_text_shadow.offset_top = shadow_offset.y
	# Full-rect anchoring下，right/bottom 是“距右/下边距”，取负值可保持尺寸并整体平移。
	_text_shadow.offset_right = -shadow_offset.x
	_text_shadow.offset_bottom = -shadow_offset.y
