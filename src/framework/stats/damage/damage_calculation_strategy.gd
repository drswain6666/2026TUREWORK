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
## [b]当前项目约定：[/b]技能与子弹 Hitbox 默认使用「固定基础伤害 + 100% 攻击力」的[b]物理[/b]策略；
## [br]基础值按等级配在 [AbilityStats.damage_strategy] 的 [DamageScaling]（[code]BASE_DAMAGE[/code]）上，AD 项固定为系数 [code]1.0[/code]。
## [br]可用 [method create_physical_flat_plus_full_ad] 在代码里快速拼出同构策略（导表仍以 .tres 子资源为准）。
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## # 基础攻击：固定伤害 + 攻击力×1.0
## var basic_attack = DamageCalculationStrategy.create_physical_flat_plus_full_ad(50.0)
## 
## # 斩杀技能（需目标信息）：在 .tres 中配置 [code]TARGET_MISSING_HEALTH[/code] 等动态项。
## [/codeblock]
class_name DamageCalculationStrategy
extends Resource

## 伤害类型（物理/真实）
@export var damage_type: DamageType.Type = DamageType.Type.PHYSICAL

## 伤害加成项数组
## [br]每个加成项定义一种属性对伤害的贡献
@export var scalings: Array[DamageScaling] = []


## 物理伤害：[param base_damage] + 攻击力×1.0（静态结算，不依赖目标属性）。
static func create_physical_flat_plus_full_ad(base_damage: float) -> DamageCalculationStrategy:
	var strategy := DamageCalculationStrategy.new()
	strategy.damage_type = DamageType.Type.PHYSICAL
	var flat := DamageScaling.new()
	flat.source = DamageScaling.ScalingSource.BASE_DAMAGE
	flat.coefficient = base_damage
	var ad := DamageScaling.new()
	ad.source = DamageScaling.ScalingSource.ATTACK_POWER
	ad.coefficient = 1.0
	strategy.scalings = [flat, ad]
	return strategy


## 检查是否需要目标信息
## [br]如果策略中包含需要目标信息的加成项（如 TARGET_MISSING_HEALTH），返回 true
func requires_target() -> bool:
	for scaling in scalings:
		if scaling.source == DamageScaling.ScalingSource.TARGET_MISSING_HEALTH:
			return true
	return false


## 计算静态伤害（只需要攻击者信息）
## [br]用于 Hitbox 生成时预计算伤害值
## @param caster: 攻击者实体；为 null 时仍累计 [enum DamageScaling.ScalingSource.BASE_DAMAGE]，攻击力项跳过（死亡自爆盒延迟结算等路径）
## @return: 计算后的伤害值
func calculate_static_damage(caster: Entity) -> float:
	var total_damage: float = 0.0

	for scaling in scalings:
		match scaling.source:
			DamageScaling.ScalingSource.BASE_DAMAGE:
				# 基础伤害：coefficient 就是伤害值本身
				total_damage += scaling.coefficient

			DamageScaling.ScalingSource.ATTACK_POWER:
				# 攻击力加成：攻击力 × 系数
				if not caster:
					continue
				var attack_power: float = caster.get_stat(StatType.Type.ATTACK_POWER)
				total_damage += attack_power * scaling.coefficient

			# 需要目标信息的加成项在静态计算中跳过
			DamageScaling.ScalingSource.TARGET_MISSING_HEALTH:
				# 动态策略，静态计算时跳过
				pass

	return max(0.0, total_damage)


## 仅结算依赖目标生命值的动态项（与 [method calculate_static_damage] 互补，供施法者已释放时的兜底）。
func calculate_target_missing_health_contribution(target: Entity) -> float:
	if not target:
		return 0.0
	var total_damage: float = 0.0
	for scaling in scalings:
		if scaling.source != DamageScaling.ScalingSource.TARGET_MISSING_HEALTH:
			continue
		var target_health = target.get_component(HealthComponent)
		if not target_health:
			continue
		var missing_hp: float = target_health.max_health - target_health.current_health
		total_damage += missing_hp * scaling.coefficient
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
