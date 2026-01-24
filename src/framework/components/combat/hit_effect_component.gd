## 打击反馈逻辑组件 (Hit Effect Component)
## 负责注入打击感相关的视听反馈配置。
class_name HitEffectComponent
extends Node

@export var hit_effect_data: HitEffectData

## 核心接口：实现反馈逻辑注入
func apply_to_damage_data(data: DamageData) -> void:
	if hit_effect_data:
		data.hit_effect = hit_effect_data
