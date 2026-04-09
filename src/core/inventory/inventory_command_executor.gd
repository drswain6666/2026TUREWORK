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
		_:
			return false
