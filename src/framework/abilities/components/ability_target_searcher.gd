## 技能目标搜索组件 (Ability Target Searcher)
## 负责寻找符合技能释放条件的目标。
class_name AbilityTargetSearcher
extends AbilityComponent

## 搜索并返回符合条件的目标（Entity 或 Vector2）
func search_targets(_context: AbilityContext) -> Array:
	return []

func _activate(_context: AbilityContext) -> void:
	# 激活时自动搜索并填充 context
	var targets = search_targets(_context)
	if targets.size() > 0:
		_context.targets = targets
