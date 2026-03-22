## 伤害计算策略 (Damage Calculation Strategy)
##
## 定义伤害的计算方式，支持多种伤害加成项的组合。
## [br]通过组合多个 [DamageScaling] 项，可以实现复杂的伤害计算公式。
## [br][br]
## [b]策略分类：[/b]
## [br]• [b]静态策略[/b]：只需要攻击者信息（BASE_DAMAGE, ATTACK_POWER）
## [br]  - Hitbox 生成时计算，写入 Hitbox.damage_amount
## [br]• [b]动态策略[/b]：需要目标信息（TARGET_MISSING_HEALTH）
## [br]  - Hitbox 命中时计算，或用于直接伤害组件
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## # 基础攻击：固定伤害 + 攻击力×1.0
## var basic_attack = DamageCalculationStrategy.new()
## basic_attack.damage_type = DamageType.Type.PHYSICAL
## basic_attack.scalings = [
##     DamageScaling.new(BASE_DAMAGE, 50.0),
##     DamageScaling.new(ATTACK_POWER, 1.0)
## ]
## 
## # 斩杀技能：基础伤害 + 已损失生命值×25%
## var execute = DamageCalculationStrategy.new()
## execute.damage_type = DamageType.Type.TRUE
## execute.scalings = [
##     DamageScaling.new(BASE_DAMAGE, 150.0),
##     DamageScaling.new(TARGET_MISSING_HEALTH, 0.25)
## ]
## [/codeblock]
class_name DamageCalculationStrategy
extends Resource

## 伤害类型（物理/真实）
@export var damage_type: DamageType.Type = DamageType.Type.PHYSICAL

## 伤害加成项数组
## [br]每个加成项定义一种属性对伤害的贡献
@export var scalings: Array[DamageScaling] = []


## 检查是否需要目标信息
## [br]如果策略中包含需要目标信息的加成项（如 TARGET_MISSING_HEALTH），返回 true
func requires_target() -> bool:
	for scaling in scalings:
		if scaling.source == DamageScaling.ScalingSource.TARGET_MISSING_HEALTH:
			return true
	return false


## 计算静态伤害（只需要攻击者信息）
## [br]用于 Hitbox 生成时预计算伤害值
## @param caster: 攻击者实体
## @return: 计算后的伤害值
func calculate_static_damage(caster: Entity) -> float:
	if not caster:
		return 0.0
	
	var total_damage: float = 0.0
	
	for scaling in scalings:
		match scaling.source:
			DamageScaling.ScalingSource.BASE_DAMAGE:
				# 基础伤害：coefficient 就是伤害值本身
				total_damage += scaling.coefficient
			
			DamageScaling.ScalingSource.ATTACK_POWER:
				# 攻击力加成：攻击力 × 系数
				var attack_power: float = caster.get_stat(StatType.Type.ATTACK_POWER)
				total_damage += attack_power * scaling.coefficient
			
			# 需要目标信息的加成项在静态计算中跳过
			DamageScaling.ScalingSource.TARGET_MISSING_HEALTH:
				# 动态策略，静态计算时跳过
				pass
	
	return max(0.0, total_damage)


## 计算动态伤害（需要攻击者和目标信息）
## [br]用于 Hitbox 命中时或直接伤害组件
## @param caster: 攻击者实体
## @param target: 目标实体
## @return: 计算后的伤害值
func calculate_damage(caster: Entity, target: Entity) -> float:
	if not caster:
		return 0.0
	
	var total_damage: float = 0.0
	
	for scaling in scalings:
		match scaling.source:
			DamageScaling.ScalingSource.BASE_DAMAGE:
				# 基础伤害：coefficient 就是伤害值本身
				total_damage += scaling.coefficient
			
			DamageScaling.ScalingSource.ATTACK_POWER:
				# 攻击力加成：攻击力 × 系数
				var attack_power: float = caster.get_stat(StatType.Type.ATTACK_POWER)
				total_damage += attack_power * scaling.coefficient
			
			DamageScaling.ScalingSource.TARGET_MISSING_HEALTH:
				# 目标已损失生命值加成：需要目标信息
				if not target:
					continue
				
				var target_health = target.get_component(HealthComponent)
				if not target_health:
					continue
				
				var missing_hp: float = target_health.max_health - target_health.current_health
				total_damage += missing_hp * scaling.coefficient
	
	return max(0.0, total_damage)
