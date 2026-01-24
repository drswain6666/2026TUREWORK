## 击退数据组件 (Knockback Component)
## 仅负责定义击退属性，供 Hitbox/Spawner 统一调用。
class_name KnockbackComponent
extends Node

@export_group("Settings")
## 击退力度
@export var knockback_force: float = 200.0

## 核心接口：注入击退力度
func apply_to_damage_data(data: DamageData) -> void:
	data.knockback_force = knockback_force
