## 鼠标指向的单位目标搜索器 (Ability Target Unit Under Cursor)
##
## 获取鼠标位置下的敌人单位作为技能目标；若鼠标下无敌人，则回退到「选中实体」或「攻击目标」。
## [br]继承自 [AbilityTargetSearcher]，用于需要点击敌人施放的技能（如盖伦R、薇恩E）。
## [br][br]
## [b]工作原理（通用方案，与选中红描边一致）：[/b]
## [codeblock]
## 1. 优先：鼠标下的敌人（物理点查询）
## 2. 回退：当前选中的敌人（左键选中，红描边）
## 3. 回退：攻击目标（右键点击敌人）
## [/codeblock]
## [br]这样玩家选中敌人后按技能键即可施放，无需鼠标一直压在敌人身上。
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTargetUnitUnderCursor
extends AbilityTargetSearcher


func _ready() -> void:
	target_type = TargetType.UNIT_TARGET
	requires_target = true


## 搜索目标：优先鼠标下敌人，回退到选中实体 / 攻击目标（仅玩家）
func search_targets(context: AbilityContext) -> Array:
	if not context.caster:
		return []
	
	var is_player = context.caster.is_in_group("character")
	
	# 1. 优先：鼠标下的敌人
	var under_cursor = _get_enemy_under_cursor(context)
	if under_cursor:
		return [under_cursor]
	
	# 2. 回退（仅玩家）：当前选中的敌人（红描边）
	if is_player and _current_selected_entity:
		var selected = _current_selected_entity
		if is_instance_valid(selected) and selected.is_in_group("enemy") and selected != context.caster:
			if _is_target_in_range(selected, context):
				return [selected]
	
	# 3. 回退（仅玩家）：攻击目标（右键点的敌人）
	if is_player:
		var command_receiver = context.caster.get_component(CommandReceiverComponent)
		if command_receiver:
			var target_entity = command_receiver.get_target_entity()
			if target_entity and is_instance_valid(target_entity) and target_entity.is_in_group("enemy"):
				if _is_target_in_range(target_entity, context):
					return [target_entity]
	
	return []


## 获取鼠标位置下的第一个在范围内的敌人。
## [br]与玩家点击/悬停使用相同掩码（ENEMY + INTERACTABLE），避免红描边（悬停 Interactable）时点查询只查 ENEMY 漏检。
func _get_enemy_under_cursor(context: AbilityContext) -> Node:
	var space_state = context.caster.get_world_2d().direct_space_state
	if not space_state:
		return null
	var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
	var query := PhysicsPointQueryParameters2D.new()
	query.position = mouse_pos
	# 与玩家输入一致：同时查 ENEMY 与 INTERACTABLE，否则悬停红描边（Interactable）时可能查不到
	query.collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_ENEMY, CollisionConfig.LAYER_INTERACTABLE])
	query.collide_with_areas = true
	var results: Array[Dictionary] = space_state.intersect_point(query)
	for res: Dictionary in results:
		var collider: Object = res.collider
		var entity: Node = null
		if collider is InteractableComponent:
			entity = (collider as InteractableComponent).entity
		else:
			entity = NodeUtils.get_first_parent_of_type(collider, Entity)
		if entity and entity.is_in_group("enemy") and entity != context.caster:
			if _is_target_in_range(entity, context):
				return entity
	return null
