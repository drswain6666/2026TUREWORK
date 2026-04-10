## Inventory request gateway:
## Request -> Intent -> Arbiter -> Command -> Executor
extends Node

const InventoryIntentScript = preload("res://src/core/inventory/inventory_intent.gd")
const InventoryArbiterScript = preload("res://src/core/inventory/inventory_arbiter.gd")
const InventoryCommandExecutorScript = preload("res://src/core/inventory/inventory_command_executor.gd")
const InventoryRejectReasonScript = preload("res://src/core/inventory/inventory_reject_reason.gd")


func _ready() -> void:
	if not InventoryEventBus.player_item_use_requested.is_connected(_on_player_item_use_requested):
		InventoryEventBus.player_item_use_requested.connect(_on_player_item_use_requested)
	if not InventoryEventBus.player_item_move_requested.is_connected(_on_player_item_move_requested):
		InventoryEventBus.player_item_move_requested.connect(_on_player_item_move_requested)
	if not InventoryEventBus.player_item_discard_requested.is_connected(_on_player_item_discard_requested):
		InventoryEventBus.player_item_discard_requested.connect(_on_player_item_discard_requested)


func _exit_tree() -> void:
	if InventoryEventBus.player_item_use_requested.is_connected(_on_player_item_use_requested):
		InventoryEventBus.player_item_use_requested.disconnect(_on_player_item_use_requested)
	if InventoryEventBus.player_item_move_requested.is_connected(_on_player_item_move_requested):
		InventoryEventBus.player_item_move_requested.disconnect(_on_player_item_move_requested)
	if InventoryEventBus.player_item_discard_requested.is_connected(_on_player_item_discard_requested):
		InventoryEventBus.player_item_discard_requested.disconnect(_on_player_item_discard_requested)


func _on_player_item_use_requested(slot_index: int) -> void:
	_submit_intent(InventoryIntentScript.use_slot(slot_index))


func _on_player_item_move_requested(from_slot: int, to_slot: int) -> void:
	_submit_intent(InventoryIntentScript.move_slot(from_slot, to_slot))


func _on_player_item_discard_requested(slot_index: int, world_position: Vector2) -> void:
	_submit_intent(InventoryIntentScript.discard_slot(slot_index, world_position))


func request_add_item(item_id: StringName, count: int) -> int:
	var intent = InventoryIntentScript.add_item(item_id, count)
	var result: Dictionary = _submit_intent_with_result(intent)
	return int(result.get("left_count", count))


func request_clear_all_debug() -> bool:
	if not OS.is_debug_build():
		return false
	var result: Dictionary = _submit_intent_with_result(InventoryIntentScript.clear_all_debug())
	return bool(result.get("ok", false))


func _submit_intent(intent: Variant) -> void:
	_submit_intent_with_result(intent)


func _submit_intent_with_result(intent: Variant) -> Dictionary:
	var result: Dictionary = InventoryArbiterScript.arbitrate(intent)
	if not bool(result.get("ok", false)):
		var request_kind: int = _request_kind_for_intent(intent)
		var slot_for_reject: int = _slot_for_reject(intent)
		InventoryEventBus.emit_inventory_request_rejected(
			int(result.get("reason", InventoryRejectReasonScript.Type.NONE)),
			request_kind,
			slot_for_reject
		)
		return {
			"ok": false,
			"left_count": int(intent.count) if intent != null and int(intent.kind) == InventoryIntentScript.Kind.ADD_ITEM else 0,
		}
	var command: Variant = result.get("command")
	return InventoryCommandExecutorScript.execute_with_result(command)


func _request_kind_for_intent(intent: Variant) -> int:
	if intent == null:
		return InventoryRejectReasonScript.RequestKind.NONE
	match int(intent.kind):
		InventoryIntentScript.Kind.USE_SLOT:
			return InventoryRejectReasonScript.RequestKind.USE_SLOT
		InventoryIntentScript.Kind.MOVE_SLOT:
			return InventoryRejectReasonScript.RequestKind.MOVE_SLOT
		InventoryIntentScript.Kind.DISCARD_SLOT:
			return InventoryRejectReasonScript.RequestKind.DISCARD_SLOT
		InventoryIntentScript.Kind.ADD_ITEM:
			return InventoryRejectReasonScript.RequestKind.ADD_ITEM
		InventoryIntentScript.Kind.CLEAR_ALL_DEBUG:
			return InventoryRejectReasonScript.RequestKind.DEBUG_CLEAR_ALL
		_:
			return InventoryRejectReasonScript.RequestKind.NONE


func _slot_for_reject(intent: Variant) -> int:
	if intent == null:
		return -1
	match int(intent.kind):
		InventoryIntentScript.Kind.MOVE_SLOT:
			return int(intent.from_slot)
		_:
			return int(intent.slot_index)
