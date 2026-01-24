## 技能目标搜索组件 (Ability Target Searcher)
## 负责寻找符合技能释放条件的目标。
class_name AbilityTargetSearcher
extends AbilityComponent

## 搜索并返回符合条件的目标（Entity 或 Vector2）
func search_targets(_context: AbilityContext) -> Array:
	return []

func _activate(context: AbilityContext) -> void:
	# 激活时自动搜索并填充 context
	var targets = search_targets(context)
	if targets.size() > 0:
		context.targets = targets
		
		# 自动同步施法者朝向到首个目标（符合 MOBA 逻辑）
		var first_target = targets[0]
		var target_pos: Vector2
		
		if first_target is Node2D:
			target_pos = first_target.global_position
		elif first_target is Vector2:
			target_pos = first_target
		else:
			return

		if context.caster and target_pos != Vector2.ZERO:
			var dir = (target_pos - context.caster.global_position).normalized()
			if dir.length() > 0.1:
				context.caster.facing_direction = dir
