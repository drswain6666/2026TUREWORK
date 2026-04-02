## Thin skill-data facade over SkillRepository.
##
## Keeps gameplay/UI callers from depending on repository autoloads directly.
class_name SkillCatalog
extends RefCounted


static func get_repository() -> Node:
	if not is_instance_valid(SkillRepository):
		return null
	return SkillRepository


static func get_skill_icon_path(skill_id: StringName) -> String:
	var repository: Node = get_repository()
	if repository == null:
		return ""
	return repository.get_skill_icon_path(skill_id)


static func get_initial_skill_points() -> int:
	var repository: Node = get_repository()
	if repository == null:
		return 0
	return repository.get_initial_skill_points()


static func get_upgrade_cost_constant() -> int:
	var repository: Node = get_repository()
	if repository == null:
		return 1
	return repository.get_upgrade_cost_constant()


static func get_skill_points_per_level() -> int:
	var repository: Node = get_repository()
	if repository == null:
		return 0
	return repository.get_skill_points_per_level()


static func get_skill_type(skill_id: StringName) -> StringName:
	var repository: Node = get_repository()
	if repository == null:
		return &""
	return repository.get_skill_type(skill_id)
