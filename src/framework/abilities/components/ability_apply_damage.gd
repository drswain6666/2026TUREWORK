## 通用伤害应用组件 (Ability Apply Damage)
##
## 对目标造成伤害的通用组件，使用 [DamageCalculationStrategy] 计算伤害值。
## [br]适用于需要直接对目标造成伤害的技能（如盖伦R、单体目标技能等）。
## [br][br]
## [b]功能特性：[/b]
## [br]• 从 [AbilityStats.damage_strategy] 读取伤害计算策略
## [br]• 支持自动选择最近敌人
## [br]• 支持静态和动态伤害计算策略
## [br][br]
## [b]使用方式：[/b]
## [br]1. 在技能的 [AbilityStats] 资源中配置 [member AbilityStats.damage_strategy]
## [br]2. 在技能场景中添加此组件
## [br]3. 设置 [member auto_target_nearest] 决定是否自动选择目标
## [br][br]
## [b]配置示例（盖伦R）：[/b]
## [codeblock]
## # 在 AbilityStats 资源中：
## damage_strategy = preload("res://resources/stats/damage_strategies/demacian_justice.tres")
## 
## # 在技能场景中：
## AbilityApplyDamage
##   auto_target_nearest = true
## [/codeblock]
class_name AbilityApplyDamage
extends AbilityComponent

## 是否自动选择最近目标
## [br]如果 [member AbilityContext.targets] 为空，会使用 [SensorComponent] 寻找最近敌人。
@export var auto_target_nearest: bool = true


func _activate(context: AbilityContext) -> void:
	var caster := context.caster as Entity
	if not caster:
		push_warning("[AbilityApplyDamage] 施法者不是 Entity")
		return
	
	var ability = context.ability
	if not ability or not ability.stats:
		push_warning("[AbilityApplyDamage] 技能或技能配置不存在")
		return
	
	# 获取伤害策略
	var strategy = ability.stats.damage_strategy
	if not strategy:
		push_warning("[AbilityApplyDamage] 技能 %s 没有配置 damage_strategy" % ability.name)
		return
	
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
	
	# 计算伤害
	var final_damage: float = strategy.calculate_damage(caster, target)
	
	# 构造伤害数据
	var damage_data = DamageData.new()
	damage_data.amount = final_damage
	damage_data.damage_type = strategy.damage_type
	damage_data.direction = (target.global_position - caster.global_position).normalized()
	damage_data.source_node = caster
	
	# 应用伤害
	if target.has_method("apply_damage"):
		target.apply_damage(final_damage, damage_data)
