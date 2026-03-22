## 伤害类型枚举 (Damage Type Enumeration)
##
## 定义伤害类型，用于决定防御减免的计算方式。
class_name DamageType

enum Type {
	## 物理伤害：受防御力减免
	PHYSICAL,
	## 真实伤害：无视所有防御
	TRUE,
	# MAGIC,  # 魔法伤害（预留，后续扩展）
}
