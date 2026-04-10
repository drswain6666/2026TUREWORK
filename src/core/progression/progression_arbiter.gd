class_name ProgressionArbiter
extends RefCounted

const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")
const ProgressionIntentScript = preload("res://src/core/progression/progression_intent.gd")
const ProgressionCommandScript = preload("res://src/core/progression/progression_command.gd")


static func arbitrate(intent: Variant) -> Dictionary:
	if intent == null:
		return _reject(ProgressionRejectReasonScript.Type.INVALID_ENTITY)
	if intent.actor_id == 0:
		return _reject(ProgressionRejectReasonScript.Type.INVALID_ENTITY)
	var actor: Node = instance_from_id(intent.actor_id)
	if actor == null or not (actor is Entity):
		return _reject(ProgressionRejectReasonScript.Type.INVALID_ENTITY)
	var ent: Entity = actor as Entity
	if not ent.is_in_group("character"):
		return _reject(ProgressionRejectReasonScript.Type.INVALID_ENTITY)

	match intent.kind:
		ProgressionIntentScript.Kind.UPGRADE_SKILL:
			if intent.skill_id.is_empty():
				return _reject(ProgressionRejectReasonScript.Type.INVALID_SKILL_ID)
			return _ok(ent, ProgressionCommandScript.upgrade_skill(intent.skill_id))
		ProgressionIntentScript.Kind.OPEN_ATTRIBUTE_SELECT:
			return _ok(ent, ProgressionCommandScript.open_attribute_select())
		ProgressionIntentScript.Kind.APPLY_ATTRIBUTE_OPTION:
			if intent.option == null:
				return _reject(ProgressionRejectReasonScript.Type.INVALID_OPTION)
			return _ok(ent, ProgressionCommandScript.apply_attribute_option(intent.option))
		ProgressionIntentScript.Kind.GRANT_EXPERIENCE:
			if intent.exp_amount <= 0:
				return _reject(ProgressionRejectReasonScript.Type.INVALID_EXP_AMOUNT)
			if ent.current_level >= ent.max_level:
				return _reject(ProgressionRejectReasonScript.Type.ALREADY_MAX_LEVEL)
			return _ok(ent, ProgressionCommandScript.grant_experience(intent.exp_amount))
		_:
			return _reject(ProgressionRejectReasonScript.Type.INVALID_OPTION)


static func _ok(entity: Entity, command: Variant) -> Dictionary:
	return {
		"ok": true,
		"entity": entity,
		"command": command,
		"reason": ProgressionRejectReasonScript.Type.NONE,
	}


static func _reject(reason: int) -> Dictionary:
	return {
		"ok": false,
		"entity": null,
		"command": null,
		"reason": reason,
	}
