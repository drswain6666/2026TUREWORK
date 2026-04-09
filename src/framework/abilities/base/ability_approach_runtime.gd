## Ability approach-cast helpers.
##
## Keeps the move-then-cast coordination outside the main controller.
class_name AbilityApproachRuntime
extends RefCounted


static func cancel_pending_approach_cast(controller: AbilityController) -> void:
	if controller._pending_approach_ability == null:
		return
	var stand: Vector2 = controller._pending_stand_point
	controller._pending_approach_ability = null
	controller._pending_aim_point = Vector2.ZERO
	controller._pending_stand_point = Vector2.ZERO
	if controller.entity == null or not is_instance_valid(controller.entity):
		return
	if not controller.entity.has_method("get_combat_actor_state"):
		return
	var st: CombatActorState = controller.entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return
	if (
		st.current_command == CombatCommand.Type.MOVE_TO_POSITION
		or st.current_command == CombatCommand.Type.ATTACK_MOVE_TO_POSITION
	) and st.target_position.distance_to(stand) <= controller._APPROACH_MOVE_MATCH_EPS_PX:
		CombatInputGateway.submit_intent(
			CombatIntent.stop(controller.entity.get_instance_id(), CombatIntent.Source.SYSTEM)
		)


static func try_start_approach_ground_cast(controller: AbilityController, ability: Ability) -> bool:
	if controller.entity == null or not controller.entity.is_in_group("character"):
		return false
	if AbilityApproachGroundCast.find_on(ability) == null:
		return false
	var aim_point: Vector2 = AbilityApproachGroundCast.get_cursor_aim_world(controller.entity)
	var cast_range: float = AbilityApproachGroundCast.get_cast_range_for(ability, controller.entity)
	var caster_pos: Vector2 = controller._get_caster_physics_position()
	if cast_range >= 999000.0:
		return false
	if caster_pos.distance_to(aim_point) <= cast_range + 0.5:
		return false
	var dir: Vector2 = aim_point - caster_pos
	if dir.length_squared() < 0.0001:
		return false
	var stand_point: Vector2 = aim_point - dir.normalized() * cast_range
	var pf: PathfindingComponent = controller.entity.get_component(PathfindingComponent) as PathfindingComponent
	if pf:
		stand_point = pf.snap_target_to_navigation_map(stand_point)
	controller._pending_approach_ability = ability
	controller._pending_aim_point = aim_point
	controller._pending_stand_point = stand_point
	CombatInputGateway.submit_intent(
		CombatIntent.move_to_position(
			controller.entity.get_instance_id(),
			stand_point,
			CombatIntent.Source.SYSTEM
		)
	)
	return true


static func process_pending_approach(controller: AbilityController) -> void:
	if controller._pending_approach_ability == null:
		return
	if controller.entity == null or not is_instance_valid(controller.entity):
		cancel_pending_approach_cast(controller)
		return
	if not controller.entity.has_method("get_combat_actor_state"):
		cancel_pending_approach_cast(controller)
		return
	var st: CombatActorState = controller.entity.get_combat_actor_state() as CombatActorState
	if st == null:
		cancel_pending_approach_cast(controller)
		return
	if (
		st.current_command == CombatCommand.Type.MOVE_TO_POSITION
		or st.current_command == CombatCommand.Type.ATTACK_MOVE_TO_POSITION
	):
		if st.target_position.distance_to(controller._pending_stand_point) > controller._APPROACH_MOVE_MATCH_EPS_PX:
			cancel_pending_approach_cast(controller)
			return
	else:
		var actor_pos: Vector2 = controller._get_caster_physics_position()
		if actor_pos.distance_to(controller._pending_stand_point) > controller._APPROACH_MOVE_MATCH_EPS_PX:
			cancel_pending_approach_cast(controller)
			return
		if st.current_command == CombatCommand.Type.CAST_ABILITY:
			controller._pending_approach_ability = null
			controller._pending_aim_point = Vector2.ZERO
			controller._pending_stand_point = Vector2.ZERO
			return
	_attempt_cast_after_approach(controller)


static func _attempt_cast_after_approach(controller: AbilityController) -> void:
	if controller._pending_approach_ability == null:
		return
	var ability: Ability = controller._pending_approach_ability
	var aim_point: Vector2 = controller._pending_aim_point
	controller._pending_approach_ability = null
	controller._pending_aim_point = Vector2.ZERO
	controller._pending_stand_point = Vector2.ZERO
	if ability == null:
		return
	var cast_range: float = AbilityApproachGroundCast.get_cast_range_for(ability, controller.entity)
	var caster_pos: Vector2 = controller._get_caster_physics_position()
	if caster_pos.distance_to(aim_point) > cast_range + controller._APPROACH_CAST_RANGE_SLACK_PX:
		cancel_pending_approach_cast(controller)
		push_warning("[AbilityController] Approach cast is still out of range after movement; cast cancelled")
		return
	if controller.entity != null and controller.entity.has_method("get_combat_blackboard"):
		var bb: CombatBlackboard = controller.entity.get_combat_blackboard() as CombatBlackboard
		if bb != null:
			bb.set_pending_approach_point(aim_point, CombatBlackboard.Writer.EXECUTOR)
	CombatInputGateway.submit_intent(
		CombatIntent.cast_ability_by_instance(
			controller.entity.get_instance_id(),
			ability.get_instance_id(),
			CombatIntent.Source.SYSTEM
		)
	)
