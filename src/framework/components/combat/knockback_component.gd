## 击退数据组件 (Knockback Component) — 已弃用
## 此前设计为“注入击退力度”，但从未被 Hitbox/Hurtbox 调用，已从技能场景中移除。
## [br]击退现由 [HitEffectData] 的 [member HitEffectData.knockback_force] 统一提供，技能通过 [HitEffectComponent] 配置受击效果（含击退）。保留本脚本仅作兼容，新技能请使用 HitEffectComponent + standard_hit/heavy_hit。
class_name KnockbackComponent
extends Node

@export_group("设置")
## 击退力度
@export var knockback_force: float = 200.0

## 核心接口：注入击退力度
func apply_to_damage_data(data: DamageData) -> void:
	data.knockback_force = knockback_force
