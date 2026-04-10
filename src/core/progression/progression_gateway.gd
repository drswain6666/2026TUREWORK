## Progression request gateway:
## Input -> Intent -> Arbiter -> Command -> Executor
##
## 经验发放：玩法与调试应优先调 [method request_grant_experience]（直连仲裁）。
## [ProgressionEventBus.request_grant_experience] 由本节点订阅，供 UI/解耦调用方通过
## [method ProgressionEventBus.emit_request_grant_experience] 投递同一套 Intent（当前以 Gateway 直连为主，Bus 为可选平行入口）。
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
	if not ProgressionEventBus.request_grant_experience.is_connected(_on_request_grant_experience):
		ProgressionEventBus.request_grant_experience.connect(_on_request_grant_experience)


func _exit_tree() -> void:
	if ProgressionEventBus.request_upgrade_skill.is_connected(_on_request_upgrade_skill):
		ProgressionEventBus.request_upgrade_skill.disconnect(_on_request_upgrade_skill)
	if ProgressionEventBus.request_attribute_select.is_connected(_on_request_attribute_select):
		ProgressionEventBus.request_attribute_select.disconnect(_on_request_attribute_select)
	if ProgressionEventBus.request_attribute_apply.is_connected(_on_request_attribute_apply):
		ProgressionEventBus.request_attribute_apply.disconnect(_on_request_attribute_apply)
	if ProgressionEventBus.request_grant_experience.is_connected(_on_request_grant_experience):
		ProgressionEventBus.request_grant_experience.disconnect(_on_request_grant_experience)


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


func _on_request_grant_experience(target_entity: Node, amount: int) -> void:
	var actor_id: int = 0
	if target_entity != null and is_instance_valid(target_entity):
		actor_id = target_entity.get_instance_id()
	_submit_intent(ProgressionIntentScript.grant_experience(actor_id, amount))


func request_grant_experience(target_entity: Node, amount: int) -> bool:
	if target_entity == null or not is_instance_valid(target_entity) or amount <= 0:
		return false
	return _submit_intent_with_ok(ProgressionIntentScript.grant_experience(target_entity.get_instance_id(), amount))


func _submit_intent_with_ok(intent: Variant) -> bool:
	var result: Dictionary = ProgressionArbiterScript.arbitrate(intent)
	if not bool(result.get("ok", false)):
		ProgressionEventBus.emit_progression_request_rejected(
			intent.actor_id,
			int(result.get("reason", ProgressionRejectReasonScript.Type.INVALID_ENTITY)),
			_map_request_kind(intent.kind),
			intent.skill_id
		)
		return false
	var ent: Entity = result.get("entity") as Entity
	var command: Variant = result.get("command")
	return ProgressionCommandExecutorScript.execute(ent, command)


func _submit_intent(intent: Variant) -> void:
	_submit_intent_with_ok(intent)


func _map_request_kind(intent_kind: int) -> int:
	match intent_kind:
		ProgressionIntentScript.Kind.UPGRADE_SKILL:
			return ProgressionRejectReasonScript.RequestKind.SKILL_UPGRADE
		ProgressionIntentScript.Kind.OPEN_ATTRIBUTE_SELECT:
			return ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN
		ProgressionIntentScript.Kind.APPLY_ATTRIBUTE_OPTION:
			return ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY
		ProgressionIntentScript.Kind.GRANT_EXPERIENCE:
			return ProgressionRejectReasonScript.RequestKind.GRANT_EXPERIENCE
		_:
			return ProgressionRejectReasonScript.RequestKind.NONE
