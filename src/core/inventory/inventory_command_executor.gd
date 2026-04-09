class_name InventoryCommandExecutor
extends RefCounted

const InventoryCommandScript = preload("res://src/core/inventory/inventory_command.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const InventoryRejectReasonScript = preload("res://src/core/inventory/inventory_reject_reason.gd")


static func execute(command: Variant) -> bool:
	if command == null:
		return false
	match command.type:
		InventoryCommandScript.Type.USE_SLOT:
			var ok: bool = InventoryRuntimeScript.try_use_slot(command.slot_index)
			if not ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.USE_FAILED,
					InventoryRejectReasonScript.RequestKind.USE_SLOT,
					command.slot_index
				)
			return ok
		InventoryCommandScript.Type.MOVE_SLOT:
			var move_ok: bool = InventoryRuntimeScript.try_merge_or_move(command.from_slot, command.to_slot)
			if not move_ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.MOVE_FAILED,
					InventoryRejectReasonScript.RequestKind.MOVE_SLOT,
					command.from_slot
				)
			return move_ok
		InventoryCommandScript.Type.DISCARD_SLOT:
			var discard_ok: bool = InventoryRuntimeScript.discard_slot(command.slot_index, command.world_position)
			if not discard_ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.DISCARD_FAILED,
					InventoryRejectReasonScript.RequestKind.DISCARD_SLOT,
					command.slot_index
				)
			return discard_ok
		_:
			return false
