class_name CombatArbiter
extends RefCounted


static func arbitrate(entity: Entity, intent: CombatIntent) -> Dictionary:
	if entity == null or intent == null:
		return _reject(CombatRejectReason.Type.INVALID_INTENT)
	if intent.actor_id != entity.get_instance_id():
		return _reject(CombatRejectReason.Type.INVALID_ACTOR)

	var command := CombatCommand.new()
	command.actor_id = intent.actor_id

	match intent.kind:
		CombatIntent.Kind.MOVE_TO_POSITION:
			command.type = CombatCommand.Type.MOVE_TO_POSITION
			command.target_position = intent.target_position
			return _ok(command)
		CombatIntent.Kind.ATTACK_MOVE_TO_POSITION:
			command.type = CombatCommand.Type.ATTACK_MOVE_TO_POSITION
			command.target_position = intent.target_position
			return _ok(command)
		CombatIntent.Kind.ATTACK_TARGET:
			if intent.target_id == 0:
				return _reject(CombatRejectReason.Type.INVALID_TARGET)
			command.type = CombatCommand.Type.CHASE_TARGET
			command.target_id = intent.target_id
			return _ok(command)
		CombatIntent.Kind.STOP:
			command.type = CombatCommand.Type.STOP
			return _ok(command)
		CombatIntent.Kind.CAST_ABILITY_INSTANCE, CombatIntent.Kind.CAST_ABILITY_ID, CombatIntent.Kind.CAST_ABILITY_SLOT:
			var ability_controller: AbilityController = entity.get_component(AbilityController) as AbilityController
			if ability_controller == null:
				return _reject(CombatRejectReason.Type.MISSING_COMPONENT)
			var ability: Ability = _resolve_ability(ability_controller, intent)
			if ability == null:
				return _reject(CombatRejectReason.Type.ABILITY_NOT_FOUND)
			if ability_controller.cooldowns.get(ability, 0.0) > 0.0:
				return _reject(CombatRejectReason.Type.ABILITY_COOLDOWN)
			if ability.is_casting:
				return _reject(CombatRejectReason.Type.ABILITY_CASTING)
			command.type = CombatCommand.Type.CAST_ABILITY
			command.ability_instance_id = ability.get_instance_id()
			command.ability_id = intent.ability_id
			command.ability_slot = intent.ability_slot
			command.target_id = intent.target_id
			return _ok(command)
		_:
			return _reject(CombatRejectReason.Type.UNSUPPORTED_INTENT)


static func _resolve_ability(controller: AbilityController, intent: CombatIntent) -> Ability:
	if controller == null:
		return null
	if intent.kind == CombatIntent.Kind.CAST_ABILITY_SLOT and intent.ability_slot >= 0:
		return controller.get_ability_by_slot(intent.ability_slot)
	if intent.kind == CombatIntent.Kind.CAST_ABILITY_ID and not intent.ability_id.is_empty():
		for ability: Ability in controller.abilities:
			if ability != null and ability.stats != null and ability.stats.skill_id == intent.ability_id:
				return ability
	if intent.ability_instance_id != 0:
		for ability: Ability in controller.abilities:
			if ability != null and ability.get_instance_id() == intent.ability_instance_id:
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
			if ability_ex != null and ability_ex.get_instance_id() == intent.ability_instance_id:
				return ability_ex
	return null


static func _ok(command: CombatCommand) -> Dictionary:
	return {"ok": true, "command": command, "reason": CombatRejectReason.Type.NONE}


static func _reject(reason: int) -> Dictionary:
	return {"ok": false, "command": null, "reason": reason}
