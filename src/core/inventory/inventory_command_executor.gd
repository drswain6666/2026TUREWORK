class_name InventoryCommandExecutor
extends RefCounted

const InventoryCommandScript = preload("res://src/core/inventory/inventory_command.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const InventoryRejectReasonScript = preload("res://src/core/inventory/inventory_reject_reason.gd")


static func execute(command: Variant) -> bool:
	var result: Dictionary = execute_with_result(command)
	return bool(result.get("ok", false))


static func execute_with_result(command: Variant) -> Dictionary:
	if command == null:
		return {"ok": false}
	match command.type:
		InventoryCommandScript.Type.USE_SLOT:
			var ok: bool = InventoryRuntimeScript.try_use_slot(command.slot_index)
			if not ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.USE_FAILED,
					InventoryRejectReasonScript.RequestKind.USE_SLOT,
					command.slot_index
				)
			return {"ok": ok}
		InventoryCommandScript.Type.MOVE_SLOT:
			var move_ok: bool = InventoryRuntimeScript.try_merge_or_move(command.from_slot, command.to_slot)
			if not move_ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.MOVE_FAILED,
					InventoryRejectReasonScript.RequestKind.MOVE_SLOT,
					command.from_slot
				)
			return {"ok": move_ok}
		InventoryCommandScript.Type.DISCARD_SLOT:
			var discard_ok: bool = InventoryRuntimeScript.discard_slot(command.slot_index, command.world_position)
			if not discard_ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.DISCARD_FAILED,
					InventoryRejectReasonScript.RequestKind.DISCARD_SLOT,
					command.slot_index
				)
			return {"ok": discard_ok}
		InventoryCommandScript.Type.ADD_ITEM:
			var left_count: int = InventoryRuntimeScript.add_item(command.item_id, command.count)
			var added_count: int = command.count - left_count
			var add_ok: bool = added_count > 0
			if not add_ok:
				InventoryEventBus.emit_inventory_request_rejected(
					InventoryRejectReasonScript.Type.ADD_FAILED,
					InventoryRejectReasonScript.RequestKind.ADD_ITEM,
					-1
				)
			return {
				"ok": add_ok,
				"left_count": left_count,
				"added_count": added_count,
			}
		InventoryCommandScript.Type.CLEAR_ALL_DEBUG:
			InventoryRuntimeScript.clear()
			return {"ok": true}
		_:
			return {"ok": false}
