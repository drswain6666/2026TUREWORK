class_name CombatInputGateway
extends RefCounted


static func submit_intent(intent: CombatIntent) -> void:
	if intent == null:
		return
	CombatEventBus.emit_combat_intent(intent)
