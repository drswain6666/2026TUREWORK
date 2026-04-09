## Progression request gateway:
## Input -> Intent -> Arbiter -> Command -> Executor
extends Node

const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")
const ProgressionIntentScript = preload("res://src/core/progression/progression_intent.gd")
const ProgressionArbiterScript = preload("res://src/core/progression/progression_arbiter.gd")
const ProgressionCommandExecutorScript = preload("res://src/core/progression/progression_command_executor.gd")


func _ready() -> void:
	if not ProgressionEventBus.request_upgrade_skill.is_connected(_on_request_upgrade_skill):
		ProgressionEventBus.request_upgrade_skill.connect(_on_request_upgrade_skill)
	if not ProgressionEventBus.request_attribute_select.is_connected(_on_request_attribute_select):
		ProgressionEventBus.request_attribute_select.connect(_on_request_attribute_select)
	if not ProgressionEventBus.request_attribute_apply.is_connected(_on_request_attribute_apply):
		ProgressionEventBus.request_attribute_apply.connect(_on_request_attribute_apply)


func _exit_tree() -> void:
	if ProgressionEventBus.request_upgrade_skill.is_connected(_on_request_upgrade_skill):
		ProgressionEventBus.request_upgrade_skill.disconnect(_on_request_upgrade_skill)
	if ProgressionEventBus.request_attribute_select.is_connected(_on_request_attribute_select):
		ProgressionEventBus.request_attribute_select.disconnect(_on_request_attribute_select)
	if ProgressionEventBus.request_attribute_apply.is_connected(_on_request_attribute_apply):
		ProgressionEventBus.request_attribute_apply.disconnect(_on_request_attribute_apply)


func _on_request_upgrade_skill(target_entity: Node, skill_id: StringName) -> void:
	var actor_id: int = 0
	if target_entity != null and is_instance_valid(target_entity):
		actor_id = target_entity.get_instance_id()
	_submit_intent(ProgressionIntentScript.upgrade_skill(actor_id, skill_id))


func _on_request_attribute_select(target_entity: Node) -> void:
	var actor_id: int = 0
	if target_entity != null and is_instance_valid(target_entity):
		actor_id = target_entity.get_instance_id()
	_submit_intent(ProgressionIntentScript.open_attribute_select(actor_id))


func _on_request_attribute_apply(target_entity: Node, option: Variant) -> void:
	var actor_id: int = 0
	if target_entity != null and is_instance_valid(target_entity):
		actor_id = target_entity.get_instance_id()
	_submit_intent(ProgressionIntentScript.apply_attribute_option(actor_id, option))


func _submit_intent(intent: Variant) -> void:
	var result: Dictionary = ProgressionArbiterScript.arbitrate(intent)
	if not bool(result.get("ok", false)):
		ProgressionEventBus.emit_progression_request_rejected(
			intent.actor_id,
			int(result.get("reason", ProgressionRejectReasonScript.Type.INVALID_ENTITY)),
			_map_request_kind(intent.kind),
			intent.skill_id
		)
		return
	var ent: Entity = result.get("entity") as Entity
	var command: Variant = result.get("command")
	ProgressionCommandExecutorScript.execute(ent, command)


func _map_request_kind(intent_kind: int) -> int:
	match intent_kind:
		ProgressionIntentScript.Kind.UPGRADE_SKILL:
			return ProgressionRejectReasonScript.RequestKind.SKILL_UPGRADE
		ProgressionIntentScript.Kind.OPEN_ATTRIBUTE_SELECT:
			return ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN
		ProgressionIntentScript.Kind.APPLY_ATTRIBUTE_OPTION:
			return ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY
		_:
			return ProgressionRejectReasonScript.RequestKind.NONE
