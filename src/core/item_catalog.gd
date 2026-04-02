## Thin item-data facade over ItemRepository.
##
## Keeps gameplay/UI callers from depending on repository autoloads directly.
class_name ItemCatalog
extends RefCounted


static func ensure_items_catalog_ready() -> bool:
	return is_instance_valid(ItemRepository) and ItemRepository.ensure_items_catalog_ready()


static func get_item_data(item_id: StringName) -> ItemData:
	if not is_instance_valid(ItemRepository):
		return null
	return ItemRepository.get_item_data(item_id) as ItemData


static func get_equipment_data(item_id: StringName) -> EquipmentData:
	if not is_instance_valid(ItemRepository):
		return null
	return ItemRepository.get_equipment_data(item_id) as EquipmentData


static func get_consumable_data(item_id: StringName) -> ConsumableData:
	if not is_instance_valid(ItemRepository):
		return null
	return ItemRepository.get_consumable_data(item_id) as ConsumableData


static func get_world_drop_scatter_attempts() -> int:
	if not is_instance_valid(ItemRepository):
		return 0
	return ItemRepository.get_world_drop_scatter_attempts()


static func get_world_drop_radius_min() -> float:
	if not is_instance_valid(ItemRepository):
		return 0.0
	return ItemRepository.get_world_drop_radius_min()


static func get_world_drop_radius_max() -> float:
	if not is_instance_valid(ItemRepository):
		return 0.0
	return ItemRepository.get_world_drop_radius_max()


static func get_world_drop_clearance_radius() -> float:
	if not is_instance_valid(ItemRepository):
		return 0.0
	return ItemRepository.get_world_drop_clearance_radius()
