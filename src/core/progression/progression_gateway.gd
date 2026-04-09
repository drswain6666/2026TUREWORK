## Progression request gateway:
## owns request bus subscription and routes to progression runtimes.
extends Node

const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")
const AttributeProgressionRuntimeScript = preload("res://src/framework/stats/attribute/attribute_progression_runtime.gd")


func _ready() -> void:
	if not ProgressionEventBus.request_upgrade_skill.is_connected(_on_request_upgrade_skill):
		ProgressionEventBus.request_upgrade_skill.connect(_on_request_upgrade_skill)
	if not ProgressionEventBus.request_attribute_select.is_connected(_on_request_attribute_select):
		ProgressionEventBus.request_attribute_select.connect(_on_request_attribute_select)


func _exit_tree() -> void:
	if ProgressionEventBus.request_upgrade_skill.is_connected(_on_request_upgrade_skill):
		ProgressionEventBus.request_upgrade_skill.disconnect(_on_request_upgrade_skill)
	if ProgressionEventBus.request_attribute_select.is_connected(_on_request_attribute_select):
		ProgressionEventBus.request_attribute_select.disconnect(_on_request_attribute_select)


func _on_request_upgrade_skill(target_entity: Node, skill_id: StringName) -> void:
	var ent: Entity = _resolve_character_entity(target_entity)
	if ent == null:
		_emit_invalid_entity_reject(target_entity, ProgressionRejectReasonScript.RequestKind.SKILL_UPGRADE, skill_id)
		return
	ent.try_upgrade_skill(skill_id)


func _on_request_attribute_select(target_entity: Node) -> void:
	var ent: Entity = _resolve_character_entity(target_entity)
	if ent == null:
		_emit_invalid_entity_reject(target_entity, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return
	AttributeProgressionRuntimeScript.try_open_attribute_select(ent)


func _resolve_character_entity(target_entity: Node) -> Entity:
	if target_entity == null:
		return null
	if not (target_entity is Entity):
		return null
	var ent: Entity = target_entity as Entity
	if not ent.is_in_group("character"):
		return null
	return ent


func _emit_invalid_entity_reject(target_entity: Node, request_kind: int, payload_key: StringName = &"") -> void:
	var instance_id: int = 0
	if target_entity != null and is_instance_valid(target_entity):
		instance_id = target_entity.get_instance_id()
	ProgressionEventBus.emit_progression_request_rejected(
		instance_id,
		ProgressionRejectReasonScript.Type.INVALID_ENTITY,
		request_kind,
		payload_key
	)
