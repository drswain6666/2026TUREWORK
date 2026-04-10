class_name ProgressionCommandExecutor
extends RefCounted

const AttributeProgressionRuntimeScript = preload("res://src/framework/stats/attribute/attribute_progression_runtime.gd")
const ProgressionCommandScript = preload("res://src/core/progression/progression_command.gd")
const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")
const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")
const EntityProgressionRuntimeScript = preload("res://src/framework/entities/entity_progression_runtime.gd")


static func execute(entity: Entity, command: Variant) -> bool:
	if entity == null or command == null:
		return false
	match command.type:
		ProgressionCommandScript.Type.UPGRADE_SKILL:
			var ac: Node = entity.get_component(AbilityControllerScript)
			if ac == null or not ac.has_method("try_upgrade_skill"):
				ProgressionEventBus.emit_progression_request_rejected(
					entity.get_instance_id(),
					ProgressionRejectReasonScript.Type.MISSING_CONTROLLER,
					ProgressionRejectReasonScript.RequestKind.SKILL_UPGRADE,
					command.skill_id
				)
				return false
			return entity.try_upgrade_skill(command.skill_id)
		ProgressionCommandScript.Type.OPEN_ATTRIBUTE_SELECT:
			return AttributeProgressionRuntimeScript.try_open_attribute_select(entity)
		ProgressionCommandScript.Type.APPLY_ATTRIBUTE_OPTION:
			return AttributeProgressionRuntimeScript.apply_attribute_option(entity, command.option)
		ProgressionCommandScript.Type.GRANT_EXPERIENCE:
			EntityProgressionRuntimeScript.add_experience(entity, command.exp_amount)
			return true
		_:
			return false
