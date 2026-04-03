## Unified runtime data boundary for gameplay and UI callers.
##
## Collapses thin catalog/feel/content wrappers into one explicit access point.
class_name GameData
extends RefCounted


static func ensure_items_catalog_ready() -> bool:
	return is_instance_valid(ItemRepository) and ItemRepository.ensure_items_catalog_ready()


static func resolve_hero_scene(hero_id: String, default_hero_id: String) -> PackedScene:
	var requested_hero_id: String = hero_id.strip_edges()
	var fallback_hero_id: String = default_hero_id.strip_edges()
	var hero_scene: PackedScene = get_hero_packed_scene(requested_hero_id)
	if hero_scene == null and requested_hero_id.to_lower() != fallback_hero_id.to_lower():
		hero_scene = get_hero_packed_scene(fallback_hero_id)
	return hero_scene


static func get_hero_packed_scene(hero_id: String) -> PackedScene:
	if not is_instance_valid(CharacterRepository):
		return null
	return CharacterRepository.get_hero_packed_scene(hero_id)


static func get_pickup_range() -> float:
	if not is_instance_valid(CharacterRepository):
		return 0.0
	return CharacterRepository.get_gameplay_pickup_range()


static func get_move_target_tolerance() -> float:
	if not is_instance_valid(CharacterRepository):
		return 0.0
	return CharacterRepository.get_gameplay_move_target_tolerance()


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


static func get_buff_data(buff_id: StringName) -> BuffData:
	if not is_instance_valid(BuffRepository):
		return null
	return BuffRepository.get_buff_data(buff_id)


static func get_skill_repository() -> Node:
	if not is_instance_valid(SkillRepository):
		return null
	return SkillRepository


static func get_skill_icon_path(skill_id: StringName) -> String:
	var repository: Node = get_skill_repository()
	if repository == null:
		return ""
	return repository.get_skill_icon_path(skill_id)


static func get_skill_type(skill_id: StringName) -> StringName:
	var repository: Node = get_skill_repository()
	if repository == null:
		return &""
	return repository.get_skill_type(skill_id)


static func get_initial_skill_points() -> int:
	var repository: Node = get_skill_repository()
	if repository == null:
		return 0
	return repository.get_initial_skill_points()


static func get_upgrade_cost_constant() -> int:
	var repository: Node = get_skill_repository()
	if repository == null:
		return 1
	return repository.get_upgrade_cost_constant()


static func get_skill_points_per_level() -> int:
	var repository: Node = get_skill_repository()
	if repository == null:
		return 0
	return repository.get_skill_points_per_level()


static func get_attribute_select_unlock_level() -> int:
	var repository: Node = get_skill_repository()
	if repository == null:
		return 0
	return repository.get_attribute_select_unlock_level()
