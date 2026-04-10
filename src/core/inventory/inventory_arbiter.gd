class_name InventoryArbiter
extends RefCounted

const InventoryRejectReasonScript = preload("res://src/core/inventory/inventory_reject_reason.gd")
const InventoryIntentScript = preload("res://src/core/inventory/inventory_intent.gd")
const InventoryCommandScript = preload("res://src/core/inventory/inventory_command.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")


static func arbitrate(intent: Variant) -> Dictionary:
	if intent == null:
		return _reject(InventoryRejectReasonScript.Type.MISSING_RUNTIME)
	if int(intent.kind) == InventoryIntentScript.Kind.CLEAR_ALL_DEBUG:
		if not OS.is_debug_build():
			return _reject(InventoryRejectReasonScript.Type.FORBIDDEN_IN_RELEASE)
		return _ok(InventoryCommandScript.clear_all_debug())
	var runtime: Node = InventoryRuntimeScript.get_bound_runtime()
	if runtime == null:
		return _reject(InventoryRejectReasonScript.Type.MISSING_RUNTIME)
	match intent.kind:
		InventoryIntentScript.Kind.USE_SLOT:
			var total_slots: int = InventoryRuntimeScript.get_total_slots()
			if intent.slot_index < 0 or intent.slot_index >= total_slots:
				return _reject(InventoryRejectReasonScript.Type.INVALID_SLOT_INDEX)
			var item_id: StringName = InventoryRuntimeScript.get_slot_item_id(intent.slot_index)
			if item_id.is_empty():
				return _reject(InventoryRejectReasonScript.Type.EMPTY_SLOT)
			return _ok(InventoryCommandScript.use_slot(intent.slot_index))
		InventoryIntentScript.Kind.MOVE_SLOT:
			var total_slots_move: int = InventoryRuntimeScript.get_total_slots()
			if intent.from_slot < 0 or intent.from_slot >= total_slots_move:
				return _reject(InventoryRejectReasonScript.Type.INVALID_SLOT_INDEX)
			if intent.to_slot < 0 or intent.to_slot >= total_slots_move:
				return _reject(InventoryRejectReasonScript.Type.INVALID_SLOT_INDEX)
			if intent.from_slot == intent.to_slot:
				return _reject(InventoryRejectReasonScript.Type.MOVE_FAILED)
			var from_item_id: StringName = InventoryRuntimeScript.get_slot_item_id(intent.from_slot)
			if from_item_id.is_empty():
				return _reject(InventoryRejectReasonScript.Type.EMPTY_SLOT)
			return _ok(InventoryCommandScript.move_slot(intent.from_slot, intent.to_slot))
		InventoryIntentScript.Kind.DISCARD_SLOT:
			var total_slots_discard: int = InventoryRuntimeScript.get_total_slots()
			if intent.slot_index < 0 or intent.slot_index >= total_slots_discard:
				return _reject(InventoryRejectReasonScript.Type.INVALID_SLOT_INDEX)
			var discard_item_id: StringName = InventoryRuntimeScript.get_slot_item_id(intent.slot_index)
			if discard_item_id.is_empty():
				return _reject(InventoryRejectReasonScript.Type.EMPTY_SLOT)
			return _ok(InventoryCommandScript.discard_slot(intent.slot_index, intent.world_position))
		InventoryIntentScript.Kind.ADD_ITEM:
			if intent.item_id.is_empty() or intent.count <= 0:
				return _reject(InventoryRejectReasonScript.Type.ADD_FAILED)
			return _ok(InventoryCommandScript.add_item(intent.item_id, intent.count))
		_:
			return _reject(InventoryRejectReasonScript.Type.NONE)


static func _ok(command: Variant) -> Dictionary:
	return {
		"ok": true,
		"command": command,
		"reason": InventoryRejectReasonScript.Type.NONE,
	}


static func _reject(reason: int) -> Dictionary:
	return {
		"ok": false,
		"command": null,
		"reason": reason,
	}
