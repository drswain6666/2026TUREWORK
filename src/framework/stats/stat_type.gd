## 属性类型枚举 (Stat Type Enumeration)
## 定义游戏中所有可修饰的属性类型，作为属性系统的核心标识符。
class_name StatType

enum Type {
	# ========== 实体基础属性 ==========
	## 最大生命值
	MAX_HEALTH,
	## 当前生命值（通常不被修饰器直接修改）
	CURRENT_HEALTH,
	## 移动速度
	MOVE_SPEED,
	## 质量（影响击退）
	MASS,
	
	# ========== 战斗属性 ==========
	## 攻击力：影响技能伤害输出
	ATTACK_POWER,
	## 防御力：减少受到的伤害
	DEFENSE,
	## 暴击率：0-1 之间的概率值
	CRIT_RATE,
	## 暴击伤害倍率：默认 1.5 倍
	CRIT_DAMAGE,
	
	# ========== 技能属性 ==========
	## 冷却缩减：百分比形式，0.2 表示缩减 20%
	COOLDOWN_REDUCTION,
	## 技能范围加成：百分比形式
	ABILITY_RANGE_BONUS,
}
