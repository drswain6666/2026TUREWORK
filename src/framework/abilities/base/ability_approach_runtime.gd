## Ability approach-cast helpers.
##
## Keeps the move-then-cast coordination outside the main controller.
class_name AbilityApproachRuntime
extends RefCounted


static func bind_command_receiver_for_approach(controller: AbilityController) -> void:
	if controller.entity == null or not controller.entity.is_in_group("character"):
		return
	var receiver: CommandReceiverComponent = controller.entity.get_component(CommandReceiverComponent)
	if receiver == null:
		return
	if controller._approach_command_hooks_bound:
		return
	receiver.command_completed.connect(controller._on_approach_command_completed)
	receiver.command_changed.connect(controller._on_approach_command_changed)
	controller._approach_command_hooks_bound = true


static func disconnect_approach_command_hooks(controller: AbilityController) -> void:
	if controller.entity == null or not controller._approach_command_hooks_bound:
		controller._approach_command_hooks_bound = false
		return
	var receiver: CommandReceiverComponent = controller.entity.get_component(CommandReceiverComponent)
	if receiver:
		if receiver.command_completed.is_connected(controller._on_approach_command_completed):
			receiver.command_completed.disconnect(controller._on_approach_command_completed)
		if receiver.command_changed.is_connected(controller._on_approach_command_changed):
			receiver.command_changed.disconnect(controller._on_approach_command_changed)
	controller._approach_command_hooks_bound = false


static func cancel_pending_approach_cast(controller: AbilityController) -> void:
	if controller._pending_approach_ability == null:
		return
	var stand: Vector2 = controller._pending_stand_point
	controller._pending_approach_ability = null
	controller._pending_aim_point = Vector2.ZERO
	controller._pending_stand_point = Vector2.ZERO
	if controller.entity == null or not is_instance_valid(controller.entity):
		return
	var receiver: CommandReceiverComponent = controller.entity.get_component(CommandReceiverComponent) as CommandReceiverComponent
	if receiver == null or receiver.current_command == null:
		return
	var cmd: PlayerCommand = receiver.current_command
	if cmd.type != PlayerCommand.Type.MOVE_TO_POS:
		return
	if cmd.target_position.distance_to(stand) <= controller._APPROACH_MOVE_MATCH_EPS_PX:
		receiver.clear_command()


static func try_start_approach_ground_cast(controller: AbilityController, ability: Ability) -> bool:
	if controller.entity == null or not controller.entity.is_in_group("character"):
		return false
	if AbilityApproachGroundCast.find_on(ability) == null:
		return false
	var receiver: CommandReceiverComponent = controller.entity.get_component(CommandReceiverComponent)
	if receiver == null:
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
	receiver.current_command = PlayerCommand.move_to(stand_point)
	return true


static func on_approach_command_changed(controller: AbilityController, new_cmd: PlayerCommand) -> void:
	if controller._pending_approach_ability == null:
		return
	if new_cmd == null:
		return
	if new_cmd.type != PlayerCommand.Type.MOVE_TO_POS:
		cancel_pending_approach_cast(controller)
		return
	if new_cmd.target_position.distance_to(controller._pending_stand_point) > controller._APPROACH_MOVE_MATCH_EPS_PX:
		cancel_pending_approach_cast(controller)


static func on_approach_command_completed(controller: AbilityController, old_cmd: PlayerCommand) -> void:
	if controller._pending_approach_ability == null:
		return
	if old_cmd == null or old_cmd.type != PlayerCommand.Type.MOVE_TO_POS:
		cancel_pending_approach_cast(controller)
		return
	var ability: Ability = controller._pending_approach_ability
	var aim_point: Vector2 = controller._pending_aim_point
	cancel_pending_approach_cast(controller)
	var cast_range: float = AbilityApproachGroundCast.get_cast_range_for(ability, controller.entity)
	var caster_pos: Vector2 = controller._get_caster_physics_position()
	if caster_pos.distance_to(aim_point) > cast_range + controller._APPROACH_CAST_RANGE_SLACK_PX:
		push_warning("[AbilityController] Approach cast is still out of range after movement; cast cancelled")
		return
	var context := AbilityContext.new(controller.entity, ability)
	context.targets = [aim_point]
	controller.trigger_ability(ability, context)
