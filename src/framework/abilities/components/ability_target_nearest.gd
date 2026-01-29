## 玩家选中目标搜索器 (Ability Target Selected)
##
## 获取玩家鼠标选中的敌人作为技能目标。
## [br]继承自 [AbilityTargetSearcher]，用于需要玩家选中敌人的技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 单体目标技能（如盖伦R、薇恩E）
## [br]• 需要玩家选中敌人的技能
## [br][br]
## [b]工作原理：[/b]
## [codeblock]
## 1. 优先从 EventBus.current_selected_entity 获取选中的敌人（左键点击敌人）
## 2. 如果没有选中，从 CommandReceiver 获取攻击目标（右键点击敌人）
## 3. 如果都没有，从鼠标位置查找敌人（兼容旧逻辑）
## 4. 如果都没有，返回空数组（会触发"需要选中敌人"提示）
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 需要玩家先选中敌人才能施放
## [br]• 如果没有选中敌人，会显示"需要选中敌人"提示
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetNearest
extends AbilityTargetSearcher


func _ready() -> void:
	target_type = TargetType.UNIT_TARGET
	requires_target = true  # 需要目标才能施放


## 搜索玩家选中的敌人作为目标
## [br]注意：敌人AI使用时不进行范围验证，允许敌人"看到"目标以便追击
func search_targets(context: AbilityContext) -> Array:
	if not context.caster:
		return []
	
	# 判断是否是敌人AI（敌人不在 "character" 组中）
	var is_enemy_ai = not context.caster.is_in_group("character")
	
	# 优先级1：从 EventBus 获取当前选中的敌人（仅玩家使用）
	if not is_enemy_ai and EventBus.current_selected_entity:
		var selected = EventBus.current_selected_entity
		# 验证选中的实体是否有效且是敌人
		if is_instance_valid(selected) and selected.is_in_group("enemy") and selected != context.caster:
			# 玩家使用时验证范围
			if _is_target_in_range(selected, context):
				return [selected]
	
	# 优先级2：从 CommandReceiver 获取攻击目标（右键点击敌人时，仅玩家使用）
	if not is_enemy_ai:
		var command_receiver = context.caster.get_component(CommandReceiverComponent)
		if command_receiver:
			var target_entity = command_receiver.get_target_entity()
			if target_entity and is_instance_valid(target_entity) and target_entity.is_in_group("enemy"):
				# 玩家使用时验证范围
				if _is_target_in_range(target_entity, context):
					return [target_entity]
	
	# 优先级3：从鼠标位置查找敌人（仅玩家使用）
	if not is_enemy_ai:
		var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
		var space_state = context.caster.get_world_2d().direct_space_state
		if space_state:
			var query := PhysicsPointQueryParameters2D.new()
			query.position = mouse_pos
			query.collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_ENEMY])
			query.collide_with_areas = true
			
			var results: Array[Dictionary] = space_state.intersect_point(query)
			for res: Dictionary in results:
				var collider: Object = res.collider
				var entity: Node = NodeUtils.get_first_parent_of_type(collider, Entity)
				
				if entity and entity.is_in_group("enemy") and entity != context.caster:
					# 玩家使用时验证范围
					if _is_target_in_range(entity, context):
						return [entity]
	
	# 敌人AI：使用 SensorComponent 查找最近敌人（不验证范围，允许敌人"看到"目标）
	if is_enemy_ai:
		var sensor = context.caster.get_component(SensorComponent)
		if sensor:
			var target = sensor.get_nearest_enemy()
			if target and target != context.caster:
				return [target]
	
	return []
