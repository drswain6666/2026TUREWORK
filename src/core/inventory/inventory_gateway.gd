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


func _exit_tree() -> void:
	if InventoryEventBus.player_item_use_requested.is_connected(_on_player_item_use_requested):
		InventoryEventBus.player_item_use_requested.disconnect(_on_player_item_use_requested)


func _on_player_item_use_requested(slot_index: int) -> void:
	_submit_intent(InventoryIntentScript.use_slot(slot_index))


func _submit_intent(intent: Variant) -> void:
	var result: Dictionary = InventoryArbiterScript.arbitrate(intent)
	if not bool(result.get("ok", false)):
		InventoryEventBus.emit_inventory_request_rejected(
			int(result.get("reason", InventoryRejectReasonScript.Type.USE_FAILED)),
			InventoryRejectReasonScript.RequestKind.USE_SLOT,
			intent.slot_index
		)
		return
	var command: Variant = result.get("command")
	InventoryCommandExecutorScript.execute(command)
