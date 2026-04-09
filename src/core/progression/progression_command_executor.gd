class_name ProgressionCommandExecutor
extends RefCounted

const AttributeProgressionRuntimeScript = preload("res://src/framework/stats/attribute/attribute_progression_runtime.gd")
const ProgressionCommandScript = preload("res://src/core/progression/progression_command.gd")


static func execute(entity: Entity, command: Variant) -> bool:
	if entity == null or command == null:
		return false
	match command.type:
		ProgressionCommandScript.Type.UPGRADE_SKILL:
			return entity.try_upgrade_skill(command.skill_id)
		ProgressionCommandScript.Type.OPEN_ATTRIBUTE_SELECT:
			return AttributeProgressionRuntimeScript.try_open_attribute_select(entity)
		ProgressionCommandScript.Type.APPLY_ATTRIBUTE_OPTION:
			return AttributeProgressionRuntimeScript.apply_attribute_option(entity, command.option)
		_:
			return false
