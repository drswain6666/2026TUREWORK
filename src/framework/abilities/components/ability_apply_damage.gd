## 通用伤害应用组件 (Ability Apply Damage)
##
## 对目标造成伤害的通用组件，使用 [DamageCalculationStrategy] 计算伤害值。
## [br]适用于需要直接对目标造成伤害的技能（如盖伦R、单体目标技能等）。
## [br][br]
## [b]功能特性：[/b]
## [br]• 从 [AbilityStats.damage_strategy] 读取伤害计算策略
## [br]• 支持静态和动态伤害计算策略
## [br]• 目标由 [AbilityTargetSearcher] 组件提供
## [br][br]
## [b]使用方式：[/b]
## [br]1. 在技能的 [AbilityStats] 资源中配置 [member AbilityStats.damage_strategy]
## [br]2. 在技能场景中添加目标搜索器组件（如 [AbilityTargetNearest]）
## [br]3. 在技能场景中添加此组件
## [br][br]
## [b]配置示例（盖伦R）：[/b]
## [codeblock]
## # 在 AbilityStats 资源中：
## damage_strategy = preload("res://resources/stats/damage_strategies/demacian_justice.tres")
## 
## # 在技能场景中：
## AbilityTargetNearest
##   target_type = AUTO_NEAREST
##   requires_target = true
## AbilityApplyDamage
##   (不再需要 auto_target_nearest)
## [/codeblock]
## [br]
## [b]注意：[/b]
## [br]目标选择逻辑已迁移到 [AbilityTargetSearcher] 体系。
## [br]此组件现在只负责从 [member AbilityContext.targets] 获取目标并应用伤害。
class_name AbilityApplyDamage
extends AbilityComponent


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
	
	# 从 context.targets 获取目标（由 AbilityTargetSearcher 填充）
	if context.targets.is_empty():
		return
	
	var first_target = context.targets[0]
	if not (first_target is Entity):
		return
	
	var target: Entity = first_target as Entity
	
	# 计算伤害
	var final_damage: float = strategy.calculate_damage(caster, target)
	var crit_roll: Dictionary = DamageCalculator.roll_critical_on_damage(final_damage, caster)
	final_damage = float(crit_roll["damage"])
	var is_crit: bool = bool(crit_roll.get("is_critical", false))
	
	# 构造伤害数据
	var damage_data = DamageData.new()
	damage_data.amount = final_damage
	damage_data.is_critical = is_crit
	damage_data.damage_type = strategy.damage_type
	damage_data.direction = (target.get_physics_position() - caster.get_physics_position()).normalized()
	damage_data.source_node = caster
	
	# 从技能的 HitEffectComponent 注入受击表现与僵直；击退/僵直也可由 AbilityStats.parameters 覆盖
	var effect_comp = ability.get_node_or_null("HitEffectComponent")
	if effect_comp and "hit_effect_data" in effect_comp and effect_comp.hit_effect_data:
		damage_data.hit_effect = effect_comp.hit_effect_data
	if effect_comp and "stun_duration" in effect_comp:
		damage_data.stun_duration = maxf(0.0, float(effect_comp.stun_duration))
	var params: Dictionary = ability.stats.parameters
	var kb_param: float = AbilityStatsParameterRegistry.read_float_from_parameters_dict(
		params,
		&"knockback_force"
	)
	if kb_param > 0.0:
		damage_data.knockback_force = kb_param
	var stun_param: float = AbilityStatsParameterRegistry.read_float_from_parameters_dict(
		params,
		&"stun_duration"
	)
	if stun_param > 0.0:
		damage_data.stun_duration = maxf(damage_data.stun_duration, stun_param)
	
	# 应用伤害
	if target.has_method("apply_damage"):
		target.apply_damage(final_damage, damage_data)
