## Inventory domain event bus.
extends Node

@warning_ignore("unused_signal")
signal player_inventory_changed()
@warning_ignore("unused_signal")
signal player_inventory_cooldown_tick()
@warning_ignore("unused_signal")
signal player_item_added(item_id: StringName, count: int, slot_index: int)
@warning_ignore("unused_signal")
signal player_item_used(item_id: StringName, slot_index: int)
@warning_ignore("unused_signal")
signal player_item_dropped(item_id: StringName, count: int, world_position: Vector2)
@warning_ignore("unused_signal")
signal player_item_pickup_requested(item_id: StringName, count: int, source: Node2D)
@warning_ignore("unused_signal")
signal player_item_use_requested(slot_index: int)
@warning_ignore("unused_signal")
signal player_item_move_requested(from_slot: int, to_slot: int)
@warning_ignore("unused_signal")
signal player_item_discard_requested(slot_index: int, world_position: Vector2)
@warning_ignore("unused_signal")
signal inventory_request_rejected(reason: int, request_kind: int, slot_index: int)


func emit_player_inventory_changed() -> void:
	player_inventory_changed.emit()


func emit_player_inventory_cooldown_tick() -> void:
	player_inventory_cooldown_tick.emit()


func emit_player_item_added(item_id: StringName, count: int, slot_index: int) -> void:
	if item_id.is_empty() or count <= 0 or slot_index < 0:
		push_warning("[InventoryEventBus] player_item_added ignored: invalid payload")
		return
	player_item_added.emit(item_id, count, slot_index)


func emit_player_item_used(item_id: StringName, slot_index: int) -> void:
	if item_id.is_empty() or slot_index < 0:
		push_warning("[InventoryEventBus] player_item_used ignored: invalid payload")
		return
	player_item_used.emit(item_id, slot_index)


func emit_player_item_dropped(item_id: StringName, count: int, world_position: Vector2) -> void:
	if item_id.is_empty() or count <= 0:
		push_warning("[InventoryEventBus] player_item_dropped ignored: invalid payload")
		return
	player_item_dropped.emit(item_id, count, world_position)


func emit_player_item_pickup_requested(item_id: StringName, count: int, source: Node2D) -> void:
	if item_id.is_empty() or count <= 0 or source == null:
		push_warning("[InventoryEventBus] player_item_pickup_requested ignored: invalid payload")
		return
	player_item_pickup_requested.emit(item_id, count, source)


func emit_player_item_use_requested(slot_index: int) -> void:
	if slot_index < 0:
		push_warning("[InventoryEventBus] player_item_use_requested ignored: invalid slot index")
		return
	player_item_use_requested.emit(slot_index)


func emit_player_item_move_requested(from_slot: int, to_slot: int) -> void:
	if from_slot < 0 or to_slot < 0:
		push_warning("[InventoryEventBus] player_item_move_requested ignored: invalid slot index")
		return
	if from_slot == to_slot:
		push_warning("[InventoryEventBus] player_item_move_requested ignored: same source/target slot")
		return
	player_item_move_requested.emit(from_slot, to_slot)


func emit_player_item_discard_requested(slot_index: int, world_position: Vector2) -> void:
	if slot_index < 0:
		push_warning("[InventoryEventBus] player_item_discard_requested ignored: invalid slot index")
		return
	player_item_discard_requested.emit(slot_index, world_position)


func emit_inventory_request_rejected(reason: int, request_kind: int, slot_index: int) -> void:
	inventory_request_rejected.emit(reason, request_kind, slot_index)
