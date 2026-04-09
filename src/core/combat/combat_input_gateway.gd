class_name CombatInputGateway
extends RefCounted


static func submit_intent(intent: CombatIntent) -> void:
	if intent == null:
		return
	CombatEventBus.emit_combat_intent(intent)
	var actor: Node = CombatEntityRegistry.get_entity(intent.actor_id)
	if actor == null:
		return
	if actor.has_method("handle_combat_intent"):
		actor.call("handle_combat_intent", intent)
