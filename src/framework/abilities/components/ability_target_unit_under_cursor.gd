## 鼠标指向的单位目标搜索器 (Ability Target Unit Under Cursor)
##
## 获取鼠标位置下的敌人单位作为技能目标。
## [br]继承自 [AbilityTargetSearcher]，用于需要点击敌人施放的技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 单体目标技能（如剑圣Q）
## [br]• 需要精确选择敌人的技能
## [br][br]
## [b]工作原理：[/b]
## [codeblock]
## 1. 获取鼠标世界坐标
## 2. 使用物理查询查找鼠标下的敌人
## 3. 返回找到的第一个敌人
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 如果鼠标下没有敌人，返回空数组
## [br]• 需要目标才能施放（requires_target = true）
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetUnitUnderCursor
extends AbilityTargetSearcher


func _ready() -> void:
	target_type = TargetType.UNIT_TARGET
	requires_target = true


## 搜索鼠标位置下的敌人单位
func search_targets(context: AbilityContext) -> Array:
	if not context.caster:
		return []
	
	var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
	
	# 使用物理查询查找鼠标下的敌人
	var space_state = context.caster.get_world_2d().direct_space_state
	if not space_state:
		return []
	
	var query := PhysicsPointQueryParameters2D.new()
	query.position = mouse_pos
	query.collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_ENEMY])
	query.collide_with_areas = true
	
	var results: Array[Dictionary] = space_state.intersect_point(query)
	
	# 返回找到的第一个敌人实体
	for res: Dictionary in results:
		var collider: Object = res.collider
		var entity: Node = NodeUtils.get_first_parent_of_type(collider, Entity)
		
		if entity and entity.is_in_group("enemy"):
			# 确保不是自己
			if entity != context.caster:
				# 验证目标是否在技能范围内
				if _is_target_in_range(entity, context):
					return [entity]
	
	return []
