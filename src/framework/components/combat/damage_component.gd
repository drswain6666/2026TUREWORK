## 伤害逻辑组件 (Damage Component)
## 负责定义伤害数值。现在统一由 Hitbox/Spawner 触发应用。
class_name DamageComponent
extends Node

@export_group("Settings")
## 伤害数值
@export var damage_amount: float = 10.0

## 核心接口：为战斗流水线注入数据
func apply_to_damage_data(data: DamageData) -> void:
	data.amount = damage_amount
