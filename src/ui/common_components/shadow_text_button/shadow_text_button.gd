@tool
## 通用投影文本按钮：Button 交互 + 双层 Label 文本渲染。
class_name ShadowTextButton
extends Button


@export_multiline var display_text: String = "":
	set(value):
		display_text = value
		_apply_text_style()

@export var shadow_offset: Vector2 = Vector2(2.0, 2.0):
	set(value):
		shadow_offset = value
		_apply_text_style()
		_refresh_selector_visibility()

## 双层 Label 使用的主题类型变体（默认与主菜单大按钮一致）。[br]HUD、弹窗等小尺寸按钮可改为 Label_20 / Label_28 等。
@export var text_theme_type_variation: StringName = &"Label_36":
	set(value):
		text_theme_type_variation = value
		_apply_label_theme_variation()

## 选择器相对按钮额外扩展宽度（总量，左右各一半）。数值越大，离按钮越远。
@export var selector_extra_width: float = 64.0:
	set(value):
		selector_extra_width = maxf(0.0, value)
		_update_selector_layout()

## 选择器纵向偏移（像素，正数向下）。
@export var selector_vertical_offset: float = 0.0:
	set(value):
		selector_vertical_offset = value
		_update_selector_layout()

@onready var _text_main: Label = %TextMain
@onready var _text_shadow: Label = %TextShadow
@onready var _focus_selector: NinePatchRect = %FocusSelector

var _is_hovered: bool = false


func _ready() -> void:
	text = ""
	_wire_selector_feedback()
	_apply_label_theme_variation()
	_apply_text_style()
	_update_selector_layout()
	_refresh_selector_visibility()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_apply_label_theme_variation()
		_apply_text_style()
	elif what == NOTIFICATION_VISIBILITY_CHANGED:
		_refresh_selector_visibility()
	elif what == NOTIFICATION_RESIZED:
		_update_selector_layout()


func _apply_label_theme_variation() -> void:
	if _text_main != null:
		_text_main.theme_type_variation = text_theme_type_variation
	if _text_shadow != null:
		_text_shadow.theme_type_variation = text_theme_type_variation


func _apply_text_style() -> void:
	if _text_main == null or _text_shadow == null:
		return

	text = ""
	_text_main.text = display_text
	# 统一走 Theme：暂不在脚本内覆盖 Label 样式。
	_text_shadow.visible = false
	_text_shadow.text = ""

	_text_shadow.offset_left = shadow_offset.x
	_text_shadow.offset_top = shadow_offset.y
	# Full-rect anchoring下，right/bottom 是“距右/下边距”，取负值可保持尺寸并整体平移。
	_text_shadow.offset_right = -shadow_offset.x
	_text_shadow.offset_bottom = -shadow_offset.y


func _wire_selector_feedback() -> void:
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not focus_entered.is_connected(_on_focus_entered):
		focus_entered.connect(_on_focus_entered)
	if not focus_exited.is_connected(_on_focus_exited):
		focus_exited.connect(_on_focus_exited)


func _on_mouse_entered() -> void:
	_is_hovered = true
	_refresh_selector_visibility()


func _on_mouse_exited() -> void:
	_is_hovered = false
	_refresh_selector_visibility()


func _on_focus_entered() -> void:
	_refresh_selector_visibility()


func _on_focus_exited() -> void:
	_refresh_selector_visibility()


func _refresh_selector_visibility() -> void:
	if _focus_selector == null:
		return
	_focus_selector.visible = (_is_hovered or has_focus()) and not disabled and is_visible_in_tree()


func _update_selector_layout() -> void:
	if _focus_selector == null:
		return

	# 让选择器始终包裹按钮中心区域，并通过额外宽度控制与按钮边框的距离。
	_focus_selector.anchor_left = 0.0
	_focus_selector.anchor_right = 1.0
	_focus_selector.anchor_top = 0.5
	_focus_selector.anchor_bottom = 0.5

	var selector_height: float = 28.0
	if _focus_selector.texture:
		selector_height = float(_focus_selector.texture.get_height())

	var half_extra_width: float = selector_extra_width * 0.5
	var half_height: float = selector_height * 0.5
	_focus_selector.offset_left = -half_extra_width
	_focus_selector.offset_right = half_extra_width
	_focus_selector.offset_top = -half_height + selector_vertical_offset
	_focus_selector.offset_bottom = half_height + selector_vertical_offset
