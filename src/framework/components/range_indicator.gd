class_name RangeIndicator
extends Node2D

## 范围指示器 (Range Indicator)
## 负责绘制技能或攻击的范围

@export var color: Color = Color(0.2, 0.8, 1, 0.5) # 青蓝色更加醒目
@export var line_width: float = 3.0

var range_radius: float = 0.0
var is_active_indicator: bool = false : set = _set_indicator_active

@onready var player: Entity = owner if owner is Entity else get_parent()
var ability_controller: AbilityController

func _ready() -> void:
	ability_controller = player.ability_controller as AbilityController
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
	# 如果正在瞄准（由 PlayerInputController 控制），显示指示器
	var input = player.get_node_or_null("PlayerInputController")
	if input:
		var should_show = input.is_attack_modifier_active
		if should_show != is_active_indicator:
			self.is_active_indicator = should_show
