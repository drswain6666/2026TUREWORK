## 3 选 1 单张卡片
class_name AttributeOptionCard
extends PanelContainer

const _OPTION_SCRIPT: Script = preload("res://src/framework/stats/attribute/attribute_option.gd")

signal option_chosen(option: Variant)

@export var quality_label: Label
@export var desc_label: Label
@export var pick_button: Button

var _option: Variant = null


func _ready() -> void:
	if pick_button and not pick_button.pressed.is_connected(_on_pick_pressed):
		pick_button.pressed.connect(_on_pick_pressed)


func setup(option: Variant) -> void:
	_option = option
	if option == null or not (option is RefCounted):
		return
	if (option as RefCounted).get_script() != _OPTION_SCRIPT:
		return
	var o: Variant = option
	if quality_label:
		quality_label.text = str(o.quality_name)
		quality_label.add_theme_color_override("font_color", o.display_color)
	var sb := get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		var sbf: StyleBoxFlat = (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
		sbf.border_color = o.display_color
		sbf.set_border_width_all(3)
		add_theme_stylebox_override("panel", sbf)
	if desc_label:
		desc_label.text = str(o.stat_description)


func _on_pick_pressed() -> void:
	if _option != null:
		option_chosen.emit(_option)
