## 伤害加成项 (Damage Scaling)
##
## 定义一种属性对伤害的加成方式。
## [br]通过组合多个加成项，可以实现复杂的伤害计算公式。
## [br][br]
## [b]示例：[/b]
## [br]• BASE_DAMAGE, coefficient=150.0 → 基础伤害150
## [br]• ATTACK_POWER, coefficient=1.0 → 攻击力×1.0
## [br]• TARGET_MISSING_HEALTH, coefficient=0.25 → 目标已损失生命值×25%
class_name DamageScaling
extends Resource

enum ScalingSource {
	## 基础伤害（固定值）
	BASE_DAMAGE,
	## 攻击力
	ATTACK_POWER,
	## 目标已损失生命值
	TARGET_MISSING_HEALTH,
	# 预留扩展：
	# TARGET_MAX_HEALTH,     # 目标最大生命值
	# CASTER_MAX_HEALTH,     # 施法者最大生命值
	# SPELL_POWER,           # 法术强度
}

## 加成来源
@export var source: ScalingSource = ScalingSource.BASE_DAMAGE

## 加成系数
## [br]对于 BASE_DAMAGE，coefficient 就是伤害值本身
## [br]对于其他来源，coefficient 是倍数（如 0.25 表示 25%）
@export var coefficient: float = 1.0
