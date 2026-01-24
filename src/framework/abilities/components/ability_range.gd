## 技能范围组件 (Ability Range)
## 定义技能的有效释放距离。
class_name AbilityRange
extends AbilityComponent

## 获取该技能的实际范围（优先从绑定的 Stats 资源中获取）
func get_range() -> float:
	var ability = NodeUtils.get_first_parent_of_type(self, Ability)
	if ability and ability.stats:
		return ability.stats.ability_range
	
	# 如果未绑定资源，则返回 0，强制引导开发者通过数据驱动配置
	return 0.0

## 获取该技能的追踪半径（传感器感知的边界）
func get_tracking_range() -> float:
	var ability = NodeUtils.get_first_parent_of_type(self, Ability)
	if ability and ability.stats:
		return ability.stats.tracking_range
	return 0.0

## 该组件不参与 activate 流程，仅作为数据和查询接口
func _activate(_context: AbilityContext) -> void:
	pass
