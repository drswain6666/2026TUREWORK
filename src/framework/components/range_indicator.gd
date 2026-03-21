## 范围指示器 (Range Indicator)
##
## 绘制技能或攻击的范围可视化圆圈。
## [br]挂载在实体下，通过 [AbilityController] 控制显示状态。
class_name RangeIndicator
extends Node2D

## 指示器颜色
@export var color: Color = Color(0.2, 0.8, 1, 0.5)

## 圆圈线条宽度
@export var line_width: float = 3.0

var range_radius: float = 0.0
var _indicator_active: bool = false
var is_active_indicator: bool:
	get:
		return _indicator_active
	set(value):
		_set_indicator_active(value)

@onready var character: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
var ability_controller: AbilityController

func _ready() -> void:
	ability_controller = character.get_component(AbilityController) as AbilityController
	visible = false
	set_process(false)
	call_deferred("_bind_attack_modifier_signal")

func _bind_attack_modifier_signal() -> void:
	var input := NodeUtils.get_child_of_type(character, PlayerInputController, true) as PlayerInputController
	if input == null:
		return
	if not input.attack_modifier_changed.is_connected(_on_attack_modifier_changed):
		input.attack_modifier_changed.connect(_on_attack_modifier_changed)
	_on_attack_modifier_changed(input.is_attack_modifier_active)

func _on_attack_modifier_changed(active: bool) -> void:
	is_active_indicator = active

func _set_indicator_active(value: bool) -> void:
	if _indicator_active == value:
		return
	_indicator_active = value
	visible = value
	if value:
		_update_range()
	queue_redraw()

func _update_range() -> void:
	if ability_controller:
		# MOBA 框架：指示器默认显示普攻范围
		range_radius = ability_controller.get_basic_attack_range()

func _draw() -> void:
	if range_radius > 0:
		draw_arc(Vector2.ZERO, range_radius, 0, TAU, 64, color, line_width, true)
