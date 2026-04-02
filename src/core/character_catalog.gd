## Thin character-data facade over CharacterRepository.
##
## Keeps gameplay/UI callers from depending on repository autoloads directly.
class_name CharacterCatalog
extends RefCounted


static func get_hero_packed_scene(hero_id: String) -> PackedScene:
	if not is_instance_valid(CharacterRepository):
		return null
	return CharacterRepository.get_hero_packed_scene(hero_id)


static func get_gameplay_pickup_range() -> float:
	if not is_instance_valid(CharacterRepository):
		return 0.0
	return CharacterRepository.get_gameplay_pickup_range()


static func get_gameplay_move_target_tolerance() -> float:
	if not is_instance_valid(CharacterRepository):
		return 0.0
	return CharacterRepository.get_gameplay_move_target_tolerance()
