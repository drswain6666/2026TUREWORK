## 伤害数据载荷 (Damage Data)
## 在 Hitbox 和 Hurtbox 之间传递所有伤害相关信息（伤害量、击退力、施法者引用等）。
class_name DamageData
extends RefCounted

var amount: float = 0.0          # 伤害数值
var source_node: Node            # 来源节点（谁打出的伤害）
var damage_type: DamageType.Type = DamageType.Type.PHYSICAL  # 伤害类型（物理/真实）
var knockback_force: float = 0.0 # 击退力量
var direction: Vector2 = Vector2.ZERO # 伤害方向
var element_type: String = ""    # 属性（火、冰等）
var hit_effect: HitEffectData    # 打击表现配置
## 造成此次伤害的技能的 [member AbilityStats.skill_id]（若可解析）；用于击杀归因等。
var source_skill_id: StringName = &""
## 为 true 时 [EntityVisual] 等表现层不播放受击爆发粒子（DoT/中毒等由结算方置位；闪白/抖动仍可保留）。
var suppress_hit_particles: bool = false
## 是否暴击（由 [DamageCalculator.roll_critical_on_damage] 等在命中时写入，供飘字样式区分）。
var is_critical: bool = false

func _init(_amount: float = 0.0, _source: Node = null, _damage_type: DamageType.Type = DamageType.Type.PHYSICAL, _knockback: float = 0.0, _direction: Vector2 = Vector2.ZERO, _hit_effect: HitEffectData = null) -> void:
	self.amount = _amount
	self.source_node = _source
	self.damage_type = _damage_type
	self.knockback_force = _knockback
	self.direction = _direction
	self.hit_effect = _hit_effect
