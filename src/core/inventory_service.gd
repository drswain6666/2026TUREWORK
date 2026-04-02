## Thin inventory facade over PlayerInventory.
##
## Keeps UI and gameplay callers from depending on the inventory autoload directly.
class_name InventoryService
extends RefCounted


static func add_item(item_id: StringName, count: int) -> int:
	if not is_instance_valid(PlayerInventory):
		return count
	return PlayerInventory.add_item(item_id, count)


static func clear() -> void:
	if is_instance_valid(PlayerInventory):
		PlayerInventory.clear()


static func set_owner_entity(entity: Node) -> void:
	if is_instance_valid(PlayerInventory):
		PlayerInventory.set_owner_entity(entity)


static func try_use_slot(slot_index: int) -> void:
	if is_instance_valid(PlayerInventory):
		PlayerInventory.try_use_slot(slot_index)


static func try_merge_or_move(from_slot: int, to_slot: int) -> void:
	if is_instance_valid(PlayerInventory):
		PlayerInventory.try_merge_or_move(from_slot, to_slot)


static func discard_slot(slot_index: int, world_position: Vector2) -> void:
	if is_instance_valid(PlayerInventory):
		PlayerInventory.discard_slot(slot_index, world_position)


static func get_slot_item_id(slot_index: int) -> StringName:
	if not is_instance_valid(PlayerInventory):
		return &""
	return PlayerInventory.get_slot_item_id(slot_index)


static func get_slot_count(slot_index: int) -> int:
	if not is_instance_valid(PlayerInventory):
		return 0
	return PlayerInventory.get_slot_count(slot_index)


static func get_slot_cooldown_remaining(slot_index: int) -> float:
	if not is_instance_valid(PlayerInventory):
		return 0.0
	return PlayerInventory.get_slot_cooldown_remaining(slot_index)


static func get_slot_cooldown_max_for_slot(slot_index: int) -> float:
	if not is_instance_valid(PlayerInventory):
		return 0.0
	return PlayerInventory.get_slot_cooldown_max_for_slot(slot_index)


static func get_hotbar_size() -> int:
	if not is_instance_valid(PlayerInventory):
		return 0
	return PlayerInventory.HOTBAR_SIZE


static func get_debug_dump() -> String:
	if not is_instance_valid(PlayerInventory):
		return ""
	return PlayerInventory.get_debug_dump()
