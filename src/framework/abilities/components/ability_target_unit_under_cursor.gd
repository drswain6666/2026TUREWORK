class_name AbilityTargetUnitUnderCursor
extends AbilityTargetSearcher


func _ready() -> void:
	target_type = TargetType.UNIT_TARGET
	requires_target = true


func search_targets(context: AbilityContext) -> Array:
	if context == null or context.caster == null:
		return []

	var is_player: bool = context.caster.is_in_group("character")
	var under_cursor: Node = _get_enemy_under_cursor(context)
	if under_cursor != null:
		return [under_cursor]

	if is_player and _current_selected_entity != null:
		var selected: Node = _current_selected_entity
		if is_instance_valid(selected) and selected.is_in_group("enemy") and selected != context.caster:
			if _is_player_visible_enemy_target(context, selected) and _is_target_in_range(selected, context):
				return [selected]

	if is_player:
		var state_target: Node2D = _get_combat_state_target_entity(context)
		if state_target != null and is_instance_valid(state_target) and state_target.is_in_group("enemy"):
			if _is_player_visible_enemy_target(context, state_target) and _is_target_in_range(state_target, context):
				return [state_target]

	return []


func _get_enemy_under_cursor(context: AbilityContext) -> Node:
	var space_state: PhysicsDirectSpaceState2D = context.caster.get_world_2d().direct_space_state
	if space_state == null:
		return null
	var camera: Camera2D = get_window().get_camera_2d()
	if camera == null:
		return null
	var mouse_pos: Vector2 = camera.get_global_mouse_position()
	var query := PhysicsPointQueryParameters2D.new()
	query.position = mouse_pos
	query.collision_mask = CollisionConfig.get_character_interaction_mask()
	query.collide_with_areas = true
	var results: Array[Dictionary] = space_state.intersect_point(query)
	for res: Dictionary in results:
		var collider: Object = res.collider
		var found_entity: Node = null
		if collider is InteractableComponent:
			found_entity = (collider as InteractableComponent).entity
		else:
			found_entity = NodeUtils.get_first_parent_of_type(collider, Entity)
		if found_entity != null and found_entity.is_in_group("enemy") and found_entity != context.caster:
			if _is_player_visible_enemy_target(context, found_entity) and _is_target_in_range(found_entity, context):
				return found_entity
	return null
