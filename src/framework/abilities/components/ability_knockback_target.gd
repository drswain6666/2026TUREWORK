## 击退目标组件 (Ability Knockback Target)
##
## 对目标施加击退效果，将其推离施法者。
## [br]适用于薇恩E（恶魔审判）、李青R等击退技能。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置击退力度
## [br]• 支持自动选择最近敌人
## [br]• 击退方向为施法者指向目标
## [br][br]
## [b]击退机制：[/b]
## [br]直接修改目标的 [member Entity.knockback_velocity]，
## [br]由 [MoverComponent] 在物理帧中应用位移。
## [br][br]
## [b]配置示例（薇恩E）：[/b]
## [codeblock]
## knockback_force: 400.0      # 击退力度
## auto_target_nearest: true   # 自动选择最近敌人
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityKnockbackTarget
extends AbilityComponent

## 击退力度。
## [br]数值越大击退距离越远。
@export var knockback_force: float = 400.0

## 是否自动选择最近敌人作为目标。
## [br]如果 [member AbilityContext.targets] 为空，会使用 [SensorComponent] 寻找最近敌人。
@export var auto_target_nearest: bool = true


func _activate(context: AbilityContext) -> void:
	var caster := context.caster as Entity
	if not caster:
		push_warning("[AbilityKnockbackTarget] 施法者不是 Entity")
		return
	
	# 从 AbilityStats.parameters 读取参数（优先）
	_load_parameters_from_stats(context)
	
	var target: Entity = null
	
	# 优先从 context.targets 获取目标
	if context.targets.size() > 0:
		var first_target = context.targets[0]
		if first_target is Entity:
			target = first_target
	
	# 如果没有目标且开启自动选择，使用传感器获取最近敌人
	if not target and auto_target_nearest:
		var sensor := caster.get_component(SensorComponent) as SensorComponent
		if sensor:
			target = sensor.get_nearest_enemy()
	
	if not target:
		return
	
	# 计算击退方向：从施法者指向目标
	var direction := (target.global_position - caster.global_position).normalized()
	
	# 应用击退（使用 Entity 的 knockback_velocity）
	target.knockback_velocity += direction * knockback_force


## 从 AbilityStats.parameters 加载参数
func _load_parameters_from_stats(context: AbilityContext) -> void:
	if not context.ability or not context.ability.stats:
		return
	
	var params := context.ability.stats.parameters
	if params.is_empty():
		return
	
	# 数据驱动：优先从配置读取
	knockback_force = params.get("knockback_force", params.get("knockback", knockback_force))
