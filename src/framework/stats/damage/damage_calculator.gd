## 伤害计算器 (Damage Calculator)
## 静态工具类，负责根据攻击者属性计算最终伤害。
## 公式：最终伤害 = 技能伤害 + 攻击力 × 攻击力系数
class_name DamageCalculator


## 伤害计算结果结构
class DamageResult extends RefCounted:
	var final_damage: float = 0.0   # 最终伤害
	var skill_damage: float = 0.0   # 技能固定伤害
	var attack_power: float = 0.0   # 攻击力加成部分
	var is_critical: bool = false   # 是否暴击（详细接口未写入；命中路径见 [method roll_critical_on_damage]）


## 计算最终伤害（简化接口）
## @param skill_damage: 技能的固定伤害值
## @param attacker: 攻击者实体
## @param defender: 防御者实体（当前未使用，预留）
## @param ability_stats: 技能配置资源（可选，用于读取 attack_scaling）
## @return: 计算后的最终伤害值
static func calculate_damage(
	skill_damage: float,
	attacker: Node,
	defender: Node,
	ability_stats = null
) -> float:
	var result = calculate_damage_detailed(skill_damage, attacker, defender, ability_stats)
	return result.final_damage


## 计算伤害并返回详细结果（用于战斗日志、飘字等）
## 公式：final_damage = skill_damage + attack_power × attack_scaling
static func calculate_damage_detailed(
	skill_damage: float,
	attacker: Node,
	_defender: Node,
	ability_stats = null
) -> DamageResult:
	var result = DamageResult.new()
	
	# 1. 记录技能固定伤害
	result.skill_damage = skill_damage
	
	# 2. 获取攻击者攻击力
	var atk: float = _get_stat_from_node(attacker, StatType.Type.ATTACK_POWER)
	
	# 3. 获取攻击力系数（默认 1.0）
	var scaling: float = 1.0
	if ability_stats and ability_stats.parameters.has("attack_scaling"):
		scaling = ability_stats.parameters["attack_scaling"]
	
	# 4. 计算攻击力加成部分
	result.attack_power = atk * scaling
	
	# 5. 计算最终伤害
	result.final_damage = result.skill_damage + result.attack_power
	result.final_damage = max(0.0, result.final_damage)
	
	return result


## 从节点获取属性值的辅助方法
static func _get_stat_from_node(node: Node, stat_type: int) -> float:
	if node == null:
		return 0.0
	
	# 尝试调用 get_stat 方法（优先使用属性系统）
	if node.has_method("get_stat"):
		return node.get_stat(stat_type)
	
	# 回退方案：直接读取 stats 资源
	if "stats" in node and node.stats != null:
		var stats = node.stats
		match stat_type:
			StatType.Type.ATTACK_POWER:
				return stats.attack_power if "attack_power" in stats else 10.0
	
	return 0.0


# ========== 防御减免计算 ==========

## 计算防御减免系数
## @param defense: 防御值
## @return: 伤害保留比例（0-1）
## 公式：伤害保留比例 = 100 / (100 + 防御值)
## 例如：防御50 → 100/(100+50) = 0.667，即受到66.7%伤害，减免33.3%
static func calculate_defense_multiplier(defense: float) -> float:
	return 100.0 / (100.0 + max(0.0, defense))


## 命中时暴击骰：在防御减免 [b]之前[/b]对本次伤害倍率（与 [member EntityDamageApplier] 顺序一致）。
## 返回 [code]{"damage": float, "is_critical": bool}[/code]。
static func roll_critical_on_damage(base_damage: float, attacker: Node) -> Dictionary:
	var dmg: float = maxf(0.0, base_damage)
	if dmg <= 0.0:
		return {"damage": dmg, "is_critical": false}
	if attacker == null or not is_instance_valid(attacker):
		return {"damage": dmg, "is_critical": false}
	if not attacker.has_method("get_stat"):
		return {"damage": dmg, "is_critical": false}
	var rate: float = float(attacker.get_stat(StatType.Type.CRIT_RATE))
	var mult: float = float(attacker.get_stat(StatType.Type.CRIT_DAMAGE))
	if rate <= 0.0:
		return {"damage": dmg, "is_critical": false}
	rate = clampf(rate, 0.0, 1.0)
	if mult < 1.0:
		mult = 1.0
	if randf() < rate:
		return {"damage": dmg * mult, "is_critical": true}
	return {"damage": dmg, "is_critical": false}
