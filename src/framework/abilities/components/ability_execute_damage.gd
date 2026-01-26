## 斩杀伤害组件 (Ability Execute Damage)
##
## 对目标造成基于已损失生命值百分比的伤害。
## [br]目标血量越低，伤害越高。适用于盖伦R（德玛西亚正义）等斩杀型技能。
## [br][br]
## [b]伤害公式：[/b]
## [codeblock]
## 最终伤害 = 基础伤害 + 已损失生命值 × 百分比
## 例：基础150 + (1000-300) × 25% = 150 + 175 = 325
## [/codeblock]
## [br]
## [b]功能特性：[/b]
## [br]• 伤害随目标已损失血量增加
## [br]• 支持自动选择最近敌人
## [br]• 可配置击退效果
## [br][br]
## [b]配置示例（盖伦R）：[/b]
## [codeblock]
## base_damage: 150.0           # 基础伤害
## missing_health_percent: 0.25 # 已损失生命25%
## knockback_force: 100.0       # 击退力度
## auto_target_nearest: true    # 自动选择目标
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityExecuteDamage
extends AbilityComponent

## 基础伤害。
## [br]无论目标状态如何都会造成的固定伤害。
@export var base_damage: float = 150.0

## 已损失生命值伤害百分比。
## [br]0.25 表示已损失生命值的 25% 会转化为额外伤害。
@export var missing_health_percent: float = 0.25

## 击退力度。
## [br]伤害附带的击退效果，0表示无击退。
@export var knockback_force: float = 100.0

## 是否自动选择最近目标。
## [br]如果 [member AbilityContext.targets] 为空，会使用 [SensorComponent] 寻找最近敌人。
@export var auto_target_nearest: bool = true


func _activate(context: AbilityContext) -> void:
	var caster := context.caster as Entity
	if not caster:
		push_warning("[AbilityExecuteDamage] 施法者不是 Entity")
		return
	
	# 从 AbilityStats.parameters 读取参数（优先）
	_load_parameters_from_stats(context)
	
	# 获取目标
	var target: Entity = null
	
	# 优先从 context.targets 获取
	if context.targets.size() > 0:
		var first_target = context.targets[0]
		if first_target is Entity:
			target = first_target
	
	# 如果没有目标且启用自动选择，寻找最近敌人
	if not target and auto_target_nearest:
		var sensor := caster.get_component(SensorComponent) as SensorComponent
		if sensor:
			target = sensor.get_nearest_enemy()
	
	if not target:
		return
	
	# 获取目标的 HealthComponent
	var target_health := target.get_component(HealthComponent) as HealthComponent
	if not target_health:
		push_warning("[AbilityExecuteDamage] 目标没有 HealthComponent")
		return
	
	# 计算已损失生命值
	var max_hp := target_health.max_health
	var current_hp := target_health.current_health
	var missing_hp := max_hp - current_hp
	
	# 计算最终伤害
	var final_damage := base_damage + missing_hp * missing_health_percent
	
	# 构造伤害数据
	var damage_data := DamageData.new()
	damage_data.amount = final_damage
	damage_data.direction = (target.global_position - caster.global_position).normalized()
	damage_data.knockback_force = knockback_force
	
	# 应用伤害
	if target.has_method("apply_damage"):
		target.apply_damage(final_damage, damage_data)


## 从 AbilityStats.parameters 加载参数
func _load_parameters_from_stats(context: AbilityContext) -> void:
	if not context.ability or not context.ability.stats:
		return
	
	var params := context.ability.stats.parameters
	if params.is_empty():
		return
	
	# 数据驱动：优先从配置读取
	base_damage = params.get("base_damage", params.get("damage", base_damage))
	missing_health_percent = params.get("missing_health_percent", params.get("percent", missing_health_percent))
	knockback_force = params.get("knockback_force", params.get("knockback", knockback_force))
