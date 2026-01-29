## 圣银弩箭效果 (Silver Bolts Effect)
##
## 当印记堆叠达到指定层数时，触发额外伤害并移除印记。
## [br]专为薇恩W技能设计，可用于类似的印记机制。
## [br][br]
## [b]功能特性：[/b]
## [br]• 堆叠达到阈值时触发伤害
## [br]• 伤害基于目标最大生命值百分比
## [br]• 触发后自动移除印记
## [br][br]
## [b]伤害公式：[/b]
## [codeblock]
## 实际伤害 = max(min_damage, damage_base + max_health × max_health_percent)
## 例：max(50, 50 + 1000 × 8%) = max(50, 130) = 130
## [/codeblock]
## [br]
## [b]配置示例（薇恩W）：[/b]
## [codeblock]
## trigger_stacks: 3         # 3层触发
## damage_base: 50.0         # 基础伤害
## max_health_percent: 0.08  # 最大生命8%
## min_damage: 50.0          # 最低50伤害
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name SilverBoltsEffect
extends BuffEffect

## 触发所需的堆叠层数。
## [br]达到此层数时触发伤害并移除印记。
@export var trigger_stacks: int = 3

## 基础伤害。
@export var damage_base: float = 50.0

## 基于目标最大生命值的伤害百分比。
## [br]0.08 = 8%。
@export var max_health_percent: float = 0.08

## 最小伤害（保底值）。
@export var min_damage: float = 50.0


func on_stack_changed(context: BuffContext, _old_stacks: int, new_stacks: int) -> void:
	if new_stacks >= trigger_stacks:
		_trigger_damage(context)
		_remove_mark(context)


func _trigger_damage(context: BuffContext) -> void:
	var target = context.target
	if not target:
		return
	
	var health_comp = context.get_target_component(HealthComponent)
	if not health_comp:
		push_warning("[SilverBoltsEffect] 目标没有 HealthComponent")
		return
	
	var bonus_damage: float = health_comp.max_health * max_health_percent
	var total_damage: float = max(min_damage, damage_base + bonus_damage)
	
	var damage_data := DamageData.new()
	damage_data.amount = total_damage
	
	if context.source and target:
		var source_pos: Vector2
		var target_pos: Vector2
		if context.source is Entity:
			source_pos = context.source.get_physics_position()
		elif context.source is Node2D:
			source_pos = context.source.global_position
		else:
			source_pos = Vector2.ZERO
		
		if target is Entity:
			target_pos = target.get_physics_position()
		elif target is Node2D:
			target_pos = target.global_position
		else:
			target_pos = Vector2.ZERO
		
		if source_pos != Vector2.ZERO and target_pos != Vector2.ZERO:
			damage_data.direction = (target_pos - source_pos).normalized()
	
	# 通过 Entity 标准接口应用伤害（处理 knockback 等逻辑）
	if target.has_method("apply_damage"):
		target.apply_damage(total_damage, damage_data)


func _remove_mark(context: BuffContext) -> void:
	var buff_comp = context.get_target_component(BuffComponent)
	if buff_comp:
		buff_comp.call_deferred("remove_buff", context.buff_id)
