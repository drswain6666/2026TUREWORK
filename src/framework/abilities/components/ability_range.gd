## 技能范围组件 (Ability Range)
## 定义技能的有效释放距离。
class_name AbilityRange
extends AbilityComponent

@export var attack_range: float = 100.0

## 获取该技能的实际范围（可结合 Stats 或 Buff 修正）
func get_range() -> float:
	var ability = get_parent() as Ability
	if ability and ability.stats:
		return ability.stats.ability_range
	return attack_range

## 该组件不参与 activate 流程，仅作为数据和查询接口
func _activate(_context: AbilityContext) -> void:
	pass
