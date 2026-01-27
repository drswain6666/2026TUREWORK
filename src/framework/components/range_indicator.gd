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
var is_active_indicator: bool = false : set = _set_indicator_active

@onready var character: Node = NodeUtils.get_first_parent_of_type(self, CharacterBody2D)
var ability_controller: AbilityController

func _ready() -> void:
	ability_controller = character.get_component(AbilityController) as AbilityController
	set_process(true)
	visible = false

func _set_indicator_active(value: bool) -> void:
	is_active_indicator = value
	visible = value
	if is_active_indicator:
		_update_range()
		queue_redraw()

func _update_range() -> void:
	if ability_controller:
		# MOBA 框架：指示器默认显示普攻范围
		range_radius = ability_controller.get_basic_attack_range()

func _draw() -> void:
	if range_radius > 0:
		draw_arc(Vector2.ZERO, range_radius, 0, TAU, 64, color, line_width, true)

func _process(_delta: float) -> void:
	# 鲁棒性升级：使用 find_child 寻找输入控制器，兼容收纳后的节点结构
	var input = NodeUtils.get_child_of_type(character, PlayerInputController, true)
	
	if input:
		var should_show = input.get("is_attack_modifier_active")
		if should_show != null and should_show != is_active_indicator:
			self.is_active_indicator = should_show
