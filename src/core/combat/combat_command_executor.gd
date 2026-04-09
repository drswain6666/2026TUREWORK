class_name CombatCommandExecutor
extends RefCounted


static func execute(entity: Entity, command: CombatCommand) -> void:
	if entity == null or command == null:
		return
	if entity.get_instance_id() != command.actor_id:
		return

	match command.type:
		CombatCommand.Type.STOP:
			_apply_stop_motion(entity)
		CombatCommand.Type.CAST_ABILITY:
			_execute_cast_ability(entity, command)
		_:
			return


static func _apply_stop_motion(entity: Entity) -> void:
	if entity == null:
		return
	entity.velocity = Vector2.ZERO
	var mover: MoverComponent = entity.get_component(MoverComponent) as MoverComponent
	if mover:
		mover.stop()


static func _execute_cast_ability(entity: Entity, command: CombatCommand) -> void:
	var controller: AbilityController = entity.get_component(AbilityController) as AbilityController
	if controller == null:
		return
	var ability: Ability = _resolve_ability(controller, command)
	if ability == null:
		return
	var injected_context: AbilityContext = null
	if command.target_id != 0:
		var target_node: Node = CombatEntityRegistry.get_entity(command.target_id)
		if target_node != null:
			injected_context = AbilityContext.new(entity, ability)
			injected_context.targets = [target_node]
	elif entity.has_method("get_combat_blackboard"):
		var bb: CombatBlackboard = entity.get_combat_blackboard() as CombatBlackboard
		if bb != null:
			var approach_point: Vector2 = bb.consume_pending_approach_point(CombatBlackboard.Writer.EXECUTOR)
			if approach_point == Vector2.ZERO:
				controller.execute_combat_cast_command(ability, injected_context)
				return
			injected_context = AbilityContext.new(entity, ability)
			injected_context.targets = [approach_point]
	controller.execute_combat_cast_command(ability, injected_context)


static func _resolve_ability(controller: AbilityController, command: CombatCommand) -> Ability:
	if command.ability_slot >= 0:
		var by_slot: Ability = controller.get_ability_by_slot(command.ability_slot)
		if by_slot != null:
			return by_slot
	if not command.ability_id.is_empty():
		for ability: Ability in controller.abilities:
			if ability != null and ability.stats != null and ability.stats.skill_id == command.ability_id:
				return ability
	if command.ability_instance_id != 0:
		for ability: Ability in controller.abilities:
			if ability != null and ability.get_instance_id() == command.ability_instance_id:
				return ability
		var extras: Array[Ability] = [
			controller.basic_attack,
			controller.passive_ability,
			controller.slot_1,
			controller.slot_2,
			controller.slot_3,
			controller.slot_4,
			controller.slot_reload,
			controller.slot_interaction,
			controller.slot_d,
		]
		for ability_ex: Ability in extras:
			if ability_ex != null and ability_ex.get_instance_id() == command.ability_instance_id:
				return ability_ex
	return null
