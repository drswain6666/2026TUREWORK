## 目标搜索器基类 (Ability Target Searcher)
##
## 技能目标搜索组件的抽象基类。
## [br]负责寻找符合条件的目标并填充到 [AbilityContext]。
## [br][br]
## [b]内置搜索器类型：[/b]
## [br]• [AbilityTargetNearest] - 搜索最近敌人
## [br]• [AbilityTargetCursor] - 使用鼠标位置
## [br]• [AbilityTargetCharacter] - 搜索角色
## [br][br]
## [b]工作流程：[/b]
## [codeblock]
## 1. _activate() 被调用
## 2. 调用 search_targets() 获取目标列表
## 3. 将结果填充到 context.targets
## 4. 自动同步施法者朝向到首个目标
## [/codeblock]
## [br]
## [b]创建自定义搜索器：[/b]
## [codeblock]
## class_name MyTargetSearcher extends AbilityTargetSearcher
## 
## func search_targets(context: AbilityContext) -> Array:
##     # 自定义搜索逻辑
##     return [找到的目标]
## [/codeblock]
## [br]
## [b]返回值类型：[/b]
## [br]可以返回 [Entity] 节点或 [Vector2] 位置。
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetSearcher
extends AbilityComponent


## 搜索并返回符合条件的目标。
## [br]子类必须重写此方法实现具体搜索逻辑。
## [br][br]
## @param context 技能上下文
## @return 目标数组（Entity 或 Vector2）
func search_targets(_context: AbilityContext) -> Array:
	return []


func _activate(context: AbilityContext) -> void:
	# 激活时自动搜索并填充 context
	var targets = search_targets(context)
	if targets.size() > 0:
		context.targets = targets
		
		# 自动同步施法者朝向到首个目标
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
